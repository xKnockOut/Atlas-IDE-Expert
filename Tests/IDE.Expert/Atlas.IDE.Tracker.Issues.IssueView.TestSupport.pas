/// <summary>Gemeinsames der Tests zur Steuerung des Fensters „Atlas-Issue“: Fenster und Inhalt im Speicher.</summary>
unit Atlas.IDE.Tracker.Issues.IssueView.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

type
  /// <summary>Inhalt des Fensters: merkt sich Zustand, Schalter, Sperren, Reiter, Kommentarfeld, Hinweise und Entwürfe.
  /// </summary>
  TFakeIssueView = class(TInterfacedObject, IAtlasIssueView)
  private
    /// <summary>Gesetzte Schalter.</summary>
    FFlags: TAtlasIssueFlags;
    /// <summary>Ereignisse der Steuerung.</summary>
    FEvents: TAtlasIssueViewEvents;
    /// <summary>Texte aus AddCommentDraft.</summary>
    FDrafts: string;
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
    /// <summary>Hinweise aus ShowNotice.</summary>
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
    procedure ShowNotice(const AText: string);
    /// <inheritdoc/>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <inheritdoc/>
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    /// <inheritdoc/>
    procedure CommentDone(const AError: string);
    /// <inheritdoc/>
    procedure BindComment(const AAssist: IAtlasCommentAssist);
    /// <inheritdoc/>
    procedure AddCommentDraft(const ADraft: string);
    /// <inheritdoc/>
    procedure ReplaceDescription(const AText: string);
    /// <inheritdoc/>
    function Parts: TAtlasIssueViewParts; virtual;
    /// <inheritdoc/>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasIssueLocks);
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <inheritdoc/>
    function StatusText: string;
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
    /// <summary>Text im Kommentarfeld.</summary>
    property Memo: string read FMemo write FMemo;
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
end;

procedure TFakeIssueView.SetAnchor(AAnchor: TDateTime);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeIssueView.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
  // ohne Bedeutung für die Steuerung
end;

procedure TFakeIssueView.ShowNotice(const AText: string);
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
end;

procedure TFakeIssueView.BindComment(const AAssist: IAtlasCommentAssist);
var
  mText: string;
  mSaved: TDateTime;
begin
  // Wie das Fenster: Lösen speichert den getippten Text und leert das Feld, Binden setzt den Entwurf ein.
  if FAssist <> nil then
  begin
    if FMemo <> '' then
    begin
      FAssist.SaveDraft(FMemo);
    end;
    FMemo := '';
  end;
  FAssist := AAssist;
  if (FAssist <> nil) and FAssist.LoadDraft(mText, mSaved) then
  begin
    FMemo := mText;
  end;
end;

procedure TFakeIssueView.AddCommentDraft(const ADraft: string);
begin
  FDrafts := FDrafts + ADraft + '|';
  FMemo := FMemo + ADraft;
end;

procedure TFakeIssueView.ReplaceDescription(const AText: string);
begin
  State.Details.Description := AText;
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

procedure TFakeIssueView.SetRules(const ARules: IAtlasIssueViewRules);
begin
  // ohne Bedeutung für die Steuerung
end;

function TFakeIssueView.StatusText: string;
begin
  Result := '';
  if Notices <> nil then
  begin
    Result := Notices[High(Notices)];
  end;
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
