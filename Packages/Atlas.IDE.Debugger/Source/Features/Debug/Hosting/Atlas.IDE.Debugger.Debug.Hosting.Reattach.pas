/// <summary>Erneut an einen Prozess anhängen und auf den Start eines Prozesses warten (#2171) in der IDE.</summary>
/// <remarks>
/// - Merken: Startet eine Sitzung, ohne dass die IDE das Programm gestartet
///   hat (angehängt über den Dialog der IDE oder über Atlas), merkt Atlas den
///   Pfad der EXE je Projektgruppe (%LOCALAPPDATA%\Atlas\debug-reattach.json).
///   Ein abgelehnter oder gescheiterter Start zählt nicht als Start der IDE.
/// - „Erneut an &lt;Name&gt; anhängen“ (Menü Start, Palette, Taste
///   debug.reattach.key): Entscheidung nach TAtlasReattach.Decide; sofort
///   anhängen (IOTADebuggerServices.AttachProcess), Auswahl
///   (TAtlasProcessChoiceDialog) oder Warten anbieten.
/// - „Anhängen, sobald gestartet …“: EXE wählen (Vorgabe: zuletzt gemerkte,
///   sonst Ausgabedatei des aktiven Projekts), dann TAtlasIdeReattachWaiter.
///   Das Statusfeld zeigt „Warte auf … (Abbrechen)“; ein Klick bricht ab. Das
///   Warten endet mit dem Anhängen, dem Abbrechen, dem Wechsel oder Schließen
///   der Projektgruppe (geprüft jede cGroupCheckMs, dann folgt auch der
///   Menüeintrag der neuen Gruppe) und mit Release.
/// - Endet eine angehängte Sitzung, bietet das Statusfeld „erneut anhängen,
///   sobald er wieder startet“ an.
/// Nur lokale Prozesse. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Reattach;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.ReattachWait,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugReattach = class
  private
    FDebug: TAtlasDebugContext;
  public const
    cFileName = 'debug-reattach.json';
    /// <summary>Gemerkte Programme je Projektgruppe.</summary>
    cPerGroup = 5;
    cGroupCheckMs = 1000;
    cStatusId = 'atlas.debug.reattach';
    cStatusOrder = 86;
  private type
    /// <summary>Merkt angehängte Programme; ein Start der IDE meldet sich vorher über LaunchDecided.</summary>
    TListener = class(TAtlasDebugListener, IAtlasIdeDebugLaunchListener)
    private
      FOwner: TAtlasIdeDebugReattach;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugReattach);
      /// <inheritdoc/>
      procedure LaunchDecided(ALaunches: Boolean);
      procedure DebugStarted; override;
      procedure DebugEnded; override;
    end;
    /// <summary>Ereignisse von Zeitgeber und Menü unter der Sicherung des Debuggers.</summary>
    THandler = class
    private
      FOwner: TAtlasIdeDebugReattach;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugReattach);
      /// <summary>Zeitgeber: prüft, ob die Projektgruppe gewechselt hat.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Menü „Erneut anhängen“.</summary>
      procedure ReattachClick(Sender: TObject);
      /// <summary>Menü „Auf Start warten“.</summary>
      procedure WaitClick(Sender: TObject);
    end;
  private
    FListener: IAtlasDebugListener;
    FHandler: THandler;
    FMessage: TProc<string>;
    FRegistry: IAtlasStatusRegistry;
    FStatus: IAtlasStatusItem;
    FHistory: IAtlasExpressionHistory;
    FHistoryKept: Boolean;
    FAttachedPath: string;
    /// <summary>Letzter Start durch die IDE, aus dem noch keine Sitzung wurde (ms); 0 ohne.</summary>
    FLaunchedAt: UInt64;
    FWaiter: TAtlasIdeReattachWaiter;
    FWaitTarget: string;
    FWaitGroup: string;
    FGeneration: Integer;
    FGroupTimer: TTimer;
    /// <summary>Einträge im Menü „Start“ der IDE.</summary>
    FMenu: record
      /// <summary>Erneut anhängen.</summary>
      Reattach: TMenuItem;
      /// <summary>Auf den Start warten.</summary>
      Wait: TMenuItem;
      /// <summary>Projektgruppe, zu der die Beschriftungen gehören.</summary>
      Group: string;
    end;
    /// <summary>Schreibt AText in die Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>Gemerkte Programme je Projektgruppe; beim ersten Aufruf aus der Datei geladen.</summary>
    function History: IAtlasExpressionHistory;
    /// <summary>Merkt APath für die Projektgruppe und speichert, außer die Datei ließ sich nicht lesen; das Menü
    /// folgt.</summary>
    procedure Remember(const APath: string);
    /// <summary>Name des Programms des aktiven Projekts; leer ohne Projekt.</summary>
    class function ProjectTarget: string; static;
    /// <summary>Zeigt eine gelbe Statuszeile mit AText und ASummary; ein Klick führt AAction aus.</summary>
    procedure ShowStatus(const AText, ASummary: string; const AAction: TProc);
    /// <summary>Entfernt die Statuszeile.</summary>
    procedure HideStatus;
    /// <summary>Beendet das Warten; späte Meldungen des alten Wartens zählen nicht mehr.</summary>
    procedure StopWaiter;
    /// <summary>Prozess APid gefunden: Warten beenden und anhängen, wenn AGeneration noch gilt.</summary>
    procedure Found(AGeneration: Integer; APid: Cardinal);
    /// <summary>Gruppe verlassen: Warten abbrechen; Menü bei Bedarf auffrischen.</summary>
    procedure CheckGroup;
    /// <summary>Hängt den Debugger an den Prozess APid (Programm AName) und meldet es.</summary>
    procedure AttachTo(APid: Cardinal; const AName: string);
    /// <summary>Bietet an, auf den Start von APath zu warten.</summary>
    procedure OfferWait(const APath: string);
    /// <summary>Hängt die Einträge in das Menü Start.</summary>
    procedure InstallMenu;
    /// <summary>Entfernt die Einträge aus dem Menü Start.</summary>
    procedure RemoveMenu;
    /// <summary>Beschriftet „Erneut anhängen“ mit dem zuletzt gemerkten Programm der Gruppe.</summary>
    procedure UpdateMenu;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht, ARegistry nimmt die Statuszeile
    /// auf.</summary>
    procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
    /// <summary>Beendet den Teil: Warten, Statuszeile, Menü und Beobachter entfernen.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>Zuletzt gemerktes Programm der Projektgruppe ('' = keins).</summary>
    function LastTarget: string;
    /// <summary>Befehl Atlas.Reattach.</summary>
    procedure Execute;
    /// <summary>Befehl Atlas.ReattachWhenStarted: EXE wählen und warten.</summary>
    procedure WaitForStart;
    /// <summary>Auf den Start von APath warten (ersetzt ein laufendes Warten).</summary>
    procedure WaitFor(const APath: string);
    /// <summary>Bricht das Warten ab und meldet es.</summary>
    procedure CancelWait;
    /// <summary>Wird auf den Start gewartet?</summary>
    function Waiting: Boolean;
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Debugger.Debug.Contract.Reattach,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes,
  Atlas.IDE.Debugger.Debug.Hosting.RunMenu,
  Atlas.IDE.Debugger.Debug.Hosting.ProcessChoice,
  Atlas.IDE.Debugger.Debug.Hosting.SessionTexts,
  Atlas.IDE.Debugger.Debug.Hosting.SettingsTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Files.Service,
  Atlas.Text.AppData;

const
  cHistoryWhat = 'debug reattach';
  cReattachItemName = 'AtlasReattachItem';
  cWaitItemName = 'AtlasReattachWaitItem';

function HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasIdeDebugReattach.cFileName);
end;

{ TAtlasIdeDebugReattach.TListener }

constructor TAtlasIdeDebugReattach.TListener.Create(AOwner: TAtlasIdeDebugReattach);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugReattach.TListener.DebugStarted;
var
  mProcess: IOTAProcess;
  mLaunched: Boolean;
begin
  FOwner.FAttachedPath := '';
  mLaunched := FOwner.FDebug.RunLogic.Reattach.Launched(FOwner.FLaunchedAt, TThread.GetTickCount64);
  FOwner.FLaunchedAt := 0;
  if mLaunched then
  begin
    Exit;
  end;
  // Angehängt (Dialog der IDE oder Atlas): Pfad merken, das Angebot nach dem letzten Ende gilt nicht mehr.
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    FOwner.FAttachedPath := FOwner.FDebug.RunLogic.Reattach.PathOf(mProcess.ProcessId);
  end;
  FOwner.HideStatus;
  FOwner.Remember(FOwner.FAttachedPath);
end;

procedure TAtlasIdeDebugReattach.TListener.DebugEnded;
var
  mPath, mText: string;
begin
  mPath := FOwner.FAttachedPath;
  FOwner.FAttachedPath := '';
  if not FOwner.FDebug.RunLogic.Reattach.OffersWait(mPath, FOwner.Waiting) then
  begin
    Exit;
  end;
  mText := TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachEnded, [FOwner.FDebug.RunLogic.Reattach.NameOf(mPath)]);
  FOwner.ShowStatus(mText, mText,
    procedure
    begin
      FOwner.WaitFor(mPath);
    end);
end;

procedure TAtlasIdeDebugReattach.TListener.LaunchDecided(ALaunches: Boolean);
begin
  // Die IDE startet ein Programm (Start, F9): diese Sitzung ist nicht angehängt. Abgelehnt: Es kommt keine.
  FOwner.FLaunchedAt := 0;
  if ALaunches then
  begin
    FOwner.FLaunchedAt := TThread.GetTickCount64;
  end;
end;

{ TAtlasIdeDebugReattach.THandler }

constructor TAtlasIdeDebugReattach.THandler.Create(AOwner: TAtlasIdeDebugReattach);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugReattach.THandler.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.CheckGroup);
end;

procedure TAtlasIdeDebugReattach.THandler.ReattachClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Execute);
end;

procedure TAtlasIdeDebugReattach.THandler.WaitClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.WaitForStart);
end;

{ TAtlasIdeDebugReattach }

constructor TAtlasIdeDebugReattach.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDebugReattach.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

function TAtlasIdeDebugReattach.History: IAtlasExpressionHistory;
begin
  if FHistory = nil then
  begin
    FHistory := FDebug.ValueLogic.Dialogs.NewHistory(cPerGroup);
    FHistoryKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(HistoryFile, cHistoryWhat,
      function(const AText: string): Boolean
      begin
        Result := FHistory.LoadFromText(AText);
      end));
  end;
  Result := FHistory;
end;

procedure TAtlasIdeDebugReattach.Remember(const APath: string);
begin
  if (APath = '') or not History.Add(TAtlasIdeFiles.GroupFile, APath) then
  begin
    UpdateMenu;
    Exit;
  end;
  UpdateMenu;
  if FHistoryKept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(HistoryFile, FHistory.ToText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cHistoryWhat, E);
  end;
end;

class function TAtlasIdeDebugReattach.ProjectTarget: string;
var
  mProject: IOTAProject;
begin
  Result := '';
  mProject := GetActiveProject;
  if (mProject <> nil) and (mProject.ProjectOptions <> nil) then
  begin
    Result := mProject.ProjectOptions.TargetName;
  end;
end;

procedure TAtlasIdeDebugReattach.ShowStatus(const AText, ASummary: string; const AAction: TProc);
var
  mLine: TAtlasStatusLine;
begin
  HideStatus;
  if FRegistry = nil then
  begin
    Exit;
  end;
  mLine := TAtlasStatusLine.Create(FRegistry, cStatusId, cStatusOrder,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger, AAction);
    end);
  FStatus := mLine;
  mLine.Update(AText, TAtlasStatusState.Yellow, ASummary);
  FRegistry.Add(FStatus);
end;

procedure TAtlasIdeDebugReattach.HideStatus;
begin
  if (FRegistry <> nil) and (FStatus <> nil) then
  begin
    FRegistry.Remove(cStatusId);
  end;
  FStatus := nil;
end;

procedure TAtlasIdeDebugReattach.StopWaiter;
begin
  Inc(FGeneration);
  // Free wartet auf das Ende des Threads; Terminate weckt ihn sofort.
  FreeAndNil(FWaiter);
end;

procedure TAtlasIdeDebugReattach.Found(AGeneration: Integer; APid: Cardinal);
begin
  // Ein Treffer aus einem abgebrochenen oder ersetzten Warten zählt nicht.
  if not FDebug.RunLogic.Reattach.Counts(AGeneration, FGeneration, Waiting) then
  begin
    Exit;
  end;
  StopWaiter;
  HideStatus;
  AttachTo(APid, FDebug.RunLogic.Reattach.NameOf(FWaitTarget));
end;

procedure TAtlasIdeDebugReattach.CheckGroup;
var
  mGroup: string;
begin
  mGroup := TAtlasIdeFiles.GroupFile;
  // Projektgruppe gewechselt oder geschlossen: Das Warten gehörte zur alten.
  if FDebug.RunLogic.Reattach.GroupLeft(Waiting, mGroup, FWaitGroup) then
  begin
    CancelWait;
  end;
  // Der Menüeintrag nennt das zuletzt gemerkte Programm der Gruppe.
  if FDebug.RunLogic.Reattach.MenuStale(mGroup, FMenu.Group) then
  begin
    UpdateMenu;
  end;
end;

procedure TAtlasIdeDebugReattach.AttachTo(APid: Cardinal; const AName: string);
var
  mServices: IOTADebuggerServices;
begin
  if not Supports(BorlandIDEServices, IOTADebuggerServices, mServices) then
  begin
    Exit;
  end;
  // Ab hier beginnt eine angehängte Sitzung, auch kurz nach einem gescheiterten Start.
  FLaunchedAt := 0;
  try
    // In Delphi 13 hat IOTADebuggerServices nur noch die Form mit PauseAfterAttach und DetachOnReset (E2035).
    mServices.AttachProcess(Integer(APid), False, False);
    Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachAttached, [AName, APid]));
  except
    // Kein Zugriff (anderer Benutzer, Dienst) oder falsche Plattform: klar melden statt still scheitern.
    Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachFailed, [AName, APid]));
  end;
end;

procedure TAtlasIdeDebugReattach.OfferWait(const APath: string);
begin
  if TAtlasIdeDebugUnavailableFixes.Confirm(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachOfferWait,
    [FDebug.RunLogic.Reattach.NameOf(APath)])) then
  begin
    WaitFor(APath);
  end;
end;

procedure TAtlasIdeDebugReattach.InstallMenu;
var
  mParent: TMenuItem;
begin
  mParent := TAtlasIdeRunMenu.Find;
  if (mParent = nil) or (FMenu.Reattach <> nil) then
  begin
    Exit;
  end;
  FMenu.Reattach := TMenuItem.Create(nil);
  FMenu.Reattach.Name := cReattachItemName;
  FMenu.Reattach.OnClick := FHandler.ReattachClick;
  mParent.Add(FMenu.Reattach);
  FMenu.Wait := TMenuItem.Create(nil);
  FMenu.Wait.Name := cWaitItemName;
  FMenu.Wait.Caption := TAtlasSessionStrings.Text(TAtlasSessionTextId.ReattachWaitMenu);
  FMenu.Wait.OnClick := FHandler.WaitClick;
  mParent.Add(FMenu.Wait);
  UpdateMenu;
end;

procedure TAtlasIdeDebugReattach.RemoveMenu;
begin
  FreeAndNil(FMenu.Reattach);
  FreeAndNil(FMenu.Wait);
end;

procedure TAtlasIdeDebugReattach.UpdateMenu;
var
  mTarget: string;
begin
  if FMenu.Reattach = nil then
  begin
    Exit;
  end;
  FMenu.Group := TAtlasIdeFiles.GroupFile;
  mTarget := LastTarget;
  if mTarget = '' then
  begin
    FMenu.Reattach.Caption := TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugReattach);
    Exit;
  end;
  FMenu.Reattach.Caption := TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachCommand,
    [FDebug.RunLogic.Reattach.NameOf(mTarget)]);
end;

procedure TAtlasIdeDebugReattach.Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FRegistry := ARegistry;
  if FHandler = nil then
  begin
    FHandler := THandler.Create(Self);
  end;
  if FGroupTimer = nil then
  begin
    FGroupTimer := TTimer.Create(nil);
    FGroupTimer.Enabled := True;
    FGroupTimer.Interval := cGroupCheckMs;
    FGroupTimer.OnTimer := FHandler.Tick;
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
  InstallMenu;
end;

procedure TAtlasIdeDebugReattach.Release;
begin
  // Regel 3 der Module: Nach dem Abmelden erreicht nichts mehr das Modul (Thread, Zeitgeber, Menü, Statusfeld).
  StopWaiter;
  HideStatus;
  RemoveMenu;
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FreeAndNil(FGroupTimer);
  FreeAndNil(FHandler);
  FHistory := nil;
  FHistoryKept := False;
  FRegistry := nil;
  FMessage := nil;
  FLaunchedAt := 0;
  FAttachedPath := '';
  FWaitTarget := '';
  FWaitGroup := '';
  FMenu.Group := '';
end;

function TAtlasIdeDebugReattach.Started: Boolean;
begin
  Result := FListener <> nil;
end;

function TAtlasIdeDebugReattach.LastTarget: string;
begin
  Result := FDebug.RunLogic.Reattach.LastOf(History.Items(TAtlasIdeFiles.GroupFile));
end;

procedure TAtlasIdeDebugReattach.Execute;
var
  mTarget: string;
  mCandidates: TAtlasReattachProcesses;
  mChosen: Integer;
begin
  mTarget := LastTarget;
  if mTarget = '' then
  begin
    Say(TAtlasSessionStrings.Text(TAtlasSessionTextId.ReattachNothing));
    Exit;
  end;
  case FDebug.RunLogic.Reattach.Decide(mTarget,
    FDebug.RunLogic.Reattach.Named(FDebug.RunLogic.Reattach.NameOf(mTarget), True), mCandidates) of
    TAtlasReattachDecision.Attach:
      AttachTo(mCandidates[0].Pid, mCandidates[0].Name);
    TAtlasReattachDecision.Choose:
      begin
        mChosen := TAtlasProcessChoiceDialog.Execute(FDebug, FDebug.RunLogic.Reattach.NameOf(mTarget), mCandidates);
        if mChosen >= 0 then
        begin
          AttachTo(mCandidates[mChosen].Pid, mCandidates[mChosen].Name);
        end;
      end;
    TAtlasReattachDecision.Wait:
      OfferWait(mTarget);
  end;
end;

procedure TAtlasIdeDebugReattach.WaitForStart;
var
  mDialog: TOpenDialog;
  mDefault: string;
begin
  mDefault := FDebug.RunLogic.Reattach.DefaultExe(LastTarget, ProjectTarget);
  mDialog := TOpenDialog.Create(nil);
  try
    mDialog.Title := TAtlasSessionStrings.Text(TAtlasSessionTextId.ReattachChooseExe);
    mDialog.Filter := TAtlasSessionStrings.Text(TAtlasSessionTextId.ReattachExeFilter);
    mDialog.Options := mDialog.Options + [ofFileMustExist];
    mDialog.InitialDir := ExtractFileDir(mDefault);
    mDialog.FileName := ExtractFileName(mDefault);
    if mDialog.Execute then
    begin
      WaitFor(mDialog.FileName);
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasIdeDebugReattach.WaitFor(const APath: string);
var
  mGeneration: Integer;
begin
  StopWaiter;
  HideStatus;
  if APath = '' then
  begin
    Exit;
  end;
  FWaitTarget := APath;
  FWaitGroup := TAtlasIdeFiles.GroupFile;
  mGeneration := FGeneration;
  FWaiter := TAtlasIdeReattachWaiter.Create(FDebug, APath, TAtlasDebuggerSettings.Current.DebugReattachWaitIntervalMs,
    procedure(APid: Cardinal)
    begin
      Found(mGeneration, APid);
    end);
  ShowStatus(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachWaiting, [FDebug.RunLogic.Reattach.NameOf(APath)]),
    TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachWaitingSummary, [FDebug.RunLogic.Reattach.NameOf(APath)]),
    CancelWait);
end;

procedure TAtlasIdeDebugReattach.CancelWait;
begin
  if not Waiting then
  begin
    Exit;
  end;
  StopWaiter;
  HideStatus;
  Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachStopped, [FDebug.RunLogic.Reattach.NameOf(FWaitTarget)]));
end;

function TAtlasIdeDebugReattach.Waiting: Boolean;
begin
  Result := FWaiter <> nil;
end;

end.
