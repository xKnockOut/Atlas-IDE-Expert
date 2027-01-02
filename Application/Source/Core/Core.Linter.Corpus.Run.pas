/// <summary>Ergebnis eines Korpuslaufs (#3857): Ablage als JSON und Vergleich je Regel mit dem Vorlauf.</summary>
/// <remarks>
/// Ablage (Format 1, Zeilen ab 1, Datum ISO 8601 in UTC), nur Zählungen und Fundstellen, keine Quelltexte und keine
/// Meldungstexte der fremden Projekte:
///   {"format": 1, "date": "…", "parallel": 4, "milliseconds": 408000, "projects": [
///     {"name": "jvcl", "units": 812, "milliseconds": 130000, "error": "", "withoutIndex": false,
///      "findings": [{"file": "run/JvA.pas", "line": 12, "rule": "unused-variable"}]}]}
/// Scheiterte ein Projekt, steht statt seiner in der Ablage der letzte gute Stand (KeepFailed) mit "keptFrom", dem
/// Datum seines Laufs: Sonst verglich der nächste Lauf mit nichts und meldete dessen Regeln als neu.
///
/// Compare zählt je Regel die Treffer jetzt und im Vorlauf; Regeln mit Treffern nur jetzt sind neu, nur im Vorlauf
/// weggefallen. Dafür zählen nur Projekte, die in beiden Läufen ohne Fehler geprüft wurden: Der Vergleich soll zeigen,
/// was sich an den Regeln geändert hat, nicht, dass ein Projekt fehlt. Die übrigen nennt SkippedProjects. Ebenso zählt
/// nicht, wer nur in einem der Läufe einen Symbolindex hatte (IndexChangedProjects). Treffer nicht verglichener
/// Projekte stehen nur in Current. Sortiert nach Treffern jetzt (absteigend), dann nach Regel.</remarks>
unit Core.Linter.Corpus.Run;

interface

uses
  Core.Linter.Corpus.List;

type
  /// <summary>Ergebnis eines Projekts.</summary>
  TCorpusProjectRun = record
    Name: string;
    /// <summary>Geprüfte Dateien.</summary>
    Units: Integer;
    /// <summary>Geprüft ohne Symbolindex, weil kein Projekt gefunden wurde: Regeln, die ihn brauchen, melden nichts.
    /// </summary>
    WithoutIndex: Boolean;
    Milliseconds: Int64;
    /// <summary>Grund, wenn Kopie oder Prüfung scheiterte; sonst ''.</summary>
    Error: string;
    Findings: TArray<TCorpusFinding>;
    /// <summary>Nur in einer Ablage: Zeitpunkt (UTC) des früheren Laufs, aus dem der Stand stammt, weil das Projekt
    /// seitdem scheiterte; 0 = aus diesem Lauf.</summary>
    KeptFrom: TDateTime;
  end;

  /// <summary>Ergebnis eines Korpuslaufs.</summary>
  TCorpusRun = record
    /// <summary>Zeitpunkt in UTC.</summary>
    Date: TDateTime;
    Parallel: Integer;
    /// <summary>Dauer des ganzen Laufs.</summary>
    Milliseconds: Int64;
    Projects: TArray<TCorpusProjectRun>;
  end;

  /// <summary>Treffer einer Regel jetzt und im Vorlauf.</summary>
  TCorpusRuleCount = record
    RuleId: string;
    /// <summary>Alle Treffer dieses Laufs.</summary>
    Current: Integer;
    /// <summary>Davon die in Projekten, die sich vergleichen lassen; ohne Vorlauf alle.</summary>
    Compared: Integer;
    /// <summary>Treffer des Vorlaufs in denselben Projekten.</summary>
    Before: Integer;
    /// <summary>Compared - Before.</summary>
    function Delta: Integer;
  end;

  /// <summary>Vergleich mit dem Vorlauf.</summary>
  TCorpusComparison = record
    HasPrevious: Boolean;
    Rules: TArray<TCorpusRuleCount>;
    /// <summary>Regeln mit Treffern nur in diesem Lauf (nur mit Vorlauf, nur verglichene Projekte).</summary>
    NewRules: TArray<string>;
    /// <summary>Regeln mit Treffern nur im Vorlauf (nur verglichene Projekte).</summary>
    DroppedRules: TArray<string>;
    /// <summary>Projekte, die in einem der beiden Läufe fehlen oder scheiterten und deshalb nicht zählen.</summary>
    SkippedProjects: TArray<string>;
    /// <summary>Projekte, die nur in einem der Läufe einen Symbolindex hatten und deshalb nicht zählen: Die Regeln, die
    /// ihn brauchen, erschienen sonst alle als neu bzw. weggefallen.</summary>
    IndexChangedProjects: TArray<string>;
    /// <summary>Verglichene Projekte, deren Stand im Vorlauf aus einem früheren stammt, je "Name (yyyy-mm-dd)".
    /// </summary>
    OlderProjects: TArray<string>;
  end;

  TCorpusRuns = class
  public const
    cFormat = 1;
  public
    /// <summary>Lauf als JSON wie im Kopf der Unit.</summary>
    class function Json(const ARun: TCorpusRun): string; static;
    /// <summary>Lauf aus AJson; False bei anderem Inhalt oder Format.</summary>
    class function Parse(const AJson: string; out ARun: TCorpusRun): Boolean; static;
    /// <summary>Vergleich je Regel über die Projekte, die in beiden Läufen ohne Fehler sind; mit AHasPrevious = False
    /// zählt APrevious nicht.</summary>
    class function Compare(const ARun, APrevious: TCorpusRun; AHasPrevious: Boolean): TCorpusComparison; static;
    /// <summary>ARun für die Ablage: Statt jedes gescheiterten Projekts der letzte gute Stand aus der bisherigen Ablage
    /// AStored, mit KeptFrom; ohne einen bleibt der Fehler.</summary>
    class function KeepFailed(const ARun, AStored: TCorpusRun): TCorpusRun; static;
    /// <summary>Befunde aller Projekte in ihrer Reihenfolge.</summary>
    class function Findings(const ARun: TCorpusRun): TArray<TCorpusFinding>; static;
    /// <summary>Geprüfte Dateien aller Projekte.</summary>
    class function Units(const ARun: TCorpusRun): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json;

function TCorpusRuleCount.Delta: Integer;
begin
  Result := Compared - Before;
end;

function FindingJson(const AFinding: TCorpusFinding): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'file', AFinding.FileName);
  TJsonBuild.AddNumber(Result, 'line', AFinding.Line);
  TJsonBuild.AddText(Result, 'rule', AFinding.RuleId);
end;

function ProjectJson(const AProject: TCorpusProjectRun): TJSONObject;
var
  mItems: TJSONArray;
  mFinding: TCorpusFinding;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'name', AProject.Name);
  TJsonBuild.AddNumber(Result, 'units', AProject.Units);
  TJsonBuild.AddNumber(Result, 'milliseconds', AProject.Milliseconds);
  TJsonBuild.AddText(Result, 'error', AProject.Error);
  TJsonBuild.AddFlag(Result, 'withoutIndex', AProject.WithoutIndex);
  if AProject.KeptFrom <> 0 then
  begin
    TJsonBuild.AddText(Result, 'keptFrom', TJsonBuild.IsoTime(AProject.KeptFrom));
  end;
  mItems := TJSONArray.Create;
  Result.AddPair('findings', mItems);
  for mFinding in AProject.Findings do
  begin
    mItems.AddElement(FindingJson(mFinding));
  end;
end;

function ProjectOf(AObject: TJSONObject): TCorpusProjectRun;
var
  mItem: TJSONObject;
  mFinding: TCorpusFinding;
begin
  Result := Default(TCorpusProjectRun);
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.Units := TJsonRead.IntOr(AObject, 'units', 0);
  Result.Milliseconds := TJsonRead.Int64Or(AObject, 'milliseconds', 0);
  Result.Error := TJsonRead.Text(AObject, 'error');
  Result.WithoutIndex := TJsonRead.Flag(AObject, 'withoutIndex');
  Result.KeptFrom := TJsonRead.IsoTime(AObject, 'keptFrom', True);
  mFinding.Project := Result.Name;
  for mItem in TJsonRead.Objects(AObject, 'findings') do
  begin
    mFinding.FileName := TJsonRead.Text(mItem, 'file');
    mFinding.Line := TJsonRead.IntOr(mItem, 'line', 0);
    mFinding.RuleId := TJsonRead.Text(mItem, 'rule');
    Result.Findings := Result.Findings + [mFinding];
  end;
end;

/// <summary>Projekte von ARun ohne Fehler, je Name (klein) die Stelle in ARun.Projects.</summary>
function CheckedProjects(const ARun: TCorpusRun): TDictionary<string, Integer>;
var
  mIndex: Integer;
begin
  Result := TDictionary<string, Integer>.Create;
  for mIndex := 0 to High(ARun.Projects) do
  begin
    if ARun.Projects[mIndex].Error = '' then
    begin
      Result.AddOrSetValue(LowerCase(ARun.Projects[mIndex].Name), mIndex);
    end;
  end;
end;

/// <summary>Zählt je Befund in AFindings ACurrent, ACompared und ABefore zu seiner Regel (Name wie im Befund).</summary>
procedure CountInto(ACounts: TDictionary<string, TCorpusRuleCount>; const AFindings: TArray<TCorpusFinding>;
  ACurrent, ACompared, ABefore: Integer);
var
  mFinding: TCorpusFinding;
  mCount: TCorpusRuleCount;
begin
  for mFinding in AFindings do
  begin
    if not ACounts.TryGetValue(mFinding.RuleId, mCount) then
    begin
      mCount := Default(TCorpusRuleCount);
      mCount.RuleId := mFinding.RuleId;
    end;
    Inc(mCount.Current, ACurrent);
    Inc(mCount.Compared, ACompared);
    Inc(mCount.Before, ABefore);
    ACounts.AddOrSetValue(mFinding.RuleId, mCount);
  end;
end;

function CompareCounts(const ALeft, ARight: TCorpusRuleCount): Integer;
begin
  Result := ARight.Current - ALeft.Current;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.RuleId, ARight.RuleId);
  end;
end;

/// <summary>Kennen beide Läufe das Projekt AName ohne Fehler?</summary>
function IsShared(ANow, ABefore: TDictionary<string, Integer>; const AName: string): Boolean;
begin
  Result := ANow.ContainsKey(LowerCase(AName)) and ABefore.ContainsKey(LowerCase(AName));
end;

/// <summary>Zählt die Projekte beider Läufe in ACounts, den Vorlauf nur, soweit er sich vergleichen lässt.</summary>
procedure CountRuns(ACounts: TDictionary<string, TCorpusRuleCount>; const ARun, APrevious: TCorpusRun;
  ANow, ABefore: TDictionary<string, Integer>);
var
  mProject: TCorpusProjectRun;
begin
  for mProject in ARun.Projects do
  begin
    CountInto(ACounts, mProject.Findings, 1, Ord(IsShared(ANow, ABefore, mProject.Name)), 0);
  end;
  for mProject in APrevious.Projects do
  begin
    if IsShared(ANow, ABefore, mProject.Name) then
    begin
      CountInto(ACounts, mProject.Findings, 0, 0, 1);
    end;
  end;
end;

/// <summary>Projekte beider Läufe, die sich nicht vergleichen lassen, jedes einmal.</summary>
function SkippedProjects(const ARun, APrevious: TCorpusRun; ANow, ABefore: TDictionary<string, Integer>):
  TArray<string>;
var
  mProject: TCorpusProjectRun;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mProject in ARun.Projects + APrevious.Projects do
    begin
      if not IsShared(ANow, ABefore, mProject.Name) and not mSeen.ContainsKey(LowerCase(mProject.Name)) then
      begin
        mSeen.Add(LowerCase(mProject.Name), True);
        Result := Result + [mProject.Name];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Nimmt Projekte beider Läufe, die nur in einem von ihnen einen Symbolindex hatten, aus ANow und ABefore;
/// ihre Namen in der Reihenfolge von ARun.</summary>
function TakeIndexChanged(const ARun, APrevious: TCorpusRun; ANow, ABefore: TDictionary<string, Integer>):
  TArray<string>;
var
  mProject: TCorpusProjectRun;
begin
  Result := nil;
  for mProject in ARun.Projects do
  begin
    if IsShared(ANow, ABefore, mProject.Name) and
      (mProject.WithoutIndex <> APrevious.Projects[ABefore[LowerCase(mProject.Name)]].WithoutIndex) then
    begin
      ANow.Remove(LowerCase(mProject.Name));
      ABefore.Remove(LowerCase(mProject.Name));
      Result := Result + [mProject.Name];
    end;
  end;
end;

/// <summary>Verglichene Projekte mit einem Stand aus einem Lauf vor APrevious, je "Name (yyyy-mm-dd)".</summary>
function OlderProjects(const APrevious: TCorpusRun; ANow: TDictionary<string, Integer>): TArray<string>;
var
  mProject: TCorpusProjectRun;
begin
  Result := nil;
  for mProject in APrevious.Projects do
  begin
    if (mProject.KeptFrom <> 0) and ANow.ContainsKey(LowerCase(mProject.Name)) then
    begin
      Result := Result + [Format('%s (%s)', [mProject.Name, FormatDateTime('yyyy-mm-dd', mProject.KeptFrom)])];
    end;
  end;
end;

/// <summary>Zeilen je Regel, sortiert.</summary>
function RuleCounts(ACounts: TDictionary<string, TCorpusRuleCount>): TArray<TCorpusRuleCount>;
begin
  Result := ACounts.Values.ToArray;
  TArray.Sort<TCorpusRuleCount>(Result, TComparer<TCorpusRuleCount>.Construct(CompareCounts));
end;

/// <summary>Regeln aus AComparison.Rules, die nur in einem der Läufe Treffer haben, nach NewRules und DroppedRules.
/// </summary>
procedure AddChangedRules(var AComparison: TCorpusComparison);
var
  mCount: TCorpusRuleCount;
begin
  for mCount in AComparison.Rules do
  begin
    if (mCount.Compared > 0) and (mCount.Before = 0) then
    begin
      AComparison.NewRules := AComparison.NewRules + [mCount.RuleId];
    end
    else if (mCount.Compared = 0) and (mCount.Before > 0) then
    begin
      AComparison.DroppedRules := AComparison.DroppedRules + [mCount.RuleId];
    end;
  end;
end;

{ TCorpusRuns }

class function TCorpusRuns.Json(const ARun: TCorpusRun): string;
var
  mRoot: TJSONObject;
  mItems: TJSONArray;
  mProject: TCorpusProjectRun;
begin
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'format', cFormat);
  TJsonBuild.AddText(mRoot, 'date', TJsonBuild.IsoTime(ARun.Date));
  TJsonBuild.AddNumber(mRoot, 'parallel', ARun.Parallel);
  TJsonBuild.AddNumber(mRoot, 'milliseconds', ARun.Milliseconds);
  mItems := TJSONArray.Create;
  mRoot.AddPair('projects', mItems);
  for mProject in ARun.Projects do
  begin
    mItems.AddElement(ProjectJson(mProject));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TCorpusRuns.Parse(const AJson: string; out ARun: TCorpusRun): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  ARun := Default(TCorpusRun);
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TJsonRead.IntOr(mRoot, 'format', 0) = cFormat;
    if not Result then
    begin
      Exit;
    end;
    ARun.Date := TJsonRead.IsoTime(mRoot, 'date', True);
    ARun.Parallel := TJsonRead.IntOr(mRoot, 'parallel', 0);
    ARun.Milliseconds := TJsonRead.Int64Or(mRoot, 'milliseconds', 0);
    for mItem in TJsonRead.Objects(mRoot, 'projects') do
    begin
      ARun.Projects := ARun.Projects + [ProjectOf(mItem)];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TCorpusRuns.Compare(const ARun, APrevious: TCorpusRun; AHasPrevious: Boolean): TCorpusComparison;
var
  mCounts: TDictionary<string, TCorpusRuleCount>;
  mNow, mBefore: TDictionary<string, Integer>;
begin
  Result := Default(TCorpusComparison);
  Result.HasPrevious := AHasPrevious;
  mCounts := TDictionary<string, TCorpusRuleCount>.Create;
  mNow := CheckedProjects(ARun);
  mBefore := CheckedProjects(APrevious);
  try
    if AHasPrevious then
    begin
      Result.SkippedProjects := SkippedProjects(ARun, APrevious, mNow, mBefore);
      Result.IndexChangedProjects := TakeIndexChanged(ARun, APrevious, mNow, mBefore);
      CountRuns(mCounts, ARun, APrevious, mNow, mBefore);
      Result.OlderProjects := OlderProjects(APrevious, mNow);
    end
    else
    begin
      CountInto(mCounts, Findings(ARun), 1, 1, 0);
    end;
    Result.Rules := RuleCounts(mCounts);
  finally
    mBefore.Free;
    mNow.Free;
    mCounts.Free;
  end;
  if AHasPrevious then
  begin
    AddChangedRules(Result);
  end;
end;

class function TCorpusRuns.KeepFailed(const ARun, AStored: TCorpusRun): TCorpusRun;
var
  mGood: TDictionary<string, Integer>;
  mIndex, mStored: Integer;
begin
  Result := ARun;
  Result.Projects := Copy(ARun.Projects);
  mGood := CheckedProjects(AStored);
  try
    for mIndex := 0 to High(Result.Projects) do
    begin
      if (Result.Projects[mIndex].Error <> '') and
        mGood.TryGetValue(LowerCase(Result.Projects[mIndex].Name), mStored) then
      begin
        Result.Projects[mIndex] := AStored.Projects[mStored];
        if Result.Projects[mIndex].KeptFrom = 0 then
        begin
          Result.Projects[mIndex].KeptFrom := AStored.Date;
        end;
      end;
    end;
  finally
    mGood.Free;
  end;
end;

class function TCorpusRuns.Findings(const ARun: TCorpusRun): TArray<TCorpusFinding>;
var
  mProject: TCorpusProjectRun;
begin
  Result := nil;
  for mProject in ARun.Projects do
  begin
    Result := Result + mProject.Findings;
  end;
end;

class function TCorpusRuns.Units(const ARun: TCorpusRun): Integer;
var
  mProject: TCorpusProjectRun;
begin
  Result := 0;
  for mProject in ARun.Projects do
  begin
    Inc(Result, mProject.Units);
  end;
end;

end.
