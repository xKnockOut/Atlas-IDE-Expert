/// <summary>„Prüfen“: Branch eines Issues auschecken, bauen, Tests ausführen, Ergebnis in den Tracker schreiben,
/// zurückkehren.</summary>
/// <remarks>
/// „Prüfen“ (#2126): Branch eines Issues auschecken, bauen, die betroffenen
/// Tests ausführen und das Ergebnis in den Tracker schreiben; danach zurück auf
/// den eigenen Stand. Dialog über FContext.Environment.Views.Review (IAtlasReviewDialogs,
/// in der IDE Atlas.IDE.Tracker.Issues.Hosting.ReviewDialog, nicht modal).
/// - Eigener Stand: Arbeitsstand des aktiven Issues sichern (IAtlasIssueWork,
///   #2052), eigenen Branch aus dem Stand der Arbeitskopie merken.
/// - Im Hintergrund: Stand, lokale Änderungen und alle Branches; Kandidaten aus
///   Muster und Kennung (TAtlasTrackerReview.Candidates). Bei genau einem
///   wechselt Atlas gleich, sonst wählt der Benutzer im Dialog.
/// - Build über IAtlasBuildRequests des Moduls Build-Pipeline (aktive
///   Konfiguration, issues.reviewBuild), danach der Befehl
///   Atlas.RunAffectedTests; beides und das aktive Projekt reicht die Shell über
///   FContext.Environment.Views.Services herein. Das Ende meldet das Modul Tests über
///   IAtlasTestsListener (Atlas.IDE.Tracker.Adapters.Review an IAtlasReviewTests,
///   angemeldet in Atlas.IDE.Tracker.Shell.MyIssues).
/// - „Senden“ schreibt über TAtlasIdeTrackerSync.Apply. Der Rückweg wechselt auf
///   den eigenen Branch und stellt den Arbeitsstand ohne Rückfrage her.
/// - Rechte (#2437, AWriteRights): Ohne „Issue bearbeiten“ bzw. „Kommentieren“
///   sperrt der Dialog „Senden“ bzw. das Kommentarfeld und folgt neu gelesenen
///   Rechten, solange er offen ist.
/// - Regel 3: Nach Stop erreicht kein Rückruf mehr den Ablauf (FStopped,
///   Laufnummer, Forget beim Build); der Dialog schließt.
/// Hauptthread; Versionsverwaltung im Hintergrund (TAtlasTrackerVcs.Run). Protokoll
/// ohne Kennung, Branch oder Pfad.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeReview;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.SyncPlan,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Internals.Vcs;

type
  /// <summary>Was der Hintergrund über die Arbeitskopie herausfindet.</summary>
  TAtlasReviewInspection = record
    Kind: TAtlasVcsKind;
    Head: TAtlasVcsHead;
    /// <summary>Lokale Änderungen der Arbeitskopie.</summary>
    Changes: Integer;
    /// <summary>Branches des Issues (Muster, dann Kennung).</summary>
    Candidates: TArray<string>;
    /// <summary>Alle Branches, wenn keiner die Kennung trägt.</summary>
    Choices: TArray<string>;
    /// <summary>Im Hintergrund: Stand, Änderungen und Branches von AFolder; Kandidaten nach Muster aus AOptions
    /// und nach der Kennung aus ARequest.</summary>
    procedure Inspect(const AVcs: TAtlasTrackerVcs; const AFolder: string;
      const ARequest: TAtlasIssueDevelopmentRequest;
      const AOptions: TAtlasIssuesOptions; const AIssue: TAtlasTrackerIssue);
  end;

  TAtlasIdeIssueReview = class(TInterfacedObject, IAtlasReviewTests)
  public const
    /// <summary>Befehl des Moduls Tests: betroffene Tests des aktiven Projekts ausführen (#1353).</summary>
    cAffectedTests = 'Atlas.RunAffectedTests';
  private
    FContext: TAtlasIdeIssuesContext;
    FSync: TAtlasIdeTrackerSync;
    FDialog: IAtlasReviewDialog;
    FRules: IAtlasReviewRules;
    FState: TAtlasReviewState;
    FInspection: TAtlasReviewInspection;
    FProject: string;
    FFolder: string;
    FTarget: TAtlasTrackerTarget;
    FRun: Integer;
    FStopped: Boolean;
    /// <summary>Sperren ohne Recht (#2437); folgen dem offenen Dialog, gehören dem Besitzer.</summary>
    FWriteRights: TAtlasTrackerWriteRights;
    /// <summary>Gehört ARun zur laufenden Prüfung mit offenem Dialog?</summary>
    function Current(ARun: Integer): Boolean;
    /// <summary>Dialog „Prüfen“ für AIssue öffnen.</summary>
    procedure OpenDialog(const AIssue: TAtlasTrackerIssue);
    /// <summary>Ereignisse des Dialogs; sie halten das Objekt, bis der Dialog sie löst.</summary>
    function DialogEvents: TAtlasReviewDialogEvents;
    /// <summary>Zustände und Felder des Trackers im Hintergrund lesen.</summary>
    procedure ReadStates;
    /// <summary>Arbeitskopie zum Issue AIssue im Hintergrund untersuchen (Art, Branches, Änderungen).</summary>
    procedure Inspect(const AIssue: TAtlasTrackerIssue; const AOptions: TAtlasIssuesOptions);
    /// <summary>Ergebnis der Untersuchung übernehmen und den nächsten Schritt anbieten.</summary>
    procedure Inspected(const AInspection: TAtlasReviewInspection);
    /// <summary>Branch zur Auswahl anbieten.</summary>
    procedure AskBranch;
    /// <summary>Auf den Branch ABranch wechseln; bei lokalen Änderungen vorher fragen.</summary>
    procedure Switch(const ABranch: string);
    /// <summary>Ergebnis des Wechsels: weiter zum Bauen, sonst Grund zeigen und einen anderen Branch wählen
    /// lassen.</summary>
    procedure Switched(AOutcome: TAtlasVcsOutcome);
    /// <summary>Bauen starten, wenn der Schritt wartet.</summary>
    procedure StartBuild;
    /// <summary>Ohne Build-Ergebnis: Grund AReason zeigen, die Tests entfallen.</summary>
    procedure NotBuilt(const AReason: string);
    /// <summary>Build beendet: Bericht AReport übernehmen bzw. Fehler AError zeigen.</summary>
    procedure BuildDone(const AReport: TAtlasBuildReport; const AError: string);
    /// <summary>Betroffene Tests starten, wenn der Schritt wartet.</summary>
    procedure StartTests;
    /// <summary>Änderung AChange in den Tracker schreiben; ADone mit dem Ergebnis.</summary>
    procedure Send(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone);
    /// <summary>Dialog geschlossen; mit AReturn zurück auf den eigenen Stand.</summary>
    procedure Closed(AReturn: Boolean);
    /// <summary>Im Hintergrund zurück auf den Stand vor der Prüfung.</summary>
    procedure GoBack(const AState: TAtlasReviewState);
    /// <summary>Ergebnis der Rückkehr im Projekt AProject mit der Arbeitskopie AFolder melden. Beide übergibt GoBack:
    /// Bis dahin kann eine neue Prüfung in einem anderen Projekt laufen.</summary>
    procedure WentBack(const AProject, AFolder: string; const AState: TAtlasReviewState; AOutcome: TAtlasVcsOutcome);
    /// <summary>Stand der Schritte im Dialog zeigen.</summary>
    procedure ShowState;
    /// <summary>Dialog schließen und vergessen.</summary>
    procedure CloseDialog;
    /// <summary>Branch der Arbeitskopie AFolder hat gewechselt: gemerkten Stand vergessen und AProject auf der
    /// Willkommensseite nachziehen.</summary>
    procedure Moved(const AProject, AFolder: string);
    /// <summary>Zu bauendes Projekt; bei einem Ordner als Tracker-Projekt das aktive Projekt der IDE.</summary>
    function BuildProject: string;
    /// <summary>Build-Aufträge des Moduls Build-Pipeline; nil ohne.</summary>
    function BuildRequests: IAtlasBuildRequests;
    /// <summary>Gibt es den Befehl AId in der Palette?</summary>
    function HasCommand(const AId: string): Boolean;
  public
    /// <summary>AContext, ASync und AWriteRights (nicht nil) gehören „Meine Issues“ und leben bis Stop.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; ASync: TAtlasIdeTrackerSync;
      AWriteRights: TAtlasTrackerWriteRights);
    /// <summary>„Prüfen“ für AIssue im Projekt des Bereichs; läuft schon eine Prüfung, kommt ihr Dialog nach vorn.
    /// </summary>
    procedure Review(const AIssue: TAtlasTrackerIssue; const AOptions: TAtlasIssuesOptions);
    /// <summary>Beim Stoppen: Dialog schließen, Build vergessen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Ist der Dialog offen?</summary>
    function Busy: Boolean;
    /// <summary>Ende der betroffenen Tests (IAtlasReviewTests, über Atlas.IDE.Tracker.Adapters.Review).</summary>
    procedure TestsFinished(APassed, AFailed: Integer);
  end;

implementation

uses
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Services,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.IssueWorkLink,
  Atlas.IDE.Tracker.Issues.Internals.WorkingCopies,
  Atlas.IDE.Tracker.Issues.Internals.Review,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

const
  /// <summary>Zeitlimit je Aufruf der Versionsverwaltung.</summary>
  cVcsTimeoutMs = 30000;
  cLogReview = 'Review: %s, %d candidates';
  cLogBack = 'Review: back %s';

/// <summary>Im Hintergrund auf ABranch wechseln; Failed ohne Versionsverwaltung.</summary>
function SwitchTo(const AVcs: TAtlasTrackerVcs; const AFolder, ABranch: string;
  const ASvn: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
var
  mBranching: IAtlasVcsBranching;
begin
  Result := TAtlasVcsOutcome.Failed;
  if Supports(AVcs.ForFolderAtLeast(AFolder, cVcsTimeoutMs), IAtlasVcsBranching,
    mBranching) then
  begin
    Result := mBranching.SwitchBranch(ABranch, ASvn);
  end;
end;

{ TAtlasReviewInspection }

procedure TAtlasReviewInspection.Inspect(const AVcs: TAtlasTrackerVcs; const AFolder: string;
  const ARequest: TAtlasIssueDevelopmentRequest;
  const AOptions: TAtlasIssuesOptions; const AIssue: TAtlasTrackerIssue);
var
  mVcs: IAtlasVersionControl;
  mHistory: IAtlasVcsHistory;
  mItems: TArray<TAtlasVcsChange>;
  mRefs: TArray<TAtlasVcsRef>;
begin
  mVcs := AVcs.ForFolderAtLeast(AFolder, cVcsTimeoutMs);
  if mVcs = nil then
  begin
    Exit;
  end;
  Kind := mVcs.Kind;
  if mVcs.Head(Head) <> TAtlasVcsOutcome.Ok then
  begin
    Head := TAtlasVcsHead.Empty;
  end;
  if mVcs.Changes(mItems) = TAtlasVcsOutcome.Ok then
  begin
    Changes := TAtlasVcsBranchPlan.LocalChanges(mItems);
  end;
  if not Supports(mVcs, IAtlasVcsHistory, mHistory) or 
    (mHistory.AllBranches(ARequest.Svn, mRefs) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  Candidates := TAtlasTrackerReview.Candidates(ARequest, TAtlasTrackerReview.PlannedBranch(Kind, AOptions, AIssue),
    mRefs);
  Choices := TAtlasTrackerReview.AllBranches(mRefs);
end;

/// <summary>Zeigt Sperren in ADialog (#2437); nach dem Schließen wirkungslos. Eigene Routine: Die Methodenreferenz hält
/// nur den Dialog.</summary>
function DialogLocksShow(const ADialog: IAtlasReviewDialog): TAtlasTrackerLocksShow;
var
  mDialog: IAtlasReviewDialog;
begin
  mDialog := ADialog;
  Result :=
    procedure(const ALocks: TAtlasTrackerWriteLocks)
    begin
      mDialog.SetLocks(ALocks);
    end;
end;

{ TAtlasIdeIssueReview }

function TAtlasIdeIssueReview.BuildRequests: IAtlasBuildRequests;
begin
  Result := nil;
  if Assigned(FContext.Environment.Views.Services.BuildRequests) then
  begin
    Result := FContext.Environment.Views.Services.BuildRequests();
  end;
end;

function TAtlasIdeIssueReview.HasCommand(const AId: string): Boolean;
var
  mServices: TAtlasTrackerServices;
begin
  mServices := FContext.Environment.Views.Services;
  Result := Assigned(mServices.HasCommand) and mServices.HasCommand(AId);
end;

constructor TAtlasIdeIssueReview.Create(AContext: TAtlasIdeIssuesContext; ASync: TAtlasIdeTrackerSync;
  AWriteRights: TAtlasTrackerWriteRights);
begin
  inherited Create;
  FContext := AContext;
  FSync := ASync;
  FWriteRights := AWriteRights;
end;

function TAtlasIdeIssueReview.Current(ARun: Integer): Boolean;
begin
  Result := not FStopped and (FRun = ARun) and (FDialog <> nil);
end;

procedure TAtlasIdeIssueReview.OpenDialog(const AIssue: TAtlasTrackerIssue);
var
  mAsk: TAtlasReviewAsk;
  mOptions: TAtlasTrackerSyncOptions;
  mRight: TAtlasTrackerRightAsk;
  mProvider: IAtlasTrackerProvider;
begin
  mOptions := TAtlasIdeTrackerSync.Options(FTarget);
  mRight := TAtlasTrackerRightAsk.ForIssue(FTarget, AIssue.Key, AIssue.Author);
  mProvider := FContext.ProviderOf(FTarget.Provider);
  FRules := TAtlasReviewRules.Create(mOptions);
  mAsk := Default(TAtlasReviewAsk);
  mAsk.State := FState;
  mAsk.Template := TAtlasTrackerReview.CommentFor(TAtlasTrackerIssuesSettings.Current.IssuesReviewComment,
    TAtlasStrings.Language = TAtlasLanguage.English);
  mAsk.Rules := FRules;
  mAsk.Locks := FWriteRights.Locks(mRight, mOptions, mProvider);
  // Kommentar-Editor (#1278) mit eigenem Entwurfsfeld; die Vorlage ist kein Entwurf.
  mAsk.Assist := FSync.Comments.AssistOf(FTarget, FState.Key, TAtlasCommentDrafts.cFieldReview);
  mAsk.Audience := FSync.Comments.AudienceOf(FTarget, FState.Key);
  FDialog := FContext.Environment.Views.Review.Open(mAsk);
  if FDialog = nil then
  begin
    Exit;
  end;
  FDialog.SetEvents(DialogEvents);
  FWriteRights.Follow(mRight, mOptions, mProvider, DialogLocksShow(FDialog));
  ReadStates;
end;

function TAtlasIdeIssueReview.DialogEvents: TAtlasReviewDialogEvents;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReview;
  mRun: Integer;
begin
  // Die Ereignisse halten das Objekt, bis der Dialog sie löst (Schließen, Stop).
  mKeep := Self;
  mOwner := Self;
  mRun := FRun;
  Result.Switch :=
    procedure(ABranch: string)
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mOwner.Switch(ABranch);
      end;
    end;
  Result.Send :=
    procedure(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone)
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mOwner.Send(AChange, ADone);
      end;
    end;
  Result.Closed :=
    procedure(AReturn: Boolean)
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mOwner.Closed(AReturn);
      end;
    end;
end;

procedure TAtlasIdeIssueReview.ReadStates;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReview;
  mRun: Integer;
begin
  mKeep := Self;
  mOwner := Self;
  mRun := FRun;
  FSync.ReadStates(FContext.ProviderOf(FTarget.Provider), FTarget, FState.Key,
    procedure(const AStates: TArray<string>; const ARules: TAtlasTrackerStateRules)
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mOwner.FDialog.SetStates(AStates, ARules);
      end;
    end);
end;

procedure TAtlasIdeIssueReview.Inspect(const AIssue: TAtlasTrackerIssue; const AOptions: TAtlasIssuesOptions);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReview;
  mRun: Integer;
  mFound: TAtlasReviewInspection;
  mFolder: string;
  mRequest: TAtlasIssueDevelopmentRequest;
  mOptions: TAtlasIssuesOptions;
  mIssue: TAtlasTrackerIssue;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FContext.Environment.Views);
  mKeep := Self;
  mOwner := Self;
  mRun := FRun;
  mFound := Default(TAtlasReviewInspection);
  mFolder := FFolder;
  mRequest := TAtlasIssueDevelopmentRequest.Create(FTarget.Provider, FTarget.Project, AIssue.Key, nil, nil);
  mRequest.Svn := mAccess.Dialogs.SvnOptions(FProject);
  mOptions := AOptions;
  mIssue := AIssue;
  if not mAccess.Run(
    procedure
    begin
      mFound.Inspect(mAccess, mFolder, mRequest, mOptions, mIssue);
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mOwner.Inspected(mFound);
      end;
    end) then
  begin
    Inspected(mFound);
  end;
end;

procedure TAtlasIdeIssueReview.Inspected(const AInspection: TAtlasReviewInspection);
begin
  FInspection := AInspection;
  TAtlasGuard.Log(Format(cLogReview, [AtlasVcsKindName(AInspection.Kind), Length(AInspection.Candidates)],
    TFormatSettings.Invariant));
  if AInspection.Kind = TAtlasVcsKind.None then
  begin
    // Ohne Git oder SVN: nichts zu wechseln; Ergebnis und Kommentar gehen trotzdem.
    FState.Marks[TAtlasReviewStep.Saved] := TAtlasReviewMark.Skipped;
    FState.Marks[TAtlasReviewStep.Switched] := TAtlasReviewMark.Skipped;
    FState.Marks[TAtlasReviewStep.Build] := TAtlasReviewMark.Skipped;
    FState.Marks[TAtlasReviewStep.Tests] := TAtlasReviewMark.Skipped;
    ShowState;
    FDialog.ShowNote(TAtlasReviewMessages.Text(TAtlasReviewMessageId.NoVcs));
    Exit;
  end;
  FState.OwnBranch := TAtlasTrackerReview.ReturnName(AInspection.Kind, AInspection.Head);
  FState.Marks[TAtlasReviewStep.Saved] := TAtlasReviewMark.Done;
  if Length(AInspection.Candidates) = 1 then
  begin
    Switch(AInspection.Candidates[0]);
  end
  else
  begin
    ShowState;
    AskBranch;
  end;
end;

procedure TAtlasIdeIssueReview.AskBranch;
begin
  if Length(FInspection.Candidates) > 0 then
  begin
    FDialog.AskBranch(FInspection.Candidates, False);
  end
  else
  begin
    FDialog.AskBranch(FInspection.Choices, True);
  end;
end;

procedure TAtlasIdeIssueReview.Switch(const ABranch: string);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReview;
  mRun: Integer;
  mFolder, mBranch: string;
  mSvn: TAtlasVcsSvnBranchOptions;
  mOutcome: TAtlasVcsOutcome;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FContext.Environment.Views);
  // Lokale Änderungen: vorher fragen (Git nimmt sie mit, wenn sie nicht kollidieren).
  if (FInspection.Changes > 0) and not FContext.Environment.Views.Prompts.Confirm(TAtlasWorkflowMessages.Fmt(
    TAtlasWorkflowMessageId.WelcomeIssuesLocalChanges, [FInspection.Changes, ABranch, sLineBreak + sLineBreak])) then
  begin
    AskBranch;
    Exit;
  end;
  FState.Branch := ABranch;
  FState.SwitchError := '';
  FState.Marks[TAtlasReviewStep.Switched] := TAtlasReviewMark.Running;
  ShowState;
  mKeep := Self;
  mOwner := Self;
  mRun := FRun;
  mFolder := FFolder;
  mBranch := ABranch;
  mSvn := mAccess.Dialogs.SvnOptions(FProject);
  mOutcome := TAtlasVcsOutcome.Failed;
  if not mAccess.Run(
    procedure
    begin
      mOutcome := SwitchTo(mAccess, mFolder, mBranch, mSvn);
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mOwner.Switched(mOutcome);
      end;
    end) then
  begin
    Switched(mOutcome);
  end;
end;

procedure TAtlasIdeIssueReview.Switched(AOutcome: TAtlasVcsOutcome);
begin
  if AOutcome <> TAtlasVcsOutcome.Ok then
  begin
    // Gescheitert: Grund in der Zeile, einen anderen Branch wählen lassen.
    FState.Marks[TAtlasReviewStep.Switched] := TAtlasReviewMark.Failed;
    FState.SwitchError := AtlasVcsOutcomeName(AOutcome);
    ShowState;
    AskBranch;
    Exit;
  end;
  FState.Marks[TAtlasReviewStep.Switched] := TAtlasReviewMark.Done;
  FInspection.Changes := 0;
  Moved(FProject, FFolder);
  ShowState;
  StartBuild;
end;

procedure TAtlasIdeIssueReview.StartBuild;
var
  mRequests: IAtlasBuildRequests;
  mRequest: TAtlasBuildRequest;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReview;
  mRun: Integer;
  mReason: string;
begin
  if FState.Marks[TAtlasReviewStep.Build] <> TAtlasReviewMark.Waiting then
  begin
    Exit;
  end;
  mRequests := BuildRequests;
  mRequest := Default(TAtlasBuildRequest);
  mRequest.Id := FState.Key;
  mRequest.Project := BuildProject;
  mRequest.Kind := TAtlasCompileKind.Make;
  if (mRequests = nil) or (mRequest.Project = '') then
  begin
    NotBuilt('');
    Exit;
  end;
  FState.Marks[TAtlasReviewStep.Build] := TAtlasReviewMark.Running;
  ShowState;
  mKeep := Self;
  mOwner := Self;
  mRun := FRun;
  if not mRequests.Start(mRequest, TAtlasTrackerReview.cRequestedBy,
    procedure(const AReport: TAtlasBuildReport; const AError: string)
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mOwner.BuildDone(AReport, AError);
      end;
    end, mReason) then
  begin
    NotBuilt(mReason);
  end;
end;

procedure TAtlasIdeIssueReview.NotBuilt(const AReason: string);
begin
  // Ohne Ergebnis: „Build nicht gestartet“, die Tests entfallen.
  FState.Built(Default(TAtlasReviewBuild));
  ShowState;
  if AReason <> '' then
  begin
    FDialog.ShowNote(AReason);
  end;
end;

procedure TAtlasIdeIssueReview.BuildDone(const AReport: TAtlasBuildReport; const AError: string);
begin
  if AError <> '' then
  begin
    NotBuilt(AError);
    Exit;
  end;
  FState.Built(TAtlasTrackerReview.BuildOf(AReport));
  ShowState;
  StartTests;
end;

procedure TAtlasIdeIssueReview.StartTests;
begin
  if FState.Marks[TAtlasReviewStep.Tests] <> TAtlasReviewMark.Waiting then
  begin
    Exit;
  end;
  // Ohne Modul Tests gibt es den Befehl nicht: ausgelassen.
  if not HasCommand(cAffectedTests) or not Assigned(FContext.Environment.Views.Services.ExecuteCommand) then
  begin
    FState.Marks[TAtlasReviewStep.Tests] := TAtlasReviewMark.Skipped;
    ShowState;
    Exit;
  end;
  FState.Marks[TAtlasReviewStep.Tests] := TAtlasReviewMark.Running;
  ShowState;
  FContext.Environment.Views.Services.ExecuteCommand(cAffectedTests);
end;

procedure TAtlasIdeIssueReview.Send(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReview;
  mRun: Integer;
  mDone: TAtlasTrackerSendDone;
begin
  mKeep := Self;
  mOwner := Self;
  mRun := FRun;
  mDone := ADone;
  FSync.Apply(FContext.ProviderOf(FTarget.Provider), FTarget, FState.Key, AChange,
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      if (mKeep <> nil) and mOwner.Current(mRun) then
      begin
        mDone(AResult);
      end;
    end);
end;

procedure TAtlasIdeIssueReview.Closed(AReturn: Boolean);
var
  mState: TAtlasReviewState;
begin
  mState := FState;
  // Der Dialog gibt sich selbst frei (caFree).
  FDialog := nil;
  FWriteRights.Release;
  Inc(FRun);
  FContext.Messages.Say(TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.Done, [mState.Key,
    FRules.BuildText(mState) + ', ' + FRules.TestsText(mState)]));
  if AReturn and mState.CanReturn then
  begin
    GoBack(mState);
  end;
end;

procedure TAtlasIdeIssueReview.GoBack(const AState: TAtlasReviewState);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReview;
  mState: TAtlasReviewState;
  mProject, mFolder: string;
  mSvn: TAtlasVcsSvnBranchOptions;
  mOutcome: TAtlasVcsOutcome;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FContext.Environment.Views);
  mKeep := Self;
  mOwner := Self;
  mState := AState;
  mProject := FProject;
  mFolder := FFolder;
  mSvn := mAccess.Dialogs.SvnOptions(mProject);
  mOutcome := TAtlasVcsOutcome.Failed;
  if not mAccess.Run(
    procedure
    begin
      mOutcome := SwitchTo(mAccess, mFolder, mState.OwnBranch, mSvn);
    end,
    procedure
    begin
      if (mKeep <> nil) and not mOwner.FStopped then
      begin
        mOwner.WentBack(mProject, mFolder, mState, mOutcome);
      end;
    end) then
  begin
    WentBack(mProject, mFolder, mState, mOutcome);
  end;
end;

procedure TAtlasIdeIssueReview.WentBack(const AProject, AFolder: string; const AState: TAtlasReviewState;
  AOutcome: TAtlasVcsOutcome);
begin
  TAtlasGuard.Log(Format(cLogBack, [AtlasVcsOutcomeName(AOutcome)], TFormatSettings.Invariant));
  if AOutcome <> TAtlasVcsOutcome.Ok then
  begin
    FContext.Messages.Say(TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.BackFailed, [AState.OwnBranch,
      AtlasVcsOutcomeName(AOutcome)]));
    Exit;
  end;
  Moved(AProject, AFolder);
  FContext.Messages.Say(TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.BackDone, [AState.OwnBranch]));
  // Arbeitsstand des eigenen Issues ohne Rückfrage zurück (#2052).
  if AState.OwnKey <> '' then
  begin
    TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).AfterResume(AProject, AState.OwnKey);
  end;
end;

procedure TAtlasIdeIssueReview.ShowState;
begin
  if FDialog <> nil then
  begin
    FDialog.ShowState(FState);
  end;
end;

procedure TAtlasIdeIssueReview.CloseDialog;
var
  mDialog: IAtlasReviewDialog;
begin
  mDialog := FDialog;
  FDialog := nil;
  FWriteRights.Release;
  if mDialog <> nil then
  begin
    // Ohne Ereignisse schließen: Closed ruft nicht mehr zurück.
    mDialog.Discard;
  end;
end;

/// <summary>Branch gewechselt: Stand und Willkommensseite neu abfragen.</summary>
procedure TAtlasIdeIssueReview.Moved(const AProject, AFolder: string);
begin
  FContext.Selection.ForgetHead(AFolder);
  if FContext.Welcome <> nil then
  begin
    FContext.Welcome.Refresh(AProject);
  end;
  FContext.Changed;
end;

function TAtlasIdeIssueReview.BuildProject: string;
begin
  // Ein Ordner als Tracker-Projekt (#1927) lässt sich nicht bauen: dann das aktive Projekt der IDE.
  if Assigned(FContext.Environment.Views.Services.ActiveProjectFile) then
  begin
    Result := TAtlasTrackerReview.BuildProject(FProject, FContext.Environment.Views.Services.ActiveProjectFile());
  end
  else
  begin
    Result := TAtlasTrackerReview.BuildProject(FProject, '');
  end;
end;

procedure TAtlasIdeIssueReview.Review(const AIssue: TAtlasTrackerIssue; const AOptions: TAtlasIssuesOptions);
begin
  if FStopped or (AIssue.Key = '') then
  begin
    Exit;
  end;
  if FDialog <> nil then
  begin
    FDialog.Show;
    if TAtlasTrackerReview.OtherRunning(FState.Key, AIssue.Key) then
    begin
      FDialog.ShowNote(TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.Busy, [FState.Key]));
    end;
    Exit;
  end;
  FProject := FContext.Selection.CurrentProject;
  if FProject = '' then
  begin
    Exit;
  end;
  FFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(FProject);
  FTarget := FContext.TargetOf(FProject);
  FInspection := Default(TAtlasReviewInspection);
  Inc(FRun);
  // Eigener Stand (#2052): Arbeitsstand des aktiven Issues sichern, bevor der Branch wechselt.
  TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).BeforeStart(FContext, FProject, AIssue.Key);
  FState := TAtlasReviewState.Create(AIssue.Key, TAtlasTrackerIssuesSettings.Current.IssuesReviewBuild);
  FState.OwnKey := TAtlasTrackerReview.OwnKey(FContext.Selection.ActiveKeyOf(FProject), AIssue.Key);
  FState.Marks[TAtlasReviewStep.Saved] := TAtlasReviewMark.Running;
  OpenDialog(AIssue);
  Inspect(AIssue, AOptions);
end;

procedure TAtlasIdeIssueReview.Stop;
var
  mRequests: IAtlasBuildRequests;
begin
  FStopped := True;
  Inc(FRun);
  // Ein laufender Build ruft danach nicht mehr zurück (Regel 3).
  mRequests := BuildRequests;
  if mRequests <> nil then
  begin
    mRequests.Forget(TAtlasTrackerReview.cRequestedBy);
  end;
  CloseDialog;
end;

function TAtlasIdeIssueReview.Busy: Boolean;
begin
  Result := FDialog <> nil;
end;

procedure TAtlasIdeIssueReview.TestsFinished(APassed, AFailed: Integer);
begin
  if FStopped or (FDialog = nil) or (FState.Marks[TAtlasReviewStep.Tests] <> TAtlasReviewMark.Running) then
  begin
    Exit;
  end;
  FState.Tested(APassed, AFailed);
  ShowState;
end;

end.
