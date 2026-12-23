/// <summary>Gemeinsames der Tests zur Steuerung des Fensters „Atlas-Issue“: Fenster und Inhalt im Speicher.</summary>
unit Atlas.IDE.Tracker.Issues.IssueView.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

type
  /// <summary>Reiter „Entwicklung“, der nur seine Ereignisse behält.</summary>
  TFakeDevelopmentView = class(TInterfacedObject, IAtlasIssueDevelopmentView)
  strict private
    /// <summary>Ereignisse der Steuerung.</summary>
    FEvents: TAtlasIssueDevelopmentEvents;
  public
    /// <inheritdoc/>
    procedure ShowLoading;
    /// <inheritdoc/>
    procedure ShowNote(const AText: string);
    /// <inheritdoc/>
    procedure ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment; const ATrackerNote, AVcsNote: string);
    /// <inheritdoc/>
    procedure ShowDiff(const ATitle: string; const ALines: TArray<string>);
    /// <inheritdoc/>
    function GetDevelopment: TAtlasIssueDevelopment;
    /// <inheritdoc/>
    function GetHasDevelopment: Boolean;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueDevelopmentEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueDevelopmentEvents);
  end;

  /// <summary>Inhalt des Fensters: merkt sich Zustand, Schalter, Sperren, Stern, Auswahl, Entwürfe und
  /// Fehler.</summary>
  TFakeIssueView = class(TInterfacedObject, IAtlasIssueView)
  private
    /// <summary>Gezeigtes Issue und Sperren.</summary>
    FState: TAtlasIssueViewState;
    /// <summary>Gesetzte Schalter.</summary>
    FFlags: TAtlasIssueFlags;
    /// <summary>Ereignisse der Steuerung.</summary>
    FEvents: TAtlasIssueViewEvents;
    /// <summary>Texte aus AddCommentDraft.</summary>
    FDrafts: string;
    /// <summary>Texte aus ShowError.</summary>
    FErrors: string;
    /// <summary>Auswahl aus BindComment.</summary>
    FAudience: IAtlasAudienceChoice;
    /// <summary>Editor aus BindComment.</summary>
    FAssist: IAtlasCommentAssist;
    /// <summary>Text im Kommentarfeld.</summary>
    FCommentText: string;
    /// <summary>Gespeicherter Entwurf des nächsten Issues.</summary>
    FStoredDraft: string;
    /// <summary>Reiter „Entwicklung“.</summary>
    FDevelopment: IAtlasIssueDevelopmentView;
  public
    /// <inheritdoc/>
    procedure ShowEmpty;
    /// <inheritdoc/>
    procedure ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
      ACommentsOff: Boolean);
    /// <inheritdoc/>
    procedure SetAnchor(AAnchor: TDateTime);
    /// <inheritdoc/>
    procedure ShowError(const AText: string; AFix: TAtlasIssueFix);
    /// <inheritdoc/>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <inheritdoc/>
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    /// <inheritdoc/>
    procedure CommentDone(const AError: string);
    /// <inheritdoc/>
    procedure BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
    /// <inheritdoc/>
    procedure AddCommentDraft(const ADraft: string);
    /// <inheritdoc/>
    function HasCommentText: Boolean;
    /// <inheritdoc/>
    procedure ReplaceDescription(const AText: string);
    /// <inheritdoc/>
    function ChecklistView: IAtlasIssueChecklistView;
    /// <inheritdoc/>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasIssueLocks);
    /// <inheritdoc/>
    procedure SetStar(const AStar: TAtlasTrackerStarState);
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <inheritdoc/>
    function DevelopmentActive: Boolean;
    /// <inheritdoc/>
    procedure SelectTab(ADevelopment: Boolean);
    /// <inheritdoc/>
    function DevelopmentView: IAtlasIssueDevelopmentView;
    /// <inheritdoc/>
    function GetState: TAtlasIssueViewState;
    /// <inheritdoc/>
    function GetFlags: TAtlasIssueFlags;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueViewEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueViewEvents);
    /// <summary>Texte aus AddCommentDraft, mit „|“ getrennt.</summary>
    property Drafts: string read FDrafts;
    /// <summary>Texte aus ShowError, mit „|“ getrennt.</summary>
    property Errors: string read FErrors;
    /// <summary>Auswahl aus BindComment, wer den Kommentar sieht; nil ohne.</summary>
    property Audience: IAtlasAudienceChoice read FAudience;
    /// <summary>Text im Kommentarfeld; leert sich wie im Fenster, wenn er gesendet ist oder ein Feld mit Editor neu
    /// gebunden wird.</summary>
    property CommentText: string read FCommentText write FCommentText;
    /// <summary>Gespeicherter Entwurf des nächsten Issues: Ein Feld mit Editor zeigt ihn, sobald es gebunden ist.
    /// </summary>
    property StoredDraft: string read FStoredDraft write FStoredDraft;
  end;

  /// <summary>Offenes Fenster „Atlas-Issue“ mit festem Inhalt.</summary>
  TFakeIssueWindow = class(TInterfacedObject, IAtlasIssueWindow)
  private
    /// <summary>Der Inhalt.</summary>
    FView: IAtlasIssueView;
    /// <summary>Meldung des Inhalts aus Prepare; nil ohne und nach dem ersten Zeigen.</summary>
    FOnView: TProc<IAtlasIssueView>;
  public
    /// <summary>Fenster mit dem Inhalt AView.</summary>
    constructor Create(const AView: IAtlasIssueView);
    /// <inheritdoc/>
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Show: IAtlasIssueView;
    /// <inheritdoc/>
    function Existing: IAtlasIssueView;
  end;

/// <summary>Öffnet das Fenster „Atlas-Issue“ mit dem Inhalt AView; TAtlasTrackerViews.Use mit leeren Fenstern schließt
/// es wieder.</summary>
procedure UseIssueView(const AView: IAtlasIssueView);

implementation

uses
  Atlas.IDE.Tracker.Issues.Views;

procedure UseIssueView(const AView: IAtlasIssueView);
var
  mWindows: TAtlasTrackerWindows;
begin
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(AView);
  TAtlasTrackerViews.Use(mWindows);
end;

{ TFakeDevelopmentView }

procedure TFakeDevelopmentView.ShowLoading;
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeDevelopmentView.ShowNote(const AText: string);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeDevelopmentView.ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment; const ATrackerNote,
  AVcsNote: string);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeDevelopmentView.ShowDiff(const ATitle: string; const ALines: TArray<string>);
begin
  // ohne Bedeutung für die Steuerung
end;

function TFakeDevelopmentView.GetDevelopment: TAtlasIssueDevelopment;
begin
  Result := Default(TAtlasIssueDevelopment);
end;

function TFakeDevelopmentView.GetHasDevelopment: Boolean;
begin
  Result := False;
end;

function TFakeDevelopmentView.GetEvents: TAtlasIssueDevelopmentEvents;
begin
  Result := FEvents;
end;

procedure TFakeDevelopmentView.SetEvents(const AEvents: TAtlasIssueDevelopmentEvents);
begin
  FEvents := AEvents;
end;

{ TFakeIssueView }

procedure TFakeIssueView.ShowEmpty;
begin
  FState := Default(TAtlasIssueViewState);
end;

procedure TFakeIssueView.ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
  ACommentsOff: Boolean);
begin
  FState.Details := ADetails;
  FState.HasDetails := True;
end;

procedure TFakeIssueView.SetAnchor(AAnchor: TDateTime);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeIssueView.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
  FErrors := FErrors + AText + '|';
end;

function TFakeIssueView.SetImage(const AUrl: string; const AData: TBytes): Boolean;
begin
  Result := False;
end;

procedure TFakeIssueView.SetHistory(ACanBack, ACanForward: Boolean);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeIssueView.ShowSummary(const AShown: TAtlasIssueSummaryShown);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeIssueView.CommentDone(const AError: string);
begin
  SetFlag(TAtlasIssueFlag.CommentSending, False);
  if AError = '' then
  begin
    FCommentText := '';
  end;
end;

procedure TFakeIssueView.BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
begin
  if FAssist <> nil then
  begin
    FCommentText := '';
  end;
  FAssist := AAssist;
  FAudience := AAudience;
  if (AAssist <> nil) and (FStoredDraft <> '') then
  begin
    FCommentText := FStoredDraft;
    FStoredDraft := '';
  end;
end;

function TFakeIssueView.HasCommentText: Boolean;
begin
  Result := FCommentText <> '';
end;

procedure TFakeIssueView.AddCommentDraft(const ADraft: string);
begin
  FDrafts := FDrafts + ADraft + '|';
end;

procedure TFakeIssueView.ReplaceDescription(const AText: string);
begin
  FState.Details.Description := AText;
end;

function TFakeIssueView.ChecklistView: IAtlasIssueChecklistView;
begin
  // ohne Bedeutung für die Steuerung
  Result := nil;
end;

procedure TFakeIssueView.SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
begin
  if AValue then
  begin
    Include(FFlags, AFlag);
  end
  else
  begin
    Exclude(FFlags, AFlag);
  end;
end;

procedure TFakeIssueView.SetLocks(const ALocks: TAtlasIssueLocks);
begin
  FState.Locks := ALocks;
end;

procedure TFakeIssueView.SetStar(const AStar: TAtlasTrackerStarState);
begin
  FState.Star := AStar;
end;

procedure TFakeIssueView.SetRules(const ARules: IAtlasIssueViewRules);
begin
  // ohne Bedeutung für die Steuerung
end;

function TFakeIssueView.DevelopmentActive: Boolean;
begin
  Result := False;
end;

procedure TFakeIssueView.SelectTab(ADevelopment: Boolean);
begin
  // ohne Bedeutung für die Steuerung
end;

function TFakeIssueView.DevelopmentView: IAtlasIssueDevelopmentView;
begin
  if FDevelopment = nil then
  begin
    FDevelopment := TFakeDevelopmentView.Create;
  end;
  Result := FDevelopment;
end;

function TFakeIssueView.GetState: TAtlasIssueViewState;
begin
  Result := FState;
end;

function TFakeIssueView.GetFlags: TAtlasIssueFlags;
begin
  Result := FFlags;
end;

function TFakeIssueView.GetEvents: TAtlasIssueViewEvents;
begin
  Result := FEvents;
end;

procedure TFakeIssueView.SetEvents(const AEvents: TAtlasIssueViewEvents);
begin
  FEvents := AEvents;
end;

{ TFakeIssueWindow }

constructor TFakeIssueWindow.Create(const AView: IAtlasIssueView);
begin
  inherited Create;
  FView := AView;
end;

procedure TFakeIssueWindow.Prepare(const AOnView: TProc<IAtlasIssueView>);
begin
  FOnView := AOnView;
end;

procedure TFakeIssueWindow.Release;
begin
  FOnView := nil;
end;

function TFakeIssueWindow.Show: IAtlasIssueView;
var
  mOnView: TProc<IAtlasIssueView>;
begin
  // Wie das echte: Das erste Zeigen legt den Inhalt an und meldet ihn.
  mOnView := FOnView;
  FOnView := nil;
  if Assigned(mOnView) then
  begin
    mOnView(FView);
  end;
  Result := FView;
end;

function TFakeIssueWindow.Existing: IAtlasIssueView;
begin
  Result := FView;
end;

end.
