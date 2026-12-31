/// <summary>Bericht über die Baseline (#2606): Einträge, Orte, automatisch behebbare und verwaiste Einträge.</summary>
/// <remarks>
/// Baseline-Bericht (#2606): Was steht in atlas-baseline.json, wo liegt es, was davon lässt sich automatisch beheben
/// und welche Einträge passen zu keinem Treffer mehr? Kommandozeile: --check Ziel --baseline-report [--format json].
/// - Zuordnen: Ein Eintrag trägt Regel, Pfad, Routine und Fingerabdruck, aber keine Zeile. Welcher aktuelle Treffer zu
///   ihm gehört, entscheidet IRuleBaseline.Classify wie beim Ausblenden: Unchanged ist ein Eintrag mit Treffer (mit
///   dessen Zeile), Absent ein Eintrag ohne Treffer (Code geändert, Regel abgeschaltet, Datei weg).
/// - „Automatisch behebbar“ wie --fix: TBulkFix.SafeFixOf mit fix.minConfidence und den Regeln mit safeFix, ohne etwas
///   zu ändern; die Baseline selbst bleibt dabei außen vor.
/// - Gruppen: je Regel, Datei und Routine die Zahl der Einträge, davon behebbare und die Zeile des ersten Treffers;
///   Einträge ohne Treffer als eigene Gruppen. Compilermeldungen (#530) stehen in derselben Datei, die Regelprüfung
///   sieht sie nicht: Sie zählen getrennt.
/// Reine Logik ohne Dateizugriff; Ausgabe als Text oder JSON.</remarks>
unit Atlas.Common.Findings.BaselineReport;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.Output;

type
  /// <summary>Einträge gleicher Regel, Datei und Routine mit gleichem Zustand.</summary>
  TBaselineReportGroup = record
    Rule: string;
    /// <summary>Pfad wie in der Baseline (mit "/").</summary>
    Path: string;
    Routine: string;
    /// <summary>Zeile (ab 1) des ersten Treffers; 0 bei Einträgen ohne Treffer.</summary>
    Line: Integer;
    Count: Integer;
    /// <summary>Davon automatisch behebbar (nur mit Treffer).</summary>
    Fixable: Integer;
    /// <summary>Davon mit irgendeiner Korrektur, die Text ändert (auch nicht sichere oder zur Auswahl); schließt
    /// Fixable ein.</summary>
    WithFix: Integer;
    /// <summary>Einträge ohne Treffer.</summary>
    Absent: Boolean;
  end;

  /// <summary>Alle Einträge einer Regel.</summary>
  TBaselineReportRule = record
    Rule: string;
    Entries: Integer;
    Fixable: Integer;
    /// <summary>Einträge mit einer Korrektur, die Text ändert (schließt Fixable ein).</summary>
    WithFix: Integer;
    /// <summary>Einträge ohne Treffer.</summary>
    Absent: Integer;
    Files: Integer;
    Groups: TArray<TBaselineReportGroup>;
  end;

  TBaselineReport = class
  private
    FOptions: TBulkFixOptions;
    FGroups: TList<TBaselineReportGroup>;
    /// <summary>Regel, Pfad, Routine und Zustand → Index in FGroups.</summary>
    FKeys: TDictionary<string, Integer>;
    FCompiler: Integer;
    /// <summary>Index der Gruppe zu Regel, Pfad, Routine und Art (mit oder ohne Treffer); legt sie beim ersten Mal
    /// an.</summary>
    function GroupFor(const AMark: TBaselineMark; const APath: string; AAbsent: Boolean): Integer;
  public
    /// <summary>AFixOptions: wie --fix die Treffer bewertet (Konfidenz, Regeln mit sicherer Korrektur).</summary>
    constructor Create(const AFixOptions: TBulkFixOptions);
    destructor Destroy; override;
    /// <summary>Die Zustände der Datei APath aus IRuleBaseline.Classify oder AbsentOf; neue Treffer zählen nicht.
    /// </summary>
    procedure Add(const APath: string; const AMarks: TArray<TBaselineMark>);
    /// <summary>Einträge der Baseline mit Compilermeldungen (#530) als Regel; sie zählen nicht zu den Regeln.
    /// </summary>
    procedure SetCompiler(ACount: Integer);
    /// <summary>Alle Regeln, die meisten Einträge zuerst.</summary>
    function Rules: TArray<TBaselineReportRule>;
    /// <summary>Einträge mit und ohne Treffer in allen Regeln.</summary>
    function Entries: Integer;
    /// <summary>Als Text oder JSON ({"entries", "fixable", "absent", "compiler", "files", "rules": [{"rule", "entries",
    /// "fixable", "withFix", "absent", "files", "groups": [{"path", "routine", "line", "count", "fixable", "withFix",
    /// "absent"}]}]}).
    /// </summary>
    function Render(AFormat: TFindingsFormat): string;
  end;

implementation

uses
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Baseline;

{$SCOPEDENUMS ON}

type
  TBaselineReportText = (Header, RuleLine, AbsentHeader, AbsentLine, CompilerLine);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TBaselineReportText] of TAtlasText = (
    (De: 'Baseline: %d Einträge in %d Dateien, %d automatisch behebbar, %d ohne Treffer';
     En: 'Baseline: %d entries in %d files, %d fixable automatically, %d without a finding'),
    (De: '%6d  %s (%d Dateien, %d automatisch behebbar)'; En: '%6d  %s (%d files, %d fixable automatically)'),
    (De: 'Einträge ohne Treffer (Code geändert, Regel abgeschaltet oder Datei weg):';
     En: 'Entries without a finding (code changed, rule switched off or file gone):'),
    (De: '%6d  %s  %s  %s'; En: '%6d  %s  %s  %s'),
    (De: '%6d  Compilermeldungen (nicht Teil des Berichts)'; En: '%6d  compiler messages (not part of the report)'));

function GroupKey(const ARule, APath, ARoutine: string; AAbsent: Boolean): string;
begin
  Result := LowerCase(ARule) + #0 + TPathKeys.KeyOf(APath) + #0 + LowerCase(ARoutine) + #0 + IntToStr(Ord(AAbsent));
end;

{ TBaselineReport }

constructor TBaselineReport.Create(const AFixOptions: TBulkFixOptions);
begin
  inherited Create;
  FOptions := AFixOptions;
  FGroups := TList<TBaselineReportGroup>.Create;
  FKeys := TDictionary<string, Integer>.Create;
end;

destructor TBaselineReport.Destroy;
begin
  FKeys.Free;
  FGroups.Free;
  inherited Destroy;
end;

function TBaselineReport.GroupFor(const AMark: TBaselineMark; const APath: string; AAbsent: Boolean): Integer;
var
  mKey: string;
  mGroup: TBaselineReportGroup;
begin
  mKey := GroupKey(AMark.Finding.RuleId, APath, AMark.Routine, AAbsent);
  if FKeys.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  mGroup := Default(TBaselineReportGroup);
  mGroup.Rule := AMark.Finding.RuleId;
  mGroup.Path := APath;
  mGroup.Routine := AMark.Routine;
  mGroup.Absent := AAbsent;
  FGroups.Add(mGroup);
  Result := FGroups.Count - 1;
  FKeys.Add(mKey, Result);
end;

/// <summary>Bietet der Treffer irgendeine Korrektur, die Text ändert (keinen bloßen Sprung)?</summary>
function HasTextFix(const AFinding: TRuleFinding): Boolean;
var
  mFix: TRuleFix;
begin
  Result := False;
  for mFix in AFinding.Fixes do
  begin
    if (mFix.Edits <> nil) or (mFix.OtherFiles <> nil) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TBaselineReport.Add(const APath: string; const AMarks: TArray<TBaselineMark>);
var
  mMark: TBaselineMark;
  mPath: string;
  mGroup: TBaselineReportGroup;
  mIndex, mLine: Integer;
  mFix: TRuleFix;
  mSkip: TBulkFixSkip;
begin
  mPath := TRuleBaseline.NormalizePath(APath);
  for mMark in AMarks do
  begin
    if not (mMark.State in [TBaselineState.Unchanged, TBaselineState.Absent]) then
    begin
      Continue;
    end;
    mIndex := GroupFor(mMark, mPath, mMark.State = TBaselineState.Absent);
    mGroup := FGroups[mIndex];
    Inc(mGroup.Count);
    if mMark.State = TBaselineState.Unchanged then
    begin
      mLine := mMark.Finding.Range.StartPos.Line + 1;
      if (mGroup.Line = 0) or (mLine < mGroup.Line) then
      begin
        mGroup.Line := mLine;
      end;
      if TBulkFix.SafeFixOf(mMark.Finding, FOptions, mFix, mSkip) then
      begin
        Inc(mGroup.Fixable);
      end;
      if HasTextFix(mMark.Finding) then
      begin
        Inc(mGroup.WithFix);
      end;
    end;
    FGroups[mIndex] := mGroup;
  end;
end;

procedure TBaselineReport.SetCompiler(ACount: Integer);
begin
  FCompiler := ACount;
end;

function TBaselineReport.Entries: Integer;
var
  mGroup: TBaselineReportGroup;
begin
  Result := 0;
  for mGroup in FGroups do
  begin
    Inc(Result, mGroup.Count);
  end;
end;

/// <summary>Gruppen vor Ordnung: eine Regel nach Pfad, Routine, Zustand und Zeile.</summary>
function CompareGroups(const ALeft, ARight: TBaselineReportGroup): Integer;
begin
  Result := CompareStr(TPathKeys.KeyOf(ALeft.Path), TPathKeys.KeyOf(ARight.Path));
  if Result = 0 then
  begin
    Result := CompareStr(LowerCase(ALeft.Routine), LowerCase(ARight.Routine));
  end;
  if Result = 0 then
  begin
    Result := Ord(ALeft.Absent) - Ord(ARight.Absent);
  end;
  if Result = 0 then
  begin
    Result := ALeft.Line - ARight.Line;
  end;
end;

/// <summary>Die Regel mit den meisten Einträgen zuerst; bei Gleichstand nach Name.</summary>
function CompareRules(const ALeft, ARight: TBaselineReportRule): Integer;
begin
  Result := ARight.Entries - ALeft.Entries;
  if Result = 0 then
  begin
    Result := CompareStr(LowerCase(ALeft.Rule), LowerCase(ARight.Rule));
  end;
end;

/// <summary>Zusammenfassung der Gruppen einer Regel (ohne Gruppen).</summary>
function RuleOf(const AGroups: TArray<TBaselineReportGroup>): TBaselineReportRule;
var
  mGroup: TBaselineReportGroup;
  mFiles: TDictionary<string, Boolean>;
begin
  Result := Default(TBaselineReportRule);
  Result.Rule := AGroups[0].Rule;
  Result.Groups := AGroups;
  mFiles := TDictionary<string, Boolean>.Create;
  try
    for mGroup in AGroups do
    begin
      Inc(Result.Entries, mGroup.Count);
      Inc(Result.Fixable, mGroup.Fixable);
      Inc(Result.WithFix, mGroup.WithFix);
      if mGroup.Absent then
      begin
        Inc(Result.Absent, mGroup.Count);
      end;
      mFiles.AddOrSetValue(TPathKeys.KeyOf(mGroup.Path), True);
    end;
    Result.Files := mFiles.Count;
  finally
    mFiles.Free;
  end;
end;

function TBaselineReport.Rules: TArray<TBaselineReportRule>;
var
  mByRule: TDictionary<string, TList<TBaselineReportGroup>>;
  mList: TList<TBaselineReportGroup>;
  mGroup: TBaselineReportGroup;
  mRules: TList<TBaselineReportRule>;
  mKey: string;
  mComparer: IComparer<TBaselineReportGroup>;
begin
  mByRule := TDictionary<string, TList<TBaselineReportGroup>>.Create;
  mRules := TList<TBaselineReportRule>.Create;
  try
    for mGroup in FGroups do
    begin
      mKey := LowerCase(mGroup.Rule);
      if not mByRule.TryGetValue(mKey, mList) then
      begin
        mList := TList<TBaselineReportGroup>.Create;
        mByRule.Add(mKey, mList);
      end;
      mList.Add(mGroup);
    end;
    mComparer := TComparer<TBaselineReportGroup>.Construct(CompareGroups);
    for mList in mByRule.Values do
    begin
      mList.Sort(mComparer);
      mRules.Add(RuleOf(mList.ToArray));
    end;
    mRules.Sort(TComparer<TBaselineReportRule>.Construct(CompareRules));
    Result := mRules.ToArray;
  finally
    for mList in mByRule.Values do
    begin
      mList.Free;
    end;
    mRules.Free;
    mByRule.Free;
  end;
end;

procedure AddGroupJson(ABuilder: TStringBuilder; const AGroup: TBaselineReportGroup);
const
  cBool: array[Boolean] of string = ('false', 'true');
begin
  ABuilder.Append('{"path":').Append(TFindingsOutput.JsonString(AGroup.Path));
  ABuilder.Append(',"routine":').Append(TFindingsOutput.JsonString(AGroup.Routine));
  ABuilder.Append(Format(',"line":%d,"count":%d,"fixable":%d,"withFix":%d,"absent":%s}',
    [AGroup.Line, AGroup.Count, AGroup.Fixable, AGroup.WithFix, cBool[AGroup.Absent]]));
end;

procedure AddRuleJson(ABuilder: TStringBuilder; const ARule: TBaselineReportRule);
var
  I: Integer;
begin
  ABuilder.Append('{"rule":').Append(TFindingsOutput.JsonString(ARule.Rule));
  ABuilder.Append(Format(',"entries":%d,"fixable":%d,"withFix":%d,"absent":%d,"files":%d,"groups":[',
    [ARule.Entries, ARule.Fixable, ARule.WithFix, ARule.Absent, ARule.Files]));
  for I := 0 to High(ARule.Groups) do
  begin
    if I > 0 then
    begin
      ABuilder.Append(',');
    end;
    AddGroupJson(ABuilder, ARule.Groups[I]);
  end;
  ABuilder.Append(']}');
end;

type
  /// <summary>Zahlen über alle Regeln.</summary>
  TReportTotals = record
    Entries: Integer;
    Fixable: Integer;
    Absent: Integer;
    Files: Integer;
  end;

function TotalsOf(const ARules: TArray<TBaselineReportRule>): TReportTotals;
var
  mRule: TBaselineReportRule;
  mGroup: TBaselineReportGroup;
  mFiles: TDictionary<string, Boolean>;
begin
  Result := Default(TReportTotals);
  mFiles := TDictionary<string, Boolean>.Create;
  try
    for mRule in ARules do
    begin
      Inc(Result.Entries, mRule.Entries);
      Inc(Result.Fixable, mRule.Fixable);
      Inc(Result.Absent, mRule.Absent);
      for mGroup in mRule.Groups do
      begin
        mFiles.AddOrSetValue(TPathKeys.KeyOf(mGroup.Path), True);
      end;
    end;
    Result.Files := mFiles.Count;
  finally
    mFiles.Free;
  end;
end;

/// <summary>Die Einträge ohne Treffer, eine Zeile je Gruppe.</summary>
procedure AddAbsentText(ABuilder: TStringBuilder; const ARules: TArray<TBaselineReportRule>);
var
  mRule: TBaselineReportRule;
  mGroup: TBaselineReportGroup;
begin
  ABuilder.Append(sLineBreak).Append(cTexts[TBaselineReportText.AbsentHeader].Text).Append(sLineBreak);
  for mRule in ARules do
  begin
    for mGroup in mRule.Groups do
    begin
      if mGroup.Absent then
      begin
        ABuilder.Append(cTexts[TBaselineReportText.AbsentLine].Fmt([mGroup.Count, mGroup.Rule, mGroup.Path,
          mGroup.Routine])).Append(sLineBreak);
      end;
    end;
  end;
end;

function RenderText(const ARules: TArray<TBaselineReportRule>; const ATotals: TReportTotals;
  ACompiler: Integer): string;
var
  mBuilder: TStringBuilder;
  mRule: TBaselineReportRule;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(cTexts[TBaselineReportText.Header].Fmt([ATotals.Entries, ATotals.Files, ATotals.Fixable,
      ATotals.Absent])).Append(sLineBreak);
    for mRule in ARules do
    begin
      mBuilder.Append(cTexts[TBaselineReportText.RuleLine].Fmt([mRule.Entries, mRule.Rule, mRule.Files,
        mRule.Fixable])).Append(sLineBreak);
    end;
    if ACompiler > 0 then
    begin
      mBuilder.Append(cTexts[TBaselineReportText.CompilerLine].Fmt([ACompiler])).Append(sLineBreak);
    end;
    if ATotals.Absent > 0 then
    begin
      AddAbsentText(mBuilder, ARules);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

function RenderJson(const ARules: TArray<TBaselineReportRule>; const ATotals: TReportTotals;
  ACompiler: Integer): string;
var
  mBuilder: TStringBuilder;
  I: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(Format('{"entries":%d,"fixable":%d,"absent":%d,"compiler":%d,"files":%d,"rules":[',
      [ATotals.Entries, ATotals.Fixable, ATotals.Absent, ACompiler, ATotals.Files]));
    for I := 0 to High(ARules) do
    begin
      if I > 0 then
      begin
        mBuilder.Append(',');
      end;
      AddRuleJson(mBuilder, ARules[I]);
    end;
    mBuilder.Append(']}');
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

function TBaselineReport.Render(AFormat: TFindingsFormat): string;
var
  mRules: TArray<TBaselineReportRule>;
  mTotals: TReportTotals;
begin
  mRules := Rules;
  mTotals := TotalsOf(mRules);
  if AFormat = TFindingsFormat.Text then
  begin
    Result := RenderText(mRules, mTotals, FCompiler);
  end
  else
  begin
    Result := RenderJson(mRules, mTotals, FCompiler);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Findings.BaselineReport', cTexts);

end.
