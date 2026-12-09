unit Atlas.IDE.Tests.Testing.ExplorerController;

// Fenster „Atlas-Tests“ (#1776, tests.window) in der IDE:
// - Testprojekte der Projektgruppe (Hauptdatei mit DUnitX.TestFramework); bei
//   mehreren wählt der Benutzer oben, vorgewählt ist das aktive Testprojekt.
// - Testunits: die .pas-Dateien des Testprojekts, die DUnitX verwenden, mit
//   Atlas.Text.DUnitX gelesen (Puffer der IDE, sonst Platte; ohne Server).
//   Gelesen wird beim Öffnen, nach jedem Lauf, nach dem Speichern einer
//   Unit des Testprojekts und mit „Neu einlesen“; ungeänderte Dateien kommen
//   aus dem Zwischenspeicher (Änderungszeit, Atlas.IDE.Tests.Testing.UnitScans).
// - Ergebnisse: Nach jedem gemeldeten Lauf (Haken OnReported des Läufers)
//   merkt sich das Fenster die Ergebnisse je Testprojekt dieser Sitzung und
//   reicht den Lauf an ANext weiter; veraltete (#1770) und wackelnde Tests
//   (#1773) über AQueries. Die Einzelheiten eines wackelnden Tests zeigen
//   seinen Verlauf; „Wackelnde Tests zeigen“ öffnet das Fenster mit genau dem
//   Filter „wackelt“ (Show mit AFlakyOnly).
//   Der Teststand in der Statusleiste (#1777) liest die Ergebnisse über
//   StatusInput.
// - Baum, Filter, Suche und Auswahl: Atlas.IDE.Tests.Testing.Explorer; Darstellung: das Dockfenster
//   (IAtlasTestsExplorerWindow über TAtlasTestsHost) mit seinem Inhalt IAtlasTestsExplorerView.
// - Ausführen über den Läufer (#69): „Alle ausführen“ baut das Testprojekt
//   und startet alle Tests, „Ausgewählte ausführen“ genau die gewählten
//   (--run mit ihren Namen), „Ausgewählte debuggen“ startet sie im Debugger
//   (#585; Haltepunkt am Anfang nur bei einem einzelnen Test). Das
//   Kontextmenü des Baums führt die Auswahl N-mal bzw. einzeln in zufälliger
//   Reihenfolge aus (#1782, Atlas.IDE.Tests.Testing.SeriesRun) und misst die Benchmarks der Auswahl (#2622,
//   Atlas.IDE.Tests.Testing.BenchmarkRun; der Eintrag ist nur mit einem Benchmark in der Auswahl frei) und führt die
//   Auswahl mit Spurensuche aus (#2625, Atlas.IDE.Tests.Testing.TracesRun: je Fixture ein Lauf oder ein Lauf).
// - Testlisten (#2167): Reiter, Kopfzeile und Ausführen in
//   Atlas.IDE.Tests.Testing.ListCommands (TAtlasIdeTestLists.Instance); das Fenster liefert
//   ihnen den Stand (Connect) und zeigt im Reiter einer Liste nur deren Tests.
// - Protokoll je Test (#2168, tests.log): Atlas.IDE.Tests.Testing.ExplorerLog merkt
//   sich das Protokoll der Läufe; der Reiter „Protokoll (n)“ zeigt es zum
//   gewählten Test, Fall bzw. zur Fixture.
// - Nach einem Lauf, der schiefging (Fehlschläge, kein Bericht, Zeitgrenze),
//   zeigt ShowFailedRun das Fenster mit dem Testprojekt des Laufs und holt
//   es nach vorn (#2467, tests.window.openOnFailure).
// - Ein Zeitgeber folgt dem Läufer (Lauf beginnt bzw. endet), solange das
//   Fenster zu sehen ist (Atlas.IDE.Tests.Testing.ExplorerTicker); er lebt nur so
//   lange wie dieses Objekt.
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Explorer,
  Atlas.IDE.Tests.Testing.Series,
  Atlas.IDE.Tests.Testing.StatusField,
  Atlas.IDE.Tests.Testing.UnitScans,
  Atlas.IDE.Tests.Testing.Runner,
  Atlas.IDE.Tests.Testing.Debugger,
  Atlas.IDE.Tests.Testing.SeriesRun,
  Atlas.IDE.Tests.Testing.BenchmarkRun,
  Atlas.IDE.Tests.Testing.TracesRun,
  Atlas.IDE.Tests.Testing.ListCommands,
  Atlas.IDE.Tests.Testing.ExplorerLog,
  Atlas.IDE.Tests.Testing.ExplorerTicker,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  /// <summary>Testlisten (#2167) für die Composition, ohne eigene Zeile in deren uses.</summary>
  TAtlasIdeTestLists = Atlas.IDE.Tests.Testing.ListCommands.TAtlasIdeTestLists;

  TAtlasIdeTestExplorer = class
  private type
    /// <summary>Ergebnisse eines Testprojekts dieser Sitzung und Ende und Dauer des letzten Laufs.</summary>
    TProjectRun = record
      Cases: TArray<TTestCaseResult>;
      At: TDateTime;
      DurationMs: Int64;
    end;
  private
    FTests: TAtlasIdeTests;
    FDebugger: TAtlasIdeTestDebugger;
    FSeries: TAtlasIdeTestSeries;
    FBenchmark: TAtlasIdeTestBenchmark;
    FTraces: TAtlasIdeTestTraces;
    FQueries: TAtlasTestStateQueries;
    FNext: TAtlasTestsReportedProc;
    FTicker: TAtlasIdeTestExplorerTicker;
    /// <summary>Ergebnisse je Testprojekt (Schlüssel klein) dieser Sitzung.</summary>
    FResults: TDictionary<string, TProjectRun>;
    /// <summary>Protokoll je Test (#2168) je Testprojekt dieser Sitzung.</summary>
    FLogs: TAtlasIdeTestLogs;
    /// <summary>Gelesene Units des Testprojekts.</summary>
    FScans: TAtlasTestUnitScans;
    /// <summary>Gewähltes Testprojekt (.dproj); '' = noch keins.</summary>
    FProject: string;
    FProjects: TArray<string>;
    FUnits: TArray<TAtlasTestUnitInput>;
    FRefs: TArray<TAtlasTestUnitRef>;
    FNodes: TArray<TAtlasTestNode>;
    procedure Wire(AView: IAtlasTestsExplorerView);
    /// <summary>Testprojekte und Testunits neu lesen, Baum neu bauen und zeigen.</summary>
    procedure Reload;
    procedure ReadProjects;
    procedure ReadUnits;
    /// <summary>Statuszeile des Fensters.</summary>
    function StatusText: string;
    /// <summary>Neuer Stand des Läufers (läuft bzw. neuer Bericht) im Fenster.</summary>
    procedure ShowBusy(ABusy: Boolean);
    /// <summary>Baum mit den aktuellen Filtern zeigen.</summary>
    procedure ShowRows;
    procedure ChooseProject(AIndex: Integer);
    procedure Selected(ANode: Integer);
    procedure OpenNode(ANode: Integer);
    procedure RunAll;
    procedure RunSelected;
    procedure DebugSelected;
    /// <summary>Gewählte Knoten; ohne Auswahl eine Meldung und leer.</summary>
    function Chosen: TArray<Integer>;
    /// <summary>Gewählte Knoten als Serie (#1782): Datei, Gegenstand und Namen (AKind: Repeated alle Namen, Shuffled
    /// je Test bzw. Fall ein Name, Benchmark nur die Benchmarks, #2622). False ohne Auswahl.</summary>
    function SeriesChoice(AKind: TAtlasTestSeriesKind; out AFileName: string; out ASubject: TAtlasTestSeriesSubject;
      out ANames: TArray<string>): Boolean;
    /// <summary>Gewählte Knoten mit Spurensuche (#2625) ausführen: je Fixture ein Lauf, mit AWhole ein Lauf für alle.
    /// </summary>
    procedure TraceChosen(AWhole: Boolean);
  public
    /// <summary>ATests, ADebugger, ASeries, ABenchmark und ATraces gehören dem Aufrufer und leben länger; AQueries
    /// nennt veraltete (#1770) und wackelnde Tests (#1773, je nil = keine); ANext bekommt jeden Lauf danach (nil =
    /// keiner).</summary>
    constructor Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; ASeries: TAtlasIdeTestSeries;
      ABenchmark: TAtlasIdeTestBenchmark; ATraces: TAtlasIdeTestTraces; const AQueries: TAtlasTestStateQueries;
      const ANext: TAtlasTestsReportedProc);
    destructor Destroy; override;
    /// <summary>Fenster „Atlas-Tests“ gewünscht (tests.run und tests.window)?</summary>
    class function Wanted: Boolean; static;
    /// <summary>Ergebnisse aus ARun merken (Haken OnReported).</summary>
    procedure Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
    /// <summary>Eine Datei wurde gespeichert: gehört sie zum Testprojekt, neu lesen.</summary>
    procedure FileSaved(const AFileName: string);
    /// <summary>Befehl „Atlas-Tests“: Fenster zeigen und füllen; mit AFlakyOnly („Wackelnde Tests zeigen“, #1773)
    /// mit genau dem Filter „wackelt“.</summary>
    procedure Show(AFlakyOnly: Boolean);
    /// <summary>tests.window aus: Fenster verstecken.</summary>
    procedure ApplySettings;
    class procedure ThemeChanged; static;
    /// <summary>Stand für den Teststand in der Statusleiste (#1777): Ergebnisse, letzter Lauf und, wenn das
    /// Fenster gerade dieses Testprojekt zeigt, die Zahl der veralteten Tests (sonst -1). Project bleibt leer;
    /// der Aufrufer setzt den Namen.</summary>
    function StatusInput(const AProject: string): TAtlasTestStatusInput;
    /// <summary>Fenster nach einem Lauf von AProject zeigen, der schiefging (#2467): mit diesem Testprojekt, nach
    /// vorn. Nichts mit tests.window.openOnFailure oder tests.window aus.</summary>
    procedure ShowFailedRun(const AProject: string);
  end;

implementation

uses
  System.Math,
  System.DateUtils,
  System.StrUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tests.Testing.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Debug,
  Atlas.IDE.Tests.Testing.Flaky,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tests.Testing.Projects,
  Atlas.IDE.Tests.Testing.Host,
  Atlas.IDE.Tests.Testing.Texts;

function KeyOf(const AFileName: string): string;
begin
  Result := AnsiLowerCase(AFileName);
end;

function ProjectName(const AFileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
end;

/// <summary>Testlisten des Moduls (#2167); nil, solange keine bestehen.</summary>
function Lists: TAtlasIdeTestLists;
begin
  Result := TAtlasIdeTestLists.Instance;
end;

/// <summary>Datei an Zeile ALine (0-basiert) öffnen.</summary>
procedure OpenAt(const AFileName: string; ALine: Integer);
begin
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine, 0);
    end);
end;

type
  /// <summary>Gewählte Knoten als Serie (#1782) der Art AKind; False ohne Auswahl.</summary>
  TAtlasTestSeriesChoice = reference to function(AKind: TAtlasTestSeriesKind; out AFileName: string;
    out ASubject: TAtlasTestSeriesSubject; out ANames: TArray<string>): Boolean;
  /// <summary>Startet eine Serie mit den gewählten Knoten: Datei, Gegenstand und Namen.</summary>
  TAtlasTestSeriesStart = reference to procedure(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
    const ANames: TArray<string>);

/// <summary>Eintrag des Kontextmenüs für eine Serie der Art AKind: holt die Auswahl aus AChoice und startet mit ihr
/// AStart; ohne Auswahl nichts.</summary>
function SeriesAction(AKind: TAtlasTestSeriesKind; const AChoice: TAtlasTestSeriesChoice;
  const AStart: TAtlasTestSeriesStart): TProc;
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

/// <summary>Einträge des Kontextmenüs für Serien (#1782) über ASeries und Benchmarks (#2622) über ABenchmark mit der
/// Auswahl aus AChoice; ACanBenchmark sagt, ob die Auswahl einen Benchmark enthält.</summary>
function SeriesHandlers(ASeries: TAtlasIdeTestSeries; ABenchmark: TAtlasIdeTestBenchmark;
  const AChoice: TAtlasTestSeriesChoice; const ACanBenchmark: TFunc<Boolean>): TAtlasTestsSeriesHandlers;
var
  mSeries: TAtlasIdeTestSeries;
begin
  mSeries := ASeries;
  Result := Default(TAtlasTestsSeriesHandlers);
  Result.OnRepeat := SeriesAction(TAtlasTestSeriesKind.Repeated, AChoice, mSeries.RepeatNames);
  Result.OnShuffle := SeriesAction(TAtlasTestSeriesKind.Shuffled, AChoice, mSeries.ShuffleNames);
  Result.OnBenchmark := SeriesAction(TAtlasTestSeriesKind.Benchmark, AChoice, ABenchmark.MeasureNames);
  Result.CanBenchmark := ACanBenchmark;
  Result.OnShuffleAgain := mSeries.ShuffleAgain;
  Result.OnCancel := mSeries.Cancel;
  Result.Running :=
    function: Boolean
    begin
      Result := mSeries.Running;
    end;
  Result.CanShuffleAgain :=
    function: Boolean
    begin
      Result := mSeries.CanShuffleAgain;
    end;
end;

/// <summary>Gewählte Knoten des Fensters „Atlas-Tests“; ohne Fenster oder Auswahl leer, ohne Meldung.</summary>
function SelectedNodesOfWindow: TArray<Integer>;
var
  mFrame: IAtlasTestsExplorerView;
begin
  Result := nil;
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame <> nil then
  begin
    Result := mFrame.SelectedNodes;
  end;
end;

/// <summary>Gehört zu den gewählten Knoten ein Benchmark (#2622)? Ohne Auswahl nein, ohne Meldung.</summary>
function BenchmarkSelected(const AUnits: TArray<TAtlasTestUnitInput>; const ANodes: TArray<TAtlasTestNode>): Boolean;
var
  mChosen: TArray<Integer>;
begin
  mChosen := SelectedNodesOfWindow;
  Result := (Length(mChosen) > 0) and (Length(TAtlasTestExplorerChoice.BenchmarkNames(AUnits, ANodes, mChosen,
    TAtlasBenchmarkTargets.CategoryOfFile(ANodes[mChosen[0]].FileName))) > 0);
end;

{ TAtlasIdeTestExplorer }

constructor TAtlasIdeTestExplorer.Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  ASeries: TAtlasIdeTestSeries; ABenchmark: TAtlasIdeTestBenchmark; ATraces: TAtlasIdeTestTraces;
  const AQueries: TAtlasTestStateQueries; const ANext: TAtlasTestsReportedProc);
var
  mView: IAtlasTestsExplorerView;
begin
  inherited Create;
  FTests := ATests;
  FDebugger := ADebugger;
  FSeries := ASeries;
  FBenchmark := ABenchmark;
  FTraces := ATraces;
  FQueries := AQueries;
  FNext := ANext;
  FResults := TDictionary<string, TProjectRun>.Create;
  FScans := TAtlasTestUnitScans.Create(TAtlasIdeFiles.LineReader(), nil);
  FLogs := TAtlasIdeTestLogs.Create;
  FTicker := TAtlasIdeTestExplorerTicker.Create(FTests, Reload, ShowBusy);
  // Testlisten (#2167): Stand für Palette, Taste und Reiter; ohne gezeigtes Fenster liest es neu, das Fenster
  // zieht beim nächsten Takt nach.
  if Lists <> nil then
  begin
    Lists.Connect(
      function(AWithUnits: Boolean): TAtlasTestListSource
      begin
        Result := Default(TAtlasTestListSource);
        ReadProjects;
        if AWithUnits then
        begin
          ReadUnits;
          FNodes := TAtlasTestExplorer.Build(FUnits, StatusInput(FProject).Cases);
          FTicker.MarkDirty;
        end;
        Result.Project := FProject;
        Result.Units := FUnits;
        Result.Nodes := FNodes;
      end, ShowRows);
  end;
  if Wanted then
  begin
    // Früh anmelden: Der Desktop stellt das Fenster nur wieder her, wenn die IDE die Kennung kennt.
    TAtlasTestsHost.ExplorerWindow.Prepare;
  end;
  TAtlasTestsHost.ExplorerWindow.SetOnView(Wire);
  mView := TAtlasTestsHost.ExplorerWindow.View;
  if mView <> nil then
  begin
    Wire(mView);
  end;
end;

destructor TAtlasIdeTestExplorer.Destroy;
var
  mView: IAtlasTestsExplorerView;
begin
  // Erst der Zeitgeber, dann das Fenster: Danach erreicht nichts mehr dieses Objekt.
  FreeAndNil(FTicker);
  if Lists <> nil then
  begin
    Lists.Connect(nil, nil);
  end;
  TAtlasTestsHost.ExplorerWindow.SetOnView(nil);
  mView := TAtlasTestsHost.ExplorerWindow.View;
  if mView <> nil then
  begin
    mView.SetHandlers(Default(TAtlasTestsExplorerHandlers));
    mView.SetSeriesHandlers(Default(TAtlasTestsSeriesHandlers));
  end;
  mView := nil;
  TAtlasTestsHost.ExplorerWindow.Release;
  FResults.Free;
  FScans.Free;
  FLogs.Free;
  FQueries := Default(TAtlasTestStateQueries);
  FNext := nil;
  inherited;
end;

procedure TAtlasIdeTestExplorer.Wire(AView: IAtlasTestsExplorerView);
var
  mHandlers: TAtlasTestsExplorerHandlers;
  mSeries: TAtlasTestsSeriesHandlers;
begin
  mHandlers := Default(TAtlasTestsExplorerHandlers);
  mHandlers.OnRunAll := RunAll;
  mHandlers.OnRunSelected := RunSelected;
  mHandlers.OnDebugSelected := DebugSelected;
  mHandlers.OnRefresh :=
    procedure
    begin
      FScans.Clear;
      Reload;
    end;
  mHandlers.OnFilter := ShowRows;
  mHandlers.OnProject := ChooseProject;
  mHandlers.OnOpenNode := OpenNode;
  mHandlers.OnSelect := Selected;
  // TProc<string, Integer> nimmt keine Methode mit const-Parameter (E2010).
  mHandlers.OnOpenLine :=
    procedure(AFileName: string; ALine: Integer)
    begin
      OpenAt(AFileName, ALine);
    end;
  AView.SetHandlers(mHandlers);
  // Serien (#1782) im Kontextmenü des Baums.
  mSeries := SeriesHandlers(FSeries, FBenchmark, SeriesChoice,
    function: Boolean
    begin
      Result := BenchmarkSelected(FUnits, FNodes);
    end);
  // Spurensuche (#2625) im selben Menü.
  mSeries.OnTraces :=
    procedure
    begin
      TraceChosen(False);
    end;
  mSeries.OnTracesRun :=
    procedure
    begin
      TraceChosen(True);
    end;
  AView.SetSeriesHandlers(mSeries);
  if Lists <> nil then
  begin
    Lists.Wire(AView);
  end;
  FTicker.Start;
  Reload;
end;

procedure TAtlasIdeTestExplorer.Reload;
var
  mFrame: IAtlasTestsExplorerView;
  mNames: TArray<string>;
  mProject: string;
begin
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame = nil then
  begin
    FTicker.Synced;
    Exit;
  end;
  ReadProjects;
  ReadUnits;
  FNodes := TAtlasTestExplorer.Build(FUnits, StatusInput(FProject).Cases);
  mNames := nil;
  for mProject in FProjects do
  begin
    mNames := mNames + [ProjectName(mProject)];
  end;
  mFrame.SetProjects(mNames, IndexText(FProject, FProjects));
  if Lists <> nil then
  begin
    Lists.Refresh(FProject);
  end;
  mFrame.SetBusy(FTicker.Synced);
  ShowRows;
end;

procedure TAtlasIdeTestExplorer.ReadProjects;
begin
  FProjects := TAtlasIdeTestProjects.TestProjects('');
  FProject := TAtlasTestExplorerChoice.Project(FProject, FProjects, TAtlasIdeFiles.ActiveProjectFile);
end;

procedure TAtlasIdeTestExplorer.ReadUnits;
var
  mProject: string;
  mFileName: string;
  mScanned: TAtlasTestUnitScan;
  mInput: TAtlasTestUnitInput;
  mRef: TAtlasTestUnitRef;
  mState: TAtlasTestUnitState;
begin
  FUnits := nil;
  FRefs := nil;
  mProject := TAtlasIdeTestProjects.ProjectByFile(FProject);
  if mProject = '' then
  begin
    Exit;
  end;
  for mFileName in TAtlasTestsHost.Ide.ModuleFiles(mProject) do
  begin
    if not SameText(ExtractFileExt(mFileName), '.pas') then
    begin
      Continue;
    end;
    mRef.UnitName := ProjectName(mFileName);
    mRef.FileName := mFileName;
    FRefs := FRefs + [mRef];
    mScanned := FScans.Scan(mFileName);
    if not mScanned.IsTest then
    begin
      Continue;
    end;
    mInput := Default(TAtlasTestUnitInput);
    mInput.FileName := mFileName;
    mInput.Found := mScanned.Found;
    mState := FQueries.StateOf(mScanned.Found, mScanned.Lines);
    mInput.StaleKeys := mState.StaleKeys;
    mInput.Flaky := mState.Flaky;
    FUnits := FUnits + [mInput];
  end;
end;

function TAtlasIdeTestExplorer.StatusText: string;
var
  mTotal, mPassed, mFailed, mNotRun: Integer;
begin
  case TAtlasTestExplorerChoice.Status(FTests.Busy, FProject, Length(FNodes)) of
    TAtlasTestExplorerStatus.Running:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLensRunning);
    TAtlasTestExplorerStatus.NoProject:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerNoProject);
    TAtlasTestExplorerStatus.NoTests:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.ExplorerNoTests, [ProjectName(FProject)]);
  else
    TAtlasTestExplorer.Totals(FNodes, mTotal, mPassed, mFailed, mNotRun);
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.ExplorerSummary, [mTotal, mPassed, mFailed, mNotRun]);
  end;
end;

procedure TAtlasIdeTestExplorer.ShowBusy(ABusy: Boolean);
var
  mFrame: IAtlasTestsExplorerView;
begin
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame <> nil then
  begin
    mFrame.SetBusy(ABusy);
    mFrame.SetStatus(StatusText);
  end;
end;

procedure TAtlasIdeTestExplorer.ShowRows;
var
  mFrame: IAtlasTestsExplorerView;
  mTexts: TAtlasTestRowTexts;
  mVisible: TArray<Boolean>;
begin
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame = nil then
  begin
    Exit;
  end;
  mTexts.Ignored := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerIgnored);
  mTexts.Flaky := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerFlakyMark);
  mTexts.DecimalSeparator := FormatSettings.DecimalSeparator;
  mVisible := TAtlasTestExplorer.Visible(FNodes, mFrame.Filters, mFrame.SearchText,
    TAtlasSettings.Current.TestsSlowMs);
  if Lists <> nil then
  begin
    // Im Reiter einer Testliste (#2167) nur deren Tests.
    mVisible := Lists.Filter(mFrame, FUnits, FNodes, mVisible);
  end;
  mFrame.SetRows(TAtlasTestExplorer.Rows(FNodes, mVisible, mTexts), StatusText);
  Selected(mFrame.FocusedNode);
end;

procedure TAtlasIdeTestExplorer.ChooseProject(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FProjects)) then
  begin
    Exit;
  end;
  FProject := FProjects[AIndex];
  Reload;
end;

procedure TAtlasIdeTestExplorer.OpenNode(ANode: Integer);
begin
  if (ANode >= 0) and (ANode <= High(FNodes)) and (FNodes[ANode].FileName <> '') then
  begin
    OpenAt(FNodes[ANode].FileName, Max(FNodes[ANode].Line, 0));
  end;
end;

procedure TAtlasIdeTestExplorer.RunAll;
begin
  FTests.RunProjectOrSay(FProject);
end;

procedure TAtlasIdeTestExplorer.RunSelected;
var
  mChosen: TArray<Integer>;
  mNames: TArray<string>;
begin
  mChosen := Chosen;
  mNames := TAtlasTestExplorer.RunNames(FUnits, FNodes, mChosen);
  if Length(mNames) > 0 then
  begin
    // Die Testunit des ersten gewählten Knotens bestimmt das Testprojekt wie bei der Testlinse.
    FTests.RunTests(FNodes[mChosen[0]].FileName, mNames, False);
  end;
end;

procedure TAtlasIdeTestExplorer.DebugSelected;
var
  mChosen: TArray<Integer>;
  mSelection: TAtlasTestSelection;
begin
  mChosen := Chosen;
  if Length(mChosen) = 0 then
  begin
    Exit;
  end;
  mSelection := TAtlasTestExplorerChoice.DebugSelection(FUnits, FNodes, mChosen);
  if Length(mSelection.Names) > 0 then
  begin
    FDebugger.Debug(FNodes[mChosen[0]].FileName, mSelection);
  end;
end;

function TAtlasIdeTestExplorer.SeriesChoice(AKind: TAtlasTestSeriesKind; out AFileName: string;
  out ASubject: TAtlasTestSeriesSubject; out ANames: TArray<string>): Boolean;
var
  mChosen: TArray<Integer>;
  mNode: TAtlasTestNode;
begin
  AFileName := '';
  ASubject := Default(TAtlasTestSeriesSubject);
  ANames := nil;
  mChosen := Chosen;
  Result := Length(mChosen) > 0;
  if not Result then
  begin
    Exit;
  end;
  mNode := FNodes[mChosen[0]];
  AFileName := mNode.FileName;
  ASubject := TAtlasTestExplorerChoice.SubjectOf(FUnits[mNode.UnitIndex].Found, mNode);
  case AKind of
    TAtlasTestSeriesKind.Shuffled:
      ANames := TAtlasTestExplorerChoice.ShuffleNames(FUnits, FNodes, mChosen);
    TAtlasTestSeriesKind.Benchmark:
      ANames := TAtlasTestExplorerChoice.BenchmarkNames(FUnits, FNodes, mChosen,
        TAtlasBenchmarkTargets.CategoryOfFile(AFileName));
  else
    ANames := TAtlasTestExplorer.RunNames(FUnits, FNodes, mChosen);
  end;
end;

procedure TAtlasIdeTestExplorer.TraceChosen(AWhole: Boolean);
var
  mChosen: TArray<Integer>;
  mSteps: TArray<TAtlasTraceStep>;
  mGroups: TArray<TArray<string>>;
  mGroup, mNames: TArray<string>;
  mNode: TAtlasTestNode;
begin
  mChosen := Chosen;
  if Length(mChosen) = 0 then
  begin
    Exit;
  end;
  mNode := FNodes[mChosen[0]];
  mSteps := TAtlasTestExplorerChoice.TraceSteps(FUnits, FNodes, mChosen, mGroups);
  if AWhole then
  begin
    // Ein Lauf für das Ganze: alle Namen in einer Gruppe, ohne Zeilen je Fixture.
    mNames := nil;
    for mGroup in mGroups do
    begin
      mNames := mNames + mGroup;
    end;
    mGroups := nil;
    if Length(mNames) > 0 then
    begin
      mGroups := TArray<TArray<string>>.Create(mNames);
    end;
    mSteps := nil;
  end;
  FTraces.TraceNames(mNode.FileName, TAtlasTestExplorerChoice.SubjectOf(FUnits[mNode.UnitIndex].Found, mNode), mSteps,
    mGroups);
end;

function TAtlasIdeTestExplorer.Chosen: TArray<Integer>;
begin
  Result := SelectedNodesOfWindow;
  if Length(Result) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerNothingSelected));
  end;
end;

class function TAtlasIdeTestExplorer.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and TAtlasSettings.Current.TestsWindow;
end;

procedure TAtlasIdeTestExplorer.Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
var
  mKey: string;
  mRun: TProjectRun;
begin
  mKey := KeyOf(ATarget.Project);
  if not FResults.TryGetValue(mKey, mRun) then
  begin
    mRun := Default(TProjectRun);
  end;
  mRun.Cases := TAtlasTestRun.Merged(mRun.Cases, ARun.Cases);
  mRun.At := Now;
  mRun.DurationMs := ARun.DurationMs;
  FResults.AddOrSetValue(mKey, mRun);
  FLogs.Remember(ATarget.Project, ARun);
  // Der Lauf kann Testunits geändert haben (Vergleichsdateien, Fälle aus der Tabelle): beim nächsten Takt neu.
  FTicker.MarkDirty;
  if Assigned(FNext) then
  begin
    FNext(ATarget, ARun);
  end;
end;

/// <summary>Verlauf des wackelnden Tests ANode (#1773) vor den Einzelheiten; leer, wenn er nicht wackelt.
/// </summary>
function FlakyDetails(const ANode: TAtlasTestNode;
  const AUnits: TArray<TAtlasTestUnitInput>): TArray<TAtlasTestStackLine>;
var
  mFlaky: TAtlasFlakyTest;
  mTexts: TAtlasTestFlakyTexts;
  mSince: string;
begin
  Result := nil;
  if not TAtlasTestExplorer.FlakyOf(ANode, AUnits, mFlaky) then
  begin
    Exit;
  end;
  mTexts := Default(TAtlasTestFlakyTexts);
  mTexts.Summary := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailFlaky);
  mTexts.Since := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailFlakySince);
  mTexts.Message := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailFlakyMessage);
  // Grün und rot als Häkchen und Kreuz: Die Liste der Einzelheiten kennt keine Farben.
  mTexts.PassedDot := #$2713;
  mTexts.FailedDot := #$2717;
  mSince := '';
  if mFlaky.SinceUtc > 0 then
  begin
    mSince := DateTimeToStr(TTimeZone.Local.ToLocalTime(mFlaky.SinceUtc), FormatSettings);
  end;
  Result := TAtlasTestExplorer.FlakyLines(mFlaky, mSince, mTexts);
end;

procedure TAtlasIdeTestExplorer.Selected(ANode: Integer);
var
  mFrame: IAtlasTestsExplorerView;
  mTexts: TAtlasTestDetailTexts;
  mName: string;
  mCount: Integer;
begin
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame = nil then
  begin
    Exit;
  end;
  mName := TAtlasTestExplorerChoice.DetailName(FNodes, ANode);
  mFrame.SetLog(FLogs.Lines(FProject, mName, FRefs, mCount), mCount, TAtlasSettings.Current.TestsLog);
  if mName = '' then
  begin
    mFrame.SetDetails(nil);
    Exit;
  end;
  mTexts.Passed := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailPassed);
  mTexts.NotRun := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailNotRun);
  mTexts.Skipped := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailSkipped);
  mTexts.Message := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailMessage);
  mTexts.Expected := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailExpected);
  mTexts.Actual := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailActual);
  mTexts.Stack := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerDetailStack);
  mTexts.DecimalSeparator := FormatSettings.DecimalSeparator;
  mFrame.SetDetails(FlakyDetails(FNodes[ANode], FUnits) + TAtlasTestExplorer.DetailLines(
    TAtlasTestExplorer.ResultsOf(FNodes[ANode], FUnits, StatusInput(FProject).Cases), FRefs, mTexts));
end;

procedure TAtlasIdeTestExplorer.FileSaved(const AFileName: string);
begin
  if FScans.Forget(AFileName) then
  begin
    FTicker.MarkDirty;
  end;
end;

procedure TAtlasIdeTestExplorer.Show(AFlakyOnly: Boolean);
var
  mFrame: IAtlasTestsExplorerView;
begin
  if not Wanted then
  begin
    Exit;
  end;
  TAtlasTestsHost.ExplorerWindow.Prepare;
  mFrame := TAtlasTestsHost.ExplorerWindow.Show;
  if mFrame <> nil then
  begin
    FTicker.Start;
    Reload;
    if AFlakyOnly then
    begin
      mFrame.SetFilters([TAtlasTestFilter.Flaky]);
    end;
  end;
end;

procedure TAtlasIdeTestExplorer.ApplySettings;
begin
  if not Wanted then
  begin
    TAtlasTestsHost.ExplorerWindow.Hide;
    FTicker.Stop;
  end;
end;

class procedure TAtlasIdeTestExplorer.ThemeChanged;
begin
  TAtlasTestsHost.ExplorerWindow.ApplyTheme;
end;

function TAtlasIdeTestExplorer.StatusInput(const AProject: string): TAtlasTestStatusInput;
var
  mRun: TProjectRun;
begin
  Result := Default(TAtlasTestStatusInput);
  Result.Busy := FTests.Busy;
  Result.Stale := -1;
  if FResults.TryGetValue(KeyOf(AProject), mRun) then
  begin
    Result.Cases := mRun.Cases;
    Result.LastRun := mRun.At;
    Result.DurationMs := mRun.DurationMs;
  end;
  if (KeyOf(AProject) <> KeyOf(FProject)) or (Length(FNodes) = 0) then
  begin
    Exit;
  end;
  Result.Stale := TAtlasTestExplorerChoice.StaleCount(FNodes);
end;

procedure TAtlasIdeTestExplorer.ShowFailedRun(const AProject: string);
begin
  if not TAtlasSettings.Current.TestsWindowOnFailure or not Wanted then
  begin
    Exit;
  end;
  // Das Fenster zeigt das Testprojekt des Laufs; ReadProjects behält es, solange es zur Gruppe gehört.
  if AProject <> '' then
  begin
    FProject := AProject;
  end;
  Show(False);
end;

end.
