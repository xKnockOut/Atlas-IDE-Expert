/// <summary>Fenster „Atlas-Tests“ in der IDE: Testprojekte, Testunits, Baum, Auswahl und Läufe.</summary>
/// <remarks>
/// Fenster „Atlas-Tests“ (#1776, tests.window) in der IDE:
/// - Testprojekte der Projektgruppe (Hauptdatei mit DUnitX.TestFramework); bei
///   mehreren wählt der Benutzer oben, vorgewählt ist das aktive Testprojekt.
/// - Testunits: die .pas-Dateien des Testprojekts, die DUnitX verwenden, mit
///   Atlas.Text.DUnitX gelesen (Puffer der IDE, sonst Platte; ohne Server).
///   Gelesen wird beim Öffnen, nach jedem Lauf, nach dem Speichern einer
///   Unit des Testprojekts und mit „Neu einlesen“; ungeänderte Dateien kommen
///   aus dem Stand, den sich Fenster, Läufer und Testliste teilen (Änderungszeit,
///   Atlas.IDE.Tests.Testing.Internals.UnitScans).
/// - Ergebnisse: Nach jedem gemeldeten Lauf (Haken OnReported des Läufers)
///   merkt sich das Fenster die Ergebnisse je Testprojekt dieser Sitzung und
///   reicht den Lauf an ANext weiter; veraltete (#1770) und wackelnde Tests
///   (#1773) über AQueries. Die Einzelheiten eines wackelnden Tests zeigen
///   seinen Verlauf; „Wackelnde Tests zeigen“ öffnet das Fenster mit genau dem
///   Filter „wackelt“ (Show mit AFlakyOnly).
///   Der Teststand in der Statusleiste (#1777) liest die Ergebnisse über
///   StatusInput.
/// - Baum, Filter, Suche und Auswahl: Atlas.IDE.Tests.Testing.Internals.Explorer; Darstellung: das Dockfenster
///   (IAtlasTestsExplorerWindow über TAtlasTestsHost) mit seinem Inhalt IAtlasTestsExplorerView.
/// - Ausführen über den Läufer (#69): „Alle ausführen“ baut das Testprojekt
///   und startet alle Tests, „Ausgewählte ausführen“ genau die gewählten
///   (--run mit ihren Namen), „Ausgewählte debuggen“ startet sie im Debugger
///   (#585; Haltepunkt am Anfang nur bei einem einzelnen Test). Das
///   Kontextmenü des Baums führt die Auswahl N-mal bzw. einzeln in zufälliger
///   Reihenfolge aus (#1782), misst die Benchmarks der Auswahl (#2622) und führt die Auswahl mit Spurensuche aus
///   (#2625); die Einträge liefert Atlas.IDE.Tests.Testing.Internals.ExplorerSeries.
/// - Meldet ein gewählter Test einen neuen verkleinerten Fall einer Eigenschaftsprüfung (#2629), zeigen die
///   Einzelheiten den Knopf „Als [TestCase] übernehmen“ (Atlas.IDE.Tests.Testing.Internals.PropertyCasesCommand).
/// - Testlisten (#2167): Reiter, Kopfzeile und Ausführen in
///   Atlas.IDE.Tests.Testing.Internals.ListCommands (TAtlasIdeTestLists.Instance); das Fenster liefert
///   ihnen den Stand (Connect) und zeigt im Reiter einer Liste nur deren Tests.
/// - Protokoll je Test (#2168, tests.log): Atlas.IDE.Tests.Testing.Internals.ExplorerLog merkt
///   sich das Protokoll der Läufe; der Reiter „Protokoll (n)“ zeigt es zum
///   gewählten Test, Fall bzw. zur Fixture.
/// - Hängender Test (#2397): Der Läufer merkt ihn je Testprojekt (Report.HungOf); der Baum zeigt ihn als „hängt“, die
///   Statuszeile nennt ihn, im Kontextmenü führt „Rest ohne den hängenden Test“ alle anderen aus
///   (Testing.Internals.HangActions, RestRun) und „Hängenden Test mit Debugger“ startet ihn erneut im Debugger,
///   der ihn nach der Zeitgrenze anhält.
/// - Nach einem Lauf, der schiefging (Fehlschläge, kein Bericht, Zeitgrenze),
///   zeigt ShowFailedRun das Fenster mit dem Testprojekt des Laufs und holt
///   es nach vorn (#2467, tests.window.openOnFailure).
/// - Ein Zeitgeber folgt dem Läufer (Lauf beginnt bzw. endet), solange das
///   Fenster zu sehen ist (Atlas.IDE.Tests.Testing.Internals.ExplorerTicker); er lebt nur so
///   lange wie dieses Objekt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ExplorerController;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Internals.StatusField,
  Atlas.IDE.Tests.Testing.Internals.UnitScans,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.HangActions,
  Atlas.IDE.Tests.Testing.Internals.ExplorerSeries,
  Atlas.IDE.Tests.Testing.Internals.PropertyCasesCommand,
  Atlas.IDE.Tests.Testing.Internals.ListCommands,
  Atlas.IDE.Tests.Testing.Internals.ExplorerLog,
  Atlas.IDE.Tests.Testing.Internals.ExplorerTicker,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  /// <summary>Testlisten (#2167) für die Composition, ohne eigene Zeile in deren uses.</summary>
  TAtlasIdeTestLists = Atlas.IDE.Tests.Testing.Internals.ListCommands.TAtlasIdeTestLists;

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
    FMeasuring: TAtlasIdeExplorerSeries;
    FPins: TAtlasIdePropertyCases;
    FQueries: TAtlasTestStateQueries;
    FNext: TAtlasTestsReportedProc;
    FTicker: TAtlasIdeTestExplorerTicker;
    /// <summary>Ergebnisse je Testprojekt (Schlüssel klein) dieser Sitzung.</summary>
    FResults: TDictionary<string, TProjectRun>;
    /// <summary>Protokoll je Test (#2168) je Testprojekt dieser Sitzung.</summary>
    FLogs: TAtlasIdeTestLogs;
    /// <summary>Gelesene Units, mit dem Läufer und der Testliste geteilt.</summary>
    FScans: IAtlasTestUnitScans;
    /// <summary>Gewähltes Testprojekt (.dproj); '' = noch keins.</summary>
    FProject: string;
    FProjects: TArray<string>;
    FUnits: TArray<TAtlasTestUnitInput>;
    FRefs: TArray<TAtlasTestUnitRef>;
    FNodes: TArray<TAtlasTestNode>;
    /// <summary>Aktionen zum hängenden Test (#2397).</summary>
    FHang: TAtlasIdeTestHangActions;
    /// <summary>Zeile einer laufenden Suche (#3932, #4003) statt des Stands der Tests; '' = keine.</summary>
    FNote: string;
    /// <summary>Ansicht AView mit den Handlern des Fensters verbinden.</summary>
    procedure Wire(AView: IAtlasTestsExplorerView);
    /// <summary>Testprojekte und Testunits neu lesen, Baum neu bauen und zeigen.</summary>
    procedure Reload;
    /// <summary>Testprojekte der Projektgruppe lesen und das gewählte bestimmen.</summary>
    procedure ReadProjects;
    /// <summary>Testunits des gewählten Testprojekts lesen.</summary>
    procedure ReadUnits;
    /// <summary>Neuer Stand des Läufers (läuft bzw. neuer Bericht) im Fenster.</summary>
    procedure ShowBusy(ABusy: Boolean);
    /// <summary>Baum mit den aktuellen Filtern zeigen.</summary>
    procedure ShowRows;
    /// <summary>Testprojekt AIndex wählen und das Fenster neu füllen.</summary>
    procedure ChooseProject(AIndex: Integer);
    /// <summary>Gewählter Knoten ANode: Einzelheiten und Protokoll des Tests zeigen.</summary>
    procedure Selected(ANode: Integer);
    /// <summary>Knoten ANode im Editor öffnen; die Kopfzeile einer Ursache springt an ihre Stelle.</summary>
    procedure OpenNode(ANode: Integer);
    /// <summary>Knopf „Alle ausführen“: alle Tests des gewählten Testprojekts ausführen.</summary>
    procedure RunAll;
    /// <summary>Knopf „Ausgewählte ausführen“: Tests der gewählten Knoten ausführen.</summary>
    procedure RunSelected;
    /// <summary>Knopf „Ausgewählte debuggen“: ersten gewählten Test im Debugger starten.</summary>
    procedure DebugSelected;
    /// <summary>Auswahl im Baum für die Einträge der Serien, Benchmarks und Spuren (ExplorerSeries); AWithMessage:
    /// ohne Auswahl eine Meldung.</summary>
    function Selection(AWithMessage: Boolean): TAtlasTestSelection;
  public
    /// <summary>ATests, ADebugger, AMeasuring (Serien, Benchmarks und Spuren im Kontextmenü) und APins (verkleinerte
    /// Fälle übernehmen, #2629) gehören dem Aufrufer und leben länger; AQueries nennt veraltete (#1770) und wackelnde
    /// Tests (#1773, je nil = keine); ANext bekommt jeden Lauf danach (nil = keiner).</summary>
    constructor Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; AMeasuring: TAtlasIdeExplorerSeries;
      APins: TAtlasIdePropertyCases; const AQueries: TAtlasTestStateQueries; const ANext: TAtlasTestsReportedProc);
    destructor Destroy; override;
    /// <summary>Fenster „Atlas-Tests“ gewünscht (tests.run und tests.window)?</summary>
    class function Wanted: Boolean; static;
    /// <summary>Ergebnisse aus ARun merken (Haken OnReported).</summary>
    procedure Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
    /// <summary>Eine Datei wurde gespeichert: gehört sie zum gezeigten Testprojekt, das Fenster beim nächsten Takt neu
    /// füllen. Den gemeinsamen Stand hat der Aufrufer schon verworfen.</summary>
    procedure FileSaved(const AFileName: string);
    /// <summary>Befehl „Atlas-Tests“: Fenster zeigen und füllen; mit AFlakyOnly („Wackelnde Tests zeigen“, #1773)
    /// mit genau dem Filter „wackelt“.</summary>
    procedure Show(AFlakyOnly: Boolean);
    /// <summary>tests.window aus: Fenster verstecken.</summary>
    procedure ApplySettings;
    /// <summary>Statuszeile AText einer laufenden Suche (#3932, #4003) zeigen; '' = wieder der Stand der Tests.
    /// </summary>
    procedure ShowNote(const AText: string);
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
  System.DateUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.FailureDebug,
  Atlas.IDE.Tests.Testing.Internals.Flaky,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.ExplorerChanges,
  Atlas.IDE.Tests.Testing.Internals.ExplorerCauses,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

function KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

/// <summary>Index von AProject in AProjects (Groß-/Kleinschreibung gleich); -1 ohne.</summary>
function IndexOfProject(const AProject: string; const AProjects: TArray<string>): Integer;
begin
  Result := High(AProjects);
  while (Result >= 0) and not SameText(AProjects[Result], AProject) do
  begin
    Dec(Result);
  end;
end;

function ProjectName(const AFileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
end;

/// <summary>Statuszeile des Fensters: die Zeile ANote einer laufenden Suche, ohne sie der Stand der Tests ANodes von
/// AProject; ABusy: Ein Lauf ist im Gange.</summary>
function StatusText(const ANote: string; ABusy: Boolean; const AProject: string;
  const ANodes: TArray<TAtlasTestNode>): string;
var
  mTotal, mPassed, mFailed, mNotRun: Integer;
  mHung: string;
begin
  if ANote <> '' then
  begin
    Exit(ANote);
  end;
  case TAtlasTestExplorerChoice.Status(ABusy, AProject, Length(ANodes)) of
    TAtlasTestExplorerStatus.Running:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLensRunning);
    TAtlasTestExplorerStatus.NoProject:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerNoProject);
    TAtlasTestExplorerStatus.NoTests:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.ExplorerNoTests, [ProjectName(AProject)]);
  else
    TAtlasTestExplorer.Totals(ANodes, mTotal, mPassed, mFailed, mNotRun);
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.ExplorerSummary, [mTotal, mPassed, mFailed, mNotRun]);
    // Der erste hängende Test (#2397).
    mHung := TAtlasTestExplorerChoice.HungLine(ANodes,
      TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerHungStatus));
    if mHung <> '' then
    begin
      Result := Result + ' · ' + mHung;
    end;
  end;
end;

/// <summary>Testlisten des Moduls (#2167); nil, solange keine bestehen.</summary>
function Lists: TAtlasIdeTestLists;
begin
  Result := TAtlasIdeTestLists.Instance;
end;

/// <summary>Datei an Zeile ALine (0-basiert) öffnen; ohne Zeile (negativ) am Anfang.</summary>
procedure OpenAt(const AFileName: string; ALine: Integer);
var
  mLine: Integer;
begin
  mLine := ALine;
  if mLine < 0 then
  begin
    mLine := 0;
  end;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, mLine, 0);
    end);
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

/// <summary>Gewählte Knoten des Fensters; ohne Auswahl eine Meldung über ATests und leer.</summary>
function ChosenNodes(ATests: TAtlasIdeTests): TArray<Integer>;
begin
  Result := SelectedNodesOfWindow;
  if Length(Result) = 0 then
  begin
    ATests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerNothingSelected));
  end;
end;

{ TAtlasIdeTestExplorer }

constructor TAtlasIdeTestExplorer.Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  AMeasuring: TAtlasIdeExplorerSeries; APins: TAtlasIdePropertyCases; const AQueries: TAtlasTestStateQueries;
  const ANext: TAtlasTestsReportedProc);
var
  mView: IAtlasTestsExplorerView;
  mWindow: TAtlasTestHangSource;
begin
  inherited Create;
  FTests := ATests;
  FDebugger := ADebugger;
  FMeasuring := AMeasuring;
  FPins := APins;
  FQueries := AQueries;
  FNext := ANext;
  FResults := TDictionary<string, TProjectRun>.Create;
  FScans := ATests.Report.Scans;
  FLogs := TAtlasIdeTestLogs.Create;
  FTicker := TAtlasIdeTestExplorerTicker.Create(FTests, Reload, ShowBusy);
  // Stand des Fensters für die Aktionen zum hängenden Test und für „Debuggen bis zum Fehlschlag“ (#2403).
  mWindow :=
    function: TAtlasTestHangView
    begin
      Result.Project := FProject;
      Result.Units := FUnits;
      Result.Nodes := FNodes;
    end;
  FHang := TAtlasIdeTestHangActions.Create(FTests, FDebugger, mWindow);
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
          FNodes := TAtlasTestExplorer.Build(FUnits, StatusInput(FProject).Cases, FTests.Report.HungOf(FProject));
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
  FHang.Free;
  FResults.Free;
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
  mHandlers.OnPinCase := FPins.Pin;
  // TProc<string, Integer> nimmt keine Methode mit const-Parameter (E2010).
  mHandlers.OnOpenLine :=
    procedure(AFileName: string; ALine: Integer)
    begin
      OpenAt(AFileName, ALine);
    end;
  AView.SetHandlers(mHandlers);
  // Serien (#1782), Benchmarks (#2622) und Spurensuche (#2625) sowie der hängende Test (#2397) im Kontextmenü des
  // Baums.
  mSeries := FMeasuring.Handlers(Selection);
  mSeries.OnRunRest := FHang.RunRest;
  mSeries.OnDebugHung := FHang.DebugHung;
  TAtlasIdeTestFailureDebug.Wire(mSeries, FTests, FDebugger, FHang.Source);
  mSeries.OnByCause :=
    procedure
    begin
      TAtlasIdeExplorerCauses.Toggle;
      ShowRows;
    end;
  mSeries.ByCause :=
    function: Boolean
    begin
      Result := TAtlasTestingSettings.Current.TestsGroupByCause;
    end;
  mSeries.HasHung :=
    function: Boolean
    begin
      Result := FHang.HasHung;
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
  FNodes := TAtlasTestExplorer.Build(FUnits, StatusInput(FProject).Cases, FTests.Report.HungOf(FProject));
  mNames := nil;
  for mProject in FProjects do
  begin
    mNames := mNames + [ProjectName(mProject)];
  end;
  mFrame.SetProjects(mNames, IndexOfProject(FProject, FProjects));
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
  FScans.NoteUnsaved(TAtlasTestsHost.Ide.UnsavedFiles);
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
    mInput.Lines := mScanned.Lines;
    mState := FQueries.StateOf(mScanned.Found, mScanned.Lines);
    mInput.StaleKeys := mState.StaleKeys;
    mInput.Flaky := mState.Flaky;
    mInput.Changes := mState.Changes;
    mInput.Slowdowns := mState.Slowdowns;
    FUnits := FUnits + [mInput];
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
    mFrame.SetStatus(StatusText(FNote, FTests.Busy, FProject, FNodes));
  end;
end;

procedure TAtlasIdeTestExplorer.ShowNote(const AText: string);
var
  mFrame: IAtlasTestsExplorerView;
begin
  if AText = FNote then
  begin
    Exit;
  end;
  FNote := AText;
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame <> nil then
  begin
    mFrame.SetStatus(StatusText(FNote, FTests.Busy, FProject, FNodes));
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
  mTexts.Hung := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerHungMark);
  mTexts.Slower := TAtlasTestsStrings.Text(TAtlasTestsTextId.SlowerMark);
  TAtlasIdeExplorerChanges.FillMarks(mTexts);
  mTexts.DecimalSeparator := FormatSettings.DecimalSeparator;
  // Vor den Filtern: Ohne Kopfzeile gelten ihre Filter nicht mehr.
  TAtlasIdeExplorerChanges.ShowHeader(mFrame, FNodes);
  mVisible := TAtlasTestExplorer.Visible(FNodes, mFrame.Filters, mFrame.SearchText,
    TAtlasTestingSettings.Current.TestsSlowMs);
  if Lists <> nil then
  begin
    // Im Reiter einer Testliste (#2167) nur deren Tests.
    mVisible := Lists.Filter(mFrame, FUnits, FNodes, mVisible);
  end;
  mFrame.SetRows(TAtlasIdeExplorerCauses.Rows(FNodes, mVisible, FUnits, StatusInput(FProject).Cases, FRefs, mTexts),
    StatusText(FNote, FTests.Busy, FProject, FNodes));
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
var
  mFileName: string;
  mLine: Integer;
  mNode: Integer;
begin
  // Kopfzeile einer Ursache (#2402): ihre Stelle, ohne eigene Stapelzeile der erste Test.
  if TAtlasIdeExplorerCauses.Place(ANode, StatusInput(FProject).Cases, FRefs, mFileName, mLine) then
  begin
    OpenAt(mFileName, mLine);
    Exit;
  end;
  mNode := TAtlasIdeExplorerCauses.Representative(ANode, FNodes, StatusInput(FProject).Cases, FRefs);
  if (mNode >= 0) and (mNode <= High(FNodes)) and (FNodes[mNode].FileName <> '') then
  begin
    OpenAt(FNodes[mNode].FileName, FNodes[mNode].Line);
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
  mChosen := ChosenNodes(FTests);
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
  mChosen := ChosenNodes(FTests);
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

function TAtlasIdeTestExplorer.Selection(AWithMessage: Boolean):
  Atlas.IDE.Tests.Testing.Internals.ExplorerSeries.TAtlasTestSelection;
begin
  Result := Default(Atlas.IDE.Tests.Testing.Internals.ExplorerSeries.TAtlasTestSelection);
  if AWithMessage then
  begin
    Result.Chosen := ChosenNodes(FTests);
  end
  else
  begin
    Result.Chosen := SelectedNodesOfWindow;
  end;
  Result.Units := FUnits;
  Result.Nodes := FNodes;
end;

class function TAtlasIdeTestExplorer.Wanted: Boolean;
begin
  Result := TAtlasTestingSettings.Shared.TestRun and TAtlasTestingSettings.Current.TestsWindow;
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
  mRun.Cases := TAtlasTestRun.MergedKnown(mRun.Cases, ARun.Cases, FTests.Report.Cases);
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
  mResults: TArray<TTestCaseResult>;
  mName: string;
  mCount: Integer;
begin
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame = nil then
  begin
    Exit;
  end;
  // Die Einzelheiten einer Kopfzeile (#2402) sind die ihres ersten Tests.
  ANode := TAtlasIdeExplorerCauses.Representative(ANode, FNodes, StatusInput(FProject).Cases, FRefs);
  mName := TAtlasTestExplorerChoice.DetailName(FNodes, ANode);
  mFrame.SetLog(FLogs.Lines(FProject, mName, FRefs, mCount), mCount, TAtlasTestingSettings.Current.TestsLog);
  if mName = '' then
  begin
    mFrame.SetDetails(nil);
    mFrame.SetPinCase(False);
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
  mResults := TAtlasTestExplorer.ResultsOf(FNodes[ANode], FUnits, StatusInput(FProject).Cases);
  mFrame.SetDetails(TAtlasIdeExplorerChanges.DetailLines(FNodes[ANode], FUnits) + FlakyDetails(FNodes[ANode], FUnits) +
    TAtlasTestExplorer.DetailLines(mResults, FRefs, mTexts) +
    FLogs.PhaseLines(FProject, mName, FNodes[ANode].Kind = TAtlasTestNodeKind.Fixture));
  // Neuer verkleinerter Fall einer Eigenschaftsprüfung (#2629): Knopf „Als [TestCase] übernehmen“.
  mFrame.SetPinCase(FPins.Offer(FNodes[ANode], mResults));
end;

procedure TAtlasIdeTestExplorer.FileSaved(const AFileName: string);
var
  mRef: TAtlasTestUnitRef;
begin
  for mRef in FRefs do
  begin
    if TPathKeys.Same(mRef.FileName, AFileName) then
    begin
      FTicker.MarkDirty;
      Exit;
    end;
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
  Result.NewRed := TAtlasIdeExplorerChanges.NewRed(FNodes);
end;

procedure TAtlasIdeTestExplorer.ShowFailedRun(const AProject: string);
begin
  if not TAtlasTestingSettings.Current.TestsWindowOnFailure or not Wanted then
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
