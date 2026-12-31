/// <summary>Oberflächentexte der Fenster und Dialoge des Trackers auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Fenster und Dialoge des Trackers (Issue, Entwicklung, Board, Ablauf-Karte, Beginnen und
/// Beenden, Zeiten, Anhänge, Neues Issue, Meine Issues, Sprint, Versionen, Testergebnisse, GitHub) auf Deutsch und
/// Englisch (#1455). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Was die Logik
/// selbst meldet, steht in Atlas.IDE.Tracker.Issues.Internals.Texts.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Texts;

interface

uses
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  TAtlasIssueTextId = (IssuePreviewEmpty, IssuePreviewBack, IssuePreviewForward, IssuePreviewStart,
    IssuePreviewBrowse, IssuePreviewCopyKey, IssuePreviewRefresh, IssuePreviewCancel, IssuePreviewLoading,
    IssuePreviewNoDescription, IssuePreviewComments, IssuePreviewOlderComments, IssuePreviewOlderComment,
    IssuePreviewCommentsOff, IssuePreviewAttachments, IssuePreviewLinks, IssuePreviewColumnName,
    IssuePreviewColumnSize, IssuePreviewColumnKey, IssuePreviewColumnTitle, IssuePreviewColumnRelation,
    IssuePreviewBadgeCreated, IssuePreviewBadgeUpdated, IssuePreviewJustNow, IssuePreviewMinutes, IssuePreviewHours,
    IssuePreviewDays, IssuePreviewMonths, IssuePreviewYears, IssuePreviewFieldState, IssuePreviewFieldPriority,
    IssuePreviewFieldKind, IssuePreviewFieldAssignee, IssuePreviewFieldSprint, IssuePreviewFieldLabel,
    IssuePreviewErrorNotFound, IssuePreviewErrorConfig, IssuePreviewFixToken, IssuePreviewFixSettings,
    IssuePreviewFixRetry, IssuePreviewRelationMentioned, IssuePreviewRelationPull, IssuePreviewImageHint,
    IssuePreviewImageLink, IssueLinkTipFooter, IssueLinkTipFooterBrowser, IssueLinkMenuShow, BlameIssueFooter,
    BlameIssueFooterBrowser, BlameIssuePull, BlameIssueReason, BlameIssuesMethodLink, BlameIssuesMethodLinkOpen,
    BlameIssuesUnitLink,
    BlameIssuesUnitLinkOpen, BlameIssuesTitle, BlameIssuesUnlinked, BlameIssuesCommit, BlameIssuesCommits,
    BlameIssuesSearching, BlameIssuesNone, BlameIssuesFailed, BlameIssuesNoVcs, BlameIssuesNotCommitted,
    BlameIssuesNoTracker, BlameIssuesDiffTitle, BlameIssuesUnitName, BlameIssuesNoEditor, IssueChecklistAdd,
    IssueChecklistReadOnly, IssueChecklistToggleHint, IssueChecklistSaving, IssueLinksCaption, IssueLinksDependsOn,
    IssueLinksBlocks, IssueLinksSubtasks, IssueLinksParent, IssueLinksDuplicates, IssueLinksDuplicatedBy,
    IssueLinksRelates, IssueLinksMentioned, IssueLinksPulls, IssueLinksOther, IssueLinksOpen, IssueLinksDone,
    IssueLinksBlocking, IssueLinksUnknown, IssueLinksCreateSubtask, IssueLinksAddLink, IssueSubtaskTitle,
    IssueSubtaskProject, IssueSubtaskSummary, IssueSubtaskDescription, IssueSubtaskOk, IssueLinkTitle,
    IssueLinkDependsOn, IssueLinkBlocks, IssueLinkKey, IssueLinkOk, IssueDialogCancel, IssueBlockedCaption,
    IssueBlockedOne, IssueBlockedMore, IssueBlockedStart, IssueBlockedShow, IssuePreviewTabDetails,
    IssuePreviewTabDevelopment, IssuePreviewCommentHint, IssuePreviewCommentSend, IssuePreviewCommentSending,
    IssuePreviewEnd, IssuePreviewEndHint, IssuePreviewCaption, IssueChecklistProgress, IssueChecklistStatusLine,
    IssuePreviewDescription, IssuePreviewAttach, IssuePreviewAttachHint, IssuePreviewReview, IssuePreviewReviewHint,
    IssuePreviewAttachMenu, IssueSummaryButton, IssueSummaryHint, IssueSummaryMenu, IssueSummaryTitle,
    IssueSummaryStatus, IssueSummaryQuestions, IssueSummaryNoQuestions, IssueSummaryNextStep, IssueSummaryUnits,
    IssueSummaryRunning, IssueSummaryStale, IssueSummaryAgain, IssueSummaryFailed, IssueSummaryAsComment,
    IssueSummaryFooter, SettingsIssuesPathsFound, SettingsIssuesPathsNone, SettingsIssuesProjectConnection,
    SettingsIssuesProjectProject, IssuePreviewErrorToken, IssuePreviewErrorNetwork, IssuePreviewErrorTimeout,
    IssuePreviewErrorInvalid, IssueTestsNone, IssueTestsNoneHint, IssueTestsHint, IssueTestsCoveredOne,
    IssueTestsCovered, IssueTestsOrphan, IssueTestsUnlink, IssueTestsPick, IssueTestsAtCursor, IssueTestsGoTo,
    IssueTestsRun, IssuePreviewStar, IssuePreviewStarHint, IssuePreviewStarred, IssuePreviewStarredHint,
    IssueCommentLimited, IssueCommentVisibleTo, IssueAcceptanceShort, IssueAcceptanceProgress);

  TAtlasIssueStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasIssueTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasIssueTextId; const AArgs: array of const): string; static;
  end;

  TAtlasIssueDevTextId = (IssueDevLoading, IssueDevNoVcs, IssueDevVcsOff, IssueDevToolMissing, IssueDevVcsFailed,
    IssueDevBranches, IssueDevNoBranch, IssueDevColumnBranch, IssueDevColumnWhere, IssueDevColumnState,
    IssueDevLocal, IssueDevRemote, IssueDevLocalRemote, IssueDevAheadBehind, IssueDevCurrent, IssueDevSwitch,
    IssueDevCommits, IssueDevCommitsMore, IssueDevNoCommits, IssueDevColumnCommit, IssueDevColumnSubject,
    IssueDevColumnAuthor, IssueDevColumnTime, IssueDevCommitHint, IssueDevPulls, IssueDevNoPulls,
    IssueDevColumnNumber, IssueDevColumnChecks, IssueDevPullOpen, IssueDevPullDraft, IssueDevPullMerged,
    IssueDevPullClosed, IssueDevChecksPending, IssueDevChecksSuccess, IssueDevChecksFailure, IssueDevChecksUnknown,
    IssueDevTrackerChanges, IssueDevTrackerFailed, IssueDevUnits, IssueDevNoUnits, IssueDevOtherFiles,
    IssueDevDeleted, IssueDevPullsFrom, IssueDevPullUnknown, IssueDevPullNoLink, IssueDevPullsFailed);

  TAtlasIssueDevStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasIssueDevTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasIssueDevTextId; const AArgs: array of const): string; static;
  end;

  TAtlasBoardTextId = (BoardCaption, BoardBoardHint, BoardSprintHint, BoardOnlyMine, BoardAll, BoardSearchHint,
    BoardRefresh, BoardLoading, BoardEmpty, BoardEmptyMine, BoardNoColumn, BoardColumnOpen, BoardColumnClosed,
    BoardColumnCount, BoardLaneNone, BoardMoveTitle, BoardMoveQuestion, BoardMoveComment, BoardMoveOk,
    BoardMoveDontAsk, BoardMenuStart, BoardMenuPreview, BoardMenuBrowse, BoardMenuCopy, BoardMenuAssign);

  TAtlasBoardStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasBoardTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBoardTextId; const AArgs: array of const): string; static;
  end;

  TAtlasFlowTextId = (FlowCaption, FlowRefresh, FlowLoading, FlowSummary, FlowTruncated, FlowEmpty, FlowAverage,
    FlowNoAverage, FlowOpen, FlowMine, FlowStuckMark, FlowEnd, FlowStuckTitle, FlowStuckFilter, FlowNoStuck,
    FlowColumnKey, FlowColumnTitle, FlowColumnState, FlowColumnSince, FlowColumnAssignee, FlowDays, FlowDaysBefore,
    FlowCopyMarkdown, FlowCopyJson);

  TAtlasFlowStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasFlowTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasFlowTextId; const AArgs: array of const): string; static;
  end;

  TAtlasWorkflowTextId = (TrackerEndCaption, TrackerEndState, TrackerEndKeepState, TrackerEndComment,
    TrackerEndHandOver, TrackerEndSend, TrackerEndCancel, TrackerEndSending, CommentEditorPreview, CommentEditorEdit,
    CommentEditorSnippets, CommentEditorNoSnippets, CommentEditorDraftRestored, CommentEditorDraftOffered,
    CommentEditorDraftSaved, CommentEditorDraftDiscard, CommentEditorDraftApply, CommentEditorPreviewEmpty,
    CommentEditorImage, CommentEditorHint, TrackerEndTransition, TrackerEndTransitionFrom, TrackerEndNotAllowed,
    TrackerEndTime, TrackerEndAddField, TrackerEndFixField, TrackerStepTime, TrackerStepFields, TrackerStepComment,
    TrackerStepState, TrackerStepTransition, TrackerReviewCommand, TrackerReviewHint, TrackerReviewCaption,
    TrackerReviewBranch, TrackerReviewSwitch, TrackerReviewChooseBranch, TrackerReviewNoBranch, TrackerReviewSaved,
    TrackerReviewSavedNone, TrackerReviewSwitchWaiting, TrackerReviewSwitching, TrackerReviewSwitched,
    TrackerReviewSwitchFailed, TrackerReviewResult, TrackerReviewComment, TrackerReviewBack, TrackerReviewLater,
    TrackerReviewSend, TrackerReviewSendBack, StatusDialogTitle, StatusDialogChoice, StatusDialogKeep,
    TrackerFinishRunTests, TrackerFinishSkip, TrackerFinishAnyway, TrackerFinishNow, TrackerFinishJump,
    CommentAudienceEveryone, CommentAudienceHint, CommentAudienceNoGroups, TrackerEndShowAcceptance);

  TAtlasWorkflowStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasWorkflowTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasWorkflowTextId; const AArgs: array of const): string; static;
    /// <summary>Oberfläche englisch: für Vorgaben, die der Sprache folgen (Textbausteine, Kommentar beim Beenden).
    /// </summary>
    class function English: Boolean; static;
  end;

  TAtlasTimeTextId = (TimeBookCaption, TimeBookQuestion, TimeBookDuration, TimeBookWorkType, TimeBookText,
    TimeBookAsComment, TimeBookBook, TimeBookLater, TimeBookDiscard, TimeBookSending, TimeBookOff, TimeBookInvalid,
    TimeBookLocalOnly, TimeOpenCaption, TimeOpenEmpty, TimeOpenRow, TimeOpenBook, TimeOpenDiscard, TimeOpenClose,
    TimeOpenTab, TimeWeekTab, TimeWeekLoading, TimeWeekEmpty, TimeWeekSummary, TimeWeekTruncated, TimeWeekIssue,
    TimeWeekWorkType, TimeWeekNoType, TimeWeekSum);

  TAtlasTimeStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasTimeTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTimeTextId; const AArgs: array of const): string; static;
  end;

  TAtlasAttachTextId = (AttachCaption, AttachIssue, AttachUploadHint, AttachFallbackHint, AttachSources,
    AttachScreenshot, AttachWindowPick, AttachWindowPicking, AttachNoWindows, AttachNoProgram, AttachNoWindowsHint,
    AttachNoProgramHint, AttachWindowPickHint, AttachMarkup, AttachForm, AttachNoForm, AttachLog, AttachLogBrowse,
    AttachLogLines, AttachLogFilter, AttachLogCaption, AttachLogMissing, AttachDebugNote, AttachDebugNoteOff,
    AttachExceptions, AttachExceptionsNone, AttachComment, AttachFiles, AttachCommentOnly, AttachSend,
    AttachScreenshotName, AttachFormName, AttachExceptionsName, AttachExceptionsCaption, AttachDebugNoteCaption,
    AttachCaptureFailed, AttachMarkupCaption, AttachMarkupRectangle, AttachMarkupArrow, AttachMarkupBlacken,
    AttachMarkupUndo, AttachMarkupApply, AttachCrashCase,
    AttachCommentLimited);

  TAtlasAttachStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAttachTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAttachTextId; const AArgs: array of const): string; static;
  end;

  TAtlasNewIssueTextId = (
    NewIssueDialogTitle, NewIssueTracker, NewIssueProject, NewIssueSummary, NewIssueDescription,
    NewIssueIncludeCode, NewIssueType, NewIssuePriority, NewIssueAssignee, NewIssueAssignToMe, NewIssueStartNow,
    NewIssueLoading, NewIssueLoadFailed, NewIssueCreate, NewIssueCancel, NewIssueSending, NewIssueNoTitle,
    NewIssueNoTracker, SuggestTitle, SuggestIntro, SuggestColumnPath, SuggestColumnKind, SuggestColumnWhy,
    SuggestWhyProject, SuggestWhyExternal, SuggestWhySubmodule, SuggestWhyGroup, SuggestWhyRemote, SuggestWhyWorktree,
    SuggestNothing, SuggestApply, SuggestSearching,
    // Issue-Vorlagen, Meilenstein, Issue-Typ und -Felder von GitHub (#2137).
    NewIssueTemplate, NewIssueBlank, NewIssueMilestone, NewIssueNone, NewIssueBrowser, NewIssueRequired,
    NewIssueRequiredMany, NewIssueUnsupported, NewIssueFieldInvalid, NewIssueFromTemplate, NewIssueTemplateLabels,
    NewIssueTemplateAssignees, NewIssueTemplateProjects, NewIssueDateHint, NewIssueSimilar,
    // Zeilen „Hinweise“ zu einem Fehlerbericht (#2646): Texte und Knöpfe.
    NewIssueHints, HintFieldEmpty, HintVersionMissing, HintStepsMissing, HintStepsUnnumbered, HintExpectedMissing,
    HintActualMissing, HintPrivateData, HintStepsNumbered, HintSectionEmpty, HintInsertVersion, HintInsertSection,
    HintNumber, HintAnonymize, HintGoTo,
    // Kasten „Gibt es schon?“ (#3805) unter seiner Überschrift NewIssueSimilar.
    SimilarNote, SimilarOpen, SimilarComment, SimilarCommentHint, SimilarResolved);

  TAtlasNewIssueStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasNewIssueTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasNewIssueTextId; const AArgs: array of const): string; static;
  end;

  TAtlasMyIssuesTextId = (WelcomeIssuesTitle, WelcomeIssuesTitleProject, WelcomeIssuesStart, WelcomeIssuesFooter,
    WelcomeIssuesFooterRemember, WelcomeIssuesNotConfigured, WelcomeIssuesNoProject, WelcomeIssuesQuerying,
    WelcomeIssuesEmpty, WelcomeIssuesUnauthorized, WelcomeIssuesNoToken, WelcomeIssuesNotFound, WelcomeIssuesInvalid,
    WelcomeIssuesDraft, WelcomeIssuesChecksSuccess, WelcomeIssuesChecksFailure, WelcomeIssuesChecksPending,
    WelcomeIssuesActive, WelcomeIssuesActiveFooter, WelcomeIssuesBrowse, WelcomeIssuesBrowsePullRequest,
    WelcomeIssuesStartBranch, WelcomeIssuesStartRemember, WelcomeIssuesQueryNow, WelcomeIssuesEnd,
    WelcomeIssuesHintKey, WelcomeIssuesHintPullRequest, WelcomeIssuesHintStart, WelcomeIssuesHintRemember,
    WelcomeIssuesStatusTile, WelcomeIssuesPreview, WelcomeIssuesHintKeyPreview, WelcomeIssuesAssign,
    WelcomeIssuesHintAssign, WelcomeIssuesQueryDefault, WelcomeIssuesQueriesEdit, WelcomeIssuesQueryHint,
    WelcomeIssuesSource, WelcomeIssuesFilter, WelcomeIssuesHintFilter, IssueNotifyUnseenHint, IssuesProjectLabel,
    IssuesProjectAuto, IssuesProjectAutoItem, IssuesProjectAutoNone, IssuesProjectAll, IssuesProjectEdit,
    IssuesProjectHint, IssuesGroupMore, IssuesGroupNoAccess, IssuesGroupFailed, IssuesGroupEmpty,
    IssuesGroupQuerying, IssuesProjectTogether, IssuesTogetherFilter, IssuesTogetherFilterNone, IssuesTogetherOpen,
    IssuesTogetherMine, IssuesTogetherFilterHint, IssuesTogetherItemOpen, IssuesTogetherItemMine,
    IssuesTogetherItemMineUnknown, IssuesTogetherAllLabels, IssuesTogetherOrder, IssuesTogetherOrderUpdated,
    IssuesTogetherOrderState, IssuesTogetherOrderSource, IssuesTogetherOrderVotes, IssuesTogetherOrderHint,
    IssuesTogetherEmpty,
    IssuesTogetherSource, WelcomeIssuesReopened, WelcomeIssuesReopenedComment, WelcomeIssuesReopenedState,
    WelcomeIssuesContinueOn, WelcomeIssuesContinue, WelcomeIssuesReopenedRead, WelcomeIssuesContinueHint,
    WelcomeIssuesReopenedReadHint, WelcomeIssuesReopenedCommentHint, TrackerLoginCommand,
    WelcomeIssuesVotes, IssuesSortByVotes, WelcomeIssuesStar, WelcomeIssuesUnstar);

  TAtlasMyIssuesStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMyIssuesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMyIssuesTextId; const AArgs: array of const): string; static;
  end;

  TAtlasSprintTextId = (
    WelcomeSprintTitle, WelcomeSprintDaysLeft, WelcomeSprintDayLeft, WelcomeSprintEnded, WelcomeSprintNotStarted,
    WelcomeSprintMineOpen, WelcomeSprintMineDone, WelcomeSprintTeamLeft, WelcomeSprintPoints, WelcomeSprintIssues,
    WelcomeSprintCompare, WelcomeSprintVelocity, WelcomeSprintNoProject, WelcomeSprintNoBoard,
    WelcomeSprintNoBoardFound, WelcomeSprintNoSprint, WelcomeSprintLoading, WelcomeSprintStale,
    WelcomeSprintDayHint, WelcomeSprintDayHintPrevious, WelcomeSprintDayHintReport, WelcomeSprintHintOpen,
    WelcomeSprintHintDone,
    WelcomeSprintHintBoard, WelcomeSprintHintBrowse, WelcomeSprintHintAssign, SprintStartTitle, SprintStartQuestion,
    SprintStartAdd, SprintStartAddOpen, SprintStartDate, SprintStartDontAsk, SprintStartWithout, SprintStartAccept,
    SprintStartCancel);

  TAtlasSprintStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasSprintTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSprintTextId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte von Kachel, Board-Abschnitt und Dialog der Versionen; DayShort und DayLong sind
  /// Datumsformate.</summary>
  TAtlasVersionTextId = (Title, TitleMilestones, TitleBoth, OpenCount, OpenCountOne, BlockedCount, BlockedAtLeast,
    BlockedShort, NoDate, DayShort, DayLong, MoreVersions, MoreVersionsOne, MoreMilestones, MoreMilestonesOne, Cancel,
    NoProject, NoTracker, NoField, NoVersions, NoMilestones, Loading, Stale, HintDue, HintCounts, HintCountsAtLeast,
    HintCountsPlain, HintCountsUnknown, HintBlockedUnknown, HintPulls, HintClick, HintFold, MoveTitle, MoveIntro,
    MoveIntroOne, MoveIntroMore, MoveIntroCapped, MoveTo, MoveAll, MoveNone, MoveSelected, MoveCommand, MoveKeeps,
    MoveAccept, MoveAcceptOne);

  /// <summary>Zugriff auf die Texte zu TAtlasVersionTextId.</summary>
  TAtlasVersionStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasVersionTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVersionTextId; const AArgs: array of const): string; static;
  end;

  TAtlasTestResultsTextId = (WelcomeProjectsMissing, WelcomeTestsQueryNow, WelcomeTestsOpenProject,
    WelcomeTestsFailed, WelcomeTestsAllPassed, WelcomeTestsNonePassed, WelcomeTestsNoLocalRun, WelcomeTestsYesterday,
    WelcomeTestsJustNow, WelcomeTestsMinutesAgo, WelcomeTestsHoursAgo, WelcomeTestsDaysAgo, WelcomeTestsPassed,
    WelcomeTestsSkipped, WelcomeTestsBuildSuccess, WelcomeTestsBuildFailure, WelcomeTestsBuildUnstable,
    WelcomeTestsBuildAborted, WelcomeTestsBuildNotBuilt, WelcomeTestsBuildUnknown, WelcomeTestsCiUnauthorized,
    WelcomeTestsCiNotFound, WelcomeTestsCiQuerying, WelcomeTestsLocalGreenServerRed, WelcomeTestsLocalRedServerGreen,
    WelcomeTestsEmpty, WelcomeTestsRerun, WelcomeTestsDebug, WelcomeTestsBrowse, WelcomeTestsServerTag,
    WelcomeTestsHintLocal, WelcomeTestsHintJob, WelcomeTestsHintAttempt, WelcomeTestsHintClick,
    WelcomeTestsHintFailure, WelcomeTestsMore, WelcomeTestsNotFound, CiLoginTitle, CiLoginUser,
    CiLoginUserOptional, CiLoginToken, WelcomeTestsCiTimeout, WelcomeTestsCiServerError,
    WelcomeTestsCiUnknownProvider, WelcomeTestsCiNotQueried, WelcomeTestsCiUnreachable, WelcomeTestsStale,
    WelcomeTestsSlowest, CiLoginCommand, WelcomeTestsCiNoBuild, WelcomeTestsCiRateLimited);

  TAtlasTestResultsStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasTestResultsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTestResultsTextId; const AArgs: array of const): string; static;
  end;

  TAtlasGitHubTextId = (EndClose, EndCloseCompleted, EndCloseNotPlanned, EndCloseDuplicate, EndCloseKeepOpen,
    EndDuplicateHint, EndDuplicateMissing, EndDuplicateUnknown, EndDuplicateComment, EndSendDuplicate,
    EndSendNotPlanned, SettingsStateTarget, SettingsStateTargetProject, SettingsStateTargetLabel, SettingsProject,
    SettingsAddToProject, SettingsLinkBranch, DevelopmentLinked, EndPull, EndPullRoute, EndPullDefaultBase,
    EndPullTitle, EndPullBody, EndPullCopyIssue, EndPullReviewer, EndPullDraft, EndPullExisting, EndPullStep,
    EndSendPull, EndCloseByMerge, SettingsCreatePr, SettingsPrBase, SettingsPrBody, SettingsPrDraft);

{$SCOPEDENUMS OFF}

  TAtlasGitHubStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasGitHubTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasGitHubTextId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte der Leiste „Offene Issues nennen diese Unit“ (#2139).</summary>
  TAtlasMentionBarTextId = (BarOne, BarMany, ShowButton, ShowHint, HideButton, HideHint);

  /// <summary>Liest die Texte der Leiste in der Sprache der Oberfläche.</summary>
  TAtlasMentionBarStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMentionBarTextId): string; static;
    /// <summary>Text der Leiste für ACount Issues; AList nennt sie.</summary>
    class function BarText(ACount: Integer; const AList: string): string; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Texte der Feldleiste und ihrer Auswahl (#2434); Feldnamen und Werte kommen vom Tracker.</summary>
  TAtlasFieldsBarTextId = (Loading, NoMatch, NoValues, MultiKeys, MemoKeys, Saving);
{$SCOPEDENUMS OFF}

  /// <summary>Liest die Texte der Feldleiste in der Sprache der Oberfläche.</summary>
  TAtlasFieldsBarStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasFieldsBarTextId): string; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Texte des Reiters „Verlauf“ (#2451).</summary>
  TAtlasIssueHistoryTextId = (Tab, OnlyFields, OnlyFieldsHint, All, AllHint, Loading, Empty, Older, OlderHint,
    OlderLoading);
{$SCOPEDENUMS OFF}

  /// <summary>Liest die Texte des Reiters „Verlauf“ in der Sprache der Oberfläche.</summary>
  TAtlasIssueHistoryStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasIssueHistoryTextId): string; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Texte der Stimmen und Reaktionen (#2457).</summary>
  TAtlasIssueReactionTextId = (AddHint, VotesOne, VotesMany, VoteHint, UnvoteHint, OwnIssueHint, DuplicateVoteHint,
    OwnMark);
{$SCOPEDENUMS OFF}

  /// <summary>Liest die Texte der Stimmen und Reaktionen in der Sprache der Oberfläche.</summary>
  TAtlasIssueReactionStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasIssueReactionTextId): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cIssueTexts: array[TAtlasLanguage, TAtlasIssueTextId] of string = (
    ('Kein Issue gewählt. Klick auf ein Issue in „Meine Issues“ oder Befehl „Issue anzeigen …“.',
     'Zurück (Alt+Links)',
     'Vor (Alt+Rechts)',
     'Beginnen',
     'Im Browser öffnen',
     'Kennung kopieren',
     'Aktualisieren',
     'Abbrechen',
     'Wird geladen …',
     'Keine Beschreibung.',
     'Kommentare (%d)',
     '%d ältere Kommentare',
     '1 älterer Kommentar',
     'Kommentare sind ausgeschaltet (issues.preview.comments).',
     'Anhänge (%d)',
     'Verknüpfte Issues (%d)',
     'Name',
     'Größe',
     'Kennung',
     'Titel',
     'Verknüpfung',
     'erstellt %s',
     'aktualisiert %s',
     'gerade eben',
     'vor %d Min.',
     'vor %d Std.',
     'vor %d Tg.',
     'vor %d Mon.',
     'vor %d J.',
     'Zustand',
     'Priorität',
     'Typ',
     'Zuständig',
     'Sprint/Meilenstein',
     'Label',
     'Issue %s nicht gefunden.',
     'Kein Issue-Tracker eingetragen.',
     'Token hinterlegen …',
     'Tracker-Einstellungen …',
     'Erneut versuchen',
     'erwähnt in',
     'Pull Request',
     'Klick vergrößert',
     'Bild: %s',
     'Strg+Klick: Vorschau · Strg+Umschalt+Klick: Browser',
     'Strg+Klick: im Browser öffnen',
     'Issue anzeigen',
     'Strg+Klick auf die Kennung: Vorschau',
     'Strg+Klick auf die Kennung: im Browser öffnen',
     'Pull Request #%d · %s (%s)',
     'Begründung anzeigen …',
     'Issues zu dieser Methode (%d)',
     'Issues zu dieser Methode',
     'Issues zu dieser Unit (%d)',
     'Issues zu dieser Unit',
     'Issues zu %s · %d Issues aus %d Commits',
     '%d ohne Kennung',
     '1 Commit',
     '%d Commits',
     'Issues zu %s werden gesucht …',
     'Keine Issues zu %s (%d Commits durchsucht).',
     'Die Historie von %s ließ sich nicht lesen (%s).',
     'Die Datei liegt in keiner Arbeitskopie (Git oder SVN).',
     '%s ist noch nicht übernommen; es gibt keine Historie.',
     'Für dieses Projekt ist kein Issue-Tracker eingerichtet.',
     'Commit %s · %s',
     'Unit %s',
     'Kein Editor mit einer Unit offen.',
     'Punkt hinzufügen …',
     'Keine Schreibrechte',
     'Klick hakt ab bzw. wieder auf und schreibt die Beschreibung zurück',
     'Wird gespeichert …',
     'Verknüpfungen (%d)',
     'Hängt ab von',
     'Blockiert',
     'Unteraufgaben %s',
     'Übergeordnet',
     'Duplikat von',
     'Dupliziert durch',
     'Bezieht sich auf',
     'Erwähnt in',
     'Pull Requests',
     'Sonstige',
     'offen',
     'erledigt',
     'blockiert dieses Issue',
     'Zustand unbekannt',
     'Unteraufgabe anlegen …',
     'Verknüpfen …',
     'Unteraufgabe zu %s anlegen',
     'Projekt: %s',
     'Titel:',
     'Beschreibung (Markdown):',
     'Anlegen',
     '%s verknüpfen',
     '%s hängt ab von …',
     '%s blockiert …',
     'Kennung des anderen Issues (z. B. %s):',
     'Verknüpfen',
     'Abbrechen',
     'Issue blockiert',
     '%s blockiert dieses Issue und ist noch offen.',
     '%s und %d weitere blockieren dieses Issue und sind noch offen.',
     'Trotzdem beginnen',
     '%s ansehen',
     'Details',
     'Entwicklung',
     'Kommentar schreiben … (Markdown, Strg+Enter sendet)',
     'Senden',
     'Sende …',
     'Beenden …',
     'Issue beenden: Zielzustand, Kommentar und Übergabe',
     'Atlas-Issue',
     'Checkliste: %d von %d erledigt',
     '%s · %s',
     'Beschreibung',
     'Anhängen …',
     'Bildschirmfoto, Formular, Log oder Debug-Notiz an das aktuelle Issue anhängen',
     'Prüfen …',
     'Branch des Issues auschecken, bauen, die betroffenen Tests ausführen und verifizieren oder zurückgeben',
     'An Issue anhängen …',
     'Zusammenfassen',
     'Stand, offene Fragen und nächsten Schritt vom KI-Anbieter zusammenfassen lassen',
     'Mit KI zusammenfassen',
     'Zusammenfassung (KI)',
     'Stand',
     'Offene Fragen',
     'Keine offenen Fragen.',
     'Nächster Schritt',
     'Betroffene Units',
     'Wird zusammengefasst (%s) …',
     'Veraltet: Das Issue hat sich seitdem geändert.',
     'Neu zusammenfassen',
     'Zusammenfassen fehlgeschlagen: %s',
     'Als Kommentar übernehmen',
     'Mit KI zusammengefasst',
     '%s: %s, %s',
     '%s: keine Arbeitskopie',
     'Verbindung',
     'Tracker-Projekt',
     'Kein Zugang zum Tracker oder Token abgelehnt.',
     'Tracker nicht erreichbar.',
     'Keine Antwort innerhalb von 10 s.',
     'Unerwartete Antwort des Trackers.',
     'kein Test',
     'Klick wählt Tests für diesen Punkt',
     '%s: Klick springt zum Test, Doppelklick führt ihn aus',
     '1 Punkt ist jetzt durch Tests belegt · Abhaken',
     '%d Punkte sind jetzt durch Tests belegt · Abhaken',
     'Verwaiste Verknüpfung, der Punkt „%s“ steht nicht mehr in der Beschreibung: %s',
     'Verknüpfung lösen',
     'Mit Test verknüpfen …',
     'Test am Cursor verknüpfen',
     'Zum Test',
     'Ausführen',
     '★ Beobachten',
     'Stern im Tracker setzen und über Änderungen auf dem Laufenden bleiben',
     '★ Beobachtet',
     'Stern im Tracker entfernen',
     'eingeschränkt sichtbar',
     'Nur sichtbar für: %s',
     'Akzeptanz %s',
     'Akzeptanzkriterien: %d von %d erledigt'),
    ('No issue selected. Click an issue in “My issues” or use “Show issue…”.',
     'Back (Alt+Left)',
     'Forward (Alt+Right)',
     'Start',
     'Open in browser',
     'Copy key',
     'Refresh',
     'Cancel',
     'Loading…',
     'No description.',
     'Comments (%d)',
     '%d older comments',
     '1 older comment',
     'Comments are switched off (issues.preview.comments).',
     'Attachments (%d)',
     'Linked issues (%d)',
     'Name',
     'Size',
     'Key',
     'Title',
     'Link',
     'created %s',
     'updated %s',
     'just now',
     '%d min ago',
     '%d h ago',
     '%d d ago',
     '%d mo ago',
     '%d y ago',
     'State',
     'Priority',
     'Type',
     'Assignee',
     'Sprint/milestone',
     'Label',
     'Issue %s not found.',
     'No issue tracker set.',
     'Store token…',
     'Tracker settings…',
     'Try again',
     'mentioned in',
     'pull request',
     'Click to enlarge',
     'Image: %s',
     'Ctrl+click: preview · Ctrl+Shift+click: browser',
     'Ctrl+click: open in browser',
     'Show issue',
     'Ctrl+click on the key: preview',
     'Ctrl+click on the key: open in browser',
     'Pull request #%d · %s (%s)',
     'Show reasoning …',
     'Issues for this method (%d)',
     'Issues for this method',
     'Issues for this unit (%d)',
     'Issues for this unit',
     'Issues for %s · %d issues from %d commits',
     '%d without key',
     '1 commit',
     '%d commits',
     'Searching issues for %s…',
     'No issues for %s (%d commits searched).',
     'The history of %s could not be read (%s).',
     'The file is not in a working copy (Git or SVN).',
     '%s is not committed yet; there is no history.',
     'No issue tracker is set up for this project.',
     'Commit %s · %s',
     'Unit %s',
     'No editor with a unit is open.',
     'Add item…',
     'No write permission',
     'Click ticks or unticks and writes the description back',
     'Saving…',
     'Links (%d)',
     'Depends on',
     'Blocks',
     'Subtasks %s',
     'Parent',
     'Duplicate of',
     'Duplicated by',
     'Relates to',
     'Mentioned in',
     'Pull requests',
     'Other',
     'open',
     'done',
     'blocks this issue',
     'state unknown',
     'Create subtask…',
     'Link…',
     'Create subtask of %s',
     'Project: %s',
     'Title:',
     'Description (Markdown):',
     'Create',
     'Link %s',
     '%s depends on…',
     '%s blocks…',
     'Key of the other issue (e.g. %s):',
     'Link',
     'Cancel',
     'Issue blocked',
     '%s blocks this issue and is still open.',
     '%s and %d more block this issue and are still open.',
     'Start anyway',
     'View %s',
     'Details',
     'Development',
     'Write a comment … (Markdown, Ctrl+Enter sends)',
     'Send',
     'Sending …',
     'End …',
     'End the issue: target state, comment and hand-over',
     'Atlas issue',
     'Checklist: %d of %d done',
     '%s · %s',
     'Description',
     'Attach …',
     'Attach a screenshot, form, log or debug note to the current issue',
     'Review…',
     'Check out the issue''s branch, build, run the affected tests, then verify or hand back',
     'Attach to issue …',
     'Summarize',
     'Let the AI provider summarize state, open questions and next step',
     'Summarize with AI',
     'Summary (AI)',
     'Status',
     'Open questions',
     'No open questions.',
     'Next step',
     'Affected units',
     'Summarizing (%s) …',
     'Out of date: the issue has changed since.',
     'Summarize again',
     'Summary failed: %s',
     'Use as comment',
     'Summarized with AI',
     '%s: %s, %s',
     '%s: no working copy',
     'Connection',
     'Tracker project',
     'No access to the tracker or token rejected.',
     'Tracker unreachable.',
     'No answer within 10 s.',
     'Unexpected answer from the tracker.',
     'no test',
     'Click picks tests for this item',
     '%s: click goes to the test, double-click runs it',
     '1 item is now covered by tests · Check it off',
     '%d items are now covered by tests · Check them off',
     'Orphaned link, the item “%s” is no longer in the description: %s',
     'Remove link',
     'Link to test…',
     'Link test at cursor',
     'Go to test',
     'Run',
     '★ Watch',
     'Set the star in the tracker and keep up with changes',
     '★ Watching',
     'Remove the star in the tracker',
     'limited visibility',
     'Only visible to: %s',
     'Acceptance %s',
     'Acceptance criteria: %d of %d done'));

{ TAtlasIssueStrings }

class function TAtlasIssueStrings.Text(AId: TAtlasIssueTextId): string;
begin
  Result := cIssueTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasIssueStrings.Fmt(AId: TAtlasIssueTextId; const AArgs: array of const): string;
begin
  Result := Format(cIssueTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cIssueDevTexts: array[TAtlasLanguage, TAtlasIssueDevTextId] of string = (
    ('Entwicklung wird gesucht …',
     'Das Projekt liegt in keiner Arbeitskopie (Git oder SVN).',
     'Die Versionsverwaltung ist abgeschaltet (vcs.provider = off).',
     '%s ist nicht installiert.',
     'Die Versionsverwaltung meldete einen Fehler (%s).',
     'Branches (%d)',
     'Kein Branch mit %s im Namen.',
     'Branch',
     'Ort',
     'Stand',
     'lokal',
     'entfernt',
     'lokal und entfernt',
     '%d voraus, %d zurück gegenüber %s',
     'aktuell',
     'Wechseln',
     'Commits (%d)',
     'Commits (%d, ältere nicht durchsucht)',
     'Kein Commit mit %s in der Nachricht.',
     'Commit',
     'Betreff',
     'Autor',
     'Zeit',
     'Klick: Diff, Doppelklick: erste geänderte Unit an der Stelle öffnen',
     'Pull Requests (%d)',
     'Kein Pull Request zu %s.',
     'Nummer',
     'CI',
     'offen',
     'Entwurf',
     'gemergt',
     'geschlossen',
     '● läuft',
     '● grün',
     '● rot',
     '–',
     'Im Tracker verknüpfte Änderungen (%d)',
     'Tracker: %s',
     'Geänderte Units (%d)',
     'Keine geänderten Dateien in der Arbeitskopie.',
     'Ohne Projekt',
     '%s (gelöscht)',
     'Pull Requests (aus %s, %d)',
     'Zustand unbekannt',
     'Zeilen ohne Link: Die Adresse gehört zu keinem bekannten Server.',
     'Die Pull Requests waren nicht vollständig lesbar.'),
    ('Looking for development…',
     'The project is not in a working copy (Git or SVN).',
     'Version control is switched off (vcs.provider = off).',
     '%s is not installed.',
     'Version control reported an error (%s).',
     'Branches (%d)',
     'No branch with %s in its name.',
     'Branch',
     'Where',
     'Status',
     'local',
     'remote',
     'local and remote',
     '%d ahead, %d behind %s',
     'current',
     'Switch',
     'Commits (%d)',
     'Commits (%d, older ones not searched)',
     'No commit with %s in its message.',
     'Commit',
     'Subject',
     'Author',
     'Time',
     'Click: diff, double-click: open the first changed unit at the change',
     'Pull requests (%d)',
     'No pull request for %s.',
     'Number',
     'CI',
     'open',
     'draft',
     'merged',
     'closed',
     '● running',
     '● passed',
     '● failed',
     '–',
     'Changes linked in the tracker (%d)',
     'Tracker: %s',
     'Changed units (%d)',
     'No changed files in the working copy.',
     'No project',
     '%s (deleted)',
     'Pull requests (from %s, %d)',
     'state unknown',
     'Rows without a link: the address does not belong to a known server.',
     'The pull requests could not be read completely.'));

{ TAtlasIssueDevStrings }

class function TAtlasIssueDevStrings.Text(AId: TAtlasIssueDevTextId): string;
begin
  Result := cIssueDevTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasIssueDevStrings.Fmt(AId: TAtlasIssueDevTextId; const AArgs: array of const): string;
begin
  Result := Format(cIssueDevTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cBoardTexts: array[TAtlasLanguage, TAtlasBoardTextId] of string = (
    ('Atlas-Board',
     'Board bzw. Projekt',
     'Sprint bzw. Iteration',
     'Nur meine',
     'Alle',
     'Suchen (Kennung, Titel, Zuständig, Tag)',
     'Aktualisieren',
     'Wird geladen …',
     'Keine Karten in diesem Sprint.',
     'Keine Karten für dich. „Alle“ zeigt das ganze Board.',
     'Ohne Spalte',
     'Offen',
     'Geschlossen',
     '%s (%d)',
     'Ohne Zuordnung',
     'Karte verschieben',
     '%s → %s?',
     'Kommentar (optional, Markdown):',
     'Verschieben',
     'Nicht mehr fragen',
     'Beginnen',
     'Vorschau',
     'Im Browser öffnen',
     'Kennung kopieren',
     'Mir zuweisen'),
    ('Atlas board',
     'Board or project',
     'Sprint or iteration',
     'Mine only',
     'All',
     'Search (key, title, assignee, tag)',
     'Refresh',
     'Loading…',
     'No cards in this sprint.',
     'No cards for you. “All” shows the whole board.',
     'No column',
     'Open',
     'Closed',
     '%s (%d)',
     'Uncategorized',
     'Move card',
     '%s → %s?',
     'Comment (optional, Markdown):',
     'Move',
     'Don''t ask again',
     'Start',
     'Preview',
     'Open in browser',
     'Copy key',
     'Assign to me'));

{ TAtlasBoardStrings }

class function TAtlasBoardStrings.Text(AId: TAtlasBoardTextId): string;
begin
  Result := cBoardTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBoardStrings.Fmt(AId: TAtlasBoardTextId; const AArgs: array of const): string;
begin
  Result := Format(cBoardTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cFlowTexts: array[TAtlasLanguage, TAtlasFlowTextId] of string = (
    ('Atlas-Ablauf',
     'Aktualisieren',
     'Wird geladen …',
     '%s · %d Tage · %d Issues · %d Wechsel',
     ' · unvollständig (Grenze erreicht)',
     'Keine Zustände im Zeitraum.',
     '⌀ %s Tage',
     '⌀ –',
     '%d offen',
     ' · %d ich',
     ' · %d lange',
     'Ende',
     'Liegt lange (ab %d Tagen)',
     'Liegt lange in „%s“ (ab %d Tagen) · Klick auf den Zustand zeigt wieder alle',
     'nichts',
     'Kennung',
     'Titel',
     'Zustand',
     'seit',
     'Zuständig',
     '%d Tagen',
     'über %d Tagen',
     'Als Markdown kopieren',
     'Als JSON kopieren'),
    ('Atlas Flow',
     'Refresh',
     'Loading…',
     '%s · %d days · %d issues · %d changes',
     ' · incomplete (limit reached)',
     'No states in this period.',
     '⌀ %s days',
     '⌀ –',
     '%d open',
     ' · %d mine',
     ' · %d stuck',
     'End',
     'Stuck (%d days or more)',
     'Stuck in “%s” (%d days or more) · click the state again to show all',
     'none',
     'Key',
     'Title',
     'State',
     'Since',
     'Assignee',
     '%d days',
     'over %d days',
     'Copy as Markdown',
     'Copy as JSON'));

{ TAtlasFlowStrings }

class function TAtlasFlowStrings.Text(AId: TAtlasFlowTextId): string;
begin
  Result := cFlowTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasFlowStrings.Fmt(AId: TAtlasFlowTextId; const AArgs: array of const): string;
begin
  Result := Format(cFlowTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cWorkflowTexts: array[TAtlasLanguage, TAtlasWorkflowTextId] of string = (
    ('%s beenden',
     'Zielzustand:',
     'Zustand nicht ändern',
     'Kommentar (Markdown, leer = keiner):',
     'Zuständigkeit übergeben an:',
     'Senden',
     'Abbrechen',
     'Sende an den Tracker …',
     'Vorschau',
     'Bearbeiten',
     'Textbaustein ▾',
     '(keine Textbausteine, siehe Optionen › Issue-Tracker)',
     'Entwurf vom %s',
     'Entwurf vom %s vorhanden',
     'Entwurf gespeichert',
     'Verwerfen',
     'Übernehmen',
     'Nichts zu zeigen.',
     'Bild: %s',
     '@ Benutzer, # Issue, Strg+Leer Textbaustein, Strg+B fett, Strg+I kursiv, Strg+Umschalt+K Code-Block, '
       + 'Strg+Enter sendet',
     'Übergang:',
     'Übergang (ab „%s“):',
     '„%s“ ist ab „%s“ nicht erlaubt.',
     'Zeit (Dauer, Arbeitstyp):',
     'Feld „%s“ hinzufügen',
     '%s Feld „%s“ ergänzen und erneut senden.',
     'Zeit',
     'Felder',
     'Kommentar',
     'Zustand',
     'Übergang',
     'Prüfen …',
     'Branch des Issues auschecken, bauen, die betroffenen Tests ausführen und verifizieren oder zurückgeben',
     '%s prüfen',
     'Branch:',
     'Wechseln',
     'Mehrere Branches tragen %s: einen wählen und „Wechseln“.',
     'Kein Branch trägt %s: einen wählen und „Wechseln“.',
     'Eigener Stand gemerkt (%s)',
     'Eigener Stand: kein Branch erkannt, kein Rückweg',
     'Branch noch nicht gewechselt',
     'Wechsle auf %s …',
     'Branch gewechselt (%s)',
     'Wechsel auf %s gescheitert (%s)',
     'Ergebnis:',
     'Kommentar:',
     'Danach zurück zu %s (mein Stand)',
     'Später entscheiden',
     'Senden',
     'Senden und zurück',
     '%s: Zustand ändern',
     'Übergang:',
     'Zustand behalten (nur Kommentar)',
     'Jetzt laufen lassen',
     'Ohne Prüfung beenden',
     'Trotzdem beenden',
     'Beenden',
     'Doppelklick oder Enter springt zur Stelle.',
     'Für alle',
     'Wer den Kommentar sieht. Vorbelegt mit der Einstellung des Tracker-Projekts.',
     'YouTrack nennt dir keine Gruppen, dir fehlt das Recht, sie zu lesen.',
     'Anzeigen'),
    ('End %s',
     'Target state:',
     'Keep state',
     'Comment (Markdown, empty = none):',
     'Hand over to:',
     'Send',
     'Cancel',
     'Sending to the tracker …',
     'Preview',
     'Edit',
     'Snippet ▾',
     '(no snippets, see Options › Issue tracker)',
     'Draft from %s',
     'Draft from %s available',
     'Draft saved',
     'Discard',
     'Use draft',
     'Nothing to preview.',
     'Image: %s',
     '@ user, # issue, Ctrl+Space snippet, Ctrl+B bold, Ctrl+I italic, Ctrl+Shift+K code block, Ctrl+Enter sends',
     'Transition:',
     'Transition (from “%s”):',
     '“%s” is not allowed from “%s”.',
     'Time (duration, work type):',
     'Add field “%s”',
     '%s Fill in “%s” and send again.',
     'Time',
     'Fields',
     'Comment',
     'State',
     'Transition',
     'Review…',
     'Check out the issue''s branch, build, run the affected tests, then verify or hand back',
     'Review %s',
     'Branch:',
     'Switch',
     'Several branches carry %s: choose one and click “Switch”.',
     'No branch carries %s: choose one and click “Switch”.',
     'Own state saved (%s)',
     'Own state: no branch found, no way back',
     'Branch not switched yet',
     'Switching to %s…',
     'Switched branch (%s)',
     'Switching to %s failed (%s)',
     'Result:',
     'Comment:',
     'Then back to %s (my state)',
     'Decide later',
     'Send',
     'Send and go back',
     '%s: Change state',
     'Transition:',
     'Keep the state (comment only)',
     'Run now',
     'End without check',
     'End anyway',
     'End',
     'Double-click or Enter jumps to the place.',
     'Everyone',
     'Who sees the comment. Preset from the settings of the tracker project.',
     'YouTrack does not name any groups to you, you lack the permission to read them.',
     'Show'));

{ TAtlasWorkflowStrings }

class function TAtlasWorkflowStrings.Text(AId: TAtlasWorkflowTextId): string;
begin
  Result := cWorkflowTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasWorkflowStrings.Fmt(AId: TAtlasWorkflowTextId; const AArgs: array of const): string;
begin
  Result := Format(cWorkflowTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasWorkflowStrings.English: Boolean;
begin
  Result := TAtlasStrings.Language = TAtlasLanguage.English;
end;

const
  cTimeTexts: array[TAtlasLanguage, TAtlasTimeTextId] of string = (
    ('Zeit buchen',
     '%s auf %s buchen?',
     'Dauer:',
     'Arbeitstyp:',
     'Beschreibung:',
     'Als Kommentar „Aufwand: …“ senden',
     'Buchen',
     'Später',
     'Verwerfen',
     'Buche …',
     'Zeiterfassung im YouTrack-Projekt aus; die Zeit bleibt lokal.',
     'Bitte eine Dauer wie 1:25 oder 85 min eingeben.',
     'GitHub kennt keine Zeiterfassung: Ohne Kommentar vermerkt Atlas die Zeit nur lokal als gebucht.',
     'Offene Zeitbuchungen',
     'Keine offene Zeit.',
     '%s · %s · %s',
     'Buchen …',
     'Verwerfen …',
     'Schließen',
     'Offen',
     'Diese Woche',
     'Lade …',
     'Diese Woche ist noch nichts gebucht.',
     '%s gebucht, %s bis %s',
     'Nur die ersten %d Buchungen.',
     'Issue',
     'Arbeitstyp',
     '(ohne)',
     'Summe'),
    ('Log time',
     'Log %s on %s?',
     'Duration:',
     'Work type:',
     'Description:',
     'Send as comment "Effort: …"',
     'Log',
     'Later',
     'Discard',
     'Logging …',
     'Time tracking is off in the YouTrack project; the time stays local.',
     'Please enter a duration like 1:25 or 85 min.',
     'GitHub has no time tracking: without a comment Atlas only marks the time as logged locally.',
     'Pending time entries',
     'No pending time.',
     '%s · %s · %s',
     'Log …',
     'Discard …',
     'Close',
     'Pending',
     'This week',
     'Loading …',
     'No time logged this week.',
     '%s logged, %s to %s',
     'Only the first %d entries.',
     'Issue',
     'Work type',
     '(none)',
     'Total'));

{ TAtlasTimeStrings }

class function TAtlasTimeStrings.Text(AId: TAtlasTimeTextId): string;
begin
  Result := cTimeTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTimeStrings.Fmt(AId: TAtlasTimeTextId; const AArgs: array of const): string;
begin
  Result := Format(cTimeTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cAttachTexts: array[TAtlasLanguage, TAtlasAttachTextId] of string = (
    ('An Issue anhängen',
     'Issue:',
     'Die Dateien werden als Anhänge an das Issue in %s geladen.',
     '%s nimmt über die Schnittstelle keine Anhänge an: Bilder kommen in die Zwischenablage, Texte als '
       + 'Codeblock in einen Kommentar; danach öffnet der Browser das Issue.',
     'Was anhängen?',
     'Bildschirmfoto des laufenden Programms:',
     'Per Klick wählen',
     'Auf das Fenster klicken (Esc oder rechte Maustaste bricht ab) …',
     '(kein Fenster)',
     '(kein Programm)',
     'Das debuggte Programm hat kein sichtbares Fenster mit Titel.',
     'Es läuft kein Programm im Debugger; „Per Klick wählen“ nimmt ein beliebiges Fenster auf.',
     'Der nächste Klick nimmt das Fenster darunter auf; ein Programm im Debugger kommt dafür nach vorn. Esc oder '
       + 'rechte Maustaste bricht ab.',
     'Markieren …',
     'Formular im Designer: %s',
     'Formular im Designer (keines offen)',
     'Logdatei:',
     '…',
     'nur die letzten Zeilen:',
     'Logdateien (*.log;*.txt)|*.log;*.txt|Alle Dateien (*.*)|*.*',
     '%s (letzte %d Zeilen)',
     'nicht lesbar: %s',
     'Debug-Notiz (Ort, Aufrufstapel, letzte Exception)',
     'Debug-Notiz (nur bei angehaltenem Programm)',
     'Exception-Verlauf (%d Einträge)',
     'Exception-Verlauf (leer)',
     'Kommentar mit Verweis auf die Anhänge:',
     'Wird erst mit „Senden“ übertragen:',
     '(nur der Kommentar)',
     'Senden',
     'bildschirmfoto',
     'formular-%s',
     'exception-verlauf.txt',
     'Exception-Verlauf',
     'Debug-Notiz',
     'Bildschirmfoto nicht möglich (Fenster minimiert oder geschlossen).',
     'Bild markieren',
     'Rahmen',
     'Pfeil',
     'Schwärzen',
     'Rückgängig',
     'Übernehmen',
     'Absturzfall (%d Dateien)',
     'Beschränkt ist nur der Kommentar: Die Dateien sieht jeder, der das Issue sieht.'),
    ('Attach to issue',
     'Issue:',
     'The files are uploaded as attachments to the issue in %s.',
     '%s does not accept attachments through its API: images go to the clipboard, texts into a comment as code '
       + 'blocks; then the browser opens the issue.',
     'What to attach?',
     'Screenshot of the running program:',
     'Pick by click',
     'Click the window (Esc or right click cancels) …',
     '(no window)',
     '(no program)',
     'The debugged program has no visible window with a title.',
     'No program is running in the debugger; “Pick by click” captures any window.',
     'The next click captures the window below it; a program in the debugger is brought to the front first. Esc '
       + 'or right click cancels.',
     'Mark up …',
     'Form in designer: %s',
     'Form in designer (none open)',
     'Log file:',
     '…',
     'only the last lines:',
     'Log files (*.log;*.txt)|*.log;*.txt|All files (*.*)|*.*',
     '%s (last %d lines)',
     'not readable: %s',
     'Debug note (location, call stack, last exception)',
     'Debug note (only while the program is paused)',
     'Exception history (%d entries)',
     'Exception history (empty)',
     'Comment referencing the attachments:',
     'Sent only when you click “Send”:',
     '(comment only)',
     'Send',
     'screenshot',
     'form-%s',
     'exception-history.txt',
     'Exception history',
     'Debug note',
     'Screenshot not possible (window minimised or closed).',
     'Mark up image',
     'Rectangle',
     'Arrow',
     'Blacken',
     'Undo',
     'Apply',
     'Crash case (%d files)',
     'Only the comment is restricted: everyone who can see the issue sees the files.'));

{ TAtlasAttachStrings }

class function TAtlasAttachStrings.Text(AId: TAtlasAttachTextId): string;
begin
  Result := cAttachTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAttachStrings.Fmt(AId: TAtlasAttachTextId; const AArgs: array of const): string;
begin
  Result := Format(cAttachTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cNewIssueTexts: array[TAtlasLanguage, TAtlasNewIssueTextId] of string = (
    ('Issue anlegen',
     'Tracker:',
     'Projekt:',
     'Titel:',
     'Beschreibung (Markdown):',
     'Codeausschnitt mitsenden',
     'Typ:',
     'Priorität:',
     'Zuständig:',
     'mir zuweisen',
     'gleich beginnen',
     'Listen des Trackers werden geladen …',
     'Listen nicht geladen; Typ, Priorität und Zuständig lassen sich eintippen.',
     'Anlegen',
     'Abbrechen',
     'Wird angelegt …',
     'Bitte einen Titel eingeben.',
     'Für dieses Projekt ist kein Issue-Tracker eingerichtet. Auf der Seite Issue-Tracker eine Verbindung anlegen und das Projekt zuordnen.',
     'Arbeitskopien vorschlagen – %s',
     'Gefunden in der Projektdatei, deren Externals bzw. Submodulen, der Projektgruppe und den zuletzt geöffneten Projekten. Häkchen setzen, dann „Übernehmen“.',
     'Pfad',
     'Art',
     'Warum vorgeschlagen',
     'Arbeitskopie von %s',
     'svn:externals in %s',
     'Git-Submodul in %s',
     'Projekt der Gruppe: %s',
     'origin = %s',
     'Worktree desselben Repositorys',
     'Nichts gefunden – Ordner selbst wählen …',
     'Übernehmen',
     'Suche Arbeitskopien …',
     'Vorlage:',
     'Leeres Issue',
     'Meilenstein:',
     '(keiner)',
     'Im Browser fortsetzen',
     '„%s“ ist ein Pflichtfeld.',
     'Pflichtfelder ohne Wert: %s',
     'Diese Vorlage kann Atlas nicht darstellen; bitte „Im Browser fortsetzen“.',
     '„%s“: Der Wert passt nicht (Zahl, Datum als JJJJ-MM-TT bzw. eine der Optionen).',
     'Aus der Vorlage: %s',
     'Labels %s',
     'Zuständig %s',
     'Projekte %s',
     'JJJJ-MM-TT',
     'Gibt es schon?',
     'Hinweise:',
     '⚠ Pflichtfeld „%s“ ist leer',
     '⚠ Keine Version genannt',
     '⚠ Keine Schritte zum Nachstellen',
     '⚠ Schritte ohne Nummern',
     '⚠ Erwartetes Verhalten fehlt',
     '⚠ Tatsächliches Verhalten fehlt',
     '⚠ Pfad, Benutzer- oder Rechnername: %s',
     '✓ Schritte nummeriert',
     '⚠ Abschnitt „%s“ ist leer',
     '%s einfügen',
     'Abschnitt einfügen',
     'Nummerieren',
     'Anonymisieren',
     'Ausfüllen',
     'Anlegen bleibt möglich.',
     'Öffnen',
     'Stattdessen kommentieren',
     'Dialog schließen und %s mit diesem Text kommentieren',
     'erledigt'),
    ('Create issue',
     'Tracker:',
     'Project:',
     'Title:',
     'Description (Markdown):',
     'Include code snippet',
     'Type:',
     'Priority:',
     'Assignee:',
     'assign to me',
     'start right away',
     'Loading the tracker''s lists …',
     'Lists not loaded; type, priority and assignee can be typed.',
     'Create',
     'Cancel',
     'Creating …',
     'Please enter a title.',
     'No issue tracker is set up for this project. Add a connection on the Issue tracker page and assign the project.',
     'Suggest working copies – %s',
     'Found in the project file, its externals or submodules, the project group and the recently opened projects. Tick the ones you want, then “Apply”.',
     'Path',
     'Kind',
     'Why suggested',
     'Working copy of %s',
     'svn:externals in %s',
     'Git submodule in %s',
     'Project of the group: %s',
     'origin = %s',
     'Worktree of the same repository',
     'Nothing found – choose folder…',
     'Apply',
     'Searching working copies…',
     'Template:',
     'Blank issue',
     'Milestone:',
     '(none)',
     'Continue in browser',
     '"%s" is required.',
     'Required fields without a value: %s',
     'Atlas cannot show this template; please use “Continue in browser”.',
     '"%s": the value does not fit (number, date as YYYY-MM-DD or one of the options).',
     'From the template: %s',
     'labels %s',
     'assignees %s',
     'projects %s',
     'YYYY-MM-DD',
     'Already reported?',
     'Hints:',
     '⚠ Required field "%s" is empty',
     '⚠ No version given',
     '⚠ No steps to reproduce',
     '⚠ Steps without numbers',
     '⚠ Expected behavior is missing',
     '⚠ Actual behavior is missing',
     '⚠ Path, user or computer name: %s',
     '✓ Steps are numbered',
     '⚠ Section "%s" is empty',
     'Insert %s',
     'Insert section',
     'Number them',
     'Anonymize',
     'Fill in',
     'You can still create the issue.',
     'Open',
     'Comment instead',
     'Close this dialog and comment on %s with this text',
     'resolved'));

{ TAtlasNewIssueStrings }

class function TAtlasNewIssueStrings.Text(AId: TAtlasNewIssueTextId): string;
begin
  Result := cNewIssueTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasNewIssueStrings.Fmt(AId: TAtlasNewIssueTextId; const AArgs: array of const): string;
begin
  Result := Format(cNewIssueTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cMyIssuesTexts: array[TAtlasLanguage, TAtlasMyIssuesTextId] of string = (
    ('Meine Issues',
     'Meine Issues · %s',
     'Beginnen',
     '„Beginnen“ legt den Branch an und öffnet das Projekt.',
     '„Beginnen“ merkt das Issue als aktuelles (Präfix für Commit-Nachrichten).',
     'Kein Issue-Tracker in der .atlas des Projekts (Abschnitt „tracker“ mit „provider“, „url“ und „project“).',
     'Noch kein Projekt. Der Bereich zeigt die Issues des aktiven bzw. gewählten Projekts.',
     'Issues werden abgefragt …',
     'Keine offenen Issues für diese Abfrage.',
     'Anmeldung vom Tracker abgelehnt: Token ungültig, abgelaufen oder ohne Rechte (Zugang zum Issue-Tracker neu hinterlegen)',
     'Noch kein Token: Rechtsklick › Zugang zum Issue-Tracker hinterlegen …',
     'Projekt beim Tracker nicht gefunden',
     'Abfrage abgelehnt oder Antwort nicht lesbar',
     ' (Entwurf)',
     'CI grün',
     'CI rot',
     'CI läuft',
     'aktuell',
     'Aktuelles Issue: %s',
     'Im Browser öffnen',
     'Pull-Request im Browser öffnen',
     'Beginnen (Branch anlegen)',
     'Nur merken',
     'Tracker jetzt abfragen',
     'Aktuelles Issue beenden',
     'Klick öffnet das Issue im Browser',
     'Klick öffnet den Pull-Request im Browser',
     'Branch: %s',
     'Merkt %s als aktuelles Issue',
     '%s · %d offen',
     'Vorschau',
     'Klick: Vorschau in „Atlas-Issue“, Strg+Klick: im Browser öffnen',
     'Kein Tracker für dieses Projekt – zuordnen …',
     'Delphi-Projekt einem Tracker-Projekt zuordnen (Tools › Optionen › Atlas › Issue-Tracker)',
     'Mir zugewiesen',
     'Abfragen bearbeiten …',
     'Abfrage wählen (Tools › Optionen › Atlas › Issue-Tracker)',
     'Abfrage: %s',
     'Gefiltert: %s · alle zeigen',
     'Filter aufheben, wieder alle meine Issues zeigen',
     'Neu seit dem letzten Öffnen',
     'Projekt: %s',
     'Automatisch',
     'Automatisch – nach dem Delphi-Projekt (%s)',
     'Automatisch – nach dem Delphi-Projekt',
     'Alle Tracker-Projekte',
     'Tracker-Projekte bearbeiten …',
     'Welches Tracker-Projekt „Meine Issues“ zeigt, unabhängig vom geöffneten Delphi-Projekt',
     '+ %d weitere',
     'Kein Zugang hinterlegt',
     'Abfrage fehlgeschlagen: %s',
     'Keine Issues',
     'wird abgefragt …',
     'Alle zusammen',
     'Filter: %s',
     'alle',
     'offen',
     'mir zugewiesen',
     'Gemeinsamer Filter über alle Quellen: offen, mir zugewiesen, Label',
     'Nur offene',
     'Mir zugewiesen',
     'Mir zugewiesen (Anmeldename noch unbekannt)',
     'Alle Labels',
     'Sortierung: %s',
     'zuletzt geändert',
     'Zustand',
     'Quelle',
     'Stimmen',
     'Gemeinsame Sortierung über alle Quellen; Priorität ist je Tracker verschieden und zählt deshalb nicht',
     'Kein Issue passt zum Filter.',
     'Quelle: %s',
     'wieder offen',
     '%s, %s: „%s“',
     '%s → %s, kein neuer Kommentar',
     'Weiterarbeiten auf %s',
     'Weiterarbeiten',
     'Gelesen',
     'Wechselt auf den Branch, auf dem du %s beendet hast, und öffnet die gemerkten Reiter wieder; der Zustand bleibt',
     'Marke „wieder offen“ entfernen',
     'Klick: in der Vorschau an diesem Kommentar öffnen',
     'Zugang zum Issue-Tracker hinterlegen …',
     'Stimmen: %d',
     'Nach Stimmen sortieren',
     'Beobachten',
     'Nicht mehr beobachten'),
    ('My issues',
     'My issues · %s',
     'Start',
     '“Start” creates the branch and opens the project.',
     '“Start” remembers the issue as the current one (prefix for commit messages).',
     'No issue tracker in the project’s .atlas (section “tracker” with “provider”, “url” and “project”).',
     'No project yet. The section shows the issues of the active or selected project.',
     'Querying issues …',
     'No open issues for this query.',
     'Sign-in refused by the tracker: token invalid, expired or without rights (store issue tracker access again)',
     'No token yet: right-click › Store issue tracker access …',
     'Project not found at the tracker',
     'Query refused or answer not readable',
     ' (draft)',
     'CI green',
     'CI red',
     'CI running',
     'current',
     'Current issue: %s',
     'Open in browser',
     'Open pull request in browser',
     'Start (create branch)',
     'Remember only',
     'Query tracker now',
     'End current issue',
     'Click opens the issue in the browser',
     'Click opens the pull request in the browser',
     'Branch: %s',
     'Remembers %s as the current issue',
     '%s · %d open',
     'Preview',
     'Click: preview in “Atlas issue”, Ctrl+click: open in browser',
     'No tracker for this project – assign …',
     'Assign the Delphi project to a tracker project (Tools › Options › Atlas › Issue tracker)',
     'Assigned to me',
     'Edit queries …',
     'Choose query (Tools › Options › Atlas › Issue tracker)',
     'Query: %s',
     'Filtered: %s · show all',
     'Clear the filter and show all my issues again',
     'New since you last opened it',
     'Project: %s',
     'Automatic',
     'Automatic – by the Delphi project (%s)',
     'Automatic – by the Delphi project',
     'All tracker projects',
     'Edit tracker projects…',
     'Which tracker project “My issues” shows, independent of the open Delphi project',
     '+ %d more',
     'No access stored',
     'Query failed: %s',
     'No issues',
     'querying…',
     'All together',
     'Filter: %s',
     'all',
     'open',
     'assigned to me',
     'Shared filter across all sources: open, assigned to me, label',
     'Open only',
     'Assigned to me',
     'Assigned to me (login not known yet)',
     'All labels',
     'Sort order: %s',
     'last updated',
     'state',
     'source',
     'votes',
     'Shared sort order across all sources; priority differs per tracker and therefore does not count',
     'No issue matches the filter.',
     'Source: %s',
     'reopened',
     '%s, %s: “%s”',
     '%s → %s, no new comment',
     'Continue on %s',
     'Continue',
     'Mark as read',
     'Switches to the branch you finished %s on and reopens the remembered tabs; the state stays',
     'Remove the “reopened” mark',
     'Click: open the preview at this comment',
     'Store issue tracker access …',
     'Votes: %d',
     'Sort by votes',
     'Watch',
     'Stop watching'));

{ TAtlasMyIssuesStrings }

class function TAtlasMyIssuesStrings.Text(AId: TAtlasMyIssuesTextId): string;
begin
  Result := cMyIssuesTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMyIssuesStrings.Fmt(AId: TAtlasMyIssuesTextId; const AArgs: array of const): string;
begin
  Result := Format(cMyIssuesTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cSprintTexts: array[TAtlasLanguage, TAtlasSprintTextId] of string = (
    ('Sprint',
     'noch %d Tage',
     'noch 1 Tag',
     'beendet',
     'beginnt am %s',
     'meine offen',
     'meine erledigt',
     'Team übrig',
     'Punkte',
     'Issues',
     'erledigt %s · Vorsprint %s am selben Tag %s',
     'Velocity',
     'Kein Projekt geöffnet.',
     'Kein Board für dieses Projekt – zuordnen …',
     'Kein Board gefunden (YouTrack: Agile Board, GitHub: Projekt mit Iterationen).',
     'Das Board hat keinen Sprint mit Zeitraum.',
     'Wird geladen …',
     'Stand vom %s · %s',
     'Tag %d (%s): Rest %s · ideal %s',
     'Vorsprint %s',
     'YouTrack-Bericht',
     'Meine offenen Issues dieses Sprints in „Meine Issues“ zeigen',
     'Meine erledigten Issues dieses Sprints in „Meine Issues“ zeigen',
     'Board öffnen (Atlas-Board)',
     'Board im Browser öffnen',
     'Seite Issue-Tracker öffnen und das Projekt zuordnen',
     '%s beginnen',
     '%s „%s“ ist in keinem Sprint von „%s“.',
     'In den laufenden Sprint „%s“ (bis %s) aufnehmen?',
     'In den laufenden Sprint „%s“ aufnehmen?',
     'dd.mm.',
     'Nicht mehr fragen',
     'Ohne Sprint beginnen',
     'Aufnehmen und beginnen',
     'Abbrechen'),
    ('Sprint',
     '%d days left',
     '1 day left',
     'ended',
     'starts on %s',
     'my open',
     'my done',
     'team left',
     'points',
     'issues',
     'done %s · previous sprint %s on the same day %s',
     'Velocity',
     'No project open.',
     'No board for this project – assign …',
     'No board found (YouTrack: agile board, GitHub: project with iterations).',
     'The board has no sprint with a time frame.',
     'Loading …',
     'As of %s · %s',
     'Day %d (%s): left %s · ideal %s',
     'previous sprint %s',
     'YouTrack report',
     'Show my open issues of this sprint in “My issues”',
     'Show my finished issues of this sprint in “My issues”',
     'Open the board (Atlas board)',
     'Open the board in the browser',
     'Open the Issue tracker page and assign the project',
     'Start %s',
     '%s "%s" is in no sprint of "%s".',
     'Add it to the running sprint "%s" (until %s)?',
     'Add it to the running sprint "%s"?',
     'mmm d',
     'Don''t ask again',
     'Start without sprint',
     'Add and start',
     'Cancel'));

{ TAtlasSprintStrings }

class function TAtlasSprintStrings.Text(AId: TAtlasSprintTextId): string;
begin
  Result := cSprintTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSprintStrings.Fmt(AId: TAtlasSprintTextId; const AArgs: array of const): string;
begin
  Result := Format(cSprintTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cVersionTexts: array[TAtlasLanguage, TAtlasVersionTextId] of string = (
    ('Versionen',
     'Meilensteine',
     'Versionen und Meilensteine',
     '%d offen',
     '1 offen',
     '%d blockiert',
     'mindestens %d blockiert',
     '%d bl.',
     'ohne Datum',
     'dd.mm.',
     'dd.mm.yyyy',
     '+ %d weitere Versionen',
     '+ 1 weitere Version',
     '+ %d weitere Meilensteine',
     '+ 1 weiterer Meilenstein',
     'Abbrechen',
     'Kein einzelnes Projekt gewählt.',
     'Kein Tracker für dieses Projekt – zuordnen …',
     'Dieses Projekt hat kein Versionsfeld – wählen …',
     'Keine unveröffentlichten Versionen.',
     'Keine offenen Meilensteine.',
     'Wird geladen …',
     'Stand vom %s · %s',
     'fällig am %s',
     '%d erledigt · %d offen, davon %d blockiert',
     '%d erledigt · %d offen, davon mindestens %d blockiert',
     '%d erledigt · %d offen',
     'Offene und erledigte Issues waren nicht zählbar.',
     'Blockierte Issues waren nicht zählbar.',
     'GitHub zählt Pull Requests mit.',
     'Klick: offene Issues zeigen',
     'Klick: Abschnitt auf- oder zuklappen',
     'Offene Issues von %s verschieben',
     '%d Issues von %s sind noch offen. Wählen Sie, welche verschoben werden.',
     '1 Issue von %s ist noch offen.',
     'Gelistet sind die ersten %d von %d; für den Rest den Befehl erneut ausführen.',
     'Mehr als %d Issues von %s sind noch offen, gelistet sind nur die ersten. Wählen Sie, welche verschoben ' +
       'werden, und führen Sie für den Rest den Befehl erneut aus.',
     'Verschieben nach:',
     'Alle',
     'Keine',
     '%d von %d gewählt',
     'Befehl: %s',
     'Andere Versionen eines Issues bleiben.',
     '%d Issues verschieben',
     '1 Issue verschieben'),
    ('Versions',
     'Milestones',
     'Versions and milestones',
     '%d open',
     '1 open',
     '%d blocked',
     'at least %d blocked',
     '%d bl.',
     'no date',
     'mmm d',
     'mmm d, yyyy',
     '+ %d more versions',
     '+ 1 more version',
     '+ %d more milestones',
     '+ 1 more milestone',
     'Cancel',
     'No single project selected.',
     'No tracker for this project – assign …',
     'This project has no version field – choose …',
     'No unreleased versions.',
     'No open milestones.',
     'Loading …',
     'As of %s · %s',
     'due %s',
     '%d done · %d open, %d of them blocked',
     '%d done · %d open, at least %d of them blocked',
     '%d done · %d open',
     'Open and finished issues could not be counted.',
     'Blocked issues could not be counted.',
     'GitHub counts pull requests too.',
     'Click: show the open issues',
     'Click: expand or collapse the section',
     'Move open issues of %s',
     '%d issues of %s are still open. Choose the ones to move.',
     '1 issue of %s is still open.',
     'The first %d of %d are listed; run the command again for the rest.',
     'More than %d issues of %s are still open, only the first are listed. Choose the ones to move and run the ' +
       'command again for the rest.',
     'Move to:',
     'All',
     'None',
     '%d of %d selected',
     'Command: %s',
     'Other versions of an issue stay as they are.',
     'Move %d issues',
     'Move 1 issue'));

{ TAtlasVersionStrings }

class function TAtlasVersionStrings.Text(AId: TAtlasVersionTextId): string;
begin
  Result := cVersionTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasVersionStrings.Fmt(AId: TAtlasVersionTextId; const AArgs: array of const): string;
begin
  Result := Format(cVersionTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cTestResultsTexts: array[TAtlasLanguage, TAtlasTestResultsTextId] of string = (
    ('Projekt nicht gefunden: %s',
     'Build-Server jetzt abfragen',
     'Projekt öffnen',
     '%d fehlgeschlagen',
     'alle %d ok',
     'keine Tests gelaufen',
     'noch kein Lauf',
     'gestern',
     'gerade eben',
     'vor %d Min.',
     'vor %d Std.',
     'vor %d Tagen',
     '%d ok',
     '%d übersprungen',
     'erfolgreich',
     'Build fehlgeschlagen',
     'instabil',
     'abgebrochen',
     'nicht gebaut',
     'Ergebnis unbekannt',
     'Anmeldung abgelehnt (Zugang hinterlegen)',
     'Job nicht gefunden',
     'wird abgefragt …',
     'lokal grün, Server rot',
     'lokal rot, Server grün',
     'Noch kein Testlauf. „Tests ausführen“ in der Befehlspalette zeigt das Ergebnis hier.',
     'Fehlgeschlagene erneut ausführen',
     'Im Debugger',
     'Im Browser',
     'Server',
     'Letzter Lauf: %d ok, %d fehlgeschlagen, %d übersprungen %s',
     '%s-Job: %s',
     'Letzte Abfrage: %s',
     'Klick wählt das Projekt, Doppelklick öffnet es',
     'Doppelklick öffnet den Test',
     '… %d weitere',
     'Testergebnisse: Test nicht gefunden: %s',
     'Build-Server %s',
     'Benutzer:',
     'Benutzer (leer bei einem Zugriffstoken):',
     'API-Token (beide Felder leer = Zugang entfernen):',
     'keine Antwort in 5 s',
     'Antwort nicht lesbar',
     'Anbieter unbekannt',
     'noch nicht abgefragt',
     'nicht erreichbar',
     'Stand vom %s',
     'Langsamste Tests',
     'Zugang zum Build-Server hinterlegen …',
     'noch kein fertiger Lauf',
     'Abfragelimit erreicht'),
    ('Project not found: %s',
     'Query build server now',
     'Open project',
     '%d failed',
     'all %d passed',
     'no tests ran',
     'no run yet',
     'yesterday',
     'just now',
     '%d min ago',
     '%d h ago',
     '%d days ago',
     '%d passed',
     '%d skipped',
     'succeeded',
     'build failed',
     'unstable',
     'aborted',
     'not built',
     'result unknown',
     'sign-in refused (store access)',
     'job not found',
     'querying …',
     'green locally, red on the server',
     'red locally, green on the server',
     'No test run yet. “Run tests” in the command palette shows the result here.',
     'Re-run failed',
     'In debugger',
     'In browser',
     'Server',
     'Last run: %d passed, %d failed, %d skipped %s',
     '%s job: %s',
     'Last query: %s',
     'Click selects the project, double-click opens it',
     'Double-click opens the test',
     '… %d more',
     'Test results: test not found: %s',
     'Build server %s',
     'User:',
     'User (empty with an access token):',
     'API token (both fields empty = remove access):',
     'no answer within 5 s',
     'answer not readable',
     'unknown provider',
     'not queried yet',
     'not reachable',
     'as of %s',
     'Slowest tests',
     'Store build server access …',
     'no finished run yet',
     'request limit reached'));

{ TAtlasTestResultsStrings }

class function TAtlasTestResultsStrings.Text(AId: TAtlasTestResultsTextId): string;
begin
  Result := cTestResultsTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTestResultsStrings.Fmt(AId: TAtlasTestResultsTextId; const AArgs: array of const): string;
begin
  Result := Format(cTestResultsTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cGitHubTexts: array[TAtlasLanguage, TAtlasGitHubTextId] of string = (
    ('Abschluss:',
     'Erledigt',
     'Nicht geplant',
     'Duplikat von',
     'Offen lassen',
     'Original, z. B. #123',
     'Bitte das Original angeben (z. B. #123), nicht das Issue selbst.',
     'Das Original %s gibt es im Repository nicht.',
     'Duplikat von %s.',
     'Als Duplikat schließen',
     'Als nicht geplant schließen',
     'Zustand bei GitHub führen in:',
     'Projektfeld „Status“, sonst Label',
     'Label',
     'Projekt (GitHub):',
     'Issues ohne Projekt beim Beginnen in das Projekt aufnehmen',
     'Branch beim Beginnen auf GitHub anlegen und mit dem Issue verknüpfen',
     'mit dem Issue verknüpft (GitHub)',
     'Pull Request anlegen',
     'Von → nach:',
     'Standard-Branch',
     'Titel:',
     'Text:',
     'Labels und Meilenstein des Issues übernehmen',
     'Prüfer:',
     'als Entwurf',
     'Offener Pull Request: %s',
     'Pull Request',
     'Pushen und PR anlegen',
     'Schließt der Merge',
     'Beim Beenden einen Pull Request anlegen (vorab angehakt)',
     'Ziel-Branch des Pull Requests:',
     'Text des Pull Requests:',
     'Pull Request als Entwurf vorbelegen'),
    ('Close as:',
     'Completed',
     'Not planned',
     'Duplicate of',
     'Keep open',
     'Original, e.g. #123',
     'Enter the original (e.g. #123), not this issue itself.',
     'The original %s does not exist in the repository.',
     'Duplicate of %s.',
     'Close as duplicate',
     'Close as not planned',
     'Keep GitHub state in:',
     'Project field "Status", else label',
     'Label',
     'Project (GitHub):',
     'Add issues without a project to the project when starting',
     'Create the branch on GitHub when starting and link it to the issue',
     'linked to the issue (GitHub)',
     'Create pull request',
     'From → to:',
     'default branch',
     'Title:',
     'Text:',
     'Copy labels and milestone of the issue',
     'Reviewer:',
     'as draft',
     'Open pull request: %s',
     'Pull request',
     'Push and create PR',
     'Closed by the merge',
     'Create a pull request when finishing (checked in advance)',
     'Target branch of the pull request:',
     'Text of the pull request:',
     'Mark the pull request as draft in advance'));

{ TAtlasGitHubStrings }

class function TAtlasGitHubStrings.Text(AId: TAtlasGitHubTextId): string;
begin
  Result := cGitHubTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasGitHubStrings.Fmt(AId: TAtlasGitHubTextId; const AArgs: array of const): string;
begin
  Result := Format(cGitHubTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cMentionBarTexts: array[TAtlasLanguage, TAtlasMentionBarTextId] of string = (
    ('%d offenes Issue nennt diese Unit: %s',
     '%d offene Issues nennen diese Unit: %s',
     'Anzeigen',
     'Issues und ihre Stellen im Ergebnisfenster zeigen',
     'Für diese Unit ausblenden',
     'Leiste für diese Unit nicht mehr zeigen; der Befehl „Offene Issues zu dieser Unit“ blendet sie wieder ein'),
    ('%d open issue mentions this unit: %s',
     '%d open issues mention this unit: %s',
     'Show',
     'Show the issues and the places they mention in the results window',
     'Hide for this unit',
     'Do not show the bar for this unit any more; the command “Open issues for this unit” brings it back'));

{ TAtlasMentionBarStrings }

class function TAtlasMentionBarStrings.Text(AId: TAtlasMentionBarTextId): string;
begin
  Result := cMentionBarTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMentionBarStrings.BarText(ACount: Integer; const AList: string): string;
begin
  if ACount = 1 then
  begin
    Result := Format(Text(TAtlasMentionBarTextId.BarOne), [ACount, AList]);
  end
  else
  begin
    Result := Format(Text(TAtlasMentionBarTextId.BarMany), [ACount, AList]);
  end;
end;

const
  cFieldsBarTexts: array[TAtlasLanguage, TAtlasFieldsBarTextId] of string = (
    ('Werte werden geladen …',
     'Keine Treffer',
     'Keine Werte',
     'Leertaste (beim Suchen Strg+Leertaste): Häkchen · Enter: übernehmen · Esc: verwerfen',
     'Strg+Enter: übernehmen · Esc: verwerfen',
     'Wird gespeichert …'),
    ('Loading values …',
     'No matches',
     'No values',
     'Space (Ctrl+Space while searching): check mark · Enter: apply · Esc: discard',
     'Ctrl+Enter: apply · Esc: discard',
     'Saving …'));

{ TAtlasFieldsBarStrings }

class function TAtlasFieldsBarStrings.Text(AId: TAtlasFieldsBarTextId): string;
begin
  Result := cFieldsBarTexts[TAtlasStrings.Language, AId];
end;

const
  cIssueHistoryTexts: array[TAtlasLanguage, TAtlasIssueHistoryTextId] of string = (
    ('Verlauf',
     'Nur Felder',
     'Nur Änderungen an Feldern zeigen, etwa Zustand, Zuständig und Sprint',
     'Alles',
     'Auch Kommentare, Verknüpfungen, Anhänge, Titel und Beschreibung zeigen',
     'Verlauf wird geladen …',
     'Noch keine Änderungen.',
     'Ältere …',
     'Ältere Änderungen laden',
     'Wird geladen …'),
    ('History',
     'Fields only',
     'Show only changes to fields such as state, assignee and sprint',
     'Everything',
     'Also show comments, links, attachments, title and description',
     'Loading history…',
     'No changes yet.',
     'Older…',
     'Load older changes',
     'Loading…'));

{ TAtlasIssueHistoryStrings }

class function TAtlasIssueHistoryStrings.Text(AId: TAtlasIssueHistoryTextId): string;
begin
  Result := cIssueHistoryTexts[TAtlasStrings.Language, AId];
end;

const
  cIssueReactionTexts: array[TAtlasLanguage, TAtlasIssueReactionTextId] of string = (
    ('Reaktion hinzufügen',
     '▲ 1 Stimme',
     '▲ %d Stimmen',
     'Abstimmen',
     'Eigene Stimme zurücknehmen',
     'Für eigene Issues kann man nicht stimmen.',
     'Die eigene Stimme steht an einem Duplikat und lässt sich nur dort zurücknehmen.',
     'eigene'),
    ('Add reaction',
     '▲ 1 vote',
     '▲ %d votes',
     'Vote',
     'Withdraw your vote',
     'You cannot vote for your own issues.',
     'Your vote is on a duplicate and can only be withdrawn there.',
     'yours'));

{ TAtlasIssueReactionStrings }

class function TAtlasIssueReactionStrings.Text(AId: TAtlasIssueReactionTextId): string;
begin
  Result := cIssueReactionTexts[TAtlasStrings.Language, AId];
end;

end.
