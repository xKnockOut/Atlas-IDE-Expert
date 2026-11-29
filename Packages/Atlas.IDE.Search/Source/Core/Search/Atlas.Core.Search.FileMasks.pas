unit Atlas.Core.Search.FileMasks;

// Dateimasken der Suche über Dateien (#2287), ohne VCL und Open Tools API:
// - Parse: Maskenliste, durch ";" getrennt, Leerraum um die Masken zählt nicht.
//   "!" vor einer Maske schließt aus; "*" und "?" sind Platzhalter. Ungültig:
//   leere Maske nach "!" sowie die Zeichen < > " |.
// - Accepts: Maske mit "\" oder "/" gilt für den Pfad relativ zum Basisordner
//   ("/" wird zu "\"), jede andere nur für den Dateinamen. Groß-/Kleinschreibung
//   ist egal. Ohne Einschlussmaske gilt jede Datei als eingeschlossen (der Aufrufer
//   behält dann seine Endungsliste); Ausschlüsse wirken zuletzt.
// - Liegt die Datei außerhalb des Basisordners, trifft keine Pfadmaske.
// Masken nie mit TPath.Combine/TPath.IsPathRooted prüfen (lehnen * und ? ab).

interface

type
  TAtlasFileMasks = record
    /// <summary>Einschlussmasken, normalisiert: "\" statt "/", klein.</summary>
    Includes: TArray<string>;
    /// <summary>Ausschlussmasken ohne "!", normalisiert wie Includes.</summary>
    Excludes: TArray<string>;
    /// <summary>Liest eine Maskenliste; False mit Fehlertext bei ungültiger Maske.</summary>
    class function Parse(const AText: string; out AMasks: TAtlasFileMasks; out AError: string): Boolean; static;
    function IsEmpty: Boolean;
    function HasIncludes: Boolean;
    /// <summary>ARelative: Pfad relativ zum Basisordner (oder voller Pfad, wenn außerhalb, siehe RelativeTo).</summary>
    function Accepts(const ARelative: string): Boolean;
    /// <summary>AFileName relativ zu ABase; liegt die Datei außerhalb, kommt der volle Pfad zurück.</summary>
    class function RelativeTo(const ABase, AFileName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
{$IFDEF FPC}
  Masks;
{$ELSE}
  System.Masks;
{$ENDIF}

const
  cInvalidChars = '<>"|';

function Normalize(const AText: string): string;
begin
  Result := LowerCase(AText.Replace('/', '\'));
end;

function FirstInvalidChar(const AMask: string): Char;
var
  mChar: Char;
begin
  Result := #0;
  for mChar in AMask do
  begin
    if Pos(mChar, cInvalidChars) > 0 then
    begin
      Result := mChar;
      Exit;
    end;
  end;
end;

function MatchesAny(const AMasks: TArray<string>; const ARelative, AName: string; AOutside: Boolean): Boolean;
var
  mMask: string;
begin
  Result := False;
  for mMask in AMasks do
  begin
    if Pos('\', mMask) > 0 then
    begin
      if (not AOutside) and MatchesMask(ARelative, mMask) then
      begin
        Result := True;
        Exit;
      end;
    end
    else if MatchesMask(AName, mMask) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

{ TAtlasFileMasks }

class function TAtlasFileMasks.Parse(const AText: string; out AMasks: TAtlasFileMasks;
  out AError: string): Boolean;
var
  mPart, mMask: string;
  mExclude: Boolean;
  mBad: Char;
begin
  AMasks.Includes := nil;
  AMasks.Excludes := nil;
  AError := '';
  Result := True;
  for mPart in AText.Split([';']) do
  begin
    mMask := Trim(mPart);
    if mMask = '' then
      Continue;
    mExclude := mMask[1] = '!';
    if mExclude then
    begin
      mMask := Trim(Copy(mMask, 2, MaxInt));
      if mMask = '' then
      begin
        AMasks.Includes := nil;
        AMasks.Excludes := nil;
        AError := 'Nach "!" fehlt die Maske.'; // german-ok Fehlertext für die Meldung der Suche
        Result := False;
        Exit;
      end;
    end;
    mBad := FirstInvalidChar(mMask);
    if mBad <> #0 then
    begin
      AMasks.Includes := nil;
      AMasks.Excludes := nil;
      AError := Format('Ungültiges Zeichen "%s" in der Maske "%s".', [mBad, mMask]); // german-ok Fehlertext für die Meldung der Suche
      Result := False;
      Exit;
    end;
    mMask := Normalize(mMask);
    if mExclude then
    begin
      SetLength(AMasks.Excludes, Length(AMasks.Excludes) + 1);
      AMasks.Excludes[High(AMasks.Excludes)] := mMask;
    end
    else
    begin
      SetLength(AMasks.Includes, Length(AMasks.Includes) + 1);
      AMasks.Includes[High(AMasks.Includes)] := mMask;
    end;
  end;
end;

function TAtlasFileMasks.IsEmpty: Boolean;
begin
  Result := (Length(Includes) = 0) and (Length(Excludes) = 0);
end;

function TAtlasFileMasks.HasIncludes: Boolean;
begin
  Result := Length(Includes) > 0;
end;

function TAtlasFileMasks.Accepts(const ARelative: string): Boolean;
var
  mPath, mName: string;
  mOutside: Boolean;
begin
  mPath := Normalize(ARelative);
  mName := ExtractFileName(mPath);
  mOutside := ExtractFileDrive(mPath) <> '';
  Result := True;
  if HasIncludes and (not MatchesAny(Includes, mPath, mName, mOutside)) then
    Result := False
  else if MatchesAny(Excludes, mPath, mName, mOutside) then
    Result := False;
end;

class function TAtlasFileMasks.RelativeTo(const ABase, AFileName: string): string;
var
  mBase, mFile: string;
begin
  Result := AFileName;
  if ABase = '' then
    Exit;
  mBase := IncludeTrailingPathDelimiter(ABase.Replace('/', '\'));
  mFile := AFileName.Replace('/', '\');
  if (Length(mFile) > Length(mBase)) and SameText(Copy(mFile, 1, Length(mBase)), mBase) then
    Result := Copy(mFile, Length(mBase) + 1, MaxInt);
end;

end.
