/// <summary>Bis hier ausführen (#851) im Debugger der IDE: einmaliger Haltepunkt an der Zeile, auf Wunsch ohne die
/// übrigen Haltepunkte.</summary>
/// <remarks>
/// Bis hier ausführen (#851) im Debugger der IDE; die Spalte mit ▶ im Rand
/// zeichnet Atlas.IDE.Debugger.Debug.Hosting.RunToColumn, die Regeln stehen in
/// Atlas.IDE.Debugger.Debug.Internals.RunTo.
/// - Bis hier: Haltepunkt an der Zeile (vorhandener wird eingeschaltet, sonst
///   ein neuer angelegt), dann Weiter (ormRun). Beim nächsten Halt oder am
///   Ende der Sitzung setzt Atlas alles zurück, gleich wo das Programm hält.
/// - Haltepunkte überspringen: zusätzlich alle anderen aktiven Haltepunkte
///   ausschalten. Was Atlas geändert hat, steht bis zum Zurücksetzen in
///   %LOCALAPPDATA%\Atlas\debug-runto.json; nach einem Absturz der IDE setzt
///   Atlas es beim nächsten Start einer Debug-Sitzung zurück.
/// - Einmaliger Haltepunkt: gewöhnlicher Haltepunkt in der Gruppe
///   Atlas.Einmalig (cAtlasRunToOnceGroup); hält das Programm an ihm, entfernt
///   Atlas ihn. Geht auch, wenn kein Programm läuft.
/// - Zeile: die des letzten Rechtsklicks in den Rand (TAtlasDebugHost.TakeGutterLine),
///   sonst die Cursorzeile. Zeilen ohne ausführbaren Code lehnt Atlas ab.
/// F4 der IDE bleibt unverändert. Gesichert über TAtlasFeature.Debugger. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RunTo;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.RunTo,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeRunTo = class
  private
    FDebug: TAtlasDebugContext;
  private const
    cStateFile = 'debug-runto.json';
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeRunTo;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeRunTo);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugEnded; override;
    end;
  private
    FMessage: TAtlasMessageSink;
    FListener: IAtlasDebugListener;
    FState: TAtlasRunToState;
    /// <summary>FState stammt aus der Datei (Rest nach einem Absturz), nicht aus einem Lauf dieser IDE.</summary>
    FFromFile: Boolean;
    FStopCount: Integer;
    /// <summary>Datei für den Zustand unter %LOCALAPPDATA%\Atlas.</summary>
    class function StateFile: string; static;
    /// <summary>Speichert den Zustand; ohne aktiven Lauf wird die Datei gelöscht.</summary>
    procedure SaveState;
    /// <summary>Lädt einen gespeicherten Zustand und stellt die Haltepunkte wieder her.</summary>
    procedure LoadState;
    /// <summary>Halt: ausgeschaltete Haltepunkte wieder einschalten und den einmaligen Haltepunkt entfernen.</summary>
    procedure Arrived;
    /// <summary>Entfernt den einmaligen Haltepunkt an der Stelle des Halts und meldet es.</summary>
    procedure RemoveOnce;
    /// <summary>Zustand aller Haltepunkte im Quelltext.</summary>
    class function SourceStates: TAtlasBreakpointStates; static;
    /// <summary>Datei und Zeile (0-basiert) des Ziels: Zeile am Rand, sonst die Schreibmarke im aktiven Editor; ohne
    /// Editor Meldung.</summary>
    function TargetLine(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Haltepunkt am Ziel einschalten oder anlegen; False mit Meldung.</summary>
    function PrepareTarget(const AFileName: string; ALine: Integer; var AState: TAtlasRunToState): Boolean;
    /// <summary>Schaltet die übrigen Haltepunkte aus und merkt sie in AState.</summary>
    procedure DisableOthers(var AState: TAtlasRunToState);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten: Zuhörer bei der Debug-Sitzung. AMessage schreibt eine Zeile in die Meldungsansicht.
    /// </summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Beendet den Teil und vergisst den Zustand.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.runToClick an und Teil gestartet?</summary>
    function Enabled: Boolean;
    /// <summary>Ist ALine (ab 0) von AFileName das Ziel eines laufenden „Bis hier ausführen“?</summary>
    function IsTarget(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Ausführbarer Code an ALine (ab 0) von AFileName?</summary>
    function CodeLine(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Bis ALine (ab 0) von AFileName ausführen; ASkip: andere Haltepunkte überspringen.</summary>
    procedure RunToLine(const AFileName: string; ALine: Integer; ASkip: Boolean);
    /// <summary>Was Atlas für den letzten Lauf geändert hat, zurücksetzen.</summary>
    procedure Restore;
    /// <summary>Befehle Atlas.RunToHere und Atlas.RunToHereSkip.</summary>
    procedure RunHere;
    /// <summary>Bis hier ausführen ohne die übrigen Haltepunkte.</summary>
    procedure RunHereSkip;
    /// <summary>Taste von „Haltepunkte überspringen“: False, wenn das Programm nicht angehalten ist (die Taste
    /// geht dann an die IDE).</summary>
    function TryRunHereSkip: Boolean;
    /// <summary>Befehl Atlas.OnceBreakpoint.</summary>
    procedure SetOnce;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.Text.PathKeys,
  Atlas.Text.AppData;

{ TAtlasIdeRunTo.TListener }

constructor TAtlasIdeRunTo.TListener.Create(AOwner: TAtlasIdeRunTo);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeRunTo.TListener.DebugStarted;
begin
  // Rest einer Sitzung, die mit der IDE abgestürzt ist.
  FOwner.Restore;
end;

procedure TAtlasIdeRunTo.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  FOwner.Arrived;
end;

procedure TAtlasIdeRunTo.TListener.DebugEnded;
begin
  FOwner.Restore;
end;

{ TAtlasIdeRunTo }

constructor TAtlasIdeRunTo.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

class function TAtlasIdeRunTo.StateFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cStateFile);
end;

procedure TAtlasIdeRunTo.SaveState;
begin
  try
    if FState.Active then
    begin
      ForceDirectories(ExtractFileDir(StateFile));
      TAtlasDataFile.Write(StateFile, FDebug.BreakpointLogic.RunTo.ToJson(FState));
    end
    else if TFile.Exists(StateFile) then
    begin
      TFile.Delete(StateFile);
    end;
  except
    // Ohne Datei geht nur das Zurücksetzen nach einem Absturz verloren.
    on E: Exception do
      FMessage.Say(E.Message);
  end;
end;

procedure TAtlasIdeRunTo.LoadState;
var
  mText: string;
begin
  if TAtlasDataFile.TryRead(StateFile, mText) and FDebug.BreakpointLogic.RunTo.Parse(mText, FState) then
  begin
    FFromFile := True;
    Restore;
  end;
end;

procedure TAtlasIdeRunTo.Arrived;
begin
  // Erst ein Halt nach dem Weiter zählt; der Halt, von dem aus gestartet wurde, kann noch gemeldet werden.
  if FState.Active and (FDebug.Session.StopCount > FStopCount) then
  begin
    Restore;
  end;
  RemoveOnce;
end;

procedure TAtlasIdeRunTo.RemoveOnce;
var
  mThread: IOTAThread;
  mFileName: string;
  mLine: Integer;
  mBreakpoints: TArray<IOTABreakpoint>;
begin
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if (mThread = nil) or not TAtlasIdeBreakpoints.Position(mThread, mFileName, mLine) then
  begin
    Exit;
  end;
  mBreakpoints := [TAtlasIdeBreakpoints.Find(mFileName, mLine)];
  if (mBreakpoints[0] <> nil) and SameText(mBreakpoints[0].GroupName, cAtlasRunToOnceGroup) then
  begin
    TAtlasIdeBreakpoints.RemoveAll(mBreakpoints);
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToOnceRemoved, [ExtractFileName(mFileName),
      mLine + 1]));
  end;
end;

class function TAtlasIdeRunTo.SourceStates: TAtlasBreakpointStates;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint <> nil) and (mBreakpoint.FileName <> '') and (mBreakpoint.LineNumber > 0) then
    begin
      Result := Result + [TAtlasBreakpointState.Create(mBreakpoint.FileName, mBreakpoint.LineNumber - 1,
        mBreakpoint.Enabled)];
    end;
  end;
end;

function TAtlasIdeRunTo.TargetLine(out AFileName: string; out ALine: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  ALine := -1;
  mView := TAtlasEditorBuffer.ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if not Result then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.RunToNoEditor));
    Exit;
  end;
  AFileName := mView.Buffer.FileName;
  if not FDebug.Host.TakeGutterLine(AFileName, ALine) then
  begin
    ALine := mView.CursorPos.Line - 1;
  end;
end;

function TAtlasIdeRunTo.PrepareTarget(const AFileName: string; ALine: Integer;
  var AState: TAtlasRunToState): Boolean;
var
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoint := TAtlasIdeBreakpoints.Find(AFileName, ALine);
  if mBreakpoint = nil then
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Add(AFileName, ALine);
    AState.Created := mBreakpoint <> nil;
  end
  else if not mBreakpoint.Enabled then
  begin
    AState.Changed := AState.Changed + [TAtlasBreakpointState.Create(AFileName, ALine, False)];
    mBreakpoint.Enabled := True;
  end;
  Result := mBreakpoint <> nil;
  if not Result then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToNoBreakpoint, [ALine + 1]));
  end;
end;

procedure TAtlasIdeRunTo.DisableOthers(var AState: TAtlasRunToState);
var
  mState: TAtlasBreakpointState;
  mBreakpoint: IOTABreakpoint;
begin
  for mState in FDebug.BreakpointLogic.RunTo.ToDisable(SourceStates, AState.FileName, AState.Line) do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Find(mState.FileName, mState.Line);
    if mBreakpoint <> nil then
    begin
      mBreakpoint.Enabled := False;
      AState.Changed := AState.Changed + [mState];
    end;
  end;
end;

procedure TAtlasIdeRunTo.Start(const AMessage: TProc<string>);
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
    FDebug.Session.Start;
    LoadState;
  end;
end;

procedure TAtlasIdeRunTo.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FMessage.Clear;
  // Der Zustand bleibt in der Datei; der nächste Start setzt ihn zurück.
  FState := Default(TAtlasRunToState);
end;

function TAtlasIdeRunTo.Started: Boolean;
begin
  Result := FListener <> nil;
end;

function TAtlasIdeRunTo.Enabled: Boolean;
begin
  Result := Started and TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugRunToClick;
end;

function TAtlasIdeRunTo.IsTarget(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := FState.Active and (FState.Line = ALine) and TPathKeys.Same(FState.FileName, AFileName);
end;

function TAtlasIdeRunTo.CodeLine(const AFileName: string; ALine: Integer): Boolean;
var
  mText: string;
begin
  Result := TAtlasIdeFiles.SourceText(AFileName, mText) and FDebug.BreakpointLogic.RunTo.CodeLine(mText, ALine);
end;

procedure TAtlasIdeRunTo.RunToLine(const AFileName: string; ALine: Integer; ASkip: Boolean);
var
  mProcess: IOTAProcess;
  mState: TAtlasRunToState;
begin
  mProcess := TAtlasIdeBreakpoints.StoppedProcess;
  if mProcess = nil then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.RunToNotStopped));
    Exit;
  end;
  if not CodeLine(AFileName, ALine) then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToNoCode, [ALine + 1]));
    Exit;
  end;
  // Ein Lauf, der noch nicht angekommen ist (etwa nach Pause), zuerst zurücksetzen.
  Restore;
  mState := Default(TAtlasRunToState);
  mState.FileName := AFileName;
  mState.Line := ALine;
  if not PrepareTarget(AFileName, ALine, mState) then
  begin
    Exit;
  end;
  if ASkip then
  begin
    DisableOthers(mState);
  end;
  FState := mState;
  FFromFile := False;
  FStopCount := FDebug.Session.StopCount;
  SaveState;
  mProcess.Run(ormRun);
end;

procedure TAtlasIdeRunTo.Restore;
var
  mState: TAtlasBreakpointState;
  mBreakpoint: IOTABreakpoint;
  mDone: TAtlasBreakpointStates;
  mTarget: TArray<IOTABreakpoint>;
begin
  if not FState.Active then
  begin
    Exit;
  end;
  mDone := nil;
  for mState in FState.Changed do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Find(mState.FileName, mState.Line);
    if mBreakpoint <> nil then
    begin
      mBreakpoint.Enabled := mState.Enabled;
      mDone := mDone + [mState];
    end;
  end;
  mBreakpoint := TAtlasIdeBreakpoints.Find(FState.FileName, FState.Line);
  if FState.Created and (mBreakpoint <> nil) then
  begin
    mTarget := [mBreakpoint];
    TAtlasIdeBreakpoints.RemoveAll(mTarget);
    FState.Created := False;
  end;
  // Aus der Datei bleibt, was die IDE noch nicht geladen hat; nach einem Lauf dieser IDE ist Fehlendes gelöscht.
  FState := FDebug.BreakpointLogic.RunTo.AfterRestore(FState, mDone, FFromFile);
  SaveState;
  if Length(mDone) > 1 then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToRestored, [Length(mDone)]));
  end;
end;

procedure TAtlasIdeRunTo.RunHere;
var
  mFileName: string;
  mLine: Integer;
begin
  if TargetLine(mFileName, mLine) then
  begin
    RunToLine(mFileName, mLine, False);
  end;
end;

procedure TAtlasIdeRunTo.RunHereSkip;
var
  mFileName: string;
  mLine: Integer;
begin
  if TargetLine(mFileName, mLine) then
  begin
    RunToLine(mFileName, mLine, True);
  end;
end;

function TAtlasIdeRunTo.TryRunHereSkip: Boolean;
begin
  Result := Enabled and (TAtlasIdeBreakpoints.StoppedProcess <> nil);
  if Result then
  begin
    RunHereSkip;
  end;
end;

procedure TAtlasIdeRunTo.SetOnce;
var
  mFileName: string;
  mLine: Integer;
begin
  if not TargetLine(mFileName, mLine) then
  begin
    Exit;
  end;
  if TAtlasIdeBreakpoints.Find(mFileName, mLine) <> nil then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToOnceExists, [mLine + 1]));
  end
  else if not CodeLine(mFileName, mLine) then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToNoCode, [mLine + 1]));
  end
  else if TAtlasIdeBreakpoints.Add(mFileName, mLine, cAtlasRunToOnceGroup) = nil then
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToNoBreakpoint, [mLine + 1]));
  end
  else
  begin
    FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToOnceSet, [mLine + 1]));
  end;
end;

end.
