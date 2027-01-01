/// <summary>Fenster „Atlas-Board“ für Tests ohne VCL: Inhalt und Fenster im Speicher, dazu eine Prüfbank mit der echten
/// Steuerung und einem Tracker mit festen Antworten.</summary>
/// <remarks>Den echten Inhalt prüft Atlas.IDE.Tracker.Issues.Internals.IdeBoard.Tests (nur unter Windows).</remarks>
unit Atlas.IDE.Tracker.Issues.BoardBench.TestSupport;

interface

uses
  Atlas.Plugin.ActivityBar.Contract,
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Internals.IdeBoard,
  Atlas.IDE.Tracker.Issues.ScriptedTracker.TestSupport;

type
  /// <summary>Inhalt des Fensters: merkt sich, was er zeigen soll.</summary>
  TFakeBoardView = class(TInterfacedObject, IAtlasBoardView)
  strict private
    /// <summary>Gezeigter Stand.</summary>
    FSnapshot: TAtlasBoardSnapshot;
    /// <summary>Wird ein Stand gezeigt?</summary>
    FHasSnapshot: Boolean;
  public
    /// <summary>Ereignisse der Steuerung.</summary>
    Events: TAtlasBoardFrameEvents;
    /// <summary>Statuszeile.</summary>
    Status: string;
    /// <summary>Text in der Mitte; '' ohne.</summary>
    Notice: string;
    /// <summary>Lädt gerade.</summary>
    Loading: Boolean;
    /// <summary>Ziehen erlaubt.</summary>
    CanDrag: Boolean;
    /// <summary>„Nur meine“.</summary>
    OnlyMine: Boolean;
    /// <summary>Markiertes Issue.</summary>
    ActiveKey: string;
    /// <summary>Sperren der Karten.</summary>
    Locks: TArray<TAtlasBoardCardLock>;
    /// <summary>So oft neu angeordnet.</summary>
    Rearranged: Integer;
    /// <summary>So oft wurden die Versionen gezeigt.</summary>
    VersionsShown: Integer;
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasBoardRules);
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasBoardFrameEvents);
    /// <inheritdoc/>
    procedure UseIdeColors(AEnabled: Boolean);
    /// <inheritdoc/>
    procedure SetSnapshot(const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
    /// <inheritdoc/>
    procedure Rearrange;
    /// <inheritdoc/>
    procedure ShowNotice(const AText: string);
    /// <inheritdoc/>
    procedure SetStatus(const AText: string);
    /// <inheritdoc/>
    procedure SetLoading(AValue: Boolean);
    /// <inheritdoc/>
    function MoveCard(ACard, AColumn: Integer): string;
    /// <inheritdoc/>
    procedure RevertMove(const AKey, AState: string);
    /// <inheritdoc/>
    procedure SetActiveKey(const AKey: string);
    /// <inheritdoc/>
    procedure SetCanDrag(AValue: Boolean);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TArray<TAtlasBoardCardLock>);
    /// <inheritdoc/>
    procedure SetOnlyMine(AValue: Boolean);
    /// <inheritdoc/>
    procedure ShowVersions(const ASource: IAtlasTrackerVersionsSource);
    /// <inheritdoc/>
    function Card(AIndex: Integer): TAtlasBoardCard;
    /// <inheritdoc/>
    function ColumnCaption(AColumn: Integer): string;
    /// <inheritdoc/>
    function GetSnapshot: TAtlasBoardSnapshot;
    /// <inheritdoc/>
    function GetHasSnapshot: Boolean;
    /// <summary>Zustand der Karte AKey im gezeigten Stand.</summary>
    function StateOf(const AKey: string): string;
  end;

  /// <summary>Offenes Fenster mit festem Inhalt; die Rückfrage vor dem Verschieben antwortet nach Vorgabe.</summary>
  TFakeBoardWindow = class(TInterfacedObject, IAtlasBoardWindow)
  strict private
    /// <summary>Der Inhalt.</summary>
    FView: IAtlasBoardView;
  public
    /// <summary>Rückfrage bejahen.</summary>
    Agrees: Boolean;
    /// <summary>Kommentar aus der Rückfrage.</summary>
    Comment: string;
    /// <summary>„Nicht mehr fragen“ angehakt.</summary>
    DontAsk: Boolean;
    /// <summary>Läuft während der Rückfrage; nil ohne.</summary>
    WhileAsking: TProc;
    /// <summary>So oft wurde gefragt.</summary>
    Asked: Integer;
    /// <summary>Fenster ist zu sehen.</summary>
    Open: Boolean;
    /// <summary>Offenes Fenster mit dem Inhalt AView, das jede Rückfrage bejaht.</summary>
    constructor Create(const AView: IAtlasBoardView);
    /// <inheritdoc/>
    procedure SetOnView(const AEvent: TAtlasBoardViewCreated);
    /// <inheritdoc/>
    function Show: IAtlasBoardView;
    /// <inheritdoc/>
    function View: IAtlasBoardView;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <inheritdoc/>
    procedure ApplyTheme;
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function AskMove(const AAsk: TAtlasBoardMoveAsk; out AComment: string; out ADontAsk: Boolean): Boolean;
  end;

  /// <summary>Prüfbank: Steuerung des Boards mit Fenster im Speicher und SampleBoard, Texte auf Deutsch.</summary>
  TBoardBench = class
  strict private
    FLanguage: TAtlasLanguage;
    FSource: TAtlasSettingsSource;
    FFolder: string;
    FTracker: TScriptedTracker;
    FProvider: IAtlasTrackerProvider;
    FView: TFakeBoardView;
    FWindow: TFakeBoardWindow;
    FWindowRef: IAtlasBoardWindow;
    FBoard: TAtlasIdeBoard;
    FBoardRef: IInterface;
    FLog: string;
    /// <summary>Zugänge der Steuerung; was sie auslöst, steht in Log.</summary>
    function DefaultHooks: TAtlasBoardHooks;
  public
    /// <summary>Anmeldung am Tracker; nil = kein Token.</summary>
    Transport: IAtlasCiTransport;
    /// <summary>Tracker des aktiven Projekts.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Ergebnis von „Mir zuweisen“.</summary>
    AssignResult: TAtlasTrackerWriteResult;
    /// <summary>Zugänge für Restart.</summary>
    Hooks: TAtlasBoardHooks;
    /// <summary>Steuerung starten; noch nichts geladen.</summary>
    constructor Create;
    /// <summary>Anhalten, Fenster, Ablage und Einstellungen zurück.</summary>
    destructor Destroy; override;
    /// <summary>Einstellungen AValues gelten ab jetzt.</summary>
    procedure Configure(const AValues: TAtlasPluginSettings);
    /// <summary>Steuerung mit Hooks neu anlegen und starten.</summary>
    procedure Restart;
    /// <summary>Fenster an- bzw. abmelden.</summary>
    procedure UseWindow(AOpen: Boolean);
    /// <summary>„Aktualisieren“ und auf die Antwort warten.</summary>
    procedure Load;
    /// <summary>Wartet, bis nichts mehr lädt oder verschoben wird.</summary>
    procedure Settle;
    /// <summary>Einträge seit dem letzten Mal: Meldungen und ausgelöste Aktionen, je mit „|“ abgeschlossen.</summary>
    function TakeLog: string;
    /// <summary>AText in Log eintragen.</summary>
    procedure Note(const AText: string);
    /// <summary>Ordner des Zwischenspeichers.</summary>
    property Folder: string read FFolder;
    /// <summary>Tracker mit festen Antworten.</summary>
    property Tracker: TScriptedTracker read FTracker;
    /// <summary>Anbieter der Steuerung; nil = keiner.</summary>
    property Provider: IAtlasTrackerProvider read FProvider write FProvider;
    /// <summary>Inhalt des Fensters.</summary>
    property View: TFakeBoardView read FView;
    /// <summary>Fenster.</summary>
    property Window: TFakeBoardWindow read FWindow;
    /// <summary>Prüfling.</summary>
    property Board: TAtlasIdeBoard read FBoard;
  end;

implementation

uses
  System.IOUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.Tests.Wait,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Browser, der Adressen nur in der Prüfbank notiert.</summary>
  TBoardShell = class(TInterfacedObject, IAtlasTrackerShell)
  strict private
    /// <summary>Prüfbank.</summary>
    FBench: TBoardBench;
  public
    /// <summary>Notiert in ABench.</summary>
    constructor Create(ABench: TBoardBench);
    /// <inheritdoc/>
    function Open(const ATarget: string): Boolean;
    /// <inheritdoc/>
    function OpenFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Reveal(const AFileName: string): Boolean;
  end;

{ TBoardShell }

constructor TBoardShell.Create(ABench: TBoardBench);
begin
  inherited Create;
  FBench := ABench;
end;

function TBoardShell.Open(const ATarget: string): Boolean;
begin
  FBench.Note('Browser ' + ATarget);
  Result := True;
end;

function TBoardShell.OpenFile(const AFileName: string): Boolean;
begin
  Result := False;
end;

function TBoardShell.Reveal(const AFileName: string): Boolean;
begin
  Result := False;
end;

{ TFakeBoardView }

procedure TFakeBoardView.SetRules(const ARules: IAtlasBoardRules);
begin
  // Ohne Darstellung keine Regeln.
end;

procedure TFakeBoardView.SetEvents(const AEvents: TAtlasBoardFrameEvents);
begin
  Events := AEvents;
end;

procedure TFakeBoardView.UseIdeColors(AEnabled: Boolean);
begin
  // Ohne Darstellung keine Farben.
end;

procedure TFakeBoardView.SetSnapshot(const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
begin
  FSnapshot := ASnapshot;
  FSnapshot.Cards := Copy(ASnapshot.Cards);
  FHasSnapshot := True;
  Notice := '';
  Status := AStatus;
  Locks := nil;
end;

procedure TFakeBoardView.Rearrange;
begin
  Inc(Rearranged);
end;

procedure TFakeBoardView.ShowNotice(const AText: string);
begin
  FSnapshot := TAtlasBoardSnapshot.Empty;
  FHasSnapshot := False;
  Notice := AText;
  Locks := nil;
end;

procedure TFakeBoardView.SetStatus(const AText: string);
begin
  Status := AText;
end;

procedure TFakeBoardView.SetLoading(AValue: Boolean);
begin
  Loading := AValue;
end;

function TFakeBoardView.MoveCard(ACard, AColumn: Integer): string;
begin
  Result := FSnapshot.Cards[ACard].State;
  FSnapshot.Cards[ACard].State := FSnapshot.Columns[AColumn].Values[0];
end;

procedure TFakeBoardView.RevertMove(const AKey, AState: string);
begin
  FSnapshot.Cards[FSnapshot.CardIndex(AKey)].State := AState;
end;

procedure TFakeBoardView.SetActiveKey(const AKey: string);
begin
  ActiveKey := AKey;
end;

procedure TFakeBoardView.SetCanDrag(AValue: Boolean);
begin
  CanDrag := AValue;
end;

procedure TFakeBoardView.SetLocks(const ALocks: TArray<TAtlasBoardCardLock>);
begin
  Locks := ALocks;
end;

procedure TFakeBoardView.SetOnlyMine(AValue: Boolean);
begin
  OnlyMine := AValue;
end;

procedure TFakeBoardView.ShowVersions(const ASource: IAtlasTrackerVersionsSource);
begin
  Inc(VersionsShown);
end;

function TFakeBoardView.Card(AIndex: Integer): TAtlasBoardCard;
begin
  Result := FSnapshot.Cards[AIndex];
end;

function TFakeBoardView.ColumnCaption(AColumn: Integer): string;
begin
  Result := FSnapshot.Columns[AColumn].Name;
end;

function TFakeBoardView.GetSnapshot: TAtlasBoardSnapshot;
begin
  Result := FSnapshot;
end;

function TFakeBoardView.GetHasSnapshot: Boolean;
begin
  Result := FHasSnapshot;
end;

function TFakeBoardView.StateOf(const AKey: string): string;
begin
  Result := FSnapshot.Cards[FSnapshot.CardIndex(AKey)].State;
end;

{ TFakeBoardWindow }

constructor TFakeBoardWindow.Create(const AView: IAtlasBoardView);
begin
  inherited Create;
  FView := AView;
  Agrees := True;
  Open := True;
end;

procedure TFakeBoardWindow.SetOnView(const AEvent: TAtlasBoardViewCreated);
begin
  if Assigned(AEvent) then
  begin
    AEvent(FView);
  end;
end;

function TFakeBoardWindow.Show: IAtlasBoardView;
begin
  Open := True;
  Result := FView;
end;

function TFakeBoardWindow.View: IAtlasBoardView;
begin
  Result := FView;
end;

function TFakeBoardWindow.Visible: Boolean;
begin
  Result := Open;
end;

procedure TFakeBoardWindow.Hide;
begin
  Open := False;
end;

procedure TFakeBoardWindow.DockTo(ASide: TAtlasActivitySide);
begin
  // Die Tests docken nichts an.
end;

procedure TFakeBoardWindow.ApplyTheme;
begin
  // Ohne IDE kein Thema.
end;

procedure TFakeBoardWindow.Prepare;
begin
  // Ohne IDE nichts anzumelden.
end;

procedure TFakeBoardWindow.Release;
begin
  // Der Inhalt bleibt für die Prüfung danach.
end;

function TFakeBoardWindow.AskMove(const AAsk: TAtlasBoardMoveAsk; out AComment: string;
  out ADontAsk: Boolean): Boolean;
begin
  Inc(Asked);
  if Assigned(WhileAsking) then
  begin
    WhileAsking();
  end;
  AComment := Comment;
  ADontAsk := DontAsk;
  Result := Agrees;
end;

{ TBoardBench }

constructor TBoardBench.Create;
begin
  inherited Create;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TAtlasSettings.Source;
  Configure(TAtlasPluginSettings.Defaults);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBoardBench-' + TGUID.NewGuid.ToString);
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, TBoardShell.Create(Self));
  FTracker := TScriptedTracker.Create;
  FTracker.Board := SampleBoard;
  FProvider := FTracker;
  Transport := TFakePostTransport.Create;
  Target := YouTrackTarget;
  AssignResult := TAtlasTrackerWriteResult.Ok;
  FView := TFakeBoardView.Create;
  FWindow := TFakeBoardWindow.Create(FView);
  FWindowRef := FWindow;
  UseWindow(True);
  Hooks := DefaultHooks;
  Restart;
end;

destructor TBoardBench.Destroy;
begin
  if FBoard <> nil then
  begin
    FBoard.Stop;
  end;
  Hooks := Default(TAtlasBoardHooks);
  if FView <> nil then
  begin
    // Die Ereignisse halten die Steuerung.
    FView.Events := Default(TAtlasBoardFrameEvents);
  end;
  FBoardRef := nil;
  FWindowRef := nil;
  FProvider := nil;
  Transport := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TTrackerTestEnvironment.Uninstall;
  TTestTempFolder.Remove(FFolder);
  TAtlasSettings.Use(FSource);
  TAtlasStrings.Language := FLanguage;
  inherited;
end;

procedure TBoardBench.Configure(const AValues: TAtlasPluginSettings);
begin
  TAtlasSettings.Use(TTestSettings.Fixed(AValues));
end;

function TBoardBench.DefaultHooks: TAtlasBoardHooks;
begin
  Result := Default(TAtlasBoardHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := FProvider;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := Transport;
    end;
  Result.Target :=
    function: TAtlasTrackerTarget
    begin
      Result := Target;
    end;
  Result.Preview :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      Note('Vorschau ' + AKey);
    end;
  Result.Start :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      Note('Beginnen ' + AIssue.Key);
    end;
  Result.Review :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      Note('Prüfen ' + AIssue.Key);
    end;
  Result.ActiveKey :=
    function: string
    begin
      Result := 'ATL-3';
    end;
  Result.Assign :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasTrackerSendDone)
    begin
      ADone(AssignResult);
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      Note(AText);
    end;
end;

procedure TBoardBench.Restart;
begin
  if FBoard <> nil then
  begin
    FBoard.Stop;
  end;
  FBoard := TAtlasIdeBoard.Create(Hooks, FFolder, TTrackerTestEnvironment.Current);
  FBoardRef := FBoard;
  FBoard.Start;
end;

procedure TBoardBench.UseWindow(AOpen: Boolean);
var
  mWindows: TAtlasTrackerWindows;
begin
  mWindows := Default(TAtlasTrackerWindows);
  if AOpen then
  begin
    mWindows.Board := FWindowRef;
  end;
  TTrackerTestEnvironment.Use(mWindows);
end;

procedure TBoardBench.Settle;
begin
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := not FView.Loading and not FView.Status.EndsWith('wird verschoben …');
    end), 'Antwort des Trackers');
end;

procedure TBoardBench.Load;
begin
  FView.Events.Refresh();
  Settle;
end;

function TBoardBench.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

procedure TBoardBench.Note(const AText: string);
begin
  FLog := FLog + AText + '|';
end;

end.
