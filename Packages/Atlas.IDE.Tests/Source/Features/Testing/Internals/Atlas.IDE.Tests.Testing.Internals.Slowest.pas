/// <summary>Befehl „Langsamste Tests zeigen“: Ergebnisse der Sitzung merken und im Fenster zeigen.</summary>
/// <remarks>
/// Befehl „Langsamste Tests zeigen“ (#1772, tests.showDuration):
/// - Nach jedem gemeldeten Lauf (Haken OnReported des Läufers) merkt sich das
///   Modul die Ergebnisse des Testprojekts dieser Sitzung; ein neuer Lauf
///   ersetzt die Tests gleichen Namens, ein anderes Testprojekt beginnt neu.
///   Den Lauf reicht es danach an ANext weiter.
/// - Der Befehl zeigt das Fenster TAtlasTestsHost.Dialogs.Slowest mit allen Tests mit
///   Dauer, der langsamste zuerst; die gewählte Zeile öffnet den Methodenkopf
///   des Tests im Editor. Mit tests.slowdown (#2398) stehen dazu der Median der Läufe davor, die Verlaufsreihe und die
///   Marke „langsamer geworden“ in der Liste; den Vergleich liefert der Verlauf der Läufe (ATrendOf). Schreibt der
///   Logger des Testprojekts Setup und TearDown getrennt (Format 3, #2619), zeigt die Liste dazu die Spalten Setup,
///   Ausführung und TearDown je Test; ohne sie bleibt es bei der Dauer.
/// - Ohne Ergebnisse mit Dauer eine Zeile in der Meldungsansicht.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Slowest;

interface

uses
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Durations,
  Atlas.IDE.Tests.Testing.Internals.Phases,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  TAtlasIdeTestSlowest = class
  private
    FTests: TAtlasIdeTests;
    FNext: TAtlasTestsReportedProc;
    FTrendOf: TAtlasTestProjectTrendOf;
    /// <summary>Testprojekt der gemerkten Ergebnisse; '' ohne.</summary>
    FProject: string;
    FCases: TArray<TTestCaseResult>;
    /// <summary>Zeiten von Setup, Test und TearDown der gemerkten Läufe (#2619).</summary>
    FPhases: TAtlasTestPhaseRun;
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
    /// <summary>Ergebnisse der Tests des Testprojekts in dieser Sitzung.</summary>
    property Cases: TArray<TTestCaseResult> read FCases;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.TestNavigation,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Texts;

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
  FPhases := Default(TAtlasTestPhaseRun);
  inherited;
end;

procedure TAtlasIdeTestSlowest.Open(const AFullName: string);
begin
  TAtlasIdeTestNavigation.Open(FTests, FProject, AFullName);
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
    FPhases := Default(TAtlasTestPhaseRun);
  end;
  FProject := ATarget.Project;
  // Fälle, die es nicht mehr gibt, hat das Ergebnisbuch schon verworfen.
  FCases := TAtlasTestRun.MergedKnown(FCases, ARun.Cases, FTests.Report.Cases);
  FPhases := TAtlasTestPhases.Merged(FPhases, TAtlasTestPhases.Parse(ARun.LogFile));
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
  mSlowMs := TAtlasTestingSettings.Current.TestsSlowMs;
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
  mList.HasPhases := TAtlasTestPhases.AddTo(mRows, FPhases, FormatSettings.DecimalSeparator);
  mList.Rows := mRows;
  mList.SlowerCount := TAtlasTestDurations.SlowerCount(mRows);
  mList.SlowMs := mSlowMs;
  mList.Factor := TAtlasTestingSettings.Current.TestsSlowdownFactor;
  mList.MinMs := TAtlasTestingSettings.Current.TestsSlowdownMinMs;
  mChosen := TAtlasTestsHost.Dialogs.Slowest(mList);
  if (mChosen >= 0) and (mChosen <= High(mRows)) then
  begin
    Open(mRows[mChosen].Test);
  end;
end;

end.
