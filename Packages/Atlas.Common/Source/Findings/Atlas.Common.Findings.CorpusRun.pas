/// <summary>Ergebnis eines Korpuslaufs (#3857): Ablage als JSON und Vergleich je Regel mit dem Vorlauf.</summary>
/// <remarks>
/// Ablage (Format 1, Zeilen ab 1, Datum ISO 8601 in UTC), nur Zählungen und Fundstellen, keine Quelltexte und keine
/// Meldungstexte der fremden Projekte:
///   {"format": 1, "date": "…", "parallel": 4, "milliseconds": 408000, "projects": [
///     {"name": "jvcl", "units": 812, "milliseconds": 130000, "error": "",
///      "findings": [{"file": "run/JvA.pas", "line": 12, "rule": "unused-variable"}]}]}
/// Compare zählt je Regel die Treffer jetzt und im Vorlauf; Regeln mit Treffern nur jetzt sind neu, nur im Vorlauf
/// weggefallen. Sortiert nach Treffern jetzt (absteigend), dann nach Regel.</remarks>
unit Atlas.Common.Findings.CorpusRun;

interface

uses
  Atlas.Common.Findings.Corpus;

type
  /// <summary>Ergebnis eines Projekts.</summary>
  TCorpusProjectRun = record
    Name: string;
    /// <summary>Geprüfte Dateien.</summary>
    Units: Integer;
    Milliseconds: Int64;
    /// <summary>Grund, wenn Kopie oder Prüfung scheiterte; sonst ''.</summary>
    Error: string;
    Findings: TArray<TCorpusFinding>;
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
    Current: Integer;
    Before: Integer;
    /// <summary>Current - Before.</summary>
    function Delta: Integer;
  end;

  /// <summary>Vergleich mit dem Vorlauf.</summary>
  TCorpusComparison = record
    HasPrevious: Boolean;
    Rules: TArray<TCorpusRuleCount>;
    /// <summary>Regeln mit Treffern nur in diesem Lauf (nur mit Vorlauf).</summary>
    NewRules: TArray<string>;
    /// <summary>Regeln mit Treffern nur im Vorlauf.</summary>
    DroppedRules: TArray<string>;
  end;

  TCorpusRuns = class
  public const
    cFormat = 1;
  public
    /// <summary>Lauf als JSON wie im Kopf der Unit.</summary>
    class function Json(const ARun: TCorpusRun): string; static;
    /// <summary>Lauf aus AJson; False bei anderem Inhalt oder Format.</summary>
    class function Parse(const AJson: string; out ARun: TCorpusRun): Boolean; static;
    /// <summary>Vergleich je Regel; mit AHasPrevious = False zählt APrevious nicht.</summary>
    class function Compare(const ARun, APrevious: TCorpusRun; AHasPrevious: Boolean): TCorpusComparison; static;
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
  Result := Current - Before;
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
  mFinding.Project := Result.Name;
  for mItem in TJsonRead.Objects(AObject, 'findings') do
  begin
    mFinding.FileName := TJsonRead.Text(mItem, 'file');
    mFinding.Line := TJsonRead.IntOr(mItem, 'line', 0);
    mFinding.RuleId := TJsonRead.Text(mItem, 'rule');
    Result.Findings := Result.Findings + [mFinding];
  end;
end;

/// <summary>Treffer je Regel (Name wie im Befund).</summary>
procedure CountInto(ACounts: TDictionary<string, Integer>; const ARun: TCorpusRun);
var
  mFinding: TCorpusFinding;
  mCount: Integer;
begin
  for mFinding in TCorpusRuns.Findings(ARun) do
  begin
    if not ACounts.TryGetValue(mFinding.RuleId, mCount) then
    begin
      mCount := 0;
    end;
    ACounts.AddOrSetValue(mFinding.RuleId, mCount + 1);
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

/// <summary>Zeilen je Regel aus den Zählungen jetzt und vorher.</summary>
function RuleCounts(ACurrent, ABefore: TDictionary<string, Integer>): TArray<TCorpusRuleCount>;
var
  mRule: string;
  mCount: TCorpusRuleCount;
begin
  Result := nil;
  for mRule in ACurrent.Keys do
  begin
    mCount.RuleId := mRule;
    mCount.Current := ACurrent[mRule];
    if not ABefore.TryGetValue(mRule, mCount.Before) then
    begin
      mCount.Before := 0;
    end;
    Result := Result + [mCount];
  end;
  for mRule in ABefore.Keys do
  begin
    if not ACurrent.ContainsKey(mRule) then
    begin
      mCount.RuleId := mRule;
      mCount.Current := 0;
      mCount.Before := ABefore[mRule];
      Result := Result + [mCount];
    end;
  end;
  TArray.Sort<TCorpusRuleCount>(Result, TComparer<TCorpusRuleCount>.Construct(CompareCounts));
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
  mCurrent, mBefore: TDictionary<string, Integer>;
  mCount: TCorpusRuleCount;
begin
  Result := Default(TCorpusComparison);
  Result.HasPrevious := AHasPrevious;
  mCurrent := TDictionary<string, Integer>.Create;
  mBefore := TDictionary<string, Integer>.Create;
  try
    CountInto(mCurrent, ARun);
    if AHasPrevious then
    begin
      CountInto(mBefore, APrevious);
    end;
    Result.Rules := RuleCounts(mCurrent, mBefore);
  finally
    mBefore.Free;
    mCurrent.Free;
  end;
  for mCount in Result.Rules do
  begin
    if AHasPrevious and (mCount.Before = 0) then
    begin
      Result.NewRules := Result.NewRules + [mCount.RuleId];
    end
    else if mCount.Current = 0 then
    begin
      Result.DroppedRules := Result.DroppedRules + [mCount.RuleId];
    end;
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
