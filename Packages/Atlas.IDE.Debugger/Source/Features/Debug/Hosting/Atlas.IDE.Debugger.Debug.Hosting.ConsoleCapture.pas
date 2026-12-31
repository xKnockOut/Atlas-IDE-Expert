/// <summary>Ausgabe von Konsolenprogrammen andocken: Start mit umgeleiteter Ein- und Ausgabe und Anhängen des
/// Debuggers.</summary>
/// <remarks>
/// Ausgabe von Konsolenprogrammen andocken (#581) in der IDE, Teil
/// „DebugCaptureConsole“ (debug.captureConsole):
/// - Start mit Debugger (F9, Menü, Symbolleiste): Vor dem Start fragt die
///   Sitzung die Zuhörer (IAtlasIdeDebugLaunchCheck, BeforeProgramLaunch). Ist
///   das aktive Projekt ein Konsolenprogramm für Win32/Win64 ohne
///   Host-Anwendung (TAtlasConsoleLaunch), lehnt Atlas den Start der IDE ab und
///   startet im nächsten Takt selbst: angehalten und mit Pipes
///   (IAtlasConsoleProcess), dann hängt sich der Debugger der IDE an
///   (IOTADebuggerServices.AttachProcess ohne Halt nach dem Anhängen). Erst
///   wenn die IDE den Prozess laufend oder angehalten führt, läuft der erste
///   Thread weiter (TAtlasConsoleAttach); so greifen Haltepunkte ab der ersten
///   Zeile. Übernimmt der Debugger nicht binnen cAttachTimeoutMs, läuft das
///   Programm trotzdem weiter, mit Meldung (TAtlasIdeConsoleRun).
/// - „Ohne Debugger mit Konsolenausgabe starten“ (Menü Start, Befehl): baut,
///   wenn die IDE das Projekt als geändert meldet, und startet ohne Debugger.
/// - Fenster „Atlas: Konsolenausgabe“ (TAtlasIdeDebugDockPanel): Zeilen aus
///   stdout und stderr, Eingabefeld (Send schreibt nach stdin), Beenden,
///   Leeren, Klick auf Fundstellen öffnet die Datei (relativ zum Arbeitsordner,
///   dann zum Projektordner). Nach dem Ende bleibt es mit dem Exit-Code stehen.
/// - Ein Zeitgeber (cTickMs) holt die gelesenen Stücke im Hauptthread ab;
///   nichts reiht sich in den Hauptthread ein. Release beendet Zeitgeber und
///   Lesethread, das Programm selbst läuft weiter (im Debugger gehört es der
///   IDE).
/// Parameter, Arbeitsordner und Umgebung kommen aus den Startoptionen des
/// Projekts (also auch aus dem aktiven Startprofil, #575). Das Protokoll
/// bekommt keine Parameter oder Pfade, nur Kennung und Zeiten des Anhängens.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConsoleCapture;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.Forms,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Console,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleRun,
  Atlas.IDE.Debugger.Debug.Hosting.DockPanel,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleFrame;

type
  /// <summary>Teil „DebugCaptureConsole“: Fenster, Takt und Start der Läufe.</summary>
  TAtlasIdeConsoleCapture = class
  private type
    /// <summary>Fragt vor jedem Start mit Debugger, ob Atlas ihn übernimmt.</summary>
    TListener = class(TAtlasDebugListener, IAtlasIdeDebugLaunchCheck)
    public
      /// <inheritdoc/>
      function AllowLaunch(const AProject: IOTAProject): Boolean;
    end;
    THandler = class
    public
      /// <summary>Zeitgeber: gibt den Takt an die Instanz weiter.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Knopf „Ohne Debugger ausführen“.</summary>
      procedure RunClick(Sender: TObject);
    end;
  private class var
    FInstance: TAtlasIdeConsoleCapture;
  private
    FMessage: TProc<string>;
    FListener: IAtlasDebugListener;
    FHandler: THandler;
    FTimer: TTimer;
    FPanel: TAtlasIdeDebugDockPanel;
    FRunItem: TMenuItem;
    FBuffer: IAtlasConsoleBuffer;
    FRun: TAtlasIdeConsoleRun;
    /// <summary>Vom abgelehnten Start der IDE: Projekt, das der nächste Takt startet ('' = keins).</summary>
    FQueued: string;
    /// <summary>Eingabefeld fokussieren, sobald das Programm läuft und die IDE ihr Fenster wieder freigibt; 0 = nichts
    /// offen, sonst Zeitpunkt des Starts.</summary>
    FFocusSince: UInt64;
    /// <summary>Legt Puffer, Fenster und Zeitgeber mit der Meldungsausgabe AMessage an.</summary>
    constructor Create(const AMessage: TProc<string>);
    /// <summary>Gibt AText an die Meldungsausgabe.</summary>
    procedure Say(const AText: string);
    /// <summary>Takt: startet das vorgemerkte Projekt, fragt den Lauf ab und holt den Fokus nach.</summary>
    procedure Tick;
    /// <summary>Läuft gerade ein Programm?</summary>
    function Busy: Boolean;
    /// <summary>Name des laufenden Programms; leer ohne.</summary>
    function RunName: string;
    /// <summary>Entscheidet, ob AProject mit umgeleiteter Konsole startet, normal startet oder gar nicht.</summary>
    function Choose(const AProject: IOTAProject): TAtlasConsoleLaunchChoice;
    /// <summary>Startet AProject mit umgeleiteter Konsole; ADebug hängt den Debugger an.</summary>
    procedure Launch(const AProject: IOTAProject; ADebug: Boolean);
    /// <summary>Zeigt den Zustand des Programms im Fenster.</summary>
    procedure ShowState;
    /// <summary>Setzt den Fokus ins Eingabefeld, sobald das Programm läuft; gibt nach einer Weile auf.</summary>
    procedure FocusWhenReady;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugConsoleFrame);
    /// <summary>Frame des Fensters; nil, wenn es keins gibt.</summary>
    function Frame: TAtlasDebugConsoleFrame;
    /// <summary>Füllt die Liste neu.</summary>
    procedure Refill;
    /// <summary>Schickt AText als Eingabe.</summary>
    procedure SendInput(const AText: string);
    /// <summary>Schließt die Eingabe.</summary>
    procedure CloseInput;
    /// <summary>Beendet das Programm.</summary>
    procedure StopProgram;
    /// <summary>Leert die Ausgabe.</summary>
    procedure ClearOutput;
    /// <summary>Öffnet die Fundstelle ALocation einer Ausgabezeile im Editor.</summary>
    procedure OpenLocation(const ALocation: TAtlasConsoleLocation);
  public
    /// <summary>Hebt Menüpunkt, Zeitgeber und Zuhörer auf; ein Programm läuft weiter.</summary>
    destructor Destroy; override;
    /// <summary>Teil starten; AMessage schreibt in die Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Gibt die Instanz frei.</summary>
    class procedure Release; static;
    /// <summary>Ist die Konsolenausgabe gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>debug.captureConsole an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl Atlas.ConsoleOutput: Fenster zeigen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Befehl Atlas.ConsoleRunNoDebug: aktives Projekt bauen und ohne Debugger mit Konsolenausgabe
    /// starten.</summary>
    class procedure RunWithoutDebugger; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.RunMenu,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cTickMs = 50;
  /// <summary>So lange nach dem Start wird das Eingabefeld noch fokussiert (Anhängen bis cAttachTimeoutMs).</summary>
  cFocusWithinMs = TAtlasIdeConsoleRun.cAttachTimeoutMs + 2000;
  cIdentifier = 'AtlasConsoleOutput';
  cRunItemName = 'AtlasConsoleRunNoDebug';

/// <summary>Zeit in Millisekunden zum Messen von Abständen.</summary>
function NowMs: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

{ TAtlasIdeConsoleCapture.TListener }

function TAtlasIdeConsoleCapture.TListener.AllowLaunch(const AProject: IOTAProject): Boolean;
var
  mInstance: TAtlasIdeConsoleCapture;
begin
  Result := True;
  mInstance := TAtlasIdeConsoleCapture.FInstance;
  if (mInstance = nil) or (AProject = nil) then
  begin
    Exit;
  end;
  case mInstance.Choose(AProject) of
    TAtlasConsoleLaunchChoice.Capture:
      begin
        // Nicht im Notifier starten: Der nächste Takt startet und hängt den Debugger an.
        mInstance.FQueued := AProject.FileName;
        Result := False;
      end;
    TAtlasConsoleLaunchChoice.Busy:
      begin
        mInstance.Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.Busy, [mInstance.RunName]));
        Result := False;
      end;
  end;
end;

{ TAtlasIdeConsoleCapture.THandler }

procedure TAtlasIdeConsoleCapture.THandler.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if TAtlasIdeConsoleCapture.FInstance <> nil then
      begin
        TAtlasIdeConsoleCapture.FInstance.Tick;
      end;
    end);
end;

procedure TAtlasIdeConsoleCapture.THandler.RunClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeConsoleCapture.RunWithoutDebugger);
end;

{ TAtlasIdeConsoleCapture }

constructor TAtlasIdeConsoleCapture.Create(const AMessage: TProc<string>);
begin
  inherited Create;
  FMessage := AMessage;
  FBuffer := TAtlasDebugConsoleSlot.Get.NewBuffer(Integer(GetACP), cAtlasConsoleMaxLines);
  FHandler := THandler.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := FHandler.Tick;
  FTimer.Enabled := True;
  FPanel := TAtlasIdeDebugDockPanel.Create(cIdentifier, TAtlasDebugConsoleFrame,
    function: string
    begin
      Result := TAtlasConsoleStrings.Text(TAtlasConsoleTextId.Caption);
    end);
  FRunItem := TAtlasIdeRunMenu.AddItem(cRunItemName, TAtlasConsoleStrings.Text(TAtlasConsoleTextId.MenuRunNoDebug),
    FHandler.RunClick);
  FListener := TListener.Create;
end;

destructor TAtlasIdeConsoleCapture.Destroy;
var
  mFrame: TAtlasDebugConsoleFrame;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
    FListener := nil;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FRunItem);
  // Lesethread beenden; das Programm läuft weiter.
  FreeAndNil(FRun);
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.SetBuffer(nil);
    mFrame.OnSend := nil;
    mFrame.OnCloseInput := nil;
    mFrame.OnStop := nil;
    mFrame.OnClear := nil;
    mFrame.OnOpen := nil;
  end;
  FreeAndNil(FPanel);
  FreeAndNil(FHandler);
  FBuffer := nil;
  FMessage := nil;
  inherited Destroy;
end;

procedure TAtlasIdeConsoleCapture.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

function TAtlasIdeConsoleCapture.Busy: Boolean;
begin
  Result := (FRun <> nil) and FRun.Running;
end;

function TAtlasIdeConsoleCapture.RunName: string;
begin
  Result := '';
  if FRun <> nil then
  begin
    Result := FRun.Name;
  end;
end;

function TAtlasIdeConsoleCapture.Choose(const AProject: IOTAProject): TAtlasConsoleLaunchChoice;
var
  mFacts: TAtlasConsoleLaunchFacts;
begin
  mFacts := Default(TAtlasConsoleLaunchFacts);
  mFacts.Enabled := Enabled;
  mFacts.Platform := AProject.CurrentPlatform;
  mFacts.Kind := TAtlasDebugConsoleSlot.Get.KindOfFile(TAtlasIdeConsoleRun.TargetOf(AProject));
  mFacts.Host := TAtlasIdeConsoleRun.OptionsOf(AProject).Host;
  mFacts.Busy := Busy;
  Result := TAtlasDebugConsoleSlot.Get.Choose(mFacts);
end;

function TAtlasIdeConsoleCapture.Frame: TAtlasDebugConsoleFrame;
begin
  Result := nil;
  if (FPanel <> nil) and (FPanel.ExistingFrame is TAtlasDebugConsoleFrame) then
  begin
    Result := TAtlasDebugConsoleFrame(FPanel.ExistingFrame);
  end;
end;

procedure TAtlasIdeConsoleCapture.Refill;
var
  mFrame: TAtlasDebugConsoleFrame;
begin
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.Refill;
  end;
end;

procedure TAtlasIdeConsoleCapture.ShowState;
var
  mFrame: TAtlasDebugConsoleFrame;
  mRunning: Boolean;
  mText: string;
begin
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mRunning := False;
  mText := TAtlasConsoleStrings.Text(TAtlasConsoleTextId.StateIdle);
  if FRun <> nil then
  begin
    mText := FRun.StateText(mRunning);
  end;
  mFrame.SetState(mText, mRunning);
end;

procedure TAtlasIdeConsoleCapture.WireFrame(AFrame: TAtlasDebugConsoleFrame);
begin
  // Die Ereignisse fragen FInstance: Ein Frame, den die IDE länger hält, erreicht nach Release nichts mehr.
  AFrame.OnSend :=
    procedure(AText: string)
    begin
      if FInstance <> nil then
      begin
        FInstance.SendInput(AText);
      end;
    end;
  AFrame.OnCloseInput :=
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.CloseInput;
      end;
    end;
  AFrame.OnStop :=
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.StopProgram;
      end;
    end;
  AFrame.OnClear :=
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.ClearOutput;
      end;
    end;
  AFrame.OnOpen :=
    procedure(ALocation: TAtlasConsoleLocation)
    begin
      if FInstance <> nil then
      begin
        FInstance.OpenLocation(ALocation);
      end;
    end;
  AFrame.SetBuffer(FBuffer);
  ShowState;
end;

procedure TAtlasIdeConsoleCapture.Launch(const AProject: IOTAProject; ADebug: Boolean);
begin
  FreeAndNil(FRun);
  FBuffer.Clear;
  FPanel.Show;
  FRun := TAtlasIdeConsoleRun.Create(FBuffer, FMessage);
  FRun.Start(AProject, ADebug);
  ShowState;
  Refill;
  // Nicht hier fokussieren: Beim Start mit F9 sperrt die IDE ihr Hauptfenster noch (Übersetzen, Wechsel ins
  // Debug-Layout), und das Programm steht bis zum Anhängen. FocusWhenReady holt es im Takt nach.
  FFocusSince := NowMs;
end;

procedure TAtlasIdeConsoleCapture.FocusWhenReady;
var
  mFrame: TAtlasDebugConsoleFrame;
begin
  if FFocusSince = 0 then
  begin
    Exit;
  end;
  // Später nicht mehr: Wer inzwischen woanders arbeitet, behält den Fokus.
  if (FRun = nil) or not FRun.Running or (NowMs - FFocusSince > cFocusWithinMs) then
  begin
    FFocusSince := 0;
    Exit;
  end;
  mFrame := Frame;
  if FRun.Resumed and (mFrame <> nil) and mFrame.FocusInput then
  begin
    FFocusSince := 0;
  end;
end;

procedure TAtlasIdeConsoleCapture.Tick;
var
  mProject: IOTAProject;
begin
  if FQueued <> '' then
  begin
    mProject := TAtlasDebugHostSlot.Get.FindProject(FQueued);
    FQueued := '';
    if mProject <> nil then
    begin
      Launch(mProject, True);
    end;
  end;
  if (FRun <> nil) and FRun.Tick then
  begin
    ShowState;
    Refill;
  end;
  FocusWhenReady;
end;

procedure TAtlasIdeConsoleCapture.SendInput(const AText: string);
begin
  if FRun <> nil then
  begin
    FRun.Send(AText);
    Refill;
  end;
end;

procedure TAtlasIdeConsoleCapture.CloseInput;
begin
  if FRun <> nil then
  begin
    FRun.CloseInput;
    Refill;
  end;
end;

procedure TAtlasIdeConsoleCapture.StopProgram;
begin
  if FRun <> nil then
  begin
    FRun.Stop;
  end;
end;

procedure TAtlasIdeConsoleCapture.ClearOutput;
begin
  FBuffer.Clear;
  Refill;
end;

procedure TAtlasIdeConsoleCapture.OpenLocation(const ALocation: TAtlasConsoleLocation);
var
  mFileName: string;
  mColumn: Integer;
begin
  mFileName := ALocation.FileName;
  if FRun <> nil then
  begin
    mFileName := FRun.ResolveFile(mFileName);
  end;
  mColumn := ALocation.Column - 1;
  if mColumn < 0 then
  begin
    mColumn := 0;
  end;
  TAtlasIdeNavigation.GoToLocation(mFileName, ALocation.Line - 1, mColumn);
end;

class procedure TAtlasIdeConsoleCapture.Start(const AMessage: TProc<string>);
begin
  if FInstance <> nil then
  begin
    Exit;
  end;
  FInstance := TAtlasIdeConsoleCapture.Create(AMessage);
  FInstance.FPanel.OnFrame :=
    procedure(AFrame: TCustomFrame)
    begin
      if (FInstance <> nil) and (AFrame is TAtlasDebugConsoleFrame) then
      begin
        FInstance.WireFrame(TAtlasDebugConsoleFrame(AFrame));
      end;
    end;
  // Früh anmelden, damit der Desktop das Fenster speichert und wiederherstellt (#879).
  FInstance.FPanel.Prepare;
  TAtlasIdeDebugSession.AddListener(FInstance.FListener);
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeConsoleCapture.Release;
begin
  FreeAndNil(FInstance);
end;

class function TAtlasIdeConsoleCapture.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeConsoleCapture.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugCaptureConsole;
end;

class procedure TAtlasIdeConsoleCapture.ShowWindow;
begin
  if FInstance <> nil then
  begin
    FInstance.FPanel.Show;
    FInstance.Refill;
  end;
end;

class procedure TAtlasIdeConsoleCapture.RunWithoutDebugger;
var
  mProject: IOTAProject;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    FInstance.Say(TAtlasConsoleStrings.Text(TAtlasConsoleTextId.NoProject));
    Exit;
  end;
  if (mProject.ProjectBuilder <> nil) and mProject.ProjectBuilder.ShouldBuild and
    not mProject.ProjectBuilder.BuildProject(cmOTAMake, True, True) then
  begin
    FInstance.Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.BuildFailed,
      [ExtractFileName(mProject.FileName)]));
    Exit;
  end;
  case FInstance.Choose(mProject) of
    TAtlasConsoleLaunchChoice.Capture:
      FInstance.Launch(mProject, False);
    TAtlasConsoleLaunchChoice.Busy:
      FInstance.Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.Busy, [FInstance.RunName]));
  else
    FInstance.Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.NotConsole,
      [ExtractFileName(TAtlasIdeConsoleRun.TargetOf(mProject))]));
  end;
end;

class procedure TAtlasIdeConsoleCapture.ThemeChanged;
begin
  if FInstance <> nil then
  begin
    FInstance.FPanel.ApplyTheme;
    // Farben von stderr, Eingabe und Hinweisen hängen vom Hintergrund des Themas ab.
    FInstance.Refill;
  end;
end;

end.
