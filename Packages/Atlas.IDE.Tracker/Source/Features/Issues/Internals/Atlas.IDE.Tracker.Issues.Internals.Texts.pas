/// <summary>Texte, die die Logik des Trackers selbst meldet, auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte, die die Logik des Trackers selbst meldet, auf Deutsch und Englisch (#1455), je Teilbereich eine Klasse (etwa
/// Board, Issue, Workflow, Versionen, Zeit, GitHub, Felder, Rechte). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Texte der Fenster stehen in
/// Atlas.IDE.Tracker.Issues.Hosting.Texts.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Texts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

{$SCOPEDENUMS ON}

type
  TAtlasBoardMessageId = (BoardOffline, BoardNoTracker, BoardNoBoard, BoardMoving, BoardMoved, BoardMoveFailed,
    BoardMoveLocked, BoardAssigned, BoardAssignFailed, BoardErrorScopes, BoardMoveNoTransition, BoardMoveNotAllowed,
    BoardMoveTransitions, BoardMoveStale);

  TAtlasBoardMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasBoardMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBoardMessageId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte der Ablauf-Karte; FlowReport* für die Karte als Text (TAtlasFlowReport).</summary>
  TAtlasFlowMessageId = (FlowOffline, FlowNoTracker, FlowReportTitle, FlowReportSummary, FlowReportTruncated,
    FlowReportEmpty, FlowReportStates, FlowReportStateHeader, FlowReportEnd, FlowReportTransitions,
    FlowReportTransitionHeader, FlowReportBack, FlowReportStuck, FlowReportStuckHeader, FlowReportNoStuck,
    FlowReportDays, FlowReportDaysBefore, FlowReportFetched, FlowCopied, FlowCopyFailed);

  TAtlasFlowMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasFlowMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasFlowMessageId; const AArgs: array of const): string; static;
    /// <summary>Statuszeile nach dem Kopieren: AStatus („Stand vom …“) bleibt vor der Meldung stehen.</summary>
    class function CopyStatus(const AStatus: string; ACopied: Boolean): string; static;
  end;

  TAtlasIssueMessageId = (IssuePreviewStale, IssuePreviewStaleOffline, IssueLinkWorking, IssueSubtaskCreated,
    IssueSubtaskNotLinked, IssueSubtaskFailed, IssueLinkAdded, IssueLinkFailed, IssuePreviewErrorToken,
    IssuePreviewErrorNetwork, IssuePreviewErrorTimeout, IssuePreviewErrorInvalid, IssuePreviewNoTracker,
    IssueFetchNotFound, IssueFetchConfig, IssueChecklistChanged, IssueChecklistDenied, IssueChecklistFailed,
    IssueChecklistAddPrompt, IssuePreviewAttachmentFailed, IssueSummaryConsent, IssueSummaryUnreadable,
    IssueChecklistAddTitle, IssueDevDiffEmpty, IssueDevDiffFailed, IssueDevDiffTitle, IssueDevNoProject,
    IssueDevSwitchAsk, IssueDevSwitchUnsaved, IssueDevSwitchFailed, IssueDevSwitched, IssueDevUnitMissing,
    PaletteIssuesGroup,
    PaletteIssuesRecent, PaletteIssuesSearching, PaletteIssuesNone, PaletteIssuesKeys, PaletteIssuesNoRecent,
    PaletteIssuesNoTracker, PaletteIssuesTimeout, PaletteIssuesCannotStart, IssueStartNoProject, IssuePreviewPrompt,
    IssuePreviewInvalidKey, IssueChecklistStatusHint, IssuePreviewCaption, IssueChecklistStatusLine,
    IssueChecklistProgress, IssuePreviewAttachHint, KnownErrorsAgain, KnownErrorsLocation, KnownErrorsStack,
    KnownErrorsBranch, KnownErrorsCommented, KnownErrorsCommentFailed,
    ChecklistTestNoneAtCursor, ChecklistTestGone, ChecklistTestNotStarted, ChecklistTestItem, ChecklistTestMore,
    ChecklistTestEndFailed, ChecklistTestEndWithout,
    IssueQueryNoTracker, IssueQueryNoConnection, IssueQueryNoRepository, IssueQueryGone, IssueQuerySavedGone,
    IssueQueryNoToken, IssueQueryTokenRejected, IssueQueryProjectUnknown, IssueQueryRejected,
    IssueQueryRejectedReason, IssueQueryUnreadable, IssueQueryServerError, IssueQueryRateLimited,
    IssueQueryUnreachable, IssueQueryTokenRefused, IssueQuerySavedUnreadable, IssueQueryMine, IssueTagNotSet,
    IssueTagNotRemoved, IssueTagForeign, IssueFieldChanged, IssueAcceptanceOpen, IssueAcceptanceOpenOne);

  TAtlasIssueMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasIssueMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasIssueMessageId; const AArgs: array of const): string; static;
    /// <summary>Grund, warum AKey nicht geladen werden konnte.</summary>
    class function FetchError(AError: TAtlasCiFetchError; const AKey: string): string; static;
  end;

  TAtlasWorkflowMessageId = (TrackerWriteNotConfigured, TrackerStartSynced, TrackerStartFailed, TrackerEndSent,
    TrackerCommentSent, TrackerStartNoTransition, TrackerStartNoTransitionNone, TrackerQuoted, TrackerEndPartial,
    TrackerWriteForbidden, TrackerWriteInvalid, TrackerWriteNetwork, TrackerWriteNotFound, TrackerWriteReason,
    TrackerWriteServer, TrackerWriteTimeout, TrackerWriteUnauthorized, TrackerWriteUnsupported, ProjectMissingOption,
    TrackerPartState, TrackerPartAssigned, TrackerPartHandedOver, TrackerPartComment, TrackerPartTransition,
    TrackerPartTransitionTo, TrackerPartTime, TrackerPartFields, TrackerPartSprint, StatusStateHint,
    StatusStateFailed, StatusMenuFailed, StatusMenuNone, StatusMenuComment, StatusMenuEnd, WelcomeIssuesLocalChanges,
    PaletteStateGroup, PaletteStateStatus, TrackerStartPartial,
    TrackerWriteGroupMissing, TrackerWriteCommentStands);

  TAtlasWorkflowMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasWorkflowMessageId): string; static;
    /// <summary>Die Oberfläche ist englisch (Zustände der Vorgaben auf Englisch).</summary>
    class function English: Boolean; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasWorkflowMessageId; const AArgs: array of const): string; static;
    /// <summary>Grund eines Fehlers beim Schreiben von AKey mit dem Text des Trackers; '' bei Erfolg. Steht der
    /// Kommentar schon (#2436), sagt das der Anfang.</summary>
    class function WriteError(const AKey: string; const AResult: TAtlasTrackerWriteResult): string; static;
    /// <summary>Wie WriteError, aber ohne den schon geschriebenen Kommentar zu nennen.</summary>
    class function WriteReason(const AKey: string; const AResult: TAtlasTrackerWriteResult): string; static;
    /// <summary>Was geschrieben wurde, z. B. „Zustand „Erledigt“, an anna übergeben, Kommentar“.</summary>
    class function SummaryText(const AChange: TAtlasTrackerWrite): string; overload; static;
    /// <summary>Wie oben; nach einem Übergang mit dem danach gelesenen Zustand ANewState („Übergang „Beginnen“
    /// → In Bearbeitung“), ANewState '' ohne.</summary>
    class function SummaryText(const AChange: TAtlasTrackerWrite; const ANewState: string): string; overload; static;
    /// <summary>Geschriebene Schritte für die Meldungsansicht („Zeit 1 h 25 min gebucht, Felder Ursache, Übergang
    /// „Zur Prüfung geben“, Kommentar“).</summary>
    class function EndSummary(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress): string;
      static;
    /// <summary>AChange ohne Zustand, wenn ihn das Projekt führte (#2134, AStatus.After): Den nennt die eigene Zeile
    /// zum Status im Projekt.</summary>
    class function WithoutProjectState(const AChange: TAtlasTrackerWrite;
      const AStatus: TAtlasTrackerProjectStatus): TAtlasTrackerWrite; static;
    /// <summary>Zeilen nach „Beginnen“ ohne Zustandsmaschine: was geschrieben wurde, dann der Status im Projekt
    /// (#2134) in eigenen Zeilen.</summary>
    class function StartLines(const AKey: string; const AChange: TAtlasTrackerWrite;
      const AResult: TAtlasTrackerWriteResult): TArray<string>; static;
    /// <summary>Zeile nach „Beginnen“ von AKey, wenn ein Recht fehlt (#2437, AReason nennt es); APartly: Der freie
    /// Teil wird trotzdem geschrieben.</summary>
    class function StartLockLine(const AKey, AReason: string; APartly: Boolean): string; static;
  end;

  TAtlasMyIssuesMessageId = (IssueNotifyComment, IssueNotifyComments, IssueNotifyAssignedMe,
    IssueNotifyAssignedOther, IssueNotifyState, IssueNotifyChanged, IssueNotifyMention,
    IssueNotifyMentionPlain, IssueNotifyStateOpen, IssueNotifyStateClosed,
    IssueNotifyMore, IssueNotifyErrorToken, IssueNotifyErrorNetwork, IssueNotifyErrorOther, IssueNotifyErrorText,
    IssueNotifyErrorQuery, IssueNotifyErrorUnreadable, IssueNotifyErrorStatus, IssueNotifyErrorReason,
    TrackerLoginNoTracker, WelcomeIssuesFilterOpen, WelcomeIssuesFilterDone, WelcomeIssuesFilterVersion,
    WelcomeIssuesFilterFirst, IssueReopenedNotice, IssueReopenedNoticePlain, WelcomeIssuesCreated,
    WelcomeIssuesSwitched, WelcomeIssuesRemembered,
    WelcomeIssuesRememberedPrefix, WelcomeIssuesStartFailed, WelcomeIssuesInvalidName, WelcomeIssuesStarting,
    WelcomeIssuesNotStarted, WelcomeIssuesStartLocked, WelcomeIssuesHookPrompt, WelcomeIssuesHookForeign,
    WelcomeIssuesHookFailed,
    WelcomeIssuesEndConfirm, WelcomeIssuesEnded, WelcomeIssuesEndGone, WelcomeIssuesContinueBranchGone, IssueNotifyOpen,
    IssueNotifyMoreText, IssueNotifySettings, WelcomeIssuesTitle, WelcomeIssuesTitleProject, WelcomeIssuesStatusTile,
    WelcomeIssuesStatusLine, WelcomeIssuesStatusHint, TrackerLoginSaved, TrackerLoginFailed, TrackerLoginInsecure,
    TrackerLoginTitle, TrackerLoginToken, TrackerLoginRemoved, WelcomeIssuesQueryDefault, IssuesProjectAll,
    IssuesProjectTogether, IssuesQueryTaken, IssuesQueryKnown,
    WelcomeIssuesFollowCreated, WelcomeIssuesFollowSwitched, WelcomeIssuesFollowCheckedOut, WelcomeIssuesFollowKept,
    WelcomeIssuesFollowOtherKind, WelcomeIssuesFollowChanges, WelcomeIssuesFollowNoWorkingCopy,
    WelcomeIssuesFollowFailed, WelcomeIssuesStarred, WelcomeIssuesUnstarred, IssueNotifyQuote, WelcomeIssuesRowGone);

  TAtlasMyIssuesMessages = class
  public const
    /// <summary>Vor dem Titel der Kachel, solange ein Issue neue Änderungen hat (#1271).</summary>
    cUnseenMark = '● ';
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMyIssuesMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMyIssuesMessageId; const AArgs: array of const): string; static;
    /// <summary>Titel der Kachel: „Meine Issues · Projekt“, ohne Projekt „Meine Issues“; mit Punkt davor, wenn
    /// AUnseen.</summary>
    class function TitleText(const AProjectName: string; AUnseen: Boolean): string; static;
    /// <summary>Kurztext „ATL-123 · 3 offen“ (Statusfeld); ohne aktuelles Issue „3 offen“ mit dem Anbieter.
    /// </summary>
    class function TileText(const AView: TAtlasIssuesView): string; static;
  end;

  /// <summary>Befehle, Rückfragen und Meldungen der Versionen: als veröffentlicht markieren, offene Issues
  /// verschieben.</summary>
  TAtlasVersionMessageId = (ReleaseCaption, CloseCaption, MoveCaption, MoveCaptionOne, MenuOpen, MenuBrowse,
    MenuCancelMove, ReleaseQuestion, ReleaseShared, CloseQuestion, ReleaseOpen, ReleaseOpenOne, ReleaseOpenOnly,
    ReleaseOpenOnlyOne, CloseOpenOnly, CloseOpenOnlyOne, OpenUnknown, Released, Closed, StillOpen, StillOpenOne,
    MoveDone, MoveDoneOne, MovePartly, MoveItemReason, MoveItemMore, MoveUnclear, MoveUnclearMany, MoveNotStarted,
    MoveProgress, MoveNoTarget, MoveNoMilestone, MoveNoIssues, LockedBulk, LockedBusy, CountsMissing, FilterCapped,
    MoveNoAnswer, CountsLate);

  /// <summary>Zugriff auf die Texte zu TAtlasVersionMessageId.</summary>
  TAtlasVersionMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasVersionMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVersionMessageId; const AArgs: array of const): string; static;
    /// <summary>Grund AError als Satz, wenn der Tracker Versionen, Issues oder einen Befehl nicht lesen ließ; '' bei
    /// None. Die Zeitgrenze ohne Zahl: Sie ist je Schritt eine andere.</summary>
    class function ReadError(AError: TAtlasCiFetchError): string; static;
  end;

  TAtlasTestResultsMessageId = (WelcomeTestsTitle, CiLoginNoServer, NotificationsBuildServerRed, CiLoginSaved,
    CiLoginRemoved, CiLoginFailed, CiLoginIncomplete, CiTokenTitle, WelcomeTestsFailed, WelcomeTestsAllPassed,
    WelcomeTestsBuildSuccess, WelcomeTestsBuildFailure, WelcomeTestsBuildUnstable, WelcomeTestsBuildAborted,
    WelcomeTestsBuildNotBuilt, WelcomeTestsBuildUnknown, WelcomeTestsBrowse);

  TAtlasTestResultsMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasTestResultsMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTestResultsMessageId; const AArgs: array of const): string; static;
    /// <summary>Ergebnis eines Builds für den Hinweis „rot geworden“: „2 fehlgeschlagen“, „alle 57 ok“,
    /// „instabil“ …</summary>
    class function BuildText(const ABuild: TAtlasCiBuild): string; static;
  end;

  TAtlasTimeMessageId = (TimeStatusPaused, TimeStatusHint, TimeMenuPause, TimeMenuResume, TimeMenuReset,
    TimeMenuCorrect, TimeMenuBook, TimeMenuOpen, TimeResetConfirm, TimeCorrectCaption, TimeCorrectPrompt,
    TimeCorrectInvalid, TimeBookComment, TimeBookDone, TimeBookLocked, TimeFileFailed);

  TAtlasTimeMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasTimeMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTimeMessageId; const AArgs: array of const): string; static;
  end;

  TAtlasGitHubMessageId = (ProjectStatus, ProjectStatusNew, ProjectStatusSame, ProjectAdded, ProjectSeveral,
    ProjectDenied, LinkCreated, LinkFound, LinkExists, LinkForeign, LinkDenied, LinkFailed, LinkFetchFailed,
    EndPullDirty, EndPullForeign, EndPullPushFailed, PullCreated, PullExisting, PullDecorateFailed,
    PullReviewersFailed, PullDraftYes, PullDraftNo, PartClosed, PartClosedNotPlanned, PartClosedDuplicate,
    PartDuplicateFallback, PartPull, LinkErrorUnauthorized, LinkErrorNoToken, LinkErrorNotFound, LinkErrorInvalid,
    LinkErrorTimeout, LinkErrorServer, LinkErrorUnknownProvider, LinkErrorNotQueried, LinkErrorUnreachable);

  TAtlasGitHubMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasGitHubMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasGitHubMessageId; const AArgs: array of const): string; static;
    /// <summary>Zeilen der Meldung zum Status im Projekt (#2134) für AKey; leer, wenn kein Projekt berührt wurde.
    /// </summary>
    class function ProjectLines(const AKey: string; const AStatus: TAtlasTrackerProjectStatus): TArray<string>;
      static;
    /// <summary>Zeile der Meldung zum verknüpften Branch (#2138) für AKey; '' bei None. ARepository: "owner/repo"
    /// (Foreign), AReason: Grund bei Failed bzw. wenn Abruf oder Auschecken scheiterten (AFetched False).
    /// </summary>
    class function LinkLine(const AKey, ARepository, AReason: string; const ALink: TAtlasTrackerBranchLink;
      AFetched: Boolean): string; static;
    /// <summary>Zeilen der Meldung zum Pull Request beim Beenden (#2136) für AKey; leer, wenn keiner steht.
    /// </summary>
    class function PullLines(const AKey: string; const APull: TAtlasTrackerPullResult): TArray<string>;
      static;
    /// <summary>Grund, warum kein Pull Request angelegt wurde (Dirty, Foreign, PushFailed); '' sonst. AHead:
    /// Branch, ARepository: "owner/repo".</summary>
    class function PullProblem(const APull: TAtlasTrackerPullResult; const AHead, ARepository: string): string;
      static;
    /// <summary>Grund, warum der verknüpfte Branch (#2138) nicht angelegt wurde, zum Fehler AError.</summary>
    class function LinkError(AError: TAtlasCiFetchError): string; static;
  end;

  TAtlasAttachMessageId = (AttachCommentFailed, AttachFailed, AttachDoneComment, AttachDone, AttachCommented,
    AttachPasteHint, AttachBusy, AttachSending, AttachStatusLine);

  TAtlasAttachMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAttachMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAttachMessageId; const AArgs: array of const): string; static;
  end;

  TAtlasReviewMessageId = (BuildWaiting, BuildRunning, BuildDone, BuildFailed, BuildNotStarted, BuildSkipped,
    TestsWaiting, TestsRunning, TestsDone, TestsFailed, TestsSkipped, Done, BackDone, BackFailed, Busy, NoVcs);

  /// <summary>Meldungen von „Prüfen“ (#2126): Schritte Build und Tests, Ergebnis und Rückweg.</summary>
  TAtlasReviewMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasReviewMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasReviewMessageId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte der Liste „Offene Issues zu dieser Unit“ (#2139): Titel je Stand, Gründe, Stellen.</summary>
  TAtlasMentionMessageId = (Found, None, Waiting, Failed, StaleReason, PlaceUnit, PlaceLine, PlaceLines, PlaceAt,
    NoTracker, NoUnit, Elsewhere);

  /// <summary>Zugriff auf die Texte zu TAtlasMentionMessageId.</summary>
  TAtlasMentionMessages = class
  public
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMentionMessageId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte zu Stimmen und Reaktionen (#2457): Personen im Tooltip (OnePerson bis AndMore), warum der Klick
  /// ruht (Loading bis NoToken), abgelehnte Änderung (VoteFailed, ReactFailed).</summary>
  TAtlasReactionMessageId = (OnePerson, People, AndLast, AndMore, Loading, NotLoaded, NoToken, VoteFailed,
    ReactFailed);

  /// <summary>Zugriff auf die Texte zu TAtlasReactionMessageId.</summary>
  TAtlasReactionMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasReactionMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasReactionMessageId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte des Reiters „Verlauf“ (#2451): Bezeichnung je Änderung, Gründe des Schließens, Hinweise zum
  /// Laden (Cancelled bis NoFields).</summary>
  TAtlasIssueHistoryMessageId = (Field, Labels, Assignee, Milestone, Closed, Reopened, Link, MentionedIn, Attachment,
    Sprint, Title, DescriptionChanged, Comment, CommentDeleted, ReasonCompleted, ReasonNotPlanned, ReasonDuplicate,
    Cancelled, Truncated, NoFields);

  /// <summary>Zugriff auf die Texte zu TAtlasIssueHistoryMessageId.</summary>
  TAtlasIssueHistoryMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasIssueHistoryMessageId): string; static;
  end;

  TAtlasNewIssueMessageId = (Created, Dropped, DroppedMilestone, DroppedType, DroppedProjects, NoToken, NotConfigured,
    Rejected, ProjectUnknown, Invalid, Unreadable, ServerError, Unreachable, LabelLocation, LabelLine, LabelMethod,
    LabelBranch, LabelCommit, LabelFindings, FindingsTitle, Open, NoEditor, TodoChanged, InsertComment);

  /// <summary>Meldungen von „Issue anlegen …“ (#1268): Ergebnis, Beschriftungen der Beschreibung, Kennung im
  /// Code.</summary>
  TAtlasNewIssueMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasNewIssueMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasNewIssueMessageId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte der Feldleiste (#2434): Namen der Felder ohne Namen beim Tracker (Boards bis Milestone), Auswahl
  /// (EmptyValue bis KindLocked), Schreibweise im Eingabefeld (Hint*), Gründe einer Ablehnung (Error*), Stand beim
  /// Laden (Loading bis FieldGone), Rückfragen vor dem Schreiben (AskProject, CommentTitle), Stand beim Schreiben
  /// (Saving bis PartlyTaken) und Lücken beim Lesen (NotRead, BoardsCut).</summary>
  TAtlasIssueFieldMessageId = (Boards, Project, Assignees, Labels, Milestone, EmptyValue, Me, Transitions,
    WithComment, SearchValue, SearchPerson, NoValues, NoTransitions, KindLocked, HintWhole, HintDecimal, HintDate,
    HintDateTime, HintPeriod, ErrorEmpty, ErrorWhole, ErrorDecimal, ErrorDate, ErrorDateTime, ErrorPeriod, Loading,
    NotLoaded, NoToken, ReadFailed, ChoicesFailed, NoPerson, FieldGone, AskProject, CommentTitle, Saving, NotSent,
    CommentKept, CommentWritten, PartlyTaken, NotRead, BoardsCut);

  /// <summary>Zugriff auf die Texte zu TAtlasIssueFieldMessageId.</summary>
  TAtlasIssueFieldMessages = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasIssueFieldMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasIssueFieldMessageId; const AArgs: array of const): string; static;
  end;

  /// <summary>Tooltips für Bedienelemente, zu denen im Tracker das Recht fehlt (#2437).</summary>
  TAtlasRightMessages = class
  public
    /// <summary>„Kein Recht ‚Issue bearbeiten‘ in ATL“: ARight fehlt in AProject. AGitHub nennt statt des Rechts die
    /// nötige Rolle; AOwnOnly sagt dazu, dass es an eigenen Issues gilt.</summary>
    class function Missing(ARight: TAtlasTrackerRight; const AProject: string; AGitHub, AOwnOnly: Boolean): string;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.Localization.Strings,
  Atlas.Text.Durations,
  System.Math;

const
  cBoardMessages: array[TAtlasLanguage, TAtlasBoardMessageId] of string = (
    ('Stand vom %s · %s · Ziehen ist gesperrt',
     'Für dieses Projekt ist kein Issue-Tracker eingerichtet.',
     'Kein Board gefunden (YouTrack: Agile Board mit diesem Projekt).',
     '%s wird verschoben …',
     '%s → %s',
     '%s nicht verschoben: %s',
     'Ohne Verbindung zum Tracker lassen sich Karten nicht verschieben.',
     '%s ist dir zugewiesen.',
     '%s nicht zugewiesen: %s',
     'Der Token darf Projekte nicht lesen bzw. ändern (GitHub: Berechtigung „project“).',
     '%s bleibt in „%s“: Der Workflow von YouTrack erlaubt von hier aus keinen Wechsel.',
     '%s nicht nach „%s“ verschoben: Der Workflow von YouTrack erlaubt von „%s“ aus nur: %s.',
     '%s Von „%s“ aus erlaubt der Workflow von YouTrack: %s.',
     '%s nicht verschoben: Das Board wurde inzwischen neu geladen.'),
    ('As of %s · %s · moving is disabled',
     'No issue tracker is set up for this project.',
     'No board found (YouTrack: agile board with this project).',
     'Moving %s…',
     '%s → %s',
     '%s not moved: %s',
     'Cards cannot be moved without a connection to the tracker.',
     '%s is assigned to you.',
     '%s not assigned: %s',
     'The token may not read or change projects (GitHub: scope “project”).',
     '%s stays in “%s”: the YouTrack workflow allows no transition from here.',
     '%s not moved to “%s”: from “%s” the YouTrack workflow only allows: %s.',
     '%s From “%s” the YouTrack workflow allows: %s.',
     '%s not moved: the board was reloaded in the meantime.'));

{ TAtlasBoardMessages }

class function TAtlasBoardMessages.Text(AId: TAtlasBoardMessageId): string;
begin
  Result := cBoardMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasBoardMessages.Fmt(AId: TAtlasBoardMessageId; const AArgs: array of const): string;
begin
  Result := Format(cBoardMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cFlowMessages: array[TAtlasLanguage, TAtlasFlowMessageId] of string = (
    ('Stand vom %s · %s',
     'Die Ablauf-Karte gibt es für YouTrack mit eingetragenem Projektkürzel.',
     'Atlas-Ablauf · %s',
     '%s · %d Tage · %d Issues · %d Wechsel',
     ' · unvollständig (Grenze erreicht)',
     'Keine Zustände im Zeitraum.',
     'Zustände',
     '| Zustand | ⌀ Tage | offen | ich | lange |',
     ' (Ende)',
     'Übergänge',
     '| von | nach | Anzahl | Rückweg |',
     'ja',
     'Liegt lange (ab %d Tagen)',
     '| Kennung | Titel | Zustand | seit | Zuständig |',
     'nichts',
     '%d Tagen',
     'über %d Tagen',
     ' · Stand vom %s',
     'In die Zwischenablage kopiert.',
     'Nicht kopiert: Die Zwischenablage ist gerade belegt.'),
    ('As of %s · %s',
     'The flow map needs YouTrack with a project key.',
     'Atlas Flow · %s',
     '%s · %d days · %d issues · %d changes',
     ' · incomplete (limit reached)',
     'No states in this period.',
     'States',
     '| State | ⌀ days | open | mine | stuck |',
     ' (end)',
     'Transitions',
     '| From | To | Count | Back |',
     'yes',
     'Stuck (%d days or more)',
     '| Key | Title | State | Since | Assignee |',
     'none',
     '%d days',
     'over %d days',
     ' · as of %s',
     'Copied to the clipboard.',
     'Not copied: the clipboard is in use.'));

{ TAtlasFlowMessages }

class function TAtlasFlowMessages.Text(AId: TAtlasFlowMessageId): string;
begin
  Result := cFlowMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasFlowMessages.Fmt(AId: TAtlasFlowMessageId; const AArgs: array of const): string;
begin
  Result := Format(cFlowMessages[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasFlowMessages.CopyStatus(const AStatus: string; ACopied: Boolean): string;
begin
  Result := Text(TAtlasFlowMessageId.FlowCopyFailed);
  if ACopied then
  begin
    Result := Text(TAtlasFlowMessageId.FlowCopied);
  end;
  if AStatus <> '' then
  begin
    Result := AStatus + ' · ' + Result;
  end;
end;

const
  cIssueMessages: array[TAtlasLanguage, TAtlasIssueMessageId] of string = (
    ('Stand vom %s',
     'Stand vom %s · %s',
     'Wird an den Tracker gesendet …',
     'Unteraufgabe %s angelegt.',
     '%s angelegt, aber nicht als Unteraufgabe verknüpft: %s',
     'Unteraufgabe nicht angelegt: %s',
     '%s mit %s verknüpft.',
     'Nicht verknüpft: %s',
     'Kein Zugang zum Tracker oder Token abgelehnt.',
     'Tracker nicht erreichbar.',
     'Keine Antwort innerhalb von 10 s.',
     'Unerwartete Antwort des Trackers.',
     'Für das aktive Projekt ist kein Issue-Tracker eingetragen (.atlas, Abschnitt tracker).',
     'Issue %s nicht gefunden.',
     'Kein Issue-Tracker eingetragen.',
     'Beschreibung wurde geändert, bitte erneut.',
     'Keine Schreibrechte für dieses Issue; die Checkliste ist nur lesbar.',
     'Checkliste nicht gespeichert: %s',
     'Neuer Punkt der Checkliste:',
     'Anhang %s konnte nicht geladen werden.',
     'Titel, Beschreibung, Kommentare und verknüpfte Issues gehen an den KI-Anbieter (%s).%s' +
       'Für diese Tracker-Verbindung fortfahren und nicht mehr fragen?',
     'Die Antwort des KI-Anbieters ließ sich nicht lesen.',
     'Punkt hinzufügen …',
     'Der Commit ändert keinen Text in der Arbeitskopie.',
     'Der Diff zu %s konnte nicht gelesen werden (%s).',
     'Commit %s: %s',
     'Kein Projekt geöffnet: Branches und Commits kommen aus der Arbeitskopie des Projekts.',
     'Die Arbeitskopie hat %d lokale Änderungen. Trotzdem zu %s wechseln?',
     'Nicht umgeschaltet, denn im Editor gibt es ungespeicherte Dateien. Bitte zuerst speichern.',
     'Wechsel zu %s ist gescheitert (%s).',
     'Gewechselt zu %s.',
     '%s gibt es in der Arbeitskopie nicht.',
     'Issues',
     'Zuletzt geöffnete Issues',
     'Suche im Tracker …',
     'Keine Issues gefunden.',
     'Enter Vorschau · Strg+Enter beginnen · Umschalt+Enter Browser · Strg+C Kennung kopieren',
     'Noch keine Issues geöffnet. Suchtext oder Nummer hinter „#“ eingeben.',
     'Kein Issue-Tracker für dieses Projekt eingetragen (Abschnitt tracker der .atlas).',
     'Keine Antwort innerhalb von 5 s.',
     '%s kann hier nicht begonnen werden: Es ist kein Projekt offen, „Meine Issues“ ist aus oder ein anderes '
       + 'Issue wird gerade begonnen.',
     '%s kann hier nicht begonnen werden: Kein offenes Projekt gehört zu diesem Tracker.',
     'Kennung oder Adresse des Issues (z. B. %s):',
     '„%s“ ist keine gültige Kennung.',
     'Klick zeigt die Checkliste in „Atlas-Issue“',
     'Atlas-Issue',
     '%s · %s',
     'Checkliste: %d von %d erledigt',
     'Bildschirmfoto, Formular, Log oder Debug-Notiz an das aktuelle Issue anhängen',
     'Wieder aufgetreten beim Debuggen',
     'Ort',
     'Aufrufstapel (eigener Code)',
     'Branch',
     '%s: Exception als Kommentar angehängt',
     '%s: Kommentar nicht geschrieben',
     'Die Schreibmarke steht in keiner Testmethode.',
     'Test %s ist in keinem offenen Testprojekt.',
     'Der Test lässt sich gerade nicht ausführen.',
     '„%s“',
     '%s und %d weitere',
     'Punkte mit rotem Test: %s',
     'Punkte ohne Test: %s',
     'für das aktuelle Projekt ist kein Issue-Tracker eingerichtet.',
     'die Verbindung „%s“ ist nicht eingerichtet.',
     'die Abfrage „%s“ braucht ein Tracker-Projekt; GitHub sucht in einem Repository.',
     'die Abfrage „%s“ gibt es nicht mehr.',
     'die gespeicherte Suche „%s“ gibt es nicht mehr.',
     'für den Tracker ist kein Token gespeichert.',
     'der Tracker lehnt das Token ab (HTTP %d).',
     'der Tracker kennt das Projekt nicht (HTTP %d).',
     'der Tracker lehnt die Abfrage ab (HTTP %d).',
     'der Tracker lehnt die Abfrage ab (HTTP %d): %s',
     'die Antwort des Trackers ist keine Liste von Issues (HTTP %d).',
     'der Tracker meldet einen Fehler (HTTP %d).',
     'das Abfragelimit des Trackers ist erreicht, in einigen Minuten noch einmal versuchen (HTTP %d).',
     'der Tracker ist nicht erreichbar (kein Netz oder keine Antwort innerhalb von %d s).',
     'der Tracker lehnt das Token ab.',
     'der Tracker nennt seine gespeicherten Suchen nicht.',
     'meine',
     'Tag „%s“ nicht gesetzt: %s',
     'Tag „%s“ nicht entfernt: %s',
     '„Meine Issues“ zeigt diesen Tracker nicht.',
     '„%s“ wurde geändert, bitte erneut.',
     '%d von %d Akzeptanzkriterien sind noch offen.',
     '1 von %d Akzeptanzkriterien ist noch offen.'),
    ('As of %s',
     'As of %s · %s',
     'Sending to the tracker…',
     'Subtask %s created.',
     '%s created but not linked as a subtask: %s',
     'Subtask not created: %s',
     '%s linked with %s.',
     'Not linked: %s',
     'No access to the tracker or token rejected.',
     'Tracker unreachable.',
     'No answer within 10 s.',
     'Unexpected answer from the tracker.',
     'No issue tracker is set for the active project (.atlas, section tracker).',
     'Issue %s not found.',
     'No issue tracker set.',
     'The description has changed, please try again.',
     'No write permission for this issue; the checklist is read-only.',
     'Checklist not saved: %s',
     'New checklist item:',
     'Attachment %s could not be loaded.',
     'Title, description, comments and linked issues go to the AI provider (%s).%s' +
       'Continue for this tracker connection and do not ask again?',
     'The AI provider''s answer could not be read.',
     'Add item…',
     'The commit changes no text in the working copy.',
     'The diff for %s could not be read (%s).',
     'Commit %s: %s',
     'No project open: branches and commits come from the project’s working copy.',
     'The working copy has %d local changes. Switch to %s anyway?',
     'Not switched because there are unsaved files in the editor. Please save first.',
     'Switching to %s failed (%s).',
     'Switched to %s.',
     '%s does not exist in the working copy.',
     'Issues',
     'Recently opened issues',
     'Searching the tracker …',
     'No issues found.',
     'Enter preview · Ctrl+Enter start · Shift+Enter browser · Ctrl+C copy key',
     'No issues opened yet. Type search text or a number after “#”.',
     'No issue tracker set for this project (section tracker of .atlas).',
     'No answer within 5 s.',
     '%s cannot be started here: no project is open, “My issues” is off or another issue is being started.',
     '%s cannot be started here: no open project belongs to this tracker.',
     'Issue key or address (e.g. %s):',
     '"%s" is not a valid key.',
     'Click shows the checklist in “Atlas issue”',
     'Atlas issue',
     '%s · %s',
     'Checklist: %d of %d done',
     'Attach a screenshot, form, log or debug note to the current issue',
     'Occurred again while debugging',
     'Location',
     'Call stack (own code)',
     'Branch',
     '%s: exception attached as a comment',
     '%s: comment not written',
     'The caret is not inside a test method.',
     'Test %s is not in any open test project.',
     'The test cannot be run right now.',
     '“%s”',
     '%s and %d more',
     'Items with a failed test: %s',
     'Items without a test: %s',
     'no issue tracker is set up for the current project.',
     'the connection “%s” is not set up.',
     'the query “%s” needs a tracker project; GitHub searches in one repository.',
     'the query “%s” does not exist any more.',
     'the saved search “%s” does not exist any more.',
     'no token is stored for the tracker.',
     'the tracker rejects the token (HTTP %d).',
     'the tracker does not know the project (HTTP %d).',
     'the tracker rejects the query (HTTP %d).',
     'the tracker rejects the query (HTTP %d): %s',
     'the tracker''s answer is not a list of issues (HTTP %d).',
     'the tracker reports an error (HTTP %d).',
     'the rate limit of the tracker is reached; try again in a few minutes (HTTP %d).',
     'the tracker cannot be reached (no network or no answer within %d s).',
     'the tracker rejects the token.',
     'the tracker does not list its saved searches.',
     'mine',
     'Tag “%s” not set: %s',
     'Tag “%s” not removed: %s',
     '“My issues” does not show this tracker.',
     '“%s” has changed, please try again.',
     '%d of %d acceptance criteria are still open.',
     '1 of %d acceptance criteria is still open.'));

{ TAtlasIssueMessages }

class function TAtlasIssueMessages.Text(AId: TAtlasIssueMessageId): string;
begin
  Result := cIssueMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasIssueMessages.Fmt(AId: TAtlasIssueMessageId; const AArgs: array of const): string;
begin
  Result := Format(cIssueMessages[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasIssueMessages.FetchError(AError: TAtlasCiFetchError; const AKey: string): string;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := Text(TAtlasIssueMessageId.IssuePreviewErrorToken);
    TAtlasCiFetchError.NotFound:
      Result := Fmt(TAtlasIssueMessageId.IssueFetchNotFound, [AKey]);
    TAtlasCiFetchError.Timeout:
      Result := Text(TAtlasIssueMessageId.IssuePreviewErrorTimeout);
    TAtlasCiFetchError.NotConfigured, TAtlasCiFetchError.UnknownProvider:
      Result := Text(TAtlasIssueMessageId.IssueFetchConfig);
    TAtlasCiFetchError.Invalid, TAtlasCiFetchError.Server:
      Result := Text(TAtlasIssueMessageId.IssuePreviewErrorInvalid);
  else
    Result := Text(TAtlasIssueMessageId.IssuePreviewErrorNetwork);
  end;
end;

const
  cWorkflowMessages: array[TAtlasLanguage, TAtlasWorkflowMessageId] of string = (
    ('Kein Tracker oder kein Token für dieses Projekt.',
     'Atlas: %s im Tracker nachgeführt (%s).',
     'Atlas: %s im Tracker nicht nachgeführt, der Branch bleibt. %s',
     'Atlas: %s beendet (%s).',
     'Kommentar zu %s gesendet.',
     'Atlas: %s bleibt „%s“: Ab hier erlaubt sind %s.',
     'Atlas: %s bleibt „%s“: Ab hier ist kein Übergang erlaubt.',
     '„%s“',
     'Atlas: %s nur teilweise beendet (%s); der Rest ist nicht geschrieben.',
     'Keine Schreibrechte für %s (%d).',
     'Der Tracker lehnt die Änderung an %s ab (%d).',
     'Tracker nicht erreichbar.',
     '%s nicht gefunden (%d).',
     '%s Antwort des Trackers: %s',
     'Fehler beim Tracker für %s (%d).',
     'Der Tracker antwortet nicht (Zeitlimit).',
     'Zugang für %s abgelehnt (%d): Token prüfen.',
     'Dieser Tracker kann aus Atlas nicht schreiben.',
     '%s: Das Statusfeld im Projekt „%s“ hat keine Option „%s“; nichts geändert.',
     'Zustand „%s“',
     'mir zugewiesen',
     'an %s übergeben',
     'Kommentar',
     'Übergang „%s“',
     'Übergang „%s“ → %s',
     'Zeit %s gebucht',
     'Felder %s',
     'in Sprint „%s“',
     'Zustand von %s: %s. Klick: Übergänge, Kommentar, Beenden',
     'Atlas: %s nicht geändert. %s',
     'Übergänge nicht lesbar',
     'Kein Übergang erlaubt',
     'Mit Kommentar …',
     'Beenden …',
     'Das Projekt hat %d lokale Änderung(en). Trotzdem Branch %s anlegen bzw. auschecken?%sGit nimmt die Änderungen mit, solange sie nicht mit dem Branch kollidieren; sonst bricht der Wechsel ohne Änderung ab.',
     'Aktuelles Issue',
     'Enter führt den Übergang aus',
     'Atlas: %s im Tracker nur teilweise nachgeführt. %s',
     'Die Gruppe „%s“ gibt es im Tracker nicht, oder du darfst sie nicht sehen. Nichts geschrieben.',
     'Der Kommentar steht schon, der Rest nicht. %s'),
    ('No tracker or no token for this project.',
     'Atlas: %s updated in the tracker (%s).',
     'Atlas: %s not updated in the tracker, the branch stays. %s',
     'Atlas: %s ended (%s).',
     'Comment on %s sent.',
     'Atlas: %s stays “%s”: allowed from here are %s.',
     'Atlas: %s stays “%s”: no transition is allowed from here.',
     '“%s”',
     'Atlas: %s only partly finished (%s); the rest was not written.',
     'No write permission for %s (%d).',
     'The tracker rejects the change to %s (%d).',
     'Tracker not reachable.',
     '%s not found (%d).',
     '%s Tracker answer: %s',
     'Tracker error for %s (%d).',
     'The tracker does not answer (timeout).',
     'Access for %s denied (%d): check the token.',
     'Atlas cannot write to this tracker.',
     '%s: The status field in project "%s" has no option "%s"; nothing changed.',
     'state “%s”',
     'assigned to me',
     'handed over to %s',
     'comment',
     'transition “%s”',
     'transition “%s” → %s',
     '%s booked',
     'fields %s',
     'added to sprint "%s"',
     'State of %s: %s. Click: transitions, comment, finish',
     'Atlas: %s not changed. %s',
     'Could not read the transitions',
     'No transition allowed',
     'With comment …',
     'End …',
     'The project has %d local change(s). Create or check out branch %s anyway?%sGit carries the changes over as long as they do not collide with the branch; otherwise the switch stops without changes.',
     'Current issue',
     'Enter runs the transition',
     'Atlas: %s only partly updated in the tracker. %s',
     'The group “%s” does not exist in the tracker, or you may not see it. Nothing was written.',
     'The comment is saved, the rest is not. %s'));

{ TAtlasWorkflowMessages }

class function TAtlasWorkflowMessages.English: Boolean;
begin
  Result := TAtlasStrings.Language = TAtlasLanguage.English;
end;

class function TAtlasWorkflowMessages.Text(AId: TAtlasWorkflowMessageId): string;
begin
  Result := cWorkflowMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasWorkflowMessages.Fmt(AId: TAtlasWorkflowMessageId; const AArgs: array of const): string;
begin
  Result := Format(cWorkflowMessages[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasWorkflowMessages.WriteError(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
begin
  Result := WriteReason(AKey, AResult);
  if AResult.CommentWritten then
  begin
    Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteCommentStands, [Result]);
  end;
end;

class function TAtlasWorkflowMessages.WriteReason(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
begin
  // Zustand ohne Option im Statusfeld des Projekts (#2134): der Grund statt „ungültige Antwort“.
  if AResult.Project.MissingOption <> '' then
  begin
    Exit(Fmt(TAtlasWorkflowMessageId.ProjectMissingOption, [AKey, AResult.Project.Project,
      AResult.Project.MissingOption]));
  end;
  if AResult.MissingGroup <> '' then
  begin
    Exit(Fmt(TAtlasWorkflowMessageId.TrackerWriteGroupMissing, [AResult.MissingGroup]));
  end;
  case AResult.Error of
    TAtlasCiFetchError.None:
      Exit('');
    TAtlasCiFetchError.Unauthorized:
      if AResult.Status = TAtlasHttpStatus.cForbidden then
      begin
        Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteForbidden, [AKey, AResult.Status]);
      end
      else
      begin
        Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteUnauthorized, [AKey, AResult.Status]);
      end;
    TAtlasCiFetchError.NotFound:
      Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteNotFound, [AKey, AResult.Status]);
    TAtlasCiFetchError.Invalid:
      Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteInvalid, [AKey, AResult.Status]);
    TAtlasCiFetchError.Server:
      Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteServer, [AKey, AResult.Status]);
    TAtlasCiFetchError.Timeout:
      Result := Text(TAtlasWorkflowMessageId.TrackerWriteTimeout);
    TAtlasCiFetchError.NotConfigured:
      Result := Text(TAtlasWorkflowMessageId.TrackerWriteNotConfigured);
    TAtlasCiFetchError.UnknownProvider:
      Result := Text(TAtlasWorkflowMessageId.TrackerWriteUnsupported);
  else
    Result := Text(TAtlasWorkflowMessageId.TrackerWriteNetwork);
  end;
  if AResult.Message <> '' then
  begin
    Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteReason, [Result, AResult.Message]);
  end;
end;

const
  cMyIssuesMessages: array[TAtlasLanguage, TAtlasMyIssuesMessageId] of string = (
    ('neuer Kommentar von %s',
     '%d neue Kommentare (%s)',
     'dir zugewiesen',
     'zugewiesen an %s',
     'Zustand → %s',
     'geändert',
     '%s hat dich erwähnt',
     'du wurdest erwähnt',
     'offen',
     'geschlossen',
     '%d weitere Issues geändert',
     'Issue-Meldungen: Token für %s abgelehnt',
     'Issue-Meldungen: %s nicht erreichbar',
     'Issue-Meldungen: unerwartete Antwort von %s',
     'Atlas fragt jetzt seltener (bis alle 60 Minuten) und meldet diesen Fehler erst nach der nächsten '
       + 'erfolgreichen Abfrage wieder.',
     'Issue-Meldungen: %s lehnt die Abfrage ab (HTTP %d)',
     'Issue-Meldungen: Antwort von %s nicht lesbar (kein JSON)',
     'Issue-Meldungen: unerwartete Antwort von %s (HTTP %d)',
     'Meldung des Trackers: %s',
     'Issue-Tracker: Das aktive Projekt nennt in seiner .atlas keinen Tracker (Abschnitt „tracker“).',
     '„%s“, meine offen',
     '„%s“, meine erledigt',
     '„%s“, offen',
     '„%s“, erste %d offene',
     '%s ist wieder offen: „%s“ (%s)',
     '%s ist wieder offen · Zustand → %s',
     'Branch %s von %s angelegt, Projekt wird geöffnet.',
     'Branch %s ausgecheckt, Projekt wird geöffnet.',
     '%s ist das aktuelle Issue.',
     '%s ist das aktuelle Issue; Commit-Nachrichten beginnen mit „%s“.',
     'Branch %s nicht angelegt (%s).',
     'Aus dem Branch-Muster entsteht für %s kein gültiger Branch-Name.',
     '%s wird begonnen …',
     '%s nicht begonnen: Die Versionsverwaltung ist noch nicht bereit.',
     '%s nicht begonnen: %s.',
     'Commit-Nachrichten automatisch mit der Kennung des aktuellen Issues beginnen?%sAtlas legt dazu in diesem Projekt den Git-Hook prepare-commit-msg an. Er gilt auch für Commits außerhalb der IDE, solange in Atlas ein Issue aktuell ist; ohne aktuelles Issue tut er nichts.',
     'Meine Issues: Das Projekt hat schon einen eigenen Hook prepare-commit-msg; Atlas ändert ihn nicht. Das Präfix kommt dann nur über den Commit-Dialog der IDE.',
     'Meine Issues: Der Git-Hook prepare-commit-msg ließ sich nicht anlegen.',
     'Aktuelles Issue %s beenden? Commit-Nachrichten bekommen danach kein Präfix mehr.',
     '%s beendet.',
     '%s ist nicht mehr das aktuelle Issue und bleibt, wie es ist.',
     'Der Branch %s ist nicht mehr da (gemergt oder gelöscht). Neu von der Basis anlegen?',
     'Öffnen',
     'Sie tragen in „Meine Issues“ einen Punkt, bis sie geöffnet wurden.',
     'Tracker-Einstellungen …',
     'Meine Issues',
     'Meine Issues · %s',
     '%s · %s offen',
     'Issue: %s',
     'Klick beendet das aktuelle Issue',
     'Issue-Tracker: Zugang im Anmeldespeicher von Windows gespeichert.',
     'Issue-Tracker: Der Anmeldespeicher von Windows hat den Zugang nicht übernommen.',
     'Issue-Tracker: Die Adresse nutzt kein https; Atlas sendet das Token nur über https.',
     'Issue-Tracker %s (%s)',
     'Token (leer = Zugang entfernen):',
     'Issue-Tracker: Zugang aus dem Anmeldespeicher von Windows entfernt.',
     'Mir zugewiesen',
     'Alle Tracker-Projekte',
     'Alle zusammen',
     '„%s“ steht jetzt in deinen Abfragen.',
     '„%s“ mit demselben Suchtext gibt es schon in deinen Abfragen.',
     'Weitere Arbeitskopie %s: Branch %s angelegt.',
     'Weitere Arbeitskopie %s: auf Branch %s umgeschaltet.',
     'Weitere Arbeitskopie %s: Branch %s nach %s ausgecheckt.',
     'Weitere Arbeitskopie %s: Branch %s gibt es schon, nichts geändert.',
     'Weitere Arbeitskopie %s: andere Versionsverwaltung als die Haupt-Arbeitskopie, nicht mitverzweigt.',
     'Weitere Arbeitskopie %s: lokale Änderungen, nicht umgeschaltet.',
     'Weitere Arbeitskopie %s: keine Arbeitskopie gefunden.',
     'Weitere Arbeitskopie %s: Branch %s nicht angelegt (%s).',
     '%s wird jetzt beobachtet.',
     '%s wird nicht mehr beobachtet.',
     '„%s“',
     'Meine Issues: Die Liste ist inzwischen neu, %s ist darin nicht eindeutig zu finden. Bitte in der neuen Liste '
       + 'wählen.'),
    ('new comment from %s',
     '%d new comments (%s)',
     'assigned to you',
     'assigned to %s',
     'state → %s',
     'changed',
     '%s mentioned you',
     'you were mentioned',
     'open',
     'closed',
     '%d more issues changed',
     'Issue notifications: token for %s rejected',
     'Issue notifications: %s not reachable',
     'Issue notifications: unexpected answer from %s',
     'Atlas now asks less often (up to every 60 minutes) and reports this error again only after the next '
       + 'successful query.',
     'Issue notifications: %s rejected the query (HTTP %d)',
     'Issue notifications: answer from %s not readable (no JSON)',
     'Issue notifications: unexpected answer from %s (HTTP %d)',
     'Tracker says: %s',
     'Issue tracker: the active project names no tracker in its .atlas (section “tracker”).',
     '“%s”, my open',
     '“%s”, my done',
     '“%s”, open',
     '“%s”, first %d open',
     '%s is open again: “%s” (%s)',
     '%s is open again · state → %s',
     'Branch %s created from %s, opening the project.',
     'Branch %s checked out, opening the project.',
     '%s is the current issue.',
     '%s is the current issue; commit messages start with “%s”.',
     'Branch %s not created (%s).',
     'The branch pattern yields no valid branch name for %s.',
     'Starting %s …',
     '%s not started: version control is not ready yet.',
     '%s not started: %s.',
     'Start commit messages automatically with the key of the current issue?%sAtlas installs the Git hook prepare-commit-msg in this project for that. It also applies to commits outside the IDE while an issue is current in Atlas; without a current issue it does nothing.',
     'My issues: the project already has its own prepare-commit-msg hook; Atlas leaves it alone. The prefix then only comes through the IDE’s commit dialog.',
     'My issues: the Git hook prepare-commit-msg could not be installed.',
     'End the current issue %s? Commit messages get no prefix afterwards.',
     '%s ended.',
     '%s is no longer the current issue and stays as it is.',
     'The branch %s no longer exists (merged or deleted). Create it again from the base?',
     'Open',
     'They carry a dot in “My issues” until you open them.',
     'Tracker settings…',
     'My issues',
     'My issues · %s',
     '%s · %s open',
     'Issue: %s',
     'Click ends the current issue',
     'Issue tracker: access stored in the Windows Credential Manager.',
     'Issue tracker: the Windows Credential Manager did not accept the access.',
     'Issue tracker: the address does not use https; Atlas only sends the token over https.',
     'Issue tracker %s (%s)',
     'Token (empty = remove access):',
     'Issue tracker: access removed from the Windows Credential Manager.',
     'Assigned to me',
     'All tracker projects',
     'All together',
     '“%s” is now one of your queries.',
     'Your queries already contain “%s” with the same search text.',
     'Further working copy %s: branch %s created.',
     'Further working copy %s: switched to branch %s.',
     'Further working copy %s: branch %s checked out to %s.',
     'Further working copy %s: branch %s already exists, nothing changed.',
     'Further working copy %s: different version control than the main working copy, not branched.',
     'Further working copy %s: local changes, not switched.',
     'Further working copy %s: no working copy found.',
     'Further working copy %s: branch %s not created (%s).',
     'Watching %s.',
     'No longer watching %s.',
     '“%s”',
     'My issues: the list has changed in the meantime and no longer identifies %s clearly. Please choose it in the new '
       + 'list.'));

{ TAtlasMyIssuesMessages }

class function TAtlasMyIssuesMessages.Text(AId: TAtlasMyIssuesMessageId): string;
begin
  Result := cMyIssuesMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasMyIssuesMessages.Fmt(AId: TAtlasMyIssuesMessageId; const AArgs: array of const): string;
begin
  Result := Format(cMyIssuesMessages[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasMyIssuesMessages.TitleText(const AProjectName: string; AUnseen: Boolean): string;
begin
  if AProjectName = '' then
  begin
    Result := Text(TAtlasMyIssuesMessageId.WelcomeIssuesTitle);
  end
  else
  begin
    Result := Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesTitleProject, [AProjectName]);
  end;
  if AUnseen then
  begin
    Result := cUnseenMark + Result;
  end;
end;

class function TAtlasMyIssuesMessages.TileText(const AView: TAtlasIssuesView): string;
var
  mHead: string;
begin
  mHead := AView.Active.Key;
  if mHead = '' then
  begin
    mHead := AView.Tracker;
  end;
  if mHead = '' then
  begin
    mHead := Text(TAtlasMyIssuesMessageId.WelcomeIssuesTitle);
  end;
  Result := Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesStatusTile, [mHead, AView.OpenText]);
end;

const
  cVersionMessages: array[TAtlasLanguage, TAtlasVersionMessageId] of string = (
    ('%s als veröffentlicht markieren …',
     'Meilenstein %s schließen …',
     '%d offene Issues verschieben …',
     '1 offenes Issue verschieben …',
     'Offene Issues zeigen',
     'Im Browser öffnen',
     'Verschieben abbrechen',
     'Version %s von %s als veröffentlicht markieren?',
     'Nutzen andere Projekte denselben Versionssatz, gilt sie auch dort als veröffentlicht.',
     'Meilenstein %s von %s schließen?',
     '%d Issues sind noch offen. Danach fragt Atlas, wohin sie verschoben werden.',
     '1 Issue ist noch offen. Danach fragt Atlas, wohin es verschoben wird.',
     '%d Issues sind noch offen und bleiben in dieser Version.',
     '1 Issue ist noch offen und bleibt in dieser Version.',
     '%d Issues sind noch offen und bleiben in diesem Meilenstein.',
     '1 Issue ist noch offen und bleibt in diesem Meilenstein.',
     'Wie viele Issues darin noch offen sind, ist nicht bekannt.',
     '%s ist veröffentlicht.',
     'Meilenstein %s ist geschlossen.',
     '%d Issues sind noch offen.',
     '1 Issue ist noch offen.',
     '%d Issues nach %s verschoben.',
     '1 Issue nach %s verschoben.',
     '%d von %d Issues nach %s verschoben.',
     '%s: %s',
     '… und %d weitere',
     'Bitte im Tracker nachsehen, ob das Issue verschoben ist.',
     'Bitte im Tracker nachsehen, ob diese %d Issues verschoben sind.',
     'Nicht begonnen (%d): %s',
     'Verschiebe %d von %d …',
     'Es gibt keine andere unveröffentlichte Version. Legen Sie sie zuerst im Tracker an.',
     'Es gibt keinen anderen offenen Meilenstein. Legen Sie ihn zuerst auf GitHub an.',
     '%s hat keine offenen Issues.',
     'Issues verschieben ist nicht verfügbar.',
     'Atlas ändert gerade eine Version.',
     'Zahlen fehlen: %s',
     '%s, erste %d von %d',
     'Keine Antwort.',
     'Der Tracker hat nicht rechtzeitig gezählt.'),
    ('Mark %s as released …',
     'Close milestone %s …',
     'Move %d open issues …',
     'Move 1 open issue …',
     'Show open issues',
     'Open in browser',
     'Cancel moving',
     'Mark version %s of %s as released?',
     'If other projects use the same set of versions, it is released there too.',
     'Close milestone %s of %s?',
     '%d issues are still open. Atlas then asks where to move them.',
     '1 issue is still open. Atlas then asks where to move it.',
     '%d issues are still open and stay in this version.',
     '1 issue is still open and stays in this version.',
     '%d issues are still open and stay in this milestone.',
     '1 issue is still open and stays in this milestone.',
     'The number of issues still open in it is unknown.',
     '%s is released.',
     'Milestone %s is closed.',
     '%d issues are still open.',
     '1 issue is still open.',
     '%d issues moved to %s.',
     '1 issue moved to %s.',
     '%d of %d issues moved to %s.',
     '%s: %s',
     '… and %d more',
     'Please check in the tracker whether the issue was moved.',
     'Please check in the tracker whether these %d issues were moved.',
     'Not started (%d): %s',
     'Moving %d of %d …',
     'There is no other unreleased version. Create one in the tracker first.',
     'There is no other open milestone. Create one on GitHub first.',
     '%s has no open issues.',
     'Moving issues is not available.',
     'Atlas is changing a version right now.',
     'Counts are missing: %s',
     '%s, first %d of %d',
     'No answer.',
     'The tracker did not finish counting in time.'));

{ TAtlasVersionMessages }

class function TAtlasVersionMessages.Text(AId: TAtlasVersionMessageId): string;
begin
  Result := cVersionMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasVersionMessages.Fmt(AId: TAtlasVersionMessageId; const AArgs: array of const): string;
begin
  Result := Format(cVersionMessages[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasVersionMessages.ReadError(AError: TAtlasCiFetchError): string;
begin
  case AError of
    TAtlasCiFetchError.None:
      Result := '';
    TAtlasCiFetchError.Timeout:
      Result := TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteTimeout);
    // Verborgene Projekte melden die Tracker als „nicht gefunden“: Es fehlt der Zugang.
    TAtlasCiFetchError.NotFound:
      Result := TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Unauthorized, '');
  else
    Result := TAtlasIssueMessages.FetchError(AError, '');
  end;
end;

const
  cTestResultsMessages: array[TAtlasLanguage, TAtlasTestResultsMessageId] of string = (
    ('Testergebnisse',
     'Build-Server: Das aktive Projekt nennt in seiner .atlas keinen Server (Abschnitt „ci“, „url“).',
     '%s #%d rot: %s',
     'Build-Server: Zugang im Anmeldespeicher von Windows gespeichert.',
     'Build-Server: Zugang aus dem Anmeldespeicher von Windows entfernt.',
     'Build-Server: Der Anmeldespeicher von Windows hat den Zugang nicht übernommen.',
     'Build-Server: Benutzer und API-Token angeben (beide leer entfernt den Zugang).',
     'Build-Server %s',
     '%d fehlgeschlagen',
     'alle %d ok',
     'erfolgreich',
     'Build fehlgeschlagen',
     'instabil',
     'abgebrochen',
     'nicht gebaut',
     'Ergebnis unbekannt',
     'Im Browser'),
    ('Test results',
     'Build server: the active project names no server in its .atlas (section “ci”, “url”).',
     '%s #%d red: %s',
     'Build server: access stored in the Windows Credential Manager.',
     'Build server: access removed from the Windows Credential Manager.',
     'Build server: the Windows Credential Manager did not accept the access.',
     'Build server: enter user and API token (both empty removes the access).',
     'Build server %s',
     '%d failed',
     'all %d passed',
     'succeeded',
     'build failed',
     'unstable',
     'aborted',
     'not built',
     'result unknown',
     'In browser'));

{ TAtlasTestResultsMessages }

class function TAtlasTestResultsMessages.Text(AId: TAtlasTestResultsMessageId): string;
begin
  Result := cTestResultsMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasTestResultsMessages.Fmt(AId: TAtlasTestResultsMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTestResultsMessages[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasTestResultsMessages.BuildText(const ABuild: TAtlasCiBuild): string;
begin
  if ABuild.TestsKnown and ((ABuild.Failed > 0) or (Length(ABuild.Failures) > 0)) then
  begin
    Exit(Fmt(TAtlasTestResultsMessageId.WelcomeTestsFailed, [Max(ABuild.Failed, Integer(Length(ABuild.Failures)))]));
  end;
  case ABuild.Outcome of
    TAtlasCiOutcome.Success:
      begin
        if ABuild.TestsKnown and (ABuild.Passed > 0) then
        begin
          Result := Fmt(TAtlasTestResultsMessageId.WelcomeTestsAllPassed, [ABuild.Passed]);
        end
        else
        begin
          Result := Text(TAtlasTestResultsMessageId.WelcomeTestsBuildSuccess);
        end;
      end;
    TAtlasCiOutcome.Failure:
      begin
        Result := Text(TAtlasTestResultsMessageId.WelcomeTestsBuildFailure);
      end;
    TAtlasCiOutcome.Unstable:
      begin
        Result := Text(TAtlasTestResultsMessageId.WelcomeTestsBuildUnstable);
      end;
    TAtlasCiOutcome.Aborted:
      begin
        Result := Text(TAtlasTestResultsMessageId.WelcomeTestsBuildAborted);
      end;
    TAtlasCiOutcome.NotBuilt:
      begin
        Result := Text(TAtlasTestResultsMessageId.WelcomeTestsBuildNotBuilt);
      end;
  else
    Result := Text(TAtlasTestResultsMessageId.WelcomeTestsBuildUnknown);
  end;
end;

const
  cTimeMessages: array[TAtlasLanguage, TAtlasTimeMessageId] of string = (
    ('%s (Pause)',
     'Erfasste Zeit für %s: %s. Klick: Pause, Zurücksetzen, Korrigieren, Buchen',
     'Pause',
     'Weiter',
     'Zurücksetzen …',
     'Zeit korrigieren …',
     'Jetzt buchen …',
     'Offene Zeitbuchungen …',
     'Erfasste Zeit für %s (%s) verwerfen?',
     'Zeit korrigieren',
     'Zeit für %s (z. B. 1:25 oder 85 min):',
     '„%s“ ist keine gültige Dauer.',
     'Aufwand: %s',
     'Atlas: %s auf %s gebucht.',
     'Atlas: %s auf %s nicht gebucht: %s. Die Zeit bleibt unter „Offene Zeitbuchungen …“.',
     'Atlas: Zeiterfassung nicht gespeichert (%s gesperrt oder unlesbar).'),
    ('%s (paused)',
     'Tracked time for %s: %s. Click: pause, reset, correct, log',
     'Pause',
     'Resume',
     'Reset …',
     'Correct time …',
     'Log now …',
     'Pending time entries …',
     'Discard the tracked time for %s (%s)?',
     'Correct time',
     'Time for %s (e.g. 1:25 or 85 min):',
     '"%s" is not a valid duration.',
     'Effort: %s',
     'Atlas: logged %s on %s.',
     'Atlas: %s on %s not logged: %s. The time stays under "Pending time entries …".',
     'Atlas: time not saved (%s is locked or unreadable).'));

{ TAtlasTimeMessages }

class function TAtlasTimeMessages.Text(AId: TAtlasTimeMessageId): string;
begin
  Result := cTimeMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasTimeMessages.Fmt(AId: TAtlasTimeMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTimeMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cGitHubMessages: array[TAtlasLanguage, TAtlasGitHubMessageId] of string = (
    ('%s: Status im Projekt „%s“ %s → %s',
     '%s: Status im Projekt „%s“ auf %s gesetzt',
     '%s: Status im Projekt „%s“ ist schon %s',
     '%s: in das Projekt „%s“ aufgenommen',
     '%s liegt in mehreren Projekten; gesetzt in „%s“ (anderes über issues.github.project)',
     '%s: Projekte nicht lesbar (Token ohne Berechtigung „project“), Zustand als Label gesetzt',
     '%s: Branch %s auf GitHub angelegt und mit dem Issue verknüpft',
     '%s: mit dem Issue verknüpften Branch %s von GitHub ausgecheckt',
     '%s: Branch %s gibt es schon; nicht mit dem Issue verknüpft',
     '%s: origin ist nicht das Repository %s; Branch nur lokal angelegt',
     '%s: Das Token darf keine Branches anlegen (Recht „Contents: write“); Branch nur lokal angelegt',
     '%s: Branch nicht auf GitHub angelegt (%s); Branch nur lokal angelegt',
     '%s: Branch %s liegt auf GitHub, Abruf oder Auschecken scheiterte (%s); Branch nur lokal angelegt',
     'Die Arbeitskopie hat ungesicherte Änderungen: erst committen, dann erneut senden.',
     'origin zeigt nicht auf %s (Fork?); den Pull Request bitte im Browser anlegen.',
     'Push von %s gescheitert (%s); nichts angelegt.',
     '%s: Pull Request #%d angelegt → %s (Entwurf: %s) %s',
     '%s: Branch gepusht; Pull Request #%d ist schon offen %s',
     '%s: Labels und Meilenstein nicht in den Pull Request übernommen',
     '%s: Prüfer nicht angefragt (Benutzer ohne Zugriff auf das Repository?)',
     'ja',
     'nein',
     'geschlossen',
     'als nicht geplant geschlossen',
     'als Duplikat von %s geschlossen',
     'GitHub nahm den Duplikat-Verweis nicht an: als nicht geplant geschlossen, Verweis als Kommentar',
     'Pull Request #%d',
     'Anmeldung vom Tracker abgelehnt: Token ungültig, abgelaufen oder ohne Rechte (Zugang zum Issue-Tracker neu hinterlegen)',
     'Noch kein Token: Rechtsklick › Zugang zum Issue-Tracker hinterlegen …',
     'Projekt beim Tracker nicht gefunden',
     'Abfrage abgelehnt oder Antwort nicht lesbar',
     'keine Antwort in 5 s',
     'Antwort nicht lesbar',
     'Anbieter unbekannt',
     'noch nicht abgefragt',
     'nicht erreichbar'),
    ('%s: status in project "%s" %s → %s',
     '%s: status in project "%s" set to %s',
     '%s: status in project "%s" already is %s',
     '%s: added to project "%s"',
     '%s is in several projects; set in "%s" (choose another with issues.github.project)',
     '%s: projects not readable (token without "project" scope), state set as a label',
     '%s: branch %s created on GitHub and linked to the issue',
     '%s: checked out branch %s linked to the issue from GitHub',
     '%s: branch %s already exists; not linked to the issue',
     '%s: origin is not the repository %s; branch created locally only',
     '%s: the token may not create branches ("Contents: write" permission); branch created locally only',
     '%s: branch not created on GitHub (%s); branch created locally only',
     '%s: branch %s is on GitHub, fetch or checkout failed (%s); branch created locally only',
     'The working copy has uncommitted changes: commit first, then send again.',
     'origin does not point to %s (fork?); please create the pull request in the browser.',
     'Push of %s failed (%s); nothing created.',
     '%s: pull request #%d created → %s (draft: %s) %s',
     '%s: branch pushed; pull request #%d is already open %s',
     '%s: labels and milestone not copied to the pull request',
     '%s: reviewer not requested (user without access to the repository?)',
     'yes',
     'no',
     'closed',
     'closed as not planned',
     'closed as duplicate of %s',
     'GitHub did not accept the duplicate link: closed as not planned, link added as a comment',
     'pull request #%d',
     'Sign-in refused by the tracker: token invalid, expired or without rights (store issue tracker access again)',
     'No token yet: right-click › Store issue tracker access …',
     'Project not found at the tracker',
     'Query refused or answer not readable',
     'no answer within 5 s',
     'answer not readable',
     'unknown provider',
     'not queried yet',
     'not reachable'));

{ TAtlasGitHubMessages }

class function TAtlasGitHubMessages.Text(AId: TAtlasGitHubMessageId): string;
begin
  Result := cGitHubMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasGitHubMessages.Fmt(AId: TAtlasGitHubMessageId; const AArgs: array of const): string;
begin
  Result := Format(cGitHubMessages[TAtlasStrings.Language, AId], AArgs);
end;


{ Meldungen aus Ergebnissen }

class function TAtlasGitHubMessages.ProjectLines(const AKey: string;
  const AStatus: TAtlasTrackerProjectStatus): TArray<string>;
begin
  Result := nil;
  if AStatus.Denied then
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.ProjectDenied, [AKey])];
  end;
  if (AStatus.Project = '') or (AStatus.MissingOption <> '') then
  begin
    Exit;
  end;
  if AStatus.Added then
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.ProjectAdded, [AKey, AStatus.Project])];
  end;
  if AStatus.Several then
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.ProjectSeveral, [AKey, AStatus.Project])];
  end;
  if AStatus.After = '' then
  begin
    Exit;
  end;
  if AStatus.Before = '' then
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.ProjectStatusNew, [AKey, AStatus.Project, AStatus.After])];
  end
  else if SameText(AStatus.Before, AStatus.After) then
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.ProjectStatusSame, [AKey, AStatus.Project, AStatus.After])];
  end
  else
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.ProjectStatus, [AKey, AStatus.Project, AStatus.Before,
      AStatus.After])];
  end;
end;

class function TAtlasGitHubMessages.LinkLine(const AKey, ARepository, AReason: string;
  const ALink: TAtlasTrackerBranchLink; AFetched: Boolean): string;
begin
  case ALink.Outcome of
    TAtlasTrackerBranchLinkOutcome.Created, TAtlasTrackerBranchLinkOutcome.Found:
      if not AFetched then
      begin
        Result := Fmt(TAtlasGitHubMessageId.LinkFetchFailed, [AKey, ALink.Branch, AReason]);
      end
      else if ALink.Outcome = TAtlasTrackerBranchLinkOutcome.Created then
      begin
        Result := Fmt(TAtlasGitHubMessageId.LinkCreated, [AKey, ALink.Branch]);
      end
      else
      begin
        Result := Fmt(TAtlasGitHubMessageId.LinkFound, [AKey, ALink.Branch]);
      end;
    TAtlasTrackerBranchLinkOutcome.Exists:
      Result := Fmt(TAtlasGitHubMessageId.LinkExists, [AKey, ALink.Branch]);
    TAtlasTrackerBranchLinkOutcome.Foreign:
      Result := Fmt(TAtlasGitHubMessageId.LinkForeign, [AKey, ARepository]);
    TAtlasTrackerBranchLinkOutcome.Denied:
      Result := Fmt(TAtlasGitHubMessageId.LinkDenied, [AKey]);
    TAtlasTrackerBranchLinkOutcome.Failed:
      Result := Fmt(TAtlasGitHubMessageId.LinkFailed, [AKey, AReason]);
  else
    Result := '';
  end;
end;

class function TAtlasGitHubMessages.PullLines(const AKey: string;
  const APull: TAtlasTrackerPullResult): TArray<string>;
const
  cDraft: array[Boolean] of TAtlasGitHubMessageId = (TAtlasGitHubMessageId.PullDraftNo,
    TAtlasGitHubMessageId.PullDraftYes);
begin
  Result := nil;
  case APull.Outcome of
    TAtlasTrackerPullOutcome.Created:
      Result := Result + [Fmt(TAtlasGitHubMessageId.PullCreated, [AKey, APull.Number, APull.Base,
        Text(cDraft[APull.Draft]), APull.Url])];
    TAtlasTrackerPullOutcome.Existing:
      Result := Result + [Fmt(TAtlasGitHubMessageId.PullExisting, [AKey, APull.Number, APull.Url])];
  else
    Exit;
  end;
  if APull.DecorateFailed then
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.PullDecorateFailed, [AKey])];
  end;
  if APull.ReviewersFailed then
  begin
    Result := Result + [Fmt(TAtlasGitHubMessageId.PullReviewersFailed, [AKey])];
  end;
end;

class function TAtlasGitHubMessages.PullProblem(const APull: TAtlasTrackerPullResult; const AHead,
  ARepository: string): string;
begin
  case APull.Outcome of
    TAtlasTrackerPullOutcome.Dirty:
      Result := Text(TAtlasGitHubMessageId.EndPullDirty);
    TAtlasTrackerPullOutcome.Foreign:
      Result := Fmt(TAtlasGitHubMessageId.EndPullForeign, [ARepository]);
    TAtlasTrackerPullOutcome.PushFailed:
      Result := Fmt(TAtlasGitHubMessageId.EndPullPushFailed, [AHead, APull.Message]);
  else
    Result := '';
  end;
end;

/// <summary>Abschluss für die Meldung (#2135); leer, wenn der Zustand ihn schon nennt oder nichts schließt.
/// </summary>
function ClosePart(const AChange: TAtlasTrackerWrite): TArray<string>;
begin
  Result := nil;
  case AChange.Close of
    TAtlasTrackerClose.Completed:
      if AChange.State = '' then
      begin
        Result := [TAtlasGitHubMessages.Text(TAtlasGitHubMessageId.PartClosed)];
      end;
    TAtlasTrackerClose.NotPlanned:
      Result := [TAtlasGitHubMessages.Text(TAtlasGitHubMessageId.PartClosedNotPlanned)];
    TAtlasTrackerClose.Duplicate:
      Result := [TAtlasGitHubMessages.Fmt(TAtlasGitHubMessageId.PartClosedDuplicate, [AChange.DuplicateOf])];
  else
    // ByState, KeepOpen: der Zustand sagt es.
  end;
end;

class function TAtlasWorkflowMessages.SummaryText(const AChange: TAtlasTrackerWrite): string;
begin
  Result := SummaryText(AChange, '');
end;

class function TAtlasWorkflowMessages.SummaryText(const AChange: TAtlasTrackerWrite; const ANewState: string): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  if (AChange.Transition.Id <> '') and (Trim(ANewState) <> '') then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerPartTransitionTo,
      [AChange.Transition.Caption, Trim(ANewState)])];
  end
  else if AChange.Transition.Id <> '' then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerPartTransition,
      [AChange.Transition.Caption])];
  end
  else if AChange.State <> '' then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerPartState, [AChange.State])];
  end;
  mParts := mParts + ClosePart(AChange);
  case AChange.Assign of
    TAtlasTrackerAssign.Me:
      mParts := mParts + [TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerPartAssigned)];
    TAtlasTrackerAssign.User:
      mParts := mParts + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerPartHandedOver,
        [AChange.Assignee])];
  else
    // Keep: Zuständigkeit bleibt.
  end;
  if AChange.Comment <> '' then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerPartComment)];
  end;
  if AChange.Sprint.IsSet then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerPartSprint, [AChange.Sprint.Sprint])];
  end;
  Result := string.Join(', ', mParts);
end;

class function TAtlasWorkflowMessages.EndSummary(const APlan: TAtlasTrackerEndPlan;
  const AProgress: TAtlasTrackerEndProgress): string;
var
  mParts, mNames: TArray<string>;
  mField: TAtlasTrackerFieldValue;
begin
  mParts := nil;
  if AProgress.TimeBooked and (APlan.Time.Minutes > 0) then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerPartTime,
      [TTextDurations.DurationText(APlan.Time.Minutes)])];
  end;
  mNames := nil;
  for mField in APlan.Fields do
  begin
    if AProgress.FieldDone(mField) then
    begin
      mNames := mNames + [mField.Name];
    end;
  end;
  if Length(mNames) > 0 then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerPartFields, [string.Join(', ',
      mNames)])];
  end;
  if AProgress.Pull.Stands then
  begin
    mParts := mParts + [TAtlasGitHubMessages.Fmt(TAtlasGitHubMessageId.PartPull, [AProgress.Pull.Number])];
  end;
  if AProgress.TransitionDone and APlan.TransitionPart.HasWork then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.SummaryText(TAtlasWorkflowMessages.WithoutProjectState(
      APlan.TransitionPart, AProgress.Project))];
  end;
  if AProgress.CommentDone and APlan.CommentPart.HasWork then
  begin
    mParts := mParts + [TAtlasWorkflowMessages.SummaryText(APlan.CommentPart)];
  end
  else if AProgress.CommentWritten then
  begin
    // Die Übergabe desselben Schritts scheiterte (#2436).
    mParts := mParts + [TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerPartComment)];
  end;
  if AProgress.Fallback then
  begin
    mParts := mParts + [TAtlasGitHubMessages.Text(TAtlasGitHubMessageId.PartDuplicateFallback)];
  end;
  Result := string.Join(', ', mParts);
end;

class function TAtlasWorkflowMessages.WithoutProjectState(const AChange: TAtlasTrackerWrite;
  const AStatus: TAtlasTrackerProjectStatus): TAtlasTrackerWrite;
begin
  Result := AChange;
  if AStatus.After <> '' then
  begin
    Result.State := '';
  end;
end;

class function TAtlasWorkflowMessages.StartLines(const AKey: string; const AChange: TAtlasTrackerWrite;
  const AResult: TAtlasTrackerWriteResult): TArray<string>;
var
  mShown: TAtlasTrackerWrite;
begin
  Result := nil;
  mShown := WithoutProjectState(AChange, AResult.Project);
  if mShown.HasWork then
  begin
    Result := Result + [TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerStartSynced,
      [AKey, TAtlasWorkflowMessages.SummaryText(mShown)])];
  end;
  Result := Result + TAtlasGitHubMessages.ProjectLines(AKey, AResult.Project);
end;

class function TAtlasWorkflowMessages.StartLockLine(const AKey, AReason: string; APartly: Boolean): string;
var
  mId: TAtlasWorkflowMessageId;
begin
  mId := TAtlasWorkflowMessageId.TrackerStartFailed;
  if APartly then
  begin
    mId := TAtlasWorkflowMessageId.TrackerStartPartial;
  end;
  Result := Fmt(mId, [AKey, AReason + '.']);
end;

class function TAtlasGitHubMessages.LinkError(AError: TAtlasCiFetchError): string;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := Text(TAtlasGitHubMessageId.LinkErrorUnauthorized);
    TAtlasCiFetchError.NoCredentials:
      Result := Text(TAtlasGitHubMessageId.LinkErrorNoToken);
    TAtlasCiFetchError.NotFound:
      Result := Text(TAtlasGitHubMessageId.LinkErrorNotFound);
    TAtlasCiFetchError.Invalid:
      Result := Text(TAtlasGitHubMessageId.LinkErrorInvalid);
    TAtlasCiFetchError.Timeout:
      Result := Text(TAtlasGitHubMessageId.LinkErrorTimeout);
    TAtlasCiFetchError.Server:
      Result := Text(TAtlasGitHubMessageId.LinkErrorServer);
    TAtlasCiFetchError.UnknownProvider, TAtlasCiFetchError.NotConfigured:
      Result := Text(TAtlasGitHubMessageId.LinkErrorUnknownProvider);
    TAtlasCiFetchError.None:
      Result := Text(TAtlasGitHubMessageId.LinkErrorNotQueried);
  else
    Result := Text(TAtlasGitHubMessageId.LinkErrorUnreachable);
  end;
end;

const
  cAttachMessages: array[TAtlasLanguage, TAtlasAttachMessageId] of string = (
    ('Dateien an %s angehängt, der Kommentar fehlgeschlagen: %s',
     'Anhängen an %s fehlgeschlagen: %s',
     'An %s angehängt: %d Dateien und ein Kommentar.',
     'An %s angehängt: %d Dateien.',
     'Kommentar an %s geschrieben.',
     'In GitHub mit Strg+V einfügen: %d Bild(er) liegen in der Zwischenablage. Der Browser öffnet %s.',
     'Das Anhängen läuft noch.',
     'Anhänge an %s werden gesendet …',
     'An %s anhängen …'),
    ('Files attached to %s, the comment failed: %s',
     'Attaching to %s failed: %s',
     'Attached to %s: %d files and a comment.',
     'Attached to %s: %d files.',
     'Comment written to %s.',
     'Paste in GitHub with Ctrl+V: %d image(s) are on the clipboard. The browser opens %s.',
     'Attaching is still running.',
     'Sending attachments to %s …',
     'Attach to %s …'));

{ TAtlasAttachMessages }

class function TAtlasAttachMessages.Text(AId: TAtlasAttachMessageId): string;
begin
  Result := cAttachMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasAttachMessages.Fmt(AId: TAtlasAttachMessageId; const AArgs: array of const): string;
begin
  Result := Format(cAttachMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cReviewMessages: array[TAtlasLanguage, TAtlasReviewMessageId] of string = (
    ('Build wartet',
     'Build läuft …',
     'Build %s %s %d/%d/%d',
     'Build %s %s mit %d Fehlern',
     'Build nicht gestartet',
     'Build ausgelassen',
     'Tests warten',
     'Betroffene Tests laufen …',
     '%d Tests bestanden',
     '%d von %d Tests fehlgeschlagen',
     'Tests ausgelassen',
     '%s geprüft: %s',
     'Zurück auf %s.',
     'Zurück auf %s gescheitert (%s).',
     'Es läuft schon eine Prüfung (%s).',
     '„Prüfen“ braucht Git oder SVN im Projekt.'),
    ('Build waiting',
     'Building…',
     'Build %s %s %d/%d/%d',
     'Build %s %s failed with %d errors',
     'Build not started',
     'Build skipped',
     'Tests waiting',
     'Running affected tests…',
     '%d tests passed',
     '%d of %d tests failed',
     'Tests skipped',
     '%s reviewed: %s',
     'Back on %s.',
     'Going back to %s failed (%s).',
     'A review is already running (%s).',
     '“Review” needs Git or SVN in the project.'));

{ TAtlasReviewMessages }

class function TAtlasReviewMessages.Text(AId: TAtlasReviewMessageId): string;
begin
  Result := cReviewMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasReviewMessages.Fmt(AId: TAtlasReviewMessageId; const AArgs: array of const): string;
begin
  Result := Format(cReviewMessages[TAtlasStrings.Language, AId], AArgs);
end;


const
  cMentionMessages: array[TAtlasLanguage, TAtlasMentionMessageId] of string = (
    ('Offene Issues zu %s: %d (Stand %s)',
     'Kein offenes Issue nennt %s (Stand %s)',
     'Offene Issues zu %s: werden noch geholt und zugeordnet …',
     'Offene Issues zu %s nicht abrufbar: %s',
     '%s · letzte Abfrage gescheitert: %s',
     'nennt die Unit',
     'Zeile %d',
     'Zeilen %d–%d',
     '%s im Stand %s',
     'Offene Issues: Für das aktive Projekt ist kein Issue-Tracker eingerichtet.',
     'Offene Issues: Im Editor steht keine Unit.',
     'Offene Issues: Gemeint ist die gleichnamige Unit des Projekts, nicht diese Datei (%s).'),
    ('Open issues for %s: %d (as of %s)',
     'No open issue mentions %s (as of %s)',
     'Open issues for %s: still being loaded and matched …',
     'Open issues for %s not available: %s',
     '%s · last query failed: %s',
     'mentions the unit',
     'line %d',
     'lines %d–%d',
     '%s as of %s',
     'Open issues: no issue tracker is set up for the active project.',
     'Open issues: there is no unit in the editor.',
     'Open issues: they refer to the unit of the same name in the project, not to this file (%s).'));

{ TAtlasMentionMessages }

class function TAtlasMentionMessages.Fmt(AId: TAtlasMentionMessageId; const AArgs: array of const): string;
begin
  Result := Format(cMentionMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cReactionMessages: array[TAtlasLanguage, TAtlasReactionMessageId] of string = (
    ('%d Person',
     '%d Personen',
     '%s und %s',
     '%s und %d weitere',
     'Wird geladen …',
     'Nicht geladen; „Aktualisieren“ lädt das Issue.',
     'Für diesen Tracker ist kein Token hinterlegt.',
     'Stimme nicht gespeichert. %s',
     'Reaktion nicht gespeichert. %s'),
    ('%d person',
     '%d people',
     '%s and %s',
     '%s and %d more',
     'Loading…',
     'Not loaded; “Refresh” loads the issue.',
     'No token is stored for this tracker.',
     'Vote not saved. %s',
     'Reaction not saved. %s'));

{ TAtlasReactionMessages }

class function TAtlasReactionMessages.Text(AId: TAtlasReactionMessageId): string;
begin
  Result := cReactionMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasReactionMessages.Fmt(AId: TAtlasReactionMessageId; const AArgs: array of const): string;
begin
  Result := Format(cReactionMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cHistoryMessages: array[TAtlasLanguage, TAtlasIssueHistoryMessageId] of string = (
    ('Feld',
     'Labels',
     'Zuständig',
     'Meilenstein',
     'Geschlossen',
     'Wieder geöffnet',
     'Verknüpfung',
     'Erwähnt in',
     'Anhang',
     'Sprint',
     'Titel',
     'Beschreibung geändert',
     'Kommentar',
     'Kommentar gelöscht',
     'erledigt',
     'nicht geplant',
     'Duplikat',
     'Laden abgebrochen. „Aktualisieren“ lädt den Verlauf.',
     'Der Verlauf ist unvollständig: Es gibt mehr Einträge, als Atlas liest, die neuesten können fehlen.',
     'In den geladenen Einträgen hat sich kein Feld geändert.'),
    ('Field',
     'Labels',
     'Assignee',
     'Milestone',
     'Closed',
     'Reopened',
     'Link',
     'Mentioned in',
     'Attachment',
     'Sprint',
     'Title',
     'Description changed',
     'Comment',
     'Comment deleted',
     'completed',
     'not planned',
     'duplicate',
     'Loading cancelled. "Refresh" loads the history.',
     'The history is incomplete: there are more entries than Atlas reads, the newest may be missing.',
     'No field has changed in the entries loaded so far.'));

{ TAtlasIssueHistoryMessages }

class function TAtlasIssueHistoryMessages.Text(AId: TAtlasIssueHistoryMessageId): string;
begin
  Result := cHistoryMessages[TAtlasStrings.Language, AId];
end;

const
  cNewIssueMessages: array[TAtlasLanguage, TAtlasNewIssueMessageId] of string = (
    ('%s angelegt; die Kennung steht in der Zwischenablage.',
     '%s angelegt, aber ohne %s; GitHub setzt das nur mit Schreibrechten am Repository.',
     'Meilenstein',
     'Typ',
     'Projekt %s',
     'Kein Token für %s hinterlegt; nichts gesendet.',
     'Tracker unvollständig eingerichtet (Adresse bzw. owner/repo fehlt); nichts gesendet.',
     'Der Tracker hat das Anlegen abgelehnt (HTTP %d); der Code bleibt unverändert.',
     'Projekt „%s“ ist im Tracker unbekannt; der Code bleibt unverändert.',
     'Der Tracker hat die Angaben abgelehnt: %s',
     'Antwort des Trackers nicht lesbar; bitte im Tracker nachsehen, ob das Issue angelegt wurde.',
     'Fehler beim Tracker (HTTP %d); der Code bleibt unverändert.',
     'Tracker nicht erreichbar; der Code bleibt unverändert.',
     'Fundstelle',
     'Zeile',
     'Methode',
     'Branch',
     'Commit',
     'Befunde',
     '%d Befunde in %s',
     'Im Browser öffnen',
     'Kein Editor geöffnet.',
     'TODO ergänzt: %s',
     'Kommentar „%s“ in die Cursorzeile einfügen?'),
    ('%s created; the key is on the clipboard.',
     '%s created, but without %s; GitHub sets it only with write access to the repository.',
     'milestone',
     'type',
     'project %s',
     'No token stored for %s; nothing sent.',
     'Tracker not fully set up (address or owner/repo missing); nothing sent.',
     'The tracker refused to create the issue (HTTP %d); the code stays unchanged.',
     'Project "%s" is unknown to the tracker; the code stays unchanged.',
     'The tracker rejected the input: %s',
     'The tracker''s answer is unreadable; please check in the tracker whether the issue was created.',
     'Tracker error (HTTP %d); the code stays unchanged.',
     'Tracker unreachable; the code stays unchanged.',
     'Location',
     'line',
     'Method',
     'Branch',
     'commit',
     'Findings',
     '%d findings in %s',
     'Open in browser',
     'No editor open.',
     'TODO updated: %s',
     'Insert the comment "%s" at the cursor line?'));

{ TAtlasNewIssueMessages }

class function TAtlasNewIssueMessages.Text(AId: TAtlasNewIssueMessageId): string;
begin
  Result := cNewIssueMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasNewIssueMessages.Fmt(AId: TAtlasNewIssueMessageId; const AArgs: array of const): string;
begin
  Result := Format(cNewIssueMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cFieldMessages: array[TAtlasLanguage, TAtlasIssueFieldMessageId] of string = (
    ('Boards',
     'Projekt',
     'Zuständige',
     'Labels',
     'Meilenstein',
     'Keine',
     'Ich (%s)',
     'Erlaubte Übergänge',
     'Mit Kommentar …',
     'Suchen …',
     'Person suchen …',
     'Das Projekt kennt für dieses Feld keine Werte.',
     'Der Workflow erlaubt von hier aus keinen Übergang.',
     'Diese Feldart ändert Atlas nicht.',
     'Ganze Zahl',
     'Zahl, z. B. %s',
     'Datum, z. B. %s',
     'Datum und Uhrzeit, z. B. %s',
     'Zeitraum, z. B. 2h 30m oder 1w 2d',
     'Dieses Feld darf nicht leer sein.',
     'Ganze Zahl ohne Trennzeichen eingeben.',
     'Zahl wie %s eingeben, ohne Trennzeichen für Tausender.',
     'Datum wie %s eingeben.',
     'Datum und Uhrzeit wie %s eingeben.',
     'Zeitraum mit Einheiten eingeben, z. B. 2h 30m oder 1w 2d.',
     'Wird geladen …',
     'Nicht geladen; „Aktualisieren“ lädt die Felder.',
     'Für diesen Tracker ist kein Token hinterlegt.',
     'Felder nicht geladen: %s',
     'Werte nicht geladen: %s',
     'Keine Person gefunden.',
     'Das Issue hat dieses Feld nicht mehr.',
     '%s nach „%s“ verschieben? Die Kennung ändert sich.',
     'Kommentar zu „%s“',
     'Am Issue wird gerade ein Feld gespeichert.',
     'Änderung nicht gesendet: %s',
     'Der Kommentar steht beim nächsten „Mit Kommentar …“ wieder da.',
     'Der Kommentar wurde schon geschrieben.',
     'Der Tracker hat die Änderung nicht vollständig übernommen.',
     'Nicht geladen',
     'Die Liste ist unvollständig: Nicht alle Boards sind geladen.'),
    ('Boards',
     'Project',
     'Assignees',
     'Labels',
     'Milestone',
     'None',
     'Me (%s)',
     'Allowed transitions',
     'With comment…',
     'Search…',
     'Search for a person…',
     'The project has no values for this field.',
     'The workflow allows no transition from here.',
     'Atlas does not edit this kind of field.',
     'Whole number',
     'Number, e.g. %s',
     'Date, e.g. %s',
     'Date and time, e.g. %s',
     'Period, e.g. 2h 30m or 1w 2d',
     'This field must not be empty.',
     'Enter a whole number without separators.',
     'Enter a number like %s, without thousands separators.',
     'Enter a date like %s.',
     'Enter date and time like %s.',
     'Enter a period with units, e.g. 2h 30m or 1w 2d.',
     'Loading…',
     'Not loaded; “Refresh” loads the fields.',
     'No token is stored for this tracker.',
     'Fields not loaded: %s',
     'Values not loaded: %s',
     'No person found.',
     'The issue no longer has this field.',
     'Move %s to “%s”? Its key will change.',
     'Comment on “%s”',
     'A field of the issue is being saved.',
     'Change not sent: %s',
     'The comment will be there again the next time you choose “With comment…”.',
     'The comment has already been added.',
     'The tracker did not apply the change completely.',
     'Not loaded',
     'The list is incomplete: not all boards are loaded.'));

{ TAtlasIssueFieldMessages }

class function TAtlasIssueFieldMessages.Text(AId: TAtlasIssueFieldMessageId): string;
begin
  Result := cFieldMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasIssueFieldMessages.Fmt(AId: TAtlasIssueFieldMessageId; const AArgs: array of const): string;
begin
  Result := Format(cFieldMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  /// <summary>Name je Recht, wie ihn YouTrack nennt.</summary>
  cRightNames: array[TAtlasLanguage, TAtlasTrackerRight] of string = (
    ('Issue anlegen',
     'Issue bearbeiten',
     'Private Felder bearbeiten',
     'Kommentar schreiben',
     'Issues verknüpfen',
     'Zeit buchen',
     'Datei anhängen',
     'Projekt bearbeiten',
     'Tags setzen'),
    ('Create Issue',
     'Update Issue',
     'Update Private Fields',
     'Create Comment',
     'Link Issues',
     'Create Work Item',
     'Add Attachment',
     'Update Project',
     'Set Tags'));
  /// <summary>Fehlendes Recht (Name, Projekt), ohne und mit Ausnahme für eigene Issues.</summary>
  cMissingRight: array[TAtlasLanguage, Boolean] of string = (
    ('Kein Recht „%s“ in %s', 'Kein Recht „%s“ in %s (nur an eigenen Issues)'),
    ('No permission “%s” in %s', 'No permission “%s” in %s (only for your own issues)'));
  /// <summary>Rollen von GitHub: für Issues, für das Repository.</summary>
  cGitHubRoles: array[Boolean] of string = ('Triage', 'Write');

{ TAtlasRightMessages }

class function TAtlasRightMessages.Missing(ARight: TAtlasTrackerRight; const AProject: string; AGitHub,
  AOwnOnly: Boolean): string;
var
  mName: string;
begin
  mName := cRightNames[TAtlasStrings.Language, ARight];
  if AGitHub then
  begin
    mName := cGitHubRoles[ARight = TAtlasTrackerRight.UpdateProject];
  end;
  Result := Format(cMissingRight[TAtlasStrings.Language, AOwnOnly], [mName, AProject]);
end;

end.
