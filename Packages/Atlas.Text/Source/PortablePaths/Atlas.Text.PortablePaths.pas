/// <summary>Übertragbare Pfade: Wurzeln wie $(BDS) einsetzen und auflösen, lange Pfade in der Mitte kürzen.</summary>
/// <remarks>
/// Gemeinsam für Server und Plugin (#3337), rein auf Zeichenketten, ohne Dateisystem und ohne Windows; nur
/// FromEnvironment liest die Umgebungsvariablen des Prozesses:
/// - Collapse ersetzt die längste passende Wurzel aus einer Liste von Variablen (etwa BDS =
///   C:\Program Files (x86)\Embarcadero\Studio\37.0) durch $(Name). Verglichen wird ohne Rücksicht auf
///   Groß- und Kleinschreibung, "/" und "\" gelten gleich, und nur ganze Ordner zählen.
/// - Expand setzt $(Name) wieder ein (auch für Such- und Bibliothekspfade, TProjectPaths.ExpandVariables);
///   UnknownVariable nennt eine Variable, die sich nicht auflösen lässt.
/// - Shorten kürzt lange Pfade für die Anzeige in der Mitte: Wurzel (Laufwerk, \\Rechner\Freigabe oder
///   $(Name)) und erster Ordner vorn, „…“, so viele Ordner vor dem Dateinamen wie passen, etwa
///   C:\Projekte\…\Core\Atlas.Core.Notes.Store.pas oder $(BDS)\…\vcl\Vcl.Controls.pas.
/// - Distinguish stellt gleichnamigen Dateien einer Liste den nächsten Ordner voran, der sie unterscheidet, etwa
///   vcl\Vcl.Controls.pas; liegen gleiche Ordner dazwischen, Haupt\…\Vcl.Controls.pas.</remarks>
unit Atlas.Text.PortablePaths;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  TPortablePaths = class
  public
    /// <summary>APath mit der längsten passenden Wurzel aus AVariables als $(Name) davor, die Trenner von APath
    /// bleiben; ohne passende Wurzel APath unverändert. Variablen ohne Wert zählen nicht.</summary>
    class function Collapse(const APath: string; const AVariables: TArray<TPair<string, string>>): string; static;
    /// <summary>Ersetzt $(Name) durch Werte aus AVariables (ohne Beachtung der Groß-/Kleinschreibung); unbekannte
    /// Namen bleiben stehen.</summary>
    class function Expand(const AText: string; const AVariables: TArray<TPair<string, string>>): string; static;
    /// <summary>Name der ersten Variablen $(Name) in AText, die AVariables nicht kennt; '' wenn alle bekannt sind.
    /// </summary>
    class function UnknownVariable(const AText: string; const AVariables: TArray<TPair<string, string>>): string;
      static;
    /// <summary>Die Umgebungsvariablen ANames mit ihrem Wert; nicht gesetzte fehlen.</summary>
    class function FromEnvironment(const ANames: array of string): TArray<TPair<string, string>>; static;
    /// <summary>Absoluter Pfad mit Laufwerk (C:), UNC oder Wurzel (\ bzw. /) unter Windows und Linux.</summary>
    class function IsAbsolute(const APath: string): Boolean; static;
    /// <summary>Gespeicherter Pfad AStored als Pfad dieses Systems: "/" und "\" als Trenner des Systems, $(Name)
    /// aus AVariables eingesetzt, relativ zu AFolder aufgelöst (absolute bleiben). AUnknown: eine Variable ist
    /// unbekannt, der Pfad behält sie dann und wird nicht aufgelöst (#3335, Lesezeichen in Plugin und Server).
    /// </summary>
    class function Resolve(const AStored, AFolder: string; const AVariables: TArray<TPair<string, string>>;
      out AUnknown: Boolean): string; static;
    /// <summary>APath gekürzt auf höchstens AMaxLength Zeichen: Wurzel und erster Ordner (passt er nicht, nur die
    /// Wurzel), „…“ und so viele Ordner vor dem Dateinamen wie passen; passt nicht einmal der Dateiname, „…“ und das
    /// Ende. Kürzere Pfade und AMaxLength unter 4 lassen APath unverändert.</summary>
    class function Shorten(const APath: string; AMaxLength: Integer): string; static;
    /// <summary>Je Pfad aus APaths der Dateiname, bei gleichnamigen Dateien mit dem nächsten Ordner davor, der sie von
    /// allen anderen unterscheidet („…“ für gleiche Ordner dazwischen). Verglichen wird ohne Rücksicht auf Groß- und
    /// Kleinschreibung und Trenner; dieselbe Datei mehrfach zählt einmal.</summary>
    class function Distinguish(const APaths: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.PathKeys;

const
  /// <summary>Kürzer lässt sich kein Pfad sinnvoll kürzen.</summary>
  cMinShortLength = 4;
  /// <summary>Auslassungszeichen „…“ für den gekürzten Teil.</summary>
  cEllipsis = #$2026;
  /// <summary>Anfang einer Variablen $(Name).</summary>
  cVariableStart = '$(';
  /// <summary>Teil mit dem Rechner in "\\Rechner\Freigabe\…" nach dem Trennen an "\" (davor zwei leere, danach die
  /// Freigabe).</summary>
  cUncServer = 2;
  /// <summary>Erster Ordner nach "\\Rechner\Freigabe" nach dem Trennen an "\".</summary>
  cUncFirstFolder = 4;

/// <summary>APath mit "\" als Trenner, für Vergleiche.</summary>
function Unified(const APath: string): string;
begin
  Result := StringReplace(APath, '/', '\', [rfReplaceAll]);
end;

/// <summary>Länge der Wurzel ARoot in APath (ganze Ordner, ohne Rücksicht auf Groß- und Kleinschreibung und
/// Trenner); 0, wenn APath nicht darunter liegt.</summary>
function RootLength(const APath, ARoot: string): Integer;
var
  mRoot: string;
begin
  mRoot := Unified(ARoot);
  while mRoot.EndsWith('\') do
  begin
    SetLength(mRoot, Length(mRoot) - 1);
  end;
  Result := Length(mRoot);
  if (Result = 0) or (Length(APath) < Result) or not TPathKeys.Same(Copy(APath, 1, Result), mRoot) then
  begin
    Exit(0);
  end;
  // Nur ganze Ordner: danach endet der Pfad oder folgt ein Trenner.
  if (Length(APath) > Result) and not CharInSet(APath[Result + 1], ['\', '/']) then
  begin
    Result := 0;
  end;
end;

class function TPortablePaths.Collapse(const APath: string;
  const AVariables: TArray<TPair<string, string>>): string;
var
  mVariable: TPair<string, string>;
  mLength, mBest: Integer;
begin
  Result := APath;
  mBest := 0;
  for mVariable in AVariables do
  begin
    mLength := RootLength(APath, mVariable.Value);
    if mLength > mBest then
    begin
      mBest := mLength;
      Result := cVariableStart + mVariable.Key + ')' + Copy(APath, mLength + 1, MaxInt);
    end;
  end;
end;

/// <summary>Wert der Variablen AName aus AVariables; False, wenn es sie nicht gibt.</summary>
function TryVariable(const AVariables: TArray<TPair<string, string>>; const AName: string;
  out AValue: string): Boolean;
var
  mVariable: TPair<string, string>;
begin
  for mVariable in AVariables do
  begin
    if SameText(mVariable.Key, AName) then
    begin
      AValue := mVariable.Value;
      Exit(True);
    end;
  end;
  AValue := '';
  Result := False;
end;

/// <summary>Schließende Klammer einer Variablen, die bei AIndex mit "$(" beginnt; 0 ohne.</summary>
function VariableEnd(const AText: string; AIndex: Integer): Integer;
begin
  Result := 0;
  if (AText[AIndex] = '$') and (AIndex < Length(AText)) and (AText[AIndex + 1] = '(') then
  begin
    Result := Pos(')', AText, AIndex + 2);
  end;
end;

class function TPortablePaths.Expand(const AText: string; const AVariables: TArray<TPair<string, string>>): string;
var
  mBuilder: TStringBuilder;
  mIndex, mClose: Integer;
  mValue: string;
begin
  if Pos(cVariableStart, AText) = 0 then
  begin
    Exit(AText);
  end;
  mBuilder := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      mClose := VariableEnd(AText, mIndex);
      if mClose = 0 then
      begin
        mBuilder.Append(AText[mIndex]);
        Inc(mIndex);
        Continue;
      end;
      if not TryVariable(AVariables, Copy(AText, mIndex + 2, mClose - mIndex - 2), mValue) then
      begin
        mValue := Copy(AText, mIndex, mClose - mIndex + 1);
      end;
      mBuilder.Append(mValue);
      mIndex := mClose + 1;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TPortablePaths.UnknownVariable(const AText: string;
  const AVariables: TArray<TPair<string, string>>): string;
var
  mIndex, mClose: Integer;
  mValue: string;
begin
  Result := '';
  mIndex := Pos(cVariableStart, AText);
  while mIndex > 0 do
  begin
    mClose := VariableEnd(AText, mIndex);
    if mClose = 0 then
    begin
      Exit;
    end;
    Result := Copy(AText, mIndex + 2, mClose - mIndex - 2);
    if not TryVariable(AVariables, Result, mValue) then
    begin
      Exit;
    end;
    Result := '';
    mIndex := Pos(cVariableStart, AText, mClose + 1);
  end;
end;

class function TPortablePaths.FromEnvironment(const ANames: array of string): TArray<TPair<string, string>>;
var
  mName, mValue: string;
begin
  Result := nil;
  for mName in ANames do
  begin
    mValue := GetEnvironmentVariable(mName);
    if mValue <> '' then
    begin
      Result := Result + [TPair<string, string>.Create(mName, mValue)];
    end;
  end;
end;

type
  /// <summary>Ein Pfad zerlegt für Shorten: Wurzel, Ordner dazwischen und Dateiname.</summary>
  TPathParts = record
    /// <summary>Trenner der Ausgabe: "/" bei POSIX-Pfaden, sonst "\".</summary>
    Separator: Char;
    /// <summary>Laufwerk, \\Rechner\Freigabe, $(Name), '' bei POSIX-Pfaden oder der erste Teil eines relativen.
    /// </summary>
    Root: string;
    /// <summary>Ordner zwischen Wurzel und Dateiname.</summary>
    Folders: TArray<string>;
    /// <summary>Letzter Teil des Pfads.</summary>
    FileName: string;
    /// <summary>Wurzel ist $(Name): steht selbst für einen Ordner, ohne ersten Ordner dahinter.</summary>
    function RootIsVariable: Boolean;
  end;

function TPathParts.RootIsVariable: Boolean;
begin
  Result := Root.StartsWith(cVariableStart);
end;

/// <summary>APath in Wurzel, Ordner und Dateiname zerlegt; "/" bleibt Trenner nur bei POSIX-Pfaden.</summary>
function PartsOf(const APath: string): TPathParts;
var
  mParts: TArray<string>;
  mFirst: Integer;
begin
  Result := Default(TPathParts);
  Result.Separator := '\';
  if APath.StartsWith('/') then
  begin
    Result.Separator := '/';
  end;
  mParts := Unified(APath).Split(['\']);
  mFirst := 1;
  Result.Root := mParts[0];
  // UNC: \\Rechner\Freigabe ist die Wurzel.
  if APath.StartsWith('\\') and (Length(mParts) > cUncFirstFolder) then
  begin
    Result.Root := '\\' + mParts[cUncServer] + '\' + mParts[cUncServer + 1];
    mFirst := cUncFirstFolder;
  end;
  Result.FileName := mParts[High(mParts)];
  Result.Folders := Copy(mParts, mFirst, Length(mParts) - mFirst - 1);
end;

/// <summary>AHead, „…“ und vom Ende so viele Ordner aus AParts (ab AFirst) und der Dateiname wie in AMaxLength
/// passen; '' wenn nicht einmal Kopf und Dateiname passen oder kein Ordner entfällt.</summary>
function Joined(const AParts: TPathParts; const AHead: string; AFirst, AMaxLength: Integer): string;
var
  mTail, mCandidate: string;
  mIndex: Integer;
begin
  Result := '';
  mTail := AParts.Separator + AParts.FileName;
  if (AFirst > High(AParts.Folders)) or (Length(AHead) + Length(mTail) > AMaxLength) then
  begin
    Exit;
  end;
  for mIndex := High(AParts.Folders) downto AFirst + 1 do
  begin
    mCandidate := AParts.Separator + AParts.Folders[mIndex] + mTail;
    if Length(AHead) + Length(mCandidate) > AMaxLength then
    begin
      Break;
    end;
    mTail := mCandidate;
  end;
  Result := AHead + mTail;
end;

class function TPortablePaths.IsAbsolute(const APath: string): Boolean;
begin
  Result := (APath <> '') and (CharInSet(APath[1], ['\', '/']) or ((Length(APath) >= 2) and (APath[2] = ':')));
end;

class function TPortablePaths.Resolve(const AStored, AFolder: string;
  const AVariables: TArray<TPair<string, string>>; out AUnknown: Boolean): string;
var
  mStored, mPath: string;
begin
  mStored := AStored;
  AUnknown := False;
  if Pos(cVariableStart, mStored) > 0 then
  begin
    AUnknown := UnknownVariable(mStored, AVariables) <> '';
    if not AUnknown then
    begin
      mStored := Expand(mStored, AVariables);
    end;
  end;
  mPath := mStored.Replace('\', PathDelim).Replace('/', PathDelim);
  if AUnknown or IsAbsolute(mStored) or (AFolder = '') then
  begin
    Result := mPath;
  end
  else
  begin
    Result := ExpandFileName(IncludeTrailingPathDelimiter(AFolder) + mPath);
  end;
end;

/// <summary>Zahl gleicher Teile von A und B vom Ende her, ohne Rücksicht auf Groß- und Kleinschreibung.</summary>
function EqualTail(const A, B: TArray<string>): Integer;
begin
  Result := 0;
  while (Result < Length(A)) and (Result < Length(B)) and SameText(A[High(A) - Result], B[High(B) - Result]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>So viele Teile vom Ende des Pfads AIndex aus APaths (an "\" zerlegt) unterscheiden ihn von allen
/// anderen; 1 = der Dateiname reicht.</summary>
function DistinctTail(const APaths: TArray<TArray<string>>; AIndex: Integer): Integer;
var
  mParts, mOther: TArray<string>;
  mEqual: Integer;
begin
  Result := 1;
  mParts := APaths[AIndex];
  for mOther in APaths do
  begin
    mEqual := EqualTail(mParts, mOther);
    // Dieselbe Datei (auch der Eintrag selbst) unterscheidet nichts.
    if (mEqual >= Result) and not ((mEqual = Length(mParts)) and (mEqual = Length(mOther))) then
    begin
      Result := mEqual + 1;
    end;
  end;
  if Result > Length(mParts) then
  begin
    Result := Length(mParts);
  end;
end;

class function TPortablePaths.Distinguish(const APaths: TArray<string>): TArray<string>;
var
  mPaths: TArray<TArray<string>>;
  mParts: TArray<string>;
  mIndex, mCount: Integer;
  mSeparator: string;
begin
  Result := nil;
  SetLength(mPaths, Length(APaths));
  for mIndex := 0 to High(APaths) do
  begin
    mPaths[mIndex] := Unified(APaths[mIndex]).Split(['\']);
  end;
  SetLength(Result, Length(APaths));
  for mIndex := 0 to High(APaths) do
  begin
    if APaths[mIndex] = '' then
    begin
      Continue;
    end;
    mParts := mPaths[mIndex];
    mCount := DistinctTail(mPaths, mIndex);
    Result[mIndex] := mParts[High(mParts)];
    if mCount = 1 then
    begin
      Continue;
    end;
    mSeparator := PartsOf(APaths[mIndex]).Separator;
    if mCount > 2 then
    begin
      Result[mIndex] := cEllipsis + mSeparator + Result[mIndex];
    end;
    Result[mIndex] := mParts[Length(mParts) - mCount] + mSeparator + Result[mIndex];
  end;
end;

class function TPortablePaths.Shorten(const APath: string; AMaxLength: Integer): string;
var
  mParts: TPathParts;
  mHead: string;
begin
  Result := APath;
  if (AMaxLength < cMinShortLength) or (Length(Result) <= AMaxLength) then
  begin
    Exit;
  end;
  mParts := PartsOf(APath);
  mHead := mParts.Root + mParts.Separator;
  // Zuerst mit erstem Ordner, dann nur mit der Wurzel.
  if not mParts.RootIsVariable and (Length(mParts.Folders) > 1) then
  begin
    Result := Joined(mParts, mHead + mParts.Folders[0] + mParts.Separator + cEllipsis, 1, AMaxLength);
  end
  else
  begin
    Result := '';
  end;
  if Result = '' then
  begin
    Result := Joined(mParts, mHead + cEllipsis, 0, AMaxLength);
  end;
  if Result = '' then
  begin
    Result := cEllipsis + Copy(APath, Length(APath) - AMaxLength + 2, MaxInt);
  end;
end;

end.
