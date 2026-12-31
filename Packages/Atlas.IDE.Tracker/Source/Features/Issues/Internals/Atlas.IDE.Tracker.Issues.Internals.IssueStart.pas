/// <summary>„Beginnen“ und „Beenden“ von „Meine Issues“: Warnungen, Branch, Sprint, Tracker, Commit-Hook.</summary>
/// <remarks>
/// „Beginnen“ und „Beenden“ von „Meine Issues“ (#765, aus
/// Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues gelöst, #1455):
/// - Warnung beim Beginnen (#1279, issues.warnBlocked): vorher liest die
///   Vorschau die Verknüpfungen; ist ein „hängt ab von“-Issue offen, fragt
///   Atlas mit „Trotzdem beginnen“ und „ATL-129 ansehen“. Bis zur Antwort kann
///   der Benutzer ein anderes Projekt bedienen: Das Projekt steht mit dem Klick
///   fest, danach liest keine Routine das gewählte neu.
/// - Git legt den Branch nach Muster von der Basis an (main, sonst master) und
///   checkt ihn aus, SVN kopiert ^/trunk nach ^/branches/&lt;Name&gt;; ein
///   vorhandener Branch wird nur ausgecheckt. Fehlt der Branch noch, zeigt
///   Atlas mit vcs.branch.confirm den Dialog „Branch anlegen“ (#1288); ohne
///   Dialog gelten vcs.branch.git.* (#1289). Bei lokalen Änderungen fragt Atlas
///   vorher. Mit worktree gilt das Issue für das Projekt im neuen Ordner.
/// - Danach Git-Hook für das Präfix (nach Zustimmung), Tracker nachführen
///   (#1266) und das Projekt öffnen.
/// - Sprint (#2128, issues.sprintOnStart): Mit Tracker nachführen und einem
///   laufenden Sprint des Boards im Zwischenspeicher (Sprint-Kachel, sonst
///   Board), in dem das Issue fehlt, fragt „Beginnen“ vorher (ask) bzw. nimmt
///   ohne Frage auf (always); Abbrechen bricht das Beginnen ab. Aufgenommen
///   wird mit dem Nachführen; danach laden Board und Sprint-Kachel neu.
/// - „Beenden“: zuerst die Prüfung mit ihrem Dialog (#2053, issues.finishCheck,
///   Atlas.IDE.Tracker.Issues.Internals.IdeFinish); ihre Antwort ersetzt die Rückfrage.
///   Dann mit issues.syncState der Dialog „ATL-123 beenden“, sonst ohne
///   Prüfung die Rückfrage; danach die Zeiterfassung (#1267) und die Prüfung
///   der Merge-Risiken in der Versionsverwaltung (#3637, vcs.mergeRisks).
/// - „Weiterarbeiten“ an einem wieder geöffneten Issue (#2127): wie
///   „Beginnen“, aber auf dem gemerkten Branch statt nach Muster, ohne Warnung
///   und ohne den Tracker nachzuführen (der Zustand kam von dort); fehlt der
///   Branch, fragt Atlas, ob er neu angelegt werden soll. Danach den
///   Arbeitsstand ohne Rückfrage wiederherstellen (IAtlasIssueWork.Restore).
/// - Verknüpfter Branch (#2138, issues.github.linkBranch, nur Git und GitHub):
///   Fehlt der Branch noch, legt GitHub ihn an und verknüpft ihn mit dem Issue
///   (bzw. nennt den schon verknüpften); danach Abruf und Auschecken mit
///   Upstream, ohne den Dialog „Branch anlegen“. Gibt es ihn schon, fehlt das
///   Recht oder zeigt origin woandershin, der lokale Weg wie bisher; eine Zeile
///   in den Meldungen sagt, was geschah (TAtlasLinkedStart).
/// - Weitere Arbeitskopien (#3410, issues.projects[].paths ab dem zweiten
///   Eintrag): Steht die Haupt-Arbeitskopie danach auf dem Branch, bekommen sie
///   denselben (TAtlasMyIssues.Follow, ohne Dialog); je Arbeitskopie eine Zeile
///   in den Meldungen.
/// Arbeit mit der Versionsverwaltung im Hintergrund (TAtlasTrackerVcs.Create(FContext.Environment.Views).Run), Dialoge
/// im Hauptthread. Protokoll anonym: Art und Ergebnis.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueStart;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.StartPlan,
  Atlas.IDE.Tracker.Issues.Internals.IssueFinish,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IdeLinkedStart,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices,
  Atlas.IDE.Tracker.Issues.Internals.IssuesStatus,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Vcs;

type
  /// <summary>Ein „Beginnen“ vom Prüfen der Arbeitskopie bis zum Ergebnis.</summary>
  TAtlasIssueStartJob = record
    /// <summary>Versionsverwaltung, auch für den Hintergrund.</summary>
    Vcs: TAtlasTrackerVcs;
    Project: string;
    /// <summary>Haupt-Arbeitskopie (#1926): erster Pfad aus issues.projects, sonst Ordner des Projekts.</summary>
    Folder: string;
    Issue: TAtlasTrackerIssue;
    /// <summary>Plan, lokale Änderungen, Stand, Wahl im Dialog, gemerkter Branch (#2127); die Entscheidungen
    /// darüber stehen in Atlas.IDE.Tracker.Issues.Internals.StartPlan (TAtlasIssueStartState).</summary>
    State: TAtlasIssueStartState;
    Outcome: TAtlasIssueStartResult;
    /// <summary>In diesen Sprint aufnehmen (#2128); nicht gesetzt = keiner.</summary>
    Sprint: TAtlasTrackerSprintRef;
    /// <summary>Verknüpfter Branch (#2138): Tracker, Ziel und Transport; nicht Active = aus.</summary>
    Link: TAtlasIdeLinkSetup;
    /// <summary>Was mit dem verknüpften Branch geschah; Outcome None = nicht versucht.</summary>
    Linked: TAtlasIdeLinkedResult;
    /// <summary>#3410: Alle Arbeitskopien des Tracker-Projekts (issues.projects[].paths, Haupt zuerst); die
    /// weiteren bekommen den Branch mit.</summary>
    Others: TArray<string>;
    /// <summary>Einstellungen aus Inspect, für die Pläne der weiteren Arbeitskopien.</summary>
    Options: TAtlasIssuesOptions;
    /// <summary>#3410: Ergebnis je weiterer Arbeitskopie; leer, wenn keine folgte.</summary>
    Followed: TArray<TAtlasIssueFollowResult>;
    /// <summary>Im Hintergrund: Art der Versionsverwaltung, Plan, lokale Änderungen und Stand.</summary>
    procedure Inspect(const AOptions: TAtlasIssuesOptions);
    /// <summary>Im Hintergrund: Plan bzw. Request ausführen; im worktree Hook-Ordner des neuen Ordners.</summary>
    procedure Execute;
    /// <summary>Im Hintergrund: verknüpften Branch anlegen bzw. finden und auschecken; True, wenn Outcome steht.
    /// </summary>
    function StartLinked: Boolean;
    /// <summary>Im Hintergrund (#3410): weitere Arbeitskopien auf denselben Branch bringen, wenn die
    /// Haupt-Arbeitskopie dort steht.</summary>
    procedure FollowOthers;
  end;

  /// <summary>Das aktuelle Issue eines Projekts mit allem, was das Beenden braucht.</summary>
  TAtlasIssueEnding = record
    /// <summary>Projekt des Issues.</summary>
    Project: string;
    /// <summary>Branch des Projekts.</summary>
    Branch: string;
    /// <summary>Gemerkter Zustand des Projekts.</summary>
    State: TAtlasIssuesState;
    /// <summary>Tracker des Projekts.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Das aktuelle Issue.</summary>
    Issue: TAtlasActiveIssue;
  end;

  TAtlasIdeIssueStart = class
  private
    FContext: TAtlasIdeIssuesContext;
    FServices: TAtlasIdeIssuesServices;
    FStatus: TAtlasIdeIssuesStatus;
    /// <summary>Vor dem Beginnen in AProject blockierende Issues im Hintergrund lesen.</summary>
    procedure CheckBlocked(const AProject: string; const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    /// <summary>Ergebnis der Prüfung: bei Blockern warnen, sonst weiter.</summary>
    procedure Blocked(const AProject: string; const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue;
      AMode: TAtlasIssueStart; AKnown: Boolean; const ADetails: TAtlasTrackerDetails);
    /// <summary>Fehlt das Recht, das Issue im Tracker von AProject zu ändern (#2437)? Dann nichts beginnen und den
    /// Grund melden.</summary>
    function Locked(const AProject: string; const AIssue: TAtlasTrackerIssue): Boolean;
    /// <summary>Nach der Prüfung: Sprint fragen und in AProject beginnen.</summary>
    procedure StartChecked(const AProject: string; const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    /// <summary>Sprint für „Beginnen“ in AProject (#2128): ASprint gesetzt = aufnehmen; False = abgebrochen.</summary>
    function AskSprint(const AProject: string; const AIssue: TAtlasTrackerIssue;
      out ASprint: TAtlasTrackerSprintRef): Boolean;
    /// <summary>Laufender Sprint ohne AKey im Zwischenspeicher von Sprint-Kachel bzw. Board.</summary>
    function CachedSprint(const ATarget: TAtlasTrackerTarget; const AKey: string;
      out ASprint: TAtlasTrackerSprintRef): Boolean;
    /// <summary>Beginnen in AProject als Auftrag; ohne Dialoge der Versionsverwaltung nicht.</summary>
    procedure StartJob(const AProject: string; const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart;
      const AResumeBranch: string; const ASprint: TAtlasTrackerSprintRef);
    /// <summary>Nach dem Nachführen: Board und Sprint-Kachel neu laden.</summary>
    function SprintWritten: TProc;
    /// <summary>„Weiterarbeiten“, Branch fehlt: neu anlegen? (sonst abbrechen)</summary>
    function RecreateGone(const AJob: TAtlasIssueStartJob): Boolean;
    /// <summary>Arbeitskopie für AJob im Hintergrund untersuchen.</summary>
    procedure Inspect(const AJob: TAtlasIssueStartJob; const AOptions: TAtlasIssuesOptions);
    /// <summary>Nicht begonnen: Hinweis zeigen.</summary>
    procedure NotStarted(const AJob: TAtlasIssueStartJob);
    /// <summary>Abgebrochen: Hinweis für AProject zeigen.</summary>
    procedure Cancelled(const AProject: string);
    /// <summary>Untersuchung fertig: Dialog bzw. Vorgabe wählen und ausführen.</summary>
    procedure Prepared(const AJob: TAtlasIssueStartJob);
    /// <summary>Ohne Dialog die Vorgabe wählen; AAsked: ob schon gefragt wurde.</summary>
    class function DefaultChoice(var AJob: TAtlasIssueStartJob; var AAsked: Boolean): Boolean; static;
    /// <summary>Dialog der Versionsverwaltung zeigen, wenn nötig; False bei Abbruch.</summary>
    class function DialogChoice(var AJob: TAtlasIssueStartJob): Boolean; static;
    /// <summary>Bei lokalen Änderungen fragen, sofern noch nicht entschieden.</summary>
    function ConfirmChanges(const AJob: TAtlasIssueStartJob; AAsked: Boolean): Boolean;
    /// <summary>Branch für AJob im Hintergrund anlegen bzw. wechseln.</summary>
    procedure Run(const AJob: TAtlasIssueStartJob);
    /// <summary>Ergebnis ausführen: bei gescheitertem Abruf vom lokalen Stand anbieten, sonst abschließen.</summary>
    procedure Executed(const AJob: TAtlasIssueStartJob);
    /// <summary>Abschluss: Fehler melden, merken, Tracker nachführen, Projekt öffnen.</summary>
    procedure Finished(const AJob: TAtlasIssueStartJob);
    /// <summary>Fehlschlag melden; True, wenn es einen gab.</summary>
    function ReportFailure(const AJob: TAtlasIssueStartJob): Boolean;
    /// <summary>Begonnenes Issue im Zustand des Projekts merken.</summary>
    procedure Remember(const AJob: TAtlasIssueStartJob);
    /// <summary>Tracker nachführen (Zustand, Zuständigkeit); nicht bei „Weiterarbeiten“.</summary>
    procedure Track(const AJob: TAtlasIssueStartJob);
    /// <summary>Je weiterer Arbeitskopie eine Zeile in den Meldungen (#3410).</summary>
    procedure ReportFollowed(const AJob: TAtlasIssueStartJob);
    /// <summary>Danach das Projekt öffnen; im worktree bzw. frischen Checkout nur nach Rückfrage.</summary>
    procedure OpenAfter(const AJob: TAtlasIssueStartJob);
    /// <summary>Commit-Hook einmal je Projekt anbieten; ein fremder bleibt unangetastet.</summary>
    procedure AskHook(var AState: TAtlasIssuesState; const AHooks: string);
    /// <summary>Beendet: AWritten ist der in den Tracker geschriebene Zustand ('' = nicht geändert).</summary>
    procedure EndedLocally(const AProject, ABranch, AKey, AWritten: string; AAbandoned: Boolean);
    /// <summary>Beenden mit Tracker: Dialog zeigen und danach lokal beenden.</summary>
    procedure EndWithTracker(const AProject, ABranch, AKey: string; const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget; const AState: TAtlasIssuesState);
    /// <summary>Aktuelles Issue von AProject; False ohne oder nach Stop.</summary>
    function EndingOf(const AProject: string; out AEnding: TAtlasIssueEnding): Boolean;
    /// <summary>AEnding beenden; AChecked: Der Dialog der Prüfung (#2053) hat schon gefragt.</summary>
    procedure EndNow(const AEnding: TAtlasIssueEnding; AChecked: Boolean);
    /// <summary>Aktuelles Issue, Prüfung und Beenden in AProject; die Entscheidungen dazwischen trifft
    /// TAtlasIssueEndFlow.</summary>
    function EndHooks(const AProject: string): TAtlasIssueEndHooks;
  public
    /// <summary>Über Kontext, Dienste und Zustand der Sitzung.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
      AStatus: TAtlasIdeIssuesStatus);
    /// <summary>„Beginnen“ für AIssue in AProject (Bereich an, kein Beginnen läuft); '' tut nichts.</summary>
    procedure Start(const AProject: string; const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    /// <summary>Das aktuelle Issue beenden: erst die Prüfung (#2053), dann der Dialog mit issues.syncState, sonst
    /// ohne Prüfung die Rückfrage.</summary>
    procedure EndActive;
    /// <summary>„Weiterarbeiten“ an einem wieder geöffneten Issue (#2127) im jetzt gewählten Projekt auf ABranch ('' =
    /// wie „Beginnen“).</summary>
    procedure Resume(const AIssue: TAtlasTrackerIssue; const ABranch: string);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.CommitHook,
  Atlas.IDE.Tracker.Issues.Internals.Links,
  Atlas.IDE.Tracker.Issues.Internals.Workflow,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Internals.IssueWorkLink,
  Atlas.IDE.Tracker.Issues.Internals.MergeRisksLink,
  Atlas.IDE.Tracker.Issues.Internals.SprintTile,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.WorkingCopies,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>Zeitlimit je Aufruf der Versionsverwaltung bei „Beginnen“.</summary>
  cVcsTimeoutMs = 30000;
  cLogBlocked = 'Meine Issues: Beginnen mit %d offenen Abhängigkeiten';
  cLogStarted = 'Meine Issues: Beginnen %s, %s (%s)';
  cLogHook = 'Meine Issues: Git-Hook prepare-commit-msg angelegt';
  cLogEnded = 'Meine Issues: aktuelles Issue beendet';

{ TAtlasIssueStartJob }

procedure TAtlasIssueStartJob.Inspect(const AOptions: TAtlasIssuesOptions);
var
  mVcs: IAtlasVersionControl;
  mKind: TAtlasVcsKind;
  mItems: TArray<TAtlasVcsChange>;
  mBranching: IAtlasVcsBranching;
  mExists: Boolean;
begin
  Options := AOptions;
  mVcs := Vcs.ForFolderAtLeast(Folder, cVcsTimeoutMs);
  mKind := TAtlasVcsKind.None;
  if mVcs <> nil then
  begin
    mKind := mVcs.Kind;
  end;
  State.Plan := TAtlasMyIssues.PlanStart(mKind, AOptions, Issue);
  TAtlasMyIssues.ResumeOn(State.Plan, State.ResumeBranch);
  if not State.Branching or (mVcs = nil) then
  begin
    Exit;
  end;
  if mVcs.Changes(mItems) = TAtlasVcsOutcome.Ok then
  begin
    State.Changes := TAtlasVcsBranchPlan.LocalChanges(mItems);
  end;
  // Vorhandener Branch: nur umschalten, ohne Dialog (wie bisher).
  if Supports(mVcs, IAtlasVcsBranching, mBranching) and
    (mBranching.BranchExists(State.Plan.Branch, State.Plan.Svn, mExists) = TAtlasVcsOutcome.Ok) then
  begin
    State.LocalExists := mExists;
    if not mExists then
    begin
      State.Facts := TAtlasVcsBranchPlan.Inspect(mVcs, State.Plan.Bases);
      State.Facts.LocalChanges := State.Changes;
    end;
  end;
end;

procedure TAtlasIssueStartJob.Execute;
var
  mDir, mHooks, mGitDir: string;
  mVcs: IAtlasVersionControl;
  mBranching: IAtlasVcsBranching;
begin
  // Verknüpfter Branch (#2138): sonst der lokale Weg wie bisher.
  if State.Linking and StartLinked then
  begin
    FollowOthers;
    Exit;
  end;
  mDir := Folder;
  if State.UseRequest then
  begin
    Outcome := TAtlasMyIssues.Execute(Vcs.ForFolderAtLeast(mDir, cVcsTimeoutMs), State.Plan,
      State.Request, Vcs.Dialogs.Progress(State.Request.Kind));
  end
  else
  begin
    Outcome := TAtlasMyIssues.Execute(Vcs.ForFolderAtLeast(mDir, cVcsTimeoutMs), State.Plan);
  end;
  FollowOthers;
  // worktree (#1289): Hook und Präfix-Datei gehören zum neuen Ordner (eigener Verwaltungsordner).
  if (Outcome.Outcome <> TAtlasIssueStartOutcome.Started) or (Outcome.Folder = '') then
  begin
    Exit;
  end;
  Outcome.Hooks := '';
  Outcome.GitDir := '';
  mVcs := Vcs.ForFolderAtLeast(Outcome.Folder, cVcsTimeoutMs);
  if Supports(mVcs, IAtlasVcsBranching, mBranching) and
    (mBranching.HookFolders(mHooks, mGitDir) = TAtlasVcsOutcome.Ok) then
  begin
    Outcome.Hooks := mHooks;
    Outcome.GitDir := mGitDir;
  end;
end;

procedure TAtlasIssueStartJob.FollowOthers;
var
  mFolder: string;
  mVcs: IAtlasVersionControl;
  mKind: TAtlasVcsKind;
  mPlan: TAtlasIssueStartPlan;
  mCount: Integer;
begin
  Followed := nil;
  if not TAtlasMyIssues.Follows(Outcome, State.Plan) then
  begin
    Exit;
  end;
  SetLength(Followed, Length(Others));
  mCount := 0;
  for mFolder in Others do
  begin
    if TPathKeys.Same(mFolder, Folder) then
    begin
      Continue;
    end;
    mVcs := Vcs.ForFolderAtLeast(mFolder, cVcsTimeoutMs);
    mKind := TAtlasVcsKind.None;
    if mVcs <> nil then
    begin
      mKind := mVcs.Kind;
    end;
    mPlan := TAtlasMyIssues.PlanFollow(mKind, Options, Issue, Outcome.Branch);
    Followed[mCount] := TAtlasMyIssues.Follow(mVcs, mFolder, State.Plan.Kind, mPlan);
    Inc(mCount);
  end;
  SetLength(Followed, mCount);
end;

function TAtlasIssueStartJob.StartLinked: Boolean;
begin
  Result := False;
  if State.LocalExists then
  begin
    Linked := TAtlasIdeLinkedResult.Make(TAtlasTrackerBranchLinkOutcome.Exists, State.Plan.Branch);
    Exit;
  end;
  Linked := TAtlasIdeLinkedStart.Run(Link, Folder, Issue.Key, State.Plan.Branch, State.LinkBase);
  Result := Linked.CheckedOut;
  if not Result then
  begin
    Exit;
  end;
  // Angelegt: wie ein neuer Branch; schon verknüpft: wie ein vorhandener.
  Outcome := Default(TAtlasIssueStartResult);
  Outcome.Outcome := TAtlasIssueStartOutcome.Switched;
  if Linked.Link.Outcome = TAtlasTrackerBranchLinkOutcome.Created then
  begin
    Outcome.Outcome := TAtlasIssueStartOutcome.Started;
  end;
  Outcome.Branch := Linked.Link.Branch;
  Outcome.Base := Linked.Link.Base;
  Outcome.Reason := TAtlasVcsOutcome.Ok;
  Outcome.Hooks := Linked.Hooks;
  Outcome.GitDir := Linked.GitDir;
end;

/// <summary>Einstellungen für „Beginnen“ in AProject mit AMode.</summary>
function StartOptions(const AVcs: TAtlasTrackerVcs; AServices: TAtlasIdeIssuesServices; const AProject: string;
  AMode: TAtlasIssueStart): TAtlasIssuesOptions;
begin
  Result := AServices.Options;
  Result.Start := AMode;
  // Hauptbranch des Projekts (#1286) als Basis, wenn issues.branchBase leer ist.
  Result.MainBranch := AVcs.MainBranchOf(AProject, TAtlasIdeFiles.GroupOfProject(AProject));
  // SVN (#1290): Ort, Quelle, Danach und Nachricht aus vcs.branch.svn.*.
  Result.Svn := AVcs.Dialogs.SvnOptions(AProject);
end;

/// <summary>Hinweis nach gelungenem Beginnen.</summary>
function NoticeOf(const AJob: TAtlasIssueStartJob): string;
begin
  case TAtlasIssueStartFlow.Notice(AJob.Outcome, AJob.State.Plan.Prefix) of
    TAtlasStartNotice.Worktree:
      Result := TAtlasStrings.Fmt(TAtlasTextId.VcsBranchWorktreeCreated, [AJob.Outcome.Branch, AJob.Outcome.Base,
        AJob.Outcome.Folder]);
    TAtlasStartNotice.Created:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesCreated,
        [AJob.Outcome.Branch, AJob.Outcome.Base]);
    TAtlasStartNotice.Switched:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesSwitched, [AJob.Outcome.Branch]);
    TAtlasStartNotice.RememberedPrefix:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesRememberedPrefix,
        [AJob.Issue.Key, AJob.State.Plan.Prefix]);
  else
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesRemembered, [AJob.Issue.Key]);
  end;
end;

/// <summary>Zeile zu einer weiteren Arbeitskopie (#3410).</summary>
function FollowText(const AResult: TAtlasIssueFollowResult): string;
begin
  case AResult.Notice of
    TAtlasIssueFollowNotice.Created:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowCreated,
        [AResult.Folder, AResult.Started.Branch]);
    TAtlasIssueFollowNotice.Switched:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowSwitched,
        [AResult.Folder, AResult.Started.Branch]);
    TAtlasIssueFollowNotice.CheckedOut:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowCheckedOut,
        [AResult.Folder, AResult.Started.Branch, AResult.Started.CheckoutFolder]);
    TAtlasIssueFollowNotice.Kept:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowKept,
        [AResult.Folder, AResult.Started.Branch]);
    TAtlasIssueFollowNotice.OtherKind:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowOtherKind, [AResult.Folder]);
    TAtlasIssueFollowNotice.Changes:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowChanges, [AResult.Folder]);
    TAtlasIssueFollowNotice.NoWorkingCopy:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowNoWorkingCopy,
        [AResult.Folder]);
  else
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFollowFailed,
      [AResult.Folder, AResult.Started.Branch, AtlasVcsOutcomeName(AResult.Started.Reason)]);
  end;
end;

{ TAtlasIdeIssueStart }

constructor TAtlasIdeIssueStart.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
  AStatus: TAtlasIdeIssuesStatus);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
  FStatus := AStatus;
end;

procedure TAtlasIdeIssueStart.CheckBlocked(const AProject: string; const AIssue: TAtlasTrackerIssue;
  AMode: TAtlasIssueStart);
var
  mKeep: IAtlasIdeIssuesActions;
  mOwner: TAtlasIdeIssueStart;
  mProject: string;
  mTarget: TAtlasTrackerTarget;
  mIssue: TAtlasTrackerIssue;
begin
  mKeep := FContext.Actions;
  mOwner := Self;
  mIssue := AIssue;
  mProject := AProject;
  mTarget := FContext.TargetOf(mProject);
  // Sperrt ein zweites „Beginnen“, solange die Prüfung läuft.
  FContext.StartProject := mProject;
  FContext.Notice := TAtlasIssuesNotice.Create(mProject,
    TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesStarting, [mIssue.Key]), False);
  FContext.Changed;
  FServices.Preview.Parts.LinkWrites.CheckBlocked(mTarget, mIssue.Key,
    procedure(AKnown: Boolean; const ADetails: TAtlasTrackerDetails)
    begin
      if (mKeep <> nil) and mOwner.FContext.Started then
      begin
        mOwner.Blocked(mProject, mTarget, mIssue, AMode, AKnown, ADetails);
      end;
    end);
end;

procedure TAtlasIdeIssueStart.Blocked(const AProject: string; const ATarget: TAtlasTrackerTarget;
  const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart; AKnown: Boolean; const ADetails: TAtlasTrackerDetails);
var
  mBlockers: TArray<TAtlasTrackerLink>;
  mChoice: TAtlasBlockedChoice;
begin
  FContext.StartProject := '';
  mBlockers := nil;
  if AKnown then
  begin
    mBlockers := TAtlasTrackerLinks.WarnOnStart(TAtlasTrackerIssuesSettings.Current.IssuesWarnBlocked, ADetails);
  end;
  mChoice := TAtlasBlockedChoice.StartAnyway;
  if Length(mBlockers) > 0 then
  begin
    TAtlasGuard.Log(Format(cLogBlocked, [Length(mBlockers)], TFormatSettings.Invariant));
    mChoice := FContext.Environment.Views.Links.AskBlocked(mBlockers);
  end;
  if mChoice = TAtlasBlockedChoice.StartAnyway then
  begin
    StartChecked(AProject, AIssue, AMode);
    Exit;
  end;
  Cancelled(AProject);
  if (mChoice = TAtlasBlockedChoice.ShowBlocker) and (FServices.Preview <> nil) then
  begin
    FServices.Preview.ShowLink(ATarget, mBlockers[0]);
  end;
end;

function TAtlasIdeIssueStart.Locked(const AProject: string; const AIssue: TAtlasTrackerIssue): Boolean;
var
  mReason: string;
begin
  mReason := FServices.Rights.StartLock(FContext.TargetOf(AProject), AIssue);
  Result := mReason <> '';
  if Result then
  begin
    mReason := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesStartLocked, [AIssue.Key, mReason]);
    FContext.Notice := TAtlasIssuesNotice.Create(AProject, mReason, True);
    FContext.Changed;
    FContext.Messages.Say(mReason);
  end;
end;

procedure TAtlasIdeIssueStart.StartChecked(const AProject: string; const AIssue: TAtlasTrackerIssue;
  AMode: TAtlasIssueStart);
var
  mSprint: TAtlasTrackerSprintRef;
begin
  if FContext.CanStart and AskSprint(AProject, AIssue, mSprint) then
  begin
    StartJob(AProject, AIssue, AMode, '', mSprint);
  end;
end;

function TAtlasIdeIssueStart.AskSprint(const AProject: string; const AIssue: TAtlasTrackerIssue;
  out ASprint: TAtlasTrackerSprintRef): Boolean;
var
  mMode: string;
  mTarget: TAtlasTrackerTarget;
  mFound: TAtlasTrackerSprintRef;
  mAnswer: TAtlasSprintAnswer;
  mDontAsk: Boolean;
  mNext: TAtlasTrackerIssuesValues;
  mStep: TAtlasSprintOnStart;
  mWrites: Boolean;
begin
  ASprint := TAtlasTrackerSprintRef.None;
  Result := True;
  mMode := TAtlasTrackerIssuesSettings.Current.IssuesSprintOnStart;
  mTarget := FContext.TargetOf(AProject);
  // Den Zwischenspeicher nur lesen, wenn überhaupt aufgenommen werden kann.
  mWrites := TAtlasIssueStartFlow.TakesSprint(mMode) and (FServices.Tracking.Sync <> nil) and
    FServices.Tracking.Sync.Enabled(FContext.ProviderOf(mTarget.Provider), mTarget);
  mStep := TAtlasIssueStartFlow.SprintOnStart(mMode, mWrites, mWrites and CachedSprint(mTarget, AIssue.Key, mFound));
  if mStep = TAtlasSprintOnStart.Skip then
  begin
    Exit;
  end;
  if mStep = TAtlasSprintOnStart.Take then
  begin
    ASprint := mFound;
    Exit;
  end;
  mAnswer := FContext.Environment.Views.Links.AskSprint(AIssue.Key, AIssue.Title, mFound, mDontAsk);
  Result := mAnswer <> TAtlasSprintAnswer.Cancel;
  if mAnswer = TAtlasSprintAnswer.Add then
  begin
    ASprint := mFound;
  end;
  // „Nicht mehr fragen“ merkt die Antwort: aufnehmen = always, ohne Sprint = never.
  if mDontAsk then
  begin
    mNext := TAtlasTrackerIssuesSettings.Stored;
    mNext.IssuesSprintOnStart := TAtlasIssueStartFlow.RememberedSprintMode(ASprint.IsSet);
    TAtlasTrackerIssuesSettings.Update(mNext);
  end;
end;

function TAtlasIdeIssueStart.CachedSprint(const ATarget: TAtlasTrackerTarget; const AKey: string;
  out ASprint: TAtlasTrackerSprintRef): Boolean;
begin
  Result := TAtlasIssueStartFlow.CachedSprint(TAtlasSprintCachePlace.Create(FContext.Environment.Files,
    TAtlasIdeIssuesTargets.IssuesFolder, TAtlasIdeSprint.cCacheName), ATarget, AKey, TAtlasIdeIssuesTargets.NowUtc,
    ASprint);
end;

procedure TAtlasIdeIssueStart.StartJob(const AProject: string; const AIssue: TAtlasTrackerIssue;
  AMode: TAtlasIssueStart; const AResumeBranch: string; const ASprint: TAtlasTrackerSprintRef);
var
  mJob: TAtlasIssueStartJob;
begin
  // Ohne Dialoge der Versionsverwaltung (außerhalb der IDE) kein Beginnen.
  if not FContext.CanStart or (AIssue.Key = '') or
    (TAtlasTrackerVcs.Create(FContext.Environment.Views).Dialogs = nil) then
  begin
    Exit;
  end;
  // Arbeitsstand je Issue (#2052): den des bisher aktiven Issues sichern, bevor der Branch wechselt.
  TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).BeforeStart(FContext, AProject, AIssue.Key);
  mJob := Default(TAtlasIssueStartJob);
  mJob.Vcs := TAtlasTrackerVcs.Create(FContext.Environment.Views);
  mJob.Project := AProject;
  mJob.Folder := TAtlasIdeTrackerWorkingCopies.FolderOf(mJob.Project);
  mJob.Others := TAtlasIdeTrackerWorkingCopies.FoldersOf(mJob.Project);
  mJob.Issue := AIssue;
  mJob.State.ResumeBranch := AResumeBranch;
  mJob.Sprint := ASprint;
  mJob.State.Facts := TAtlasVcsBranchFacts.Empty;
  mJob.Link := TAtlasIdeLinkedStart.Setup(FContext, mJob.Project);
  mJob.State.LinkActive := mJob.Link.Active;
  FContext.StartProject := mJob.Project;
  FContext.Notice := TAtlasIssuesNotice.Create(mJob.Project,
    TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesStarting, [AIssue.Key]), False);
  FContext.Changed;
  Inspect(mJob, StartOptions(mJob.Vcs, FServices, mJob.Project, AMode));
end;

function TAtlasIdeIssueStart.SprintWritten: TProc;
var
  mServices: TAtlasIdeIssuesServices;
begin
  mServices := FServices;
  Result :=
    procedure
    begin
      // Das Board lädt nur, wenn es sichtbar ist; die Kachel sofort.
      if mServices.Board <> nil then
      begin
        mServices.Board.Refresh;
      end;
      mServices.Tiles.IssuesFetched(True);
    end;
end;

function TAtlasIdeIssueStart.RecreateGone(const AJob: TAtlasIssueStartJob): Boolean;
begin
  Result := FContext.Environment.Views.Prompts.Confirm(TAtlasMyIssuesMessages.Fmt(
    TAtlasMyIssuesMessageId.WelcomeIssuesContinueBranchGone, [AJob.State.Plan.Branch]));
end;

procedure TAtlasIdeIssueStart.Inspect(const AJob: TAtlasIssueStartJob; const AOptions: TAtlasIssuesOptions);
var
  mJob: TAtlasIssueStartJob;
  mOptions: TAtlasIssuesOptions;
  mKeep: IAtlasIdeIssuesActions;
  mOwner: TAtlasIdeIssueStart;
begin
  mJob := AJob;
  mOptions := AOptions;
  mKeep := FContext.Actions;
  mOwner := Self;
  // Art der Versionsverwaltung, lokale Änderungen und (fehlt der Branch noch) der Stand für den Plan (#1288) im
  // Hintergrund; Dialog und Rückfrage danach im Hauptthread.
  if not AJob.Vcs.Run(
    procedure
    begin
      mJob.Inspect(mOptions);
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.FContext.Started then
      begin
        mOwner.Prepared(mJob);
      end;
    end) then
  begin
    NotStarted(mJob);
  end;
end;

procedure TAtlasIdeIssueStart.NotStarted(const AJob: TAtlasIssueStartJob);
begin
  FContext.StartProject := '';
  FContext.Notice := TAtlasIssuesNotice.Create(AJob.Project,
    TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesNotStarted, [AJob.Issue.Key]), True);
  FContext.Changed;
end;

procedure TAtlasIdeIssueStart.Cancelled(const AProject: string);
begin
  FContext.StartProject := '';
  FContext.Notice := TAtlasIssuesNotice.Create(AProject, '', False);
  FContext.Changed;
end;

procedure TAtlasIdeIssueStart.Prepared(const AJob: TAtlasIssueStartJob);
var
  mJob: TAtlasIssueStartJob;
  mAsked: Boolean;
begin
  mJob := AJob;
  mJob.State.UseRequest := False;
  mJob.State.OfferLocal := False;
  mJob.State.Request := Default(TAtlasVcsBranchRequest);
  mAsked := False;
  // „Weiterarbeiten“ (#2127): Der gemerkte Branch fehlt (Facts nur dann gelesen): erst fragen.
  if mJob.State.AsksRecreate and not RecreateGone(mJob) then
  begin
    Cancelled(mJob.Project);
    Exit;
  end;
  // Neuer Branch (#1288): mit vcs.branch.confirm erst der Dialog „Branch anlegen“; „Abbrechen“ ändert nichts.
  // Ohne Dialog die Vorgaben aus dem Plan und den Git-Optionen (#1289). Findet SVN ohne erkennbares Layout
  // keinen Ort (#1290), fragt der Dialog trotzdem danach, statt an einem geratenen Ort anzulegen. Mit
  // verknüpftem Branch (#2138) ohne Dialog: Name und Basis kommen vom Muster, angelegt wird auf dem Server.
  if mJob.State.ChoosesBranch and not (DefaultChoice(mJob, mAsked) and (mJob.State.Linking or DialogChoice(mJob))) then
  begin
    Cancelled(mJob.Project);
    Exit;
  end;
  if not ConfirmChanges(mJob, mAsked) then
  begin
    Cancelled(mJob.Project);
    Exit;
  end;
  Run(mJob);
end;

class function TAtlasIdeIssueStart.DefaultChoice(var AJob: TAtlasIssueStartJob; var AAsked: Boolean): Boolean;
var
  mOptions: TAtlasVcsGitBranchOptions;
begin
  Result := True;
  if TAtlasSettings.Current.VcsBranchConfirm then
  begin
    Exit;
  end;
  mOptions := AJob.Vcs.Dialogs.GitOptions;
  AJob.State.UseRequest := TAtlasVcsBranchPlan.DefaultRequest(AJob.State.Facts, AJob.State.Plan.Branch,
    AJob.State.Plan.Message, AJob.Issue.Key, TAtlasVcsBranchOptions.Make(mOptions, AJob.State.Plan.Svn),
    AJob.State.Request);
  // uncommitted = ask ohne Dialog: mitnehmen, beiseitelegen oder abbrechen.
  if AJob.State.UseRequest and AJob.State.AsksUncommitted(mOptions) then
  begin
    Result := AJob.Vcs.Dialogs.AskUncommitted(AJob.State.Changes, AJob.State.Plan.Branch,
      AJob.State.Request.Stash);
    AAsked := Result;
  end;
end;

class function TAtlasIdeIssueStart.DialogChoice(var AJob: TAtlasIssueStartJob): Boolean;
var
  mNeverAsk: Boolean;
  mAsk: TAtlasVcsBranchAsk;
begin
  Result := True;
  if not AJob.State.ShowsDialog(TAtlasSettings.Current.VcsBranchConfirm) then
  begin
    Exit;
  end;
  mAsk.Folder := AJob.Folder;
  mAsk.Facts := AJob.State.Facts;
  mAsk.Name := AJob.State.Plan.Branch;
  mAsk.Message := AJob.State.Plan.Message;
  mAsk.Key := AJob.Issue.Key;
  mAsk.Svn := AJob.State.Plan.Svn;
  mAsk.OfferNeverAsk := True;
  Result := AJob.Vcs.Dialogs.AskBranch(mAsk, AJob.State.Request, mNeverAsk);
  if not Result then
  begin
    Exit;
  end;
  if mNeverAsk then
  begin
    AJob.Vcs.Dialogs.StopAsking;
  end;
  AJob.State.UseRequest := True;
  AJob.State.OfferLocal := True;
  AJob.State.Plan.Branch := AJob.State.Request.Name;
end;

function TAtlasIdeIssueStart.ConfirmChanges(const AJob: TAtlasIssueStartJob; AAsked: Boolean): Boolean;
begin
  // Lokale Änderungen: vorher fragen (Git nimmt sie mit, wenn sie nicht kollidieren). Nicht, wenn sie schon
  // entschieden sind: im Dialog (Git), bei stash oder worktree (#1289).
  Result := not AJob.State.ChangesOpen(AAsked)
    or FContext.Environment.Views.Prompts.Confirm(TAtlasWorkflowMessages.Fmt(
      TAtlasWorkflowMessageId.WelcomeIssuesLocalChanges,
      [AJob.State.Changes, AJob.State.Plan.Branch, sLineBreak + sLineBreak]));
end;

procedure TAtlasIdeIssueStart.Run(const AJob: TAtlasIssueStartJob);
var
  mJob: TAtlasIssueStartJob;
  mKeep: IAtlasIdeIssuesActions;
  mOwner: TAtlasIdeIssueStart;
begin
  mJob := AJob;
  mJob.Outcome := Default(TAtlasIssueStartResult);
  mKeep := FContext.Actions;
  mOwner := Self;
  if not AJob.Vcs.Run(
    procedure
    begin
      mJob.Execute;
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.FContext.Started then
      begin
        mOwner.Executed(mJob);
      end;
    end) then
  begin
    NotStarted(mJob);
  end;
end;

procedure TAtlasIdeIssueStart.Executed(const AJob: TAtlasIssueStartJob);
var
  mJob: TAtlasIssueStartJob;
  mFallback: TAtlasVcsBranchRequest;
begin
  // Abruf gescheitert (#1289), noch nichts geändert: nach dem Dialog vom lokalen Stand, ohne erneute Frage.
  if AJob.State.OfferLocal and (AJob.Outcome.Outcome = TAtlasIssueStartOutcome.Failed) and
    AJob.Vcs.Dialogs.AskLocal(AJob.State.Facts, AJob.State.Request, AJob.Outcome.Steps, AJob.Outcome.Run,
    mFallback) then
  begin
    mJob := AJob;
    mJob.State.UseRequest := True;
    mJob.State.Request := mFallback;
    mJob.State.OfferLocal := False;
    Run(mJob);
  end
  else
  begin
    Finished(AJob);
  end;
end;

procedure TAtlasIdeIssueStart.Finished(const AJob: TAtlasIssueStartJob);
begin
  FContext.StartProject := '';
  if AJob.Linked.Link.Outcome <> TAtlasTrackerBranchLinkOutcome.None then
  begin
    FContext.Messages.Say(TAtlasIdeLinkedStart.Report(AJob.Link, AJob.Issue.Key, AJob.Linked));
  end;
  // Anonym: Art, Ergebnis; nie Kennung, Branch oder Pfad.
  TAtlasGuard.Log(Format(cLogStarted, [TAtlasMyIssues.StartName(AJob.State.Plan.Mode),
    AtlasVcsKindName(AJob.State.Plan.Kind),
    AtlasVcsOutcomeName(AJob.Outcome.Reason)], TFormatSettings.Invariant));
  if ReportFailure(AJob) then
  begin
    Exit;
  end;
  Remember(AJob);
  FContext.Notice := TAtlasIssuesNotice.Create(AJob.Project, NoticeOf(AJob), False);
  FStatus.Update;
  Track(AJob);
  ReportFollowed(AJob);
  OpenAfter(AJob);
  // Arbeitsstand je Issue (#2052): gemerkte Reiter anbieten; im neuen worktree gelten die alten Pfade nicht.
  // „Weiterarbeiten“ (#2127) stellt ihn ohne Rückfrage wieder her.
  case TAtlasIssueStartFlow.WorkAfter(AJob.Outcome.Folder, AJob.State.Resuming) of
    TAtlasStartWork.Restore:
      TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).AfterResume(AJob.Project, AJob.Issue.Key);
    TAtlasStartWork.Offer:
      TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).AfterStart(AJob.Project, AJob.Issue.Key);
    TAtlasStartWork.None:
      begin
        // Neuer worktree: die alten Pfade gelten dort nicht.
      end;
  end;
end;

function TAtlasIdeIssueStart.ReportFailure(const AJob: TAtlasIssueStartJob): Boolean;
var
  mResult: TAtlasIssueStartResult;
  mFailure: TAtlasStartFailure;
begin
  mResult := AJob.Outcome;
  mFailure := TAtlasIssueStartFlow.Failure(mResult);
  Result := mFailure <> TAtlasStartFailure.None;
  if mFailure = TAtlasStartFailure.InvalidName then
  begin
    FContext.Notice := TAtlasIssuesNotice.Create(AJob.Project,
      TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesInvalidName, [AJob.Issue.Key]), True);
  end
  else if Result then
  begin
    FContext.Notice := TAtlasIssuesNotice.Create(AJob.Project,
      TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesStartFailed,
      [mResult.Branch, AtlasVcsOutcomeName(mResult.Reason)]), True);
    case mFailure of
      TAtlasStartFailure.FolderTaken:
        FContext.Messages.Say(TAtlasStrings.Fmt(TAtlasTextId.VcsBranchFolderTaken, [mResult.Folder]));
      TAtlasStartFailure.Steps:
        FContext.Messages.Say(AJob.Vcs.Dialogs.FailureText(AJob.State.Plan.Kind, mResult.Steps, mResult.Run));
    else
      FContext.Messages.Say(FContext.Notice.Text);
    end;
  end;
  if Result then
  begin
    FContext.Changed;
  end;
end;

procedure TAtlasIdeIssueStart.Remember(const AJob: TAtlasIssueStartJob);
var
  mState: TAtlasIssuesState;
  mMode: TAtlasIssueStart;
  mProject: string;
begin
  mMode := TAtlasIssueStartFlow.ModeAfter(AJob.Outcome);
  // worktree (#1289): Das Issue gilt für das Projekt im neuen Ordner; die bisherige Arbeitskopie bleibt.
  mProject := TAtlasIssueStartFlow.ProjectAfter(AJob.Project, AJob.Outcome);
  mState := FContext.StateOf(mProject);
  TAtlasMyIssues.Started(mState, AJob.Issue, mMode, AJob.Outcome.Branch, TAtlasIdeIssuesTargets.NowUtc);
  if AJob.Outcome.GitDir <> '' then
  begin
    mState.GitDir := AJob.Outcome.GitDir;
  end;
  // Git-Hook für das Präfix: nur mit Muster und nach Zustimmung.
  if (AJob.State.Plan.Prefix <> '') and (AJob.Outcome.Hooks <> '') then
  begin
    AskHook(mState, AJob.Outcome.Hooks);
  end;
  FContext.SaveState(mProject, mState);
end;

procedure TAtlasIdeIssueStart.Track(const AJob: TAtlasIssueStartJob);
var
  mTarget: TAtlasTrackerTarget;
begin
  // Tracker nachführen (#1266): Ergebnis als eigene Zeile, der Branch bleibt auch bei einem Fehler. Nicht bei
  // „Weiterarbeiten“ (#2127): Den Zustand hat der Tracker gerade selbst zurückgesetzt.
  if (FServices.Tracking.Sync <> nil) and not AJob.State.Resuming then
  begin
    mTarget := FContext.TargetOf(AJob.Project);
    FServices.Tracking.Sync.Started(FContext.ProviderOf(mTarget.Provider), mTarget, AJob.Issue,
      AJob.Outcome.Branch, AJob.Sprint, SprintWritten());
  end;
  FServices.ActiveChanged;
  // Branch und Änderungen neu abfragen; „Projekte“ meldet sich danach selbst.
  if (FContext.Welcome <> nil) and (AJob.Outcome.Outcome <> TAtlasIssueStartOutcome.Remembered) then
  begin
    FContext.Welcome.Refresh(AJob.Project);
  end;
  FContext.Selection.ForgetHead(AJob.Folder);
  FContext.Changed;
  // Nur der Push danach scheiterte (#1289): der lokale Branch bleibt, die Meldung nennt den Grund.
  if AJob.Outcome.PushFailed then
  begin
    FContext.Messages.Say(TAtlasStrings.Fmt(TAtlasTextId.VcsBranchPushFailed, [AJob.Outcome.Branch,
      AJob.Vcs.Dialogs.ServerState(AJob.Outcome.Reason)]));
  end;
end;

procedure TAtlasIdeIssueStart.ReportFollowed(const AJob: TAtlasIssueStartJob);
var
  mResult: TAtlasIssueFollowResult;
begin
  for mResult in AJob.Followed do
  begin
    FContext.Messages.Say(FollowText(mResult));
    FContext.Selection.ForgetHead(mResult.Folder);
  end;
end;

procedure TAtlasIdeIssueStart.OpenAfter(const AJob: TAtlasIssueStartJob);
var
  mOpen: string;
begin
  // Danach das Projekt öffnen (ein offenes bleibt offen); im worktree bzw. frischen SVN-Checkout nur nach Rückfrage
  // das dortige. Ein Ordner als gewähltes Tracker-Projekt (#1927) lässt sich nicht öffnen.
  case TAtlasIssueStartFlow.OpenAfter(TAtlasIdeFiles.IsProjectFile(AJob.Project), FContext.Welcome <> nil,
    AJob.Outcome.Folder, AJob.Outcome.CheckoutFolder) of
    TAtlasStartOpen.Project:
      FContext.Welcome.Open(AJob.Project);
    TAtlasStartOpen.Worktree:
      begin
        mOpen := AJob.Vcs.Dialogs.WorktreeProject(AJob.Project, AJob.Outcome.WorkingRoot, AJob.Outcome.Folder);
        if AJob.Vcs.Dialogs.OfferWorktree(AJob.Outcome.Branch, AJob.Outcome.Folder, mOpen) then
        begin
          FContext.Welcome.Open(mOpen);
        end;
      end;
    TAtlasStartOpen.Checkout:
      // SVN „frisch auschecken“ (#1290): die alte Arbeitskopie bleibt; dieselbe Gruppe im neuen Ordner anbieten.
      AJob.Vcs.Dialogs.OfferOpen(AJob.Project, AJob.Outcome.WorkingRoot, AJob.Outcome.CheckoutFolder);
    TAtlasStartOpen.None:
      begin
        // Nichts zu öffnen.
      end;
  end;
  // Externals festgeschrieben bzw. mitverzweigt und umgeschaltet (#1291): Index neu.
  if AJob.Outcome.IndexRebuild then
  begin
    AJob.Vcs.Dialogs.RebuildIndex;
  end;
end;

procedure TAtlasIdeIssueStart.AskHook(var AState: TAtlasIssuesState; const AHooks: string);
var
  mStep: TAtlasHookStep;
begin
  // Einmal je Projekt fragen; ein fremder Hook bleibt unangetastet.
  mStep := TAtlasHookStep.Skip;
  if AHooks <> '' then
  begin
    mStep := TAtlasIssueStartFlow.HookStep(AHooks, AState.Hook,
      TAtlasCommitHook.State(FContext.Environment.Files, AHooks));
  end;
  if mStep = TAtlasHookStep.Skip then
  begin
    Exit;
  end;
  if mStep = TAtlasHookStep.Own then
  begin
    AState.Hook := TAtlasMyIssues.cHookYes;
  end
  else if not FContext.Environment.Views.Prompts.Confirm(TAtlasMyIssuesMessages.Fmt(
    TAtlasMyIssuesMessageId.WelcomeIssuesHookPrompt, [sLineBreak + sLineBreak])) then
  begin
    AState.Hook := TAtlasMyIssues.cHookNo;
  end
  else if TAtlasCommitHook.State(FContext.Environment.Files, AHooks) = TAtlasCommitHookState.Foreign then
  begin
    AState.Hook := TAtlasMyIssues.cHookForeign;
    FContext.Messages.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.WelcomeIssuesHookForeign));
  end
  else if TAtlasCommitHook.Install(FContext.Environment.Files, AHooks,
    TAtlasStrings.Language = TAtlasLanguage.English) then
  begin
    AState.Hook := TAtlasMyIssues.cHookYes;
    TAtlasGuard.Log(cLogHook);
  end
  else
  begin
    FContext.Messages.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.WelcomeIssuesHookFailed));
  end;
end;

procedure TAtlasIdeIssueStart.EndedLocally(const AProject, ABranch, AKey, AWritten: string; AAbandoned: Boolean);
var
  mState: TAtlasIssuesState;
begin
  if not FContext.Started then
  begin
    Exit;
  end;
  mState := FContext.StateOf(AProject);
  TAtlasMyIssues.Ended(mState, ABranch);
  // Wieder geöffnete Issues (#2127): Kennung, Branch und geschriebenen Zustand merken.
  if FServices.Reopened <> nil then
  begin
    FServices.Reopened.EndedIssue(AProject, mState, AKey, ABranch, AWritten);
  end;
  FContext.SaveState(AProject, mState);
  // „Nicht geplant“ oder „Duplikat“ (#2135): Arbeitsstand verwerfen, keine Zeit anbieten.
  if AAbandoned then
  begin
    TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).Forget(AProject, AKey);
  end;
  // Zeiterfassung (#1267): Zeit schreiben und das Buchen anbieten (Beschreibung aus den Commits), nicht nach
  // „nicht geplant“ oder „Duplikat“.
  if FServices.Tracking.Time <> nil then
  begin
    FServices.Tracking.Time.Ended(FServices.Tracking.TimeIssueOf(AProject, AKey),
      TAtlasIdeTrackerWorkingCopies.FolderOf(AProject), ABranch, TAtlasSettings.Current.IssuesBranchBase,
      not AAbandoned);
  end;
  FContext.Notice := TAtlasIssuesNotice.Create(AProject,
    TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesEnded, [AKey]),
    False);
  TAtlasGuard.Log(cLogEnded);
  FStatus.Update;
  FServices.ActiveChanged;
  FContext.Changed;
  // Merge-Risiken (#3637): Die Arbeit soll in den Hauptbranch; Verworfenes nicht.
  if not AAbandoned then
  begin
    TAtlasTrackerMergeRisksLink.IssueEnded(FContext.Environment.Views, AProject);
  end;
end;

procedure TAtlasIdeIssueStart.EndWithTracker(const AProject, ABranch, AKey: string;
  const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget; const AState: TAtlasIssuesState);
var
  mKeep: IAtlasIdeIssuesActions;
  mOwner: TAtlasIdeIssueStart;
  mIssue: TAtlasTrackerIssue;
  mPullRequest, mProject, mBranch, mKey: string;
  mInput: TAtlasIdeTrackerEnd;
begin
  // Eigene Routine: Die Methodenreferenz hält nur diese Werte.
  mKeep := FContext.Actions;
  mOwner := Self;
  mProject := AProject;
  mBranch := ABranch;
  mKey := AKey;
  mPullRequest := '';
  if AState.Find(AKey, mIssue) and (mIssue.PullRequest.Number > 0) then
  begin
    mPullRequest := AProvider.PullRequestPage(ATarget, mIssue.PullRequest.Number);
  end;
  mInput := TAtlasIdeTrackerEnd.Create(AKey, ABranch, TAtlasIdeTrackerWorkingCopies.FolderOf(AProject),
    TAtlasSettings.Current.IssuesBranchBase, mPullRequest);
  // Titel des Issues für den Pull Request (#2136).
  mInput.Title := mIssue.Title;
  mInput.Author := mIssue.Author;
  FServices.Tracking.Sync.EndIssue(AProvider, ATarget, mInput,
    procedure(AChange: TAtlasTrackerWrite)
    begin
      if mKeep <> nil then
      begin
        mOwner.EndedLocally(mProject, mBranch, mKey, AChange.State, TAtlasTrackerWorkflow.Abandons(AChange));
      end;
    end);
end;

procedure TAtlasIdeIssueStart.Start(const AProject: string; const AIssue: TAtlasTrackerIssue;
  AMode: TAtlasIssueStart);
begin
  if not FContext.CanStart or (AProject = '') or (AIssue.Key = '') or Locked(AProject, AIssue) then
  begin
    Exit;
  end;
  // Erst prüfen, ob ein „hängt ab von“-Issue noch offen ist (#1279).
  if TAtlasTrackerIssuesSettings.Current.IssuesWarnBlocked and (FServices.Preview <> nil) then
  begin
    CheckBlocked(AProject, AIssue, AMode);
  end
  else
  begin
    StartChecked(AProject, AIssue, AMode);
  end;
end;

function TAtlasIdeIssueStart.EndingOf(const AProject: string; out AEnding: TAtlasIssueEnding): Boolean;
begin
  AEnding := Default(TAtlasIssueEnding);
  if not FContext.Started or (AProject = '') then
  begin
    Exit(False);
  end;
  AEnding.Project := AProject;
  AEnding.State := FContext.StateOf(AProject);
  AEnding.Branch := FContext.BranchOf(AProject);
  AEnding.Target := FContext.TargetOf(AProject);
  AEnding.Issue := TAtlasMyIssues.Effective(AEnding.State, AEnding.Target.Provider, AEnding.Target.Project,
    AEnding.Branch);
  Result := AEnding.Issue.Active;
end;

procedure TAtlasIdeIssueStart.EndNow(const AEnding: TAtlasIssueEnding; AChecked: Boolean);
var
  mProvider: IAtlasTrackerProvider;
  mStep: TAtlasIssueEndStep;
begin
  // Arbeitsstand je Issue (#2052) vor dem Beenden sichern.
  TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).BeforeEnd(AEnding.Project, AEnding.Branch,
    AEnding.Issue);
  // Tracker nachführen (#1266): Dialog statt Rückfrage; ohne issues.syncState wie bisher.
  mProvider := FContext.ProviderOf(AEnding.Target.Provider);
  mStep := TAtlasIssueEndFlow.StepOf(AChecked, (FServices.Tracking.Sync <> nil) and
    FServices.Tracking.Sync.Enabled(mProvider, AEnding.Target));
  if mStep = TAtlasIssueEndStep.Tracker then
  begin
    EndWithTracker(AEnding.Project, AEnding.Branch, AEnding.Issue.Key, mProvider, AEnding.Target, AEnding.State);
  end
  else if (mStep = TAtlasIssueEndStep.Direct) or FContext.Environment.Views.Prompts.Confirm(TAtlasMyIssuesMessages.Fmt(
    TAtlasMyIssuesMessageId.WelcomeIssuesEndConfirm, [AEnding.Issue.Key])) then
  begin
    EndedLocally(AEnding.Project, AEnding.Branch, AEnding.Issue.Key, '', False);
  end;
end;

function TAtlasIdeIssueStart.EndHooks(const AProject: string): TAtlasIssueEndHooks;
var
  mKeep: IAtlasIdeIssuesActions;
  mOwner: TAtlasIdeIssueStart;
  mProject: string;
begin
  mKeep := FContext.Actions;
  mOwner := Self;
  mProject := AProject;
  Result.Current :=
    function: string
    var
      mEnding: TAtlasIssueEnding;
    begin
      Result := '';
      if (mKeep <> nil) and mOwner.EndingOf(mProject, mEnding) then
      begin
        Result := mEnding.Issue.Key;
      end;
    end;
  Result.Check :=
    function(AKey: string; AEnding: TAtlasFinishEnding): Boolean
    begin
      Result := (mOwner.FServices.Finish <> nil) and mOwner.FServices.Finish.Check(mProject, AKey, AEnding);
    end;
  Result.Finish :=
    procedure(AChecked: Boolean)
    var
      mEnding: TAtlasIssueEnding;
    begin
      if (mKeep <> nil) and mOwner.EndingOf(mProject, mEnding) then
      begin
        mOwner.EndNow(mEnding, AChecked);
      end;
    end;
  Result.Gone :=
    procedure(AKey: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.FContext.Messages.Say(TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesEndGone, [AKey]));
      end;
    end;
end;

procedure TAtlasIdeIssueStart.EndActive;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      TAtlasIssueEndFlow.Run(EndHooks(FContext.Selection.CurrentProject));
    end);
end;

procedure TAtlasIdeIssueStart.Resume(const AIssue: TAtlasTrackerIssue; const ABranch: string);
var
  mProject: string;
begin
  mProject := FContext.Selection.CurrentProject;
  // Auf dem gemerkten Branch wird der Tracker nicht nachgeführt, das braucht kein Recht (#2437).
  if not FContext.CanStart or (AIssue.Key = '') or ((ABranch = '') and Locked(mProject, AIssue)) then
  begin
    Exit;
  end;
  // Mit gemerktem Branch immer als Branch, auch wenn issues.start „merken“ sagt: Es gab ihn schon.
  StartJob(mProject, AIssue,
    TAtlasIssueStartFlow.ResumeMode(ABranch, FServices.Options.Start), ABranch, TAtlasTrackerSprintRef.None);
end;

end.
