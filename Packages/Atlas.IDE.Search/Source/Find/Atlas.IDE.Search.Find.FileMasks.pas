/// <summary>Dateimasken der Suche über Dateien: Einschluss und Ausschluss nach Name oder relativem Pfad.</summary>
/// <remarks>
/// Dateimasken der Suche über Dateien (#2287), ohne VCL und Open Tools API:
/// - Parse: Maskenliste, durch ";" getrennt, Leerraum um die Masken zählt nicht.
///   "!" vor einer Maske schließt aus; "*" und "?" sind Platzhalter. Ungültig:
///   leere Maske nach "!", die Zeichen &lt; &gt; " | und Masken, die MatchesMask ablehnt
///   (z. B. "[a"). Der Kern liefert nur einen Fehlercode und die betroffene Maske;
///   die Texte setzt die Oberfläche.
/// - Accepts: Maske mit "\" oder "/" gilt für den Pfad relativ zum Basisordner
///   ("/" wird zu "\"), jede andere nur für den Dateinamen. Groß-/Kleinschreibung
///   ist egal. Ohne Einschlussmaske gilt jede Datei als eingeschlossen (der Aufrufer
///   behält dann seine Endungsliste); Ausschlüsse wirken zuletzt.
/// - Liegt die Datei außerhalb des Basisordners (Laufwerk "X:" oder "\\" am
///   Anfang), trifft keine Pfadmaske.
/// Plattformunabhängig: Pfade werden hier selbst zerlegt, nicht mit ExtractFileName.
/// - Verglichen wird hier selbst: MatchesMask findet nach „*“ kein Emoji und liest bei
///   „[!a]“ über das Ende des Namens hinaus (Delphi 13). Es prüft nur noch, ob
///   eine Maske gültig ist.
/// Masken nie mit TPath.Combine/TPath.IsPathRooted prüfen (lehnen * und ? ab).</remarks>
unit Atlas.IDE.Search.Find.FileMasks;

interface

uses
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Lesen und Prüfen der Dateimasken (#2287).</summary>
  TAtlasFileMasksHelper = record helper for TAtlasFileMasks
    /// <summary>Liest eine Maskenliste; False mit Fehlercode und betroffener Maske (ADetail) bei ungültiger Maske.
    /// </summary>
    class function Parse(const AText: string; out AMasks: TAtlasFileMasks; out AError: TAtlasFileMaskError;
      out ADetail: string): Boolean; static;
    /// <summary>ARelative: Pfad relativ zum Basisordner (oder voller Pfad, wenn außerhalb, siehe RelativeTo).</summary>
    function Accepts(const ARelative: string): Boolean;
    /// <summary>AFileName relativ zu ABase; liegt die Datei außerhalb, kommt der volle Pfad zurück.</summary>
    class function RelativeTo(const ABase, AFileName: string): string; static;
    /// <summary>Ordner der Datei (ohne letzten "\" oder "/"); '' ohne Ordnerteil. Plattformunabhängig.</summary>
    class function DirOf(const AFileName: string): string; static;
    /// <summary>Basisordner aus Dateinamen: Ordner der Projektgruppe, ist er leer (ungespeicherte Gruppe) oder
    /// gibt es keine, der des Projekts; '' ohne beide.</summary>
    class function BaseDirFrom(const AGroupFile, AProjectFile: string): string; static;
    /// <summary>Wie Parse, aber ungültiger oder leerer Text gibt leere Masken (die Fehleranzeige ist Sache der
    /// Oberfläche).</summary>
    class function ParseOrEmpty(const AText: string): TAtlasFileMasks; static;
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
  Result := AText.Replace('/', '\').ToLower;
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

/// <summary>True, wenn MatchesMask die Maske annimmt (sie wird dabei übersetzt).</summary>
function IsValidPattern(const AMask: string): Boolean;
begin
  try
    MatchesMask('a', AMask);
    Result := True;
  except // lsp-ignore: catch-all-without-raise
    // Die Maskenübersetzung meldet jede Ungültigkeit als Ausnahme (Delphi und FPC mit verschiedenen Klassen).
    Result := False;
  end;
end;

/// <summary>Dateiname: alles nach dem letzten "\".</summary>
function NameOf(const APath: string): string;
var
  mPos: Integer;
begin
  mPos := APath.LastIndexOf('\');
  Result := Copy(APath, mPos + 2, MaxInt);
end;

/// <summary>Pfad außerhalb des Basisordners: Laufwerk "X:" oder UNC "\\" am Anfang.</summary>
function IsAbsolutePath(const APath: string): Boolean;
begin
  Result := (Length(APath) >= 2) and ((APath[2] = ':') or ((APath[1] = '\') and (APath[2] = '\')));
end;

/// <summary>Fehler einer einzelnen Maske (ohne führendes "!"); leer gilt als leerer Ausschluss.</summary>
function MaskError(const AMask: string): TAtlasFileMaskError;
begin
  Result := TAtlasFileMaskError.None;
  if AMask = '' then
  begin
    Result := TAtlasFileMaskError.EmptyExclude;
  end
  else if FirstInvalidChar(AMask) <> #0 then
  begin
    Result := TAtlasFileMaskError.InvalidChar;
  end
  else if not IsValidPattern(Normalize(AMask)) then
  begin
    Result := TAtlasFileMaskError.InvalidPattern;
  end;
end;

procedure AddMask(var AList: TArray<string>; const AMask: string);
begin
  SetLength(AList, Length(AList) + 1);
  AList[High(AList)] := AMask;
end;

/// <summary>Passt AChar zur Zeichenmenge ab AStart (hinter "[")? ANext: Stelle hinter "]". Wie bei MatchesMask kehrt
/// "!" am Anfang die Menge um, "a-c" ist ein Bereich, und Emojis zählen in Mengen nicht.</summary>
function MatchesSet(const AMask: string; AStart: Integer; AChar: Char; out ANext: Integer): Boolean;
var
  mFirst: Char;
  mNegate: Boolean;
begin
  Result := False;
  ANext := AStart;
  mNegate := (ANext <= Length(AMask)) and (AMask[ANext] = '!');
  if mNegate then
  begin
    Inc(ANext);
  end;
  mFirst := #0;
  while (ANext <= Length(AMask)) and (AMask[ANext] <> ']') do
  begin
    if (AMask[ANext] = '-') and (ANext < Length(AMask)) then
    begin
      Inc(ANext);
      Result := Result or ((AChar >= mFirst) and (AChar <= AMask[ANext]));
    end
    else if (AMask[ANext] < #$D800) or (AMask[ANext] > #$DFFF) then
    begin
      mFirst := AMask[ANext];
      Result := Result or (AChar = mFirst);
    end;
    Inc(ANext);
  end;
  Inc(ANext);
  Result := Result <> mNegate;
end;

/// <summary>Passt AChar zum Maskenzeichen an AIndex? ANext: Stelle des nächsten Maskenzeichens.</summary>
function MatchesChar(const AMask: string; AIndex: Integer; AChar: Char; out ANext: Integer): Boolean;
begin
  ANext := AIndex + 1;
  case AMask[AIndex] of
    '?': Result := True;
    '[': Result := MatchesSet(AMask, AIndex + 1, AChar, ANext);
  else
    Result := AMask[AIndex] = AChar;
  end;
end;

/// <summary>Stelle hinter dem "*" an AIndex; weitere "*" und "?" direkt dahinter zählen nicht (wie MatchesMask).
/// </summary>
function BehindStar(const AMask: string; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result <= Length(AMask)) and ((AMask[Result] = '*') or (AMask[Result] = '?')) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Passt AText ganz zu AMask? Beide in Kleinschreibung (Normalize), AMask gültig (MaskError).</summary>
function MatchesPattern(const AText, AMask: string): Boolean;
var
  mText, mMask, mNext, mStarText, mStarMask: Integer;
begin
  mText := 1;
  mMask := 1;
  mStarText := 0;
  mStarMask := 0;
  while mText <= Length(AText) do
  begin
    if (mMask <= Length(AMask)) and (AMask[mMask] = '*') then
    begin
      mMask := BehindStar(AMask, mMask);
      mStarMask := mMask;
      mStarText := mText;
    end
    else if (mMask <= Length(AMask)) and MatchesChar(AMask, mMask, AText[mText], mNext) then
    begin
      Inc(mText);
      mMask := mNext;
    end
    else if mStarMask > 0 then
    begin
      // Der letzte "*" nimmt ein Zeichen mehr.
      Inc(mStarText);
      mText := mStarText;
      mMask := mStarMask;
    end
    else
    begin
      Exit(False);
    end;
  end;
  if (mMask <= Length(AMask)) and (AMask[mMask] = '*') then
  begin
    mMask := BehindStar(AMask, mMask);
  end;
  Result := mMask > Length(AMask);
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
      if (not AOutside) and MatchesPattern(ARelative, mMask) then
      begin
        Result := True;
        Exit;
      end;
    end
    else if MatchesPattern(AName, mMask) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

{ TAtlasFileMasksHelper }

class function TAtlasFileMasksHelper.Parse(const AText: string; out AMasks: TAtlasFileMasks;
  out AError: TAtlasFileMaskError; out ADetail: string): Boolean;
var
  mPart, mMask: string;
  mExclude: Boolean;
begin
  AMasks.Includes := nil;
  AMasks.Excludes := nil;
  AError := TAtlasFileMaskError.None;
  ADetail := '';
  Result := True;
  for mPart in AText.Split([';']) do
  begin
    mMask := Trim(mPart);
    if mMask = '' then
    begin
      Continue;
    end;
    mExclude := mMask[1] = '!';
    if mExclude then
    begin
      mMask := Trim(Copy(mMask, 2, MaxInt));
    end;
    AError := MaskError(mMask);
    if AError <> TAtlasFileMaskError.None then
    begin
      AMasks.Includes := nil;
      AMasks.Excludes := nil;
      ADetail := mMask;
      Result := False;
      Exit;
    end;
    if mExclude then
    begin
      AddMask(AMasks.Excludes, Normalize(mMask));
    end
    else
    begin
      AddMask(AMasks.Includes, Normalize(mMask));
    end;
  end;
end;

function TAtlasFileMasksHelper.Accepts(const ARelative: string): Boolean;
var
  mPath, mName: string;
  mOutside: Boolean;
begin
  mPath := Normalize(ARelative);
  mName := NameOf(mPath);
  mOutside := IsAbsolutePath(mPath);
  Result := True;
  if HasIncludes and (not MatchesAny(Includes, mPath, mName, mOutside)) then
  begin
    Result := False;
  end
  else if MatchesAny(Excludes, mPath, mName, mOutside) then
  begin
    Result := False;
  end;
end;

class function TAtlasFileMasksHelper.RelativeTo(const ABase, AFileName: string): string;
var
  mBase, mFile: string;
begin
  Result := AFileName;
  if ABase = '' then
  begin
    Exit;
  end;
  mBase := ABase.Replace('/', '\');
  if mBase[Length(mBase)] <> '\' then
  begin
    mBase := mBase + '\';
  end;
  mFile := AFileName.Replace('/', '\');
  if (Length(mFile) > Length(mBase)) and SameText(Copy(mFile, 1, Length(mBase)), mBase) then
  begin
    Result := Copy(mFile, Length(mBase) + 1, MaxInt);
  end;
end;

class function TAtlasFileMasksHelper.DirOf(const AFileName: string): string;
var
  mPos: Integer;
begin
  mPos := AFileName.LastDelimiter('\/');
  if mPos < 0 then
  begin
    Result := '';
  end
  else
  begin
    Result := Copy(AFileName, 1, mPos);
  end;
end;

class function TAtlasFileMasksHelper.BaseDirFrom(const AGroupFile, AProjectFile: string): string;
begin
  Result := DirOf(AGroupFile);
  if Result = '' then
  begin
    Result := DirOf(AProjectFile);
  end;
end;

class function TAtlasFileMasksHelper.ParseOrEmpty(const AText: string): TAtlasFileMasks;
var
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  if not Parse(AText, Result, mError, mDetail) then
  begin
    Result.Includes := nil;
    Result.Excludes := nil;
  end;
end;

end.
