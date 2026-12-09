unit Atlas.IDE.Tests.Testing.Slowest;

// Befehl „Langsamste Tests zeigen“ (#1772, tests.showDuration):
// - Nach jedem gemeldeten Lauf (Haken OnReported des Läufers) merkt sich das
//   Modul die Ergebnisse des Testprojekts dieser Sitzung; ein neuer Lauf
//   ersetzt die Tests gleichen Namens, ein anderes Testprojekt beginnt neu.
//   Den Lauf reicht es danach an ANext weiter.
// - Der Befehl zeigt das Fenster TAtlasTestsHost.Dialogs.Slowest mit allen Tests mit
//   Dauer, der langsamste zuerst; die gewählte Zeile öffnet den Methodenkopf
//   des Tests im Editor. Mit tests.slowdown (#2398) stehen dazu der Median der Läufe davor, die Verlaufsreihe und die
//   Marke „langsamer geworden“ in der Liste; den Vergleich liefert der Verlauf der Läufe (ATrendOf).
// - Ohne Ergebnisse mit Dauer eine Zeile in der Meldungsansicht.

interface

uses
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Durations,
  Atlas.IDE.Tests.Testing.Runner;

type
  TAtlasIdeTestSlowest = class
  private
    FTests: TAtlasIdeTests;
    FNext: TAtlasTestsReportedProc;
    FTrendOf: TAtlasTestProjectTrendOf;
    /// <summary>Testprojekt der gemerkten Ergebnisse; '' ohne.</summary>
    FProject: string;
    FCases: TArray<TTestCaseResult>;
    /// <summary>Methodenkopf des Tests AFullName öffnen; sonst eine Meldung.</summary>
    procedure Open(const AFullName: string);
    /// <summary>Vergleich mit den Läufen davor für das Testprojekt der gemerkten Ergebnisse; nil ohne ATrendOf.
    /// </summary>
    function TrendOfProject: TAtlasTestTrendOf;
  public
    /// <summary>ATests gehört dem Aufrufer und lebt länger; ANext bekommt jeden Lauf danach (nil = keiner); ATrendOf
    /// fragt den Verlauf der Läufe nach dem Vergleich mit den Läufen davor (nil = keiner, #2398).</summary>
    constructor Create(ATests: TAtlasIdeTests; const ANext: TAtlasTestsReportedProc;
      const ATrendOf: TAtlasTestProjectTrendOf);
    destructor Destroy; override;
    /// <summary>Ergebnisse aus ARun merken (Haken OnReported).</summary>
    procedure Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
    /// <summary>Befehl „Langsamste Tests zeigen“.</summary>
    procedure Run;
    property Cases: TArray<TTestCaseResult> read FCases;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tests.Testing.Debugger,
  Atlas.IDE.Tests.Testing.Host,
  Atlas.IDE.Tests.Testing.Texts;

{ TAtlasIdeTestSlowest }

constructor TAtlasIdeTestSlowest.Create(ATests: TAtlasIdeTests; const ANext: TAtlasTestsReportedProc;
  const ATrendOf: TAtlasTestProjectTrendOf);
begin
  inherited Create;
  FTests := ATests;
  FNext := ANext;
  FTrendOf := ATrendOf;
end;

destructor TAtlasIdeTestSlowest.Destroy;
begin
  FNext := nil;
  FTrendOf := nil;
  FCases := nil;
  inherited;
end;

procedure TAtlasIdeTestSlowest.Open(const AFullName: string);
var
  mFileName: string;
  mLine: Integer;
begin
  if not TAtlasIdeTestDebugger.LocateByName(FProject, AFullName, mFileName, mLine) then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsSlowestNotFound, [AFullName]));
    Exit;
  end;
  // LocateByName zählt ab 1, der Editor ab 0.
  TAtlasIdeNavigation.GoToLocation(mFileName, Max(mLine - 1, 0), 0);
end;

function TAtlasIdeTestSlowest.TrendOfProject: TAtlasTestTrendOf;
begin
  Result := nil;
  if not Assigned(FTrendOf) then
  begin
    Exit;
  end;
  Result :=
    function(const ACase: TTestCaseResult; out ATrend: TAtlasTestTrend): Boolean
    begin
      Result := FTrendOf(FProject, ACase, ATrend);
    end;
end;

procedure TAtlasIdeTestSlowest.Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
begin
  if not SameText(ATarget.Project, FProject) then
  begin
    FCases := nil;
  end;
  FProject := ATarget.Project;
  FCases := TAtlasTestRun.Merged(FCases, ARun.Cases);
  if Assigned(FNext) then
  begin
    FNext(ATarget, ARun);
  end;
end;

procedure TAtlasIdeTestSlowest.Run;
var
  mList: TAtlasTestSlowList;
  mRows: TArray<TAtlasTestSlowRow>;
  mSlowMs, mChosen, mIndex: Integer;
begin
  if not TAtlasSettings.Current.TestsShowDuration then
  begin
    Exit;
  end;
  mSlowMs := TAtlasSettings.Current.TestsSlowMs;
  mRows := TAtlasTestDurations.Rows(FCases, mSlowMs, FormatSettings.DecimalSeparator, TrendOfProject(),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.SlowerLabel));
  if Length(mRows) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsSlowestNone));
    Exit;
  end;
  for mIndex := 0 to High(mRows) do
  begin
    mRows[mIndex].Caption := mRows[mIndex].DurationText;
    if mRows[mIndex].Slow then
    begin
      mRows[mIndex].Caption := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensSlow, [mRows[mIndex].DurationText]);
    end;
  end;
  mList := Default(TAtlasTestSlowList);
  mList.Rows := mRows;
  mList.SlowerCount := TAtlasTestDurations.SlowerCount(mRows);
  mList.SlowMs := mSlowMs;
  mList.Factor := TAtlasSettings.Current.TestsSlowdownFactor;
  mList.MinMs := TAtlasSettings.Current.TestsSlowdownMinMs;
  mChosen := TAtlasTestsHost.Dialogs.Slowest(mList);
  if (mChosen >= 0) and (mChosen <= High(mRows)) then
  begin
    Open(mRows[mChosen].Test);
  end;
end;

end.
