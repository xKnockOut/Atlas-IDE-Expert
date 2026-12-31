/// <summary>Beim nächsten Ereignis anhalten in der IDE: Handler beim Server erfragen, Halte setzen und beim Treffer
/// anhalten.</summary>
/// <remarks>
/// Beim nächsten Ereignis anhalten (#856) im Debugger der IDE. Welche Handler
/// das Projekt hat, rechnet der Server (atlas.server.eventHandlers: Formulare
/// und Zuweisungen im Code); die Auswahl trifft Atlas.IDE.Debugger.Debug.Internals.EventBreak,
/// Dialog und Leiste zeichnet Atlas.IDE.Debugger.Debug.Hosting.EventBreakView. Hier bleiben:
/// - Eintrag „Beim nächsten Ereignis anhalten…“ im Menü Start (RunMenu) und
///   der Befehl Atlas.BreakOnNextEvent; sichtbar nach debug.breakOnNextEvent.
///   Nur mit laufendem oder angehaltenem Programm.
/// - Ein zweiter Aufruf während der Beobachtung beendet sie.
/// - Je Stelle (erste Anweisung des Handlers) ein vorübergehender Haltepunkt
///   in der Gruppe Atlas.Ereignis;
///   Haltepunkte des Benutzers bleiben, wie sie sind. Ab 500 Stellen eine
///   Meldung, dass das Setzen dauern kann.
/// - „Nur sichtbare Formulare“: Atlas hält das Programm kurz an (Pause), liest
///   Screen.Forms über Auswertungen und lässt es weiterlaufen. Geht das nicht,
///   gelten alle Formulare (Meldung). Gibt es dann nichts zu beobachten oder
///   bricht der Benutzer ab, läuft das von Atlas angehaltene Programm weiter
///   (#4571).
/// - Beim ersten Halt entfernt Atlas alle eigenen Haltepunkte. Hält das
///   Programm an einem Handler, nennt die Leiste Komponente, Ereignis und
///   Handler; teilen sich mehrere Komponenten den Handler, entscheidet
///   Sender.Name. „Weiter beobachten“ setzt dieselben Stellen neu und lässt das
///   Programm weiterlaufen. Hält es woanders, endet die Beobachtung mit einer
///   Meldung.
/// - Die Wahl im Dialog gilt bis zum Neustart der IDE.
/// Gesichert über TAtlasFeature.Debugger (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventBreak;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Menus,
  Atlas.IDE.Debugger.Debug.Hosting.Pace,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Contract.EventBreak,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreakView,
  Atlas.Plugin.Notifications.MessageSink;

type
  TAtlasEventBreakSessionFunc = reference to function: TLspSession;

  TAtlasIdeEventBreak = class
  private const
    /// <summary>Der Server liest dafür alle Units und Formulare des Projekts.</summary>
    cTimeoutMs = 30000;
    cEvaluateMs = 1500;
    cTickMs = 100;
    /// <summary>So lange wartet Atlas nach Pause auf den Halt (für die sichtbaren Formulare).</summary>
    cPauseWaitMs = 3000;
  private type
    /// <summary>Gesetzte Haltepunkte und die Orte dazu (bleiben für „Weiter beobachten“).</summary>
    TArmedState = record
      Locations: TArray<TAtlasEventLocation>;
      Breaks: TArray<IOTABreakpoint>;
    end;
  private class var
    FInstance: TAtlasIdeEventBreak;
  private
    FSession: TAtlasEventBreakSessionFunc;
    FMessage: TAtlasMessageSink;
    FPace: TAtlasIdeDebugPace;
    FMenuItem: TMenuItem;
    FBar: TAtlasEventBreakBar;
    FChoice: TAtlasEventChoice;
    FAnswer: TAtlasEventAnswer;
    FWatch: TAtlasEventWatch;
    FArmed: TArmedState;
    /// <summary>Menüeintrag „Beim nächsten Ereignis anhalten …“.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Startet die Beobachtung nach dem Dialog; ein zweiter Aufruf beendet sie.</summary>
    procedure Execute;
    /// <summary>Server fragen und Auswahl im Dialog; False bei Abbruch oder ohne Prozess.</summary>
    function Choose(out AProcess: IOTAProcess): Boolean;
    /// <summary>Haltepunkte nach FChoice setzen; laufendes Programm erst anhalten.</summary>
    procedure ArmFor(const AProcess: IOTAProcess);
    /// <summary>Setzt Halte nur in den sichtbaren Formularen; geht das nicht, in allen.</summary>
    procedure ArmVisibleForms;
    /// <summary>Beendet wie Finish; hat Atlas das Programm dafür angehalten oder kommt dieser Halt noch, läuft es
    /// weiter.</summary>
    procedure Abandon;
    /// <summary>Lässt AProcess nach dem Halt durch die eigene Pause weiterlaufen, außer an einem Haltepunkt des
    /// Benutzers.</summary>
    procedure ResumePaused(const AProcess: IOTAProcess);
    /// <summary>Nach dem Abbrechen: wartet auf den Halt der eigenen Pause und lässt AProcess dann weiterlaufen.
    /// </summary>
    procedure StepResuming(const AProcess: IOTAProcess);
    /// <summary>Folgt dem Prozess und räumt nach dem Ende auf.</summary>
    procedure Step;
    /// <summary>Zeigt die Leiste mit dem Text ACaption.</summary>
    procedure ShowBar(const ACaption: string);
    /// <summary>Fragt den Server nach den Handlern; False ohne Server oder Antwort.</summary>
    function Query: Boolean;
    /// <summary>Text zur Wahl AChoice: Zahl der Handler und Haltestellen.</summary>
    function CountText(const AChoice: TAtlasEventChoice): string;
    /// <summary>Namen der sichtbaren Formulare im Programm; False, wenn die Auswertung scheitert.</summary>
    class function VisibleForms(out AForms: TArray<string>): Boolean; static;
    /// <summary>Wählt die Handler nach AChoice und AVisibleForms und merkt ihre Haltestellen.</summary>
    procedure Arm(const AChoice: TAtlasEventChoice; const AVisibleForms: TArray<string>);
    /// <summary>Sichtbare Formulare unbekannt: Meldung, dann alle Formulare.</summary>
    procedure ArmAllForms;
    /// <summary>Setzt die Halte auf die gemerkten Stellen.</summary>
    procedure Watch;
    /// <summary>Halt im Prozess AProcess: entfernt die Halte und zeigt die Leiste, wenn er an einer der Stellen
    /// steht.</summary>
    procedure Stopped(const AProcess: IOTAProcess);
    /// <summary>Weiter beobachten: Leiste zu und Halte neu setzen.</summary>
    procedure KeepWatching;
    /// <summary>Beendet die Beobachtung und entfernt die Halte.</summary>
    procedure Finish;
    /// <summary>Schließt die Leiste.</summary>
    procedure HideBar;
    /// <summary>Legt den Menüeintrag an.</summary>
    procedure InstallMenu;
    /// <summary>Zeigt den Menüeintrag nur, wenn die Funktion an ist.</summary>
    procedure UpdateMenu;
    /// <summary>Wertet AExpression mit Aufrufen und Zeitgrenze aus; False ohne Wert.</summary>
    class function Evaluate(const AExpression: string; out AValue: string): Boolean; static;
  public
    /// <summary>Legt die Funktion mit der Sitzungsquelle ASession und der Meldungsausgabe AMessage an.</summary>
    constructor Create(const ASession: TAtlasEventBreakSessionFunc; const AMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>ASession liefert die laufende Sitzung (nil ohne), AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    class procedure Install(const ASession: TAtlasEventBreakSessionFunc; const AMessage: TProc<string>); static;
    /// <summary>Gibt die Instanz frei.</summary>
    class procedure Uninstall; static;
    /// <summary>debug.breakOnNextEvent an und Atlas an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl Atlas.BreakOnNextEvent (Menü Start, Palette); während der Beobachtung beendet er sie.
    /// </summary>
    class procedure Run; static;
    /// <summary>Sichtbarkeit des Menüeintrags nach geänderten Einstellungen.</summary>
    class procedure ApplySettings; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreakNames,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreakTexts,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopBar,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.RunMenu,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Caret,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic;

const
  cMenuItemName = 'AtlasBreakOnNextEventItem';
  cBreakpointGroup = 'Atlas.Ereignis';

/// <summary>Laufender Prozess; ohne ihn eine Meldung an AReport.</summary>
function CurrentProcess(out AProcess: IOTAProcess; const AReport: TAtlasMessageSink): Boolean;
begin
  AProcess := TAtlasIdeBreakpoints.CurrentProcess;
  Result := AProcess <> nil;
  if not Result then
  begin
    AReport.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakNoProcess));
  end;
end;

/// <summary>Behandler am Halt in ALocation; bei mehreren nach Sender.Name, -1 wenn nicht bestimmbar.</summary>
function IdentifyHandler(const AAnswer: TAtlasEventAnswer; const ALocation: TAtlasEventLocation): Integer;
var
  mSender: string;
begin
  Result := -1;
  if not TAtlasDebugEventBreakSlot.Get.NeedsSender(ALocation) then
  begin
    Result := ALocation.Items[0];
  end
  else if TAtlasIdeEventBreak.Evaluate('Sender.Name', mSender) then
  begin
    Result := TAtlasDebugEventBreakSlot.Get.Identify(AAnswer.Handlers, ALocation,
      TAtlasDebugEventBreakSlot.Get.Unquote(mSender));
  end;
end;

/// <summary>Hält das Programm an einem neuen Ort? Noch am Start und nie gelaufen: Run ist noch nicht angekommen.
/// </summary>
function StoppedAnew(const AProcess: IOTAProcess; var AWatch: TAtlasEventWatch): Boolean;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := False;
  if not TAtlasIdeBreakpoints.IsStopped(AProcess) then
  begin
    AWatch.Running;
    Exit;
  end;
  TAtlasIdeBreakpoints.Position(AProcess.CurrentThread, mFileName, mLine);
  Result := TAtlasDebugEventBreakSlot.Get.StoppedAnew(AWatch, mFileName, mLine);
end;

{ TAtlasIdeEventBreak }

constructor TAtlasIdeEventBreak.Create(const ASession: TAtlasEventBreakSessionFunc; const AMessage: TProc<string>);
begin
  inherited Create;
  FSession := ASession;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FChoice := TAtlasEventChoice.Defaults;
  FWatch.StartLine := -1;
  FPace := TAtlasIdeDebugPace.Create(cTickMs, Step);
  InstallMenu;
end;

destructor TAtlasIdeEventBreak.Destroy;
var
  mProcess: IOTAProcess;
begin
  FreeAndNil(FPace);
  // Beim Entladen am Halt der eigenen Pause: Das Programm soll nicht stehen bleiben.
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  if TAtlasIdeBreakpoints.IsStopped(mProcess) then
  begin
    ResumePaused(mProcess);
  end;
  // Beim Entladen mitten in der Beobachtung: keine Haltepunkte zurücklassen.
  TAtlasIdeBreakpoints.RemoveAll(FArmed.Breaks);
  FreeAndNil(FBar);
  FreeAndNil(FMenuItem);
  FArmed.Locations := nil;
  FAnswer := Default(TAtlasEventAnswer);
  inherited;
end;

procedure TAtlasIdeEventBreak.MenuClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      Run;
    end);
end;

procedure TAtlasIdeEventBreak.Execute;
var
  mProcess: IOTAProcess;
begin
  HideBar;
  // Zweiter Aufruf: Beobachtung beenden.
  if FWatch.Phase in [TAtlasEventWatchPhase.Pausing, TAtlasEventWatchPhase.Watching] then
  begin
    Abandon;
    FMessage.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakCancelled));
  end
  else if Choose(mProcess) then
  begin
    ArmFor(mProcess);
  end;
end;

function TAtlasIdeEventBreak.Choose(out AProcess: IOTAProcess): Boolean;
var
  mChoice: TAtlasEventChoice;
begin
  Result := False;
  if not CurrentProcess(AProcess, FMessage) or not Query then
  begin
    Exit;
  end;
  mChoice := FChoice;
  if not TAtlasEventBreakDialog.Execute(mChoice, TAtlasDebugEventBreakSlot.Get.Forms(FAnswer.Handlers),
    TAtlasDebuggerSettings.Current.DebugBreakOnNextEventExcluded,
    function(const AChoice: TAtlasEventChoice): string
    begin
      Result := CountText(AChoice);
    end) then
  begin
    Exit;
  end;
  FChoice := mChoice;
  if FAnswer.Unresolved > 0 then
  begin
    FMessage.Say(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakUnresolved, [FAnswer.Unresolved]));
  end;
  // Der Dialog war modal: Das Programm kann inzwischen beendet sein.
  Result := CurrentProcess(AProcess, FMessage);
end;

procedure TAtlasIdeEventBreak.ArmFor(const AProcess: IOTAProcess);
begin
  case TAtlasDebugEventBreakSlot.Get.ArmWay(FChoice.Scope, TAtlasIdeBreakpoints.IsStopped(AProcess)) of
    TAtlasEventArmWay.Direct:
      Arm(FChoice, nil);
    TAtlasEventArmWay.VisibleNow:
      ArmVisibleForms;
  else
    // Programm läuft: kurz anhalten, im Takt auf den Halt warten, dann Formulare lesen.
    FWatch.Phase := TAtlasEventWatchPhase.Pausing;
    FWatch.PauseStarted := TAtlasTicks.Now;
    FPace.Timer.Enabled := True;
    try
      AProcess.Pause;
    except
      on E: Exception do
      begin
        TAtlasGuard.Log('Debugger: Anhalten gescheitert: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
        FWatch.Phase := TAtlasEventWatchPhase.Idle;
        ArmAllForms;
      end;
    end;
  end;
end;

procedure TAtlasIdeEventBreak.ArmVisibleForms;
var
  mForms: TArray<string>;
begin
  if VisibleForms(mForms) then
  begin
    Arm(FChoice, mForms);
  end
  else
  begin
    ArmAllForms;
  end;
end;

procedure TAtlasIdeEventBreak.Abandon;
var
  mPausing: Boolean;
begin
  mPausing := FWatch.Phase = TAtlasEventWatchPhase.Pausing;
  Finish;
  if mPausing then
  begin
    FWatch.Phase := TAtlasEventWatchPhase.Resuming;
    FWatch.PauseStarted := TAtlasTicks.Now;
    FPace.Timer.Enabled := True;
    // Steht das Programm schon, gleich fortsetzen.
    Step;
  end;
end;

procedure TAtlasIdeEventBreak.ResumePaused(const AProcess: IOTAProcess);
var
  mFileName: string;
  mLine: Integer;
begin
  TAtlasIdeBreakpoints.Position(AProcess.CurrentThread, mFileName, mLine);
  // Eine Exception statt der Pause bleibt stehen.
  if (AProcess.ProcessState = psStopped) and TAtlasDebugEventBreakSlot.Get.MayResume(FWatch.Phase,
    TAtlasIdeBreakpoints.ForeignAt(mFileName, mLine, cBreakpointGroup)) then
  begin
    AProcess.Run(ormRun);
  end;
end;

procedure TAtlasIdeEventBreak.StepResuming(const AProcess: IOTAProcess);
var
  mOutcome: TAtlasEventPauseOutcome;
begin
  mOutcome := TAtlasDebugEventBreakSlot.Get.PauseOutcome(TAtlasIdeBreakpoints.IsStopped(AProcess),
    TAtlasTicks.Since(FWatch.PauseStarted), cPauseWaitMs);
  if mOutcome = TAtlasEventPauseOutcome.Waiting then
  begin
    Exit;
  end;
  if mOutcome = TAtlasEventPauseOutcome.Stopped then
  begin
    ResumePaused(AProcess);
  end;
  Finish;
end;

procedure TAtlasIdeEventBreak.Step;
var
  mProcess: IOTAProcess;
  mOutcome: TAtlasEventPauseOutcome;
begin
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  if mProcess = nil then
  begin
    // Programm beendet: aufräumen.
    HideBar;
    if FWatch.Phase in [TAtlasEventWatchPhase.Pausing, TAtlasEventWatchPhase.Watching] then
    begin
      FMessage.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakEnded));
    end;
    Finish;
  end
  else if FWatch.Phase = TAtlasEventWatchPhase.Resuming then
  begin
    StepResuming(mProcess);
  end
  else if FWatch.Phase = TAtlasEventWatchPhase.Pausing then
  begin
    mOutcome := TAtlasDebugEventBreakSlot.Get.PauseOutcome(TAtlasIdeBreakpoints.IsStopped(mProcess),
      TAtlasTicks.Since(FWatch.PauseStarted), cPauseWaitMs);
    if mOutcome = TAtlasEventPauseOutcome.Stopped then
    begin
      ArmVisibleForms;
    end
    else if mOutcome = TAtlasEventPauseOutcome.TimedOut then
    begin
      // Kein Halt nach Pause: alle Formulare.
      ArmAllForms;
    end;
  end
  else if FWatch.Phase = TAtlasEventWatchPhase.Watching then
  begin
    if StoppedAnew(mProcess, FWatch) then
    begin
      Stopped(mProcess);
    end;
  end
  else if not TAtlasIdeBreakpoints.IsStopped(mProcess) then
  begin
    // Leiste zu, sobald das Programm wieder läuft.
    HideBar;
    FPace.Timer.Enabled := False;
  end;
end;

procedure TAtlasIdeEventBreak.ShowBar(const ACaption: string);
var
  mPoint: TPoint;
begin
  if FBar = nil then
  begin
    FBar := TAtlasEventBreakBar.Create(nil);
    FBar.OnContinue :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger,
          procedure
          begin
            if FInstance <> nil then
            begin
              FInstance.KeepWatching;
            end;
          end);
      end;
    FBar.OnClose :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger,
          procedure
          begin
            if FInstance <> nil then
            begin
              FInstance.HideBar;
            end;
          end);
      end;
  end;
  // Unter der Zeile mit der Schreibmarke: Die IDE setzt sie beim Halt auf den Ausführungspunkt.
  mPoint := TAtlasIdeCaret.BelowLine;
  FBar.Colors := TAtlasIdeStyle.Colors;
  FBar.SetScaling(TAtlasPopupWindow.MonitorPPI(mPoint), 1, '', 10);
  FBar.ShowFor(ACaption, mPoint);
end;

function TAtlasIdeEventBreak.Query: Boolean;
var
  mSession: TLspSession;
  mProject: string;
  mAnswer: TJSONValue;
begin
  Result := False;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    FMessage.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  try
    mAnswer := mSession.RunCommand(cAtlasEventBreakCommand,
      TAtlasDebugEventBreakSlot.Get.Arguments(TLspSession.PathToUri(mProject)),
      cTimeoutMs);
    try
      if not TAtlasDebugEventBreakSlot.Get.ReadAnswer(mAnswer, FAnswer) then
      begin
        FAnswer := Default(TAtlasEventAnswer);
      end;
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
    begin
      FMessage.Say(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakFailed, [E.Message]));
      Exit;
    end;
  end;
  if Length(FAnswer.Handlers) = 0 then
  begin
    FMessage.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakNoHandlers));
    Exit;
  end;
  Result := True;
end;

function TAtlasIdeEventBreak.CountText(const AChoice: TAtlasEventChoice): string;
var
  mChoice: TAtlasEventChoice;
  mSelected: TArray<Integer>;
begin
  // Welche Formulare sichtbar sind, steht erst beim Start fest: bis dahin zählen alle.
  mChoice := TAtlasDebugEventBreakSlot.Get.CountChoice(AChoice);
  mSelected := TAtlasDebugEventBreakSlot.Get.Select(FAnswer.Handlers, mChoice,
    TAtlasEventBreakSettings.ExcludedList(TAtlasDebuggerSettings.Current.DebugBreakOnNextEventExcluded), nil);
  Result := TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakCount,
    [Length(mSelected), Length(TAtlasDebugEventBreakSlot.Get.Locations(FAnswer.Handlers, mSelected))]);
end;

class function TAtlasIdeEventBreak.VisibleForms(out AForms: TArray<string>): Boolean;
var
  mValue: string;
  mCount, mIndex: Integer;
begin
  AForms := nil;
  Result := Evaluate(TAtlasDebugEventBreakSlot.Get.FormCountExpression(), mValue) and
    TAtlasDebugEventBreakSlot.Get.FormCount(mValue, mCount);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to mCount - 1 do
  begin
    if not Evaluate(TAtlasDebugEventBreakSlot.Get.FormVisibleExpression(mIndex), mValue) then
    begin
      Exit(False);
    end;
    if not TAtlasDebugEventBreakSlot.Get.IsTrue(mValue) then
    begin
      Continue;
    end;
    if not Evaluate(TAtlasDebugEventBreakSlot.Get.FormClassExpression(mIndex), mValue) then
    begin
      Exit(False);
    end;
    AForms := AForms + [TAtlasDebugEventBreakSlot.Get.Unquote(mValue)];
  end;
end;

procedure TAtlasIdeEventBreak.Arm(const AChoice: TAtlasEventChoice; const AVisibleForms: TArray<string>);
var
  mSelected: TArray<Integer>;
  mPhase: TAtlasEventWatchPhase;
begin
  mPhase := FWatch.Phase;
  FWatch.Phase := TAtlasEventWatchPhase.Idle;
  mSelected := TAtlasDebugEventBreakSlot.Get.Select(FAnswer.Handlers, AChoice,
    TAtlasEventBreakSettings.ExcludedList(TAtlasDebuggerSettings.Current.DebugBreakOnNextEventExcluded), AVisibleForms);
  FArmed.Locations := TAtlasDebugEventBreakSlot.Get.Locations(FAnswer.Handlers, mSelected);
  case TAtlasDebugEventBreakSlot.Get.ArmCount(Length(FArmed.Locations)) of
    TAtlasEventArmCount.Empty:
      begin
        FMessage.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakNoHandlers));
        // Hat Atlas das Programm für die sichtbaren Formulare angehalten, läuft es weiter.
        FWatch.Phase := mPhase;
        Abandon;
        Exit;
      end;
    TAtlasEventArmCount.Many:
      FMessage.Say(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakMany, [Length(FArmed.Locations)]));
  end;
  Watch;
  FMessage.Say(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakWatching, [Length(FArmed.Locations)]));
end;

procedure TAtlasIdeEventBreak.ArmAllForms;
var
  mChoice: TAtlasEventChoice;
begin
  FMessage.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakVisibleUnknown));
  // Nur für diese Beobachtung; die Wahl im Dialog bleibt „sichtbare Formulare“.
  mChoice := FChoice;
  mChoice.Scope := TAtlasEventScope.AllForms;
  Arm(mChoice, nil);
end;

procedure TAtlasIdeEventBreak.Watch;
var
  mProcess: IOTAProcess;
  mLocation: TAtlasEventLocation;
  mBreakpoint: IOTABreakpoint;
  mStopped: Boolean;
  mFileName: string;
  mLine: Integer;
begin
  TAtlasIdeBreakpoints.RemoveAll(FArmed.Breaks);
  for mLocation in FArmed.Locations do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Add(mLocation.FileName, mLocation.Line, cBreakpointGroup);
    if mBreakpoint <> nil then
    begin
      FArmed.Breaks := FArmed.Breaks + [mBreakpoint];
    end;
  end;
  FPace.Timer.Enabled := True;
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  mStopped := TAtlasIdeBreakpoints.IsStopped(mProcess);
  mFileName := '';
  mLine := -1;
  if mStopped then
  begin
    TAtlasIdeBreakpoints.Position(mProcess.CurrentThread, mFileName, mLine);
  end;
  FWatch.Start(mStopped, mFileName, mLine);
  if mStopped then
  begin
    mProcess.Run(ormRun);
  end;
end;

procedure TAtlasIdeEventBreak.Stopped(const AProcess: IOTAProcess);
var
  mFileName, mCaption: string;
  mLine, mFound: Integer;
begin
  TAtlasIdeBreakpoints.Position(AProcess.CurrentThread, mFileName, mLine);
  // Erster Halt, gleich wo: eigene Haltepunkte entfernen (FArmed.Locations bleibt für „Weiter beobachten“).
  Finish;
  mFound := TAtlasDebugEventBreakSlot.Get.LocationAt(FArmed.Locations, mFileName, mLine);
  if mFound < 0 then
  begin
    if AProcess.ProcessState = psStopped then
    begin
      FMessage.Say(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakElsewhere, [ExtractFileName(mFileName),
        mLine + 1]));
    end;
    Exit;
  end;
  mCaption := TAtlasDebugEventBreakSlot.Get.Caption(FAnswer.Handlers, FArmed.Locations[mFound],
    IdentifyHandler(FAnswer, FArmed.Locations[mFound]));
  FMessage.Say(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakStopped, [mCaption]));
  ShowBar(mCaption);
  // Im Takt bleiben, um die Leiste zu schließen, sobald das Programm weiterläuft.
  FPace.Timer.Enabled := True;
end;

procedure TAtlasIdeEventBreak.KeepWatching;
begin
  HideBar;
  if TAtlasIdeBreakpoints.CurrentProcess = nil then
  begin
    FMessage.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakEnded));
    Exit;
  end;
  if Length(FArmed.Locations) > 0 then
  begin
    Watch;
  end;
end;

procedure TAtlasIdeEventBreak.Finish;
begin
  FPace.Timer.Enabled := False;
  FWatch.Phase := TAtlasEventWatchPhase.Idle;
  TAtlasIdeBreakpoints.RemoveAll(FArmed.Breaks);
end;

procedure TAtlasIdeEventBreak.HideBar;
begin
  TAtlasStopBar.Hide(FBar);
end;

procedure TAtlasIdeEventBreak.InstallMenu;
begin
  FMenuItem := TAtlasIdeRunMenu.AddItem(cMenuItemName,
    TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EventBreakCommand), MenuClick);
  UpdateMenu;
end;

procedure TAtlasIdeEventBreak.UpdateMenu;
begin
  TAtlasIdeRunMenu.ShowItem(FMenuItem, Enabled);
end;

class function TAtlasIdeEventBreak.Evaluate(const AExpression: string; out AValue: string): Boolean;
begin
  // ClassName und die Eigenschaften von Screen sind Aufrufe: erlauben.
  Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, TAtlasVisualizerEvaluation.Calls, cEvaluateMs, AValue);
end;

class procedure TAtlasIdeEventBreak.Install(const ASession: TAtlasEventBreakSessionFunc;
  const AMessage: TProc<string>);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeEventBreak.Create(ASession, AMessage);
  end;
end;

class procedure TAtlasIdeEventBreak.Uninstall;
begin
  FreeAndNil(FInstance);
end;

class function TAtlasIdeEventBreak.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugBreakOnNextEvent;
end;

class procedure TAtlasIdeEventBreak.Run;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  if not Enabled then
  begin
    FInstance.FMessage.Say(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakOff));
    Exit;
  end;
  FInstance.Execute;
end;

class procedure TAtlasIdeEventBreak.ApplySettings;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  FInstance.UpdateMenu;
  // Ausgeschaltet während der Beobachtung: Haltepunkte gleich entfernen.
  if not Enabled and (FInstance.FWatch.Phase in [TAtlasEventWatchPhase.Pausing,
    TAtlasEventWatchPhase.Watching]) then
  begin
    FInstance.Abandon;
  end;
end;

end.
