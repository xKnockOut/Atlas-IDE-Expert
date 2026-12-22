/// <summary>Arbeitssitzung je Branch in der IDE starten und anhalten: Takt, Ablage, Editor, Hinweis und
/// Versionsverwaltung.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513): setzt Ablauf (Sessions.Flow), Beobachtung des Branchs, Editor und Hinweis zusammen.
/// - Alle fünf Sekunden nimmt Atlas den Stand des Editors auf und fragt im Hintergrund nach dem Branch; ein Prozess
///   läuft nur, wenn sich an den Verwaltungsdaten von Git oder SVN etwas geändert hat.
/// - Die Sitzungen liegen unter %LOCALAPPDATA%\Atlas\Sessions, nie im Repository.
/// - Wiederhergestellt wird über die Warteschlange des Hauptthreads, nie in einer Meldung der IDE.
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
  Atlas.Text.AppData,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Theme.Style,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Flow,
  Atlas.IDE.VersionControl.Sessions.Plan,
  Atlas.IDE.VersionControl.Sessions.Providers.Store,
  Atlas.IDE.VersionControl.Sessions.Hosting.BranchWatch,
  Atlas.IDE.VersionControl.Sessions.Hosting.Editor,
  Atlas.IDE.VersionControl.Sessions.Hosting.Notice,
  Atlas.IDE.VersionControl.Sessions.Hosting.Texts,
  Atlas.IDE.VersionControl.Shell.Ide;

const
  /// <summary>Takt in Millisekunden.</summary>
  cTickMs = 5000;
  /// <summary>Wert von vcs.sessionPerBranch für „Immer automatisch“.</summary>
  cModeAuto = 'auto';

type
  /// <summary>Laufende Sitzungen mit allen Teilen; gehört dem Teil der Feature-Tabelle.</summary>
  TRunningSessions = class
  private
    FVcs: IAtlasVcsService;
    FMessage: TProc<string>;
    FEditor: TAtlasBranchSessionEditor;
    FNotice: TAtlasBranchSessionNotice;
    FFlow: TAtlasBranchSessionFlow;
    FWatch: TAtlasBranchSessionWatch;
    FTimer: TTimer;
    /// <summary>Zugänge des Ablaufs.</summary>
    function FlowServices: TAtlasBranchSessionServices;
    /// <summary>Zugänge der Beobachtung.</summary>
    function WatchServices: TAtlasBranchWatchServices;
    /// <summary>Zugänge des Hinweises.</summary>
    function NoticeServices: TAtlasBranchSessionNoticeServices;
    /// <summary>Nachricht an den Benutzer: das Angebot als Hinweis, alles andere als Zeile.</summary>
    procedure Tell(ANews: TAtlasBranchSessionNews);
    /// <summary>Zeitgeber: ein Takt, abgesichert.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>Alle Teile über den Dienst AVcs; der Takt läuft.</summary>
    constructor Create(const AVcs: IAtlasVcsService; const AMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Stand aufnehmen und nach dem Branch fragen.</summary>
    procedure Tick;
    /// <summary>Stellt ASession im Editor her und schließt, was nicht dazugehört.</summary>
    procedure Open(const ASession: TAtlasBranchSession);
    /// <summary>Künftig ohne Rückfrage, und gleich jetzt wiederherstellen.</summary>
    procedure AlwaysRestore;
    /// <summary>Ablauf für die Befehle.</summary>
    property Flow: TAtlasBranchSessionFlow read FFlow;
  end;

var
  /// <summary>nil, solange der Teil steht.</summary>
  GRunning: TRunningSessions;

function CurrentMode: TAtlasBranchSessionMode;
begin
  Result := TAtlasBranchSessionPlan.ModeOf(TAtlasSettings.Current.VcsSessionPerBranch);
end;

function FileThere(const AFileName: string): Boolean;
begin
  Result := FileExists(AFileName);
end;

/// <summary>Auftrag für die Warteschlange: ASession herstellen, wenn der Teil dann noch läuft.</summary>
function OpenLater(const ASession: TAtlasBranchSession): TThreadProcedure;
var
  mSession: TAtlasBranchSession;
begin
  mSession := ASession;
  Result :=
    procedure
    begin
      if GRunning <> nil then
      begin
        GRunning.Open(mSession);
      end;
    end;
end;

procedure Restore(ASession: TAtlasBranchSession);
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Files, OpenLater(ASession));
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
  FWatch.Free;
  FFlow.Leave;
  FFlow.Free;
  FNotice.Free;
  FEditor.Free;
  inherited Destroy;
end;

function TRunningSessions.FlowServices: TAtlasBranchSessionServices;
begin
  Result.Store := TAtlasBranchSessionStore.Create(TPath.Combine(TAppData.Local, 'Atlas'));
  Result.Mode := CurrentMode;
  Result.Capture := FEditor.Capture;
  Result.Restore := Restore;
  Result.Exists := FileThere;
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
  FWatch.Tick;
end;

procedure TRunningSessions.Open(const ASession: TAtlasBranchSession);
begin
  FEditor.Open(ASession, TAtlasBranchSessionPlan.Obsolete(FEditor.OpenFiles, ASession));
end;

procedure TRunningSessions.AlwaysRestore;
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.VcsSessionPerBranch := cModeAuto;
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
