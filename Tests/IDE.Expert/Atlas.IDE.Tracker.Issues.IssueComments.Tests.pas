unit Atlas.IDE.Tracker.Issues.IssueComments.Tests;

// Weitergegebene Notizen im Kommentarfeld von „Atlas-Issue“ (#3336): wann der Entwurf ins Feld kommt und wann die Notiz
// als gesendet gilt. Dazu, wer den Kommentar sieht (#2436): die Auswahl je Tracker-Projekt. Fenster und Tracker sind
// Ersatz im Speicher.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IssueComments,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.AudienceChoice,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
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

  /// <summary>Wer den Kommentar aus dem Fenster „Atlas-Issue“ sieht (#2436).</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueAudienceTests = class
  strict private
    /// <summary>Besitzer der Steuerung.</summary>
    FOwner: TInterfacedObject;
    /// <summary>Hält FOwner.</summary>
    FOwnerRef: IInterface;
    /// <summary>Gezeigtes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Geprüfte Steuerung.</summary>
    FComments: TAtlasIdeIssueComments;
    /// <summary>Ersatz des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>Gesendeter Kommentar.</summary>
    FWrite: TAtlasTrackerWrite;
    /// <summary>Kennungen, zu denen eine Auswahl angelegt wurde, mit „|“ getrennt.</summary>
    FAsked: string;
    /// <summary>Kann der Tracker schreiben?</summary>
    FCanWrite: Boolean;
    /// <summary>Vorgabe der Projekte ATL und WEB, anfangs „Team A“.</summary>
    FDefault: string;
    /// <summary>Offene Anfrage nach den Gruppen; nil, solange keine lief.</summary>
    FGroupsAsked: TAtlasCommentGroupsDone;
    /// <summary>Zahl dieser Anfragen.</summary>
    FGroupReads: Integer;
    /// <summary>Abruf der gezeigten Kommentare (UTC).</summary>
    FFetched: TDateTime;
    /// <summary>Zugänge auf die Felder dieser Klasse; ohne AAudience kennt der Tracker keine Sichtbarkeit.</summary>
    function Hooks(AAudience: Boolean): TAtlasIssueCommentHooks;
    /// <summary>Steuerung mit den Zugängen AHooks anlegen.</summary>
    procedure UseHooks(const AHooks: TAtlasIssueCommentHooks);
    /// <summary>Steuerung, deren Kommentarfeld den Editor mit Entwürfen je Issue hat.</summary>
    procedure UseCommentEditor;
    /// <summary>Zeigt das Issue AKey mit Kommentaren, die AGroups sehen.</summary>
    procedure ShowIssue(const AKey: string; const AGroups: TArray<TAtlasCommentGroup>);
    /// <summary>Ersatz des Fensters mit dem Text im Kommentarfeld.</summary>
    function View: TFakeIssueView;
    /// <summary>Auswahl im Kommentarfeld.</summary>
    function Choice: IAtlasAudienceChoice;
    /// <summary>Gruppe, für die ein jetzt gesendeter Kommentar geschrieben wird; „*“ = ausdrücklich für alle.
    /// </summary>
    function SentFor: string;
    /// <summary>Namen der Zeilen in der Auswahl, mit „|“ getrennt.</summary>
    function Rows: string;
  public
    /// <summary>Fenster ohne Issue, der Tracker kennt Gruppen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Steuerung und Fenster frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Wahl gilt für alle Issues desselben Projekts, ein anderes hat seine eigene.</summary>
    [Test]
    procedure ChoiceStaysPerProject;
    /// <summary>Gesendet wird für die gewählte Gruppe; danach bleibt die Wahl.</summary>
    [Test]
    procedure SendsForTheChosenGroup;
    /// <summary>Ein neues Fenster beginnt mit der Vorgabe des Projekts.</summary>
    [Test]
    procedure NewWindowStartsWithTheDefault;
    /// <summary>Gruppen an den gezeigten Kommentaren stehen zur Wahl; die eines noch geladenen Issues nicht.</summary>
    [Test]
    procedure OffersGroupsOfComments;
    /// <summary>Ohne Schreiben und ohne Sichtbarkeit beim Tracker keine Auswahl; gesendet wird wie
    /// vorgegeben.</summary>
    [Test]
    procedure NoChoiceWithoutWritingOrGroups;
    /// <summary>Geänderte Vorgabe im offenen Fenster: Ohne eigene Wahl gilt sie für alle Issues des Projekts, gezeigt
    /// und gesendet; das Feld wird dafür nicht neu gebunden.</summary>
    [Test]
    procedure ChangedDefaultIsFollowed;
    /// <summary>Geänderte Vorgabe: Eine eigene Wahl bleibt.</summary>
    [Test]
    procedure ChangedDefaultKeepsOwnChoice;
    /// <summary>Fenster geschlossen: In allen Projekten gilt wieder die Vorgabe, auch in der noch gebundenen
    /// Klappliste.</summary>
    [Test]
    procedure ClosingTakesTheDefault;
    /// <summary>Fenster mit Text im Kommentarfeld geschlossen: Seine Wahl bleibt, bis er gesendet ist; andere Projekte
    /// beginnen mit der Vorgabe.</summary>
    [Test]
    procedure ClosingKeepsTheChoiceOfText;
    /// <summary>Der stehengebliebene Text weicht einem anderen Issue: Dort gilt die Vorgabe.</summary>
    [Test]
    procedure KeptChoiceEndsWithTheText;
    /// <summary>Dort steht schon ein Entwurf: Auch für ihn gilt die Vorgabe, nicht die Wahl zum alten Text.</summary>
    [Test]
    procedure KeptChoiceIsNotForAnotherDraft;
    /// <summary>Ohne Kommentar-Editor bleibt der Text beim Wechsel des Issues stehen und mit ihm seine Wahl.</summary>
    [Test]
    procedure KeptChoiceFollowsPlainText;
    /// <summary>Nach dem Wiederöffnen neu gewählt: Diese Wahl gilt wie jede andere auch nach dem Senden.</summary>
    [Test]
    procedure NewChoiceForKeptTextStays;
    /// <summary>Danach gilt eine neue Auswahl, auch solange das Feld noch leer ist.</summary>
    [Test]
    procedure ChoiceAfterKeptOneStays;
    /// <summary>Fehlende Gruppen liest „Aktualisieren“ beim selben Issue erneut.</summary>
    [Test]
    procedure ReloadReadsMissingGroups;
    /// <summary>Anderer Zugang: Gruppen des alten, auch die an seinen Kommentaren, stehen nicht mehr zur Wahl; die eines
    /// danach geladenen Issues schon.</summary>
    [Test]
    procedure OtherAccessDropsGroups;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Tests.CommentDraftFake,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Views;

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
begin
  FReported := '';
  FView := TFakeIssueView.Create;
  UseIssueView(FView);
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
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const AComment: TAtlasTrackerWrite;
      const ADone: TAtlasTrackerSendDone)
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

{ TAtlasIssueAudienceTests }

procedure TAtlasIssueAudienceTests.Setup;
begin
  FAsked := '';
  FCanWrite := True;
  FDefault := 'Team A';
  FGroupReads := 0;
  FFetched := 0;
  FWrite := TAtlasTrackerWrite.Empty;
  FView := TFakeIssueView.Create;
  UseIssueView(FView);
  FOwner := TInterfacedObject.Create;
  FOwnerRef := FOwner;
  FContext := TAtlasIdeIssueContext.Create(FOwner, nil, nil, '');
  FContext.Start;
  UseHooks(Hooks(True));
end;

procedure TAtlasIssueAudienceTests.TearDown;
begin
  FreeAndNil(FComments);
  FContext.Stop;
  FreeAndNil(FContext);
  FOwner := nil;
  FOwnerRef := nil;
  FView := nil;
  FWrite := Default(TAtlasTrackerWrite);
  FGroupsAsked := nil;
  FDefault := '';
  FAsked := '';
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
end;

procedure TAtlasIssueAudienceTests.UseHooks(const AHooks: TAtlasIssueCommentHooks);
begin
  FreeAndNil(FComments);
  FComments := TAtlasIdeIssueComments.Create(FContext, AHooks,
    procedure
    begin
      // Ohne Neuladen.
    end);
end;

function TAtlasIssueAudienceTests.Hooks(AAudience: Boolean): TAtlasIssueCommentHooks;
begin
  Result := Default(TAtlasIssueCommentHooks);
  Result.CanWrite :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := FCanWrite;
    end;
  Result.Comment :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const AComment: TAtlasTrackerWrite;
      const ADone: TAtlasTrackerSendDone)
    begin
      FWrite := AComment;
      ADone(TAtlasTrackerWriteResult.Ok);
    end;
  if AAudience then
  begin
    Result.Audience :=
      function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
      begin
        FAsked := FAsked + AKey + '|';
        Result := TAtlasAudienceChoice.Create(
          function: string
          begin
            Result := FDefault;
          end,
          procedure(const ADone: TAtlasCommentGroupsDone)
          begin
            Inc(FGroupReads);
            FGroupsAsked := ADone;
          end);
      end;
  end;
end;

procedure TAtlasIssueAudienceTests.ShowIssue(const AKey: string; const AGroups: TArray<TAtlasCommentGroup>);
var
  mTarget: TAtlasTrackerTarget;
  mDetails: TAtlasTrackerDetails;
begin
  mTarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://yt.example', '', '');
  FContext.Select(TAtlasIssueHistoryEntry.Create(mTarget, AKey));
  FContext.Shown := FContext.Current;
  mDetails := Default(TAtlasTrackerDetails);
  mDetails.Key := AKey;
  mDetails.Fetched := FFetched;
  SetLength(mDetails.Comments, 1);
  mDetails.Comments[0].Visibility.Limited := AGroups <> nil;
  mDetails.Comments[0].Visibility.Groups := AGroups;
  FView.ShowDetails(mDetails, 0, '', False);
  FComments.UpdateWrite;
end;

function TAtlasIssueAudienceTests.View: TFakeIssueView;
begin
  Result := FView as TFakeIssueView;
end;

function TAtlasIssueAudienceTests.Choice: IAtlasAudienceChoice;
begin
  Result := View.Audience;
end;

function TAtlasIssueAudienceTests.SentFor: string;
begin
  FComments.Send('Text');
  Assert.IsTrue(FWrite.Audience.Chosen, 'gesendet wird, was gezeigt wird');
  Result := '*';
  if FWrite.Audience.Limited then
  begin
    Result := FWrite.Audience.Group.Name;
  end;
end;

function TAtlasIssueAudienceTests.Rows: string;
var
  mGroup: TAtlasCommentGroup;
begin
  Result := '';
  for mGroup in Choice.Rows do
  begin
    Result := Result + mGroup.Name + '|';
  end;
end;

procedure TAtlasIssueAudienceTests.ChoiceStaysPerProject;
begin
  ShowIssue('ATL-1', nil);
  Assert.AreEqual('Team A', Choice.Audience.Group.Name, 'Vorgabe des Projekts');
  Choice.Select(0);
  ShowIssue('atl-2', nil);
  Assert.IsFalse(Choice.Audience.Limited, 'dasselbe Projekt');
  ShowIssue('WEB-1', nil);
  Assert.AreEqual('Team A', Choice.Audience.Group.Name, 'anderes Projekt');
  ShowIssue('ATL-1', nil);
  Assert.IsFalse(Choice.Audience.Limited, 'zurück');
  Assert.AreEqual('ATL-1|WEB-1|', FAsked);
end;

procedure TAtlasIssueAudienceTests.SendsForTheChosenGroup;
begin
  ShowIssue('ATL-1', nil);
  FComments.Send('intern');
  Assert.AreEqual('intern', FWrite.Comment);
  Assert.AreEqual('Team A', FWrite.Audience.Group.Name);
  Choice.Select(0);
  FComments.Send('öffentlich');
  Assert.IsTrue(FWrite.Audience.Chosen, 'ausdrücklich für alle, nicht wie vorgegeben');
  Assert.IsFalse(FWrite.Audience.Limited);
  Assert.IsFalse(Choice.Audience.Limited, 'die Wahl bleibt');
end;

procedure TAtlasIssueAudienceTests.NewWindowStartsWithTheDefault;
begin
  ShowIssue('ATL-1', nil);
  Choice.Select(0);
  FComments.Unbind;
  ShowIssue('ATL-1', nil);
  Assert.AreEqual('Team A', Choice.Audience.Group.Name);
end;

procedure TAtlasIssueAudienceTests.OffersGroupsOfComments;
begin
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Assert.AreEqual('|Team A|Team B|', Rows);
  // Das nächste Issue lädt noch: Das Fenster zeigt das vorige.
  FContext.Select(TAtlasIssueHistoryEntry.Create(FContext.Current.Target, 'WEB-1'));
  FComments.UpdateWrite;
  Assert.AreEqual('|Team A|', Rows);
end;

procedure TAtlasIssueAudienceTests.NoChoiceWithoutWritingOrGroups;
begin
  FCanWrite := False;
  ShowIssue('ATL-1', nil);
  Assert.IsNull(Choice);
  FCanWrite := True;
  FComments.UpdateWrite;
  Assert.IsNotNull(Choice);
  UseHooks(Hooks(False));
  ShowIssue('ATL-1', nil);
  Assert.IsNull(Choice);
  FComments.Send('Text');
  Assert.IsFalse(FWrite.Audience.Chosen);
end;

procedure TAtlasIssueAudienceTests.ChangedDefaultIsFollowed;
begin
  FDefault := '';
  ShowIssue('ATL-1', nil);
  ShowIssue('WEB-1', nil);
  ShowIssue('ATL-1', nil);
  View.CommentText := 'halb fertig';
  FDefault := 'Team B';
  FComments.UpdateWrite;
  Assert.AreEqual('Team B', Choice.Audience.Group.Name, 'gezeigt');
  Assert.AreEqual('halb fertig', View.CommentText, 'nicht neu gebunden');
  Assert.AreEqual('Team B', SentFor);
  ShowIssue('WEB-1', nil);
  Assert.AreEqual('Team B', SentFor, 'auch die nicht gezeigte Auswahl');
end;

procedure TAtlasIssueAudienceTests.ChangedDefaultKeepsOwnChoice;
begin
  ShowIssue('ATL-1', nil);
  Choice.Select(0);
  FDefault := 'Team B';
  FComments.UpdateWrite;
  Assert.AreEqual('*', SentFor);
end;

procedure TAtlasIssueAudienceTests.ClosingTakesTheDefault;
begin
  ShowIssue('WEB-1', nil);
  Choice.Select(0);
  ShowIssue('ATL-1', nil);
  Choice.Select(0);
  FComments.WindowClosed;
  Assert.AreEqual('Team A', Choice.Audience.Group.Name, 'die gebundene Klappliste');
  ShowIssue('ATL-1', nil);
  Assert.AreEqual('Team A', SentFor, 'dasselbe Issue');
  ShowIssue('ATL-7', nil);
  Assert.AreEqual('Team A', SentFor, 'ein anderes Issue');
  ShowIssue('WEB-1', nil);
  Assert.AreEqual('Team A', SentFor, 'ein anderes Projekt');
end;

procedure TAtlasIssueAudienceTests.ClosingKeepsTheChoiceOfText;
begin
  FDefault := '';
  ShowIssue('WEB-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Choice.Select(1);
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Choice.Select(1);
  View.CommentText := 'nur für uns';
  FComments.WindowClosed;
  FComments.UpdateWrite;
  Assert.AreEqual('nur für uns', View.CommentText);
  Assert.AreEqual('Team B', SentFor, 'die Wahl zum Text');
  Assert.IsFalse(Choice.Audience.Limited, 'gesendet: wieder die Vorgabe');
  ShowIssue('WEB-1', nil);
  Assert.AreEqual('*', SentFor, 'anderes Projekt');
end;

procedure TAtlasIssueAudienceTests.UseCommentEditor;
var
  mHooks: TAtlasIssueCommentHooks;
begin
  mHooks := Hooks(True);
  mHooks.CommentAssist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasCommentAssist
    begin
      Result := TAtlasCommentDraftFake.Create;
    end;
  UseHooks(mHooks);
end;

procedure TAtlasIssueAudienceTests.KeptChoiceEndsWithTheText;
begin
  UseCommentEditor;
  ShowIssue('ATL-1', nil);
  Choice.Select(0);
  View.CommentText := 'für alle';
  FComments.WindowClosed;
  Assert.IsFalse(Choice.Audience.Limited, 'der Text steht noch');
  ShowIssue('ATL-7', nil);
  Assert.AreEqual('Team A', SentFor);
end;

procedure TAtlasIssueAudienceTests.KeptChoiceIsNotForAnotherDraft;
begin
  UseCommentEditor;
  ShowIssue('ATL-1', nil);
  Choice.Select(0);
  View.CommentText := 'für alle';
  FComments.WindowClosed;
  View.StoredDraft := 'interner Entwurf';
  ShowIssue('ATL-7', nil);
  Assert.AreEqual('interner Entwurf', View.CommentText);
  Assert.AreEqual('Team A', SentFor);
end;

procedure TAtlasIssueAudienceTests.KeptChoiceFollowsPlainText;
begin
  FDefault := '';
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Choice.Select(1);
  View.CommentText := 'nur für uns';
  FComments.WindowClosed;
  ShowIssue('ATL-7', nil);
  Assert.AreEqual('nur für uns', View.CommentText);
  Assert.AreEqual('Team B', SentFor);
end;

procedure TAtlasIssueAudienceTests.NewChoiceForKeptTextStays;
begin
  FDefault := '';
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  View.CommentText := 'steht noch';
  FComments.WindowClosed;
  FComments.UpdateWrite;
  Choice.Select(1);
  Assert.AreEqual('Team B', SentFor);
  Assert.AreEqual('', View.CommentText);
  Assert.AreEqual('Team B', SentFor, 'auch der nächste Kommentar');
  View.CommentText := 'noch einer';
  FComments.WindowClosed;
  Assert.AreEqual('Team B', SentFor, 'beim zweiten Schließen wieder die Wahl zum Text');
  Assert.IsFalse(Choice.Audience.Limited);
end;

procedure TAtlasIssueAudienceTests.ChoiceAfterKeptOneStays;
begin
  ShowIssue('ATL-1', nil);
  View.CommentText := 'steht noch';
  FComments.WindowClosed;
  View.CommentText := '';
  FComments.UpdateWrite;
  Assert.IsTrue(Choice.Audience.Limited, 'Vorgabe');
  Choice.Select(0);
  FComments.UpdateWrite;
  Assert.IsFalse(Choice.Audience.Limited, 'gewählt, bevor Text dasteht');
end;

procedure TAtlasIssueAudienceTests.ReloadReadsMissingGroups;
begin
  ShowIssue('ATL-1', nil);
  Choice.Watch(nil);
  Assert.AreEqual(1, FGroupReads);
  FGroupsAsked(False, nil);
  FComments.ReloadGroups;
  Assert.AreEqual(2, FGroupReads);
  FGroupsAsked(True, TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Assert.AreEqual('|Team A|Team B|', Rows);
end;

procedure TAtlasIssueAudienceTests.OtherAccessDropsGroups;
var
  mSeen: TArray<TAtlasCommentGroup>;
begin
  mSeen := TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B'));
  FFetched := IncMinute(TAtlasIdeIssueContext.NowUtc, -5);
  ShowIssue('ATL-1', mSeen);
  Choice.Watch(nil);
  FGroupsAsked(True, TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-3', 'Team C')));
  Assert.AreEqual('|Team A|Team B|Team C|', Rows);
  FComments.AccessChanged;
  FComments.UpdateWrite;
  Assert.AreEqual('|Team A|', Rows);
  Assert.AreEqual(2, FGroupReads, 'mit dem neuen Zugang');
  FFetched := IncMinute(TAtlasIdeIssueContext.NowUtc, 5);
  ShowIssue('ATL-1', mSeen);
  Assert.AreEqual('|Team A|Team B|', Rows, 'neu geladen');
end;

end.
