/// <summary>Update installieren in der IDE: Vorbereitung im Hintergrund, Auswahl der Module, Installation beim
/// Schließen.</summary>
/// <remarks>
/// Update installieren in der IDE (#1519), gesteuert von TAtlasIdeUpdates:
/// - Prepare startet „AtlasUpdate.exe prepare“ unsichtbar (ohne Konsole);
///   ein Takt liest state.json, bis das Update bereit oder gescheitert ist,
///   und meldet den Stand für die Zeile „Version“. Danach eine Zeile in der
///   Meldungsansicht. Der Stand eines früheren Laufs wird vor dem Start
///   gelöscht, damit der Takt ihn nicht für den neuen hält. Wartet „prepare“
///   auf die Bestätigung, aus dem Quelltext zu bauen, sagt die Zeile, wo
///   man entscheidet; ein gebautes Update nennt, dass es nicht an den
///   Herausgeber gebunden ist.
/// - ApplyOnExit startet beim Schließen der IDE „apply“ aus dem
///   vorbereiteten Ordner (die neue AtlasUpdate.exe) in einer sichtbaren
///   Konsole; sie wartet, bis die IDE beendet ist.
/// - ReportOutcome meldet beim nächsten Start result.json und räumt die
///   Ordner alter Updates weg.
/// - Discard löscht ein vorbereitetes Update, Choose speichert die Auswahl
///   der Module in state.json.
/// Läuft beim Entladen noch eine Vorbereitung, läuft sie zu Ende; das Ergebnis
/// liest der nächste Start.</remarks>
unit Atlas.IDE.Base.Platform.Updates.Install;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.Text.UpdateRun,
  Atlas.Plugin.Updates.Install;

type
  TAtlasIdeUpdateInstaller = class(TComponent)
  public const
    cPollMs = 1000;
  private
    FEnvironment: TAtlasUpdateEnvironment;
    FRoot: string;
    FProcess: THandle;
    FPreparing: string;
    FTimer: TTimer;
    FOnChange: TProc;
    FOnMessage: TProc<string>;
    FOnLog: TProc<string>;
    /// <summary>Takt: liest den Stand der Vorbereitung, bis sie fertig oder gescheitert ist.</summary>
    procedure Poll(Sender: TObject);
    /// <summary>Vorbereitung fertig: Warnungen protokollieren und den Stand AStage melden.</summary>
    procedure Prepared(const AStage: TUpdateStage);
    /// <summary>Hält den Takt an und schließt das Handle des Prozesses.</summary>
    procedure ClosePreparation;
    /// <summary>Startet AExe mit AArgs, sichtbar mit AVisible; 0, wenn das scheitert.</summary>
    function Launch(const AExe: string; const AArgs: TUpdateArguments; AVisible: Boolean): THandle;
    /// <summary>Meldet AText im Meldungsfenster.</summary>
    procedure Say(const AText: string);
    /// <summary>Löscht den Ordner ADir; gesperrte Dateien beim nächsten Start.</summary>
    procedure DeleteFolder(const ADir: string);
    /// <summary>Gibt AText an das Protokoll.</summary>
    procedure Log(const AText: string);
    /// <summary>Pfad der Datei state.json zur Version AVersion.</summary>
    function StateFile(const AVersion: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>AMessage: Meldungsansicht; ALog: Plugin-Protokoll; AChange: Stand geändert (Zeile „Version“).
    /// </summary>
    procedure Start(const AEnvironment: TAtlasUpdateEnvironment; const ARoot: string; const AMessage,
      ALog: TProc<string>; const AChange: TProc);
    /// <summary>Grund, warum das Plugin nicht selbst installiert; None, wenn es darf.</summary>
    function Blocked: TAtlasUpdateBlock;
    /// <summary>Stand der Vorbereitung von AVersion; False ohne.</summary>
    function TryStage(const AVersion: string; out AStage: TUpdateStage): Boolean;
    /// <summary>True, solange eine Vorbereitung läuft.</summary>
    function Preparing: Boolean;
    /// <summary>AAllowSource: Bauen aus dem Quelltext bestätigt (sonst wartet „prepare“ auf die Bestätigung).
    /// </summary>
    procedure Prepare(const AVersion, AManifestUrl, ANewModules: string; AAllowSource: Boolean);
    /// <summary>Schreibt die gewählten Module AChosen in den Stand der vorbereiteten Version AVersion.</summary>
    procedure Choose(const AVersion: string; const AChosen: TArray<string>);
    /// <summary>Verwirft die vorbereitete Version AVersion; nicht die gerade laufende.</summary>
    procedure Discard(const AVersion: string);
    /// <summary>Beim Schließen der IDE: „apply“ starten, wenn AVersion bereit ist.</summary>
    procedure ApplyOnExit(const AVersion: string);
    /// <summary>Ergebnis des letzten „apply“ melden; danach result.json und Ordner alter Updates weg.</summary>
    procedure ReportOutcome;
    /// <summary>Lässt die Vorbereitung laufen, gibt aber Handle, Takt und Rückrufe frei.</summary>
    procedure Stop;
    /// <summary>Umgebung des Plugins für die Installation.</summary>
    property Environment: TAtlasUpdateEnvironment read FEnvironment;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Atlas.Text.Updates,
  Atlas.Text.CommandLine,
  Atlas.WinBase.Process,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Updates.Strings,
  Atlas.IDE.Base.Platform.Updates.Texts,
  Atlas.Plugin.Notifications.MessageSink;

/// <summary>Hinweis für ein aus dem Quelltext gebautes Update (nicht an den Herausgeber gebunden); sonst ''.</summary>
function SourceNote(const AStage: TUpdateStage): string;
begin
  Result := '';
  if AStage.FromSource then
  begin
    Result := ' ' + TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesSourceUnbound);
  end;
end;

{ TAtlasIdeUpdateInstaller }

constructor TAtlasIdeUpdateInstaller.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cPollMs;
  FTimer.OnTimer := Poll;
end;

destructor TAtlasIdeUpdateInstaller.Destroy;
begin
  Stop;
  inherited;
end;

procedure TAtlasIdeUpdateInstaller.Poll(Sender: TObject);
var
  mStage: TUpdateStage;
  mExited, mFound: Boolean;
begin
  mExited := WaitForSingleObject(FProcess, 0) = WAIT_OBJECT_0;
  mFound := TryStage(FPreparing, mStage);
  if mExited and not (mFound and TAtlasUpdateInstall.IsFinished(mStage)) then
  begin
    // Beendet ohne fertigen Stand (abgestürzt, beendet): als Fehler melden.
    mStage.Version := FPreparing;
    mStage.Phase := TUpdatePhase.Failed;
    mStage.Error := TUpdateErrors.cUnexpected;
  end;
  if mExited or TAtlasUpdateInstall.IsFinished(mStage) then
  begin
    ClosePreparation;
    Prepared(mStage);
  end;
  if Assigned(FOnChange) then
  begin
    FOnChange();
  end;
end;

procedure TAtlasIdeUpdateInstaller.Prepared(const AStage: TUpdateStage);
begin
  if AStage.Warning <> '' then
  begin
    Log('Update ' + AStage.Version + ' warning: ' + AStage.Warning);
  end;
  if TAtlasUpdateInstall.AwaitsSourceConfirmation(AStage) then
  begin
    Log('Update ' + AStage.Version + ': no package for this IDE, building from source needs confirmation');
    Say(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesSourceMessage, [AStage.Version]));
  end
  else if AStage.Phase = TUpdatePhase.Failed then
  begin
    Log('Update ' + AStage.Version + ' not prepared: ' + AStage.Error);
    Say(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesPrepareFailedMessage, [AStage.Version,
      TAtlasUpdateTexts.ErrorText(AStage.Error, AStage.Detail), TUpdateChannels.cReleasesUrl]));
  end
  else if AStage.AskSelection then
  begin
    Log('Update ' + AStage.Version + ' ready, new modules to choose');
    Say(TAtlasUpdateTexts.WithWarning(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesChooseMessage,
      [AStage.Version]) + SourceNote(AStage), AStage.Warning));
  end
  else
  begin
    Log('Update ' + AStage.Version + ' ready');
    Say(TAtlasUpdateTexts.WithWarning(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesPreparedMessage,
      [AStage.Version]) + SourceNote(AStage), AStage.Warning));
  end;
end;

procedure TAtlasIdeUpdateInstaller.ClosePreparation;
begin
  FTimer.Enabled := False;
  if FProcess <> 0 then
  begin
    CloseHandle(FProcess);
  end;
  FProcess := 0;
  FPreparing := '';
end;

function TAtlasIdeUpdateInstaller.Launch(const AExe: string; const AArgs: TUpdateArguments;
  AVisible: Boolean): THandle;
var
  mLaunch: TAtlasProcessLaunch;
  mProcess: TProcessInformation;
begin
  Result := 0;
  // Ohne Standard-Handles: AtlasUpdate erbt nichts.
  mLaunch := TAtlasProcessLaunch.Create(AExe, TTextCommandLine.Quote(AExe) + ' ' + AArgs.CommandLine,
    ExtractFileDir(AExe), 0, 0, 0);
  if AVisible then
  begin
    mLaunch.Flags := CREATE_NEW_CONSOLE;
  end;
  if not TAtlasProcessLauncher.Launch(mLaunch, mProcess) then
  begin
    Log('AtlasUpdate not started: ' + SysErrorMessage(GetLastError));
    Exit;
  end;
  CloseHandle(mProcess.hThread);
  Result := mProcess.hProcess;
end;

procedure TAtlasIdeUpdateInstaller.Say(const AText: string);
begin
  TAtlasMessageSink.Create(FOnMessage).Say(AText);
end;

procedure TAtlasIdeUpdateInstaller.DeleteFolder(const ADir: string);
begin
  // Gesperrte Dateien (Virenscanner, offenes Protokoll): beim nächsten Start wieder versuchen.
  try
    if TDirectory.Exists(ADir) then
    begin
      TDirectory.Delete(ADir, True);
    end;
  except
    on E: Exception do
    begin
      Log('Update folder not deleted: ' + E.ClassName);
    end;
  end;
end;

procedure TAtlasIdeUpdateInstaller.Log(const AText: string);
begin
  TAtlasMessageSink.Create(FOnLog).Say(AText);
end;

function TAtlasIdeUpdateInstaller.StateFile(const AVersion: string): string;
begin
  Result := TUpdateLayout.Join(TAtlasUpdateInstall.StagingDir(FRoot, AVersion), TUpdateLayout.cStateFile);
end;

procedure TAtlasIdeUpdateInstaller.Start(const AEnvironment: TAtlasUpdateEnvironment; const ARoot: string;
  const AMessage, ALog: TProc<string>; const AChange: TProc);
begin
  FEnvironment := AEnvironment;
  FRoot := ARoot;
  FOnMessage := AMessage;
  FOnLog := ALog;
  FOnChange := AChange;
end;

function TAtlasIdeUpdateInstaller.Blocked: TAtlasUpdateBlock;
begin
  Result := TAtlasUpdateInstall.Blocked(FEnvironment);
end;

function TAtlasIdeUpdateInstaller.TryStage(const AVersion: string; out AStage: TUpdateStage): Boolean;
var
  mText: string;
begin
  AStage := Default(TUpdateStage);
  Result := (AVersion <> '') and TAtlasDataFile.TryRead(StateFile(AVersion), mText);
  if Result then
  begin
    AStage := TUpdateStage.FromJson(mText);
    // Ein anderer Stand im Ordner (von Hand kopiert, halb geschrieben) gilt nicht.
    Result := AStage.Version = AVersion;
  end;
end;

function TAtlasIdeUpdateInstaller.Preparing: Boolean;
begin
  Result := FProcess <> 0;
end;

procedure TAtlasIdeUpdateInstaller.Prepare(const AVersion, AManifestUrl, ANewModules: string; AAllowSource: Boolean);
var
  mArgs: TUpdateArguments;
begin
  if Preparing or (Blocked <> TAtlasUpdateBlock.None) then
  begin
    Exit;
  end;
  // Ein fertiger oder gescheiterter Stand eines früheren Laufs gälte im ersten Takt als Ergebnis des neuen,
  // solange AtlasUpdate.exe noch nicht geschrieben hat.
  if FileExists(StateFile(AVersion)) and not System.SysUtils.DeleteFile(StateFile(AVersion)) then
  begin
    Log('Update ' + AVersion + ': old state not deleted: ' + SysErrorMessage(GetLastError));
    Say(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesPrepareFailedMessage, [AVersion,
      TAtlasUpdateTexts.ErrorText(TUpdateErrors.cLocked, TUpdateLayout.cStateFile), TUpdateChannels.cReleasesUrl]));
    Exit;
  end;
  mArgs := TAtlasUpdateInstall.PrepareArgs(FEnvironment, FRoot, AVersion, AManifestUrl, ANewModules, AAllowSource);
  FProcess := Launch(TAtlasUpdateInstall.UpdaterOf(FEnvironment.PluginDir), mArgs, False);
  if FProcess = 0 then
  begin
    Say(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesPrepareFailedMessage, [AVersion,
      TAtlasUpdateTexts.ErrorText(TAtlasUpdateInstall.cStartFailed, ''), TUpdateChannels.cReleasesUrl]));
    Exit;
  end;
  FPreparing := AVersion;
  Log('Update ' + AVersion + ': prepare started');
  FTimer.Enabled := True;
end;

procedure TAtlasIdeUpdateInstaller.Choose(const AVersion: string; const AChosen: TArray<string>);
var
  mStage: TUpdateStage;
begin
  if not TryStage(AVersion, mStage) or (mStage.Phase <> TUpdatePhase.Ready) then
  begin
    Exit;
  end;
  TAtlasDataFile.Write(StateFile(AVersion), TAtlasUpdateInstall.Choose(mStage, AChosen).ToJson);
  Log('Update ' + AVersion + ': modules chosen: ' + string.Join(', ', AChosen));
end;

procedure TAtlasIdeUpdateInstaller.Discard(const AVersion: string);
begin
  if (AVersion = '') or (AVersion = FPreparing) then
  begin
    Exit;
  end;
  DeleteFolder(TAtlasUpdateInstall.StagingDir(FRoot, AVersion));
  Log('Update ' + AVersion + ': discarded');
end;

procedure TAtlasIdeUpdateInstaller.ApplyOnExit(const AVersion: string);
var
  mStage: TUpdateStage;
  mExe: string;
  mProcess: THandle;
begin
  if (Blocked <> TAtlasUpdateBlock.None) or not TryStage(AVersion, mStage) or
    (mStage.Phase <> TUpdatePhase.Ready) or (TUpdateVersions.Compare(AVersion, FEnvironment.Installed) <= 0) then
  begin
    Exit;
  end;
  // Die neue AtlasUpdate.exe aus dem vorbereiteten Ordner: Die alte im Atlas-Ordner wird dabei ersetzt.
  mExe := mStage.Updater;
  if (mExe = '') or not FileExists(mExe) then
  begin
    mExe := TAtlasUpdateInstall.UpdaterOf(FEnvironment.PluginDir);
  end;
  mProcess := Launch(mExe, TAtlasUpdateInstall.ApplyArgs(FEnvironment, FRoot, mStage, GetCurrentProcessId), True);
  if mProcess <> 0 then
  begin
    CloseHandle(mProcess);
    Log('Update ' + AVersion + ': apply started for after exit');
  end;
end;

procedure TAtlasIdeUpdateInstaller.ReportOutcome;
var
  mFile, mText, mDir, mName: string;
  mOutcome: TUpdateOutcome;
begin
  mFile := TUpdateLayout.Join(FRoot, TUpdateLayout.cResultFile);
  if TAtlasDataFile.TryRead(mFile, mText) then
  begin
    mOutcome := TUpdateOutcome.FromJson(mText);
    Log('Update ' + mOutcome.Version + ': ' + TUpdateNames.OutcomeName(mOutcome.Kind) + ' ' + mOutcome.Reason);
    Say(TAtlasUpdateTexts.OutcomeText(mOutcome));
    System.SysUtils.DeleteFile(mFile);
  end;
  if not TDirectory.Exists(FRoot) then
  begin
    Exit;
  end;
  // Ordner eingespielter und älterer Updates; ein neueres bleibt für das nächste Schließen.
  for mDir in TDirectory.GetDirectories(FRoot) do
  begin
    mName := ExtractFileName(mDir);
    if TUpdateVersions.IsValidVersion(mName) and (TUpdateVersions.Compare(mName, FEnvironment.Installed) <= 0) then
    begin
      DeleteFolder(mDir);
    end;
  end;
end;

procedure TAtlasIdeUpdateInstaller.Stop;
begin
  // Die Vorbereitung läuft weiter; nur das Handle und der Takt gehören dem Plugin.
  ClosePreparation;
  FOnChange := nil;
  FOnMessage := nil;
  FOnLog := nil;
end;

end.
