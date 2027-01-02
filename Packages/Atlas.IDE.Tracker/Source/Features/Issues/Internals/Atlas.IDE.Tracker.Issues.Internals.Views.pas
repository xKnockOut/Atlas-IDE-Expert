/// <summary>Fenster des Trackers für die Steuerung; ohne sie gelten meist stille Fassungen.</summary>
/// <remarks>
/// Fenster des Trackers für die Steuerung (#3093): Die Shell legt sie in Hosting an und setzt sie beim Anmelden
/// über IAtlasTrackerSetup.UseWindows, beim Abmelden leert sie sie wieder. Die Steuerung bekommt IAtlasTrackerViews
/// über ihren Konstruktor und fragt erst beim Gebrauch nach dem Fenster. Ohne Fenster (Tests) liefern Board,
/// BoardView, Flow, FlowView und IssueView nil, die übrigen Fenster und Dialoge eine stille Fassung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Views;

interface

uses
  System.SyncObjs,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.Flow,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.TagDialog,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Services,
  Atlas.IDE.Tracker.Issues.Contract.Notice,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Fenster, Dialoge und Dienste des Moduls; ein Objekt von der Anmeldung bis nach dem Abmelden.</summary>
  TAtlasTrackerViews = class(TInterfacedObject, IAtlasTrackerViews)
  strict private
    /// <summary>Schützt FWindows: Die Versionsverwaltung wird auch im Hintergrund gefragt.</summary>
    FLock: TCriticalSection;
    /// <summary>Gesetzte Fenster und Dienste.</summary>
    FWindows: TAtlasTrackerWindows;
  public
    /// <summary>Ohne Fenster; Use setzt sie.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Fenster setzen (Shell beim Anmelden) bzw. mit Default(TAtlasTrackerWindows) leeren.</summary>
    procedure Use(const AWindows: TAtlasTrackerWindows);
    /// <inheritdoc/>
    function Board: IAtlasBoardWindow;
    /// <inheritdoc/>
    function BoardView: IAtlasBoardView;
    /// <inheritdoc/>
    function Flow: IAtlasFlowWindow;
    /// <inheritdoc/>
    function FlowView: IAtlasFlowView;
    /// <inheritdoc/>
    function Prompts: IAtlasTrackerPrompts;
    /// <inheritdoc/>
    function Registered(const AIID: TGUID): TArray<IInterface>;
    /// <inheritdoc/>
    procedure KnownErrorsChanged;
    /// <inheritdoc/>
    function Host: IAtlasTrackerHost;
    /// <inheritdoc/>
    function Time: IAtlasTimeDialogs;
    /// <inheritdoc/>
    function Workflow: IAtlasWorkflowDialogs;
    /// <inheritdoc/>
    function Links: IAtlasLinkDialogs;
    /// <inheritdoc/>
    function Tags: IAtlasTagDialogs;
    /// <inheritdoc/>
    function Attach: IAtlasAttachDialogs;
    /// <inheritdoc/>
    function Review: IAtlasReviewDialogs;
    /// <inheritdoc/>
    function Finish: IAtlasFinishDialogs;
    /// <inheritdoc/>
    function Bulk: IAtlasBulkDialogs;
    /// <inheritdoc/>
    function NewIssue: IAtlasNewIssueDialogs;
    /// <inheritdoc/>
    function NewIssueEditor: IAtlasNewIssueEditor;
    /// <inheritdoc/>
    function Issue: IAtlasIssueWindow;
    /// <inheritdoc/>
    function IssueView: IAtlasIssueView;
    /// <inheritdoc/>
    function Services: TAtlasTrackerServices;
    /// <inheritdoc/>
    function Notice: IAtlasNoticeView;
    /// <inheritdoc/>
    function Versions: IAtlasTrackerVersionDialogs;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Ohne IDE: keine Einblendung, keine Bilder, nicht minimiert.</summary>
  TSilentNotice = class(TInterfacedObject, IAtlasNoticeView)
  public
    /// <inheritdoc/>
    procedure ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
      const AOnAction: TProc);
    /// <inheritdoc/>
    procedure CloseNotice;
    /// <inheritdoc/>
    function Minimized: Boolean;
    /// <inheritdoc/>
    function PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
    /// <inheritdoc/>
    procedure WatchPictures(const AChanged: TProc);
  end;

  /// <summary>Ohne Fenster: „Offene Issues verschieben“ abgebrochen.</summary>
  TSilentVersions = class(TInterfacedObject, IAtlasTrackerVersionDialogs)
  public
    /// <inheritdoc/>
    function AskMove(const AAsk: TAtlasTrackerVersionMoveAsk; out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
  end;

  /// <summary>Ohne Fenster: keine Abfrage, Antwort „Nein“ bzw. Abbruch.</summary>
  TSilentPrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  public
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    procedure Inform(const AText: string);
    procedure Warn(const AText: string);
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    function CopyText(const AText: string): Boolean;
  end;

  /// <summary>Ohne IDE: kein Takt, die IDE ist nicht vorn, kein Debugger, kein Menü.</summary>
  TSilentHost = class(TInterfacedObject, IAtlasTrackerHost)
  public
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    function AppActive: Boolean;
    function DebuggerRunning: Boolean;
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
    function EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
  end;

  /// <summary>Ohne Fenster: Buchen „Später“, Liste geschlossen.</summary>
  TSilentTime = class(TInterfacedObject, IAtlasTimeDialogs)
  public
    function Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
    function ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
      out AIndex: Integer): TAtlasTimeListAction;
  end;

  /// <summary>Ohne Fenster: Beenden und Zustand abgebrochen.</summary>
  TSilentWorkflow = class(TInterfacedObject, IAtlasWorkflowDialogs)
  public
    function EndIssue(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
      const APrepare: TAtlasEndPrepared; out AOutcome: TAtlasTrackerEndOutcome): Boolean;
    function AskState(const AKey: string; const ACaptions: TArray<string>; const AAssist: IAtlasCommentAssist;
      const AAudience: IAtlasAudienceChoice; out AEntry: Integer; out AComment: string): Boolean;
    function AskComment(const ACaption: string; const AAudience: IAtlasAudienceChoice; var AComment: string): Boolean;
  end;

  /// <summary>Ohne Fenster: alle Dialoge abgebrochen.</summary>
  TSilentLinks = class(TInterfacedObject, IAtlasLinkDialogs)
  public
    function Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
    function LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm; out AKind: TAtlasTrackerLinkKind;
      out AOtherKey: string): Boolean;
    function AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
    function AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
      out ADontAsk: Boolean): TAtlasSprintAnswer;
  end;

  /// <summary>Ohne Fenster: kein Tag gewählt.</summary>
  TSilentTags = class(TInterfacedObject, IAtlasTagDialogs)
  public
    /// <inheritdoc/>
    function Choose(const AAsk: TAtlasTagAsk; out ATag: TAtlasIssueTag): Boolean;
  end;

  /// <summary>Ohne Fenster: kein Projekt, Dialog abgebrochen, nichts kopiert.</summary>
  TSilentAttach = class(TInterfacedObject, IAtlasAttachDialogs)
  public
    function LaunchProject: string;
    function Ask(const AAsk: TAtlasAttachAsk; out AAnswer: TAtlasAttachAnswer): Boolean;
    function CopyImages(const AImages: TAtlasAttachFiles; AGap: Integer): Integer;
  end;

  /// <summary>Ohne Fenster: kein Dialog „Prüfen“.</summary>
  TSilentReview = class(TInterfacedObject, IAtlasReviewDialogs)
  public
    function Open(const AAsk: TAtlasReviewAsk): IAtlasReviewDialog;
  end;

  /// <summary>Ohne Fenster: keine Prüfung beim Beenden.</summary>
  TSilentFinish = class(TInterfacedObject, IAtlasFinishDialogs)
  public
    /// <inheritdoc/>
    function Open(const AResult: TAtlasFinishResult; const AEvents: TAtlasFinishDialogEvents): IAtlasFinishDialog;
  end;

  /// <summary>Ohne Fenster: kein Befehl, alles bleibt ausgewählt.</summary>
  TSilentBulk = class(TInterfacedObject, IAtlasBulkDialogs)
  public
    /// <inheritdoc/>
    function Execute(const ARequest: TAtlasBulkRequest; const ASession: IAtlasBulkSession): TAtlasBulkResult;
  end;

  /// <summary>Ohne Fenster: „Issue anlegen“ abgebrochen.</summary>
  TSilentNewIssue = class(TInterfacedObject, IAtlasNewIssueDialogs)
  public
    function Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
      const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
  end;

  /// <summary>Ohne IDE: kein Editor, nichts geschrieben.</summary>
  TSilentNewIssueEditor = class(TInterfacedObject, IAtlasNewIssueEditor)
  public
    function Capture(out APlace: TAtlasNewIssuePlace; out AContext: TAtlasNewIssueContext): Boolean;
    function LineAt(const APlace: TAtlasNewIssuePlace; out ALine: string): Boolean;
    function WriteLine(const APlace: TAtlasNewIssuePlace; const ANew: string): Boolean;
  end;

  /// <summary>Ohne IDE: kein Fenster, kein Inhalt.</summary>
  TSilentIssueWindow = class(TInterfacedObject, IAtlasIssueWindow)
  public
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    procedure Release;
    function Show: IAtlasIssueView;
    function Existing: IAtlasIssueView;
    /// <inheritdoc/>
    function IsOpen: Boolean;
  end;

{ TSilentVersions }

function TSilentVersions.AskMove(const AAsk: TAtlasTrackerVersionMoveAsk;
  out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
begin
  AAnswer := Default(TAtlasTrackerVersionMoveAnswer);
  Result := False;
end;

{ TSilentTags }

function TSilentTags.Choose(const AAsk: TAtlasTagAsk; out ATag: TAtlasIssueTag): Boolean;
begin
  ATag := Default(TAtlasIssueTag);
  Result := False;
end;

{ TSilentReview }

function TSilentReview.Open(const AAsk: TAtlasReviewAsk): IAtlasReviewDialog;
begin
  Result := nil;
end;

{ TSilentFinish }

function TSilentFinish.Open(const AResult: TAtlasFinishResult;
  const AEvents: TAtlasFinishDialogEvents): IAtlasFinishDialog;
begin
  Result := nil;
end;

{ TSilentBulk }

function TSilentBulk.Execute(const ARequest: TAtlasBulkRequest; const ASession: IAtlasBulkSession): TAtlasBulkResult;
begin
  Result := TAtlasBulkResult.Untouched(ARequest.Issues);
end;

{ TSilentIssueWindow }

procedure TSilentIssueWindow.Prepare(const AOnView: TProc<IAtlasIssueView>);
begin
  // Ohne Fenster entsteht kein Inhalt.
end;

procedure TSilentIssueWindow.Release;
begin
  // Nichts angemeldet.
end;

function TSilentIssueWindow.Show: IAtlasIssueView;
begin
  Result := nil;
end;

function TSilentIssueWindow.Existing: IAtlasIssueView;
begin
  Result := nil;
end;

function TSilentIssueWindow.IsOpen: Boolean;
begin
  Result := False;
end;

{ TSilentNewIssue }

function TSilentNewIssue.Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
  const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
begin
  AResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  AStartNow := False;
  Result := False;
end;

{ TSilentNewIssueEditor }

function TSilentNewIssueEditor.Capture(out APlace: TAtlasNewIssuePlace; out AContext: TAtlasNewIssueContext): Boolean;
begin
  APlace := TAtlasNewIssuePlace.None;
  AContext := TAtlasNewIssueContext.Empty;
  Result := False;
end;

function TSilentNewIssueEditor.LineAt(const APlace: TAtlasNewIssuePlace; out ALine: string): Boolean;
begin
  ALine := '';
  Result := False;
end;

function TSilentNewIssueEditor.WriteLine(const APlace: TAtlasNewIssuePlace; const ANew: string): Boolean;
begin
  Result := False;
end;

{ TSilentAttach }

function TSilentAttach.LaunchProject: string;
begin
  Result := '';
end;

function TSilentAttach.Ask(const AAsk: TAtlasAttachAsk; out AAnswer: TAtlasAttachAnswer): Boolean;
begin
  AAnswer := Default(TAtlasAttachAnswer);
  Result := False;
end;

function TSilentAttach.CopyImages(const AImages: TAtlasAttachFiles; AGap: Integer): Integer;
begin
  Result := 0;
end;

{ TSilentLinks }

function TSilentLinks.Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
begin
  ATitle := '';
  ADescription := '';
  Result := False;
end;

function TSilentLinks.LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm;
  out AKind: TAtlasTrackerLinkKind; out AOtherKey: string): Boolean;
begin
  AKind := Default(TAtlasTrackerLinkKind);
  AOtherKey := '';
  Result := False;
end;

function TSilentLinks.AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
begin
  Result := TAtlasBlockedChoice.Cancel;
end;

function TSilentLinks.AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
  out ADontAsk: Boolean): TAtlasSprintAnswer;
begin
  ADontAsk := False;
  Result := TAtlasSprintAnswer.Cancel;
end;

{ TSilentWorkflow }

function TSilentWorkflow.EndIssue(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
  const APrepare: TAtlasEndPrepared; out AOutcome: TAtlasTrackerEndOutcome): Boolean;
begin
  AOutcome := Default(TAtlasTrackerEndOutcome);
  Result := False;
end;

function TSilentWorkflow.AskState(const AKey: string; const ACaptions: TArray<string>;
  const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice; out AEntry: Integer;
  out AComment: string): Boolean;
begin
  AEntry := -1;
  AComment := '';
  Result := False;
end;

function TSilentWorkflow.AskComment(const ACaption: string; const AAudience: IAtlasAudienceChoice;
  var AComment: string): Boolean;
begin
  Result := False;
end;

{ TSilentNotice }

procedure TSilentNotice.ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
  const AOnAction: TProc);
begin
  // Ohne IDE keine Einblendung.
end;

procedure TSilentNotice.CloseNotice;
begin
  // Nichts eingeblendet.
end;

function TSilentNotice.Minimized: Boolean;
begin
  Result := False;
end;

function TSilentNotice.PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
begin
  Result := nil;
end;

procedure TSilentNotice.WatchPictures(const AChanged: TProc);
begin
  // Ohne Bilder ändert sich keines.
end;

{ TSilentHost }

function TSilentHost.EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
begin
  Result := False;
end;

function TSilentHost.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  Result := nil;
end;

function TSilentHost.AppActive: Boolean;
begin
  Result := False;
end;

function TSilentHost.DebuggerRunning: Boolean;
begin
  Result := False;
end;

procedure TSilentHost.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
begin
  // Ohne IDE kein Menü.
end;

{ TSilentTime }

function TSilentTime.Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
  const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
begin
  AItem := Default(TAtlasTrackerWorkItem);
  Result := TAtlasTimeDecision.Later;
end;

function TSilentTime.ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
  out AIndex: Integer): TAtlasTimeListAction;
begin
  AIndex := -1;
  Result := TAtlasTimeListAction.Close;
end;

{ TSilentPrompts }

function TSilentPrompts.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.ConfirmRisk(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TSilentPrompts.Inform(const AText: string);
begin
  // Ohne Fenster kein Hinweis.
end;

procedure TSilentPrompts.Warn(const AText: string);
begin
  // Ohne Fenster keine Warnung.
end;

function TSilentPrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string):
  Boolean;
begin
  Result := False;
end;

function TSilentPrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

{ TAtlasTrackerViews }

constructor TAtlasTrackerViews.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasTrackerViews.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TAtlasTrackerViews.Use(const AWindows: TAtlasTrackerWindows);
begin
  FLock.Enter;
  try
    FWindows := AWindows;
  finally
    FLock.Leave;
  end;
end;

function TAtlasTrackerViews.Board: IAtlasBoardWindow;
begin
  Result := FWindows.Board;
end;

function TAtlasTrackerViews.BoardView: IAtlasBoardView;
begin
  Result := nil;
  if FWindows.Board <> nil then
  begin
    Result := FWindows.Board.View;
  end;
end;

function TAtlasTrackerViews.Flow: IAtlasFlowWindow;
begin
  Result := FWindows.Flow;
end;

function TAtlasTrackerViews.FlowView: IAtlasFlowView;
begin
  Result := nil;
  if FWindows.Flow <> nil then
  begin
    Result := FWindows.Flow.View;
  end;
end;

function TAtlasTrackerViews.Prompts: IAtlasTrackerPrompts;
begin
  Result := FWindows.Prompts;
  if Result = nil then
  begin
    Result := TSilentPrompts.Create;
  end;
end;

function TAtlasTrackerViews.Host: IAtlasTrackerHost;
begin
  Result := FWindows.Host;
  if Result = nil then
  begin
    Result := TSilentHost.Create;
  end;
end;

function TAtlasTrackerViews.Time: IAtlasTimeDialogs;
begin
  Result := FWindows.Time;
  if Result = nil then
  begin
    Result := TSilentTime.Create;
  end;
end;

function TAtlasTrackerViews.Workflow: IAtlasWorkflowDialogs;
begin
  Result := FWindows.Workflow;
  if Result = nil then
  begin
    Result := TSilentWorkflow.Create;
  end;
end;

function TAtlasTrackerViews.Links: IAtlasLinkDialogs;
begin
  Result := FWindows.Links;
  if Result = nil then
  begin
    Result := TSilentLinks.Create;
  end;
end;

function TAtlasTrackerViews.Tags: IAtlasTagDialogs;
begin
  Result := FWindows.Tags;
  if Result = nil then
  begin
    Result := TSilentTags.Create;
  end;
end;

function TAtlasTrackerViews.Attach: IAtlasAttachDialogs;
begin
  Result := FWindows.Attach;
  if Result = nil then
  begin
    Result := TSilentAttach.Create;
  end;
end;

function TAtlasTrackerViews.Review: IAtlasReviewDialogs;
begin
  Result := FWindows.Review;
  if Result = nil then
  begin
    Result := TSilentReview.Create;
  end;
end;

function TAtlasTrackerViews.Finish: IAtlasFinishDialogs;
begin
  Result := FWindows.Finish;
  if Result = nil then
  begin
    Result := TSilentFinish.Create;
  end;
end;

function TAtlasTrackerViews.Bulk: IAtlasBulkDialogs;
begin
  Result := FWindows.Bulk;
  if Result = nil then
  begin
    Result := TSilentBulk.Create;
  end;
end;

function TAtlasTrackerViews.NewIssue: IAtlasNewIssueDialogs;
begin
  Result := FWindows.NewIssue;
  if Result = nil then
  begin
    Result := TSilentNewIssue.Create;
  end;
end;

function TAtlasTrackerViews.NewIssueEditor: IAtlasNewIssueEditor;
begin
  Result := FWindows.NewIssueEditor;
  if Result = nil then
  begin
    Result := TSilentNewIssueEditor.Create;
  end;
end;

function TAtlasTrackerViews.Issue: IAtlasIssueWindow;
begin
  Result := FWindows.Issue;
  if Result = nil then
  begin
    Result := TSilentIssueWindow.Create;
  end;
end;

function TAtlasTrackerViews.IssueView: IAtlasIssueView;
begin
  Result := Issue.Existing;
end;

function TAtlasTrackerViews.Registered(const AIID: TGUID): TArray<IInterface>;
var
  mRegistry: IAtlasModuleRegistry;
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mRegistry := nil;
  mServices := Services;
  if Assigned(mServices.Registry) then
  begin
    mRegistry := mServices.Registry();
  end;
  if mRegistry <> nil then
  begin
    Result := mRegistry.FindAll(AIID);
  end;
end;

procedure TAtlasTrackerViews.KnownErrorsChanged;
var
  mItem: IInterface;
  mView: IAtlasKnownErrorsView;
begin
  for mItem in Registered(IAtlasKnownErrorsView) do
  begin
    if Supports(mItem, IAtlasKnownErrorsView, mView) then
    begin
      mView.KnownErrorsChanged;
    end;
  end;
end;

function TAtlasTrackerViews.Services: TAtlasTrackerServices;
begin
  FLock.Enter;
  try
    Result := FWindows.Services;
  finally
    FLock.Leave;
  end;
end;

function TAtlasTrackerViews.Notice: IAtlasNoticeView;
begin
  Result := FWindows.Notice;
  if Result = nil then
  begin
    Result := TSilentNotice.Create;
  end;
end;

function TAtlasTrackerViews.Versions: IAtlasTrackerVersionDialogs;
begin
  Result := FWindows.Versions;
  if Result = nil then
  begin
    Result := TSilentVersions.Create;
  end;
end;

end.
