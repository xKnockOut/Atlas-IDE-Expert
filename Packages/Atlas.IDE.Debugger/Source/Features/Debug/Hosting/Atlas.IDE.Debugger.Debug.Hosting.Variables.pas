/// <summary>Fenster „Variablen“ (#853) in der IDE: Reiter Autos, Lokal und Überwachung, bei jedem Halt neu gelesen und
/// ausgewertet.</summary>
/// <remarks>
/// Fenster „Variablen“ (#853) in der IDE:
///   - Reiter Autos und Lokal: Bei jedem Halt liest Atlas den
///     Ausführungspunkt (oberster Rahmen mit Quelltext; LLDB liefert ihn
///     verzögert) und fragt atlas.server.debugVariables über TAtlasDebugHost im
///     Hintergrund mit der Zeile des vorigen Halts in derselben Datei (nach F8
///     die vorige Anweisung). Die Antwort kommt nur, solange das Modul
///     angemeldet ist, und gleicht die Listen ab (TAtlasEvalList.Replace):
///     Gleiche Ausdrücke behalten Knoten, Aufklappzustand und die Markierung
///     geänderter Werte. Ohne Server bleiben beide Reiter leer.
///   - Reiter Überwachung: eigene Ausdrücke je Projekt
///     (TAtlasIdeVariablesWatches), kommen mit dem Projekt wieder. Mit Bindung
///     an Klasse oder Unit (#2550) ordnet die Antwort des Servers (sonst der
///     oberste Rahmen) die Liste, bevor ausgewertet wird.
///   - Werte: TAtlasIdeVariablesLists in Zeitscheiben ohne Nebenwirkungen,
///     zuerst der gezeigte Reiter. Aufklappen holt Felder aus dem Atlas-Index
///     (TAtlasIdeDebugFieldRequests), sonst Teile des Ergebnis-Strings.
///   - Suche im gezeigten Reiter: nach Name oder Wert; mit Unterelementen
///     öffnet TAtlasVariableSearch Knoten bis debug.variablesWindow.searchDepth,
///     höchstens debug.variablesWindow.searchLimit Auswertungen. Neuer Halt
///     und anderer Reiter starten sie neu.
///   - Ausgewertet wird nur, solange das Fenster besteht; wird es bei einem
///     Halt geöffnet, holt Atlas den Halt nach.
///   - Wert ändern (F2, Kontextmenü) über TAtlasIdeDebugEditValue (#868);
///     danach wertet das Fenster im selben Halt neu aus (Reevaluate).
/// Ohne debug.variablesWindow ist nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Variables;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesFrame,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.FieldRequests,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesLists,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesWatches,
  Atlas.IDE.Debugger.Debug.Contract.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.EditValue,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesWindow;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasVariablesSessionFunc = reference to function: TLspSession;
  /// <summary>Serverbefehl im Hintergrund; ADone im Hauptthread mit der Antwort als JSON-Text ('' bei Fehler).
  /// False = nicht gestartet.</summary>
  TAtlasVariablesRunner = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  TAtlasIdeDebugVariables = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugVariables; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugVariablesView = class(TAtlasIdeDebugStopView)
  private
    FOwner: TAtlasIdeDebugVariables;
  public const
    cTickMs = 10;
    cRequestTimeoutMs = 3000;
    /// <summary>Versuche, bis der Aufrufstapel da ist (je cTickMs * cLocationTicks).</summary>
    cLocationRetries = 20;
    cLocationTicks = 5;
  private type
    /// <summary>Stand der Suche im gezeigten Reiter.</summary>
    TSearchState = record
      /// <summary>Knoten, auf dessen Felder die Suche wartet; '' ohne.</summary>
      Key: string;
      /// <summary>Die Suche ist durch (Treffer bestimmt).</summary>
      Done: Boolean;
    end;
    /// <summary>Ausführungspunkt: Datei und Zeile (0-basiert, -1 ohne), Routine des Rahmens.</summary>
    TPlace = record
      FileName: string;
      Line: Integer;
      Routine: string;
    end;
  private
    FSession: TAtlasVariablesSessionFunc;
    FRun: TAtlasVariablesRunner;
    FLists: TAtlasIdeVariablesLists;
    FFields: TAtlasIdeDebugFieldRequests;
    FWatches: TAtlasIdeVariablesWatches;
    FTab: TAtlasVariablesTab;
    FSearch: TSearchState;
    FPlace: TPlace;
    FPrevious: TPlace;
    /// <summary>Text der Datei am Halt, für die Felder aus dem Index.</summary>
    FText: string;
    /// <summary>Legt das Fenster an; ASession liefert die Sitzung, ARun schickt Befehle an den Server.</summary>
    constructor Create(AOwner: TAtlasIdeDebugVariables; const ASession: TAtlasVariablesSessionFunc;
      const ARun: TAtlasVariablesRunner);
    /// <summary>Bricht laufende Anfragen und Auswertungen ab.</summary>
    procedure CancelWork;
    /// <summary>Übernimmt die Antwort ARequest des Servers: Autos, Lokal und Ort für die Bindung der Überwachungen;
    /// danach auswerten.</summary>
    procedure Accept(ARequest: Integer; const AAnswer: string);
    /// <summary>Beginnt die Auswertung, wenn der Halt noch besteht.</summary>
    procedure StartEvaluate;
    /// <summary>Ein Schritt der Suche: nächsten Knoten aufklappen oder die Treffer anwenden.</summary>
    procedure SearchStep;
    /// <summary>Klappt den Knoten AKey im Reiter ATab auf und holt seine Felder.</summary>
    procedure Expand(ATab: TAtlasVariablesTab; const AKey: string);
    /// <summary>Übernimmt die Felder zur Anfrage ARequest für den Knoten AKey im Reiter ATab.</summary>
    procedure AcceptFields(ARequest: Integer; ATab: TAtlasVariablesTab; const AKey: string;
      const AFields: TArray<string>);
    /// <summary>Überwachung geändert: neu zeichnen und mit AEvaluate neue Zeilen auswerten.</summary>
    procedure WatchesChanged(AEvaluate: Boolean);
    /// <summary>AFrame an die Instanz hängen (nach jedem Anlegen des Fensters); einen verpassten Halt nachholen.
    /// </summary>
    procedure Attach(AFrame: TAtlasDebugVariablesFrame);
    /// <summary>Wechselt zum Reiter ATab.</summary>
    procedure SetTab(ATab: TAtlasVariablesTab);
    /// <summary>Suche mit AText im gezeigten Reiter (neu) starten; leer: Suche aus.</summary>
    procedure Search(const AText: string; AMode: TAtlasVariableSearchMode; ADeep: Boolean);
    /// <summary>Zeigt den aktuellen Stand im Fenster.</summary>
    procedure Refresh;
  protected
    procedure SessionStarted; override;
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    /// <summary>Ausführungspunkt lesen; False: später noch einmal (LLDB).</summary>
    function ReadLocation: Boolean; override;
    procedure Ask; override;
    procedure EvaluateSlice; override;
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugVariables = class
  private
    FDebug: TAtlasDebugContext;
    FEditValue: TAtlasIdeDebugEditValue;
    FVariablesWindow: TAtlasIdeDebugVariablesWindow;
    FInstance: TAtlasIdeDebugVariablesView;
    /// <summary>Steht das Programm noch an dem Halt, zu dem die Werte gehören?</summary>
    function StillStopped: Boolean;
    /// <summary>Antwort des Servers an Accept, solange das Fenster angemeldet ist.</summary>
    function Answered(ARequest: Integer): TProc<string>;
    /// <summary>Felder für AKey an AcceptFields, solange das Fenster angemeldet ist.</summary>
    function FieldsArrived(ARequest: Integer; ATab: TAtlasVariablesTab; const AKey: string): TAtlasDebugFieldsArrived;
    /// <summary>Ein verzögerter Wert ist da: neu zeichnen.</summary>
    function ValueArrived: TProc;
    /// <summary>Aufklappen nicht in der Benachrichtigung des Baums: später im Hauptthread.</summary>
    procedure QueueExpand(const AKey: string);
    /// <summary>Reiter, Suche und Aufklappen.</summary>
    procedure WireView(AFrame: TAtlasDebugVariablesFrame);
    /// <summary>Bindung an Klasse oder Unit (#2550): Kontextmenü, Text hinter der Zeile, Ausgeblendete zeigen.
    /// </summary>
    procedure WireScopes(AFrame: TAtlasDebugVariablesFrame);
    /// <summary>Überwachung hinzufügen und entfernen.</summary>
    procedure WireWatches(AFrame: TAtlasDebugVariablesFrame);
    /// <summary>Wert ändern (#868): nur mit laufendem „Werte ändern“, im angehaltenen Programm und mit Ort.</summary>
    procedure WireEdit(AFrame: TAtlasDebugVariablesFrame);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AEditValue: TAtlasIdeDebugEditValue;
      AVariablesWindow: TAtlasIdeDebugVariablesWindow);
    /// <summary>Teil starten; ASession liefert die Sitzung, ARun schickt Befehle an den Server.</summary>
    procedure Start(const ASession: TAtlasVariablesSessionFunc; const ARun: TAtlasVariablesRunner);
    /// <summary>Beendet den Teil.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.variablesWindow an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Verbirgt das Fenster, wenn es abgeschaltet ist.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    procedure ThemeChanged;
    /// <summary>Fenster zeigen (Befehl Atlas.DebugVariables).</summary>
    procedure ShowWindow;
    /// <summary>Nach „Wert ändern“ (#868): alle Zeilen im selben Halt neu auswerten; der geänderte Wert ist
    /// danach markiert.</summary>
    procedure Reevaluate;
    /// <summary>Namen der lokalen Variablen am aktuellen Halt (für KI-Assistenten, #1874); leer, solange das
    /// Fenster sie für diesen Halt nicht kennt oder es aus ist.</summary>
    function Locals: TArray<string>;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesTexts,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress;

/// <summary>Das Fenster, falls es schon besteht; sonst nil.</summary>
function Frame(AVariablesWindow: TAtlasIdeDebugVariablesWindow): TAtlasDebugVariablesFrame;
begin
  Result := AVariablesWindow.ExistingFrame;
end;

function NoPlace: TAtlasIdeDebugVariablesView.TPlace;
begin
  Result := Default(TAtlasIdeDebugVariablesView.TPlace);
  Result.Line := -1;
end;

{ TAtlasIdeDebugVariables }

constructor TAtlasIdeDebugVariables.Create(ADebug: TAtlasDebugContext; AEditValue: TAtlasIdeDebugEditValue;
  AVariablesWindow: TAtlasIdeDebugVariablesWindow);
begin
  inherited Create;
  FDebug := ADebug;
  FEditValue := AEditValue;
  FVariablesWindow := AVariablesWindow;
end;

function TAtlasIdeDebugVariables.StillStopped: Boolean;
begin
  Result := (TAtlasIdeDebugSession.StoppedThread <> nil) and (FInstance <> nil) and
    (FDebug.Session.StopCount = FInstance.FProgress.Stop);
end;

/// <summary>Text unten im Fenster: Hinweis ohne Server, Stand der Suche bzw. Anzahl der Zeilen.</summary>
function StatusText(ADebug: TAtlasDebugContext; ALists: TAtlasIdeVariablesLists; ATab: TAtlasVariablesTab; ASearchDone,
  AHasServer: Boolean): string;
var
  mStatus: TAtlasVariablesStatus;
begin
  mStatus := ADebug.ValueLogic.Variables.Status(ALists.Search, ATab, ALists[ATab].Count, ASearchDone, AHasServer);
  case mStatus.Kind of
    TAtlasVariablesStatusKind.NoServer:
      Result := TAtlasVariablesStrings.Text(TAtlasVariablesTextId.VariablesNoServer);
    TAtlasVariablesStatusKind.Count:
      Result := TAtlasVariablesStrings.Fmt(TAtlasVariablesTextId.VariablesCount, [mStatus.Count]);
    TAtlasVariablesStatusKind.Searching:
      Result := TAtlasVariablesStrings.Fmt(TAtlasVariablesTextId.VariablesSearching, [mStatus.Evaluations]);
    TAtlasVariablesStatusKind.Truncated:
      Result := TAtlasVariablesStrings.Fmt(TAtlasVariablesTextId.VariablesTruncated,
        [mStatus.Hits, mStatus.Evaluations]);
  else
    Result := TAtlasVariablesStrings.Fmt(TAtlasVariablesTextId.VariablesHits, [mStatus.Hits]);
  end;
end;

{ TAtlasIdeDebugVariables }

function TAtlasIdeDebugVariables.Answered(ARequest: Integer): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      if FInstance <> nil then
      begin
        FInstance.Accept(ARequest, AAnswer);
      end;
    end;
end;

function TAtlasIdeDebugVariables.FieldsArrived(ARequest: Integer; ATab: TAtlasVariablesTab;
  const AKey: string): TAtlasDebugFieldsArrived;
var
  mKey: string;
begin
  mKey := AKey;
  Result :=
    procedure(const AFields: TArray<string>)
    begin
      if FInstance <> nil then
      begin
        FInstance.AcceptFields(ARequest, ATab, mKey, AFields);
      end;
    end;
end;

function TAtlasIdeDebugVariables.ValueArrived: TProc;
begin
  Result :=
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.Refresh;
      end;
    end;
end;

procedure TAtlasIdeDebugVariables.QueueExpand(const AKey: string);
begin
  FDebug.Later(
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.Expand(FInstance.FTab, AKey);
      end;
    end);
end;

procedure TAtlasIdeDebugVariables.WireView(AFrame: TAtlasDebugVariablesFrame);
begin
  AFrame.Hooks.Tab :=
    procedure(ATab: TAtlasVariablesTab)
    begin
      if FInstance <> nil then
      begin
        FInstance.SetTab(ATab);
      end;
    end;
  AFrame.Hooks.Search :=
    procedure(const AText: string; AMode: TAtlasVariableSearchMode; ADeep: Boolean)
    begin
      if FInstance <> nil then
      begin
        FInstance.Search(AText, AMode, ADeep);
      end;
    end;
  AFrame.Hooks.Expand :=
    procedure(ANode: IAtlasEvalNode)
    begin
      QueueExpand(ANode.Key);
    end;
end;

/// <summary>Text hinter einer gebundenen Zeile: wofür sie gilt.</summary>
function ScopeText(const AScope: TAtlasWatchScope): string;
begin
  Result := '';
  if AScope.Kind <> TAtlasWatchScopeKind.Everywhere then
  begin
    Result := TAtlasVariablesStrings.Fmt(TAtlasVariablesTextId.VariablesScopeSuffix, [AScope.Name]);
  end;
end;

{ TAtlasIdeDebugVariables }

procedure TAtlasIdeDebugVariables.WireScopes(AFrame: TAtlasDebugVariablesFrame);
begin
  AFrame.Hooks.CanBind :=
    function(ANode: IAtlasEvalNode; AKind: TAtlasWatchScopeKind): Boolean
    var
      mWatches: TAtlasIdeVariablesWatches;
    begin
      Result := FInstance <> nil;
      if not Result then
      begin
        Exit;
      end;
      mWatches := FInstance.FWatches;
      // Überall: nur für gebundene Zeilen. Klasse und Unit: nur mit Halt dort, und nicht schon so gebunden.
      if AKind = TAtlasWatchScopeKind.Everywhere then
      begin
        Result := mWatches.ScopeOf(ANode).Kind <> TAtlasWatchScopeKind.Everywhere;
      end
      else
      begin
        Result := mWatches.CanBind(AKind) and (mWatches.ScopeOf(ANode).Kind <> AKind);
      end;
    end;
  AFrame.Hooks.Binding :=
    function: Boolean
    begin
      Result := (FInstance <> nil) and FInstance.FWatches.Enabled;
    end;
  AFrame.Hooks.Bind :=
    procedure(ANode: IAtlasEvalNode; AKind: TAtlasWatchScopeKind)
    begin
      if FInstance <> nil then
      begin
        FInstance.FWatches.Bind(ANode, AKind, StillStopped);
      end;
    end;
  AFrame.Hooks.ScopeText :=
    function(ANode: IAtlasEvalNode): string
    begin
      Result := '';
      if (FInstance <> nil) and FInstance.FWatches.Enabled then
      begin
        Result := ScopeText(FInstance.FWatches.ScopeOf(ANode));
      end;
    end;
  AFrame.Hooks.ShowHidden :=
    procedure(AShow: Boolean)
    begin
      if FInstance <> nil then
      begin
        FInstance.FWatches.SetShowHidden(AShow, StillStopped);
      end;
    end;
end;

procedure TAtlasIdeDebugVariables.WireWatches(AFrame: TAtlasDebugVariablesFrame);
begin
  AFrame.Hooks.AddWatch :=
    procedure(AExpression: string)
    begin
      if FInstance <> nil then
      begin
        FInstance.FWatches.Add(AExpression, StillStopped);
      end;
    end;
  AFrame.Hooks.RemoveWatch :=
    procedure(ANode: IAtlasEvalNode)
    begin
      if FInstance <> nil then
      begin
        FInstance.FWatches.Remove(ANode);
      end;
    end;
  WireScopes(AFrame);
end;

procedure TAtlasIdeDebugVariables.WireEdit(AFrame: TAtlasDebugVariablesFrame);
begin
  AFrame.Hooks.CanEditValue :=
    function: Boolean
    begin
      Result := FEditValue.Started and StillStopped and
        (FInstance.FPlace.Line >= 0);
    end;
  AFrame.Hooks.EditValue :=
    procedure(ANode: IAtlasEvalNode)
    var
      mPlace: TAtlasIdeDebugVariablesView.TPlace;
    begin
      if FInstance = nil then
      begin
        Exit;
      end;
      mPlace := FInstance.FPlace;
      FEditValue.Act(TAtlasDebugValue.Evaluated(ANode.Expression, ANode.Value), mPlace.FileName,
        mPlace.Line + 1, TAtlasIdeDebugEditValueWorker.cEditAction);
    end;
end;

{ TAtlasIdeDebugVariablesView }

constructor TAtlasIdeDebugVariablesView.Create(AOwner: TAtlasIdeDebugVariables;
  const ASession: TAtlasVariablesSessionFunc;
  const ARun: TAtlasVariablesRunner);
begin
  FOwner := AOwner;
  inherited Create(AOwner.FDebug);
  FSession := ASession;
  FRun := ARun;
  FPlace := NoPlace;
  FPrevious := NoPlace;
  FTab := TAtlasVariablesTab.Autos;
  FLists := TAtlasIdeVariablesLists.Create(FOwner.FDebug, FOwner.ValueArrived());
  FFields := TAtlasIdeDebugFieldRequests.Create(FOwner.FDebug);
  FWatches := TAtlasIdeVariablesWatches.Create(FOwner.FDebug, FLists[TAtlasVariablesTab.Watch], WatchesChanged);
  CreateTimer(cTickMs);
end;

destructor TAtlasIdeDebugVariablesView.Destroy;
begin
  // Laufende Feldanfragen halten die Sitzung: Destroy wartet sie ab.
  FreeAndNil(FFields);
  FreeAndNil(FWatches);
  FreeAndNil(FLists);
  FText := '';
  FSearch.Key := '';
  inherited Destroy;
end;

procedure TAtlasIdeDebugVariablesView.CancelWork;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FLists.Cancel;
  // Antworten noch laufender Anfragen verwerfen.
  Inc(FProgress.Request);
  FProgress.Phase := TAtlasStopPhase.Idle;
  FSearch.Key := '';
  FFields.Reap(False);
end;

procedure TAtlasIdeDebugVariablesView.SessionStarted;
begin
  FWatches.Sync(FOwner.StillStopped);
end;

procedure TAtlasIdeDebugVariablesView.SessionStopped;
var
  mSearch: IAtlasVariableSearch;
begin
  CancelWork;
  FPrevious := FPlace;
  FPlace := NoPlace;
  FText := '';
  // Ohne Fenster nichts auswerten; öffnet es sich bei diesem Halt, holt Attach ihn nach.
  if not TAtlasIdeDebugVariables.Enabled or (Frame(FOwner.FVariablesWindow) = nil) then
  begin
    FPrevious := NoPlace;
    Exit;
  end;
  FProgress.Stop := FOwner.FDebug.Session.StopCount;
  FProgress.Retries := 0;
  FLists.BeginStop;
  // Erst den Ort lesen; die Suche startet mit den neuen Werten neu.
  FProgress.Phase := TAtlasStopPhase.Location;
  mSearch := FLists.Search;
  Search(mSearch.Text, mSearch.Mode, mSearch.Deep);
  if ReadLocation then
  begin
    Ask;
  end;
end;

procedure TAtlasIdeDebugVariablesView.SessionResumed;
begin
  // Die Werte bleiben stehen bis zum nächsten Halt; nur laufende Arbeit endet.
  CancelWork;
end;

procedure TAtlasIdeDebugVariablesView.SessionEnded;
begin
  CancelWork;
  FWatches.Ended;
  FLists.Unavailable;
  FPlace := NoPlace;
  FPrevious := NoPlace;
  FText := '';
  Refresh;
end;

function TAtlasIdeDebugVariablesView.ReadLocation: Boolean;
var
  mFrames: TAtlasDebugFrames;
begin
  Result := True;
  if TAtlasIdeDebugSession.ReadStack(TAtlasIdeDebugSession.StoppedThread, 1, mFrames) =
    TAtlasDebugStackRead.Wait then
  begin
    // LLDB: Stapel kommt später; nach cLocationRetries ohne Ort weiter (nur die Überwachung).
    Inc(FProgress.Retries);
    Result := FProgress.Retries > cLocationRetries;
    if not Result then
    begin
      FTimer.Interval := cTickMs * cLocationTicks;
      FTimer.Enabled := True;
    end;
    Exit;
  end;
  if (Length(mFrames) > 0) and mFrames[0].HasSource then
  begin
    FOwner.FDebug.Sources.MarkFrames(mFrames);
    FPlace.FileName := mFrames[0].FileName;
    FPlace.Line := mFrames[0].Line - 1;
    FPlace.Routine := FOwner.FDebug.CallStackLogic.RoutineOf(mFrames[0].Header);
  end;
end;

procedure TAtlasIdeDebugVariablesView.Ask;
var
  mSession: TLspSession;
  mPrevious: Integer;
begin
  FTimer.Enabled := False;
  Inc(FProgress.Request);
  FProgress.Phase := TAtlasStopPhase.Request;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  // Ohne Ort, ohne Server oder ohne lesbare Datei: Autos und Lokal leer, die Überwachung wird ausgewertet.
  if (FPlace.FileName = '') or (mSession = nil) or not Assigned(FRun) or
    not TAtlasIdeFiles.SourceText(FPlace.FileName, FText) then
  begin
    Accept(FProgress.Request, '');
    Exit;
  end;
  mPrevious := FOwner.FDebug.ValueLogic.Variables.PreviousLine(FPrevious.FileName, FPrevious.Line, FPlace.FileName);
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(FPlace.FileName, FText);
  if not FRun(cAtlasVariablesCommand,
    FOwner.FDebug.ValueLogic.Variables.Arguments(TLspSession.PathToUri(FPlace.FileName),
    FPlace.Line, mPrevious), cRequestTimeoutMs, FOwner.Answered(FProgress.Request)) then
  begin
    Accept(FProgress.Request, '');
  end;
end;

procedure TAtlasIdeDebugVariablesView.Accept(ARequest: Integer; const AAnswer: string);
var
  mAnswer: TAtlasVariablesAnswer;
begin
  // Nur die jüngste Antwort, und nur, solange derselbe Halt besteht.
  if (ARequest <> FProgress.Request) or (FProgress.Phase <> TAtlasStopPhase.Request) or not FOwner.StillStopped then
  begin
    Exit;
  end;
  if not FOwner.FDebug.ValueLogic.Variables.ReadAnswerText(AAnswer, mAnswer) then
  begin
    mAnswer := Default(TAtlasVariablesAnswer);
  end;
  FLists[TAtlasVariablesTab.Autos].Replace(mAnswer.Autos);
  FLists[TAtlasVariablesTab.Locals].Replace(mAnswer.Locals);
  // Ohne Server bzw. ohne Felder dazu: Klasse und Unit aus dem Rahmen, ohne Vorfahren.
  if not mAnswer.Place.Known then
  begin
    mAnswer.Place := FOwner.FDebug.ValueLogic.Variables.PlaceFromFrame(FPlace.Routine, FPlace.FileName);
  end;
  FWatches.Stopped(mAnswer.Place);
  StartEvaluate;
  Refresh;
end;

procedure TAtlasIdeDebugVariablesView.StartEvaluate;
begin
  // StillStopped an dieser Instanz: derselbe Halt wie in FProgress, Thread angehalten.
  if StillAtStop then
  begin
    BeginEvaluate(cTickMs);
  end;
end;

procedure TAtlasIdeDebugVariablesView.EvaluateSlice;
var
  mChanged, mWaiting: Boolean;
begin
  if not FOwner.StillStopped then
  begin
    CancelWork;
    Exit;
  end;
  // Verzögerter Wert (LLDB) oder Felder für die Suche: warten.
  if FLists.Busy or (FSearch.Key <> '') then
  begin
    Exit;
  end;
  case FLists.Slice(FTab, FPlace.FileName, FPlace.Line, mChanged) of
    TAtlasVariablesStep.Stopped:
      begin
        // Kein angehaltener Prozess mehr.
        CancelWork;
        Refresh;
        Exit;
      end;
    TAtlasVariablesStep.Done:
      SearchStep;
    TAtlasVariablesStep.More, TAtlasVariablesStep.Wait: ;
  end;
  mWaiting := FLists.Busy or (FSearch.Key <> '') or not FSearch.Done;
  if not mWaiting and not FLists.HasPending then
  begin
    FTimer.Enabled := False;
    FProgress.Phase := TAtlasStopPhase.Idle;
  end;
  if mChanged then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeDebugVariablesView.SearchStep;
var
  mSearch: IAtlasVariableSearch;
  mNode: IAtlasEvalNode;
begin
  if FSearch.Done then
  begin
    Exit;
  end;
  mSearch := FLists.Search;
  mNode := mSearch.NextToOpen(FLists[FTab]);
  if mNode = nil then
  begin
    // Durch oder an der Grenze: Treffer bestimmen, Pfade aufklappen, Rest ausblenden.
    mSearch.Apply(FLists[FTab]);
    FSearch.Done := True;
  end
  else
  begin
    mSearch.Opened(mNode);
    if not mNode.ChildrenLoaded then
    begin
      FSearch.Key := mNode.Key;
      Expand(FTab, mNode.Key);
    end;
  end;
  Refresh;
end;

procedure TAtlasIdeDebugVariablesView.Expand(ATab: TAtlasVariablesTab; const AKey: string);
var
  mNode: IAtlasEvalNode;
  mSession: TLspSession;
begin
  mNode := FLists[ATab].Find(AKey);
  if (mNode = nil) or mNode.ChildrenLoaded then
  begin
    Exit;
  end;
  mNode.Expanded := True;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  // Ohne Server, ohne Quelltext am Halt: Teile des Ergebnis-Strings.
  if (mSession = nil) or (FPlace.FileName = '') or (FText = '') or (mNode.Expression = '') then
  begin
    AcceptFields(FProgress.Request, ATab, AKey, nil);
    Exit;
  end;
  mSession.Sync(FPlace.FileName, FText);
  FFields.Start(mSession, FPlace.FileName, FPlace.Line, mNode.Expression + '.', False,
    FOwner.FieldsArrived(FProgress.Request, ATab, AKey));
end;

procedure TAtlasIdeDebugVariablesView.AcceptFields(ARequest: Integer; ATab: TAtlasVariablesTab; const AKey: string;
  const AFields: TArray<string>);
var
  mList: IAtlasEvalList;
  mNode: IAtlasEvalNode;
begin
  // Antwort eines früheren Halts: verwerfen.
  if ARequest <> FProgress.Request then
  begin
    Exit;
  end;
  mList := FLists[ATab];
  mNode := mList.Find(AKey);
  // Felder des Index ersetzen Teile, die der Wert inzwischen geliefert hat.
  FOwner.FDebug.ValueLogic.Evaluate.AcceptFields(mList, mNode, AFields);
  if (ATab = FTab) and (AKey = FSearch.Key) then
  begin
    FSearch.Key := '';
    if mNode <> nil then
    begin
      FLists.Search.Loaded(mNode);
    end;
  end;
  Refresh;
  if FProgress.Phase = TAtlasStopPhase.Idle then
  begin
    StartEvaluate;
  end;
end;

procedure TAtlasIdeDebugVariablesView.WatchesChanged(AEvaluate: Boolean);
begin
  Refresh;
  if AEvaluate and (FProgress.Phase = TAtlasStopPhase.Idle) then
  begin
    StartEvaluate;
  end;
end;

procedure TAtlasIdeDebugVariablesView.Attach(AFrame: TAtlasDebugVariablesFrame);
begin
  FOwner.WireView(AFrame);
  FOwner.WireWatches(AFrame);
  FOwner.WireEdit(AFrame);
  AFrame.SetTab(FTab);
  AFrame.SetList(FLists[FTab], FLists.Search);
  FWatches.Sync(FOwner.StillStopped);
  if (TAtlasIdeDebugSession.StoppedThread <> nil) and (FOwner.FDebug.Session.StopCount <> FProgress.Stop) then
  begin
    SessionStopped;
  end;
  Refresh;
end;

procedure TAtlasIdeDebugVariablesView.SetTab(ATab: TAtlasVariablesTab);
var
  mSearch: IAtlasVariableSearch;
begin
  FTab := ATab;
  if Frame(FOwner.FVariablesWindow) <> nil then
  begin
    Frame(FOwner.FVariablesWindow).SetTab(ATab);
    Frame(FOwner.FVariablesWindow).SetList(FLists[ATab], FLists.Search);
  end;
  // Die Suche gilt für den gezeigten Reiter: dort neu.
  mSearch := FLists.Search;
  Search(mSearch.Text, mSearch.Mode, mSearch.Deep);
end;

procedure TAtlasIdeDebugVariablesView.Search(const AText: string; AMode: TAtlasVariableSearchMode; ADeep: Boolean);
var
  mSettings: TAtlasDebuggerValues;
begin
  mSettings := TAtlasDebuggerSettings.Current;
  FLists.Search.Start(AText, AMode, ADeep, mSettings.DebugVariablesSearchDepth,
    mSettings.DebugVariablesSearchLimit);
  FSearch.Key := '';
  FSearch.Done := False;
  if FOwner.StillStopped then
  begin
    if FProgress.Phase = TAtlasStopPhase.Idle then
    begin
      StartEvaluate;
    end;
  end
  else
  begin
    // Ohne angehaltenen Prozess öffnet die Suche nichts: nur im Vorhandenen.
    FLists.Search.Apply(FLists[FTab]);
    FSearch.Done := True;
  end;
  Refresh;
end;

procedure TAtlasIdeDebugVariablesView.Refresh;
var
  mFrame: TAtlasDebugVariablesFrame;
  mHasServer: Boolean;
begin
  mFrame := Frame(FOwner.FVariablesWindow);
  if mFrame = nil then
  begin
    Exit;
  end;
  mHasServer := Assigned(FSession) and (FSession() <> nil);
  mFrame.SetHidden(FWatches.Hidden, FWatches.ShowHidden);
  mFrame.Refresh;
  mFrame.SetStatus(StatusText(FOwner.FDebug, FLists, FTab, FSearch.Done, mHasServer));
end;

{ TAtlasIdeDebugVariables }

procedure TAtlasIdeDebugVariables.Start(const ASession: TAtlasVariablesSessionFunc;
  const ARun: TAtlasVariablesRunner);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugVariablesView.Create(Self, ASession, ARun);
    FInstance.Listen;
  end;
  FDebug.Session.Start;
  FVariablesWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugVariablesFrame)
    begin
      if FInstance <> nil then
      begin
        FInstance.Attach(AFrame);
      end;
    end;
  FVariablesWindow.Prepare;
  // Eingeschaltet, während der Prozess steht und das Fenster schon besteht: gleich für diesen Halt.
  if (TAtlasIdeDebugSession.StoppedThread <> nil) and (Frame(FVariablesWindow) <> nil) then
  begin
    FInstance.SessionStopped;
  end;
end;

procedure TAtlasIdeDebugVariables.Release;
var
  mInstance: TAtlasIdeDebugVariablesView;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  // Der Frame zeigt die Listen der Instanz: erst lösen, dann Fenster und Instanz freigeben.
  if Frame(FVariablesWindow) <> nil then
  begin
    Frame(FVariablesWindow).SetList(nil, nil);
  end;
  FVariablesWindow.Release;
  mInstance.Free;
end;

function TAtlasIdeDebugVariables.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugVariables.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugVariablesWindow;
end;

procedure TAtlasIdeDebugVariables.ApplySettings;
begin
  if (FInstance <> nil) and not Enabled then
  begin
    FVariablesWindow.Hide;
  end;
end;

procedure TAtlasIdeDebugVariables.ThemeChanged;
begin
  FVariablesWindow.ApplyTheme;
end;

procedure TAtlasIdeDebugVariables.ShowWindow;
var
  mShown: TAtlasDebugVariablesFrame;
begin
  if (FInstance = nil) or not Enabled then
  begin
    Exit;
  end;
  mShown := FVariablesWindow.Show;
  if mShown <> nil then
  begin
    FInstance.Attach(mShown);
  end;
end;

procedure TAtlasIdeDebugVariables.Reevaluate;
var
  mSearch: IAtlasVariableSearch;
begin
  if not StillStopped or (Frame(FVariablesWindow) = nil) then
  begin
    Exit;
  end;
  // Wie ein neuer Halt am selben Ort: Autos und Lokal bleiben, alle Werte kommen neu.
  FInstance.CancelWork;
  FInstance.FLists.BeginStop;
  mSearch := FInstance.FLists.Search;
  FInstance.Search(mSearch.Text, mSearch.Mode, mSearch.Deep);
end;

function TAtlasIdeDebugVariables.Locals: TArray<string>;
var
  mList: IAtlasEvalList;
  mIndex: Integer;
begin
  Result := nil;
  if not StillStopped then
  begin
    Exit;
  end;
  mList := FInstance.FLists[TAtlasVariablesTab.Locals];
  SetLength(Result, mList.Count);
  for mIndex := 0 to mList.Count - 1 do
  begin
    Result[mIndex] := mList.Roots[mIndex].Expression;
  end;
end;

end.
