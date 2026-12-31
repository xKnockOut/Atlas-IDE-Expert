/// <summary>Tests der Stimmen, Personen und Reaktionen im Fenster „Atlas-Issue“ (#2455, #2457): was zu sehen und
/// anzuklicken ist, neuer Stand ohne Neuaufbau, Auswahl „＋“.</summary>
/// <remarks>Geprüft wird am ganzen Frame, wie ihn die Steuerung anspricht. Schilder, Maus und Tasten der Leisten prüfen
/// deren eigene Tests.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Reactions.Tests;

interface

uses
  Vcl.Controls,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ReactionsView,
  Atlas.IDE.Tracker.Issues.Hosting.CommentHead,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Reactions;

type
  /// <summary>Tests von TAtlasIssueReactionsPart in einem Frame.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueReactionsPartTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Fenster, auf dem der Frame liegt.</summary>
    FHost: TForm;
    /// <summary>Der Frame; gehört FHost.</summary>
    FFrame: TAtlasIssueFrame;
    /// <summary>Der Teil des Frames.</summary>
    FPart: TAtlasIssueReactionsPart;
    /// <summary>Issue der Tests: 7 Stimmen, Kommentare „c1“ (Daumen 3, eigene Augen 1), „c2“ ohne Reaktion und einer
    /// ohne ID.</summary>
    FDetails: TAtlasTrackerDetails;
    /// <summary>Alles erlaubt, Auswahl „thumbs-up“, „eyes“, „rocket“.</summary>
    FRules: TAtlasIssueReactionsRules;
    /// <summary>Gemeldete Wünsche, z. B. „+Stimme -c1:eyes“.</summary>
    FLog: string;
    /// <summary>AWish mit Vorzeichen in FLog aufschreiben.</summary>
    procedure Log(AOn: Boolean; const AWish: string);
    /// <summary>Gemeldete Wünsche, danach leer.</summary>
    function Taken: string;
    /// <summary>FDetails im Frame zeigen, dabei FRules setzen.</summary>
    procedure ShowIssue;
    /// <summary>Text des Abzeichens der Stimmen; '' ohne.</summary>
    function VotesText: string;
    /// <summary>Tooltip des letzten Abzeichens.</summary>
    function VotesHint: string;
    /// <summary>Texte der sichtbaren Reaktionen unter ACommentId, durch „|“ getrennt; „-“ ohne Zeile.</summary>
    function RowText(const ACommentId: string): string;
    /// <summary>Kopf des Kommentars AIndex (nur gezeigte zählen).</summary>
    function HeadAt(AIndex: Integer): TAtlasIssueCommentHead;
    /// <summary>Abzeichen der Stimmen auslösen; gesperrt ohne Wirkung.</summary>
    /// <remarks>Mit der Taste statt der Maus: Ohne gezeigtes Fenster steht die Lage der Schilder nicht fest.</remarks>
    procedure ClickVotes;
    /// <summary>Anklickbares Schild AIndex unter ACommentId auslösen; gesperrt ohne Wirkung.</summary>
    procedure ClickRow(const ACommentId: string; AIndex: Integer);
  public
    /// <summary>Frame auf einem Fenster, der Wünsche aufschreibt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Fenster frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Stimmen als letztes Abzeichen; eine Stimme heißt „1 Stimme“.</summary>
    [Test]
    procedure VotesAreTheLastBadge;
    /// <summary>Kein Abzeichen: abgeschaltet, unbekannt oder keine Stimme und kein Stimmrecht.</summary>
    [Test]
    procedure VotesOnlyWhenUseful;
    /// <summary>Klick stimmt ab bzw. nimmt die Stimme zurück; die eigene ist hervorgehoben.</summary>
    [Test]
    procedure ClickVotesAndTakesBack;
    /// <summary>Eigenes Issue und gesperrt: kein Klick, der Tooltip nennt den Grund.</summary>
    [Test]
    procedure LockedVotesNameTheReason;
    /// <summary>Eigene Stimme an einem Duplikat: kein Klick, der Tooltip nennt den Grund.</summary>
    [Test]
    procedure VoteOnDuplicateIsLocked;
    /// <summary>Neuer Stand der Stimmen: dasselbe Steuerelement, auch nach einem Neuaufbau noch.</summary>
    [Test]
    procedure ShowVotesKeepsTheControl;
    /// <summary>Kopf mit Name und Zeit wie bisher; der Tooltip nennt beides ungekürzt.</summary>
    [Test]
    procedure HeadNamesAuthorAndTime;
    /// <summary>Kommentar ohne Person (alter Zwischenspeicher): Person aus dem Namen.</summary>
    [Test]
    procedure HeadTakesPersonFromAuthor;
    /// <summary>Hervorgehobener Kommentar einer Meldung: sein Kopf ist der Anker.</summary>
    [Test]
    procedure AnchorIsTheHead;
    /// <summary>Zeile nur mit Reaktionen oder wenn man reagieren kann; ohne ID des Kommentars nie.</summary>
    [Test]
    procedure RowOnlyWhenUseful;
    /// <summary>Klick auf eine Reaktion meldet Kommentar, Name und Richtung.</summary>
    [Test]
    procedure ClickReportsTheComment;
    /// <summary>Neuer Stand: dasselbe Steuerelement; eine neue Zeile macht die Karte höher, eine leere wieder
    /// niedriger.</summary>
    [Test]
    procedure ShowReactionsResizesTheCard;
    /// <summary>Neuer Stand im Klick selbst, der die angeklickte Zeile wegnimmt.</summary>
    [Test]
    procedure RowMayVanishInItsClick;
    /// <summary>Kommentar eingeklappt oder unbekannt: kein Fehler; nach dem Aufklappen der neue Stand.</summary>
    [Test]
    procedure CollapsedCommentGetsItsState;
    /// <summary>Der Aufrufer behält seine Kommentare, wie sie waren (sein Zwischenspeicher teilt das Array).</summary>
    [Test]
    procedure CallerKeepsItsComments;
    /// <summary>Andere Regeln wirken sofort, ohne Neuaufbau.</summary>
    [Test]
    procedure RulesApplyWithoutRebuild;
    /// <summary>Dasselbe Issue neu gezeigt (nach jedem Klick): Fokus und Schild der Tasten bleiben an ihrem
    /// Kommentar.</summary>
    [Test]
    procedure FocusSurvivesTheReload;
    /// <summary>Dasselbe für das Abzeichen der Stimmen.</summary>
    [Test]
    procedure VotesKeepTheFocus;
    /// <summary>Anderes Issue, Fokus woanders oder Zeile verschwunden: Niemand bekommt den Fokus.</summary>
    [Test]
    procedure FocusIsNotTaken;
    /// <summary>„＋“ öffnet seine Auswahl erst nach dem Klick.</summary>
    [Test]
    procedure MenuOpensAfterTheClick;
    /// <summary>Auswahl: eigene mit Häkchen; ein Eintrag meldet den Kommentar, zu dem sie geöffnet wurde, auch wenn
    /// der Inhalt inzwischen neu gebaut ist.</summary>
    [Test]
    procedure MenuOutlivesARebuild;
    /// <summary>Kommt ein anderes Issue, während die Auswahl offen ist, meldet sie nichts mehr.</summary>
    [Test]
    procedure MenuOfAnotherIssueIsSilent;
    /// <summary>Ohne Issue: Regeln und Stände stören nicht.</summary>
    [Test]
    procedure WithoutIssueNothingHappens;
    /// <summary>Texte der Stimmen auf Englisch.</summary>
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.ChipBar.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TestSupport;

const
  /// <summary>Jetzt der Tests.</summary>
  cNow = 46323.5;
  /// <summary>Zeichen der Reaktionen.</summary>
  cThumb = #$D83D#$DC4D;
  cEyes = #$D83D#$DC40;
  cRocket = #$D83D#$DE80;
  /// <summary>Beginnt den Text des Abzeichens der Stimmen.</summary>
  cVoteMark = '▲';

/// <summary>Stimmen, wie der Tracker sie liefert.</summary>
function Votes(ACount: Integer; AOwn, AMine: Boolean): TAtlasTrackerVotes;
begin
  Result := Default(TAtlasTrackerVotes);
  Result.Known := True;
  Result.Count := ACount;
  Result.Own := AOwn;
  Result.Mine := AMine;
end;

/// <summary>Eine Reaktion mit den Personen APeople.</summary>
function Reaction(const AName: string; ACount: Integer; AOwn: Boolean; const APeople: TArray<string>):
  TAtlasTrackerReaction;
begin
  Result := Default(TAtlasTrackerReaction);
  Result.Name := AName;
  Result.Count := ACount;
  Result.Own := AOwn;
  Result.People := APeople;
end;

/// <summary>Nur die eigene Reaktion AName.</summary>
function OwnReaction(const AName: string): TArray<TAtlasTrackerReaction>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Reaction(AName, 1, True, nil);
end;

/// <summary>Kommentar AId von AAuthor, ohne Person und Reaktionen.</summary>
function Comment(const AId, AAuthor: string): TAtlasTrackerComment;
begin
  Result := Default(TAtlasTrackerComment);
  Result.Id := AId;
  Result.Author := AAuthor;
  Result.Created := cNow - 3;
  Result.Text := 'Text von ' + AAuthor;
end;

/// <summary>Teil des Frames AFrame.</summary>
/// <remarks>Eigene Routine: Das Interface gehört dem Frame und muss vor ihm losgelassen sein.</remarks>
function PartOf(AFrame: TAtlasIssueFrame): TAtlasIssueReactionsPart;
begin
  Result := AFrame.ViewParts.Reactions as TAtlasIssueReactionsPart;
end;

{ TAtlasIssueReactionsPartTests }

procedure TAtlasIssueReactionsPartTests.Setup;
var
  mEvents: TAtlasIssueReactionsEvents;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := '';
  FDetails := TAtlasTrackerDetails.Empty;
  FDetails.Key := 'ATL-1';
  FDetails.State := 'Open';
  FDetails.Votes := Votes(7, False, False);
  SetLength(FDetails.Comments, 3);
  FDetails.Comments[0] := Comment('c1', 'Anna Berger');
  FDetails.Comments[0].User := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  SetLength(FDetails.Comments[0].Reactions, 2);
  FDetails.Comments[0].Reactions[0] := Reaction('thumbs-up', 3, False, TArray<string>.Create('Ben', 'Carl', 'Dora'));
  FDetails.Comments[0].Reactions[1] := Reaction('eyes', 1, True, nil);
  FDetails.Comments[1] := Comment('c2', 'Ben');
  FDetails.Comments[2] := Comment('', 'Carl');
  FDetails.Comments[2].Reactions := OwnReaction('eyes');
  FRules := Default(TAtlasIssueReactionsRules);
  FRules.Shown := True;
  FRules.Names := TArray<string>.Create('thumbs-up', 'eyes', 'rocket');
  FHost := TForm.CreateNew(nil);
  FHost.Width := 700;
  FHost.Height := 600;
  FFrame := NewFrame(FHost, TAtlasIssueViewRules.Create);
  FFrame.Parent := FHost;
  FPart := PartOf(FFrame);
  mEvents := Default(TAtlasIssueReactionsEvents);
  mEvents.Vote :=
    procedure(AOn: Boolean)
    begin
      Log(AOn, 'Stimme');
    end;
  mEvents.React :=
    procedure(ACommentId, AName: string; AOn: Boolean)
    begin
      Log(AOn, ACommentId + ':' + AName);
    end;
  FPart.SetEvents(mEvents);
end;

procedure TAtlasIssueReactionsPartTests.TearDown;
begin
  FPart := nil;
  FFrame := nil;
  FreeAndNil(FHost);
  FDetails := Default(TAtlasTrackerDetails);
  FRules := Default(TAtlasIssueReactionsRules);
  FLog := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueReactionsPartTests.Log(AOn: Boolean; const AWish: string);
const
  cSigns: array[Boolean] of string = ('-', '+');
begin
  FLog := Trim(FLog + ' ' + cSigns[AOn] + AWish);
end;

function TAtlasIssueReactionsPartTests.Taken: string;
begin
  Result := FLog;
  FLog := '';
end;

procedure TAtlasIssueReactionsPartTests.ShowIssue;
begin
  FPart.SetRules(FRules);
  FFrame.ShowDetails(FDetails, cNow, '', False);
end;

function TAtlasIssueReactionsPartTests.VotesText: string;
var
  mTexts: TArray<string>;
begin
  mTexts := FFrame.Content.Badges.Texts;
  Result := mTexts[High(mTexts)];
  if not Result.StartsWith(cVoteMark) then
  begin
    Result := '';
  end;
end;

function TAtlasIssueReactionsPartTests.VotesHint: string;
begin
  Result := FFrame.Content.Badges.Hints[High(FFrame.Content.Badges.Hints)];
end;

function TAtlasIssueReactionsPartTests.RowText(const ACommentId: string): string;
var
  mBar: TAtlasIssueCommentReactions;
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  Result := '-';
  mBar := FPart.BarOf(ACommentId);
  if (mBar <> nil) and mBar.Visible then
  begin
    mTexts := nil;
    SetLength(mTexts, Length(mBar.Chips));
    for mIndex := 0 to High(mTexts) do
    begin
      mTexts[mIndex] := mBar.Chips[mIndex].Text;
    end;
    Result := string.Join('|', mTexts);
  end;
end;

function TAtlasIssueReactionsPartTests.HeadAt(AIndex: Integer): TAtlasIssueCommentHead;
var
  mIndex, mFound: Integer;
begin
  Result := nil;
  mFound := 0;
  for mIndex := 0 to FFrame.ComponentCount - 1 do
  begin
    if FFrame.Components[mIndex] is TAtlasIssueCommentHead then
    begin
      if mFound = AIndex then
      begin
        Result := TAtlasIssueCommentHead(FFrame.Components[mIndex]);
      end;
      Inc(mFound);
    end;
  end;
end;

procedure TAtlasIssueReactionsPartTests.ClickVotes;
begin
  // Das einzige anklickbare Abzeichen.
  FFrame.Content.Badges.HandleNeeded;
  TAtlasChipBarUser.Press(FFrame.Content.Badges, VK_RETURN);
end;

procedure TAtlasIssueReactionsPartTests.ClickRow(const ACommentId: string; AIndex: Integer);
var
  mBar: TAtlasIssueCommentReactions;
  mStep: Integer;
begin
  mBar := FPart.BarOf(ACommentId);
  mBar.HandleNeeded;
  for mStep := 1 to High(mBar.Chips) do
  begin
    TAtlasChipBarUser.Press(mBar, VK_LEFT);
  end;
  for mStep := 1 to AIndex do
  begin
    TAtlasChipBarUser.Press(mBar, VK_RIGHT);
  end;
  TAtlasChipBarUser.Press(mBar, VK_RETURN);
end;

procedure TAtlasIssueReactionsPartTests.VotesAreTheLastBadge;
begin
  ShowIssue;
  Assert.AreEqual('Open', FFrame.Content.Badges.Texts[0]);
  Assert.AreEqual('▲ 7 Stimmen', VotesText);
  Assert.AreEqual('Abstimmen', VotesHint);
  FDetails.Votes := Votes(1, False, False);
  ShowIssue;
  Assert.AreEqual('▲ 1 Stimme', VotesText);
end;

procedure TAtlasIssueReactionsPartTests.VotesOnlyWhenUseful;
begin
  FRules.Shown := False;
  ShowIssue;
  Assert.AreEqual('', VotesText, 'abgeschaltet');
  FRules.Shown := True;
  FDetails.Votes := Default(TAtlasTrackerVotes);
  ShowIssue;
  Assert.AreEqual('', VotesText, 'der Tracker nennt keine');
  FDetails.Votes := Votes(0, False, False);
  ShowIssue;
  Assert.AreEqual('▲ 0 Stimmen', VotesText, 'man kann die erste geben');
  FDetails.Votes := Votes(0, False, True);
  ShowIssue;
  Assert.AreEqual('▲ 0 Stimmen', VotesText, 'eigenes Issue: der Tooltip sagt, warum man nicht stimmen kann');
  Assert.AreEqual('Für eigene Issues kann man nicht stimmen.', VotesHint);
  ClickVotes;
  Assert.AreEqual('', Taken, 'nicht anklickbar');
  FDetails.Votes := Votes(0, False, False);
  FRules.VoteLock := 'Kein Token';
  ShowIssue;
  Assert.AreEqual('', VotesText, 'gesperrt');
end;

procedure TAtlasIssueReactionsPartTests.ClickVotesAndTakesBack;
begin
  ShowIssue;
  ClickVotes;
  Assert.AreEqual('+Stimme', Taken);
  Assert.IsFalse(FFrame.Content.Badges.Chips[High(FFrame.Content.Badges.Chips)].Active);
  FPart.ShowVotes(Votes(8, True, False));
  Assert.AreEqual('Eigene Stimme zurücknehmen', VotesHint);
  Assert.IsTrue(FFrame.Content.Badges.Chips[High(FFrame.Content.Badges.Chips)].Active, 'hervorgehoben');
  ClickVotes;
  Assert.AreEqual('-Stimme', Taken);
  FPart.SetEvents(Default(TAtlasIssueReactionsEvents));
  ClickVotes;
  Assert.AreEqual('', Taken, 'ohne Empfänger geschieht nichts');
end;

procedure TAtlasIssueReactionsPartTests.LockedVotesNameTheReason;
begin
  FDetails.Votes := Votes(7, False, True);
  FRules.VoteLock := 'Kein Token';
  ShowIssue;
  Assert.AreEqual('Für eigene Issues kann man nicht stimmen.', VotesHint);
  Assert.IsFalse(FFrame.Content.Badges.TabStop);
  ClickVotes;
  Assert.AreEqual('', Taken);
  FDetails.Votes := Votes(7, True, False);
  ShowIssue;
  Assert.AreEqual('Kein Token', VotesHint);
  Assert.IsTrue(FFrame.Content.Badges.Chips[High(FFrame.Content.Badges.Chips)].Active, 'eigene bleibt erkennbar');
  ClickVotes;
  Assert.AreEqual('', Taken);
end;

procedure TAtlasIssueReactionsPartTests.VoteOnDuplicateIsLocked;
begin
  FDetails.Votes := Votes(7, True, False);
  FDetails.Votes.OnDuplicate := True;
  ShowIssue;
  Assert.AreEqual('▲ 7 Stimmen', VotesText);
  Assert.AreEqual('Die eigene Stimme steht an einem Duplikat und lässt sich nur dort zurücknehmen.', VotesHint);
  Assert.IsTrue(FFrame.Content.Badges.Chips[High(FFrame.Content.Badges.Chips)].Active, 'eigene bleibt erkennbar');
  Assert.IsFalse(FFrame.Content.Badges.TabStop);
  ClickVotes;
  Assert.AreEqual('', Taken);
end;

procedure TAtlasIssueReactionsPartTests.ShowVotesKeepsTheControl;
var
  mBadges: TAtlasIssueBadgeBar;
begin
  ShowIssue;
  mBadges := FFrame.Content.Badges;
  FPart.ShowVotes(Votes(8, True, False));
  Assert.AreSame(mBadges, FFrame.Content.Badges, 'kein Neuaufbau');
  Assert.AreEqual('▲ 8 Stimmen', VotesText);
  Assert.AreEqual('Open', mBadges.Texts[0]);
  Assert.AreEqual(8, FFrame.GetState.Details.Votes.Count);
  FFrame.ApplyColors(TAtlasColors.Dark);
  Assert.AreEqual('▲ 8 Stimmen', VotesText, 'nach dem Wechsel des Themas');
  FPart.ShowVotes(Default(TAtlasTrackerVotes));
  Assert.AreEqual('', VotesText, 'fällt weg');
end;

procedure TAtlasIssueReactionsPartTests.HeadNamesAuthorAndTime;
begin
  ShowIssue;
  Assert.AreEqual('Anna Berger · ' + TAtlasIssueTimeText.Age(cNow - 3, cNow), HeadAt(0).Text);
  Assert.AreEqual('Anna Berger · ' + TAtlasIssueTimeText.Absolute(cNow - 3), HeadAt(0).Hint);
  Assert.AreEqual('anna', HeadAt(0).User.Login);
end;

procedure TAtlasIssueReactionsPartTests.HeadTakesPersonFromAuthor;
begin
  ShowIssue;
  Assert.AreEqual('', HeadAt(1).User.Login);
  Assert.AreEqual('Ben', HeadAt(1).User.Name);
  FDetails.Comments[1].Created := 0;
  ShowIssue;
  Assert.AreEqual('Ben', HeadAt(1).Hint, 'Zeit unbekannt');
end;

procedure TAtlasIssueReactionsPartTests.AnchorIsTheHead;
begin
  FDetails.Comments[1].Created := cNow - 1;
  FDetails.Comments[2].Created := cNow - 0.5;
  FFrame.SetAnchor(FDetails.Comments[1].Created);
  ShowIssue;
  Assert.AreEqual(1, FFrame.Content.AnchorComment);
  Assert.AreSame(HeadAt(1), FFrame.Content.AnchorHead);
end;

procedure TAtlasIssueReactionsPartTests.RowOnlyWhenUseful;
begin
  ShowIssue;
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1|+', RowText('c1'));
  Assert.AreEqual('Ben, Carl und Dora', FPart.BarOf('c1').Chips[0].Hint);
  Assert.IsTrue(FPart.BarOf('c1').Chips[1].Active, 'eigene hervorgehoben');
  Assert.AreEqual('+', RowText('c2'), 'noch keine Reaktion');
  Assert.IsNull(FPart.BarOf(''), 'ohne ID lässt sich nicht reagieren');
  FRules.Names := nil;
  ShowIssue;
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1', RowText('c1'));
  Assert.AreEqual('-', RowText('c2'), 'nichts zu wählen');
  FRules.Names := TArray<string>.Create('eyes');
  FRules.ReactLock := 'Kein Token';
  ShowIssue;
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1', RowText('c1'));
  Assert.AreEqual('-', RowText('c2'), 'gesperrt');
  FRules.Shown := False;
  ShowIssue;
  Assert.AreEqual('-', RowText('c1'), 'abgeschaltet');
end;

procedure TAtlasIssueReactionsPartTests.ClickReportsTheComment;
begin
  ShowIssue;
  ClickRow('c1', 0);
  ClickRow('c1', 1);
  Assert.AreEqual('+c1:thumbs-up -c1:eyes', Taken);
  FPart.SetEvents(Default(TAtlasIssueReactionsEvents));
  ClickRow('c1', 0);
  Assert.AreEqual('', Taken, 'ohne Empfänger geschieht nichts');
end;

procedure TAtlasIssueReactionsPartTests.ShowReactionsResizesTheCard;
var
  mBar: TAtlasIssueCommentReactions;
  mCard, mNext: TWinControl;
  mHeight: Integer;
begin
  FRules.Names := nil;
  ShowIssue;
  mBar := FPart.BarOf('c2');
  mBar.HandleNeeded;
  mCard := mBar.Parent;
  mNext := HeadAt(2).Parent;
  mHeight := mCard.Height;
  FPart.ShowReactions('c2', OwnReaction('rocket'));
  Assert.AreSame(mBar, FPart.BarOf('c2'), 'kein Neuaufbau');
  Assert.AreEqual(cRocket + ' 1', RowText('c2'));
  Assert.IsTrue(mCard.Height > mHeight, 'Karte wächst mit');
  Assert.IsTrue(mBar.Top + mBar.Height <= mCard.Height, 'Zeile liegt in der Karte');
  Assert.IsTrue(mNext.Top >= mCard.Top + mCard.Height, 'nächster Kommentar rückt nach');
  FPart.ShowReactions('c2', nil);
  Assert.AreEqual('-', RowText('c2'));
  Assert.AreEqual(mHeight, mCard.Height, 'wieder ohne Zeile');
end;

procedure TAtlasIssueReactionsPartTests.RowMayVanishInItsClick;
var
  mEvents: TAtlasIssueReactionsEvents;
begin
  FRules.Names := nil;
  FDetails.Comments[1].Reactions := OwnReaction('eyes');
  ShowIssue;
  mEvents := Default(TAtlasIssueReactionsEvents);
  mEvents.React :=
    procedure(ACommentId, AName: string; AOn: Boolean)
    begin
      FPart.ShowReactions(ACommentId, nil);
    end;
  FPart.SetEvents(mEvents);
  ClickRow('c2', 0);
  Assert.AreEqual('-', RowText('c2'));
  Assert.IsNotNull(FPart.BarOf('c2'), 'verborgen, nicht freigegeben');
end;

procedure TAtlasIssueReactionsPartTests.CollapsedCommentGetsItsState;
var
  mIndex: Integer;
begin
  SetLength(FDetails.Comments, TAtlasIssuePreview.cShownComments + 1);
  for mIndex := 1 to High(FDetails.Comments) do
  begin
    FDetails.Comments[mIndex] := Comment('c' + IntToStr(mIndex + 1), 'Ben');
  end;
  ShowIssue;
  Assert.IsNull(FPart.BarOf('c1'), 'eingeklappt');
  FPart.ShowReactions('c1', OwnReaction('rocket'));
  FPart.ShowReactions('c99', OwnReaction('rocket'));
  FPart.ShowReactions('', OwnReaction('rocket'));
  FFrame.Content.Older.OnClick(FFrame.Content.Older);
  FFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
  Assert.AreEqual(cRocket + ' 1|+', RowText('c1'));
  Assert.AreEqual('+', RowText('c2'), 'die anderen unverändert');
end;

procedure TAtlasIssueReactionsPartTests.CallerKeepsItsComments;
begin
  ShowIssue;
  FPart.ShowReactions('c1', nil);
  Assert.AreEqual('+', RowText('c1'));
  Assert.AreEqual(2, Integer(Length(FDetails.Comments[0].Reactions)));
  Assert.AreEqual(0, Integer(Length(FFrame.GetState.Details.Comments[0].Reactions)));
end;

procedure TAtlasIssueReactionsPartTests.RulesApplyWithoutRebuild;
var
  mBadges: TAtlasIssueBadgeBar;
  mBar: TAtlasIssueCommentReactions;
begin
  ShowIssue;
  mBadges := FFrame.Content.Badges;
  mBar := FPart.BarOf('c1');
  FRules.VoteLock := 'Nur lesend';
  FRules.ReactLock := 'Kein Token';
  FPart.SetRules(FRules);
  Assert.AreEqual('Nur lesend', VotesHint);
  Assert.AreEqual(cThumb + ' 3|' + cEyes + ' 1', RowText('c1'));
  Assert.AreEqual('1 Person'#13#10'Kein Token', mBar.Chips[1].Hint);
  Assert.AreEqual('-', RowText('c2'));
  ClickRow('c1', 0);
  Assert.AreEqual('', Taken);
  FRules.VoteLock := '';
  FRules.ReactLock := '';
  FPart.SetRules(FRules);
  Assert.AreEqual('Abstimmen', VotesHint);
  Assert.AreEqual('+', RowText('c2'));
  FRules.Names := nil;
  FPart.SetRules(FRules);
  Assert.AreEqual('-', RowText('c2'), 'nichts mehr zu wählen');
  FRules.Shown := False;
  FPart.SetRules(FRules);
  Assert.AreEqual('', VotesText);
  Assert.AreEqual('-', RowText('c1'));
  Assert.AreSame(mBadges, FFrame.Content.Badges, 'kein Neuaufbau');
  Assert.AreSame(mBar, FPart.BarOf('c1'));
end;

procedure TAtlasIssueReactionsPartTests.FocusSurvivesTheReload;
var
  mBar: TAtlasIssueCommentReactions;
begin
  FHost.Show;
  ShowIssue;
  mBar := FPart.BarOf('c1');
  mBar.SetFocus;
  // Die Tasten beginnen bei „＋“.
  TAtlasChipBarUser.Press(mBar, VK_LEFT);
  // Inzwischen hat jemand anders reagiert: Das Schild wird am Namen wiedergefunden.
  FDetails.Comments[0].Reactions := [Reaction('rocket', 1, False, nil), Reaction('thumbs-up', 3, False, nil),
    Reaction('eyes', 1, True, nil)];
  ShowIssue;
  mBar := FPart.BarOf('c1');
  Assert.IsTrue(mBar.Focused);
  TAtlasChipBarUser.Press(mBar, VK_RETURN);
  Assert.AreEqual('-c1:eyes', Taken);
  TAtlasChipBarUser.Press(mBar, VK_RIGHT);
  FDetails.Comments[0].Reactions := nil;
  ShowIssue;
  Assert.IsTrue(FPart.BarOf('c1').Focused);
  TAtlasChipBarUser.Press(FPart.BarOf('c1'), VK_RETURN);
  Assert.AreEqual('', Taken, '„＋“ bleibt „＋“');
end;

procedure TAtlasIssueReactionsPartTests.VotesKeepTheFocus;
begin
  FHost.Show;
  ShowIssue;
  FFrame.Content.Badges.SetFocus;
  FDetails.Votes := Votes(8, True, False);
  ShowIssue;
  Assert.IsTrue(FFrame.Content.Badges.Focused);
  TAtlasChipBarUser.Press(FFrame.Content.Badges, VK_RETURN);
  Assert.AreEqual('-Stimme', Taken);
  FRules.VoteLock := 'Kein Token';
  ShowIssue;
  Assert.IsFalse(FFrame.Content.Badges.Focused, 'nichts mehr anzuklicken');
end;

procedure TAtlasIssueReactionsPartTests.FocusIsNotTaken;
begin
  FHost.Show;
  ShowIssue;
  ShowIssue;
  Assert.IsFalse(FPart.BarOf('c1').Focused or FFrame.Content.Badges.Focused, 'niemand hatte ihn');
  FPart.BarOf('c1').SetFocus;
  FDetails.Page := 'https://example.com/anderes';
  ShowIssue;
  Assert.IsFalse(FPart.BarOf('c1').Focused, 'gleiche Kennung in einem anderen Projekt');
  FPart.BarOf('c2').SetFocus;
  FRules.Names := nil;
  FPart.SetRules(FRules);
  ShowIssue;
  Assert.IsFalse(FPart.BarOf('c2').Focused, 'Zeile ist nicht mehr zu sehen');
end;

procedure TAtlasIssueReactionsPartTests.MenuOpensAfterTheClick;
begin
  ShowIssue;
  ClickRow('c1', 2);
  Assert.IsNull(FPart.Menu, 'noch nicht offen');
  Assert.AreEqual('', Taken);
end;

procedure TAtlasIssueReactionsPartTests.MenuOutlivesARebuild;
begin
  ShowIssue;
  Assert.IsTrue(FPart.PrepareMenu('c1'));
  Assert.AreEqual(3, Integer(FPart.Menu.Items.Count));
  Assert.IsFalse(FPart.Menu.Items[0].Checked, 'nur von anderen');
  Assert.IsTrue(FPart.Menu.Items[1].Checked, 'eigene');
  // Der neu gelesene Stand trifft ein, während die Auswahl offen ist.
  ShowIssue;
  FPart.Menu.Items[1].Click;
  FPart.Menu.Items[2].Click;
  Assert.AreEqual('-c1:eyes +c1:rocket', Taken);
  Assert.IsTrue(FPart.PrepareMenu('c2'));
  Assert.IsFalse(FPart.Menu.Items[1].Checked);
  FPart.Menu.Items[1].Click;
  Assert.AreEqual('+c2:eyes', Taken);
end;

procedure TAtlasIssueReactionsPartTests.MenuOfAnotherIssueIsSilent;
begin
  ShowIssue;
  Assert.IsTrue(FPart.PrepareMenu('c1'));
  FDetails.Key := 'ATL-2';
  FDetails.Comments := nil;
  ShowIssue;
  FPart.Menu.Items[1].Click;
  Assert.AreEqual('', Taken);
  Assert.IsFalse(FPart.PrepareMenu('c1'), 'kein solcher Kommentar');
end;

procedure TAtlasIssueReactionsPartTests.WithoutIssueNothingHappens;
begin
  FPart.SetRules(FRules);
  FPart.ShowVotes(Votes(8, True, False));
  FPart.ShowReactions('c1', OwnReaction('eyes'));
  Assert.IsFalse(FPart.PrepareMenu('c1'));
  ShowIssue;
  Assert.AreEqual('▲ 7 Stimmen', VotesText, 'es gilt der Stand des Issues');
  FFrame.ShowEmpty;
  FPart.SetRules(FRules);
  FPart.ShowVotes(Votes(8, True, False));
  FPart.ShowReactions('c1', OwnReaction('eyes'));
  Assert.IsFalse(FFrame.GetState.Details.Votes.Known);
  Assert.IsNull(FPart.BarOf('c1'));
end;

procedure TAtlasIssueReactionsPartTests.EnglishTexts;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  ShowIssue;
  Assert.AreEqual('▲ 7 votes', VotesText);
  Assert.AreEqual('Vote', VotesHint);
  FPart.ShowVotes(Votes(1, True, False));
  Assert.AreEqual('▲ 1 vote', VotesText);
  Assert.AreEqual('Withdraw your vote', VotesHint);
  FPart.ShowVotes(Votes(1, False, True));
  Assert.AreEqual('You cannot vote for your own issues.', VotesHint);
  FDetails.Votes := Votes(1, True, False);
  FDetails.Votes.OnDuplicate := True;
  FPart.ShowVotes(FDetails.Votes);
  Assert.AreEqual('Your vote is on a duplicate and can only be withdrawn there.', VotesHint);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueReactionsPartTests);

end.
