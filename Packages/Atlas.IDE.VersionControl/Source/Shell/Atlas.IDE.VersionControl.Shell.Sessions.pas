/// <summary>Arbeitssitzung je Branch in der IDE starten und anhalten: Takt, Ablage, Editor, Hinweis und
/// Versionsverwaltung.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513): setzt Ablauf (Sessions.Providers.Flow), Beobachtung des Branchs, Editor und
/// Hinweis zusammen.
/// - Alle fünf Sekunden nimmt Atlas den Stand des Editors auf und fragt im Hintergrund nach dem Branch; ein Prozess
///   läuft nur, wenn sich an den Verwaltungsdaten von Git oder SVN etwas geändert hat.
/// - Die Sitzungen liegen unter %LOCALAPPDATA%\Atlas\Sessions, nie im Repository.
/// - Wiederhergestellt wird über die Warteschlange des Hauptthreads, nie in einer Meldung der IDE. Ist gerade ein
///   modaler Dialog offen oder läuft ein Compile, wartet es wie der ganze Takt, bis die IDE Ruhe hat.
/// Abgeschaltet mit vcs.sessionPerBranch = off: kein Takt, kein Speichern; die Dateien bleiben liegen.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Sessions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet die Arbeitssitzung je Branch und führt ihre Befehle aus.</summary>
  TAtlasVcsShellSessions = class
  public
    /// <summary>Soll es die Sitzungen in der Stufe ALevel geben (normaler Betrieb, vcs.sessionPerBranch nicht
    /// off)?</summary>
    class function Wanted(ALevel: TAtlasSafeLevel): Boolean; static;
    /// <summary>Laufen die Sitzungen?</summary>
    class function Started: Boolean; static;
    /// <summary>Beginnt mit dem Takt über den Dienst AVcs; AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    class procedure Start(const AVcs: IAtlasVcsService; const AMessage: TProc<string>); static;
    /// <summary>Speichert die Sitzung des jetzigen Branchs und hält alles an.</summary>
    class procedure Stop; static;
    /// <summary>Geänderte Einstellungen: Der nächste Takt sucht die Arbeitskopie neu, etwa nach dem Eintragen von
    /// git.exe oder dem Ausschalten der Versionsverwaltung.</summary>
    class procedure ApplySettings; static;
    /// <summary>Befehl „Sitzung des Branchs speichern“.</summary>
    class procedure SaveNow; static;
    /// <summary>Befehl „Sitzung des Branchs wiederherstellen“.</summary>
    class procedure RestoreNow; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Text.AppData,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Theme.Style,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Vcl.Compile.Progress,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Contract.BranchWatch,
  Atlas.IDE.VersionControl.Sessions.Contract.Flow,
  Atlas.IDE.VersionControl.Sessions.Providers.Flow,
  Atlas.IDE.VersionControl.Sessions.Providers.Plan,
  Atlas.IDE.VersionControl.Sessions.Providers.Store,
  Atlas.IDE.VersionControl.Sessions.Providers.BranchWatch,
  Atlas.IDE.VersionControl.Sessions.Hosting.Editor,
  Atlas.IDE.VersionControl.Sessions.Hosting.Notice,
  Atlas.IDE.VersionControl.Sessions.Hosting.Texts,
  Atlas.IDE.VersionControl.Shell.Ide;

const
  /// <summary>Takt in Millisekunden.</summary>
  cTickMs = 5000;

type
  /// <summary>Laufende Sitzungen mit allen Teilen; gehört dem Teil der Feature-Tabelle.</summary>
  TRunningSessions = class
  private
    FVcs: IAtlasVcsService;
    FMessage: TProc<string>;
    FEditor: TAtlasBranchSessionEditor;
    FNotice: TAtlasBranchSessionNotice;
    FFlow: IAtlasBranchSessionFlow;
    FWatch: IAtlasBranchSessionWatch;
    FTimer: TTimer;
    /// <summary>Zugänge des Ablaufs.</summary>
    function FlowServices: TAtlasBranchSessionServices;
    /// <summary>Zugänge der Beobachtung.</summary>
    function WatchServices: TAtlasBranchWatchServices;
    /// <summary>Zugänge des Hinweises.</summary>
    function NoticeServices: TAtlasBranchSessionNoticeServices;
    /// <summary>Nachricht an den Benutzer: das Angebot als Hinweis, alles andere als Zeile.</summary>
    procedure Tell(ANews: TAtlasBranchSessionNews);
    /// <summary>Stellt ASession im Editor her und schließt, was nicht dazugehört; liefert die Zahl der offenen Dateien
    /// der Sitzung.</summary>
    function Open(ASession: TAtlasBranchSession): Integer;
    /// <summary>Zeitgeber: ein Takt, abgesichert.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>Alle Teile über den Dienst AVcs; der Takt läuft.</summary>
    constructor Create(const AVcs: IAtlasVcsService; const AMessage: TProc<string>);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Hat die IDE Ruhe: Wartendes öffnen und zeigen, Stand aufnehmen und nach dem Branch fragen.</summary>
    procedure Tick;
    /// <summary>Öffnet eine wartende Sitzung, wenn die IDE Ruhe hat; sonst versucht es der nächste Takt.</summary>
    procedure OpenWaiting;
    /// <summary>Arbeitskopie im nächsten Takt neu suchen.</summary>
    procedure ProviderChanged;
    /// <summary>Künftig ohne Rückfrage, und gleich jetzt wiederherstellen.</summary>
    procedure AlwaysRestore;
    /// <summary>Ablauf für die Befehle.</summary>
    property Flow: IAtlasBranchSessionFlow read FFlow;
  end;

var
  /// <summary>nil, solange der Teil steht.</summary>
  GRunning: TRunningSessions;

/// <summary>Entscheidungen zu den Sitzungen.</summary>
function Plan: IAtlasBranchSessionPlan;
begin
  Result := TAtlasBranchSessionPlanProvider.Create;
end;

function CurrentMode: TAtlasBranchSessionMode;
begin
  Result := Plan.ModeOf(TAtlasSettings.Current.VcsSessionPerBranch);
end;

/// <summary>Liegt die IDE vorn?</summary>
function IdeActive: Boolean;
begin
  Result := Application.Active;
end;

/// <summary>Auftrag für die Warteschlange: die wartende Sitzung öffnen, wenn der Teil dann noch läuft.</summary>
procedure OpenQueued;
begin
  if GRunning <> nil then
  begin
    GRunning.OpenWaiting;
  end;
end;

/// <summary>Öffnet die wartende Sitzung nach der laufenden Meldung.</summary>
procedure OpenAfterwards;
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Files, OpenQueued);
end;

{ TRunningSessions }

constructor TRunningSessions.Create(const AVcs: IAtlasVcsService; const AMessage: TProc<string>);
begin
  inherited Create;
  FVcs := AVcs;
  FMessage := AMessage;
  FEditor := TAtlasBranchSessionEditor.Create;
  FNotice := TAtlasBranchSessionNotice.Create(NoticeServices);
  FFlow := TAtlasBranchSessionFlow.Create(FlowServices);
  FWatch := TAtlasBranchSessionWatch.Create(WatchServices);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TRunningSessions.Destroy;
begin
  // Zuerst Takt und Beobachtung: Danach kommt keine Antwort mehr (Regel 3).
  FTimer.Free;
  FWatch := nil;
  FFlow.Leave;
  FFlow := nil;
  FNotice.Free;
  FEditor.Free;
  inherited Destroy;
end;

function TRunningSessions.FlowServices: TAtlasBranchSessionServices;
begin
  Result.Store := TAtlasBranchSessionStore.Create(TPath.Combine(TAppData.Local, 'Atlas'));
  Result.Mode := CurrentMode;
  Result.Capture := FEditor.Capture;
  Result.Arrived := FEditor.Arrived;
  Result.AwaitQuiet := OpenAfterwards;
  Result.Restore := Open;
  Result.Exists := TAtlasBranchSessionEditor.CanOpen;
  Result.Tell := Tell;
end;

function TRunningSessions.WatchServices: TAtlasBranchWatchServices;
begin
  Result.Group := TAtlasVcsShellIde.GroupKey;
  Result.VcsFor :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := FVcs.ForFolder(AFolder, 0);
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FVcs.Run(AWork, ADone);
    end;
  Result.Look :=
    procedure(AGroup: string)
    begin
      FFlow.Look(AGroup);
      FNotice.BranchIs(FFlow.Branch);
    end;
  Result.Found :=
    procedure(const AGroup: string; AHasRepository: Boolean; const ABranch: string)
    begin
      FFlow.Found(AGroup, AHasRepository, ABranch);
      FNotice.BranchIs(FFlow.Branch);
    end;
end;

function TRunningSessions.NoticeServices: TAtlasBranchSessionNoticeServices;
begin
  Result.Colors := TAtlasIdeStyle.Colors;
  Result.Active := IdeActive;
  Result.Restore :=
    procedure
    begin
      FFlow.RestoreNow;
    end;
  Result.Always := AlwaysRestore;
end;

procedure TRunningSessions.Tell(ANews: TAtlasBranchSessionNews);
begin
  if ANews.Kind = TAtlasBranchSessionNewsKind.Offer then
  begin
    FNotice.Offer(ANews);
  end
  else
  begin
    // Wer die Sitzung selbst gespeichert oder wiederhergestellt hat, braucht das Angebot nicht mehr.
    FNotice.Dismiss;
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasBranchSessionTexts.NewsText(ANews));
    end;
  end;
end;

procedure TRunningSessions.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Files, Tick);
end;

procedure TRunningSessions.Tick;
begin
  if not TAtlasIdeCompilerProgress.Busy then
  begin
    FFlow.OpenWaiting;
    FNotice.ShowWaiting;
    FWatch.Tick;
  end;
end;

procedure TRunningSessions.OpenWaiting;
begin
  if not TAtlasIdeCompilerProgress.Busy then
  begin
    FFlow.OpenWaiting;
  end;
end;

procedure TRunningSessions.ProviderChanged;
begin
  FWatch.Reset;
end;

function TRunningSessions.Open(ASession: TAtlasBranchSession): Integer;
begin
  Result := FEditor.Open(ASession, Plan.Obsolete(FEditor.OpenFiles, ASession));
end;

procedure TRunningSessions.AlwaysRestore;
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.VcsSessionPerBranch := Plan.TextOf(TAtlasBranchSessionMode.Auto);
  TAtlasSettings.Update(mNext);
  FFlow.RestoreNow;
end;

{ TAtlasVcsShellSessions }

class function TAtlasVcsShellSessions.Wanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel = TAtlasSafeLevel.Normal) and (CurrentMode <> TAtlasBranchSessionMode.Off);
end;

class function TAtlasVcsShellSessions.Started: Boolean;
begin
  Result := GRunning <> nil;
end;

class procedure TAtlasVcsShellSessions.Start(const AVcs: IAtlasVcsService; const AMessage: TProc<string>);
begin
  if GRunning = nil then
  begin
    GRunning := TRunningSessions.Create(AVcs, AMessage);
    GRunning.Tick;
  end;
end;

class procedure TAtlasVcsShellSessions.Stop;
begin
  FreeAndNil(GRunning);
end;

class procedure TAtlasVcsShellSessions.ApplySettings;
begin
  if GRunning <> nil then
  begin
    GRunning.ProviderChanged;
  end;
end;

class procedure TAtlasVcsShellSessions.SaveNow;
begin
  if GRunning <> nil then
  begin
    GRunning.Flow.SaveNow;
  end;
end;

class procedure TAtlasVcsShellSessions.RestoreNow;
begin
  if GRunning <> nil then
  begin
    GRunning.Flow.RestoreNow;
  end;
end;

end.
