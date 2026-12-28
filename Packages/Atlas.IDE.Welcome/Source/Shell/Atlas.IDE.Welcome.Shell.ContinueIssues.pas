/// <summary>Reiter „Issues“ von „Weiterarbeiten“ in der IDE: Arbeitsstand je Issue mitschreiben, auflisten und
/// fortsetzen.</summary>
/// <remarks>
/// Reiter „Issues“ von „Weiterarbeiten“ in der IDE (#2052): Arbeitsstand je
/// Issue mitschreiben, auflisten und fortsetzen.
/// - Speichern (nur mit welcomePage.continue.issues): beim Schließen eines
///   Projekts und beim Beenden der IDE derselbe Stand wie „Zuletzt“ zusätzlich
///   unter dem aktiven Issue; beim Wechsel des aktiven Issues („Beginnen“,
///   „Beenden“) meldet der Tracker das bisherige Issue (SaveIssue) und der
///   aktuelle Stand des offenen Projekts geht unter diese Kennung. Änderungen
///   vor dem Wechsel gehören zum vorigen Issue. Behobene Issues fallen dabei
///   heraus.
/// - Aktives Issue und Zustand kommen vom Tracker über den Vertrag
///   Atlas.IDE.Base.Foundation.IssueWork (TAtlasWelcomeNeighbors); ohne Tracker gibt
///   es weder Reiter noch Speichern.
/// - Fortsetzen: Branch nur nach Rückfrage wechseln (Abfrage im Hintergrund);
///   fehlt der Branch, nur die Reiter mit Hinweis. Dann Projekt öffnen, Reiter
///   in ihrer Reihenfolge, Cursor an die letzte Änderung.
/// - Nach „Beginnen“ bietet OfferRestore „Arbeitsstand wiederherstellen“ an;
///   Restore stellt ohne Rückfrage wieder her (#2127, „Weiterarbeiten“);
///   Forget verwirft den Stand eines als „nicht geplant“ oder „Duplikat“
///   beendeten Issues (#2135).
/// TAtlasWelcomeIssueWork bietet das anderen Modulen über den Vertrag
/// Atlas.IDE.Base.Foundation.IssueWork an (#2052): Das Modul stellt IAtlasIssueWork über seinen Scope bereit; der
/// Tracker meldet darüber den Wechsel des aktiven Issues und bietet nach „Beginnen“ das Wiederherstellen an.
/// Das Objekt fragt bei jedem Aufruf neu nach dem Arbeitsstand der laufenden Seite und tut ohne sie nichts
/// (Regel 3).</remarks>
unit Atlas.IDE.Welcome.Shell.ContinueIssues;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Welcome.Page.Continue,
  Atlas.IDE.Welcome.Page.ContinueIssues,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Welcome.Shell.Continue.Editor,
  Atlas.IDE.Welcome.Shell.ContinueIssues.Link,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.Plugin.Registration.Contract;

type
  TAtlasIdeContinueIssues = class(TAtlasIdeContinueIssueLink, IAtlasContinueIssuesSource)
  private
    FMessage: TAtlasMessageSink;
    FChanged: TProc;
    // Änderungsstellen dieser Sitzung (gehört TAtlasIdeContinue).
    FChanges: TDictionary<string, TAtlasWorkTab>;
    FStopped: Boolean;
    FNotice: string;
    // Beginn des aktiven Issues (UTC); ältere Änderungen gehören zum vorigen.
    FSince: TDateTime;
    /// <summary>Lässt den Reiter neu zeichnen, solange nicht angehalten.</summary>
    procedure Changed;
    /// <summary>Änderungsstellen seit dem letzten Wechsel des Issues.</summary>
    function SinceChanges: TArray<TAtlasWorkTab>;
    /// <summary>Zustand der Issues AKeys von AProject im Tracker; unbekannt ohne Tracker.</summary>
    function StatesOf(const AProject: string; const AKeys: TArray<string>): TArray<TAtlasIssueStateKind>;
    /// <summary>Gespeicherter Stand des Issues AKey zu AProject; ATarget: Gruppe oder Projekt, unter dem er
    /// liegt.</summary>
    function FindEntry(const AProject, AKey: string; out ATarget: string; out AEntry: TAtlasIssueWorkEntry): Boolean;
    /// <summary>Speichert ASnapshot unter dem Issue AIssue in der Zusammenfassung von ATarget.</summary>
    procedure Store(const ATarget: string; const AIssue: TAtlasIssueWorkIssue; const ASnapshot: TAtlasContinueSnapshot);
    /// <summary>Ergebnis der Prüfung des Branches: wechseln, Reiter öffnen oder Hinweis melden.</summary>
    procedure BranchChecked(const AProject: string; const AEntry: TAtlasIssueWorkEntry; AStep: TAtlasIssueBranchStep;
      const ACurrent: string);
    /// <summary>Wechselt im Hintergrund auf den Branch des Issues und öffnet danach die Reiter.</summary>
    procedure SwitchThenOpen(const AProject: string; const AEntry: TAtlasIssueWorkEntry);
    /// <summary>Öffnet Projekt und Reiter des Arbeitsstands AEntry.</summary>
    procedure OpenPlan(const AProject: string; const AEntry: TAtlasIssueWorkEntry);
  public
    /// <summary>AMessage: Zeile in die Meldungsansicht; AChanges: Änderungsstellen von „Weiterarbeiten“
    /// (gehört dem Aufrufer); AChanged: Bereich neu zeichnen.</summary>
    constructor Create(const AMessage: TProc<string>; AChanges: TDictionary<string, TAtlasWorkTab>;
      const AChanged: TProc);
    /// <inheritdoc/>
    procedure Stop; override;
    /// <summary>welcomePage.continue.issues (mit Willkommensseite und „Weiterarbeiten“) an?</summary>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure ProjectWritten(const ATarget: string; const ASnapshot: TAtlasContinueSnapshot); override;
    function Source: IAtlasContinueIssuesSource; override;
    { IAtlasIssueWork (über TAtlasWelcomeIssueWork weiter unten) }
    /// <summary>Sichert den Stand des offenen Projekts unter dem bisherigen Issue AIssue.</summary>
    procedure SaveIssue(const AProject: string; const AIssue: TAtlasIssueWorkIssue);
    /// <summary>Gibt es einen gespeicherten Stand des Issues AKey zu AProject?</summary>
    function HasState(const AProject, AKey: string): Boolean;
    /// <summary>Fragt, ob der gespeicherte Stand des Issues AKey fortgesetzt werden soll.</summary>
    procedure OfferRestore(const AProject, AKey: string);
    /// <summary>Ohne Rückfrage wiederherstellen (#2127, „Weiterarbeiten“ an einem wieder geöffneten Issue).</summary>
    procedure Restore(const AProject, AKey: string);
    /// <summary>Gespeicherten Arbeitsstand von AKey verwerfen (#2135, Beenden als „nicht geplant“ oder
    /// „Duplikat“).</summary>
    procedure Forget(const AProject, AKey: string);
    /// <summary>Zustände im Tracker geändert: neu zeichnen.</summary>
    procedure StatusesChanged;
    { IAtlasContinueIssuesSource }
    /// <inheritdoc/>
    function IssuesEnabled: Boolean;
    /// <inheritdoc/>
    function IssueRows: TAtlasIssueWorkRows;
    /// <inheritdoc/>
    function IssuesNotice: string;
    /// <inheritdoc/>
    procedure ResumeIssue(const AProject, AKey: string);
  end;

  TAtlasWelcomeIssueWork = class(TInterfacedObject, IAtlasIssueWork)
  private
    FIssues: TFunc<TAtlasIdeContinueIssues>;
    /// <summary>Arbeitsstand je Issue der laufenden Seite; nil ohne.</summary>
    function Issues: TAtlasIdeContinueIssues;
  public
    /// <summary>AIssues: Arbeitsstand je Issue der laufenden Seite, nil ohne.</summary>
    constructor Create(const AIssues: TFunc<TAtlasIdeContinueIssues>);
    /// <summary>Über AScope als IAtlasIssueWork bereitstellen.</summary>
    class function Provide(const AScope: IAtlasModuleScope;
      const AIssues: TFunc<TAtlasIdeContinueIssues>): IAtlasRegistration; static;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure SaveIssue(const AProject: string; const AIssue: TAtlasIssueWorkIssue);
    /// <inheritdoc/>
    function HasState(const AProject, AKey: string): Boolean;
    /// <inheritdoc/>
    procedure OfferRestore(const AProject, AKey: string);
    /// <inheritdoc/>
    procedure Restore(const AProject, AKey: string);
    /// <inheritdoc/>
    procedure Forget(const AProject, AKey: string);
    /// <inheritdoc/>
    procedure StatusesChanged;
  end;

implementation

uses
  System.UITypes,
  System.DateUtils,
  Vcl.Dialogs,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Summary,
  Atlas.Plugin.Settings.Values,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Welcome.Page.Settings,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Welcome.Shell.Neighbors,
  Atlas.IDE.Welcome.Shell.Search,
  Atlas.IDE.Welcome.Page.Hosting.ContinueIssues;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function StateKindOf(AStatus: TAtlasIssueWorkStatus): TAtlasIssueStateKind;
begin
  case AStatus of
    TAtlasIssueWorkStatus.Open:
      Result := TAtlasIssueStateKind.Open;
    TAtlasIssueWorkStatus.Resolved:
      Result := TAtlasIssueStateKind.Resolved;
  else
    Result := TAtlasIssueStateKind.Unknown;
  end;
end;

/// <summary>Hinweis auf fehlende Dateien beim Fortsetzen; '' ohne.</summary>
function MissingFilesText(const AMissing: TArray<string>): string;
begin
  Result := '';
  if Length(AMissing) > 0 then
  begin
    Result := TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeContinueMissing,
      [TAtlasContinueSession.MissingNames(AMissing)]);
  end;
end;

/// <summary>Im Hintergrund: ausgecheckter Branch und ob es AStored gibt; AKnown False, wenn die Versionsverwaltung
/// nicht antwortet (dann bleibt der Branch).</summary>
procedure ProbeBranch(const AFolder, AStored: string; out ACurrent: string; out AExists, AKnown: Boolean);
var
  mVcs: IAtlasVersionControl;
  mHead: TAtlasVcsHead;
  mBranching: IAtlasVcsBranching;
begin
  ACurrent := '';
  AExists := False;
  AKnown := False;
  mVcs := TAtlasIdeVcs.ForFolder(AFolder, TAtlasWelcomeContinue.cCallTimeoutMs);
  if (mVcs = nil) or (mVcs.Head(mHead) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  ACurrent := mHead.Branch;
  if SameText(ACurrent, AStored) then
  begin
    AExists := True;
    AKnown := True;
    Exit;
  end;
  AKnown := Supports(mVcs, IAtlasVcsBranching, mBranching) and
    (mBranching.BranchExists(AStored, AExists) = TAtlasVcsOutcome.Ok);
end;

{ TAtlasIdeContinueIssues }

constructor TAtlasIdeContinueIssues.Create(const AMessage: TProc<string>; AChanges: TDictionary<string, TAtlasWorkTab>;
  const AChanged: TProc);
begin
  inherited Create;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FChanges := AChanges;
  FChanged := AChanged;
end;

procedure TAtlasIdeContinueIssues.Changed;
begin
  if not FStopped and Assigned(FChanged) then
  begin
    FChanged();
  end;
end;

function TAtlasIdeContinueIssues.SinceChanges: TArray<TAtlasWorkTab>;
begin
  Result := nil;
  if FChanges <> nil then
  begin
    Result := TAtlasWelcomeContinueIssues.ChangesSince(FChanges.Values.ToArray, FSince);
  end;
end;

function TAtlasIdeContinueIssues.StatesOf(const AProject: string;
  const AKeys: TArray<string>): TArray<TAtlasIssueStateKind>;
var
  mSource: IAtlasIssueWorkSource;
  mInfo: TAtlasIssueWorkInfo;
  mFoundKeys: TArray<string>;
  mFoundStates: TArray<TAtlasIssueStateKind>;
begin
  mFoundKeys := nil;
  mFoundStates := nil;
  if (Length(AKeys) > 0) and TAtlasWelcomeNeighbors.IssueWorkSource(mSource) then
  begin
    for mInfo in mSource.Statuses(AProject, AKeys) do
    begin
      mFoundKeys := mFoundKeys + [mInfo.Key];
      mFoundStates := mFoundStates + [StateKindOf(mInfo.Status)];
    end;
  end;
  Result := TAtlasWelcomeContinueIssues.MatchStates(AKeys, mFoundKeys, mFoundStates);
end;

function TAtlasIdeContinueIssues.FindEntry(const AProject, AKey: string; out ATarget: string;
  out AEntry: TAtlasIssueWorkEntry): Boolean;
var
  mCandidates: TArray<string>;
  mCandidate: string;
  mSummary: TAtlasProjectSummary;
  mEntries: TAtlasIssueWorkEntries;
begin
  ATarget := '';
  AEntry := Default(TAtlasIssueWorkEntry);
  Result := False;
  if (AProject = '') or (AKey = '') then
  begin
    Exit;
  end;
  // Gespeichert wird unter der offenen Projektgruppe, sonst unter dem Projekt.
  mCandidates := TArray<string>.Create(TAtlasIdeContinueEditor.TargetOf(AProject), AProject);
  for mCandidate in mCandidates do
  begin
    if (mCandidate <> '') and TAtlasProjectSummaries.Load(TAtlasIdeProjectSummaries.Folder, mCandidate, mSummary) and
      TAtlasWelcomeContinueIssues.Read(mSummary, mEntries) and
      TAtlasWelcomeContinueIssues.Find(mEntries, AKey, AEntry) and (AEntry.State.TabCount > 0) then
    begin
      ATarget := mCandidate;
      Exit(True);
    end;
  end;
end;

procedure TAtlasIdeContinueIssues.Store(const ATarget: string; const AIssue: TAtlasIssueWorkIssue;
  const ASnapshot: TAtlasContinueSnapshot);
var
  mRoot: string;
  mSummary: TAtlasProjectSummary;
  mEntries: TAtlasIssueWorkEntries;
  mOld, mEntry: TAtlasIssueWorkEntry;
  mResolved: TArray<string>;
  mCount: Integer;
begin
  if (ATarget = '') or (Trim(AIssue.Key) = '') or (Length(ASnapshot.Tabs) = 0) then
  begin
    Exit;
  end;
  mRoot := TAtlasIdeProjectSummaries.Folder;
  mEntries := nil;
  if TAtlasProjectSummaries.Load(mRoot, ATarget, mSummary) then
  begin
    TAtlasWelcomeContinueIssues.Read(mSummary, mEntries);
  end;
  if not TAtlasWelcomeContinueIssues.Find(mEntries, AIssue.Key, mOld) then
  begin
    mOld := TAtlasIssueWorkEntry.Create(AIssue.Key, '', '', TAtlasWorkState.Empty);
  end;
  mEntry := TAtlasWelcomeContinueIssues.KeepNames(TAtlasIssueWorkEntry.Create(AIssue.Key, AIssue.Title,
    AIssue.Branch, TAtlasWelcomeContinue.Build(ASnapshot.Tabs, ASnapshot.Active, SinceChanges, mOld.State, NowUtc)),
    mOld);
  // Behobene Issues fallen beim Speichern heraus.
  mResolved := TAtlasWelcomeContinueIssues.ResolvedKeys(TAtlasWelcomeContinueIssues.Keys(mEntries),
    StatesOf(ATarget, TAtlasWelcomeContinueIssues.Keys(mEntries)));
  mCount := TAtlasWelcomeSettings.Current.WelcomePageContinueIssuesCount;
  mEntries := TAtlasWelcomeContinueIssues.Store(TAtlasWelcomeContinueIssues.Without(mEntries, mResolved), mEntry,
    mCount);
  TAtlasProjectSummaries.Update(mRoot, ATarget,
    procedure(var ASummary: TAtlasProjectSummary)
    begin
      TAtlasWelcomeContinueIssues.Write(ASummary, mEntries);
    end);
end;

procedure TAtlasIdeContinueIssues.BranchChecked(const AProject: string; const AEntry: TAtlasIssueWorkEntry;
  AStep: TAtlasIssueBranchStep; const ACurrent: string);
begin
  case AStep of
    TAtlasIssueBranchStep.Missing:
      begin
        // Branch nicht mehr vorhanden: nur die Reiter.
        FNotice := TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeIssuesBranchMissing, [AEntry.Branch]);
        FMessage.Say(FNotice);
        OpenPlan(AProject, AEntry);
      end;
    TAtlasIssueBranchStep.Ask:
      case MessageDlg(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeIssuesSwitchPrompt,
        [AEntry.Key, AEntry.Branch, ACurrent, sLineBreak, sLineBreak]), mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
        mrYes:
          SwitchThenOpen(AProject, AEntry);
        mrNo:
          OpenPlan(AProject, AEntry);
      end;
  else
    OpenPlan(AProject, AEntry);
  end;
end;

procedure TAtlasIdeContinueIssues.SwitchThenOpen(const AProject: string; const AEntry: TAtlasIssueWorkEntry);
var
  mKeep: IAtlasContinueIssuesSource;
  mFolder, mBranch, mProject: string;
  mEntry: TAtlasIssueWorkEntry;
  mOutcome: TAtlasVcsOutcome;
begin
  mKeep := Self;
  mFolder := ExtractFileDir(AProject);
  mBranch := AEntry.Branch;
  mProject := AProject;
  mEntry := AEntry;
  mOutcome := TAtlasVcsOutcome.Failed;
  if not TAtlasIdeVcs.Run(
    procedure
    var
      Branching: IAtlasVcsBranching;
    begin
      if Supports(TAtlasIdeVcs.ForFolder(mFolder), IAtlasVcsBranching, Branching) then
      begin
        mOutcome := Branching.SwitchBranch(mBranch);
      end;
    end,
    procedure
    begin
      if (mKeep = nil) or FStopped then
      begin
        Exit;
      end;
      // Wechsel gescheitert (z. B. lokale Änderungen): Grund melden, die Reiter trotzdem öffnen.
      if mOutcome <> TAtlasVcsOutcome.Ok then
      begin
        FNotice := TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeIssuesSwitchFailed,
          [mBranch, AtlasVcsOutcomeName(mOutcome)]);
        FMessage.Say(FNotice);
      end;
      OpenPlan(mProject, mEntry);
    end) then
  begin
    OpenPlan(AProject, AEntry);
  end;
end;

procedure TAtlasIdeContinueIssues.OpenPlan(const AProject: string; const AEntry: TAtlasIssueWorkEntry);
var
  mProject: string;
  mEntry: TAtlasIssueWorkEntry;
begin
  mProject := AProject;
  mEntry := AEntry;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Plan: TAtlasContinuePlan;
      Tab: TAtlasWorkTab;
      Missing: string;
    begin
      Plan := TAtlasWelcomeContinue.Plan(mProject, mEntry.State,
        function(const AFileName: string): Boolean
        begin
          Result := FileExists(AFileName);
        end);
      Missing := MissingFilesText(Plan.Missing);
      if Missing <> '' then
      begin
        FMessage.Say(Missing);
        FNotice := Trim(FNotice + ' ' + Missing);
      end;
      TAtlasIdeContinueEditor.EnsureProject(mProject);
      // Reiter in ihrer Reihenfolge; danach den zuvor aktiven noch einmal, damit er vorn liegt.
      for Tab in Plan.Open do
      begin
        TAtlasIdeContinueEditor.OpenTab(Tab);
      end;
      if TAtlasContinueSession.ActiveInPlan(Plan.Active, Length(Plan.Open)) then
      begin
        TAtlasIdeContinueEditor.OpenTab(Plan.Open[Plan.Active]);
      end;
      Changed;
    end);
end;

procedure TAtlasIdeContinueIssues.Stop;
begin
  FStopped := True;
  FChanges := nil;
  FChanged := nil;
end;

function TAtlasIdeContinueIssues.Enabled: Boolean;
var
  mWelcome: TAtlasWelcomeSettings;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  mWelcome := TAtlasWelcomeSettings.From(mSettings);
  Result := not FStopped and mSettings.WelcomePage and mWelcome.WelcomePageContinue and
    mWelcome.WelcomePageContinueIssues;
end;

function TAtlasIdeContinueIssues.Source: IAtlasContinueIssuesSource;
begin
  Result := Self;
end;

procedure TAtlasIdeContinueIssues.ProjectWritten(const ATarget: string; const ASnapshot: TAtlasContinueSnapshot);
var
  mSource: IAtlasIssueWorkSource;
  mIssue: TAtlasIssueWorkIssue;
begin
  if not Enabled or not TAtlasWelcomeNeighbors.IssueWorkSource(mSource) or
    not mSource.ActiveIssue(ATarget, mIssue) then
  begin
    Exit;
  end;
  Store(ATarget, mIssue, ASnapshot);
end;

procedure TAtlasIdeContinueIssues.SaveIssue(const AProject: string; const AIssue: TAtlasIssueWorkIssue);
var
  mTarget: string;
begin
  if not Enabled or (Trim(AIssue.Key) = '') or (FChanges = nil) then
  begin
    Exit;
  end;
  // Nur das offene Projekt (bzw. seine Gruppe) hat Reiter, die zu AIssue gehören.
  mTarget := TAtlasIdeContinueEditor.CurrentTarget;
  if (mTarget = '') or not TPathKeys.Same(mTarget, TAtlasIdeContinueEditor.TargetOf(AProject)) then
  begin
    Exit;
  end;
  Store(mTarget, AIssue, TAtlasIdeContinueEditor.TakeSnapshot(FChanges));
  // Änderungen ab jetzt gehören zum nächsten Issue.
  FSince := NowUtc;
  Changed;
end;

function TAtlasIdeContinueIssues.HasState(const AProject, AKey: string): Boolean;
var
  mTarget: string;
  mEntry: TAtlasIssueWorkEntry;
begin
  Result := Enabled and FindEntry(AProject, AKey, mTarget, mEntry);
end;

procedure TAtlasIdeContinueIssues.OfferRestore(const AProject, AKey: string);
var
  mTarget: string;
  mEntry: TAtlasIssueWorkEntry;
begin
  if not Enabled or not FindEntry(AProject, AKey, mTarget, mEntry) then
  begin
    Exit;
  end;
  if MessageDlg(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeIssuesRestorePrompt,
    [mEntry.Key, TAtlasContinueIssueTexts.TabsText(mEntry.State.TabCount)]), mtConfirmation, [mbYes, mbNo],
    0) = mrYes then
  begin
    ResumeIssue(mTarget, mEntry.Key);
  end;
end;

procedure TAtlasIdeContinueIssues.Restore(const AProject, AKey: string);
var
  mTarget: string;
  mEntry: TAtlasIssueWorkEntry;
begin
  if Enabled and FindEntry(AProject, AKey, mTarget, mEntry) then
  begin
    ResumeIssue(mTarget, mEntry.Key);
  end;
end;

procedure TAtlasIdeContinueIssues.Forget(const AProject, AKey: string);
var
  mTarget, mKey: string;
  mEntry: TAtlasIssueWorkEntry;
begin
  if FStopped or not FindEntry(AProject, AKey, mTarget, mEntry) then
  begin
    Exit;
  end;
  mKey := mEntry.Key;
  TAtlasProjectSummaries.Update(TAtlasIdeProjectSummaries.Folder, mTarget,
    procedure(var ASummary: TAtlasProjectSummary)
    var
      mEntries: TAtlasIssueWorkEntries;
    begin
      if TAtlasWelcomeContinueIssues.Read(ASummary, mEntries) then
      begin
        TAtlasWelcomeContinueIssues.Write(ASummary,
          TAtlasWelcomeContinueIssues.Without(mEntries, TArray<string>.Create(mKey)));
      end;
    end);
  Changed;
end;

procedure TAtlasIdeContinueIssues.StatusesChanged;
begin
  Changed;
end;

function TAtlasIdeContinueIssues.IssuesEnabled: Boolean;
var
  mSource: IAtlasIssueWorkSource;
begin
  // Ohne Tracker-Modul kein Reiter.
  Result := Enabled and TAtlasWelcomeNeighbors.IssueWorkSource(mSource);
end;

function TAtlasIdeContinueIssues.IssueRows: TAtlasIssueWorkRows;
var
  mProjects: TArray<string>;
  mRoot, mCurrent: string;
  mOwner: TAtlasIdeContinueIssues;
begin
  Result := nil;
  if not IssuesEnabled then
  begin
    Exit;
  end;
  // Das offene Projekt zuerst: Beim Wechsel des Issues ist es noch offen.
  mProjects := nil;
  mCurrent := TAtlasIdeContinueEditor.CurrentTarget;
  if mCurrent <> '' then
  begin
    mProjects := mProjects + [mCurrent];
  end;
  try
    mProjects := mProjects + TAtlasIdeWelcomeSearch.ClosedProjects;
  except
    // Registry nicht lesbar: nur das offene Projekt.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
  mRoot := TAtlasIdeProjectSummaries.Folder;
  mOwner := Self;
  Result := TAtlasWelcomeContinueIssues.Rows(mProjects,
    function(const AProject: string; out ASummary: TAtlasProjectSummary): Boolean
    begin
      Result := TAtlasProjectSummaries.Load(mRoot, AProject, ASummary);
    end,
    function(const AProject: string; const AKeys: TArray<string>): TArray<TAtlasIssueStateKind>
    begin
      Result := mOwner.StatesOf(AProject, AKeys);
    end,
    TAtlasWelcomeSettings.Current.WelcomePageContinueIssuesCount);
end;

function TAtlasIdeContinueIssues.IssuesNotice: string;
begin
  Result := '';
  if IssuesEnabled then
  begin
    Result := FNotice;
  end;
end;

procedure TAtlasIdeContinueIssues.ResumeIssue(const AProject, AKey: string);
var
  mTarget, mFolder, mStored, mCurrent: string;
  mEntry: TAtlasIssueWorkEntry;
  mKeep: IAtlasContinueIssuesSource;
  mExists, mKnown: Boolean;
begin
  if not Enabled then
  begin
    FMessage.Say(TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeContinueDisabled));
    Exit;
  end;
  if not FindEntry(AProject, AKey, mTarget, mEntry) then
  begin
    FMessage.Say(TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeContinueNothing));
    Exit;
  end;
  if not FileExists(mTarget) then
  begin
    FMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeProjectsMissing, [mTarget]));
    Exit;
  end;
  FNotice := '';
  if mEntry.Branch = '' then
  begin
    OpenPlan(mTarget, mEntry);
    Exit;
  end;
  // Branch im Hintergrund prüfen; Rückfrage und Öffnen im Hauptthread.
  mKeep := Self;
  mFolder := ExtractFileDir(mTarget);
  mStored := mEntry.Branch;
  mCurrent := '';
  mExists := False;
  mKnown := False;
  if not TAtlasIdeVcs.Run(
    procedure
    begin
      ProbeBranch(mFolder, mStored, mCurrent, mExists, mKnown);
    end,
    procedure
    var
      Step: TAtlasIssueBranchStep;
    begin
      if (mKeep = nil) or FStopped then
      begin
        Exit;
      end;
      Step := TAtlasIssueBranchStep.Keep;
      if mKnown then
      begin
        Step := TAtlasWelcomeContinueIssues.BranchStep(mStored, mCurrent, mExists);
      end;
      BranchChecked(mTarget, mEntry, Step, mCurrent);
    end) then
  begin
    OpenPlan(mTarget, mEntry);
  end;
end;

{ TAtlasWelcomeIssueWork }

constructor TAtlasWelcomeIssueWork.Create(const AIssues: TFunc<TAtlasIdeContinueIssues>);
begin
  inherited Create;
  FIssues := AIssues;
end;

function TAtlasWelcomeIssueWork.Issues: TAtlasIdeContinueIssues;
begin
  Result := nil;
  if Assigned(FIssues) then
  begin
    Result := FIssues();
  end;
end;

class function TAtlasWelcomeIssueWork.Provide(const AScope: IAtlasModuleScope;
  const AIssues: TFunc<TAtlasIdeContinueIssues>): IAtlasRegistration;
begin
  Result := AScope.Provide(IAtlasIssueWork, TAtlasWelcomeIssueWork.Create(AIssues) as IAtlasIssueWork);
end;

function TAtlasWelcomeIssueWork.Enabled: Boolean;
var
  mIssues: TAtlasIdeContinueIssues;
begin
  mIssues := Issues;
  Result := (mIssues <> nil) and mIssues.Enabled;
end;

procedure TAtlasWelcomeIssueWork.SaveIssue(const AProject: string; const AIssue: TAtlasIssueWorkIssue);
var
  mIssues: TAtlasIdeContinueIssues;
  mProject: string;
  mIssue: TAtlasIssueWorkIssue;
begin
  mIssues := Issues;
  mProject := AProject;
  mIssue := AIssue;
  if mIssues <> nil then
  begin
    // Keine Exception zurück in den Tracker: Sein „Beginnen“ läuft weiter.
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        mIssues.SaveIssue(mProject, mIssue);
      end);
  end;
end;

function TAtlasWelcomeIssueWork.HasState(const AProject, AKey: string): Boolean;
var
  mIssues: TAtlasIdeContinueIssues;
begin
  mIssues := Issues;
  Result := (mIssues <> nil) and mIssues.HasState(AProject, AKey);
end;

procedure TAtlasWelcomeIssueWork.OfferRestore(const AProject, AKey: string);
var
  mIssues: TAtlasIdeContinueIssues;
  mProject, mKey: string;
begin
  mIssues := Issues;
  mProject := AProject;
  mKey := AKey;
  if mIssues <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        mIssues.OfferRestore(mProject, mKey);
      end);
  end;
end;

procedure TAtlasWelcomeIssueWork.Restore(const AProject, AKey: string);
var
  mIssues: TAtlasIdeContinueIssues;
  mProject, mKey: string;
begin
  mIssues := Issues;
  mProject := AProject;
  mKey := AKey;
  if (mIssues <> nil) and mIssues.HasState(mProject, mKey) then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        mIssues.Restore(mProject, mKey);
      end);
  end;
end;

procedure TAtlasWelcomeIssueWork.Forget(const AProject, AKey: string);
var
  mIssues: TAtlasIdeContinueIssues;
  mProject, mKey: string;
begin
  mIssues := Issues;
  mProject := AProject;
  mKey := AKey;
  if mIssues <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        mIssues.Forget(mProject, mKey);
      end);
  end;
end;

procedure TAtlasWelcomeIssueWork.StatusesChanged;
var
  mIssues: TAtlasIdeContinueIssues;
begin
  mIssues := Issues;
  if mIssues <> nil then
  begin
    mIssues.StatusesChanged;
  end;
end;

end.
