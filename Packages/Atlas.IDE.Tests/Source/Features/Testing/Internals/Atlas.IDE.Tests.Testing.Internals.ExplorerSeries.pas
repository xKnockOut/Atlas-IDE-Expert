/// <summary>Serien, Benchmarks und Spurensuche im Kontextmenü des Baums im Fenster „Atlas-Tests“.</summary>
/// <remarks>
/// Serien, Benchmarks und Spurensuche im Kontextmenü des Baums im Fenster „Atlas-Tests“, aus
/// Atlas.IDE.Tests.Testing.Internals.ExplorerController gelöst:
/// - „N-mal ausführen“, „In zufälliger Reihenfolge“, „Mit dieser Reihenfolge erneut“ und „Abbrechen“ (#1782,
///   Atlas.IDE.Tests.Testing.Internals.SeriesRun),
/// - „Benchmark messen“ (#2622, Testing.Internals.BenchmarkRun; nur mit einem Benchmark in der Auswahl frei),
/// - „Mit Spurensuche ausführen“ (#2625, Testing.Internals.TracesRun): je Fixture ein Lauf bzw. ein Lauf für
///   die ganze Auswahl,
/// - „Zuletzt rote zuerst“ (#2401, tests.failedFirst) und das Abbrechen des Rests eines geteilten Laufs im Eintrag
///   „Testserie oder Rest abbrechen“ (Atlas.IDE.Tests.Testing.Internals.Report),
/// - „Verursacher suchen“ (#2400, Testing.Internals.BisectRun, tests.bisect); Abbrechen beendet zuerst den
///   Rest, dann die Suche, sonst die Serie,
/// - „Verursachenden Commit suchen“ (#3932) und „Ursache unter meinen Änderungen suchen“ (#4003,
///   Testing.Internals.BreakingRun); beim Abbrechen kommen sie nach „Verursacher suchen“ und vor der Serie.
/// Die Auswahl im Baum liefert das Fenster über TAtlasTestSelectionSource; Serien, Benchmark und Spuren gehören dem
/// Aufrufer (Atlas.IDE.Tests.Testing.Internals.MeasuringPart) und leben länger als die Einträge.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ExplorerSeries;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun,
  Atlas.IDE.Tests.Testing.Internals.BenchmarkRun,
  Atlas.IDE.Tests.Testing.Internals.TracesRun,
  Atlas.IDE.Tests.Testing.Internals.BisectRun,
  Atlas.IDE.Tests.Testing.Internals.BreakingRun,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  /// <summary>Auswahl im Baum: gelesene Testunits, Knoten und die gewählten Knoten (Chosen leer = keine Auswahl).
  /// </summary>
  TAtlasTestSelection = record
    Units: TArray<TAtlasTestUnitInput>;
    Nodes: TArray<TAtlasTestNode>;
    Chosen: TArray<Integer>;
  end;

  /// <summary>Holt die Auswahl im Baum; AWithMessage: ohne Auswahl meldet das Fenster es dem Benutzer.</summary>
  TAtlasTestSelectionSource = reference to function(AWithMessage: Boolean): TAtlasTestSelection;

  TAtlasIdeExplorerSeries = class
  private
    FTests: TAtlasIdeTests;
    FSeries: TAtlasIdeTestSeries;
    FBenchmark: TAtlasIdeTestBenchmark;
    FTraces: TAtlasIdeTestTraces;
    FBisect: TAtlasIdeTestBisect;
    /// <summary>Suchen nach dem verursachenden Commit und Block.</summary>
    FBreaking: TAtlasIdeBreakingSearch;
  public
    /// <summary>ATests, ASeries, ABenchmark, ATraces, ABisect und ABreaking gehören dem Aufrufer und leben länger.
    /// </summary>
    constructor Create(ATests: TAtlasIdeTests; ASeries: TAtlasIdeTestSeries; ABenchmark: TAtlasIdeTestBenchmark;
      ATraces: TAtlasIdeTestTraces; ABisect: TAtlasIdeTestBisect; ABreaking: TAtlasIdeBreakingSearch);
    /// <summary>Einträge des Kontextmenüs mit der Auswahl aus ASource.</summary>
    function Handlers(const ASource: TAtlasTestSelectionSource): TAtlasTestsSeriesHandlers;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Internals.Series,
  Atlas.IDE.Tests.Testing.Internals.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Internals.Settings;

type
  /// <summary>Gewählte Knoten als Serie (#1782) der Art AKind; False ohne Auswahl.</summary>
  TAtlasTestSeriesChoice = reference to function(AKind: TAtlasTestSeriesKind; out AFileName: string;
    out ASubject: TAtlasTestSeriesSubject; out ANames: TArray<string>): Boolean;
  /// <summary>Startet eine Serie mit den gewählten Knoten: Datei, Gegenstand und Namen.</summary>
  TAtlasTestSeriesStart = reference to procedure(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
    const ANames: TArray<string>);

/// <summary>Gewählte Knoten als Serie (#1782) der Art AKind: Datei, Gegenstand und Namen (Repeated alle Namen,
/// Shuffled je Test bzw. Fall ein Name, Benchmark nur die Benchmarks, #2622). False ohne Auswahl.</summary>
function SeriesChoice(ASource: TAtlasTestSelectionSource; AKind: TAtlasTestSeriesKind; out AFileName: string;
  out ASubject: TAtlasTestSeriesSubject; out ANames: TArray<string>): Boolean;
var
  mSelection: TAtlasTestSelection;
  mNode: TAtlasTestNode;
begin
  AFileName := '';
  ASubject := Default(TAtlasTestSeriesSubject);
  ANames := nil;
  mSelection := ASource(True);
  Result := Length(mSelection.Chosen) > 0;
  if not Result then
  begin
    Exit;
  end;
  mNode := mSelection.Nodes[mSelection.Chosen[0]];
  AFileName := mNode.FileName;
  ASubject := TAtlasTestExplorerChoice.SubjectOf(mSelection.Units[mNode.UnitIndex].Found, mNode);
  case AKind of
    TAtlasTestSeriesKind.Shuffled:
      ANames := TAtlasTestExplorerChoice.ShuffleNames(mSelection.Units, mSelection.Nodes, mSelection.Chosen);
    TAtlasTestSeriesKind.Benchmark:
      ANames := TAtlasTestExplorerChoice.BenchmarkNames(mSelection.Units, mSelection.Nodes, mSelection.Chosen,
        TAtlasBenchmarkTargets.CategoryOfFile(AFileName));
  else
    ANames := TAtlasTestExplorer.RunNames(mSelection.Units, mSelection.Nodes, mSelection.Chosen);
  end;
end;

/// <summary>Auswahl für die Einträge des Menüs: Serie der Art AKind aus ASource.</summary>
function ChoiceOf(ASource: TAtlasTestSelectionSource): TAtlasTestSeriesChoice;
begin
  Result :=
    function(AKind: TAtlasTestSeriesKind; out AFileName: string; out ASubject: TAtlasTestSeriesSubject;
      out ANames: TArray<string>): Boolean
    begin
      Result := SeriesChoice(ASource, AKind, AFileName, ASubject, ANames);
    end;
end;

/// <summary>Eintrag des Kontextmenüs für eine Serie der Art AKind: holt die Auswahl aus AChoice und startet mit ihr
/// AStart; ohne Auswahl nichts.</summary>
function SeriesAction(AKind: TAtlasTestSeriesKind; AChoice: TAtlasTestSeriesChoice;
  AStart: TAtlasTestSeriesStart): TProc;
begin
  Result :=
    procedure
    var
      mFileName: string;
      mSubject: TAtlasTestSeriesSubject;
      mNames: TArray<string>;
    begin
      if AChoice(AKind, mFileName, mSubject, mNames) then
      begin
        AStart(mFileName, mSubject, mNames);
      end;
    end;
end;

/// <summary>Gehört zu den gewählten Knoten ein Benchmark (#2622)? Ohne Auswahl nein, ohne Meldung.</summary>
function BenchmarkSelected(ASource: TAtlasTestSelectionSource): Boolean;
var
  mSelection: TAtlasTestSelection;
begin
  mSelection := ASource(False);
  Result := (Length(mSelection.Chosen) > 0) and (Length(TAtlasTestExplorerChoice.BenchmarkNames(mSelection.Units,
    mSelection.Nodes, mSelection.Chosen, TAtlasBenchmarkTargets.CategoryOfFile(
    mSelection.Nodes[mSelection.Chosen[0]].FileName))) > 0);
end;

/// <summary>Alle Namen der Gruppen hintereinander als eine Gruppe; leer ohne Namen.</summary>
function WholeGroup(const AGroups: TArray<TArray<string>>): TArray<TArray<string>>;
var
  mGroup, mNames: TArray<string>;
begin
  mNames := nil;
  for mGroup in AGroups do
  begin
    mNames := mNames + mGroup;
  end;
  Result := nil;
  if Length(mNames) > 0 then
  begin
    Result := TArray<TArray<string>>.Create(mNames);
  end;
end;

/// <summary>Gewählte Knoten mit Spurensuche (#2625) ausführen: je Fixture ein Lauf, mit AWhole ein Lauf für alle.
/// </summary>
procedure TraceChosen(ATraces: TAtlasIdeTestTraces; ASource: TAtlasTestSelectionSource; AWhole: Boolean);
var
  mSelection: TAtlasTestSelection;
  mSteps: TArray<TAtlasTraceStep>;
  mGroups, mWhole: TArray<TArray<string>>;
  mNode: TAtlasTestNode;
begin
  mSelection := ASource(True);
  if Length(mSelection.Chosen) = 0 then
  begin
    Exit;
  end;
  mNode := mSelection.Nodes[mSelection.Chosen[0]];
  mSteps := TAtlasTestExplorerChoice.TraceSteps(mSelection.Units, mSelection.Nodes, mSelection.Chosen, mGroups);
  if AWhole then
  begin
    // Ein Lauf für das Ganze: alle Namen in einer Gruppe, ohne Zeilen je Fixture.
    mWhole := WholeGroup(mGroups);
    mGroups := mWhole;
    mSteps := nil;
  end;
  ATraces.TraceNames(mNode.FileName, TAtlasTestExplorerChoice.SubjectOf(mSelection.Units[mNode.UnitIndex].Found,
    mNode), mSteps, mGroups);
end;

/// <summary>Eintrag „Mit Spurensuche ausführen“ (#2625) über ATraces; AWhole: ein Lauf für die ganze Auswahl.
/// </summary>
function TracesAction(ATraces: TAtlasIdeTestTraces; ASource: TAtlasTestSelectionSource; AWhole: Boolean): TProc;
begin
  Result :=
    procedure
    begin
      TraceChosen(ATraces, ASource, AWhole);
    end;
end;

/// <summary>Sagt, ob die Auswahl aus ASource einen Benchmark enthält.</summary>
function BenchmarkCheck(ASource: TAtlasTestSelectionSource): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := BenchmarkSelected(ASource);
    end;
end;

/// <summary>Schaltet tests.failedFirst (#2401) um; der Lauf danach plant je nach Stand neu.</summary>
procedure ToggleFailedFirst;
var
  mNext: TAtlasTestingValues;
begin
  mNext := TAtlasTestingSettings.Stored;
  mNext.TestsFailedFirst := not mNext.TestsFailedFirst;
  TAtlasTestingSettings.Update(mNext);
end;

/// <summary>Abbrechen und Laufzustand im Menü: Zuerst endet der Rest eines geteilten Laufs (ATests.Report, #2401),
/// dann die Suche ABisect (#2400) bzw. ABreaking (#3932, #4003), sonst die Serie ASeries.</summary>
procedure CancelHandlers(var AHandlers: TAtlasTestsSeriesHandlers; ASeries: TAtlasIdeTestSeries;
  ABisect: TAtlasIdeTestBisect; ABreaking: TAtlasIdeBreakingSearch; ATests: TAtlasIdeTests);
var
  mBreaking: TAtlasIdeBreakingSearch;
  mSeries: TAtlasIdeTestSeries;
  mBisect: TAtlasIdeTestBisect;
  mTests: TAtlasIdeTests;
begin
  mSeries := ASeries;
  mBisect := ABisect;
  mBreaking := ABreaking;
  mTests := ATests;
  AHandlers.OnCancel :=
    procedure
    begin
      if mTests.Report.RestPending then
      begin
        mTests.Report.CancelRest;
      end
      else if mBisect.Running then
      begin
        mBisect.Cancel;
      end
      else if mBreaking.Running then
      begin
        mBreaking.Cancel;
      end
      else
      begin
        mSeries.Cancel;
      end;
    end;
  AHandlers.Running :=
    function: Boolean
    begin
      Result := mSeries.Running or mBisect.Running or mBreaking.Running or mTests.Report.RestPending;
    end;
end;

/// <summary>Eintrag „Verursacher suchen“ (#2400) über ABisect mit den gewählten Namen aus AChoice und der Schalter
/// tests.bisect.</summary>
procedure BisectHandlers(var AHandlers: TAtlasTestsSeriesHandlers; ABisect: TAtlasIdeTestBisect;
  AChoice: TAtlasTestSeriesChoice);
var
  mBisect: TAtlasIdeTestBisect;
  mChoice: TAtlasTestSeriesChoice;
begin
  mBisect := ABisect;
  mChoice := AChoice;
  AHandlers.OnBisect :=
    procedure
    var
      mFileName: string;
      mSubject: TAtlasTestSeriesSubject;
      mNames: TArray<string>;
    begin
      if mChoice(TAtlasTestSeriesKind.Repeated, mFileName, mSubject, mNames) then
      begin
        mBisect.StartNames(mFileName, mNames);
      end;
    end;
  AHandlers.Bisect :=
    function: Boolean
    begin
      Result := TAtlasTestingSettings.Current.TestsBisect;
    end;
end;

/// <summary>Eintrag der Suche AKind (#3932, #4003) über ABreaking mit den gewählten Namen aus AChoice.</summary>
function BreakingAction(ABreaking: TAtlasIdeBreakingSearch; AKind: TAtlasBreakingKind;
  AChoice: TAtlasTestSeriesChoice): TProc;
begin
  Result := SeriesAction(TAtlasTestSeriesKind.Repeated, AChoice,
    procedure(const AFileName: string; const ASubject: TAtlasTestSeriesSubject; const ANames: TArray<string>)
    begin
      ABreaking.StartNames(AKind, AFileName, ANames);
    end);
end;

/// <summary>Sagt, ob die Suche AKind eingeschaltet ist.</summary>
function BreakingWanted(AKind: TAtlasBreakingKind): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := TAtlasIdeBreakingSearch.Wanted(AKind);
    end;
end;

/// <summary>Einträge für Serien (#1782) über ASeries: Wiederholen, Mischen, erneut und der Schalter „Zuletzt rote
/// zuerst“ (#2401).</summary>
function SeriesHandlers(ASeries: TAtlasIdeTestSeries; AChoice: TAtlasTestSeriesChoice): TAtlasTestsSeriesHandlers;
var
  mSeries: TAtlasIdeTestSeries;
begin
  mSeries := ASeries;
  Result := Default(TAtlasTestsSeriesHandlers);
  Result.OnRepeat := SeriesAction(TAtlasTestSeriesKind.Repeated, AChoice, mSeries.RepeatNames);
  Result.OnShuffle := SeriesAction(TAtlasTestSeriesKind.Shuffled, AChoice, mSeries.ShuffleNames);
  Result.OnShuffleAgain := mSeries.ShuffleAgain;
  Result.CanShuffleAgain :=
    function: Boolean
    begin
      Result := mSeries.CanShuffleAgain;
    end;
  Result.OnFailedFirst := ToggleFailedFirst;
  Result.FailedFirst :=
    function: Boolean
    begin
      Result := TAtlasTestingSettings.Current.TestsFailedFirst;
    end;
end;

{ TAtlasIdeExplorerSeries }

constructor TAtlasIdeExplorerSeries.Create(ATests: TAtlasIdeTests; ASeries: TAtlasIdeTestSeries;
  ABenchmark: TAtlasIdeTestBenchmark; ATraces: TAtlasIdeTestTraces; ABisect: TAtlasIdeTestBisect;
  ABreaking: TAtlasIdeBreakingSearch);
begin
  inherited Create;
  FTests := ATests;
  FSeries := ASeries;
  FBenchmark := ABenchmark;
  FTraces := ATraces;
  FBisect := ABisect;
  FBreaking := ABreaking;
end;

function TAtlasIdeExplorerSeries.Handlers(const ASource: TAtlasTestSelectionSource): TAtlasTestsSeriesHandlers;
var
  mChoice: TAtlasTestSeriesChoice;
begin
  mChoice := ChoiceOf(ASource);
  Result := SeriesHandlers(FSeries, mChoice);
  CancelHandlers(Result, FSeries, FBisect, FBreaking, FTests);
  BisectHandlers(Result, FBisect, mChoice);
  // Verursachender Commit (#3932) und Block (#4003).
  Result.OnBreakingCommit := BreakingAction(FBreaking, TAtlasBreakingKind.Commit, mChoice);
  Result.BreakingCommit := BreakingWanted(TAtlasBreakingKind.Commit);
  Result.OnBreakingChange := BreakingAction(FBreaking, TAtlasBreakingKind.Change, mChoice);
  Result.BreakingChange := BreakingWanted(TAtlasBreakingKind.Change);
  // Benchmark messen (#2622) und Spurensuche (#2625) im selben Menü.
  Result.OnBenchmark := SeriesAction(TAtlasTestSeriesKind.Benchmark, mChoice, FBenchmark.MeasureNames);
  Result.CanBenchmark := BenchmarkCheck(ASource);
  Result.OnTraces := TracesAction(FTraces, ASource, False);
  Result.OnTracesRun := TracesAction(FTraces, ASource, True);
end;

end.
