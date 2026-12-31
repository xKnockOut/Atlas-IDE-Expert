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
  Atlas.IDE.Debugger.Debug.Hosting.ReattachWait;

type
  TAtlasIdeDebugReattach = class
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
    public
      /// <inheritdoc/>
      procedure LaunchDecided(ALaunches: Boolean);
      procedure DebugStarted; override;
      procedure DebugEnded; override;
    end;
    /// <summary>Ereignisse von Zeitgeber und Menü unter der Sicherung des Debuggers.</summary>
    THandler = class
    public
      /// <summary>Zeitgeber: prüft, ob die Projektgruppe gewechselt hat.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Menü „Erneut anhängen“.</summary>
      procedure ReattachClick(Sender: TObject);
      /// <summary>Menü „Auf Start warten“.</summary>
      procedure WaitClick(Sender: TObject);
    end;
  private class var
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
    FMenuReattach: TMenuItem;
    FMenuWait: TMenuItem;
    FMenuGroup: string;
    /// <summary>Schreibt AText in die Meldungsansicht.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Gemerkte Programme je Projektgruppe; beim ersten Aufruf aus der Datei geladen.</summary>
    class function History: IAtlasExpressionHistory; static;
    /// <summary>Merkt APath für die Projektgruppe und speichert, außer die Datei ließ sich nicht lesen; das Menü
    /// folgt.</summary>
    class procedure Remember(const APath: string); static;
    /// <summary>Name des Programms des aktiven Projekts; leer ohne Projekt.</summary>
    class function ProjectTarget: string; static;
    /// <summary>Zeigt eine gelbe Statuszeile mit AText und ASummary; ein Klick führt AAction aus.</summary>
    class procedure ShowStatus(const AText, ASummary: string; const AAction: TProc); static;
    /// <summary>Entfernt die Statuszeile.</summary>
    class procedure HideStatus; static;
    /// <summary>Beendet das Warten; späte Meldungen des alten Wartens zählen nicht mehr.</summary>
    class procedure StopWaiter; static;
    /// <summary>Prozess APid gefunden: Warten beenden und anhängen, wenn AGeneration noch gilt.</summary>
    class procedure Found(AGeneration: Integer; APid: Cardinal); static;
    /// <summary>Gruppe verlassen: Warten abbrechen; Menü bei Bedarf auffrischen.</summary>
    class procedure CheckGroup; static;
    /// <summary>Hängt den Debugger an den Prozess APid (Programm AName) und meldet es.</summary>
    class procedure AttachTo(APid: Cardinal; const AName: string); static;
    /// <summary>Bietet an, auf den Start von APath zu warten.</summary>
    class procedure OfferWait(const APath: string); static;
    /// <summary>Hängt die Einträge in das Menü Start.</summary>
    class procedure InstallMenu; static;
    /// <summary>Entfernt die Einträge aus dem Menü Start.</summary>
    class procedure RemoveMenu; static;
    /// <summary>Beschriftet „Erneut anhängen“ mit dem zuletzt gemerkten Programm der Gruppe.</summary>
    class procedure UpdateMenu; static;
  public
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht, ARegistry nimmt die Statuszeile
    /// auf.</summary>
    class procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry); static;
    /// <summary>Beendet den Teil: Warten, Statuszeile, Menü und Beobachter entfernen.</summary>
    class procedure Release; static;
    /// <summary>Teil gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Zuletzt gemerktes Programm der Projektgruppe ('' = keins).</summary>
    class function LastTarget: string; static;
    /// <summary>Befehl Atlas.Reattach.</summary>
    class procedure Execute; static;
    /// <summary>Befehl Atlas.ReattachWhenStarted: EXE wählen und warten.</summary>
    class procedure WaitForStart; static;
    /// <summary>Auf den Start von APath warten (ersetzt ein laufendes Warten).</summary>
    class procedure WaitFor(const APath: string); static;
    /// <summary>Bricht das Warten ab und meldet es.</summary>
    class procedure CancelWait; static;
    /// <summary>Wird auf den Start gewartet?</summary>
    class function Waiting: Boolean; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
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

procedure TAtlasIdeDebugReattach.TListener.DebugStarted;
var
  mProcess: IOTAProcess;
  mLaunched: Boolean;
begin
  FAttachedPath := '';
  mLaunched := TAtlasDebugReattachSlot.Get.Launched(FLaunchedAt, TThread.GetTickCount64);
  FLaunchedAt := 0;
  if mLaunched then
  begin
    Exit;
  end;
  // Angehängt (Dialog der IDE oder Atlas): Pfad merken, das Angebot nach dem letzten Ende gilt nicht mehr.
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    FAttachedPath := TAtlasDebugReattachSlot.Get.PathOf(mProcess.ProcessId);
  end;
  HideStatus;
  Remember(FAttachedPath);
end;

procedure TAtlasIdeDebugReattach.TListener.DebugEnded;
var
  mPath, mText: string;
begin
  mPath := FAttachedPath;
  FAttachedPath := '';
  if not TAtlasDebugReattachSlot.Get.OffersWait(mPath, TAtlasIdeDebugReattach.Waiting) then
  begin
    Exit;
  end;
  mText := TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachEnded, [TAtlasDebugReattachSlot.Get.NameOf(mPath)]);
  TAtlasIdeDebugReattach.ShowStatus(mText, mText,
    procedure
    begin
      TAtlasIdeDebugReattach.WaitFor(mPath);
    end);
end;

procedure TAtlasIdeDebugReattach.TListener.LaunchDecided(ALaunches: Boolean);
begin
  // Die IDE startet ein Programm (Start, F9): diese Sitzung ist nicht angehängt. Abgelehnt: Es kommt keine.
  FLaunchedAt := 0;
  if ALaunches then
  begin
    FLaunchedAt := TThread.GetTickCount64;
  end;
end;

{ TAtlasIdeDebugReattach.THandler }

procedure TAtlasIdeDebugReattach.THandler.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugReattach.CheckGroup);
end;

procedure TAtlasIdeDebugReattach.THandler.ReattachClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugReattach.Execute);
end;

procedure TAtlasIdeDebugReattach.THandler.WaitClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugReattach.WaitForStart);
end;

{ TAtlasIdeDebugReattach }

class procedure TAtlasIdeDebugReattach.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

class function TAtlasIdeDebugReattach.History: IAtlasExpressionHistory;
begin
  if FHistory = nil then
  begin
    FHistory := TAtlasDebugDialogsSlot.Get.NewHistory(cPerGroup);
    FHistoryKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(HistoryFile, cHistoryWhat,
      function(const AText: string): Boolean
      begin
        Result := FHistory.LoadFromText(AText);
      end));
  end;
  Result := FHistory;
end;

class procedure TAtlasIdeDebugReattach.Remember(const APath: string);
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

class procedure TAtlasIdeDebugReattach.ShowStatus(const AText, ASummary: string; const AAction: TProc);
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

class procedure TAtlasIdeDebugReattach.HideStatus;
begin
  if (FRegistry <> nil) and (FStatus <> nil) then
  begin
    FRegistry.Remove(cStatusId);
  end;
  FStatus := nil;
end;

class procedure TAtlasIdeDebugReattach.StopWaiter;
begin
  Inc(FGeneration);
  // Free wartet auf das Ende des Threads; Terminate weckt ihn sofort.
  FreeAndNil(FWaiter);
end;

class procedure TAtlasIdeDebugReattach.Found(AGeneration: Integer; APid: Cardinal);
begin
  // Ein Treffer aus einem abgebrochenen oder ersetzten Warten zählt nicht.
  if not TAtlasDebugReattachSlot.Get.Counts(AGeneration, FGeneration, Waiting) then
  begin
    Exit;
  end;
  StopWaiter;
  HideStatus;
  AttachTo(APid, TAtlasDebugReattachSlot.Get.NameOf(FWaitTarget));
end;

class procedure TAtlasIdeDebugReattach.CheckGroup;
var
  mGroup: string;
begin
  mGroup := TAtlasIdeFiles.GroupFile;
  // Projektgruppe gewechselt oder geschlossen: Das Warten gehörte zur alten.
  if TAtlasDebugReattachSlot.Get.GroupLeft(Waiting, mGroup, FWaitGroup) then
  begin
    CancelWait;
  end;
  // Der Menüeintrag nennt das zuletzt gemerkte Programm der Gruppe.
  if TAtlasDebugReattachSlot.Get.MenuStale(mGroup, FMenuGroup) then
  begin
    UpdateMenu;
  end;
end;

class procedure TAtlasIdeDebugReattach.AttachTo(APid: Cardinal; const AName: string);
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

class procedure TAtlasIdeDebugReattach.OfferWait(const APath: string);
begin
  if TAtlasIdeDebugUnavailableFixes.Confirm(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachOfferWait,
    [TAtlasDebugReattachSlot.Get.NameOf(APath)])) then
  begin
    WaitFor(APath);
  end;
end;

class procedure TAtlasIdeDebugReattach.InstallMenu;
var
  mParent: TMenuItem;
begin
  mParent := TAtlasIdeRunMenu.Find;
  if (mParent = nil) or (FMenuReattach <> nil) then
  begin
    Exit;
  end;
  FMenuReattach := TMenuItem.Create(nil);
  FMenuReattach.Name := cReattachItemName;
  FMenuReattach.OnClick := FHandler.ReattachClick;
  mParent.Add(FMenuReattach);
  FMenuWait := TMenuItem.Create(nil);
  FMenuWait.Name := cWaitItemName;
  FMenuWait.Caption := TAtlasSessionStrings.Text(TAtlasSessionTextId.ReattachWaitMenu);
  FMenuWait.OnClick := FHandler.WaitClick;
  mParent.Add(FMenuWait);
  UpdateMenu;
end;

class procedure TAtlasIdeDebugReattach.RemoveMenu;
begin
  FreeAndNil(FMenuReattach);
  FreeAndNil(FMenuWait);
end;

class procedure TAtlasIdeDebugReattach.UpdateMenu;
var
  mTarget: string;
begin
  if FMenuReattach = nil then
  begin
    Exit;
  end;
  FMenuGroup := TAtlasIdeFiles.GroupFile;
  mTarget := LastTarget;
  if mTarget = '' then
  begin
    FMenuReattach.Caption := TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugReattach);
    Exit;
  end;
  FMenuReattach.Caption := TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachCommand,
    [TAtlasDebugReattachSlot.Get.NameOf(mTarget)]);
end;

class procedure TAtlasIdeDebugReattach.Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FRegistry := ARegistry;
  if FHandler = nil then
  begin
    FHandler := THandler.Create;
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
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
  InstallMenu;
end;

class procedure TAtlasIdeDebugReattach.Release;
begin
  // Regel 3 der Module: Nach dem Abmelden erreicht nichts mehr das Modul (Thread, Zeitgeber, Menü, Statusfeld).
  StopWaiter;
  HideStatus;
  RemoveMenu;
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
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
  FMenuGroup := '';
end;

class function TAtlasIdeDebugReattach.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class function TAtlasIdeDebugReattach.LastTarget: string;
begin
  Result := TAtlasDebugReattachSlot.Get.LastOf(History.Items(TAtlasIdeFiles.GroupFile));
end;

class procedure TAtlasIdeDebugReattach.Execute;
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
  case TAtlasDebugReattachSlot.Get.Decide(mTarget,
    TAtlasDebugReattachSlot.Get.Named(TAtlasDebugReattachSlot.Get.NameOf(mTarget), True), mCandidates) of
    TAtlasReattachDecision.Attach:
      AttachTo(mCandidates[0].Pid, mCandidates[0].Name);
    TAtlasReattachDecision.Choose:
      begin
        mChosen := TAtlasProcessChoiceDialog.Execute(TAtlasDebugReattachSlot.Get.NameOf(mTarget), mCandidates);
        if mChosen >= 0 then
        begin
          AttachTo(mCandidates[mChosen].Pid, mCandidates[mChosen].Name);
        end;
      end;
    TAtlasReattachDecision.Wait:
      OfferWait(mTarget);
  end;
end;

class procedure TAtlasIdeDebugReattach.WaitForStart;
var
  mDialog: TOpenDialog;
  mDefault: string;
begin
  mDefault := TAtlasDebugReattachSlot.Get.DefaultExe(LastTarget, ProjectTarget);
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

class procedure TAtlasIdeDebugReattach.WaitFor(const APath: string);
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
  FWaiter := TAtlasIdeReattachWaiter.Create(APath, TAtlasDebuggerSettings.Current.DebugReattachWaitIntervalMs,
    procedure(APid: Cardinal)
    begin
      TAtlasIdeDebugReattach.Found(mGeneration, APid);
    end);
  ShowStatus(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachWaiting, [TAtlasDebugReattachSlot.Get.NameOf(APath)]),
    TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachWaitingSummary, [TAtlasDebugReattachSlot.Get.NameOf(APath)]),
    TAtlasIdeDebugReattach.CancelWait);
end;

class procedure TAtlasIdeDebugReattach.CancelWait;
begin
  if not Waiting then
  begin
    Exit;
  end;
  StopWaiter;
  HideStatus;
  Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.ReattachStopped, [TAtlasDebugReattachSlot.Get.NameOf(FWaitTarget)]));
end;

class function TAtlasIdeDebugReattach.Waiting: Boolean;
begin
  Result := FWaiter <> nil;
end;

end.
