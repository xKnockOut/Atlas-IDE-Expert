/// <summary>Stimmen, Personen und Reaktionen im Inhalt des Fensters „Atlas-Issue“ (#2455, #2457).</summary>
/// <remarks>
/// Drei Stellen im Inhalt, reine VCL ohne Open Tools API:
///   (Open) (Major) (▲ 7 Stimmen)     Abzeichen im Kopf des Issues, das der Stimmen zuletzt und anklickbar
///   (AB) Anna Berger · vor 3 Tg.     Kopf eines Kommentars mit seiner Person; ein beschränkter (#2436) beginnt mit
///                                    „🔒 Nur Entwicklung · “ in der Warnfarbe
///   (👍 3) (👀 1) (+)                 Reaktionen unter seinem Text
/// - Gezeigt wird der Zustand des Frames; was erlaubt ist, sagt SetRules.
/// - Ein neuer Stand (ShowVotes, ShowReactions) ändert den Zustand und nur das betroffene Steuerelement. Der nächste
///   Neuaufbau zeigt ihn deshalb auch.
/// - Einen Klick meldet der Teil sofort. Der Empfänger darf dabei Stände und Regeln setzen, aber nicht das Issue neu
///   zeigen: Das gäbe das angeklickte Steuerelement frei.
/// - Nach einem Klick liest die Steuerung das Issue neu, und der Inhalt entsteht neu. Clear merkt sich, welche Leiste
///   den Fokus hatte, RestoreFocus gibt ihn an dieselbe Stelle desselben Issues zurück.
/// - Die Auswahl „＋“ öffnet erst nach dem Klick und gehört diesem Teil, nicht der Zeile: Solange sie offen ist, kann
///   der neu gelesene Stand eintreffen und die Zeile ersetzen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Reactions;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.ReactionsView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.ReactionBar,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Layout;

type
  /// <summary>Zeiger auf den Zustand des Frames.</summary>
  PAtlasIssueViewState = ^TAtlasIssueViewState;

  /// <summary>Reaktionen unter einem Kommentar; „＋“ meldet nur, wo die Auswahl stehen soll.</summary>
  TAtlasIssueCommentReactions = class(TAtlasIssueReactionBar)
  private
    /// <summary>ID des Kommentars.</summary>
    FCommentId: string;
    /// <summary>Empfänger von „＋“.</summary>
    FOnMenu: TProc<TPoint>;
  protected
    /// <inheritdoc/>
    procedure ShowMenu(const APoint: TPoint); override;
  public
    /// <summary>ID des Kommentars beim Tracker.</summary>
    property CommentId: string read FCommentId write FCommentId;
    /// <summary>„＋“ angeklickt: Stelle der Auswahl auf dem Bildschirm.</summary>
    property OnMenu: TProc<TPoint> read FOnMenu write FOnMenu;
  end;

  /// <summary>Stimmen, Personen und Reaktionen; gehört den Abschnitten des Fensters.</summary>
  TAtlasIssueReactionsPart = class(TComponent, IAtlasIssueReactionsView)
  private type
    /// <summary>Leiste mit dem Fokus vor einem Neuaufbau.</summary>
    TKeptFocus = record
      /// <summary>Issue, zu dem sie gehörte (IssueKey).</summary>
      Issue: string;
      /// <summary>Es waren die Abzeichen.</summary>
      OnBadges: Boolean;
      /// <summary>Kommentar der Reaktionen; '' ohne.</summary>
      CommentId: string;
      /// <summary>Schild der Reaktionen, dem die Tasten galten.</summary>
      Mark: TAtlasIssueReactionMark;
    end;
  private
    /// <summary>Ablage der Teile.</summary>
    FLayout: TAtlasIssueLayout;
    /// <summary>Zustand des Frames.</summary>
    FState: PAtlasIssueViewState;
    /// <summary>Führt etwas nach dem laufenden Klick aus.</summary>
    FOnDefer: TProc<TProc>;
    /// <summary>Entscheidungen der Ansicht; nil vor dem ersten Aufbau.</summary>
    FViewRules: IAtlasIssueViewRules;
    /// <summary>Die Tags stehen in ihrer eigenen Zeile (#3803).</summary>
    FTagRow: Boolean;
    /// <summary>Was erlaubt ist.</summary>
    FRules: TAtlasIssueReactionsRules;
    /// <summary>Empfänger der Wünsche.</summary>
    FEvents: TAtlasIssueReactionsEvents;
    /// <summary>Abzeichen im Kopf; nil ohne Inhalt.</summary>
    FBadges: TAtlasIssueBadgeBar;
    /// <summary>Zeile je gezeigtem Kommentar mit ID, verborgen, solange es nichts zu sehen gibt.</summary>
    FBars: TArray<TAtlasIssueCommentReactions>;
    /// <summary>Reaktionen zur Auswahl, aus den Namen der Regeln.</summary>
    FChoice: TArray<TAtlasIssueReactionChip>;
    /// <summary>Hält die Auswahl „＋“; selbst nie zu sehen.</summary>
    FPicker: TAtlasIssueReactionBar;
    /// <summary>Kommentar, zu dem die Auswahl geöffnet wurde.</summary>
    FPickedId: string;
    /// <summary>Issue, zu dem die Steuerelemente gehören (IssueKey).</summary>
    FShownIssue: string;
    /// <summary>Fokus vor dem laufenden Neuaufbau.</summary>
    FKept: TKeptFocus;
    /// <summary>Stelle des Kommentars ACommentId im Zustand; -1 ohne.</summary>
    function CommentIndex(const ACommentId: string): Integer;
    /// <summary>Darf man reagieren?</summary>
    function CanReact: Boolean;
    /// <summary>AReactions mit Zeichen und Personen.</summary>
    function ChipsOf(const AReactions: TArray<TAtlasTrackerReaction>): TArray<TAtlasIssueReactionChip>;
    /// <summary>FChoice aus den Namen der Regeln bilden.</summary>
    procedure UpdateChoice;
    /// <summary>Abzeichen auf der Fläche AColors.Surface zum Zustand setzen, das der Stimmen zuletzt.</summary>
    procedure FillBadges(const AColors: TAtlasColors);
    /// <summary>Zeile ABar zum Zustand setzen, zeigen bzw. verbergen.</summary>
    procedure FillBar(ABar: TAtlasIssueCommentReactions);
    /// <summary>Abzeichen der Stimmen angeklickt.</summary>
    procedure VotesClicked;
    /// <summary>Reaktion AName am Kommentar ACommentId melden, solange er gezeigt wird und man reagieren kann.
    /// </summary>
    procedure React(const ACommentId, AName: string; AOn: Boolean);
    /// <summary>Auswahl zum Kommentar ACommentId nach dem laufenden Klick an der Stelle APoint öffnen.</summary>
    procedure PopupLater(const ACommentId: string; const APoint: TPoint);
  public
    /// <summary>Teil von AOwner; seine Steuerelemente entstehen über ALayout.</summary>
    constructor Create(AOwner: TComponent; ALayout: TAtlasIssueLayout); reintroduce;
    /// <summary>Lässt die Empfänger los.</summary>
    destructor Destroy; override;
    /// <summary>An den Frame anbinden: AState ist sein Zustand (lebt mit ihm), AOnDefer führt etwas nach dem laufenden
    /// Klick aus.</summary>
    procedure Attach(AState: PAtlasIssueViewState; const AOnDefer: TProc<TProc>);
    /// <summary>Der Inhalt wird gleich abgeräumt: Fokus merken und die Steuerelemente loslassen.</summary>
    procedure Clear;
    /// <summary>Der Inhalt steht: den gemerkten Fokus zurückgeben, wenn dasselbe Issue gezeigt wird.</summary>
    procedure RestoreFocus;
    /// <summary>Abzeichen im Kopf anlegen, mit ATagRow ohne die Tags (#3803, sie haben ihre eigene Zeile); beides gilt
    /// bis zum nächsten Aufbau.</summary>
    function AddBadges(const ARules: IAtlasIssueViewRules; ATagRow: Boolean): TAtlasIssueBadgeBar;
    /// <summary>Kopf des Kommentars AComment anlegen, ein beschränkter (#2436) mit Schloss und Gruppen; AMarked:
    /// hervorgehoben (#1271).</summary>
    function AddCommentHead(const AComment: TAtlasTrackerComment; AMarked: Boolean): TControl;
    /// <summary>Reaktionen des Kommentars AComment anlegen; ohne ID (alter Zwischenspeicher) nichts.</summary>
    procedure AddReactions(const AComment: TAtlasTrackerComment);
    /// <summary>Zeile unter dem gezeigten Kommentar ACommentId, auch eine verborgene; nil ohne.</summary>
    function BarOf(const ACommentId: string): TAtlasIssueCommentReactions;
    /// <summary>Auswahl zum Kommentar ACommentId füllen, ohne sie zu zeigen; False, wenn man dort nicht (mehr)
    /// reagieren kann.</summary>
    function PrepareMenu(const ACommentId: string): Boolean;
    /// <summary>Zuletzt gefüllte Auswahl; nil vor PrepareMenu.</summary>
    function Menu: TPopupMenu;
    /// <inheritdoc/>
    procedure SetRules(const ARules: TAtlasIssueReactionsRules);
    /// <inheritdoc/>
    procedure ShowVotes(const AVotes: TAtlasTrackerVotes);
    /// <inheritdoc/>
    procedure ShowReactions(const ACommentId: string; const AReactions: TArray<TAtlasTrackerReaction>);
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueReactionsEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueReactionsEvents);
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Hosting.CommentHead,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  /// <summary>Trennt Name und Zeit im Kopf eines Kommentars.</summary>
  cHeadSeparator = ' · ';

/// <summary>Bezeichnung des Felds AKind im Tooltip; '' für Zeiten.</summary>
function BadgeHint(AKind: TAtlasIssueBadgeKind): string;
begin
  case AKind of
    TAtlasIssueBadgeKind.State:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFieldState);
    TAtlasIssueBadgeKind.Priority:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFieldPriority);
    TAtlasIssueBadgeKind.Kind:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFieldKind);
    TAtlasIssueBadgeKind.Assignee:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFieldAssignee);
    TAtlasIssueBadgeKind.Sprint:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFieldSprint);
    TAtlasIssueBadgeKind.LabelName:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFieldLabel);
  else
    Result := '';
  end;
end;

/// <summary>Text und Tooltip eines Abzeichens; Zeiten relativ zu ANow, Tooltip absolut.</summary>
procedure BadgeText(const ABadge: TAtlasIssueBadge; ANow: TDateTime; out AText, AHint: string);
begin
  AText := ABadge.Text;
  AHint := BadgeHint(ABadge.Kind) + ': ' + ABadge.Text;
  if ABadge.Kind = TAtlasIssueBadgeKind.Created then
  begin
    AText := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewBadgeCreated,
      [TAtlasIssueTimeText.Age(ABadge.Time, ANow)]);
    AHint := TAtlasIssueTimeText.Absolute(ABadge.Time);
  end
  else if ABadge.Kind = TAtlasIssueBadgeKind.Updated then
  begin
    AText := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewBadgeUpdated,
      [TAtlasIssueTimeText.Age(ABadge.Time, ANow)]);
    AHint := TAtlasIssueTimeText.Absolute(ABadge.Time);
  end;
end;

/// <summary>Kann man bei AVotes nach ARules abstimmen?</summary>
function CanVote(const AVotes: TAtlasTrackerVotes; const ARules: TAtlasIssueReactionsRules): Boolean;
begin
  Result := (ARules.VoteLock = '') and AVotes.CanVote;
end;

/// <summary>„▲ 7 Stimmen“.</summary>
function VotesText(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.VotesOne);
  end
  else
  begin
    Result := Format(TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.VotesMany), [ACount]);
  end;
end;

/// <summary>Was ein Klick auf das Abzeichen der Stimmen AVotes tut bzw. warum er ruht.</summary>
function VotesHint(const AVotes: TAtlasTrackerVotes; const ARules: TAtlasIssueReactionsRules): string;
begin
  if AVotes.Mine then
  begin
    Result := TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.OwnIssueHint);
  end
  else if AVotes.OnDuplicate then
  begin
    Result := TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.DuplicateVoteHint);
  end
  else if ARules.VoteLock <> '' then
  begin
    Result := ARules.VoteLock;
  end
  else if AVotes.Own then
  begin
    Result := TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.UnvoteHint);
  end
  else
  begin
    Result := TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.VoteHint);
  end;
end;

/// <summary>Kennung und Seite des Issues ADetails: „#42“ gibt es in jedem Repository.</summary>
function IssueKey(const ADetails: TAtlasTrackerDetails): string;
begin
  Result := ADetails.Key + ' ' + ADetails.Page;
end;

/// <summary>Person zum Kommentar AComment; ohne bekannte (alter Zwischenspeicher) aus dem angezeigten Namen.
/// </summary>
function PersonOf(const AComment: TAtlasTrackerComment): TAtlasTrackerUser;
begin
  Result := AComment.User;
  if Result.Login = '' then
  begin
    Result := TAtlasTrackerUser.Create('', AComment.Author);
  end;
end;

{ TAtlasIssueCommentReactions }

procedure TAtlasIssueCommentReactions.ShowMenu(const APoint: TPoint);
begin
  if Assigned(FOnMenu) then
  begin
    FOnMenu(APoint);
  end;
end;

{ TAtlasIssueReactionsPart }

constructor TAtlasIssueReactionsPart.Create(AOwner: TComponent; ALayout: TAtlasIssueLayout);
begin
  inherited Create(AOwner);
  FLayout := ALayout;
  FPicker := TAtlasIssueReactionBar.Create(Self);
  FPicker.OnToggle :=
    procedure(AName: string; AOn: Boolean)
    begin
      React(FPickedId, AName, AOn);
    end;
end;

destructor TAtlasIssueReactionsPart.Destroy;
begin
  FEvents := Default(TAtlasIssueReactionsEvents);
  FOnDefer := nil;
  inherited Destroy;
end;

procedure TAtlasIssueReactionsPart.Attach(AState: PAtlasIssueViewState; const AOnDefer: TProc<TProc>);
begin
  FState := AState;
  FOnDefer := AOnDefer;
end;

procedure TAtlasIssueReactionsPart.Clear;
var
  mBar: TAtlasIssueCommentReactions;
begin
  FKept := Default(TKeptFocus);
  FKept.Issue := FShownIssue;
  FKept.OnBadges := (FBadges <> nil) and FBadges.Focused;
  for mBar in FBars do
  begin
    if mBar.Focused then
    begin
      FKept.CommentId := mBar.CommentId;
      FKept.Mark := mBar.Mark;
    end;
  end;
  // Freigeben wird sie die Ablage.
  FBadges := nil;
  FBars := nil;
end;

procedure TAtlasIssueReactionsPart.RestoreFocus;
var
  mBar: TAtlasIssueCommentReactions;
  mTarget: TWinControl;
begin
  mTarget := nil;
  if (FBadges <> nil) and (FKept.Issue = FShownIssue) then
  begin
    mBar := BarOf(FKept.CommentId);
    if FKept.OnBadges then
    begin
      mTarget := FBadges;
    end
    else if mBar <> nil then
    begin
      mBar.Select(FKept.Mark);
      mTarget := mBar;
    end;
  end;
  if (mTarget <> nil) and mTarget.TabStop and mTarget.Showing and mTarget.CanFocus then
  begin
    mTarget.SetFocus;
  end;
end;

function TAtlasIssueReactionsPart.CommentIndex(const ACommentId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FState^.Details.Comments) do
  begin
    if (ACommentId <> '') and (FState^.Details.Comments[mIndex].Id = ACommentId) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

function TAtlasIssueReactionsPart.CanReact: Boolean;
begin
  Result := FRules.Shown and (FRules.ReactLock = '');
end;

function TAtlasIssueReactionsPart.BarOf(const ACommentId: string): TAtlasIssueCommentReactions;
var
  mBar: TAtlasIssueCommentReactions;
begin
  Result := nil;
  for mBar in FBars do
  begin
    if mBar.CommentId = ACommentId then
    begin
      Result := mBar;
      Break;
    end;
  end;
end;

function TAtlasIssueReactionsPart.ChipsOf(const AReactions: TArray<TAtlasTrackerReaction>):
  TArray<TAtlasIssueReactionChip>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AReactions));
  for mIndex := 0 to High(AReactions) do
  begin
    Result[mIndex].Name := AReactions[mIndex].Name;
    Result[mIndex].Symbol := FViewRules.ReactionSymbol(AReactions[mIndex].Name);
    Result[mIndex].Hint := FViewRules.ReactionHint(AReactions[mIndex]);
    Result[mIndex].Count := AReactions[mIndex].Count;
    Result[mIndex].Own := AReactions[mIndex].Own;
  end;
end;

procedure TAtlasIssueReactionsPart.UpdateChoice;
var
  mIndex: Integer;
begin
  FChoice := nil;
  SetLength(FChoice, Length(FRules.Names));
  for mIndex := 0 to High(FChoice) do
  begin
    FChoice[mIndex].Name := FRules.Names[mIndex];
    FChoice[mIndex].Symbol := FViewRules.ReactionSymbol(FRules.Names[mIndex]);
  end;
end;

function TAtlasIssueReactionsPart.AddBadges(const ARules: IAtlasIssueViewRules;
  ATagRow: Boolean): TAtlasIssueBadgeBar;
begin
  FViewRules := ARules;
  FTagRow := ATagRow and (FState^.Details.Tags <> nil);
  FShownIssue := IssueKey(FState^.Details);
  UpdateChoice;
  Result := TAtlasIssueBadgeBar.Create(FLayout.Owner);
  FLayout.Place(Result);
  FBadges := Result;
  FillBadges(FLayout.ContentColors);
end;

procedure TAtlasIssueReactionsPart.FillBadges(const AColors: TAtlasColors);
var
  mBadge: TAtlasIssueBadge;
  mTexts, mHints: TArray<string>;
  mText, mHint: string;
  mVotes: TAtlasTrackerVotes;
  mClick: TProc;
begin
  mTexts := nil;
  mHints := nil;
  for mBadge in FViewRules.Badges(FState^.Details) do
  begin
    // Tags stehen in ihrer eigenen Zeile, nicht noch einmal als Abzeichen.
    if not FTagRow or (mBadge.Kind <> TAtlasIssueBadgeKind.LabelName) then
    begin
      BadgeText(mBadge, FState^.Now, mText, mHint);
      mTexts := mTexts + [mText];
      mHints := mHints + [mHint];
    end;
  end;
  mVotes := FState^.Details.Votes;
  // Am eigenen Issue auch ohne Stimmen: Der Tooltip sagt, warum man hier nicht stimmen kann.
  if FRules.Shown and mVotes.Known and ((mVotes.Count > 0) or mVotes.Mine or CanVote(mVotes, FRules)) then
  begin
    mText := VotesText(mVotes.Count);
    mHint := VotesHint(mVotes, FRules);
    mTexts := mTexts + [mText];
    mHints := mHints + [mHint];
    FBadges.SetBadges(mTexts, mHints, AColors);
    mClick := nil;
    if CanVote(mVotes, FRules) then
    begin
      mClick :=
        procedure
        begin
          VotesClicked;
        end;
    end;
    FBadges.SetAction(High(mTexts), mVotes.Own, mClick);
  end
  else
  begin
    FBadges.SetBadges(mTexts, mHints, AColors);
  end;
end;

procedure TAtlasIssueReactionsPart.VotesClicked;
begin
  if Assigned(FEvents.Vote) then
  begin
    FEvents.Vote(not FState^.Details.Votes.Own);
  end;
end;

/// <summary>Anfang der Kopfzeile eines beschränkten Kommentars (#2436): „🔒 Nur Entwicklung · “; '' bei allen anderen.
/// </summary>
function LimitedHead(const AVisibility: TAtlasCommentVisibility): string;
var
  mNames: string;
begin
  Result := '';
  if AVisibility.Limited then
  begin
    mNames := AVisibility.Names;
    if mNames = '' then
    begin
      mNames := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueCommentLimited);
    end;
    Result := TAtlasControlLocks.cLock + ' ' + mNames + cHeadSeparator;
  end;
end;

/// <summary>Erste Zeile des Tooltips dazu: wer den Kommentar sieht; '' ohne Namen.</summary>
function LimitedHint(const AVisibility: TAtlasCommentVisibility): string;
begin
  Result := '';
  if AVisibility.Limited and (AVisibility.Names <> '') then
  begin
    Result := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueCommentVisibleTo, [AVisibility.Names]) + sLineBreak;
  end;
end;

/// <summary>Farbe der Kopfzeile aus AColors: der hervorgehobene Kommentar (AMarked) in der Akzentfarbe, sonst ein
/// beschränkter (ALimited) in der Warnfarbe, alle anderen gedämpft.</summary>
function HeadInk(const AColors: TAtlasColors; ALimited, AMarked: Boolean): TAtlasColor;
begin
  Result := AColors.Muted;
  if ALimited then
  begin
    Result := AColors.Warn;
  end;
  if AMarked then
  begin
    Result := AColors.Accent;
  end;
end;

function TAtlasIssueReactionsPart.AddCommentHead(const AComment: TAtlasTrackerComment; AMarked: Boolean): TControl;
var
  mHead: TAtlasIssueCommentHead;
  mText, mHint: string;
begin
  mText := LimitedHead(AComment.Visibility) + AComment.Author + cHeadSeparator +
    TAtlasIssueTimeText.Age(AComment.Created, FState^.Now);
  // Der Kopf kürzt auf eine Zeile: Der Tooltip nennt auch den Namen.
  mHint := LimitedHint(AComment.Visibility) + AComment.Author;
  if AComment.Created > 0 then
  begin
    mHint := mHint + cHeadSeparator + TAtlasIssueTimeText.Absolute(AComment.Created);
  end;
  mHead := TAtlasIssueCommentHead.Create(FLayout.Owner);
  FLayout.Place(mHead);
  mHead.SetHead(PersonOf(AComment), mText, mHint, FLayout.ContentColors,
    HeadInk(FLayout.ContentColors, AComment.Visibility.Limited, AMarked));
  Result := mHead;
end;

procedure TAtlasIssueReactionsPart.AddReactions(const AComment: TAtlasTrackerComment);
var
  mBar: TAtlasIssueCommentReactions;
  mId: string;
begin
  if AComment.Id = '' then
  begin
    Exit;
  end;
  mId := AComment.Id;
  mBar := TAtlasIssueCommentReactions.Create(FLayout.Owner);
  mBar.Visible := False;
  FLayout.Place(mBar);
  mBar.CommentId := mId;
  mBar.SetChips(nil, FLayout.ContentColors);
  mBar.OnToggle :=
    procedure(AName: string; AOn: Boolean)
    begin
      React(mId, AName, AOn);
    end;
  mBar.OnMenu :=
    procedure(APoint: TPoint)
    begin
      PopupLater(mId, APoint);
    end;
  FBars := FBars + [mBar];
  FillBar(mBar);
end;

procedure TAtlasIssueReactionsPart.FillBar(ABar: TAtlasIssueCommentReactions);
var
  mChips: TArray<TAtlasIssueReactionChip>;
  mIndex: Integer;
begin
  mChips := nil;
  mIndex := CommentIndex(ABar.CommentId);
  if mIndex >= 0 then
  begin
    mChips := ChipsOf(FState^.Details.Comments[mIndex].Reactions);
  end;
  ABar.SetChoice(FChoice, FRules.ReactLock);
  ABar.SetChips(mChips, ABar.Colors);
  // Verbergen statt freigeben: Der neue Stand kann schon im Klick auf diese Zeile kommen.
  ABar.Visible := FRules.Shown and ((Length(mChips) > 0) or (CanReact and (Length(FChoice) > 0)));
end;

procedure TAtlasIssueReactionsPart.React(const ACommentId, AName: string; AOn: Boolean);
begin
  // Die Auswahl kann offen geblieben sein, während ein anderes Issue oder eine Sperre kam.
  if CanReact and (CommentIndex(ACommentId) >= 0) and Assigned(FEvents.React) then
  begin
    FEvents.React(ACommentId, AName, AOn);
  end;
end;

function TAtlasIssueReactionsPart.PrepareMenu(const ACommentId: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := CommentIndex(ACommentId);
  Result := CanReact and (mIndex >= 0) and (FViewRules <> nil);
  if Result then
  begin
    FPickedId := ACommentId;
    FPicker.SetChoice(FChoice, '');
    FPicker.SetChips(ChipsOf(FState^.Details.Comments[mIndex].Reactions), FPicker.Colors);
    FPicker.PrepareMenu;
  end;
end;

function TAtlasIssueReactionsPart.Menu: TPopupMenu;
begin
  Result := FPicker.Menu;
end;

procedure TAtlasIssueReactionsPart.PopupLater(const ACommentId: string; const APoint: TPoint);
var
  mId: string;
  mPoint: TPoint;
begin
  if not Assigned(FOnDefer) then
  begin
    Exit;
  end;
  mId := ACommentId;
  mPoint := APoint;
  FOnDefer(
    procedure
    begin
      if PrepareMenu(mId) then
      begin
        Menu.Popup(mPoint.X, mPoint.Y);
      end;
    end);
end;

procedure TAtlasIssueReactionsPart.SetRules(const ARules: TAtlasIssueReactionsRules);
var
  mBar: TAtlasIssueCommentReactions;
begin
  FRules := ARules;
  if FBadges = nil then
  begin
    // Der nächste Aufbau nimmt sie.
    Exit;
  end;
  UpdateChoice;
  FillBadges(FBadges.Colors);
  for mBar in FBars do
  begin
    FillBar(mBar);
  end;
end;

procedure TAtlasIssueReactionsPart.ShowVotes(const AVotes: TAtlasTrackerVotes);
begin
  if not FState^.HasDetails then
  begin
    Exit;
  end;
  FState^.Details.Votes := AVotes;
  if FBadges <> nil then
  begin
    FillBadges(FBadges.Colors);
  end;
end;

procedure TAtlasIssueReactionsPart.ShowReactions(const ACommentId: string;
  const AReactions: TArray<TAtlasTrackerReaction>);
var
  mBar: TAtlasIssueCommentReactions;
  mComments: TArray<TAtlasTrackerComment>;
  mIndex: Integer;
begin
  mIndex := CommentIndex(ACommentId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  // Eigene Kopie: Das Array teilt sich der Zustand mit dem Aufrufer und dessen Zwischenspeicher.
  mComments := Copy(FState^.Details.Comments);
  mComments[mIndex].Reactions := AReactions;
  FState^.Details.Comments := mComments;
  mBar := BarOf(ACommentId);
  if mBar <> nil then
  begin
    FillBar(mBar);
  end;
end;

function TAtlasIssueReactionsPart.GetEvents: TAtlasIssueReactionsEvents;
begin
  Result := FEvents;
end;

procedure TAtlasIssueReactionsPart.SetEvents(const AEvents: TAtlasIssueReactionsEvents);
begin
  FEvents := AEvents;
end;

end.
