unit Atlas.IDE.Tracker.Issues.IssueComments.Tests;

// Weitergegebene Notizen im Kommentarfeld von „Atlas-Issue“ (#3336): wann der Entwurf ins Feld kommt und wann die Notiz
// als gesendet gilt. Fenster und Tracker sind Ersatz im Speicher.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IssueComments,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueCommentsTests = class
  private
    FOwner: TInterfacedObject;
    FOwnerRef: IInterface;
    FContext: TAtlasIdeIssueContext;
    FComments: TAtlasIdeIssueComments;
    FView: IAtlasIssueView;
    /// <summary>Rückmeldung des Trackers zum laufenden Senden.</summary>
    FSent: TAtlasTrackerSendDone;
    /// <summary>Gemeldete Notizen, mit „|“ getrennt.</summary>
    FReported: string;
    function Hooks: TAtlasIssueCommentHooks;
    /// <summary>Zeigt das Issue AKey.</summary>
    procedure ShowIssue(const AKey: string);
    /// <summary>Gibt die Notiz ADraft an AKey weiter; meldet sie sich, steht ADraft in FReported.</summary>
    procedure HandOver(const AKey, ADraft: string);
    /// <summary>Texte, die ins Kommentarfeld kamen, mit „|“ getrennt.</summary>
    function Drafts: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Entwurf wartet auf sein Issue und kommt einmal ins Feld.</summary>
    [Test]
    procedure DraftWaitsForItsIssue;
    /// <summary>Gesendet mit einer Zeile des Entwurfs: gemeldet; mit anderem Text nicht.</summary>
    [Test]
    procedure OnlySentDraftIsReported;
    /// <summary>Senden gescheitert: Die Notiz bleibt offen und meldet sich nach dem nächsten Versuch.</summary>
    [Test]
    procedure FailedSendKeepsTheHandoff;
    /// <summary>Während des Sendens weitergegeben: kommt danach ins Feld und zählt nicht zum gesendeten Text, auch wenn
    /// das Neuladen das Feld sofort nachführt.</summary>
    [Test]
    procedure DraftDuringSendingIsKept;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Views;

type
  /// <summary>Inhalt des Fensters: merkt sich Schalter und Entwürfe.</summary>
  TFakeIssueView = class(TInterfacedObject, IAtlasIssueView)
  private
    FFlags: TAtlasIssueFlags;
    FEvents: TAtlasIssueViewEvents;
  public
    /// <summary>Texte aus AddCommentDraft, mit „|“ getrennt.</summary>
    Drafts: string;
    procedure ShowEmpty;
    procedure ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
      ACommentsOff: Boolean);
    procedure SetAnchor(AAnchor: TDateTime);
    procedure ShowError(const AText: string; AFix: TAtlasIssueFix);
    procedure ShowNotice(const AText: string);
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    procedure CommentDone(const AError: string);
    procedure BindComment(const AAssist: IAtlasCommentAssist);
    procedure AddCommentDraft(const ADraft: string);
    procedure ReplaceDescription(const AText: string);
    function ChecklistView: IAtlasIssueChecklistView;
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    function StatusText: string;
    function DevelopmentActive: Boolean;
    procedure SelectTab(ADevelopment: Boolean);
    function DevelopmentView: IAtlasIssueDevelopmentView;
    function GetState: TAtlasIssueViewState;
    function GetFlags: TAtlasIssueFlags;
    function GetEvents: TAtlasIssueViewEvents;
    procedure SetEvents(const AEvents: TAtlasIssueViewEvents);
  end;

  /// <summary>Offenes Fenster „Atlas-Issue“ mit festem Inhalt.</summary>
  TFakeIssueWindow = class(TInterfacedObject, IAtlasIssueWindow)
  private
    FView: IAtlasIssueView;
  public
    constructor Create(const AView: IAtlasIssueView);
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    procedure Release;
    function Show: IAtlasIssueView;
    function Existing: IAtlasIssueView;
  end;

{ TFakeIssueView }

procedure TFakeIssueView.ShowEmpty;
begin
  // ohne Bedeutung für das Kommentarfeld
end;

procedure TFakeIssueView.ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
  ACommentsOff: Boolean);
begin
  // ohne Bedeutung für das Kommentarfeld
end;

procedure TFakeIssueView.SetAnchor(AAnchor: TDateTime);
begin
  // ohne Bedeutung für das Kommentarfeld
end;

procedure TFakeIssueView.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
  // ohne Bedeutung für das Kommentarfeld
end;

procedure TFakeIssueView.ShowNotice(const AText: string);
begin
  // ohne Bedeutung für das Kommentarfeld
end;

function TFakeIssueView.SetImage(const AUrl: string; const AData: TBytes): Boolean;
begin
  Result := False;
end;

procedure TFakeIssueView.SetHistory(ACanBack, ACanForward: Boolean);
begin
  // ohne Bedeutung für das Kommentarfeld
end;

procedure TFakeIssueView.ShowSummary(const AShown: TAtlasIssueSummaryShown);
begin
  // ohne Bedeutung für das Kommentarfeld
end;

procedure TFakeIssueView.CommentDone(const AError: string);
begin
  SetFlag(TAtlasIssueFlag.CommentSending, False);
end;

procedure TFakeIssueView.BindComment(const AAssist: IAtlasCommentAssist);
begin
  // ohne Bedeutung für weitergegebene Notizen
end;

procedure TFakeIssueView.AddCommentDraft(const ADraft: string);
begin
  Drafts := Drafts + ADraft + '|';
end;

procedure TFakeIssueView.ReplaceDescription(const AText: string);
begin
  // ohne Bedeutung für das Kommentarfeld
end;

function TFakeIssueView.ChecklistView: IAtlasIssueChecklistView;
begin
  // ohne Bedeutung für das Kommentarfeld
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

procedure TFakeIssueView.SetRules(const ARules: IAtlasIssueViewRules);
begin
  // ohne Bedeutung für das Kommentarfeld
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
  // ohne Bedeutung für das Kommentarfeld
end;

function TFakeIssueView.DevelopmentView: IAtlasIssueDevelopmentView;
begin
  Result := nil;
end;

function TFakeIssueView.GetState: TAtlasIssueViewState;
begin
  Result := Default(TAtlasIssueViewState);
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

/// <summary>Tracker der Tests.</summary>
function Target: TAtlasTrackerTarget;
begin
  Result := Default(TAtlasTrackerTarget);
  Result.Provider := TAtlasTrackerTarget.cGitHub;
  Result.Url := TAtlasTrackerTarget.cGitHubUrl;
  Result.Project := 'demo/kasse';
end;

{ TAtlasIssueCommentsTests }

procedure TAtlasIssueCommentsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FReported := '';
  FView := TFakeIssueView.Create;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(FView);
  TAtlasTrackerViews.Use(mWindows);
  FOwner := TInterfacedObject.Create;
  FOwnerRef := FOwner;
  FContext := TAtlasIdeIssueContext.Create(FOwner, nil, nil, '');
  FContext.Start;
  FComments := TAtlasIdeIssueComments.Create(FContext, Hooks,
    procedure
    begin
      // Aus dem Zwischenspeicher zeigt das Neuladen das Issue sofort und führt das Feld nach.
      FComments.UpdateWrite;
    end);
end;

procedure TAtlasIssueCommentsTests.TearDown;
begin
  FreeAndNil(FComments);
  FContext.Stop;
  FreeAndNil(FContext);
  FOwner := nil;
  FOwnerRef := nil;
  FView := nil;
  FSent := nil;
  FReported := '';
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
end;

function TAtlasIssueCommentsTests.Hooks: TAtlasIssueCommentHooks;
begin
  Result := Default(TAtlasIssueCommentHooks);
  Result.CanWrite :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := True;
    end;
  Result.Comment :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey, AText: string; const ADone: TAtlasTrackerSendDone)
    begin
      FSent := ADone;
    end;
end;

procedure TAtlasIssueCommentsTests.ShowIssue(const AKey: string);
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(Target, AKey));
  FComments.UpdateWrite;
end;

procedure TAtlasIssueCommentsTests.HandOver(const AKey, ADraft: string);
begin
  FComments.AddDraft(Target, AKey, ADraft,
    procedure
    begin
      FReported := FReported + ADraft + '|';
    end);
  FComments.UpdateWrite;
end;

function TAtlasIssueCommentsTests.Drafts: string;
begin
  Result := (FView as TFakeIssueView).Drafts;
end;

procedure TAtlasIssueCommentsTests.DraftWaitsForItsIssue;
begin
  ShowIssue('#1');
  HandOver('#2', 'Rundung prüfen');
  Assert.AreEqual('', Drafts, 'ein anderes Issue ist offen');
  ShowIssue('#2');
  Assert.AreEqual('Rundung prüfen|', Drafts);
  FComments.UpdateWrite;
  Assert.AreEqual('Rundung prüfen|', Drafts, 'nur einmal');
  Assert.AreEqual('', FReported, 'noch nicht gesendet');
end;

procedure TAtlasIssueCommentsTests.OnlySentDraftIsReported;
begin
  ShowIssue('#1');
  HandOver('#1', 'Rundung prüfen');
  FComments.Send('Siehe unten.'#10'Rundung prüfen');
  Assert.AreEqual('', FReported, 'Antwort steht aus');
  FSent(TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('Rundung prüfen|', FReported);
  HandOver('#1', 'Summe prüfen');
  FComments.Send('etwas anderes');
  FSent(TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('Rundung prüfen|', FReported, 'Entwurf verworfen: Die Notiz bleibt');
end;

procedure TAtlasIssueCommentsTests.FailedSendKeepsTheHandoff;
begin
  ShowIssue('#1');
  HandOver('#1', 'Rundung prüfen');
  FComments.Send('Rundung prüfen');
  FSent(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, ''));
  Assert.AreEqual('', FReported);
  FComments.Send('Rundung prüfen');
  FSent(TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('Rundung prüfen|', FReported);
end;

procedure TAtlasIssueCommentsTests.DraftDuringSendingIsKept;
begin
  ShowIssue('#1');
  HandOver('#1', 'Rundung prüfen');
  FComments.Send('Rundung prüfen');
  HandOver('#1', 'Summe prüfen');
  Assert.AreEqual('Rundung prüfen|', Drafts, 'das Feld ist beim Senden gesperrt');
  FSent(TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('Rundung prüfen|', FReported, 'nur die gesendete Notiz');
  Assert.AreEqual('Rundung prüfen|Summe prüfen|', Drafts);
  FComments.Send('Summe prüfen');
  FSent(TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('Rundung prüfen|Summe prüfen|', FReported, 'die zweite ist noch bekannt');
end;

end.
