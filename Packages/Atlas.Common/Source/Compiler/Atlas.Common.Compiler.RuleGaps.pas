/// <summary>Findet Regellücken (#3933): Compilermeldungen, zu denen der letzte Prüflauf keinen passenden Atlas-Befund
/// hat.</summary>
/// <remarks>
/// Regellücken (#3933): Compilermeldungen eines Delphi-Baus, zu denen der letzte Prüflauf keinen passenden
/// Atlas-Befund hat. Eine Meldung gilt als gedeckt, wenn ein Befund derselben Datei (verglichen wird der Dateiname
/// ohne Pfad, ohne Groß- und Kleinschreibung) von einer Regel stammt, die die Meldung vorwegnimmt
/// (TCompilerExplanation.Rules: Fallen und "compilerCodes" des Regelkatalogs, dieselbe Abbildung wie
/// explain_compiler_message), und höchstens cLineWindow Zeilen von der Meldung entfernt liegt; ist die Stelle seit
/// dem Bau verschoben (LineNow), zählt auch die neue Zeile. W1035 setzt dcc an das Ende der Funktion, Atlas an ihren
/// Kopf: Dort zählt auch der Kopf (RoutineLine). W1201 bis W1208 nennen gar nicht die Zeile des Kommentars; hier deckt
/// jeder Befund der Regel in der Datei. Codes ohne Regel sind immer Lücken. Keine Lücken: Folgefehler, Meldungen ohne
/// Datei und die Codes in cExemptCodes, aus denen nie eine Regel werden kann (fehlende Dateien, Units und Packages im
/// Suchpfad, Ausgabe nicht schreibbar, Fehler in einer anderen Unit).
///
/// Der Speicher hält Lücken cKeepDays Tage. Meldet ein neuer Bau einen Code in einer Datei, ersetzen seine Lücken alle
/// gespeicherten desselben Codes in dieser Datei (Merge), auch wenn jetzt eine Regel die Meldung deckt: Sonst zählte
/// eine Meldung nach jeder verschobenen Zeile noch einmal, und erledigte Lücken blieben stehen. Groups fasst je Code
/// zusammen (Dialog „Atlas-Regellücken“). Datumsangaben in UTC. Die Unit liest weder Dateien noch sendet sie etwas;
/// Befunde und Erklärungen liefert der Aufrufer.</remarks>
unit Atlas.Common.Compiler.RuleGaps;

interface

uses
  Atlas.Common.Compiler.Explain;

type
  /// <summary>Befund des Prüflaufs; Line ab 1.</summary>
  TRuleGapFinding = record
    FileName: string;
    Line: Integer;
    RuleId: string;
  end;

  /// <summary>Compilermeldung ohne passenden Befund; Line ab 1, Date in UTC.</summary>
  TRuleGap = record
    Code: string;
    Text: string;
    FileName: string;
    /// <summary>Zeile der Stelle beim Abgleich: die der Meldung oder, wenn sie seit dem Bau verschoben war, die neue.
    /// </summary>
    Line: Integer;
    /// <summary>Text dieser Zeile ohne Einrückung; '' ohne Quelltext.</summary>
    Snippet: string;
    /// <summary>Delphi-Version des Baus als Produktnummer, z. B. "13"; '' = unbekannt.</summary>
    DelphiVersion: string;
    Date: TDateTime;
  end;

  /// <summary>Lücken eines Codes; Last, DelphiVersion und Example aus der jüngsten.</summary>
  TRuleGapGroup = record
    Code: string;
    Count: Integer;
    Last: TDateTime;
    DelphiVersion: string;
    Example: string;
    /// <summary>Die Lücken, die jüngste zuerst, bei gleichem Datum nach Datei, Zeile und Text.</summary>
    Gaps: TArray<TRuleGap>;
  end;

  /// <summary>Ein Code in einer Datei: So viel ersetzt ein neuer Bau im Speicher.</summary>
  TRuleGapFileCode = record
    Code: string;
    FileName: string;
  end;

  TRuleGaps = class
  public const
    cLineWindow = 2;
    cKeepDays = 90;
  public
    /// <summary>Lücken zu AExplanations (eine je Meldung des Baus, TCompilerExplainer.Explain) gegen AFindings des
    /// letzten Prüflaufs; ADelphiVersion ("13" oder BDS "37.0") und ADate (UTC) tragen alle Lücken. Dieselbe Meldung an
    /// derselben Stelle zählt einmal.</summary>
    class function Compare(const AExplanations: TArray<TCompilerExplanation>; const AFindings: TArray<TRuleGapFinding>;
      const ADelphiVersion: string; ADate: TDateTime): TArray<TRuleGap>; static;
    /// <summary>AExplanation als Lücke, ohne Vergleich.</summary>
    class function GapOf(const AExplanation: TCompilerExplanation; const ADelphiVersion: string; ADate: TDateTime):
      TRuleGap; static;
    /// <summary>Kann ein Befund AExplanation decken? Nur mit Regel, mit Datei und ohne Vorgänger; sonst braucht
    /// Compare die Befunde der Datei nicht.</summary>
    class function NeedsFindings(const AExplanation: TCompilerExplanation): Boolean; static;
    /// <summary>Codes und Dateien der Meldungen, die Compare mit den Befunden vergleicht, gedeckt oder nicht; je Code
    /// und Datei ein Eintrag.</summary>
    class function Compared(const AExplanations: TArray<TCompilerExplanation>): TArray<TRuleGapFileCode>; static;
    /// <summary>AStored ohne die Lücken, die älter als cKeepDays Tage vor ANow (UTC) sind, und ohne die, deren Code
    /// ACompared oder ANew in derselben Datei nennt; dahinter ANew. ACompared (Compared des Baus) nimmt so auch Lücken
    /// mit, die inzwischen eine Regel deckt.</summary>
    class function Merge(const AStored, ANew: TArray<TRuleGap>; const ACompared: TArray<TRuleGapFileCode>;
      ANow: TDateTime): TArray<TRuleGap>; static;
    /// <summary>AGaps ohne die Lücken an den Stellen ASites (Code, Datei, Zeile und Text); eine Stelle ohne Datei nimmt
    /// alle Lücken ihres Codes mit.</summary>
    class function Without(const AGaps: TArray<TRuleGap>; const ASites: TArray<TRuleGap>): TArray<TRuleGap>; static;
    /// <summary>Gruppen je Code, nach Anzahl absteigend, bei gleicher Anzahl nach Code.</summary>
    class function Groups(const AGaps: TArray<TRuleGap>): TArray<TRuleGapGroup>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Text.Uris,
  Atlas.Common.Projects.DelphiVersions;

const
  // Fehlende Dateien, Units oder Pakete im Suchpfad und nicht schreibbare Ausgabe: Sache der Umgebung, nie einer
  // Prüfregel. F2063 sagt nur, dass eine benutzte Unit nicht übersetzt; deren Fehler hat eine eigene Meldung.
  cExemptCodes: array[0..6] of string = ('F1026', 'F1027', 'F2039', 'F2063', 'F2613', 'E1026', 'E2202');
  // Meldungen zu XML-Kommentaren: dcc nennt eine Zeile irgendwo hinter der Deklaration, oft hinter dem Dateiende
  // (Tests/Compilermeldungen, Fälle W1204 bis W1208). W1033 (implizit importierte Unit) meldet dcc am Ende der .dpk.
  cFileWideCodes: array[0..8] of string = ('W1033', 'W1201', 'W1202', 'W1203', 'W1204', 'W1205', 'W1206', 'W1207',
    'W1208');

type
  /// <summary>Zeilen der Befunde je Datei und Regel ("datei|regel", klein).</summary>
  TFindingLines = TObjectDictionary<string, TList<Integer>>;

function FindingKey(const AFileName, ARuleId: string): string;
begin
  Result := LowerCase(TTextUris.FileNameOf(AFileName) + '|' + ARuleId);
end;

/// <summary>Schlüssel für Code und Datei (voller Pfad).</summary>
function CodeFileKey(const ACode, AFileName: string): string;
begin
  Result := LowerCase(ACode) + '|' + TPathKeys.KeyOf(AFileName);
end;

/// <summary>Schlüssel für die Stelle: Code, Datei, Zeile und Text.</summary>
function SiteKey(const AGap: TRuleGap): string;
begin
  Result := Format('%s|%d|%s', [CodeFileKey(AGap.Code, AGap.FileName), AGap.Line, AGap.Text]);
end;

/// <summary>Schlüssel für den Code allein.</summary>
function CodeKey(const ACode: string): string;
begin
  Result := UpperCase(ACode);
end;

/// <summary>Schlüssel dessen, was TRuleGaps.Without zu AGap entfernt: die Stelle, ohne Datei der ganze Code.</summary>
function DropKey(const AGap: TRuleGap): string;
begin
  if AGap.FileName = '' then
  begin
    Result := CodeKey(AGap.Code);
  end
  else
  begin
    Result := SiteKey(AGap);
  end;
end;

function LinesOf(const AFindings: TArray<TRuleGapFinding>): TFindingLines;
var
  mFinding: TRuleGapFinding;
  mKey: string;
  mLines: TList<Integer>;
begin
  Result := TFindingLines.Create([doOwnsValues]);
  for mFinding in AFindings do
  begin
    mKey := FindingKey(mFinding.FileName, mFinding.RuleId);
    if not Result.TryGetValue(mKey, mLines) then
    begin
      mLines := TList<Integer>.Create;
      Result.Add(mKey, mLines);
    end;
    mLines.Add(mFinding.Line);
  end;
end;

/// <summary>Liegt ALine höchstens cLineWindow Zeilen von AAnchor entfernt? AAnchor 0 = keiner.</summary>
function IsNear(ALine, AAnchor: Integer): Boolean;
begin
  Result := (AAnchor > 0) and (Abs(ALine - AAnchor) <= TRuleGaps.cLineWindow);
end;

/// <summary>Deckt ein Befund in einer der ALines die Meldung: an ihrer Zeile, an der verschobenen oder am Kopf ihrer
/// Funktion; bei Codes ohne brauchbare Zeile jeder.</summary>
function CoversAny(ALines: TList<Integer>; const AExplanation: TCompilerExplanation): Boolean;
var
  mLine: Integer;
begin
  Result := MatchText(AExplanation.Message.Code, cFileWideCodes);
  for mLine in ALines do
  begin
    Result := Result or IsNear(mLine, AExplanation.Message.Line) or IsNear(mLine, AExplanation.LineNow) or
      IsNear(mLine, AExplanation.RoutineLine);
  end;
end;

function IsCovered(const AExplanation: TCompilerExplanation; AFindings: TFindingLines): Boolean;
var
  mRule: string;
  mLines: TList<Integer>;
begin
  Result := False;
  for mRule in AExplanation.Rules do
  begin
    if AFindings.TryGetValue(FindingKey(AExplanation.Message.FileName, mRule), mLines) and
      CoversAny(mLines, AExplanation) then
    begin
      Exit(True);
    end;
  end;
end;

function IsCandidate(const AExplanation: TCompilerExplanation): Boolean;
begin
  Result := (AExplanation.Message.FileName <> '') and (AExplanation.FollowUpOf = '') and
    not MatchText(AExplanation.Message.Code, cExemptCodes);
end;

/// <summary>Neueste zuerst; alle Lücken eines Baus tragen dasselbe Datum, dann nach Datei, Zeile und Text (Sort ist
/// nicht stabil).</summary>
function CompareGaps(const ALeft, ARight: TRuleGap): Integer;
begin
  Result := CompareValue(ARight.Date, ALeft.Date);
  if Result = 0 then
  begin
    Result := CompareText(ALeft.FileName, ARight.FileName);
  end;
  if Result = 0 then
  begin
    Result := CompareValue(ALeft.Line, ARight.Line);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Text, ARight.Text);
  end;
end;

procedure SortByCount(var AGroups: TArray<TRuleGapGroup>);
begin
  TArray.Sort<TRuleGapGroup>(AGroups, TComparer<TRuleGapGroup>.Construct(
    function(const ALeft, ARight: TRuleGapGroup): Integer
    begin
      Result := ARight.Count - ALeft.Count;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Code, ARight.Code);
      end;
    end));
end;

function GroupOf(AGaps: TList<TRuleGap>): TRuleGapGroup;
begin
  AGaps.Sort(TComparer<TRuleGap>.Construct(CompareGaps));
  Result.Gaps := AGaps.ToArray;
  Result.Code := Result.Gaps[0].Code;
  Result.Count := Length(Result.Gaps);
  Result.Last := Result.Gaps[0].Date;
  Result.DelphiVersion := Result.Gaps[0].DelphiVersion;
  Result.Example := Result.Gaps[0].Text;
end;

{ TRuleGaps }

class function TRuleGaps.Compare(const AExplanations: TArray<TCompilerExplanation>;
  const AFindings: TArray<TRuleGapFinding>; const ADelphiVersion: string; ADate: TDateTime): TArray<TRuleGap>;
var
  mLines: TFindingLines;
  mSites: TDictionary<string, Boolean>;
  mExplanation: TCompilerExplanation;
  mGap: TRuleGap;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AExplanations));
  mCount := 0;
  mSites := nil;
  mLines := LinesOf(AFindings);
  try
    mSites := TDictionary<string, Boolean>.Create;
    for mExplanation in AExplanations do
    begin
      mGap := GapOf(mExplanation, ADelphiVersion, ADate);
      if IsCandidate(mExplanation) and not IsCovered(mExplanation, mLines) and mSites.TryAdd(SiteKey(mGap), True) then
      begin
        Result[mCount] := mGap;
        Inc(mCount);
      end;
    end;
  finally
    mSites.Free;
    mLines.Free;
  end;
  SetLength(Result, mCount);
end;

class function TRuleGaps.GapOf(const AExplanation: TCompilerExplanation; const ADelphiVersion: string;
  ADate: TDateTime): TRuleGap;
begin
  Result.Code := AExplanation.Message.Code;
  Result.Text := AExplanation.Message.Text;
  Result.FileName := AExplanation.Message.FileName;
  Result.Line := AExplanation.Message.Line;
  if AExplanation.LineNow > 0 then
  begin
    Result.Line := AExplanation.LineNow;
  end;
  Result.Snippet := AExplanation.SourceLine;
  Result.DelphiVersion := TDelphiVersions.ProductNumber(ADelphiVersion);
  Result.Date := ADate;
end;

class function TRuleGaps.NeedsFindings(const AExplanation: TCompilerExplanation): Boolean;
begin
  Result := IsCandidate(AExplanation) and (AExplanation.Rules <> nil);
end;

class function TRuleGaps.Compared(const AExplanations: TArray<TCompilerExplanation>): TArray<TRuleGapFileCode>;
var
  mKeys: TDictionary<string, Boolean>;
  mExplanation: TCompilerExplanation;
  mFileCode: TRuleGapFileCode;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AExplanations));
  mCount := 0;
  mKeys := TDictionary<string, Boolean>.Create;
  try
    for mExplanation in AExplanations do
    begin
      mFileCode.Code := mExplanation.Message.Code;
      mFileCode.FileName := mExplanation.Message.FileName;
      if IsCandidate(mExplanation) and mKeys.TryAdd(CodeFileKey(mFileCode.Code, mFileCode.FileName), True) then
      begin
        Result[mCount] := mFileCode;
        Inc(mCount);
      end;
    end;
  finally
    mKeys.Free;
  end;
  SetLength(Result, mCount);
end;

class function TRuleGaps.Merge(const AStored, ANew: TArray<TRuleGap>; const ACompared: TArray<TRuleGapFileCode>;
  ANow: TDateTime): TArray<TRuleGap>;
var
  mReplaced: TDictionary<string, Boolean>;
  mFileCode: TRuleGapFileCode;
  mGap: TRuleGap;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AStored) + Length(ANew));
  mCount := 0;
  mReplaced := TDictionary<string, Boolean>.Create;
  try
    for mFileCode in ACompared do
    begin
      mReplaced.AddOrSetValue(CodeFileKey(mFileCode.Code, mFileCode.FileName), True);
    end;
    for mGap in ANew do
    begin
      mReplaced.AddOrSetValue(CodeFileKey(mGap.Code, mGap.FileName), True);
    end;
    for mGap in AStored do
    begin
      if (mGap.Date >= ANow - cKeepDays) and not mReplaced.ContainsKey(CodeFileKey(mGap.Code, mGap.FileName)) then
      begin
        Result[mCount] := mGap;
        Inc(mCount);
      end;
    end;
  finally
    mReplaced.Free;
  end;
  for mGap in ANew do
  begin
    Result[mCount] := mGap;
    Inc(mCount);
  end;
  SetLength(Result, mCount);
end;

class function TRuleGaps.Without(const AGaps: TArray<TRuleGap>; const ASites: TArray<TRuleGap>): TArray<TRuleGap>;
var
  mDropped: TDictionary<string, Boolean>;
  mGap: TRuleGap;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AGaps));
  mCount := 0;
  mDropped := TDictionary<string, Boolean>.Create;
  try
    for mGap in ASites do
    begin
      mDropped.AddOrSetValue(DropKey(mGap), True);
    end;
    for mGap in AGaps do
    begin
      if not mDropped.ContainsKey(DropKey(mGap)) and not mDropped.ContainsKey(CodeKey(mGap.Code)) then
      begin
        Result[mCount] := mGap;
        Inc(mCount);
      end;
    end;
  finally
    mDropped.Free;
  end;
  SetLength(Result, mCount);
end;

class function TRuleGaps.Groups(const AGaps: TArray<TRuleGap>): TArray<TRuleGapGroup>;
var
  mByCode: TObjectDictionary<string, TList<TRuleGap>>;
  mGap: TRuleGap;
  mGaps: TList<TRuleGap>;
  mCount: Integer;
begin
  Result := nil;
  mByCode := TObjectDictionary<string, TList<TRuleGap>>.Create([doOwnsValues]);
  try
    for mGap in AGaps do
    begin
      if not mByCode.TryGetValue(CodeKey(mGap.Code), mGaps) then
      begin
        mGaps := TList<TRuleGap>.Create;
        mByCode.Add(CodeKey(mGap.Code), mGaps);
      end;
      mGaps.Add(mGap);
    end;
    SetLength(Result, mByCode.Count);
    mCount := 0;
    for mGaps in mByCode.Values do
    begin
      Result[mCount] := GroupOf(mGaps);
      Inc(mCount);
    end;
  finally
    mByCode.Free;
  end;
  SortByCount(Result);
end;

end.
