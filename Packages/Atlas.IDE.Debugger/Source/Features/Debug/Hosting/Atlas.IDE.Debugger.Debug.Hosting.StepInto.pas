/// <summary>Gezielt hineinspringen (#836) im Debugger der IDE: Liste der Aufrufe an der Ausführungszeile und Sprung in
/// den gewählten.</summary>
/// <remarks>
/// Welche Aufrufe die Anweisung am Ausführungspunkt hat, rechnet der Server (atlas.server.stepTargets); die Zeilen
/// baut Atlas.IDE.Debugger.Debug.Internals.StepInto, die Liste zeichnet Atlas.IDE.Debugger.Debug.Hosting.StepIntoView.
/// Hier bleiben Anfrage, Tasten und der Sprung:
/// - Strg+Alt+F7 (debug.stepIntoTarget.key), Kontextmenü und Befehlspalette,
///   nur im angehaltenen Zustand; sonst geht die Taste an die IDE.
/// - Ausführungspunkt aus dem angehaltenen Thread (CurrentFile/CurrentLine).
///   Der Text der Datei geht vorher an den Server.
/// - Virtuelle Aufrufe: Laufzeittyp über eine Auswertung (Empfänger.ClassName),
///   nur wenn der Empfänger dabei nichts aufruft.
/// - Ausgegraut: ohne Quelltext und Bibliothekscode unter $(BDS)\source, solange
///   das aktive Projekt ohne Debug-DCUs (DCC_DebugDCUs) übersetzt.
/// - Höchstens ein Aufruf: wie F7 (ormStmtStepInto), ohne Liste.
/// - Sprung: vorübergehender Haltepunkt auf das begin der gewählten Routine und
///   einer auf die Folgeanweisung, dann Weiter (ormRun). Beim nächsten Halt
///   entfernt Atlas beide, gleich wer gegriffen hat; hält das Programm an der
///   Folgeanweisung, meldet Atlas „nicht aufgerufen“. Steht dort schon ein
///   Haltepunkt des Benutzers, legt Atlas keinen zweiten an. Vorhandene
///   Haltepunkte bleiben aktiv und können vorher greifen.
/// - Esc, jede andere Taste oder ein Klick daneben schließt die Liste.
/// Gesichert über TAtlasFeature.Debugger (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StepInto;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.IDE.Debugger.Debug.Hosting.Pace,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Contract.StepInto,
  Atlas.IDE.Debugger.Debug.Hosting.StepIntoView,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.ToolsApi.Editor.CaretPopup,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasStepIntoSessionFunc = reference to function: TLspSession;

  TAtlasIdeStepInto = class;

  /// <summary>Laufender Teil zu TAtlasIdeStepInto; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeStepIntoWorker = class
  private
    FOwner: TAtlasIdeStepInto;
  private const
    /// <summary>Die Namensauflösung je Aufruf braucht etwas länger als eine einfache Anfrage.</summary>
    cTimeoutMs = 10000;
    /// <summary>Zeitlimit je Auswertung des Laufzeittyps.</summary>
    cEvaluateMs = 1500;
    cTickMs = 100;
  private
    FSession: TAtlasStepIntoSessionFunc;
    FMessage: TAtlasMessageSink;
    FHooks: TAtlasIdeCaretPopupHooks;
    FWindow: TAtlasStepIntoWindow;
    FPace: TAtlasIdeDebugPace;
    // Offene Liste: Datei des Ausführungspunkts, Antwort und Zeilen.
    FFileName: string;
    FAnswer: TAtlasStepAnswer;
    FRows: TArray<TAtlasStepRow>;
    // Laufender Sprung.
    FJump: TAtlasStepJump;
    /// <summary>Vorübergehende Haltepunkte auf Ziel und Folgeanweisung.</summary>
    FBreaks: TArray<IOTABreakpoint>;
    /// <summary>Taste im Editor bei offener Liste: Listentasten bedienen die Liste.</summary>
    procedure KeyDown(AKey: Word; var AHandled: Boolean);
    /// <summary>Befehl: Aufrufe der Ausführungszeile erfragen und anbieten; True, der Befehl ist behandelt.</summary>
    function Execute: Boolean;
    /// <summary>Aufrufe der Zeile ALine von FFileName (Text AText) beim Server erfragen; False mit Meldung.</summary>
    function Query(ALine: Integer; const AText: string): Boolean;
    /// <summary>Zeilen bilden; bei höchstens einem Ziel wie F7, sonst die Liste zeigen.</summary>
    procedure Offer;
    /// <summary>Zeigt die Liste der Aufrufe an der Schreibmarke.</summary>
    procedure ShowWindow;
    /// <summary>Takt während des Sprungs: Programm beendet, dann aufräumen; nach dem Lauf den Halt prüfen.</summary>
    procedure Step;
    /// <summary>Halt nach dem Sprung: Ziel erreicht, Folgeanweisung oder anderswo.</summary>
    procedure Arrived(const AProcess: IOTAProcess);
    /// <summary>Zeile AIndex gewählt: Sprung starten.</summary>
    procedure Accept(AIndex: Integer);
    /// <summary>Startet den Sprung zu ARow: vorübergehende Haltepunkte auf Ziel und Folgeanweisung, dann
    /// weiterlaufen.</summary>
    procedure Launch(const ARow: TAtlasStepRow);
    /// <summary>Springt wie F7 hinein.</summary>
    procedure StepInto;
    /// <summary>Schließt die Liste.</summary>
    procedure Close;
    /// <summary>Beendet den Sprung und entfernt die vorübergehenden Haltepunkte.</summary>
    procedure Finish;
    /// <summary>Entfernt die vorübergehenden Haltepunkte.</summary>
    procedure RemoveBreakpoints;
  public
    /// <summary>Legt den Teil an; ASession liefert die Sitzung, AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    constructor Create(AOwner: TAtlasIdeStepInto; const ASession: TAtlasStepIntoSessionFunc;
      const AMessage: TProc<string>);
    destructor Destroy; override;
  end;

  TAtlasIdeStepInto = class
  private
    FDebug: TAtlasDebugContext;
    FInstance: TAtlasIdeStepIntoWorker;
    /// <summary>Darf in AFileName ein Haltepunkt stehen? Dateien der Bibliothek nur mit Debug-DCUs.</summary>
    function CanBreak(const AFileName: string): Boolean;
    /// <summary>Wertet AExpression mit Aufrufen aus.</summary>
    class function Evaluate(const AExpression: string; out AValue: string): Boolean; static;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>ASession liefert die laufende Sitzung (nil ohne), AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    procedure Install(const ASession: TAtlasStepIntoSessionFunc; const AMessage: TProc<string>);
    /// <summary>Gibt den Teil frei.</summary>
    procedure Uninstall;
    /// <summary>debug.stepIntoTarget an und Atlas an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Hält das Programm gerade an?</summary>
    class function Stopped: Boolean; static;
    /// <summary>Befehl Atlas.StepIntoTarget (Palette, Kontextmenü): ohne angehaltenes Programm eine Meldung.</summary>
    procedure Run;
    /// <summary>Für die Taste: False, wenn das Programm nicht angehalten ist (die Taste geht dann an die IDE).
    /// </summary>
    function TryRun: Boolean;
    /// <summary>Schließt die Liste, falls offen.</summary>
    procedure Dismiss;
  end;

implementation

uses
  System.Math,
  System.JSON,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.Vcl.Popup.Window,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.ToolsApi.Editor.Caret,
  Atlas.ToolsApi.Debugger.Services;

/// <summary>Taste AKey in der offenen Liste ausführen; False, wenn die Liste sie nicht kennt.</summary>
function ListKey(ADebug: TAtlasDebugContext; AWindow: TAtlasStepIntoWindow; AKey: Word): Boolean;
var
  mDigit: Integer;
begin
  Result := True;
  case ADebug.RunLogic.StepInto.KeyOf(AKey, mDigit) of
    TAtlasStepKey.Accept:
      AWindow.Accept;
    TAtlasStepKey.Cancel:
      AWindow.Cancel;
    TAtlasStepKey.Up:
      AWindow.MoveRow(-1);
    TAtlasStepKey.Down:
      AWindow.MoveRow(1);
    // Nicht wählbare Ziffer: Liste bleibt offen, die Taste geht nicht in den Editor.
    TAtlasStepKey.Digit:
      AWindow.AcceptDigit(mDigit);
  else
    Result := False;
  end;
end;

{ TAtlasIdeStepIntoWorker }

constructor TAtlasIdeStepIntoWorker.Create(AOwner: TAtlasIdeStepInto; const ASession: TAtlasStepIntoSessionFunc;
  const AMessage: TProc<string>);
begin
  FOwner := AOwner;
  inherited Create;
  FSession := ASession;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FJump.FollowLine := -1;
  FHooks := TAtlasIdeCaretPopupHooks.Create(TAtlasFeature.Debugger, KeyDown, Close, nil);
  FPace := TAtlasIdeDebugPace.Create(cTickMs, Step);
end;

destructor TAtlasIdeStepIntoWorker.Destroy;
begin
  FreeAndNil(FHooks);
  FreeAndNil(FPace);
  // Beim Entladen mitten im Sprung: keine Haltepunkte zurücklassen.
  RemoveBreakpoints;
  FreeAndNil(FWindow);
  FRows := nil;
  FAnswer := Default(TAtlasStepAnswer);
  inherited;
end;

procedure TAtlasIdeStepIntoWorker.KeyDown(AKey: Word; var AHandled: Boolean);
begin
  if (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and ListKey(FOwner.FDebug, FWindow, AKey) then
  begin
    AHandled := True;
  end
  else
  begin
    // Jede andere Taste schließt ohne Sprung und geht an den Editor.
    Close;
  end;
end;

function TAtlasIdeStepIntoWorker.Execute: Boolean;
var
  mProcess: IOTAProcess;
  mLine: Integer;
  mText: string;
begin
  Result := True;
  Close;
  if FJump.Running then
  begin
    Exit;
  end;
  // Zählt die Halte; daran erkennt Arrived einen Lauf, der kürzer als der Takt war.
  FOwner.FDebug.Session.Start;
  mProcess := TAtlasIdeBreakpoints.StoppedProcess;
  if mProcess = nil then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepIntoTargetNotStopped));
  end
  else if not TAtlasIdeBreakpoints.Position(mProcess.CurrentThread, FFileName, mLine) or
    not TAtlasIdeFiles.SourceText(FFileName, mText) then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepIntoTargetNoSourceAt));
  end
  else if Query(mLine, mText) then
  begin
    Offer;
  end;
end;

function TAtlasIdeStepIntoWorker.Query(ALine: Integer; const AText: string): Boolean;
var
  mSession: TLspSession;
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
  try
    mSession.Sync(FFileName, AText);
    mAnswer := mSession.RunCommand(cAtlasStepIntoCommand,
      FOwner.FDebug.RunLogic.StepInto.Arguments(TLspSession.PathToUri(FFileName), ALine), cTimeoutMs);
    try
      if not FOwner.FDebug.RunLogic.StepInto.ReadAnswer(mAnswer, FAnswer) then
      begin
        FAnswer := Default(TAtlasStepAnswer);
      end;
    finally
      mAnswer.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepIntoTargetFailed, [E.Message]));
    end;
  end;
end;

procedure TAtlasIdeStepIntoWorker.Offer;
begin
  FRows := FOwner.FDebug.RunLogic.StepInto.Rows(FAnswer,
    function(const AExpression: string; out AValue: string): Boolean
    begin
      Result := TAtlasIdeStepInto.Evaluate(AExpression, AValue);
    end,
    function(const AFileName: string): Boolean
    begin
      Result := FOwner.CanBreak(AFileName);
    end);
  // Höchstens ein Aufruf: wie F7.
  case FOwner.FDebug.RunLogic.StepInto.Offer(FRows) of
    TAtlasStepOffer.StepInto:
      StepInto;
    TAtlasStepOffer.Nothing:
      begin
        FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepIntoTargetNothing));
        StepInto;
      end;
  else
    ShowWindow;
  end;
end;

procedure TAtlasIdeStepIntoWorker.ShowWindow;
var
  mPoint: TPoint;
begin
  if FWindow = nil then
  begin
    FWindow := TAtlasStepIntoWindow.Create(FOwner.FDebug, nil);
    FHooks.Popup := FWindow;
    FWindow.OnAccept :=
      procedure(AIndex: Integer)
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger,
          procedure
          begin
            if FOwner.FInstance <> nil then
            begin
              FOwner.FInstance.Accept(AIndex);
            end;
          end);
      end;
    FWindow.OnCancel :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger,
          procedure
          begin
            if FOwner.FInstance <> nil then
            begin
              FOwner.FInstance.Close;
            end;
          end);
      end;
  end;
  mPoint := TAtlasIdeCaret.BelowLine;
  FWindow.Colors := TAtlasIdeStyle.Colors;
  FWindow.SetScaling(TAtlasAreaMonitor.PPIAt(mPoint), 1, '', 10);
  FWindow.ShowFor(FRows, mPoint);
end;

procedure TAtlasIdeStepIntoWorker.Step;
var
  mServices: IOTADebuggerServices;
  mProcess: IOTAProcess;
begin
  if not FJump.Running then
  begin
    FPace.Timer.Enabled := False;
    Exit;
  end;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices = nil) or (mServices.ProcessCount = 0) then
  begin
    // Programm beendet: nur aufräumen.
    Finish;
    Exit;
  end;
  mProcess := mServices.CurrentProcess;
  if mProcess = nil then
  begin
    Exit;
  end;
  if not (mProcess.ProcessState in [psStopped, psFault, psException]) then
  begin
    FJump.SeenRunning := True;
  end
  else
  begin
    Arrived(mProcess);
  end;
end;

procedure TAtlasIdeStepIntoWorker.Arrived(const AProcess: IOTAProcess);
var
  mFileName: string;
  mLine: Integer;
  mArrival: TAtlasStepArrival;
begin
  TAtlasIdeBreakpoints.Position(AProcess.CurrentThread, mFileName, mLine);
  FJump.Stop := FOwner.FDebug.Session.StopCount;
  mArrival := FOwner.FDebug.RunLogic.StepInto.Arrival(FJump, mFileName, mLine, FFileName,
    AProcess.ProcessState = psStopped);
  // Noch am Start und nie gelaufen: Run ist noch nicht angekommen.
  if mArrival = TAtlasStepArrival.NotYet then
  begin
    Exit;
  end;
  Finish;
  if mArrival = TAtlasStepArrival.NotCalled then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepIntoTargetNotCalled, [FJump.Caption,
      FJump.FollowLine + 1]));
  end
  else if mArrival = TAtlasStepArrival.Elsewhere then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepIntoTargetElsewhere,
      [ExtractFileName(mFileName), mLine + 1]));
  end;
end;

procedure TAtlasIdeStepIntoWorker.Accept(AIndex: Integer);
begin
  if not FOwner.FDebug.RunLogic.StepInto.CanAccept(FRows, AIndex) then
  begin
    Close;
    Exit;
  end;
  Close;
  Launch(FRows[AIndex]);
end;

procedure TAtlasIdeStepIntoWorker.Launch(const ARow: TAtlasStepRow);
var
  mProcess: IOTAProcess;
begin
  mProcess := TAtlasIdeBreakpoints.StoppedProcess;
  if mProcess = nil then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepIntoTargetNotStopped));
    Exit;
  end;
  TAtlasIdeBreakpoints.Position(mProcess.CurrentThread, FJump.StartFile, FJump.StartLine);
  FJump.Target := ARow.Target;
  FJump.Caption := ARow.Caption;
  FJump.FollowLine := FAnswer.FollowLine;
  FBreaks := [TAtlasIdeBreakpoints.Add(FJump.Target.FileName, FJump.Target.Line)];
  // Hält das Programm zuerst an der Folgeanweisung, ist der Aufruf nicht erfolgt.
  if FOwner.FDebug.RunLogic.StepInto.NeedsFollowBreak(FJump, FFileName) then
  begin
    FBreaks := FBreaks + [TAtlasIdeBreakpoints.Add(FFileName, FJump.FollowLine)];
  end;
  FJump.Running := True;
  FJump.SeenRunning := False;
  FJump.StartStop := FOwner.FDebug.Session.StopCount;
  FJump.Stop := FJump.StartStop;
  FPace.Timer.Enabled := True;
  mProcess.Run(ormRun);
end;

procedure TAtlasIdeStepIntoWorker.StepInto;
var
  mProcess: IOTAProcess;
begin
  mProcess := TAtlasIdeBreakpoints.StoppedProcess;
  if mProcess <> nil then
  begin
    mProcess.Run(ormStmtStepInto);
  end;
end;

procedure TAtlasIdeStepIntoWorker.Close;
begin
  if (FWindow <> nil) and FWindow.IsShown then
  begin
    FWindow.Dismiss;
  end;
end;

procedure TAtlasIdeStepIntoWorker.Finish;
begin
  FPace.Timer.Enabled := False;
  FJump.Running := False;
  RemoveBreakpoints;
end;

procedure TAtlasIdeStepIntoWorker.RemoveBreakpoints;
begin
  TAtlasIdeBreakpoints.RemoveAll(FBreaks);
end;

{ TAtlasIdeStepInto }

constructor TAtlasIdeStepInto.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeStepInto.CanBreak(const AFileName: string): Boolean;
var
  mServices: IOTAServices;
  mModules: IOTAModuleServices;
  mProject: IOTAProject;
  mRoot, mValue: string;
begin
  Result := True;
  if not Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Exit;
  end;
  mRoot := mServices.GetRootDirectory;
  if not FDebug.RunLogic.StepInto.IsLibraryFile(AFileName, mRoot) then
  begin
    Exit;
  end;
  // RTL, VCL und FMX: Haltepunkte greifen nur mit Debug-DCUs.
  Result := False;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mProject := mModules.GetActiveProject;
  if mProject = nil then
  begin
    Exit;
  end;
  mValue := FDebug.Host.ConfigurationValue(mProject, mProject.CurrentConfiguration,
    mProject.CurrentPlatform, 'DCC_DebugDCUs');
  Result := FDebug.RunLogic.StepInto.DebugDcus(mValue);
end;

class function TAtlasIdeStepInto.Evaluate(const AExpression: string; out AValue: string): Boolean;
begin
  // ClassName ist eine Klassenfunktion: Aufrufe erlauben. Der Empfänger selbst ruft nichts auf (receiverSimple).
  Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, TAtlasVisualizerEvaluation.Calls,
    TAtlasIdeStepIntoWorker.cEvaluateMs, AValue);
end;

procedure TAtlasIdeStepInto.Install(const ASession: TAtlasStepIntoSessionFunc; const AMessage: TProc<string>);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeStepIntoWorker.Create(Self, ASession, AMessage);
  end;
end;

procedure TAtlasIdeStepInto.Uninstall;
begin
  FreeAndNil(FInstance);
end;

class function TAtlasIdeStepInto.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and mSettings.DebugStepIntoTarget;
end;

class function TAtlasIdeStepInto.Stopped: Boolean;
begin
  Result := TAtlasIdeBreakpoints.StoppedProcess <> nil;
end;

procedure TAtlasIdeStepInto.Run;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  if not Enabled then
  begin
    FInstance.FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepIntoTargetOff));
    Exit;
  end;
  if not Stopped then
  begin
    FInstance.FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepIntoTargetNotStopped));
    Exit;
  end;
  FInstance.Execute;
end;

function TAtlasIdeStepInto.TryRun: Boolean;
begin
  Result := (FInstance <> nil) and Enabled and Stopped;
  if Result then
  begin
    FInstance.Execute;
  end;
end;

procedure TAtlasIdeStepInto.Dismiss;
begin
  if FInstance <> nil then
  begin
    FInstance.Close;
  end;
end;

end.
