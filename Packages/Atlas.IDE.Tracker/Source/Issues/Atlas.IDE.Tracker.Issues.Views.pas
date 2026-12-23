/// <summary>Fenster des Trackers für die Steuerung; ohne Fenster liefern die Abfragen nil.</summary>
/// <remarks>
/// Fenster des Trackers für die Steuerung (#3093): Die Shell legt sie in Hosting an und setzt sie beim Anmelden
/// über Use, beim Abmelden leert sie sie wieder. Ohne Fenster (Tests, Server) liefern die Abfragen nil.</remarks>
unit Atlas.IDE.Tracker.Issues.Views;

interface

uses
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
  Atlas.IDE.Tracker.Issues.Contract.VersionsView;

type
  /// <summary>Fenster des Trackers; nil = keins.</summary>
  TAtlasTrackerWindows = record
    Board: IAtlasBoardWindow;
    Flow: IAtlasFlowWindow;
    /// <summary>Rückfragen und Zwischenablage; nil = stille Fassung (antwortet „Nein“, kopiert nichts).</summary>
    Prompts: IAtlasTrackerPrompts;
    /// <summary>Takt, Zustand der IDE und Kontextmenüs; nil = still (kein Takt, nichts vorn, kein Menü).
    /// </summary>
    Host: IAtlasTrackerHost;
    /// <summary>Dialoge der Zeiterfassung; nil = still (Später bzw. Schließen).</summary>
    Time: IAtlasTimeDialogs;
    /// <summary>Dialoge von Beginnen und Beenden; nil = still (Abbrechen).</summary>
    Workflow: IAtlasWorkflowDialogs;
    /// <summary>Dialoge zu Verknüpfungen, Unteraufgaben und Sprint; nil = still (Abbrechen).</summary>
    Links: IAtlasLinkDialogs;
    /// <summary>Dialog „Tag setzen“ (#3803); nil = still (abgebrochen).</summary>
    Tags: IAtlasTagDialogs;
    /// <summary>Dialog „An Issue anhängen …“ und Zwischenablage; nil = still (Abbrechen, nichts kopiert).</summary>
    Attach: IAtlasAttachDialogs;
    /// <summary>Dialog „Prüfen“ (#2126); nil = still (kein Dialog).</summary>
    Review: IAtlasReviewDialogs;
    /// <summary>Dialog der Prüfung beim Beenden (#2053); nil = still (kein Dialog, Beenden ohne Prüfung).</summary>
    Finish: IAtlasFinishDialogs;
    /// <summary>Dialog „Befehl auf mehrere Issues“ (#3804); nil = still (nichts angewendet).</summary>
    Bulk: IAtlasBulkDialogs;
    /// <summary>Dialog „Issue anlegen“ (#1268); nil = still (abgebrochen).</summary>
    NewIssue: IAtlasNewIssueDialogs;
    /// <summary>Editor für „Issue anlegen“; nil = still (kein Editor, nichts geschrieben).</summary>
    NewIssueEditor: IAtlasNewIssueEditor;
    /// <summary>Fenster „Atlas-Issue“; nil = still (kein Fenster, kein Inhalt).</summary>
    Issue: IAtlasIssueWindow;
    /// <summary>Dienste von Base (KI, Projektgruppe, …); leere Felder ohne.</summary>
    Services: TAtlasTrackerServices;
    /// <summary>Einblendung der Issue-Meldungen; nil = still (keine Einblendung, IDE nicht minimiert).</summary>
    Notice: IAtlasNoticeView;
    /// <summary>Dialog „Offene Issues verschieben“; nil = still (Abbrechen).</summary>
    Versions: IAtlasTrackerVersionDialogs;
  end;

  TAtlasTrackerViews = class
  private class var
    FWindows: TAtlasTrackerWindows;
  public
    /// <summary>Fenster setzen (Shell beim Anmelden) bzw. mit Default(TAtlasTrackerWindows) leeren.</summary>
    class procedure Use(const AWindows: TAtlasTrackerWindows); static;
    /// <summary>Fenster „Atlas-Board“; nil ohne.</summary>
    class function Board: IAtlasBoardWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Board“, falls es existiert; nil ohne Fenster.</summary>
    class function BoardView: IAtlasBoardView; static;
    /// <summary>Fenster „Atlas-Ablauf“; nil ohne.</summary>
    class function Flow: IAtlasFlowWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Ablauf“, falls es existiert; nil ohne Fenster.</summary>
    class function FlowView: IAtlasFlowView; static;
    /// <summary>Rückfragen und Zwischenablage; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Prompts: IAtlasTrackerPrompts; static;
    /// <summary>Alle unter AIID in der Registry von Base bereitgestellten Objekte; leer ohne Registry.</summary>
    class function Registered(const AIID: TGUID): TArray<IInterface>; static;
    /// <summary>Treffer oder Rechte der bekannten Fehler (#2460) sind neu: allen Ansichten (Debugger) melden.</summary>
    class procedure KnownErrorsChanged; static;
    /// <summary>Takt, Zustand der IDE und Kontextmenüs; ohne IDE die stille Fassung (nie nil).</summary>
    class function Host: IAtlasTrackerHost; static;
    /// <summary>Dialoge der Zeiterfassung; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Time: IAtlasTimeDialogs; static;
    /// <summary>Dialoge von Beginnen und Beenden; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Workflow: IAtlasWorkflowDialogs; static;
    /// <summary>Dialoge zu Verknüpfungen, Unteraufgaben und Sprint; ohne Fenster die stille Fassung (nie nil).
    /// </summary>
    class function Links: IAtlasLinkDialogs; static;
    /// <summary>Dialog „Tag setzen“; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Tags: IAtlasTagDialogs; static;
    /// <summary>Dialog „An Issue anhängen …“; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Attach: IAtlasAttachDialogs; static;
    /// <summary>Dialog „Prüfen“; ohne Fenster die stille Fassung (nie nil, Open liefert nil).</summary>
    class function Review: IAtlasReviewDialogs; static;
    /// <summary>Dialog der Prüfung beim Beenden; ohne Fenster die stille Fassung (nie nil, Open liefert nil).
    /// </summary>
    class function Finish: IAtlasFinishDialogs; static;
    /// <summary>Dialog „Befehl auf mehrere Issues“; ohne Fenster die stille Fassung (nie nil, alles bleibt
    /// ausgewählt).</summary>
    class function Bulk: IAtlasBulkDialogs; static;
    /// <summary>Dialog „Issue anlegen“; ohne Fenster die stille Fassung (nie nil).</summary>
    class function NewIssue: IAtlasNewIssueDialogs; static;
    /// <summary>Editor für „Issue anlegen“; ohne IDE die stille Fassung (nie nil).</summary>
    class function NewIssueEditor: IAtlasNewIssueEditor; static;
    /// <summary>Fenster „Atlas-Issue“; ohne IDE die stille Fassung (nie nil).</summary>
    class function Issue: IAtlasIssueWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Issue“, falls es existiert; nil ohne Fenster.</summary>
    class function IssueView: IAtlasIssueView; static;
    /// <summary>Dienste von Base; ohne Anmeldung leer.</summary>
    class function Services: TAtlasTrackerServices; static;
    /// <summary>Einblendung der Issue-Meldungen; ohne IDE die stille Fassung (nie nil).</summary>
    class function Notice: IAtlasNoticeView; static;
    /// <summary>Dialog „Offene Issues verschieben“; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Versions: IAtlasTrackerVersionDialogs; static;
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
    function LinkIssue(const AKey, AProvider: string; out AKind: TAtlasTrackerLinkKind;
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

function TSilentLinks.LinkIssue(const AKey, AProvider: string; out AKind: TAtlasTrackerLinkKind;
  out AOtherKey: string): Boolean;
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

class procedure TAtlasTrackerViews.Use(const AWindows: TAtlasTrackerWindows);
begin
  FWindows := AWindows;
end;

class function TAtlasTrackerViews.Board: IAtlasBoardWindow;
begin
  Result := FWindows.Board;
end;

class function TAtlasTrackerViews.BoardView: IAtlasBoardView;
begin
  Result := nil;
  if FWindows.Board <> nil then
  begin
    Result := FWindows.Board.View;
  end;
end;

class function TAtlasTrackerViews.Flow: IAtlasFlowWindow;
begin
  Result := FWindows.Flow;
end;

class function TAtlasTrackerViews.FlowView: IAtlasFlowView;
begin
  Result := nil;
  if FWindows.Flow <> nil then
  begin
    Result := FWindows.Flow.View;
  end;
end;

class function TAtlasTrackerViews.Prompts: IAtlasTrackerPrompts;
begin
  Result := FWindows.Prompts;
  if Result = nil then
  begin
    Result := TSilentPrompts.Create;
  end;
end;

class function TAtlasTrackerViews.Host: IAtlasTrackerHost;
begin
  Result := FWindows.Host;
  if Result = nil then
  begin
    Result := TSilentHost.Create;
  end;
end;

class function TAtlasTrackerViews.Time: IAtlasTimeDialogs;
begin
  Result := FWindows.Time;
  if Result = nil then
  begin
    Result := TSilentTime.Create;
  end;
end;

class function TAtlasTrackerViews.Workflow: IAtlasWorkflowDialogs;
begin
  Result := FWindows.Workflow;
  if Result = nil then
  begin
    Result := TSilentWorkflow.Create;
  end;
end;

class function TAtlasTrackerViews.Links: IAtlasLinkDialogs;
begin
  Result := FWindows.Links;
  if Result = nil then
  begin
    Result := TSilentLinks.Create;
  end;
end;

class function TAtlasTrackerViews.Tags: IAtlasTagDialogs;
begin
  Result := FWindows.Tags;
  if Result = nil then
  begin
    Result := TSilentTags.Create;
  end;
end;

class function TAtlasTrackerViews.Attach: IAtlasAttachDialogs;
begin
  Result := FWindows.Attach;
  if Result = nil then
  begin
    Result := TSilentAttach.Create;
  end;
end;

class function TAtlasTrackerViews.Review: IAtlasReviewDialogs;
begin
  Result := FWindows.Review;
  if Result = nil then
  begin
    Result := TSilentReview.Create;
  end;
end;

class function TAtlasTrackerViews.Finish: IAtlasFinishDialogs;
begin
  Result := FWindows.Finish;
  if Result = nil then
  begin
    Result := TSilentFinish.Create;
  end;
end;

class function TAtlasTrackerViews.Bulk: IAtlasBulkDialogs;
begin
  Result := FWindows.Bulk;
  if Result = nil then
  begin
    Result := TSilentBulk.Create;
  end;
end;

class function TAtlasTrackerViews.NewIssue: IAtlasNewIssueDialogs;
begin
  Result := FWindows.NewIssue;
  if Result = nil then
  begin
    Result := TSilentNewIssue.Create;
  end;
end;

class function TAtlasTrackerViews.NewIssueEditor: IAtlasNewIssueEditor;
begin
  Result := FWindows.NewIssueEditor;
  if Result = nil then
  begin
    Result := TSilentNewIssueEditor.Create;
  end;
end;

class function TAtlasTrackerViews.Issue: IAtlasIssueWindow;
begin
  Result := FWindows.Issue;
  if Result = nil then
  begin
    Result := TSilentIssueWindow.Create;
  end;
end;

class function TAtlasTrackerViews.IssueView: IAtlasIssueView;
begin
  Result := Issue.Existing;
end;

class function TAtlasTrackerViews.Registered(const AIID: TGUID): TArray<IInterface>;
var
  mRegistry: IAtlasModuleRegistry;
begin
  Result := nil;
  mRegistry := nil;
  if Assigned(FWindows.Services.Registry) then
  begin
    mRegistry := FWindows.Services.Registry();
  end;
  if mRegistry <> nil then
  begin
    Result := mRegistry.FindAll(AIID);
  end;
end;

class procedure TAtlasTrackerViews.KnownErrorsChanged;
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

class function TAtlasTrackerViews.Services: TAtlasTrackerServices;
begin
  Result := FWindows.Services;
end;

class function TAtlasTrackerViews.Notice: IAtlasNoticeView;
begin
  Result := FWindows.Notice;
  if Result = nil then
  begin
    Result := TSilentNotice.Create;
  end;
end;

class function TAtlasTrackerViews.Versions: IAtlasTrackerVersionDialogs;
begin
  Result := FWindows.Versions;
  if Result = nil then
  begin
    Result := TSilentVersions.Create;
  end;
end;

end.
