/// <summary>Anhalten bei Datenzugriff in der IDE: Stellen beim Server erfragen, Halte setzen, beim Treffer entscheiden
/// und Leiste zeigen.</summary>
/// <remarks>
/// Anhalten bei Datenzugriff (#870) im Debugger der IDE. Wo das Projekt auf
/// Datenbanken und HTTP zugreift, rechnet der Server
/// (atlas.server.dataAccessSites); Klassen, Ausdrücke und Entscheidung liegen in
/// Atlas.IDE.Debugger.Debug.Internals.DataBreak(Watch), Dialog und Leiste in
/// Atlas.IDE.Debugger.Debug.Hosting.DataBreakView. Hier bleiben:
/// - Eintrag „Anhalten bei Datenzugriff …“ im Menü Start (RunMenu) und der
///   Befehl Atlas.BreakOnDataAccess; sichtbar nach debug.dataBreaks. Geht vor
///   dem Start und während des Laufs; ein zweiter Aufruf während der
///   Beobachtung beendet sie.
/// - Je Haltestelle (Startzeile der Anweisung) ein vorübergehender Haltepunkt
///   in der Gruppe Atlas.Datenzugriff; Haltepunkte des Benutzers bleiben, wie
///   sie sind.
/// - Hält das Programm an einer Haltestelle, wertet Atlas SQL-Text bzw.
///   Methode und URL aus: passt das Muster nicht, läuft das Programm still
///   weiter; „Nur protokollieren“ schreibt eine Zeile in die Meldungen und läuft
///   weiter; sonst bleibt es stehen, und die Leiste bietet „Weiter beobachten“,
///   „Nur protokollieren“ und „Beenden“. Hält es woanders, tut Atlas nichts.
///   Endete dort ein Schritt (TAtlasIdeDebugTrace) oder steht dort ein eigener
///   Haltepunkt des Benutzers, bleibt es auch ohne Treffer stehen (#4571).
/// - Programmende oder ausgeschaltete Einstellung: Haltepunkte entfernen.
/// - Die Wahl im Dialog gilt bis zum Neustart der IDE.
/// Gesichert über TAtlasFeature.Debugger (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.DataBreak;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Menus,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Contract.DataBreak,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreakView,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasDataBreakSessionFunc = reference to function: TLspSession;

  TAtlasIdeDataBreak = class;

  /// <summary>Laufender Teil zu TAtlasIdeDataBreak; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDataBreakWorker = class
  private
    FOwner: TAtlasIdeDataBreak;
  private const
    /// <summary>Der Server liest dafür alle Units des Projekts.</summary>
    cTimeoutMs = 30000;
    cEvaluateMs = 1500;
    cTickMs = 100;
  private
    FSession: TAtlasDataBreakSessionFunc;
    FMessage: TAtlasMessageSink;
    FTimer: TTimer;
    FMenuItem: TMenuItem;
    FBar: TAtlasDataBreakBar;
    FChoice: TAtlasDataChoice;
    FClasses: TArray<TAtlasDataClass>;
    FAnswer: TAtlasDataAnswer;
    FLocations: TArray<TAtlasDataLocation>;
    FBreaks: TArray<IOTABreakpoint>;
    FWatch: IAtlasDataWatch;
    /// <summary>Lief während der Beobachtung schon ein Programm? Dann beendet sein Ende die Beobachtung.</summary>
    FSeenProcess: Boolean;
    /// <summary>Menüeintrag „Anhalten bei Datenzugriff …“.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Zeitgeber: nächster Schritt der Beobachtung.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Startet die Beobachtung nach dem Dialog; ein zweiter Aufruf beendet sie.</summary>
    procedure Execute;
    /// <summary>Klassen aus der Einstellung und Server fragen; False mit Meldung.</summary>
    function Query: Boolean;
    /// <summary>Text zur Wahl AChoice: Zahl der Aufrufe und der Haltestellen.</summary>
    function CountText(const AChoice: TAtlasDataChoice): string;
    /// <summary>Setzt Halte auf die Stellen der Wahl; ohne Stellen nur eine Meldung.</summary>
    procedure Arm;
    /// <summary>Folgt dem Prozess: wertet Halte aus, schließt die Leiste beim Weiterlaufen und räumt nach dem Ende
    /// auf.</summary>
    procedure Step;
    /// <summary>Halt im Prozess AProcess: prüft, ob er an einer der Stellen steht, und entscheidet dann.</summary>
    procedure StepStopped(const AProcess: IOTAProcess);
    /// <summary>Halt an der Stelle ALocation (AFileName, Zeile ALine): anhalten mit Leiste, protokollieren oder
    /// weiterlaufen.</summary>
    procedure Stopped(const AProcess: IOTAProcess; const AFileName: string; ALine, ALocation: Integer);
    /// <summary>Ohne Treffer an AFileName, Zeile ALine: weiterlaufen lassen, bei AMayResume = False stehen lassen.
    /// </summary>
    procedure Pass(const AProcess: IOTAProcess; const AFileName: string; ALine: Integer; AMayResume: Boolean);
    /// <summary>Merkt das Weiterlaufen von AFileName, Zeile ALine, und lässt AProcess laufen.</summary>
    procedure Resume(const AProcess: IOTAProcess; const AFileName: string; ALine: Integer);
    /// <summary>Zeigt die Leiste mit Ort APlace und Einzelheit ADetail.</summary>
    procedure ShowBar(const APlace, ADetail: string);
    /// <summary>Führt die Wahl AAction der Leiste aus.</summary>
    procedure BarAction(AAction: TAtlasDataBreakAction);
    /// <summary>Weiter beobachten: Leiste zu und Prozess weiterlaufen lassen.</summary>
    procedure KeepWatching;
    /// <summary>Ab jetzt nur protokollieren und weiterlaufen.</summary>
    procedure LogOnly;
    /// <summary>Beendet die Beobachtung und entfernt die Halte.</summary>
    procedure Finish;
    /// <summary>Schließt die Leiste.</summary>
    procedure HideBar;
    /// <summary>Zeigt den Menüeintrag nur, wenn die Funktion an ist.</summary>
    procedure UpdateMenu;
  public
    /// <summary>Legt die Funktion mit der Sitzungsquelle ASession und der Meldungsausgabe AMessage an.</summary>
    constructor Create(AOwner: TAtlasIdeDataBreak; const ASession: TAtlasDataBreakSessionFunc;
      const AMessage: TProc<string>);
    destructor Destroy; override;
  end;

  TAtlasIdeDataBreak = class
  private
    FDebug: TAtlasDebugContext;
    FInstance: TAtlasIdeDataBreakWorker;
    /// <summary>Meldet der Beobachtung die Schritte des Benutzers, bis Finish.</summary>
    procedure WatchSteps;
    /// <summary>Wertet AExpression mit Aufrufen und Zeitgrenze aus; False ohne Wert.</summary>
    class function Evaluate(const AExpression: string; out AValue: string): Boolean; static;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>ASession liefert die laufende Sitzung (nil ohne), AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    procedure Install(const ASession: TAtlasDataBreakSessionFunc; const AMessage: TProc<string>);
    /// <summary>Gibt die Instanz frei.</summary>
    procedure Uninstall;
    /// <summary>debug.dataBreaks an und Atlas an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl Atlas.BreakOnDataAccess (Menü Start, Palette); während der Beobachtung beendet er sie.
    /// </summary>
    procedure Run;
    /// <summary>Sichtbarkeit des Menüeintrags nach geänderten Einstellungen.</summary>
    procedure ApplySettings;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Plugin.Lsp.Client,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreakTexts,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopBar,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Caret,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.Trace,
  Atlas.IDE.Debugger.Debug.Hosting.RunMenu;

const
  cMenuItemName = 'AtlasBreakOnDataAccessItem';
  cBreakpointGroup = 'Atlas.Datenzugriff';
  /// <summary>Name des Empfängers für die Schritte des Benutzers.</summary>
  cStepHandler = 'AtlasDataBreak';

{ TAtlasIdeDataBreakWorker }

constructor TAtlasIdeDataBreakWorker.Create(AOwner: TAtlasIdeDataBreak; const ASession: TAtlasDataBreakSessionFunc;
  const AMessage: TProc<string>);
begin
  FOwner := AOwner;
  inherited Create;
  FSession := ASession;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FChoice := TAtlasDataChoice.Defaults;
  FWatch := FOwner.FDebug.BreakpointLogic.DataBreak.NewWatch();
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FMenuItem := TAtlasIdeRunMenu.AddItem(cMenuItemName,
    TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DataBreakCommand), MenuClick);
  UpdateMenu;
end;

destructor TAtlasIdeDataBreakWorker.Destroy;
begin
  FreeAndNil(FTimer);
  FOwner.FDebug.Trace.RemoveHandler(cStepHandler);
  // Beim Entladen mitten in der Beobachtung: keine Haltepunkte zurücklassen.
  TAtlasIdeBreakpoints.RemoveAll(FBreaks);
  FreeAndNil(FBar);
  FreeAndNil(FMenuItem);
  FLocations := nil;
  FClasses := nil;
  FAnswer := Default(TAtlasDataAnswer);
  inherited;
end;

procedure TAtlasIdeDataBreakWorker.MenuClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Run);
end;

procedure TAtlasIdeDataBreakWorker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, Step);
end;

procedure TAtlasIdeDataBreakWorker.Execute;
var
  mChoice: TAtlasDataChoice;
begin
  HideBar;
  // Zweiter Aufruf: Beobachtung beenden.
  if FWatch.Active then
  begin
    Finish;
    FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakCancelled));
    Exit;
  end;
  if not Query then
  begin
    Exit;
  end;
  mChoice := FChoice;
  if not TAtlasDataBreakDialog.Execute(mChoice,
    FOwner.FDebug.BreakpointLogic.DataBreak.CountOf(FAnswer.Sites, TAtlasDataKind.Sql),
    FOwner.FDebug.BreakpointLogic.DataBreak.CountOf(FAnswer.Sites, TAtlasDataKind.Http),
    function(const AChoice: TAtlasDataChoice): string
    begin
      Result := CountText(AChoice);
    end) then
  begin
    Exit;
  end;
  FChoice := mChoice;
  if FAnswer.Unresolved > 0 then
  begin
    FMessage.Say(TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakUnresolved, [FAnswer.Unresolved]));
  end;
  Arm;
end;

function TAtlasIdeDataBreakWorker.Query: Boolean;
var
  mSession: TLspSession;
  mSkipped: TArray<string>;
  mAnswer: TJSONValue;
begin
  Result := False;
  FClasses := FOwner.FDebug.BreakpointLogic.DataBreak.ClassesOf(TAtlasDebuggerSettings.Current.DebugDataBreaksClasses,
    mSkipped);
  if Length(mSkipped) > 0 then
  begin
    FMessage.Say(TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakSkipped, [string.Join(', ', mSkipped)]));
  end;
  if Length(FClasses) = 0 then
  begin
    FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakNoClasses));
    Exit;
  end;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakNoServer));
    Exit;
  end;
  try
    mAnswer := mSession.RunCommand(cAtlasDataBreakCommand,
      FOwner.FDebug.BreakpointLogic.DataBreak.Arguments(TLspSession.PathToUri(TAtlasIdeFiles.ActiveProjectFile),
        FClasses),
        cTimeoutMs);
    try
      if not FOwner.FDebug.BreakpointLogic.DataBreak.ReadAnswer(mAnswer, FAnswer) then
      begin
        FAnswer := Default(TAtlasDataAnswer);
      end;
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
    begin
      FMessage.Say(TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakFailed, [E.Message]));
      Exit;
    end;
  end;
  Result := Length(FAnswer.Sites) > 0;
  if not Result then
  begin
    FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakNoSites));
  end;
end;

function TAtlasIdeDataBreakWorker.CountText(const AChoice: TAtlasDataChoice): string;
var
  mCount: Integer;
  mKind: TAtlasDataKind;
begin
  mCount := 0;
  for mKind in AChoice.Kinds do
  begin
    Inc(mCount, FOwner.FDebug.BreakpointLogic.DataBreak.CountOf(FAnswer.Sites, mKind));
  end;
  Result := TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakCount,
    [mCount, Length(FOwner.FDebug.BreakpointLogic.DataBreak.Locations(FAnswer.Sites, AChoice.Kinds))]);
end;

procedure TAtlasIdeDataBreakWorker.Arm;
var
  mLocation: TAtlasDataLocation;
  mBreakpoint: IOTABreakpoint;
  mProcess: IOTAProcess;
  mFileName: string;
  mLine: Integer;
begin
  FLocations := FOwner.FDebug.BreakpointLogic.DataBreak.Locations(FAnswer.Sites, FChoice.Kinds);
  if Length(FLocations) = 0 then
  begin
    FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakNoSites));
    Exit;
  end;
  if Length(FLocations) > cAtlasDataBreakManyBreakpoints then
  begin
    FMessage.Say(TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakMany, [Length(FLocations)]));
  end;
  TAtlasIdeBreakpoints.RemoveAll(FBreaks);
  for mLocation in FLocations do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Add(mLocation.FileName, mLocation.Line, cBreakpointGroup);
    if mBreakpoint <> nil then
    begin
      FBreaks := FBreaks + [mBreakpoint];
    end;
  end;
  // Steht das Programm schon, zählt die Stelle erst nach dem Weiterlaufen; Atlas lässt es nicht selbst laufen.
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  FSeenProcess := mProcess <> nil;
  mFileName := '';
  mLine := -1;
  if TAtlasIdeBreakpoints.IsStopped(mProcess) then
  begin
    TAtlasIdeBreakpoints.Position(mProcess.CurrentThread, mFileName, mLine);
    FWatch.Start(mFileName, mLine);
    FMessage.Say(TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakWatchingStopped, [Length(FBreaks)]));
  end
  else
  begin
    FWatch.Start('', -1);
    FMessage.Say(TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakWatching, [Length(FBreaks)]));
  end;
  FOwner.WatchSteps;
  FTimer.Enabled := True;
end;

{ TAtlasIdeDataBreak }

constructor TAtlasIdeDataBreak.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDataBreak.WatchSteps;
begin
  FDebug.Trace.AddStepHandler(cStepHandler, [TAtlasTraceKind.TraceInto, TAtlasTraceKind.TraceToSource,
    TAtlasTraceKind.StepOver, TAtlasTraceKind.RunUntilReturn],
    procedure(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin)
    begin
      if FInstance <> nil then
      begin
        FInstance.FWatch.Stepped(TAtlasTicks.Now);
      end;
    end);
end;

{ TAtlasIdeDataBreakWorker }

procedure TAtlasIdeDataBreakWorker.Step;
var
  mProcess: IOTAProcess;
begin
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  if mProcess = nil then
  begin
    // Vor dem Start warten; nach dem Ende aufräumen.
    if FSeenProcess then
    begin
      HideBar;
      Finish;
      FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakEnded));
    end;
    Exit;
  end;
  FSeenProcess := True;
  if TAtlasIdeBreakpoints.IsStopped(mProcess) then
  begin
    StepStopped(mProcess);
  end
  else
  begin
    // Leiste zu, sobald das Programm wieder läuft.
    FWatch.Running;
    HideBar;
  end;
end;

procedure TAtlasIdeDataBreakWorker.StepStopped(const AProcess: IOTAProcess);
var
  mFileName: string;
  mLine, mFound: Integer;
begin
  if not TAtlasIdeBreakpoints.Position(AProcess.CurrentThread, mFileName, mLine) then
  begin
    // Halt ohne Quelltext: Auch dort endet ein Schritt.
    mFileName := '';
    mLine := -1;
  end;
  if not FWatch.StoppedAnew(mFileName, mLine, TAtlasTicks.Now) then
  begin
    Exit;
  end;
  mFound := FOwner.FDebug.BreakpointLogic.DataBreak.LocationAt(FLocations, mFileName, mLine);
  if mFound < 0 then
  begin
    // Haltepunkt des Benutzers, Pause, Schritt: stehen lassen.
    FWatch.Held(mFileName, mLine);
    Exit;
  end;
  Stopped(AProcess, mFileName, mLine, mFound);
end;

procedure TAtlasIdeDataBreakWorker.Stopped(const AProcess: IOTAProcess; const AFileName: string; ALine,
  ALocation: Integer);
var
  mVerdict: TAtlasDataVerdict;
  mNotEvaluated: string;
  mMayResume: Boolean;
begin
  mMayResume := FWatch.MayResume(TAtlasIdeBreakpoints.ForeignAt(AFileName, ALine, cBreakpointGroup));
  mVerdict := FOwner.FDebug.BreakpointLogic.DataBreak.Judge(FChoice, FAnswer.Sites, FClasses, FLocations[ALocation],
    function(const AExpression: string; out AValue: string): Boolean
    begin
      Result := TAtlasIdeDataBreak.Evaluate(AExpression, AValue);
    end);
  mNotEvaluated := TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakNotEvaluated);
  case mVerdict.Outcome of
    TAtlasDataOutcome.Continue:
      Pass(AProcess, AFileName, ALine, mMayResume);
    TAtlasDataOutcome.Log:
      begin
        FMessage.Say(FOwner.FDebug.BreakpointLogic.DataBreak.LogLine(FAnswer.Sites[mVerdict.Site], mVerdict.Values,
          mNotEvaluated));
        Pass(AProcess, AFileName, ALine, mMayResume);
      end;
  else
    FWatch.Held(AFileName, ALine);
    FMessage.Say(TAtlasDataBreakStrings.Fmt(TAtlasDataBreakTextId.DataBreakStopped,
      [FOwner.FDebug.BreakpointLogic.DataBreak.LogLine(FAnswer.Sites[mVerdict.Site], mVerdict.Values, mNotEvaluated)]));
    ShowBar(FOwner.FDebug.BreakpointLogic.DataBreak.Place(FAnswer.Sites[mVerdict.Site]),
      FOwner.FDebug.BreakpointLogic.DataBreak.Detail(FAnswer.Sites[mVerdict.Site], mVerdict.Values, mNotEvaluated));
  end;
end;

procedure TAtlasIdeDataBreakWorker.Pass(const AProcess: IOTAProcess; const AFileName: string; ALine: Integer;
  AMayResume: Boolean);
begin
  if AMayResume then
  begin
    Resume(AProcess, AFileName, ALine);
  end
  else
  begin
    FWatch.Held(AFileName, ALine);
  end;
end;

procedure TAtlasIdeDataBreakWorker.Resume(const AProcess: IOTAProcess; const AFileName: string; ALine: Integer);
begin
  FWatch.Resumed(AFileName, ALine, TAtlasTicks.Now);
  AProcess.Run(ormRun);
end;

procedure TAtlasIdeDataBreakWorker.ShowBar(const APlace, ADetail: string);
var
  mPoint: TPoint;
begin
  if FBar = nil then
  begin
    FBar := TAtlasDataBreakBar.Create(nil);
    FBar.OnAction :=
      procedure(AAction: TAtlasDataBreakAction)
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger,
          procedure
          begin
            if FOwner.FInstance <> nil then
            begin
              FOwner.FInstance.BarAction(AAction);
            end;
          end);
      end;
  end;
  // Unter der Zeile mit der Schreibmarke: Die IDE setzt sie beim Halt auf den Ausführungspunkt.
  mPoint := TAtlasIdeCaret.BelowLine;
  FBar.Colors := TAtlasIdeStyle.Colors;
  FBar.SetScaling(TAtlasAreaMonitor.PPIAt(mPoint), 1, '', 10);
  FBar.ShowFor(APlace, ADetail, mPoint);
end;

procedure TAtlasIdeDataBreakWorker.BarAction(AAction: TAtlasDataBreakAction);
begin
  case AAction of
    TAtlasDataBreakAction.KeepWatching:
      KeepWatching;
    TAtlasDataBreakAction.LogOnly:
      LogOnly;
  else
    Finish;
    FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakCancelled));
  end;
end;

procedure TAtlasIdeDataBreakWorker.KeepWatching;
var
  mProcess: IOTAProcess;
begin
  HideBar;
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  if mProcess = nil then
  begin
    Exit;
  end;
  if TAtlasIdeBreakpoints.IsStopped(mProcess) then
  begin
    Resume(mProcess, FWatch.LastFile, FWatch.LastLine);
  end;
end;

procedure TAtlasIdeDataBreakWorker.LogOnly;
begin
  FChoice.Mode := TAtlasDataMode.Log;
  FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakLogging));
  KeepWatching;
end;

procedure TAtlasIdeDataBreakWorker.Finish;
begin
  FTimer.Enabled := False;
  FOwner.FDebug.Trace.RemoveHandler(cStepHandler);
  FWatch := FOwner.FDebug.BreakpointLogic.DataBreak.NewWatch();
  FSeenProcess := False;
  TAtlasIdeBreakpoints.RemoveAll(FBreaks);
end;

procedure TAtlasIdeDataBreakWorker.HideBar;
begin
  TAtlasStopBar.Hide(FBar);
end;

procedure TAtlasIdeDataBreakWorker.UpdateMenu;
begin
  TAtlasIdeRunMenu.ShowItem(FMenuItem, TAtlasIdeDataBreak.Enabled);
end;

{ TAtlasIdeDataBreak }

class function TAtlasIdeDataBreak.Evaluate(const AExpression: string; out AValue: string): Boolean;
begin
  // SQL.Text, GetFullRequestURL und Params[i] sind Aufrufe: erlauben.
  Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, TAtlasVisualizerEvaluation.Calls,
    TAtlasIdeDataBreakWorker.cEvaluateMs, AValue);
end;

procedure TAtlasIdeDataBreak.Install(const ASession: TAtlasDataBreakSessionFunc;
  const AMessage: TProc<string>);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDataBreakWorker.Create(Self, ASession, AMessage);
  end;
end;

procedure TAtlasIdeDataBreak.Uninstall;
begin
  FreeAndNil(FInstance);
end;

class function TAtlasIdeDataBreak.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugDataBreaks;
end;

procedure TAtlasIdeDataBreak.Run;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  if not Enabled then
  begin
    FInstance.FMessage.Say(TAtlasDataBreakStrings.Text(TAtlasDataBreakTextId.DataBreakOff));
    Exit;
  end;
  FInstance.Execute;
end;

procedure TAtlasIdeDataBreak.ApplySettings;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  FInstance.UpdateMenu;
  // Ausgeschaltet während der Beobachtung: Haltepunkte gleich entfernen.
  if not Enabled and FInstance.FWatch.Active then
  begin
    FInstance.HideBar;
    FInstance.Finish;
  end;
end;

end.
