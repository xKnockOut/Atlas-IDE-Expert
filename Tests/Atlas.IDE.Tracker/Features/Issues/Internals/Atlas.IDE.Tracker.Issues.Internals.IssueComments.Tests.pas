unit Atlas.IDE.Tracker.Issues.Internals.IssueComments.Tests;

// Weitergegebene Notizen im Kommentarfeld von „Atlas-Issue“ (#3336): wann der Entwurf ins Feld kommt und wann die Notiz
// als gesendet gilt. Getippter Text nach einem Projektwechsel (#2434). Dazu, wer den Kommentar sieht (#2436): die
// Auswahl je Tracker-Projekt. Fenster und Tracker sind Ersatz im Speicher.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueComments,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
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
    /// <summary>Gespeicherte Entwürfe je Kennung.</summary>
    FDrafts: TDictionary<string, string>;
    function Hooks: TAtlasIssueCommentHooks;
    /// <summary>Zeigt das Issue AKey.</summary>
    procedure ShowIssue(const AKey: string);
    /// <summary>Gibt die Notiz ADraft an AKey weiter; meldet sie sich, steht ADraft in FReported.</summary>
    procedure HandOver(const AKey, ADraft: string);
    /// <summary>Ab jetzt speichert das Kommentarfeld Entwürfe in FDrafts.</summary>
    procedure UseAssist;
    /// <summary>Das gezeigte Issue AKey heißt jetzt ANewKey und wird so gezeigt.</summary>
    procedure MoveIssue(const AKey, ANewKey: string);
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
    /// <summary>Ein Projektwechsel ändert die Kennung: Getippter Text und weitergegebene Notizen gehören danach zur
    /// neuen, unter der alten bleibt kein Entwurf.</summary>
    [Test]
    procedure MovedIssueKeepsTypedText;
    /// <summary>Ohne Kommentar-Editor (issues.commentEditor aus) gibt es keinen Entwurf; der Text bleibt im
    /// Feld.</summary>
    [Test]
    procedure MovedIssueWithoutAssist;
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
    /// <summary>Gespeicherte Entwürfe je Kennung (UseDrafts).</summary>
    FDrafts: TDictionary<string, string>;
    /// <summary>Ihre Gruppen.</summary>
    FGroups: TDictionary<string, TAtlasCommentGroup>;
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
    /// <summary>Wie UseCommentEditor, aber Entwürfe und ihre Gruppen je Kennung in FDrafts und FGroups.</summary>
    procedure UseDrafts;
    /// <summary>Gespeicherter Entwurf zu AKey nur für „Team B“.</summary>
    procedure StoreForTeam(const AKey: string);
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
    /// <summary>Das Issue wechselt das Projekt (#2434): Text nur für eine Gruppe bleibt für sie, bis er gesendet ist;
    /// ohne Text gilt die Auswahl des neuen Projekts.</summary>
    [Test]
    [TestCase('mit Editor', 'True')]
    [TestCase('ohne Editor', 'False')]
    procedure MovedTextKeepsItsGroup(AEditor: Boolean);
    /// <summary>Der umgezogene Text wartet als Entwurf, während ein anderes Issue gezeigt wird: Danach geht er noch
    /// an seine Gruppe.</summary>
    [Test]
    procedure MovedDraftKeepsItsGroup;
    /// <summary>Der Text eines Issues wartet als Entwurf, während ein anderes desselben Projekts gezeigt wird: Zurück
    /// beim ersten geht er wieder nur an seine Gruppe, der andere Entwurf wie vorgegeben. Danach gilt die Wahl von
    /// davor.</summary>
    [Test]
    procedure StoredDraftKeepsItsGroup;
    /// <summary>Das Issue zieht mit seinem gespeicherten Entwurf um: Die Gruppe zieht mit, auch wenn die neue Kennung
    /// nicht gezeigt wird, und danach gezeigte Issues behalten nur ihre eigene.</summary>
    [Test]
    [TestCase('nicht gezeigt', 'False')]
    [TestCase('im Feld', 'True')]
    procedure MovedDraftTakesItsGroup(AShown: Boolean);
    /// <summary>Nach dem Wiederöffnen neu gewählt: Diese Wahl gilt wie jede andere auch nach dem Senden.</summary>
    [Test]
    procedure NewChoiceForKeptTextStays;
    /// <summary>Danach gilt eine neue Auswahl, auch solange das Feld noch leer ist.</summary>
    [Test]
    procedure ChoiceAfterKeptOneStays;
    /// <summary>Fehlende Gruppen liest „Aktualisieren“ beim selben Issue erneut.</summary>
    [Test]
    procedure ReloadReadsMissingGroups;
    /// <summary>Anderer Zugang: Gruppen des alten, auch die an seinen Kommentaren, stehen nicht mehr zur Wahl; die
    /// eines danach geladenen Issues schon.</summary>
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
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Hilfe des Kommentarfelds: nur die Entwürfe, je Kennung im Speicher.</summary>
  TFakeCommentAssist = class(TInterfacedObject, IAtlasCommentAssist)
  private
    /// <summary>Entwürfe der Testklasse.</summary>
    FDrafts: TDictionary<string, string>;
    /// <summary>Kennung, zu der die Hilfe gehört.</summary>
    FKey: string;
    /// <summary>Gruppen zu den Entwürfen; nil ohne.</summary>
    FGroups: TDictionary<string, TAtlasCommentGroup>;
  public
    /// <summary>Hilfe zum Issue AKey über den Entwürfen ADrafts.</summary>
    constructor Create(ADrafts: TDictionary<string, string>; AGroups: TDictionary<string, TAtlasCommentGroup>;
      const AKey: string);
    /// <summary>Ohne Bedeutung.</summary>
    function Target: TAtlasTrackerTarget;
    /// <summary>Keine Textbausteine.</summary>
    function Snippets: TArray<TAtlasCommentSnippet>;
    /// <summary>Ohne Antwort.</summary>
    procedure FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
    /// <summary>Ohne Antwort.</summary>
    procedure FindIssues(const AQuery: TAtlasIssueSearchQuery; const ADone: TAtlasCommentIssuesDone);
    /// <summary>Ohne Antwort.</summary>
    procedure Values(const ADone: TAtlasCommentValuesDone);
    /// <summary>Nichts läuft.</summary>
    procedure Cancel;
    /// <summary>Entwurf zur Kennung.</summary>
    function LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
    /// <summary>Merkt den Entwurf.</summary>
    procedure SaveDraft(const AText: string; const AGroup: TAtlasCommentGroup);
    /// <summary>Gruppe zum Entwurf.</summary>
    function DraftGroup: TAtlasCommentGroup;
    /// <summary>Vergisst den Entwurf.</summary>
    procedure DeleteDraft;
  end;

{ TFakeCommentAssist }

constructor TFakeCommentAssist.Create(ADrafts: TDictionary<string, string>;
  AGroups: TDictionary<string, TAtlasCommentGroup>; const AKey: string);
begin
  inherited Create;
  FDrafts := ADrafts;
  FGroups := AGroups;
  FKey := AKey;
end;

function TFakeCommentAssist.Target: TAtlasTrackerTarget;
begin
  Result := Default(TAtlasTrackerTarget);
end;

function TFakeCommentAssist.Snippets: TArray<TAtlasCommentSnippet>;
begin
  Result := nil;
end;

procedure TFakeCommentAssist.FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
begin
  // ohne Bedeutung für Entwürfe
end;

procedure TFakeCommentAssist.FindIssues(const AQuery: TAtlasIssueSearchQuery; const ADone: TAtlasCommentIssuesDone);
begin
  // ohne Bedeutung für Entwürfe
end;

procedure TFakeCommentAssist.Values(const ADone: TAtlasCommentValuesDone);
begin
  // ohne Bedeutung für Entwürfe
end;

procedure TFakeCommentAssist.Cancel;
begin
  // ohne Bedeutung für Entwürfe
end;

function TFakeCommentAssist.LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
begin
  ASaved := 0;
  Result := FDrafts.TryGetValue(FKey, AText);
end;

function TFakeCommentAssist.DraftGroup: TAtlasCommentGroup;
var
  mGroup: TAtlasCommentGroup;
begin
  Result := Default(TAtlasCommentGroup);
  if (FGroups <> nil) and FGroups.TryGetValue(FKey, mGroup) then
  begin
    Result := mGroup;
  end;
end;

procedure TFakeCommentAssist.SaveDraft(const AText: string; const AGroup: TAtlasCommentGroup);
begin
  FDrafts.AddOrSetValue(FKey, AText);
  if FGroups <> nil then
  begin
    FGroups.AddOrSetValue(FKey, AGroup);
  end;
end;

procedure TFakeCommentAssist.DeleteDraft;
begin
  FDrafts.Remove(FKey);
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
begin
  FReported := '';
  FDrafts := TDictionary<string, string>.Create;
  FView := TFakeIssueView.Create;
  UseIssueView(FView);
  FOwner := TInterfacedObject.Create;
  FOwnerRef := FOwner;
  FContext := TAtlasIdeIssueContext.Create(FOwner, nil, nil, '', TTrackerTestEnvironment.Current);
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
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FreeAndNil(FDrafts);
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

procedure TAtlasIssueCommentsTests.UseAssist;
var
  mHooks: TAtlasIssueCommentHooks;
begin
  mHooks := Hooks;
  mHooks.CommentAssist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasCommentAssist
    begin
      Result := TFakeCommentAssist.Create(FDrafts, nil, AKey);
    end;
  FComments.Free;
  FComments := TAtlasIdeIssueComments.Create(FContext, mHooks, nil);
end;

procedure TAtlasIssueCommentsTests.MoveIssue(const AKey, ANewKey: string);
begin
  FComments.Moved(TAtlasIssueHistoryEntry.Create(Target, AKey), TAtlasIssueHistoryEntry.Create(Target, ANewKey));
  ShowIssue(ANewKey);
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

procedure TAtlasIssueCommentsTests.MovedIssueKeepsTypedText;
var
  mView: TFakeIssueView;
begin
  UseAssist;
  mView := FView as TFakeIssueView;
  ShowIssue('ATL-5');
  HandOver('ATL-5', 'Rundung prüfen');
  mView.Memo := mView.Memo + ' und mehr';
  MoveIssue('ATL-5', 'NEU-7');
  Assert.AreEqual('Rundung prüfen und mehr', mView.Memo, 'der Text steht wieder im Feld');
  Assert.IsFalse(FDrafts.ContainsKey('ATL-5'), 'unter der alten Kennung bleibt nichts');
  FComments.Send('Rundung prüfen');
  FSent(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, ''));
  ShowIssue('ATL-6');
  Assert.AreEqual('', mView.Memo);
  Assert.AreEqual('Rundung prüfen und mehr', FDrafts['NEU-7']);
  MoveIssue('ATL-6', 'NEU-8');
  Assert.IsFalse(FDrafts.ContainsKey('NEU-8'), 'ohne Text kein Entwurf');
end;

procedure TAtlasIssueCommentsTests.MovedIssueWithoutAssist;
var
  mView: TFakeIssueView;
begin
  mView := FView as TFakeIssueView;
  ShowIssue('ATL-5');
  HandOver('ATL-5', 'Rundung prüfen');
  MoveIssue('ATL-5', 'NEU-7');
  Assert.AreEqual('Rundung prüfen', mView.Memo);
  FComments.Send('Rundung prüfen');
  FSent(TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('Rundung prüfen|', FReported, 'die Notiz gehört zur neuen Kennung');
end;

{ TAtlasIssueAudienceTests }

procedure TAtlasIssueAudienceTests.Setup;
begin
  FAsked := '';
  FDrafts := TDictionary<string, string>.Create;
  FGroups := TDictionary<string, TAtlasCommentGroup>.Create;
  FCanWrite := True;
  FDefault := 'Team A';
  FGroupReads := 0;
  FFetched := 0;
  FWrite := TAtlasTrackerWrite.Empty;
  FView := TFakeIssueView.Create;
  UseIssueView(FView);
  FOwner := TInterfacedObject.Create;
  FOwnerRef := FOwner;
  FContext := TAtlasIdeIssueContext.Create(FOwner, nil, nil, '', TTrackerTestEnvironment.Current);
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
  FreeAndNil(FGroups);
  FreeAndNil(FDrafts);
  FWrite := Default(TAtlasTrackerWrite);
  FGroupsAsked := nil;
  FDefault := '';
  FAsked := '';
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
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
  View.Memo := 'halb fertig';
  FDefault := 'Team B';
  FComments.UpdateWrite;
  Assert.AreEqual('Team B', Choice.Audience.Group.Name, 'gezeigt');
  Assert.AreEqual('halb fertig', View.Memo, 'nicht neu gebunden');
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
  View.Memo := 'nur für uns';
  FComments.WindowClosed;
  FComments.UpdateWrite;
  Assert.AreEqual('nur für uns', View.Memo);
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

procedure TAtlasIssueAudienceTests.StoreForTeam(const AKey: string);
begin
  FDrafts.AddOrSetValue(AKey, 'nur für uns');
  FGroups.AddOrSetValue(AKey, TAtlasCommentGroup.Create('3-2', 'Team B'));
end;

procedure TAtlasIssueAudienceTests.UseDrafts;
var
  mHooks: TAtlasIssueCommentHooks;
begin
  mHooks := Hooks(True);
  mHooks.CommentAssist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasCommentAssist
    begin
      Result := TFakeCommentAssist.Create(FDrafts, FGroups, AKey);
    end;
  UseHooks(mHooks);
end;

procedure TAtlasIssueAudienceTests.KeptChoiceEndsWithTheText;
begin
  UseCommentEditor;
  ShowIssue('ATL-1', nil);
  Choice.Select(0);
  View.Memo := 'für alle';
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
  View.Memo := 'für alle';
  FComments.WindowClosed;
  View.StoredDraft := 'interner Entwurf';
  ShowIssue('ATL-7', nil);
  Assert.AreEqual('interner Entwurf', View.Memo);
  Assert.AreEqual('Team A', SentFor);
end;

procedure TAtlasIssueAudienceTests.KeptChoiceFollowsPlainText;
begin
  FDefault := '';
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Choice.Select(1);
  View.Memo := 'nur für uns';
  FComments.WindowClosed;
  ShowIssue('ATL-7', nil);
  Assert.AreEqual('nur für uns', View.Memo);
  Assert.AreEqual('Team B', SentFor);
end;

procedure TAtlasIssueAudienceTests.MovedTextKeepsItsGroup(AEditor: Boolean);

  procedure Move(const ANewKey: string);
  begin
    FComments.Moved(FContext.Current, TAtlasIssueHistoryEntry.Create(FContext.Current.Target, ANewKey));
    ShowIssue(ANewKey, nil);
  end;

begin
  if AEditor then
  begin
    UseDrafts;
  end;
  FDefault := '';
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Choice.Select(1);
  View.Memo := 'nur für uns';
  Move('WEB-1');
  Assert.AreEqual('nur für uns', View.Memo);
  Assert.AreEqual('Team B', SentFor);
  Assert.IsFalse(Choice.Audience.Limited, 'gesendet: Vorgabe des neuen Projekts');
  ShowIssue('ATL-2', nil);
  Assert.AreEqual('Team B', Choice.Audience.Group.Name, 'die Wahl im alten Projekt bleibt');
  Move('WEB-2');
  Assert.IsFalse(Choice.Audience.Limited, 'ohne Text');
end;

procedure TAtlasIssueAudienceTests.MovedDraftKeepsItsGroup;
begin
  UseDrafts;
  FDefault := '';
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Choice.Select(1);
  View.Memo := 'nur für uns';
  FComments.Moved(FContext.Current, TAtlasIssueHistoryEntry.Create(FContext.Current.Target, 'WEB-1'));
  ShowIssue('WEB-2', nil);
  Assert.IsFalse(Choice.Audience.Limited, 'ein anderes Issue des neuen Projekts');
  ShowIssue('WEB-1', nil);
  Assert.AreEqual('nur für uns', View.Memo);
  Assert.AreEqual('Team B', SentFor);
  Assert.IsFalse(Choice.Audience.Limited, 'gesendet: Vorgabe des neuen Projekts');
end;

procedure TAtlasIssueAudienceTests.StoredDraftKeepsItsGroup;
begin
  FDefault := '';
  UseDrafts;
  StoreForTeam('ATL-1');
  FDrafts.Add('ATL-2', 'für alle');
  ShowIssue('ATL-1', nil);
  Assert.AreEqual('Team B', Choice.Audience.Group.Name);
  ShowIssue('ATL-2', nil);
  Assert.AreEqual('für alle', View.Memo);
  Assert.IsFalse(Choice.Audience.Limited, 'der Entwurf ohne Gruppe');
  Assert.AreEqual('Team B', FGroups['ATL-1'].Name, 'beim Wechsel mit seiner Gruppe gespeichert');
  ShowIssue('ATL-1', nil);
  Assert.AreEqual('nur für uns', View.Memo);
  Assert.AreEqual('Team B', SentFor);
  Assert.IsFalse(Choice.Audience.Limited, 'gesendet');
end;

procedure TAtlasIssueAudienceTests.MovedDraftTakesItsGroup(AShown: Boolean);
begin
  FDefault := '';
  UseDrafts;
  StoreForTeam('ATL-1');
  if AShown then
  begin
    ShowIssue('ATL-1', nil);
  end;
  FComments.Moved(TAtlasIssueHistoryEntry.Create(Default(TAtlasTrackerTarget), 'ATL-1'),
    TAtlasIssueHistoryEntry.Create(Default(TAtlasTrackerTarget), 'WEB-1'));
  Assert.AreEqual('nur für uns', FDrafts['WEB-1']);
  Assert.AreEqual('Team B', FGroups['WEB-1'].Name);
  StoreForTeam('ATL-5');
  ShowIssue('ATL-5', nil);
  Assert.AreEqual('Team B', Choice.Audience.Group.Name);
  ShowIssue('ATL-6', nil);
  Assert.IsFalse(Choice.Audience.Limited, 'nichts bleibt am Projekt hängen');
end;

procedure TAtlasIssueAudienceTests.NewChoiceForKeptTextStays;
begin
  FDefault := '';
  ShowIssue('ATL-1', TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  View.Memo := 'steht noch';
  FComments.WindowClosed;
  FComments.UpdateWrite;
  Choice.Select(1);
  Assert.AreEqual('Team B', SentFor);
  Assert.AreEqual('', View.Memo);
  Assert.AreEqual('Team B', SentFor, 'auch der nächste Kommentar');
  View.Memo := 'noch einer';
  FComments.WindowClosed;
  Assert.AreEqual('Team B', SentFor, 'beim zweiten Schließen wieder die Wahl zum Text');
  Assert.IsFalse(Choice.Audience.Limited);
end;

procedure TAtlasIssueAudienceTests.ChoiceAfterKeptOneStays;
begin
  ShowIssue('ATL-1', nil);
  View.Memo := 'steht noch';
  FComments.WindowClosed;
  View.Memo := '';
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
