/// <summary>Ansicht „Baseline“ ohne VCL und Open Tools API: Antwort des Servers lesen, Zeilen, Aufwand, Aufgaben und
/// Verlauf.</summary>
/// <remarks>
/// Ansicht „Baseline“ (#2606), ohne VCL und Open Tools API: die Antwort des Servers lesen, die Zeilen der Tabelle
/// (Regel, darunter Datei, darunter Routine), die Schätzung des Aufwands, der Text für Aufgaben je Regel und Package
/// und der Verlauf der Größe je Regel.
/// - Antwort: Ausgabe von AtlasServer --baseline-report --format json ({"entries", "fixable", "absent", "compiler",
///   "files", "rules": [{"rule", "entries", "fixable", "withFix", "absent", "files", "groups": [{"path", "routine",
///   "line", "count", "fixable", "withFix", "absent"}]}]}).
/// - Schätzung: von den Einträgen mit Treffer sind „fixable“ sichere Korrekturen (das, was --fix allein täte),
///   „withFix“ minus „fixable“ Korrekturen mit Auswahl, der Rest hat keine Korrektur. Das ist eine Schätzung, kein
///   Versprechen: Die Zeile nennt die überwiegende Art, die Einzelheiten die Zahlen.
/// - Verlauf: die Punkte des Projektverlaufs mit der Größe der Baseline; ältere Punkte kennen nur die Gesamtzahl und
///   erscheinen als Gesamtzeile.
/// Nichts davon schreibt oder startet etwas; Anzeige, Korrektur und Datei sind Sache des Fensters und der
/// Shell.</remarks>
unit Atlas.IDE.Rules.BaselineView.Internals.Report;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Rules.BaselineView.Contract;

type
  /// <summary>Wie viele Einträge welche Art von Korrektur haben (Schätzung).</summary>
  TAtlasBaselineEstimate = record
    Safe: Integer;
    Choice: Integer;
    Manual: Integer;
  end;

  TAtlasBaselineReports = class
  public
    /// <summary>Antwort des Servers lesen; False ohne gültiges JSON-Objekt mit "rules".</summary>
    class function ParseAnswer(const AAnswer: string; out AReport: TAtlasBaselineReport): Boolean; static;
    /// <summary>Schätzung aus den Zahlen einer Regel, Datei oder Routine; Einträge ohne Treffer zählen nicht.</summary>
    class function Estimate(AEntries, AAbsent, AFixable, AWithFix: Integer): TAtlasBaselineEstimate; static;
    /// <summary>Überwiegende Art der Korrektur; bei Gleichstand die aufwendigere.</summary>
    class function EffortOf(const AEstimate: TAtlasBaselineEstimate): TAtlasBaselineEffort; static;
    /// <summary>Spalte „Geschätzter Aufwand“: die Art, bei gemischten Einträgen „überwiegend …“; ohne Treffer ein
    /// Strich.</summary>
    class function EffortText(const AEstimate: TAtlasBaselineEstimate): string; static;
    /// <summary>Package eines Pfads der Baseline: der Ordner vor „Source“ bzw. „Src“, sonst der erste Ordner; ohne
    /// Ordner ''.</summary>
    class function PackageOf(const APath: string): string; static;
    /// <summary>Beschriftung der Projektdateien AProjects für eine Auswahl: der Dateiname, bei gleichen Namen mit
    /// dem Ordner dahinter; heißt auch der gleich, mit dem ganzen Pfad des Ordners.</summary>
    class function ProjectLabels(const AProjects: TArray<string>): TArray<string>; static;
    /// <summary>Summen des Berichts.</summary>
    class function TotalsOf(const AReport: TAtlasBaselineReport): TAtlasBaselineTotals; static;
    /// <summary>Regeln aus ARules (leer = alle), die automatisch Behebbares haben.</summary>
    class function FixRules(const AReport: TAtlasBaselineReport; const ARules: TArray<string>): TArray<string>;
      static;
    /// <summary>Dateien (Pfade der Baseline, jede einmal) mit automatisch Behebbarem der Regeln ARules (leer = alle).
    /// </summary>
    class function FixFiles(const AReport: TAtlasBaselineReport; const ARules: TArray<string>): TArray<string>;
      static;
  end;

  /// <summary>Was das Fenster zeigt (IAtlasBaselineView): die Zeilen der Tabelle mit ihrem Auf- und Zuklappen.
  /// </summary>
  TAtlasBaselineViewModel = class(TInterfacedObject, IAtlasBaselineView)
  private type
    /// <summary>Eine Datei einer Regel mit der Summe ihrer Gruppen.</summary>
    TFileNode = record
      Path: string;
      Entries: Integer;
      Fixable: Integer;
      WithFix: Integer;
      Absent: Integer;
      Line: Integer;
      Groups: TArray<TAtlasBaselineGroup>;
    end;
  private
    FReport: TAtlasBaselineReport;
    FHistory: TArray<TAtlasBaselineHistoryPoint>;
    FTotals: TAtlasBaselineTotals;
    /// <summary>Dateien je Regel (gleiche Reihenfolge wie FReport.Rules).</summary>
    FFiles: TArray<TArray<TFileNode>>;
    /// <summary>Aufgeklappte Zeilen (Schlüssel aus Regel und Pfad).</summary>
    FOpen: TDictionary<string, Boolean>;
    FRows: TArray<TAtlasBaselineRow>;
    FDetails: TArray<string>;
    /// <summary>Dateien je Regel aus den Gruppen der Antwort zusammenfassen.</summary>
    procedure BuildFiles;
    /// <summary>Sichtbare Zeilen nach dem Stand des Aufklappens neu bilden.</summary>
    procedure BuildRows;
    /// <summary>Ist die Zeile mit dem Schlüssel AKey aufgeklappt?</summary>
    function IsOpen(const AKey: string): Boolean;
    /// <summary>Zeile mit dem Schlüssel AKey auf- oder zuklappen.</summary>
    procedure SetOpen(const AKey: string; AValue: Boolean);
  public
    /// <summary>Modell zur Antwort AReport mit dem Verlauf AHistory; alle Zeilen zugeklappt.</summary>
    constructor Create(const AReport: TAtlasBaselineReport; const AHistory: TArray<TAtlasBaselineHistoryPoint>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Totals: TAtlasBaselineTotals;
    /// <inheritdoc/>
    function Summary: string;
    /// <inheritdoc/>
    function RowCount: Integer;
    /// <inheritdoc/>
    function Row(AIndex: Integer): TAtlasBaselineRow;
    /// <inheritdoc/>
    procedure Toggle(AIndex: Integer);
    /// <inheritdoc/>
    procedure ExpandAll;
    /// <inheritdoc/>
    procedure CollapseAll;
    /// <inheritdoc/>
    function Detail(AIndex: Integer): string;
    /// <inheritdoc/>
    function History(const ARule: string): TArray<string>;
    /// <inheritdoc/>
    function Tasks(const ARules: TArray<string>): string;
  end;

implementation

uses
  System.StrUtils,
  System.JSON,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.IDE.Rules.BaselineView.Internals.Texts;

const
  /// <summary>Anzahl der Regeln, die eine Zeile des Verlaufs mit allen Regeln nennt.</summary>
  cBiggestRules = 3;
  cFolderMarkers: array[0..1] of string = ('source', 'src');

type
  TTexts = TAtlasRulesBaselineViewStrings;
  TTextId = TAtlasRulesBaselineViewTextId;

/// <summary>Stelle von AValue in AList (ohne Beachtung der Schreibweise); -1 ohne.</summary>
function IndexOfText(const AList: TArray<string>; const AValue: string): Integer;
begin
  for Result := 0 to High(AList) do
  begin
    if SameText(AList[Result], AValue) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>ARules leer = jede Regel gilt.</summary>
function Selected(const ARules: TArray<string>; const ARule: string): Boolean;
begin
  Result := (Length(ARules) = 0) or (IndexOfText(ARules, ARule) >= 0);
end;

function EffortName(AEffort: TAtlasBaselineEffort): string;
begin
  case AEffort of
    TAtlasBaselineEffort.Safe:
      Result := TTexts.Text(TTextId.EffortSafe);
    TAtlasBaselineEffort.Choice:
      Result := TTexts.Text(TTextId.EffortChoice);
  else
    Result := TTexts.Text(TTextId.EffortNone);
  end;
end;

function ReadGroup(AGroup: TJSONObject): TAtlasBaselineGroup;
begin
  Result := Default(TAtlasBaselineGroup);
  Result.Path := AGroup.GetValue<string>('path', '');
  Result.Routine := AGroup.GetValue<string>('routine', '');
  Result.Line := AGroup.GetValue<Integer>('line', 0);
  Result.Count := AGroup.GetValue<Integer>('count', 0);
  Result.Fixable := AGroup.GetValue<Integer>('fixable', 0);
  Result.WithFix := AGroup.GetValue<Integer>('withFix', 0);
  Result.Absent := AGroup.GetValue<Boolean>('absent', False);
end;

function ReadRule(ARule: TJSONObject): TAtlasBaselineRule;
var
  mGroups: TJSONValue;
  I: Integer;
begin
  Result := Default(TAtlasBaselineRule);
  Result.Rule := ARule.GetValue<string>('rule', '');
  Result.Entries := ARule.GetValue<Integer>('entries', 0);
  Result.Fixable := ARule.GetValue<Integer>('fixable', 0);
  Result.WithFix := ARule.GetValue<Integer>('withFix', 0);
  Result.Absent := ARule.GetValue<Integer>('absent', 0);
  Result.Files := ARule.GetValue<Integer>('files', 0);
  mGroups := ARule.GetValue('groups');
  if mGroups is TJSONArray then
  begin
    SetLength(Result.Groups, TJSONArray(mGroups).Count);
    for I := 0 to High(Result.Groups) do
    begin
      Result.Groups[I] := ReadGroup(TJSONArray(mGroups).Items[I] as TJSONObject);
    end;
  end;
end;

{ TAtlasBaselineReports }

class function TAtlasBaselineReports.ParseAnswer(const AAnswer: string; out AReport: TAtlasBaselineReport): Boolean;
var
  mValue, mRules: TJSONValue;
  I: Integer;
begin
  AReport := Default(TAtlasBaselineReport);
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AAnswer);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mRules := TJSONObject(mValue).GetValue('rules');
    if not (mRules is TJSONArray) then
    begin
      Exit;
    end;
    SetLength(AReport.Rules, TJSONArray(mRules).Count);
    for I := 0 to High(AReport.Rules) do
    begin
      AReport.Rules[I] := ReadRule(TJSONArray(mRules).Items[I] as TJSONObject);
    end;
    AReport.Entries := TJSONObject(mValue).GetValue<Integer>('entries', 0);
    AReport.Fixable := TJSONObject(mValue).GetValue<Integer>('fixable', 0);
    AReport.Absent := TJSONObject(mValue).GetValue<Integer>('absent', 0);
    AReport.Compiler := TJSONObject(mValue).GetValue<Integer>('compiler', 0);
    AReport.Files := TJSONObject(mValue).GetValue<Integer>('files', 0);
    Result := True;
  finally
    mValue.Free;
  end;
end;

class function TAtlasBaselineReports.Estimate(AEntries, AAbsent, AFixable, AWithFix: Integer): TAtlasBaselineEstimate;
var
  mLive: Integer;
begin
  mLive := AEntries - AAbsent;
  if mLive < 0 then
  begin
    mLive := 0;
  end;
  Result.Safe := AFixable;
  if Result.Safe > mLive then
  begin
    Result.Safe := mLive;
  end;
  Result.Choice := AWithFix - Result.Safe;
  if Result.Choice < 0 then
  begin
    Result.Choice := 0;
  end;
  if Result.Safe + Result.Choice > mLive then
  begin
    Result.Choice := mLive - Result.Safe;
  end;
  Result.Manual := mLive - Result.Safe - Result.Choice;
end;

class function TAtlasBaselineReports.EffortOf(const AEstimate: TAtlasBaselineEstimate): TAtlasBaselineEffort;
begin
  // Bei Gleichstand gilt die aufwendigere Art.
  Result := TAtlasBaselineEffort.None;
  if (AEstimate.Choice > AEstimate.Manual) and (AEstimate.Choice >= AEstimate.Safe) then
  begin
    Result := TAtlasBaselineEffort.Choice;
  end
  else if (AEstimate.Safe > AEstimate.Manual) and (AEstimate.Safe > AEstimate.Choice) then
  begin
    Result := TAtlasBaselineEffort.Safe;
  end;
end;

class function TAtlasBaselineReports.EffortText(const AEstimate: TAtlasBaselineEstimate): string;
var
  mEffort: TAtlasBaselineEffort;
  mMain, mLive: Integer;
begin
  mLive := AEstimate.Safe + AEstimate.Choice + AEstimate.Manual;
  if mLive = 0 then
  begin
    Exit(TTexts.Text(TTextId.EffortNoHits));
  end;
  mEffort := EffortOf(AEstimate);
  case mEffort of
    TAtlasBaselineEffort.Safe:
      mMain := AEstimate.Safe;
    TAtlasBaselineEffort.Choice:
      mMain := AEstimate.Choice;
  else
    mMain := AEstimate.Manual;
  end;
  Result := EffortName(mEffort);
  if mMain < mLive then
  begin
    Result := TTexts.Fmt(TTextId.EffortMostly, [Result]);
  end;
end;

class function TAtlasBaselineReports.PackageOf(const APath: string): string;
var
  mParts: TArray<string>;
  I: Integer;
begin
  Result := '';
  mParts := APath.Replace('\', '/').Split(['/'], TStringSplitOptions.ExcludeEmpty);
  if Length(mParts) < 2 then
  begin
    Exit;
  end;
  // Der letzte Ordner „Source“ bzw. „Src“ mit einem Ordner davor.
  for I := High(mParts) - 1 downto 1 do
  begin
    if IndexText(mParts[I], cFolderMarkers) >= 0 then
    begin
      Exit(mParts[I - 1]);
    end;
  end;
  Result := mParts[0];
end;

/// <summary>Steht ALabels[AIndex] mehr als einmal in ALabels (ohne Groß- und Kleinschreibung)?</summary>
function IsRepeated(const ALabels: TArray<string>; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(ALabels) do
  begin
    Result := Result or ((mIndex <> AIndex) and SameText(ALabels[mIndex], ALabels[AIndex]));
  end;
end;

class function TAtlasBaselineReports.ProjectLabels(const AProjects: TArray<string>): TArray<string>;
var
  mNames, mWithFolder: TArray<string>;
  mIndex: Integer;
  mFolder: string;
begin
  Result := nil;
  SetLength(Result, Length(AProjects));
  SetLength(mNames, Length(AProjects));
  SetLength(mWithFolder, Length(AProjects));
  for mIndex := 0 to High(AProjects) do
  begin
    mNames[mIndex] := ExtractFileName(AProjects[mIndex]);
    mFolder := ExcludeTrailingPathDelimiter(ExtractFilePath(AProjects[mIndex]));
    mWithFolder[mIndex] := Format('%s (%s)', [mNames[mIndex], ExtractFileName(mFolder)]);
  end;
  for mIndex := 0 to High(AProjects) do
  begin
    Result[mIndex] := mNames[mIndex];
    if IsRepeated(mWithFolder, mIndex) then
    begin
      mFolder := ExcludeTrailingPathDelimiter(ExtractFilePath(AProjects[mIndex]));
      Result[mIndex] := Format('%s (%s)', [mNames[mIndex], mFolder]);
    end
    else if IsRepeated(mNames, mIndex) then
    begin
      Result[mIndex] := mWithFolder[mIndex];
    end;
  end;
end;

class function TAtlasBaselineReports.TotalsOf(const AReport: TAtlasBaselineReport): TAtlasBaselineTotals;
begin
  Result := Default(TAtlasBaselineTotals);
  Result.Entries := AReport.Entries;
  Result.Rules := Length(AReport.Rules);
  Result.Files := AReport.Files;
  Result.Fixable := AReport.Fixable;
  Result.Absent := AReport.Absent;
  Result.Compiler := AReport.Compiler;
end;

class function TAtlasBaselineReports.FixRules(const AReport: TAtlasBaselineReport;
  const ARules: TArray<string>): TArray<string>;
var
  mRule: TAtlasBaselineRule;
begin
  Result := nil;
  for mRule in AReport.Rules do
  begin
    if (mRule.Fixable > 0) and Selected(ARules, mRule.Rule) then
    begin
      Result := Result + [mRule.Rule];
    end;
  end;
end;

class function TAtlasBaselineReports.FixFiles(const AReport: TAtlasBaselineReport;
  const ARules: TArray<string>): TArray<string>;
var
  mRule: TAtlasBaselineRule;
  mGroup: TAtlasBaselineGroup;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mRule in AReport.Rules do
    begin
      if not Selected(ARules, mRule.Rule) then
      begin
        Continue;
      end;
      for mGroup in mRule.Groups do
      begin
        if (mGroup.Fixable > 0) and not mGroup.Absent and not mSeen.ContainsKey(TPathKeys.KeyOf(mGroup.Path)) then
        begin
          mSeen.Add(TPathKeys.KeyOf(mGroup.Path), True);
          Result := Result + [mGroup.Path];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ TAtlasBaselineViewModel }

constructor TAtlasBaselineViewModel.Create(const AReport: TAtlasBaselineReport;
  const AHistory: TArray<TAtlasBaselineHistoryPoint>);
begin
  inherited Create;
  FReport := AReport;
  FHistory := AHistory;
  FTotals := TAtlasBaselineReports.TotalsOf(AReport);
  FOpen := TDictionary<string, Boolean>.Create;
  BuildFiles;
  BuildRows;
end;

destructor TAtlasBaselineViewModel.Destroy;
begin
  FreeAndNil(FOpen);
  inherited Destroy;
end;

/// <summary>Die Dateien einer Regel: die mit den meisten Einträgen zuerst, bei Gleichstand nach Pfad.</summary>
procedure SortFiles(AList: TList<TAtlasBaselineViewModel.TFileNode>);
begin
  AList.Sort(TComparer<TAtlasBaselineViewModel.TFileNode>.Construct(
    function(const ALeft, ARight: TAtlasBaselineViewModel.TFileNode): Integer
    begin
      Result := ARight.Entries - ALeft.Entries;
      if Result = 0 then
      begin
        Result := CompareStr(TPathKeys.KeyOf(ALeft.Path), TPathKeys.KeyOf(ARight.Path));
      end;
    end));
end;

procedure TAtlasBaselineViewModel.BuildFiles;
var
  mRule: Integer;
  mGroup: TAtlasBaselineGroup;
  mNode: TFileNode;
  mList: TList<TFileNode>;
  mIndex: TDictionary<string, Integer>;
  mAt: Integer;
begin
  SetLength(FFiles, Length(FReport.Rules));
  for mRule := 0 to High(FReport.Rules) do
  begin
    mList := TList<TFileNode>.Create;
    mIndex := TDictionary<string, Integer>.Create;
    try
      for mGroup in FReport.Rules[mRule].Groups do
      begin
        mAt := -1;
        if not mIndex.TryGetValue(TPathKeys.KeyOf(mGroup.Path), mAt) then
        begin
          mNode := Default(TFileNode);
          mNode.Path := mGroup.Path;
          mAt := mList.Add(mNode);
          mIndex.Add(TPathKeys.KeyOf(mGroup.Path), mAt);
        end;
        mNode := mList[mAt];
        Inc(mNode.Entries, mGroup.Count);
        Inc(mNode.Fixable, mGroup.Fixable);
        Inc(mNode.WithFix, mGroup.WithFix);
        if mGroup.Absent then
        begin
          Inc(mNode.Absent, mGroup.Count);
        end
        else if (mNode.Line = 0) or ((mGroup.Line > 0) and (mGroup.Line < mNode.Line)) then
        begin
          mNode.Line := mGroup.Line;
        end;
        mNode.Groups := mNode.Groups + [mGroup];
        mList[mAt] := mNode;
      end;
      SortFiles(mList);
      FFiles[mRule] := mList.ToArray;
    finally
      mIndex.Free;
      mList.Free;
    end;
  end;
end;

function TAtlasBaselineViewModel.IsOpen(const AKey: string): Boolean;
begin
  Result := FOpen.ContainsKey(LowerCase(AKey));
end;

procedure TAtlasBaselineViewModel.SetOpen(const AKey: string; AValue: Boolean);
begin
  if AValue then
  begin
    FOpen.AddOrSetValue(LowerCase(AKey), True);
  end
  else
  begin
    FOpen.Remove(LowerCase(AKey));
  end;
end;

function RuleKey(const ARule: string): string;
begin
  Result := 'r' + #0 + ARule;
end;

function FileRowKey(const ARule, APath: string): string;
begin
  Result := 'f' + #0 + ARule + #0 + APath;
end;

procedure AddRow(var ARows: TArray<TAtlasBaselineRow>; var ADetails: TArray<string>; const ARow: TAtlasBaselineRow;
  const ADetail: string);
begin
  ARows := ARows + [ARow];
  ADetails := ADetails + [ADetail];
end;

function RuleRow(const ARule: TAtlasBaselineRule; AOpen: Boolean; out ADetail: string): TAtlasBaselineRow;
var
  mEstimate: TAtlasBaselineEstimate;
begin
  mEstimate := TAtlasBaselineReports.Estimate(ARule.Entries, ARule.Absent, ARule.Fixable, ARule.WithFix);
  Result := Default(TAtlasBaselineRow);
  Result.Kind := TAtlasBaselineRowKind.Rule;
  Result.Rule := ARule.Rule;
  Result.Expandable := Length(ARule.Groups) > 0;
  Result.Expanded := AOpen;
  Result.Name := ARule.Rule;
  Result.Entries := IntToStr(ARule.Entries);
  Result.Fixable := IntToStr(ARule.Fixable);
  Result.Files := IntToStr(ARule.Files);
  Result.Effort := TAtlasBaselineReports.EffortText(mEstimate);
  ADetail := TTexts.Fmt(TTextId.DetailRule, [ARule.Rule, ARule.Entries, ARule.Files, ARule.Absent, mEstimate.Safe,
    mEstimate.Choice, mEstimate.Manual]) + ' ' + TTexts.Text(TTextId.DetailEstimate);
end;

function FileRow(const ARule: string; const ANode: TAtlasBaselineViewModel.TFileNode; AOpen: Boolean;
  out ADetail: string): TAtlasBaselineRow;
var
  mEstimate: TAtlasBaselineEstimate;
begin
  mEstimate := TAtlasBaselineReports.Estimate(ANode.Entries, ANode.Absent, ANode.Fixable, ANode.WithFix);
  Result := Default(TAtlasBaselineRow);
  Result.Kind := TAtlasBaselineRowKind.SourceFile;
  Result.Level := 1;
  Result.Rule := ARule;
  Result.Path := ANode.Path;
  Result.Line := ANode.Line;
  Result.Expandable := Length(ANode.Groups) > 0;
  Result.Expanded := AOpen;
  Result.Name := ANode.Path;
  Result.Entries := IntToStr(ANode.Entries);
  Result.Fixable := IntToStr(ANode.Fixable);
  Result.Effort := TAtlasBaselineReports.EffortText(mEstimate);
  if ANode.Absent = ANode.Entries then
  begin
    ADetail := TTexts.Fmt(TTextId.DetailAbsent, [ANode.Path, ARule, ANode.Entries]);
  end
  else
  begin
    ADetail := TTexts.Fmt(TTextId.DetailFile, [ANode.Path, ARule, ANode.Entries]);
  end;
end;

function RoutineRow(const ARule: string; const AGroup: TAtlasBaselineGroup; out ADetail: string): TAtlasBaselineRow;
var
  mEstimate: TAtlasBaselineEstimate;
  mName: string;
begin
  mEstimate := TAtlasBaselineReports.Estimate(AGroup.Count, AGroup.Count * Ord(AGroup.Absent), AGroup.Fixable,
    AGroup.WithFix);
  mName := AGroup.Routine;
  if mName = '' then
  begin
    mName := TTexts.Text(TTextId.NameNoRoutine);
  end;
  Result := Default(TAtlasBaselineRow);
  Result.Kind := TAtlasBaselineRowKind.Routine;
  Result.Level := 2;
  Result.Rule := ARule;
  Result.Path := AGroup.Path;
  Result.Routine := AGroup.Routine;
  Result.Line := AGroup.Line;
  Result.Entries := IntToStr(AGroup.Count);
  Result.Fixable := IntToStr(AGroup.Fixable);
  Result.Effort := TAtlasBaselineReports.EffortText(mEstimate);
  if AGroup.Absent then
  begin
    Result.Name := TTexts.Fmt(TTextId.NameAbsent, [mName]);
    Result.Fixable := '';
    ADetail := TTexts.Fmt(TTextId.DetailAbsent, [mName + ' (' + AGroup.Path + ')', ARule, AGroup.Count]);
  end
  else
  begin
    Result.Name := mName;
    ADetail := TTexts.Fmt(TTextId.DetailRoutine, [mName, AGroup.Path, AGroup.Count, AGroup.Line]);
  end;
end;

procedure TAtlasBaselineViewModel.BuildRows;
var
  mRule: Integer;
  mNode: TFileNode;
  mGroup: TAtlasBaselineGroup;
  mRuleName, mDetail: string;
  mOpen: Boolean;
begin
  FRows := nil;
  FDetails := nil;
  for mRule := 0 to High(FReport.Rules) do
  begin
    mRuleName := FReport.Rules[mRule].Rule;
    mOpen := IsOpen(RuleKey(mRuleName));
    AddRow(FRows, FDetails, RuleRow(FReport.Rules[mRule], mOpen, mDetail), mDetail);
    if not mOpen then
    begin
      Continue;
    end;
    for mNode in FFiles[mRule] do
    begin
      mOpen := IsOpen(FileRowKey(mRuleName, mNode.Path));
      AddRow(FRows, FDetails, FileRow(mRuleName, mNode, mOpen, mDetail), mDetail);
      if mOpen then
      begin
        for mGroup in mNode.Groups do
        begin
          AddRow(FRows, FDetails, RoutineRow(mRuleName, mGroup, mDetail), mDetail);
        end;
      end;
    end;
  end;
end;

function TAtlasBaselineViewModel.Totals: TAtlasBaselineTotals;
begin
  Result := FTotals;
end;

function TAtlasBaselineViewModel.Summary: string;
begin
  Result := TTexts.Fmt(TTextId.Summary, [FTotals.Entries, FTotals.Rules, FTotals.Files, FTotals.Fixable]);
  if FTotals.Absent > 0 then
  begin
    Result := Result + TTexts.Fmt(TTextId.SummaryAbsent, [FTotals.Absent]);
  end;
  if FTotals.Compiler > 0 then
  begin
    Result := Result + TTexts.Fmt(TTextId.SummaryCompiler, [FTotals.Compiler]);
  end;
end;

function TAtlasBaselineViewModel.RowCount: Integer;
begin
  Result := Length(FRows);
end;

function TAtlasBaselineViewModel.Row(AIndex: Integer): TAtlasBaselineRow;
begin
  Result := FRows[AIndex];
end;

procedure TAtlasBaselineViewModel.Toggle(AIndex: Integer);
var
  mRow: TAtlasBaselineRow;
  mKey: string;
begin
  if (AIndex < 0) or (AIndex >= Length(FRows)) then
  begin
    Exit;
  end;
  mRow := FRows[AIndex];
  if not mRow.Expandable then
  begin
    Exit;
  end;
  if mRow.Kind = TAtlasBaselineRowKind.Rule then
  begin
    mKey := RuleKey(mRow.Rule);
  end
  else
  begin
    mKey := FileRowKey(mRow.Rule, mRow.Path);
  end;
  SetOpen(mKey, not mRow.Expanded);
  BuildRows;
end;

procedure TAtlasBaselineViewModel.ExpandAll;
var
  mRule: Integer;
  mNode: TFileNode;
begin
  FOpen.Clear;
  for mRule := 0 to High(FReport.Rules) do
  begin
    SetOpen(RuleKey(FReport.Rules[mRule].Rule), True);
    for mNode in FFiles[mRule] do
    begin
      SetOpen(FileRowKey(FReport.Rules[mRule].Rule, mNode.Path), True);
    end;
  end;
  BuildRows;
end;

procedure TAtlasBaselineViewModel.CollapseAll;
begin
  FOpen.Clear;
  BuildRows;
end;

function TAtlasBaselineViewModel.Detail(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex < Length(FDetails)) then
  begin
    Result := FDetails[AIndex];
  end;
end;

{ Verlauf }

/// <summary>Anzahl der Regel ARule im Punkt; 0, wenn der Punkt sie nicht nennt.</summary>
function CountOf(const APoint: TAtlasBaselineHistoryPoint; const ARule: string): Integer;
var
  mSize: TAtlasBaselineRuleSize;
begin
  Result := 0;
  for mSize in APoint.Rules do
  begin
    if SameText(mSize.Rule, ARule) then
    begin
      Exit(mSize.Count);
    end;
  end;
end;

/// <summary>Die größten Regeln eines Punkts als „regel 40, regel 30“.</summary>
function BiggestOf(const APoint: TAtlasBaselineHistoryPoint): string;
var
  mSizes: TList<TAtlasBaselineRuleSize>;
  mSize: TAtlasBaselineRuleSize;
  I: Integer;
begin
  Result := '';
  mSizes := TList<TAtlasBaselineRuleSize>.Create;
  try
    mSizes.AddRange(APoint.Rules);
    mSizes.Sort(TComparer<TAtlasBaselineRuleSize>.Construct(
      function(const ALeft, ARight: TAtlasBaselineRuleSize): Integer
      begin
        Result := ARight.Count - ALeft.Count;
        if Result = 0 then
        begin
          Result := CompareStr(LowerCase(ALeft.Rule), LowerCase(ARight.Rule));
        end;
      end));
    for I := 0 to mSizes.Count - 1 do
    begin
      if I >= cBiggestRules then
      begin
        Break;
      end;
      mSize := mSizes[I];
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + mSize.Rule + ' ' + IntToStr(mSize.Count);
    end;
  finally
    mSizes.Free;
  end;
end;

function HistoryLine(const APoint: TAtlasBaselineHistoryPoint; const ARule: string): string;
begin
  if Length(APoint.Rules) = 0 then
  begin
    // Älterer Punkt: nur die Gesamtzahl.
    Exit(TTexts.Fmt(TTextId.HistoryTotalOnly, [APoint.When, APoint.Build, APoint.Total]));
  end;
  if ARule <> '' then
  begin
    Exit(TTexts.Fmt(TTextId.HistoryRule, [APoint.When, APoint.Build, ARule, CountOf(APoint, ARule)]));
  end;
  Result := TTexts.Fmt(TTextId.HistoryBiggest, [APoint.When, APoint.Build, APoint.Total, BiggestOf(APoint)]);
end;

function TAtlasBaselineViewModel.History(const ARule: string): TArray<string>;
var
  mPoint: TAtlasBaselineHistoryPoint;
begin
  Result := nil;
  for mPoint in FHistory do
  begin
    Result := Result + [HistoryLine(mPoint, ARule)];
  end;
  if Length(Result) = 0 then
  begin
    Result := [TTexts.Text(TTextId.HistoryNone)];
  end;
end;

{ Aufgaben }

function SuggestionFor(const AEstimate: TAtlasBaselineEstimate): string;
begin
  if (AEstimate.Choice = 0) and (AEstimate.Manual = 0) then
  begin
    Exit(TTexts.Text(TTextId.SuggestSafe));
  end;
  if AEstimate.Safe > 0 then
  begin
    Exit(TTexts.Text(TTextId.SuggestMixed));
  end;
  if AEstimate.Choice >= AEstimate.Manual then
  begin
    Exit(TTexts.Text(TTextId.SuggestChoice));
  end;
  Result := TTexts.Text(TTextId.SuggestNone);
end;

/// <summary>Eine Aufgabenzeile für die Gruppen AGroups einer Regel in einem Package.</summary>
function TaskLine(const ARule, APackage: string; const AGroups: TArray<TAtlasBaselineGroup>): string;
var
  mGroup: TAtlasBaselineGroup;
  mFiles: TDictionary<string, Boolean>;
  mEntries, mFixable, mWithFix: Integer;
begin
  mEntries := 0;
  mFixable := 0;
  mWithFix := 0;
  mFiles := TDictionary<string, Boolean>.Create;
  try
    for mGroup in AGroups do
    begin
      Inc(mEntries, mGroup.Count);
      Inc(mFixable, mGroup.Fixable);
      Inc(mWithFix, mGroup.WithFix);
      mFiles.AddOrSetValue(TPathKeys.KeyOf(mGroup.Path), True);
    end;
    Result := TTexts.Fmt(TTextId.TasksLine, [ARule, APackage, mEntries, mFiles.Count, mFixable,
      SuggestionFor(TAtlasBaselineReports.Estimate(mEntries, 0, mFixable, mWithFix))]);
  finally
    mFiles.Free;
  end;
end;

/// <summary>Gruppen mit Treffer einer Regel nach Package, in der Reihenfolge des ersten Auftretens.</summary>
function ByPackage(const ARule: TAtlasBaselineRule; out APackages: TArray<string>): TArray<TArray<TAtlasBaselineGroup>>;
var
  mGroup: TAtlasBaselineGroup;
  mPackage: string;
  mAt: Integer;
begin
  Result := nil;
  APackages := nil;
  for mGroup in ARule.Groups do
  begin
    if mGroup.Absent then
    begin
      Continue;
    end;
    mPackage := TAtlasBaselineReports.PackageOf(mGroup.Path);
    if mPackage = '' then
    begin
      mPackage := TTexts.Text(TTextId.TasksRoot);
    end;
    mAt := IndexOfText(APackages, mPackage);
    if mAt < 0 then
    begin
      APackages := APackages + [mPackage];
      SetLength(Result, Length(APackages));
      mAt := High(APackages);
    end;
    Result[mAt] := Result[mAt] + [mGroup];
  end;
end;

function TAtlasBaselineViewModel.Tasks(const ARules: TArray<string>): string;
var
  mRule: TAtlasBaselineRule;
  mPackages: TArray<string>;
  mGroups: TArray<TArray<TAtlasBaselineGroup>>;
  mLines: TArray<string>;
  mGroup: TAtlasBaselineGroup;
  mEntries, mRules, I: Integer;
begin
  mLines := nil;
  mEntries := 0;
  mRules := 0;
  for mRule in FReport.Rules do
  begin
    if not Selected(ARules, mRule.Rule) then
    begin
      Continue;
    end;
    mGroups := ByPackage(mRule, mPackages);
    if Length(mGroups) > 0 then
    begin
      Inc(mRules);
    end;
    for I := 0 to High(mGroups) do
    begin
      mLines := mLines + [TaskLine(mRule.Rule, mPackages[I], mGroups[I])];
      for mGroup in mGroups[I] do
      begin
        Inc(mEntries, mGroup.Count);
      end;
    end;
  end;
  if Length(mLines) = 0 then
  begin
    Exit(TTexts.Text(TTextId.TasksNone));
  end;
  Result := '### ' + TTexts.Fmt(TTextId.TasksTitle, [mEntries, mRules]) + sLineBreak + sLineBreak +
    string.Join(sLineBreak, mLines) + sLineBreak;
end;

end.
