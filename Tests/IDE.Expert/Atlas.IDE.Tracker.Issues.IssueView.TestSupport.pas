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
    function StatusText: string;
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
  end;

  /// <summary>Offenes Fenster „Atlas-Issue“ mit festem Inhalt.</summary>
  TFakeIssueWindow = class(TInterfacedObject, IAtlasIssueWindow)
  private
    /// <summary>Der Inhalt.</summary>
    FView: IAtlasIssueView;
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
end;

procedure TFakeIssueView.BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
begin
  FAudience := AAudience;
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

function TFakeIssueView.StatusText: string;
begin
  Result := '';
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
  Result := nil;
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
  // Der Inhalt steht fest.
end;

procedure TFakeIssueWindow.Release;
begin
  // Der Inhalt steht fest.
end;

function TFakeIssueWindow.Show: IAtlasIssueView;
begin
  Result := FView;
end;

function TFakeIssueWindow.Existing: IAtlasIssueView;
begin
  Result := FView;
end;

end.
