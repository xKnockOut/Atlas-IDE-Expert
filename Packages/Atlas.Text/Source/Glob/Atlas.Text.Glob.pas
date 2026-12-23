/// <summary>Glob-Vergleich für Pfade (#2299) mit *, ** und ?, ohne Groß-/Kleinschreibung und mit beiden
/// Pfadtrennern.</summary>
/// <remarks>
/// Glob-Vergleich für Pfade, gemeinsam für Server und Plugin (#2299): "*" steht für beliebig viele Zeichen innerhalb
/// eines Ordners, "**" für beliebig viele Ordner (auch keinen), "?" für ein Zeichen. Pfade und Muster gelten ohne
/// Groß-/Kleinschreibung, "\" und "/" sind gleich, ein führendes "/" oder "./" entfällt. Ein Muster auf "/" und ein
/// Muster ohne Platzhalter schließen alles darunter ein ("Packages/" und "Packages" passen auf
/// "Packages/A/B.pas"). Der Server nimmt es für exclude und die Optionen der Regeln
/// (Atlas.Common.Configuration.Contract.MatchesGlob), das Plugin für die Masken der Projektaufgaben
/// (Atlas.IDE.Build.Tasks.Masks).</remarks>
unit Atlas.Text.Glob;

interface

type
  /// <summary>Gescheiterte Paare aus Muster- und Pfadstelle, zeilenweise je Musterstelle; nil = nichts merken.
  /// </summary>
  TGlobFailures = TArray<Boolean>;

  TTextGlob = class
  private
    /// <summary>Passt das Musterzeichen auf APath[AIndex]? „?“ passt auf jedes Zeichen außer „/“; False hinter dem Ende
    /// des Pfads. Pfad und Muster sind schon angeglichen (Kleinschreibung, „/“).</summary>
    class function CharMatches(APatternChar: Char; const APath: string; AIndex: Integer): Boolean; static;
    /// <summary>Rest des Musters hinter „**“: passt auf null oder mehr ganze Ordner (bei „**/“ auch ohne Ordner) und
    /// alles danach ab irgendeiner Stelle des Pfads.</summary>
    class function MatchAnyFolders(const APattern: string; APatternIndex: Integer; const APath: string;
      APathIndex: Integer; var AFailed: TGlobFailures): Boolean; static;
    /// <summary>Rest des Musters hinter „*“: probiert jede Stelle ab APathIndex bis zum nächsten „/“, weil „*“ keinen
    /// Ordnerwechsel überspringt.</summary>
    class function MatchAnyChars(const APattern: string; APatternIndex: Integer; const APath: string;
      APathIndex: Integer; var AFailed: TGlobFailures): Boolean; static;
    /// <summary>Passt das Muster ab APatternIndex auf den Pfad ab APathIndex (beide 1-basiert) bis zum Ende? Rekursiv
    /// über *, ** und ?. An einem Stern gescheiterte Stellen merkt es sich in AFailed.</summary>
    class function MatchAt(const APattern: string; APatternIndex: Integer; const APath: string;
      APathIndex: Integer; var AFailed: TGlobFailures): Boolean; static;
    /// <summary>MatchAt für das ganze Muster. Ab zwei Sterngruppen mit Gedächtnis: Ohne probierte jede Gruppe jede
    /// Stelle für jede Stelle der vorigen, und die Zeit wüchse mit der Zahl der Sterne ins Unbrauchbare.</summary>
    class function MatchWhole(const APattern, APath: string): Boolean; static;
  public
    /// <summary>Pfad für den Vergleich: klein, "/" statt "\", ohne führendes "/" und "./".</summary>
    class function Normalize(const APath: string): string; static;
    /// <summary>Passt APath auf APattern?</summary>
    class function Matches(const APattern, APath: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TTextGlob }

class function TTextGlob.Normalize(const APath: string): string;
begin
  Result := LowerCase(StringReplace(APath, '\', '/', [rfReplaceAll]));
  while (Result <> '') and (Result[1] = '/') do
  begin
    Delete(Result, 1, 1);
  end;
  if Copy(Result, 1, 2) = './' then
  begin
    Delete(Result, 1, 2);
  end;
end;

/// <summary>Passt das Zeichen des Musters ('?' oder ein festes Zeichen) auf APath[AIndex]?</summary>
class function TTextGlob.CharMatches(APatternChar: Char; const APath: string; AIndex: Integer): Boolean;
begin
  Result := AIndex <= Length(APath);
  if Result then
  begin
    if APatternChar = '?' then
    begin
      Result := APath[AIndex] <> '/';
    end
    else
    begin
      Result := APatternChar = APath[AIndex];
    end;
  end;
end;

/// <summary>Rest des Musters hinter "**": passt auf beliebig viele Ordner, mit "**/" auch auf keinen.</summary>
class function TTextGlob.MatchAnyFolders(const APattern: string; APatternIndex: Integer; const APath: string;
  APathIndex: Integer; var AFailed: TGlobFailures): Boolean;
var
  mIndex: Integer;
begin
  if (APatternIndex <= Length(APattern)) and (APattern[APatternIndex] = '/')
    and MatchAt(APattern, APatternIndex + 1, APath, APathIndex, AFailed) then
  begin
    Exit(True);
  end;
  for mIndex := APathIndex to Length(APath) + 1 do
  begin
    if MatchAt(APattern, APatternIndex, APath, mIndex, AFailed) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Rest des Musters hinter "*": passt auf beliebig viele Zeichen innerhalb eines Ordners.</summary>
class function TTextGlob.MatchAnyChars(const APattern: string; APatternIndex: Integer; const APath: string;
  APathIndex: Integer; var AFailed: TGlobFailures): Boolean;
var
  mIndex: Integer;
  mStop: Boolean;
begin
  mIndex := APathIndex;
  repeat
    if MatchAt(APattern, APatternIndex, APath, mIndex, AFailed) then
    begin
      Exit(True);
    end;
    mStop := (mIndex > Length(APath)) or (APath[mIndex] = '/');
    Inc(mIndex);
  until mStop;
  Result := False;
end;

class function TTextGlob.MatchAt(const APattern: string; APatternIndex: Integer; const APath: string;
  APathIndex: Integer; var AFailed: TGlobFailures): Boolean;
var
  mPlace: Integer;
begin
  if APatternIndex > Length(APattern) then
  begin
    Result := APathIndex > Length(APath);
  end
  else if APattern[APatternIndex] <> '*' then
  begin
    Result := CharMatches(APattern[APatternIndex], APath, APathIndex)
      and MatchAt(APattern, APatternIndex + 1, APath, APathIndex + 1, AFailed);
  end
  else
  begin
    mPlace := (APatternIndex - 1) * (Length(APath) + 1) + APathIndex - 1;
    if (AFailed <> nil) and AFailed[mPlace] then
    begin
      Exit(False);
    end;
    if (APatternIndex < Length(APattern)) and (APattern[APatternIndex + 1] = '*') then
    begin
      Result := MatchAnyFolders(APattern, APatternIndex + 2, APath, APathIndex, AFailed);
    end
    else
    begin
      Result := MatchAnyChars(APattern, APatternIndex + 1, APath, APathIndex, AFailed);
    end;
    if (AFailed <> nil) and not Result then
    begin
      AFailed[mPlace] := True;
    end;
  end;
end;

/// <summary>Zahl der Sterngruppen („*“ oder „**“) in APattern.</summary>
function StarGroups(const APattern: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to Length(APattern) do
  begin
    if (APattern[mIndex] = '*') and ((mIndex = 1) or (APattern[mIndex - 1] <> '*')) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TTextGlob.MatchWhole(const APattern, APath: string): Boolean;
var
  mFailed: TGlobFailures;
begin
  mFailed := nil;
  if StarGroups(APattern) > 1 then
  begin
    SetLength(mFailed, Length(APattern) * (Length(APath) + 1));
  end;
  Result := MatchAt(APattern, 1, APath, 1, mFailed);
end;

class function TTextGlob.Matches(const APattern, APath: string): Boolean;
var
  mPattern, mPath: string;
begin
  mPattern := Normalize(APattern);
  mPath := Normalize(APath);
  // Ein Ordnername ohne Platzhalter schließt alles darunter aus.
  if (mPattern <> '') and (mPattern[Length(mPattern)] = '/') then
  begin
    mPattern := mPattern + '**';
  end;
  Result := MatchWhole(mPattern, mPath) or
    ((Pos('*', mPattern) = 0) and (Pos('?', mPattern) = 0) and MatchWhole(mPattern + '/**', mPath));
end;

end.
