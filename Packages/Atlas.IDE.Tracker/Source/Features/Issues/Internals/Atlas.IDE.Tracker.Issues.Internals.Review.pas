/// <summary>„Prüfen“ für Issues im Prüfzustand, Teil ohne IDE: Angebot, Branches, Rückweg und Regeln des
/// Dialogs.</summary>
/// <remarks>
/// „Prüfen“ für Issues im Prüfzustand (#2126), der Teil ohne IDE:
/// - Angeboten wird „Prüfen“ für Issues, deren Zustand in issues.reviewStates
///   steht (ohne Groß-/Kleinschreibung); sonst nur über das Kontextmenü.
/// - Branch des Issues: zuerst der nach dem Muster (issues.branchPattern), wenn
///   es ihn lokal oder entfernt gibt, dann jeder Branch, der die Kennung trägt
///   (wie der Reiter „Entwicklung“, #1269). Bei genau einem wechselt Atlas ohne
///   Rückfrage, sonst wählt der Benutzer; ohne Treffer aus allen Branches.
/// - Texte zu Build und Tests, Kommentar und Änderung für den Dialog
///   (TAtlasReviewRules); Schritte und Stand stehen in
///   Atlas.IDE.Tracker.Issues.Contract.Review.
/// - Rückweg: Git auf den eigenen Branch, SVN nur von einem Branch unter
///   ^/branches (SwitchBranch kennt nur diese), sonst kein Rückweg.
/// - Build-Ergebnis aus dem Bericht des Builds auf Auftrag (Fehler, Warnungen,
///   Hinweise) und Kommentarvorlage issues.reviewComment mit {build}, {tests},
///   {branch} und {kennung}; die unveränderte Vorgabe folgt der Sprache der IDE.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Review;

interface

uses
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  TAtlasTrackerReview = class
  public const
    /// <summary>Vorgaben von issues.reviewComment in beiden Sprachen.</summary>
    cDefaultComment = 'Geprüft: {build}, {tests}.'; // german-ok: Vorgabe der Einstellung, wie issues.endComment
    cDefaultCommentEn = 'Reviewed: {build}, {tests}.';
    /// <summary>Auftraggeber des Builds auf Auftrag (IAtlasBuildRequests.Forget).</summary>
    cRequestedBy = 'atlas.tracker.review';
  public
    /// <summary>AState ist einer der Prüfzustände AReviewStates (ohne Groß-/Kleinschreibung und Rand).</summary>
    class function Offered(const AState: string; const AReviewStates: TArray<string>): Boolean; static;
    /// <summary>issues.reviewComment für die Oberfläche in AEnglish: Die unveränderte Vorgabe einer Sprache folgt
    /// der Sprache der IDE, jeder andere Text bleibt.</summary>
    class function CommentFor(const AStored: string; AEnglish: Boolean): string; static;
    /// <summary>Vorlage ATemplate mit {build}, {tests}, {branch} und {kennung} gefüllt, "\n" wird #10.</summary>
    class function Comment(const ATemplate, AKey, ABranch, ABuild, ATests: string): string; static;
    /// <summary>Branches des Issues zum Wechseln: APlanned (Muster), wenn es ihn in ARefs gibt, dann die mit der
    /// Kennung aus ARequest; ohne doppelte Namen.</summary>
    class function Candidates(const ARequest: TAtlasIssueDevelopmentRequest; const APlanned: string;
      const ARefs: TArray<TAtlasVcsRef>): TArray<string>; static;
    /// <summary>Alle Namen zum Wechseln aus ARefs (lokal und entfernt zusammen), nach Namen geordnet.</summary>
    class function AllBranches(const ARefs: TArray<TAtlasVcsRef>): TArray<string>; static;
    /// <summary>Ergebnis des Builds aus dem Bericht AReport: Fehler (samt fatalen), Warnungen und Hinweise.
    /// </summary>
    class function BuildOf(const AReport: TAtlasBuildReport): TAtlasReviewBuild; static;
    /// <summary>Name für den Rückweg (SwitchBranch) aus dem Stand AHead: Git der Branch (losgelöst ''), SVN nur
    /// unter branches/ ohne das Präfix; trunk, Tags und Unbekanntes haben keinen Rückweg ('').</summary>
    class function ReturnName(AKind: TAtlasVcsKind; const AHead: TAtlasVcsHead): string; static;
    /// <summary>Zeile AIssue in „Meine Issues“ bietet „Prüfen …“ statt „Beginnen“: Zustand in den Prüfzuständen der
    /// Ansicht, Git oder SVN, nicht das aktuelle Issue.</summary>
    class function Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean; static;
    /// <summary>Projekt für den Build: AProject, wenn es eine .dproj ist (ein Ordner als Tracker-Projekt lässt sich
    /// nicht bauen), sonst das aktive Projekt AActive der IDE; '' wenn keines eine .dproj ist.</summary>
    class function BuildProject(const AProject, AActive: string): string; static;
    /// <summary>Eigenes Issue vor dem Wechsel: AActive, außer es ist das geprüfte Issue AKey ('').</summary>
    class function OwnKey(const AActive, AKey: string): string; static;
    /// <summary>Hinweis „prüft schon“ beim zweiten Aufruf: die laufende Prüfung ARunning gilt einem anderen Issue.
    /// </summary>
    class function OtherRunning(const ARunning, AKey: string): Boolean; static;
    /// <summary>Branch des Issues nach Muster (issues.branchPattern), auch wenn issues.start „merken“ sagt; '' ohne
    /// gültigen Plan.</summary>
    class function PlannedBranch(AKind: TAtlasVcsKind; const AOptions: TAtlasIssuesOptions;
      const AIssue: TAtlasTrackerIssue): string; static;
  end;

  /// <summary>Regeln des Dialogs „Prüfen“ unter den Optionen des Trackers (Texte zu Build und Tests, Kommentar,
  /// Änderung, Schreibfehler).</summary>
  TAtlasReviewRules = class(TInterfacedObject, IAtlasReviewRules)
  private
    FOptions: TAtlasTrackerSyncOptions;
  public
    /// <summary>Regeln mit den Optionen AOptions.</summary>
    constructor Create(const AOptions: TAtlasTrackerSyncOptions);
    /// <inheritdoc/>
    function BuildText(const AState: TAtlasReviewState): string;
    /// <inheritdoc/>
    function TestsText(const AState: TAtlasReviewState): string;
    /// <inheritdoc/>
    function Comment(const ATemplate: string; const AState: TAtlasReviewState): string;
    /// <inheritdoc/>
    function Change(const ARules: TAtlasTrackerStateRules; AIndex: Integer; const AChoice,
      AComment: string): TAtlasTrackerWrite;
    /// <inheritdoc/>
    function WriteError(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Development,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Workflow;

const
  cProjectExtension = '.dproj';

{ TAtlasTrackerReview }

class function TAtlasTrackerReview.Offered(const AState: string; const AReviewStates: TArray<string>): Boolean;
var
  mState: string;
begin
  Result := False;
  if Trim(AState) = '' then
  begin
    Exit;
  end;
  for mState in AReviewStates do
  begin
    if SameText(Trim(mState), Trim(AState)) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasTrackerReview.CommentFor(const AStored: string; AEnglish: Boolean): string;
begin
  Result := AStored;
  if (AStored = cDefaultComment) and AEnglish then
  begin
    Result := cDefaultCommentEn;
  end
  else if (AStored = cDefaultCommentEn) and not AEnglish then
  begin
    Result := cDefaultComment;
  end;
end;

class function TAtlasTrackerReview.Comment(const ATemplate, AKey, ABranch, ABuild, ATests: string): string;
var
  mText: string;
begin
  mText := StringReplace(ATemplate, '{build}', ABuild, [rfReplaceAll, rfIgnoreCase]);
  mText := StringReplace(mText, '{tests}', ATests, [rfReplaceAll, rfIgnoreCase]);
  Result := TAtlasTrackerWorkflow.Fill(mText, TAtlasTrackerPlaceholders.Create(AKey, ABranch));
end;

/// <summary>AName an AList anhängen, wenn er dort noch fehlt (ohne Groß-/Kleinschreibung).</summary>
procedure AddUnique(var AList: TArray<string>; const AName: string);
var
  mName: string;
begin
  if AName = '' then
  begin
    Exit;
  end;
  for mName in AList do
  begin
    if SameText(mName, AName) then
    begin
      Exit;
    end;
  end;
  SetLength(AList, Length(AList) + 1);
  AList[High(AList)] := AName;
end;

class function TAtlasTrackerReview.Candidates(const ARequest: TAtlasIssueDevelopmentRequest;
  const APlanned: string; const ARefs: TArray<TAtlasVcsRef>): TArray<string>;
var
  mRef: TAtlasVcsRef;
  mBranch: TAtlasIssueBranch;
begin
  Result := nil;
  if Trim(APlanned) <> '' then
  begin
    for mRef in ARefs do
    begin
      if SameText(mRef.LocalName, Trim(APlanned)) then
      begin
        AddUnique(Result, mRef.LocalName);
      end;
    end;
  end;
  for mBranch in TAtlasIssueDevelopmentQuery.BranchesOf(ARequest, ARefs) do
  begin
    AddUnique(Result, mBranch.Name);
  end;
end;

class function TAtlasTrackerReview.AllBranches(const ARefs: TArray<TAtlasVcsRef>): TArray<string>;
var
  mRef: TAtlasVcsRef;
begin
  Result := nil;
  for mRef in ARefs do
  begin
    AddUnique(Result, mRef.LocalName);
  end;
  // Gleich ohne Groß-/Kleinschreibung gibt es nach AddUnique nicht mehr: die Reihenfolge ist eindeutig.
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(ALeft, ARight);
    end));
end;

class function TAtlasTrackerReview.BuildOf(const AReport: TAtlasBuildReport): TAtlasReviewBuild;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := Default(TAtlasReviewBuild);
  Result.Platform := AReport.Project.Platform;
  Result.Configuration := AReport.Project.Configuration;
  for mMessage in AReport.Messages do
  begin
    if mMessage.Severity in [TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal] then
    begin
      Inc(Result.Errors);
    end
    else if mMessage.Severity = TAtlasCompilerSeverity.Warning then
    begin
      Inc(Result.Warnings);
    end
    else if mMessage.Severity = TAtlasCompilerSeverity.Hint then
    begin
      Inc(Result.Hints);
    end;
  end;
  Result.Succeeded := AReport.Succeeded and (Result.Errors = 0);
end;

class function TAtlasTrackerReview.ReturnName(AKind: TAtlasVcsKind; const AHead: TAtlasVcsHead): string;
const
  cSvnBranches = 'branches/';
begin
  Result := '';
  if (AKind = TAtlasVcsKind.Git) and not AHead.Detached then
  begin
    Result := Trim(AHead.Branch);
  end
  else if (AKind = TAtlasVcsKind.Svn) and AHead.Branch.StartsWith(cSvnBranches, True) then
  begin
    Result := Trim(Copy(AHead.Branch, Length(cSvnBranches) + 1, MaxInt));
  end;
end;

class function TAtlasTrackerReview.Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
begin
  Result := (AView.VcsKind in [TAtlasVcsKind.Git, TAtlasVcsKind.Svn]) and
    not SameText(AIssue.Key, AView.Active.Key) and Offered(AIssue.State, AView.ReviewStates);
end;

class function TAtlasTrackerReview.BuildProject(const AProject, AActive: string): string;
begin
  Result := AProject;
  if not SameText(ExtractFileExt(Result), cProjectExtension) then
  begin
    Result := AActive;
  end;
  if not SameText(ExtractFileExt(Result), cProjectExtension) then
  begin
    Result := '';
  end;
end;

class function TAtlasTrackerReview.OwnKey(const AActive, AKey: string): string;
begin
  Result := AActive;
  if SameText(Result, AKey) then
  begin
    Result := '';
  end;
end;

class function TAtlasTrackerReview.OtherRunning(const ARunning, AKey: string): Boolean;
begin
  Result := not SameText(ARunning, AKey);
end;

class function TAtlasTrackerReview.PlannedBranch(AKind: TAtlasVcsKind; const AOptions: TAtlasIssuesOptions;
  const AIssue: TAtlasTrackerIssue): string;
var
  mOptions: TAtlasIssuesOptions;
  mPlan: TAtlasIssueStartPlan;
begin
  mOptions := AOptions;
  mOptions.Start := TAtlasIssueStart.Branch;
  mPlan := TAtlasMyIssues.PlanStart(AKind, mOptions, AIssue);
  Result := '';
  if mPlan.Valid then
  begin
    Result := mPlan.Branch;
  end;
end;

{ TAtlasReviewRules }

constructor TAtlasReviewRules.Create(const AOptions: TAtlasTrackerSyncOptions);
begin
  inherited Create;
  FOptions := AOptions;
end;

function TAtlasReviewRules.BuildText(const AState: TAtlasReviewState): string;
var
  mBuild: TAtlasReviewBuild;
begin
  mBuild := AState.Build;
  case AState.Marks[TAtlasReviewStep.Build] of
    TAtlasReviewMark.Running:
      Result := TAtlasReviewMessages.Text(TAtlasReviewMessageId.BuildRunning);
    TAtlasReviewMark.Done:
      Result := TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.BuildDone, [mBuild.Platform, mBuild.Configuration,
        mBuild.Errors, mBuild.Warnings, mBuild.Hints]);
    TAtlasReviewMark.Failed:
      if mBuild.Errors > 0 then
      begin
        Result := TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.BuildFailed, [mBuild.Platform,
          mBuild.Configuration, mBuild.Errors]);
      end
      else
      begin
        Result := TAtlasReviewMessages.Text(TAtlasReviewMessageId.BuildNotStarted);
      end;
    TAtlasReviewMark.Skipped:
      Result := TAtlasReviewMessages.Text(TAtlasReviewMessageId.BuildSkipped);
  else
    Result := TAtlasReviewMessages.Text(TAtlasReviewMessageId.BuildWaiting);
  end;
  Result := Trim(StringReplace(Result, '  ', ' ', [rfReplaceAll]));
end;

function TAtlasReviewRules.TestsText(const AState: TAtlasReviewState): string;
begin
  case AState.Marks[TAtlasReviewStep.Tests] of
    TAtlasReviewMark.Running:
      Result := TAtlasReviewMessages.Text(TAtlasReviewMessageId.TestsRunning);
    TAtlasReviewMark.Done:
      Result := TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.TestsDone, [AState.TestsPassed]);
    TAtlasReviewMark.Failed:
      Result := TAtlasReviewMessages.Fmt(TAtlasReviewMessageId.TestsFailed, [AState.TestsFailed,
        AState.TestsPassed + AState.TestsFailed]);
    TAtlasReviewMark.Skipped:
      Result := TAtlasReviewMessages.Text(TAtlasReviewMessageId.TestsSkipped);
  else
    Result := TAtlasReviewMessages.Text(TAtlasReviewMessageId.TestsWaiting);
  end;
end;

function TAtlasReviewRules.Comment(const ATemplate: string; const AState: TAtlasReviewState): string;
begin
  Result := TAtlasTrackerReview.Comment(ATemplate, AState.Key, AState.Branch, BuildText(AState), TestsText(AState));
end;

function TAtlasReviewRules.Change(const ARules: TAtlasTrackerStateRules; AIndex: Integer; const AChoice,
  AComment: string): TAtlasTrackerWrite;
begin
  if ARules.StateMachine and (ARules.FieldId <> '') then
  begin
    Result := TAtlasTrackerWorkflow.EndTransition(FOptions, ARules, AIndex, AComment, False, '');
  end
  else if AIndex >= 0 then
  begin
    Result := TAtlasTrackerWorkflow.EndChange(FOptions, AChoice, AComment, False, '');
  end
  else
  begin
    Result := TAtlasTrackerWorkflow.EndChange(FOptions, '', AComment, False, '');
  end;
end;

function TAtlasReviewRules.WriteError(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
begin
  Result := TAtlasWorkflowMessages.WriteError(AKey, AResult);
end;

end.
