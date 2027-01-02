/// <summary>Haltepunkte auf Methoden nach Name oder Muster in der IDE, mit Gruppen, die beim Start
/// mitwachsen.</summary>
/// <remarks>
/// Haltepunkte auf Methoden nach Name oder Muster (#855) im Debugger der IDE:
/// - Befehl „Haltepunkt auf Methoden …“ (Atlas.MethodBreakpoints): Dialog mit Muster und Vorschau; „Setzen“ legt
///   an der Zeile des ersten ausführbaren Befehls jeder gewählten Methode einen Quelltext-Haltepunkt an, in der
///   Haltepunktgruppe mit dem Muster als Namen, mit Bedingung und, wenn gewählt, „nur protokollieren“. Wo der
///   Benutzer schon einen Haltepunkt hat, bleibt der.
/// - Befehl „Haltepunktgruppen der Methoden …“ (Atlas.MethodBreakpointGroups): Gruppen des aktiven Projekts mit
///   Zahl der Haltepunkte; ein- und ausschalten oder entfernen (Haltepunkte und Gruppe).
/// - Mitwachsen: Vor dem Start einer Debug-Sitzung (BeforeProgramLaunch über IAtlasIdeDebugLaunchCheck) fragt Atlas
///   für jede Gruppe des gestarteten Projekts mit „Mitwachsen“ den Server erneut und ergänzt Haltepunkte für
///   Methoden, die die Gruppe noch nicht kennt; eine Zeile in den Meldungen nennt sie. Antwortet der Server nicht
///   rechtzeitig (3 s), startet die IDE wie bisher.
/// - Startmuster: das Wort am Cursor im Editor (oder eine einzeilige Markierung), sonst das zuletzt benutzte.
/// - Beide Befehle auch im Kontextmenü des Editors und der Haltepunktliste (TAtlasIdeBreakpointListMenu).
/// - Die Gruppen liegen persönlich in %LOCALAPPDATA%\Atlas\debug-method-breakpoints.json, je Projektdatei.
/// Ein Teil der Feature-Tabelle (debug.methodBreakpoints): aus = kein Zuhörer, keine Befehle. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpoints;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpointsView,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointListMenu,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasMethodBreakpointSessionFunc = reference to function: TLspSession;

  TAtlasIdeMethodBreakpoints = class
  private
    FDebug: TAtlasDebugContext;
  private const
    cLaunchTimeoutMs = 3000;
    cSearchTimeoutMs = 15000;
    cFileName = 'debug-method-breakpoints.json';
    cStoreWhat = 'Methodenhaltepunkte';
  private type
    TListener = class(TAtlasDebugListener, IAtlasIdeDebugLaunchCheck)
    private
      FOwner: TAtlasIdeMethodBreakpoints;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeMethodBreakpoints);
      /// <inheritdoc/>
      function AllowLaunch(const AProject: IOTAProject): Boolean;
      procedure DebugStarted; override;
    end;
  private
    FSession: TAtlasMethodBreakpointSessionFunc;
    FMessage: TAtlasMessageSink;
    FListener: IAtlasDebugListener;
    FStore: IAtlasMethodGroupStore;
    FStoreKept: Boolean;
    FLastGroup: TAtlasMethodGroup;
    FListMenu: TAtlasIdeBreakpointListMenu;
    /// <summary>Einträge im Kontextmenü der Haltepunktliste anhängen, sobald es sie gibt.</summary>
    procedure AttachListMenu;
    /// <summary>Startmuster aus Markierung oder Wort am Cursor des aktiven Editors; '' ohne.</summary>
    function CursorPattern: string;
    /// <summary>Datei der gespeicherten Gruppen unter %LOCALAPPDATA%\Atlas.</summary>
    class function StoreFile: string; static;
    /// <summary>Liest die gespeicherten Gruppen.</summary>
    procedure LoadStore;
    /// <summary>Schreibt die Gruppen; eine Datei, die sich nicht lesen ließ, bleibt unangetastet.</summary>
    procedure SaveStore;
    /// <summary>Projektdatei des aktiven Projekts; leer ohne.</summary>
    class function ActiveProject: string; static;
    /// <summary>Server fragen; False ohne Server oder bei Fehler (AError).</summary>
    function Search(const AQuery: TAtlasMethodQuery; ATimeoutMs: Cardinal; out AAnswer: TAtlasMethodAnswer;
      out AError: string): Boolean;
    /// <summary>Haltepunkte für AHits in der Gruppe anlegen; Ergebnis sind die Treffer, die einen neuen
    /// bekamen.</summary>
    function Place(const AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits): TAtlasMethodHits;
    /// <summary>Quelltext-Haltepunkte der Gruppe APattern.</summary>
    function GroupBreakpoints(const APattern: string): TArray<IOTABreakpoint>;
    /// <summary>Ergänzt in den mitwachsenden Gruppen von AProject Haltepunkte auf neue Methoden.</summary>
    procedure Grow(const AProject: string);
    /// <summary>Schaltet alle Haltepunkte der Gruppe AGroup ein oder aus.</summary>
    procedure ToggleGroup(const AGroup: TAtlasMethodGroup);
    /// <summary>Gruppen des aktiven Projekts mit Zahl ihrer Haltepunkte.</summary>
    function States: TAtlasMethodGroupStates;
    /// <summary>Entfernt die Gruppe AGroup samt ihren Haltepunkten.</summary>
    procedure RemoveGroup(const AGroup: TAtlasMethodGroup);
    /// <summary>Einträge des Kontextmenüs der Haltepunktliste: die beiden Befehle.</summary>
    function NewListMenu: TAtlasIdeBreakpointListMenu;
    /// <summary>Suche für den Dialog; eigene Routine, damit die Methodenreferenz nichts weiter festhält.</summary>
    function SearchFunc: TAtlasMethodSearch;
    /// <summary>Gruppen des aktiven Projekts mit ihren Haltepunkten; eigene Routine für die Methodenreferenz.
    /// </summary>
    function StatesFunc: TAtlasMethodGroupStatesFunc;
    /// <summary>Aktion „Gruppe ein- oder ausschalten“ für das Fenster.</summary>
    function ToggleFunc: TAtlasMethodGroupAction;
    /// <summary>Aktion „Gruppe entfernen“ für das Fenster.</summary>
    function RemoveFunc: TAtlasMethodGroupAction;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten: Zuhörer bei der Debug-Sitzung anmelden, Gruppen laden. ASession liefert die laufende
    /// Sitzung (nil ohne), AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    procedure Start(const ASession: TAtlasMethodBreakpointSessionFunc; const AMessage: TProc<string>);
    /// <summary>Meldet ab und gibt alles frei.</summary>
    procedure Release;
    /// <summary>Sind die Methodenhaltepunkte gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.MethodBreakpoints: Dialog zeigen und Haltepunkte setzen.</summary>
    procedure Run;
    /// <summary>Befehl Atlas.MethodBreakpointGroups: Gruppen des aktiven Projekts verwalten.</summary>
    procedure RunGroups;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpointsTexts,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.AppData;

{ TAtlasIdeMethodBreakpoints.TListener }

constructor TAtlasIdeMethodBreakpoints.TListener.Create(AOwner: TAtlasIdeMethodBreakpoints);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeMethodBreakpoints.TListener.DebugStarted;
begin
  FOwner.AttachListMenu;
end;

function TAtlasIdeMethodBreakpoints.TListener.AllowLaunch(const AProject: IOTAProject): Boolean;
begin
  // Mitwachsen hält den Start nie auf.
  Result := True;
  if AProject <> nil then
  begin
    FOwner.Grow(AProject.FileName);
  end;
end;

{ TAtlasIdeMethodBreakpoints }

constructor TAtlasIdeMethodBreakpoints.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeMethodBreakpoints.NewListMenu: TAtlasIdeBreakpointListMenu;
begin
  Result := TAtlasIdeBreakpointListMenu.CreateMenu(FDebug, 
    TArray<string>.Create(TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.MethodBreakpointsCommand),
    TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.MethodBreakpointsGroupsCommand)),
    TArray<TProc>.Create(
    procedure
    begin
      Run;
    end,
    procedure
    begin
      RunGroups;
    end));
end;

{ TAtlasIdeMethodBreakpoints }

procedure TAtlasIdeMethodBreakpoints.AttachListMenu;
begin
  if FListMenu <> nil then
  begin
    FListMenu.Attach;
  end;
end;

function TAtlasIdeMethodBreakpoints.CursorPattern: string;
var
  mView: IOTAEditView;
  mBlock: IOTAEditBlock;
  mCursor: TOTAEditPos;
  mLine: string;
begin
  Result := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if mView = nil then
  begin
    Exit;
  end;
  mBlock := mView.Block;
  if (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0) and (mBlock.StartingRow = mBlock.EndingRow) then
  begin
    Result := Trim(mBlock.Text);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
  mCursor := mView.CursorPos;
  mLine := TAtlasEditorBuffer.LineText(mView, mCursor.Line);
  Result := FDebug.BreakpointLogic.MethodBreakpoints.StartPattern(FDebug.ValueLogic.Evaluate.ExpressionAt(mLine,
    TLspSession.ColumnToIndex(mLine, mCursor.Col, TAtlasEditorBuffer.TabWidth(mView.Buffer))), mLine);
end;

class function TAtlasIdeMethodBreakpoints.StoreFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cFileName);
end;

procedure TAtlasIdeMethodBreakpoints.LoadStore;
begin
  // Gesperrt: leer beginnen und die Datei nicht überschreiben; TAtlasDataFile protokolliert ohne Pfad.
  FStoreKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(StoreFile, cStoreWhat,
    function(const AText: string): Boolean
    begin
      Result := FStore.Parse(AText);
    end));
end;

procedure TAtlasIdeMethodBreakpoints.SaveStore;
begin
  if (FStore = nil) or FStoreKept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(StoreFile, FStore.ToText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cStoreWhat, E);
  end;
end;

class function TAtlasIdeMethodBreakpoints.ActiveProject: string;
var
  mProject: IOTAProject;
begin
  Result := '';
  mProject := TAtlasIdeFiles.GroupProject(TAtlasIdeFiles.ActiveProjectFile);
  if mProject <> nil then
  begin
    Result := mProject.FileName;
  end;
end;

function TAtlasIdeMethodBreakpoints.Place(const AGroup: TAtlasMethodGroup;
  const AHits: TAtlasMethodHits): TAtlasMethodHits;
var
  mHit: TAtlasMethodHit;
  mBreakpoint: IOTABreakpoint;
begin
  Result := nil;
  for mHit in AHits do
  begin
    if not mHit.HasSource then
    begin
      Continue;
    end;
    // Steht dort schon ein Haltepunkt des Benutzers, bleibt er, wie er ist (Add liefert nil).
    mBreakpoint := TAtlasIdeBreakpoints.Add(mHit.FileName, mHit.Line,
      FDebug.BreakpointLogic.MethodBreakpoints.GroupName(AGroup.Pattern));
    if mBreakpoint = nil then
    begin
      Continue;
    end;
    try
      if AGroup.Condition <> '' then
      begin
        mBreakpoint.Expression := AGroup.Condition;
      end;
      if AGroup.LogOnly then
      begin
        mBreakpoint.DoBreak := False;
        mBreakpoint.LogMessage := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsLog,
          [mHit.QualifiedName]);
      end;
    except
      // Ohne Bedingung oder Aktion hält der Haltepunkt trotzdem.
      on E: Exception do
      begin
        TAtlasGuard.Log('Debugger: Haltepunktbedingung fehlt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      end;
    end;
    Result := Result + [mHit];
  end;
end;

function TAtlasIdeMethodBreakpoints.GroupBreakpoints(const APattern: string): TArray<IOTABreakpoint>;
var
  mServices: IOTADebuggerServices;
  mIndex, mCount: Integer;
  mBreakpoint: IOTASourceBreakpoint;
  mName: string;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  mName := FDebug.BreakpointLogic.MethodBreakpoints.GroupName(APattern);
  // Höchstens alle Haltepunkte; am Ende auf die gefundenen kürzen.
  SetLength(Result, mServices.SourceBkptCount);
  mCount := 0;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint <> nil) and (mCount < Length(Result)) and SameText(mBreakpoint.GroupName, mName) then
    begin
      Result[mCount] := mBreakpoint;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

procedure TAtlasIdeMethodBreakpoints.ToggleGroup(const AGroup: TAtlasMethodGroup);
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mEnabled: TArray<Boolean>;
  mIndex: Integer;
  mState: Boolean;
begin
  mBreakpoints := GroupBreakpoints(AGroup.Pattern);
  SetLength(mEnabled, Length(mBreakpoints));
  for mIndex := 0 to High(mBreakpoints) do
  begin
    mEnabled[mIndex] := mBreakpoints[mIndex].Enabled;
  end;
  // Alle an: alle aus; sonst alle an.
  mState := FDebug.BreakpointLogic.MethodBreakpoints.ToggleTo(mEnabled);
  for mIndex := 0 to High(mBreakpoints) do
  begin
    mBreakpoints[mIndex].Enabled := mState;
  end;
end;

/// <summary>URI der Antwort in einen Pfad; eigene Routine, damit die Methodenreferenz nichts weiter festhält.
/// </summary>
function UriToPathFunc: TAtlasUriToPath;
begin
  Result :=
    function(const AUri: string): string
    begin
      Result := TLspSession.UriToPath(AUri);
    end;
end;

{ TAtlasIdeMethodBreakpoints }

function TAtlasIdeMethodBreakpoints.Search(const AQuery: TAtlasMethodQuery; ATimeoutMs: Cardinal;
  out AAnswer: TAtlasMethodAnswer; out AError: string): Boolean;
var
  mSession: TLspSession;
  mAnswer: TJSONValue;
begin
  AAnswer := Default(TAtlasMethodAnswer);
  AError := '';
  Result := False;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  try
    mAnswer := mSession.RunCommand(cAtlasMethodBreakpointsCommand,
      FDebug.BreakpointLogic.MethodBreakpoints.Arguments(AQuery),
      ATimeoutMs);
    try
      Result := FDebug.BreakpointLogic.MethodBreakpoints.ReadAnswer(mAnswer, UriToPathFunc(), AAnswer);
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

function TAtlasIdeMethodBreakpoints.States: TAtlasMethodGroupStates;
var
  mGroup: TAtlasMethodGroup;
  mState: TAtlasMethodGroupState;
  mBreakpoint: IOTABreakpoint;
begin
  Result := nil;
  if FStore = nil then
  begin
    Exit;
  end;
  for mGroup in FStore.Groups(ActiveProject) do
  begin
    mState := Default(TAtlasMethodGroupState);
    mState.Group := mGroup;
    for mBreakpoint in GroupBreakpoints(mGroup.Pattern) do
    begin
      Inc(mState.Breakpoints);
      if mBreakpoint.Enabled then
      begin
        Inc(mState.Enabled);
      end;
    end;
    Result := Result + [mState];
  end;
end;

procedure TAtlasIdeMethodBreakpoints.Grow(const AProject: string);
var
  mGroups: TAtlasMethodGroups;
  mGroup: TAtlasMethodGroup;
  mAnswer: TAtlasMethodAnswer;
  mError: string;
  mNew, mPlaced: TAtlasMethodHits;
  mChanged: Boolean;
  mIndex: Integer;
begin
  if FStore = nil then
  begin
    Exit;
  end;
  mChanged := False;
  mGroups := FStore.Groups(AProject);
  for mIndex := 0 to High(mGroups) do
  begin
    mGroup := mGroups[mIndex];
    // Ohne Server oder bei einem Fehler startet die IDE wie bisher.
    if not mGroup.Grow or not Search(mGroup.Query, cLaunchTimeoutMs, mAnswer, mError) or (mAnswer.Error <> '') then
    begin
      Continue;
    end;
    mNew := FDebug.BreakpointLogic.MethodBreakpoints.NewHits(mGroup, mAnswer.Hits);
    if mNew = nil then
    begin
      Continue;
    end;
    mPlaced := Place(mGroup, mNew);
    FDebug.BreakpointLogic.MethodBreakpoints.Learn(mGroup, mNew);
    FStore.Put(AProject, mGroup);
    mChanged := True;
    // Steht an jeder neuen Methode schon ein Haltepunkt des Benutzers, kam keiner dazu.
    if mPlaced <> nil then
    begin
      FMessage.Say(TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsGrown,
        [Length(mPlaced), mGroup.Pattern, FDebug.BreakpointLogic.MethodBreakpoints.HitNames(mPlaced)]));
    end;
  end;
  if mChanged then
  begin
    SaveStore;
  end;
end;

function TAtlasIdeMethodBreakpoints.SearchFunc: TAtlasMethodSearch;
begin
  Result :=
    function(const AQuery: TAtlasMethodQuery; out AAnswer: TAtlasMethodAnswer; out AError: string): Boolean
    begin
      Result := Search(AQuery, TAtlasIdeMethodBreakpoints.cSearchTimeoutMs, AAnswer,
        AError);
    end;
end;

procedure TAtlasIdeMethodBreakpoints.RemoveGroup(const AGroup: TAtlasMethodGroup);
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mCount: Integer;
  mProject: string;
begin
  mBreakpoints := GroupBreakpoints(AGroup.Pattern);
  mCount := Length(mBreakpoints);
  TAtlasIdeBreakpoints.RemoveAll(mBreakpoints);
  mProject := ActiveProject;
  if (FStore <> nil) and FStore.Remove(mProject, AGroup.Pattern) then
  begin
    SaveStore;
  end;
  FMessage.Say(TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodGroupsRemoved, [AGroup.Pattern,
    mCount]));
end;

procedure TAtlasIdeMethodBreakpoints.Start(const ASession: TAtlasMethodBreakpointSessionFunc;
  const AMessage: TProc<string>);
begin
  FSession := ASession;
  FMessage := TAtlasMessageSink.Create(AMessage);
  if FStore = nil then
  begin
    FStore := FDebug.BreakpointLogic.MethodBreakpoints.NewStore();
    LoadStore;
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
    FDebug.Session.Start;
  end;
  if FListMenu = nil then
  begin
    FListMenu := NewListMenu;
  end;
  AttachListMenu;
end;

procedure TAtlasIdeMethodBreakpoints.Release;
begin
  FreeAndNil(FListMenu);
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FSession := nil;
  FMessage.Clear;
  FStore := nil;
  FLastGroup := Default(TAtlasMethodGroup);
end;

function TAtlasIdeMethodBreakpoints.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeMethodBreakpoints.Run;
var
  mGroup, mKnown: TAtlasMethodGroup;
  mSelected: TAtlasMethodHits;
  mProject, mStart: string;
begin
  if not Started then
  begin
    FMessage.Say(TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsOff));
    Exit;
  end;
  AttachListMenu;
  // Das Wort am Cursor gibt das Muster vor; ein neues Muster beginnt ohne Bedingung und Mitwachsen.
  mStart := CursorPattern;
  // Gesehen ist, was diese Gruppe schon kannte; der Dialog nimmt die neuen Treffer dazu.
  mGroup := FDebug.BreakpointLogic.MethodBreakpoints.StartGroup(FLastGroup, mStart);
  if not TAtlasMethodBreakpointsDialog.Execute(FDebug, mGroup, SearchFunc(), mSelected) then
  begin
    Exit;
  end;
  mProject := ActiveProject;
  // Schon gesehene Treffer einer gleichnamigen Gruppe bleiben gesehen.
  if FStore.Find(mProject, mGroup.Pattern, mKnown) then
  begin
    FDebug.BreakpointLogic.MethodBreakpoints.MergeKnown(mGroup, mKnown.Known);
  end;
  FMessage.Say(TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsCreated,
    [Length(Place(mGroup, mSelected)),
    FDebug.BreakpointLogic.MethodBreakpoints.GroupName(mGroup.Pattern)]));
  FLastGroup := mGroup;
  FLastGroup.Known := nil;
  if mProject <> '' then
  begin
    FStore.Put(mProject, mGroup);
    SaveStore;
  end;
end;

function TAtlasIdeMethodBreakpoints.StatesFunc: TAtlasMethodGroupStatesFunc;
begin
  Result :=
    function: TAtlasMethodGroupStates
    begin
      Result := States;
    end;
end;

function TAtlasIdeMethodBreakpoints.ToggleFunc: TAtlasMethodGroupAction;
begin
  Result :=
    procedure(const AGroup: TAtlasMethodGroup)
    begin
      ToggleGroup(AGroup);
    end;
end;

function TAtlasIdeMethodBreakpoints.RemoveFunc: TAtlasMethodGroupAction;
begin
  Result :=
    procedure(const AGroup: TAtlasMethodGroup)
    begin
      RemoveGroup(AGroup);
    end;
end;

procedure TAtlasIdeMethodBreakpoints.RunGroups;
begin
  if not Started then
  begin
    FMessage.Say(TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsOff));
    Exit;
  end;
  AttachListMenu;
  TAtlasMethodGroupsDialog.Execute(StatesFunc(), ToggleFunc(), RemoveFunc());
end;

end.
