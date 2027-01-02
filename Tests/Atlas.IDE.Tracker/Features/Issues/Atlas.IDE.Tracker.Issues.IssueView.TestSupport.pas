/// <summary>Gemeinsames der Tests zur Steuerung des Fensters „Atlas-Issue“: Fenster und Inhalt im Speicher.</summary>
unit Atlas.IDE.Tracker.Issues.IssueView.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Inhalt des Fensters: merkt sich Zustand, Schalter, Sperren, Stern, Auswahl, Reiter, Kommentarfeld,
  /// Hinweise und Entwürfe.</summary>
  TFakeIssueView = class(TInterfacedObject, IAtlasIssueView)
  private
    /// <summary>Gesetzte Schalter.</summary>
    FFlags: TAtlasIssueFlags;
    /// <summary>Ereignisse der Steuerung.</summary>
    FEvents: TAtlasIssueViewEvents;
    /// <summary>Texte aus AddCommentDraft.</summary>
    FDrafts: string;
    /// <summary>Auswahl aus BindComment.</summary>
    FAudience: IAtlasAudienceChoice;
    /// <summary>Gespeicherter Entwurf des nächsten Issues.</summary>
    FStoredDraft: string;
    /// <summary>Text im Kommentarfeld.</summary>
    FMemo: string;
    /// <summary>Gebundene Hilfe des Kommentarfelds; nil ohne.</summary>
    FAssist: IAtlasCommentAssist;
    /// <summary>Teilansichten.</summary>
    FParts: TAtlasIssueViewParts;
    /// <summary>Gewählter Reiter.</summary>
    FTab: TAtlasIssueTab;
  public
    /// <summary>Gezeigtes Issue und Sperren; ShowDetails und SetLocks setzen sie.</summary>
    State: TAtlasIssueViewState;
    /// <summary>Texte aus ShowError.</summary>
    Notices: TArray<string>;
    /// <summary>Teilansichten AParts einsetzen; ohne diesen Aufruf fehlen alle.</summary>
    procedure UseParts(const AParts: TAtlasIssueViewParts);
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
    procedure ReplaceText(const AField, AText: string);
    /// <inheritdoc/>
    function Parts: TAtlasIssueViewParts; virtual;
    /// <inheritdoc/>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasIssueLocks);
    /// <inheritdoc/>
    procedure SetStar(const AStar: TAtlasTrackerStarState);
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <inheritdoc/>
    function ActiveTab: TAtlasIssueTab;
    /// <inheritdoc/>
    procedure SelectTab(ATab: TAtlasIssueTab);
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
    /// <summary>Auswahl aus BindComment, wer den Kommentar sieht; nil ohne.</summary>
    property Audience: IAtlasAudienceChoice read FAudience;
    /// <summary>Text im Kommentarfeld; leert sich wie im Fenster, wenn er gesendet ist oder ein Feld mit Editor neu
    /// gebunden wird.</summary>
    property Memo: string read FMemo write FMemo;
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
    /// <summary>Geschlossen, der Inhalt besteht weiter.</summary>
    FClosed: Boolean;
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
    /// <inheritdoc/>
    function IsOpen: Boolean;
    /// <summary>Wie das Schließen durch den Benutzer: Der Inhalt bleibt.</summary>
    property Closed: Boolean read FClosed write FClosed;
  end;

/// <summary>Öffnet das Fenster „Atlas-Issue“ mit dem Inhalt AView; TTrackerTestEnvironment.Use mit leeren
/// Fenstern schließt es wieder.</summary>
procedure UseIssueView(const AView: IAtlasIssueView);

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

procedure UseIssueView(const AView: IAtlasIssueView);
var
  mWindows: TAtlasTrackerWindows;
begin
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(AView);
  TTrackerTestEnvironment.Use(mWindows);
end;

{ TFakeIssueView }

procedure TFakeIssueView.UseParts(const AParts: TAtlasIssueViewParts);
begin
  FParts := AParts;
end;

procedure TFakeIssueView.ShowEmpty;
begin
  State := Default(TAtlasIssueViewState);
end;

procedure TFakeIssueView.ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
  ACommentsOff: Boolean);
begin
  State.Details := ADetails;
  State.HasDetails := True;
  State.Stale := AStale;
end;

procedure TFakeIssueView.SetAnchor(AAnchor: TDateTime);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeIssueView.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
  Notices := Notices + [AText];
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
    FMemo := '';
  end;
end;

procedure TFakeIssueView.BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
var
  mText: string;
  mSaved: TDateTime;
begin
  // Wie das Fenster: Lösen speichert den getippten Text und leert das Feld, Binden setzt den Entwurf ein.
  if FAssist <> nil then
  begin
    if FMemo <> '' then
    begin
      FAssist.SaveDraft(FMemo, TAtlasAudienceChoices.AudienceOf(FAudience).Group);
    end;
    FMemo := '';
  end;
  FAssist := AAssist;
  FAudience := AAudience;
  if (FAssist <> nil) and FAssist.LoadDraft(mText, mSaved) then
  begin
    FMemo := mText;
    if FAudience <> nil then
    begin
      FAudience.HoldGroup(FAssist.DraftGroup);
    end;
  end;
  if (FAssist <> nil) and (FStoredDraft <> '') then
  begin
    FMemo := FStoredDraft;
    FStoredDraft := '';
  end;
end;

function TFakeIssueView.HasCommentText: Boolean;
begin
  Result := FMemo <> '';
end;

procedure TFakeIssueView.AddCommentDraft(const ADraft: string);
begin
  FDrafts := FDrafts + ADraft + '|';
  FMemo := FMemo + ADraft;
end;

procedure TFakeIssueView.ReplaceText(const AField, AText: string);
begin
  if AField = '' then
  begin
    State.Details.Description := AText;
  end
  else
  begin
    State.Details.TextFields := TAtlasTrackerTextField.Replaced(State.Details.TextFields, AField, AText);
  end;
end;

function TFakeIssueView.Parts: TAtlasIssueViewParts;
begin
  Result := FParts;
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
  State.Locks := ALocks;
end;

procedure TFakeIssueView.SetStar(const AStar: TAtlasTrackerStarState);
begin
  State.Star := AStar;
end;

procedure TFakeIssueView.SetRules(const ARules: IAtlasIssueViewRules);
begin
  // ohne Bedeutung für die Steuerung
end;

function TFakeIssueView.ActiveTab: TAtlasIssueTab;
const
  cSwitches: array[TAtlasIssueTab] of TAtlasIssueFlags = ([], [TAtlasIssueFlag.Development],
    [TAtlasIssueFlag.History]);
begin
  // Wie im Fenster: Ein abgeschalteter Reiter ist nicht gewählt.
  Result := FTab;
  if FFlags * cSwitches[Result] <> cSwitches[Result] then
  begin
    Result := TAtlasIssueTab.Details;
  end;
end;

procedure TFakeIssueView.SelectTab(ATab: TAtlasIssueTab);
begin
  FTab := ATab;
end;

function TFakeIssueView.GetState: TAtlasIssueViewState;
begin
  Result := State;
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

function TFakeIssueWindow.IsOpen: Boolean;
begin
  Result := (FView <> nil) and not FClosed;
end;

end.
