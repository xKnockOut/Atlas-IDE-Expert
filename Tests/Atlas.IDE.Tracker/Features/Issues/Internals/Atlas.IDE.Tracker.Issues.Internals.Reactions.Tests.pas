/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Internals.Reactions (#2457): Zeichen je Name, Personen im Tooltip und der
/// sofort
/// gezeigte Stand nach einem Klick auf Reaktion bzw. Stimme.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.Reactions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Prüft TAtlasReactions.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasReactionsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TAtlasLanguage;
  public
    /// <summary>Merkt die Sprache und stellt Deutsch ein.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gleiche Bedeutung bei YouTrack und GitHub gibt dasselbe Zeichen; Groß-/Kleinschreibung egal.</summary>
    [Test]
    procedure SymbolOfBothTrackers;
    /// <summary>Jeder Name, den die Anbieter zur Auswahl stellen, hat ein Zeichen.</summary>
    [Test]
    procedure SymbolForEveryOfferedName;
    /// <summary>Ein unbekannter Name erscheint als Text statt zu fehlen.</summary>
    [Test]
    procedure UnknownNameStaysText;
    /// <summary>Alle Personen bekannt: Namen, der letzte mit „und“.</summary>
    [Test]
    procedure HintNamesEveryone;
    /// <summary>Weniger Namen als Reaktionen: „Anna, Ben und 3 weitere“.</summary>
    [Test]
    procedure HintCountsTheRest;
    /// <summary>Kein Name bekannt: nur die Zahl der Personen; ohne Personen kein Text.</summary>
    [Test]
    procedure HintWithoutNames;
    /// <summary>Höchstens cMaxPeople Namen, der Rest als Zahl; leere Namen zählen nur mit.</summary>
    [Test]
    procedure HintKeepsShort;
    /// <summary>Der Text folgt der Sprache der Oberfläche.</summary>
    [Test]
    procedure HintInEnglish;
    /// <summary>Reagieren auf eine vorhandene Reaktion zählt hoch und nennt die eigene Person.</summary>
    [Test]
    procedure ToggleOnCountsUp;
    /// <summary>Eine neue Reaktion kommt ans Ende.</summary>
    [Test]
    procedure ToggleOnAddsNewReaction;
    /// <summary>Entfernen zählt herunter, ohne OwnId und eigene Person; bei 0 fällt die Reaktion weg.</summary>
    [Test]
    procedure ToggleOffCountsDownAndDropsZero;
    /// <summary>Ist der gewünschte Stand schon da, ändert sich nichts.</summary>
    [Test]
    procedure ToggleTwiceKeepsState;
    /// <summary>YouTrack nennt Personen mit dem Anzeigenamen: Zurückgenommen verschwindet der, nicht der Anmeldename
    /// (#4333).</summary>
    [Test]
    procedure ToggleOffRemovesTheDisplayName;
    /// <summary>Anzeigename aus einer eigenen Reaktion oder einem eigenen Kommentar, sonst der Anmeldename, wo der
    /// Tracker ihn zeigt (#4333).</summary>
    [Test]
    procedure PersonNameIsKnownFromTheIssue;
    /// <summary>Die übergebene Liste bleibt, damit eine Ablehnung den alten Stand zurückholen kann.</summary>
    [Test]
    procedure ToggleKeepsOriginal;
    /// <summary>Stimmen zählen hoch und herunter, nie unter 0.</summary>
    [Test]
    procedure VotesToggle;
    /// <summary>Eigenes Issue, unbekannte Stimmen und schon erreichter Stand bleiben unverändert.</summary>
    [Test]
    procedure VotesStayWithoutRight;
    /// <summary>Ein Klick ändert nur seinen Kommentar bzw. die Stimme; die übergebenen Details bleiben.</summary>
    [Test]
    procedure ChangeHitsItsTarget;
    /// <summary>Ein Klick, der nichts ändern würde, ist keiner: schon erreichter Stand, eigenes Issue, unbekannter oder
    /// namenloser Kommentar.</summary>
    [Test]
    procedure OnlyRealChangesCount;
    /// <summary>Zwei Klicks treffen dasselbe Ziel, auch wenn der eine setzt und der andere entfernt.</summary>
    [Test]
    procedure TargetIgnoresTheDirection;
    /// <summary>Mehrere Klicks an demselben Stand; ohne den ersten steht dessen Ziel samt ID und Platz wie vorher da.
    /// </summary>
    [Test]
    procedure ChangesAddUp;
    /// <summary>Kurzabfrage ohne Kommentare: Zahl von ihr, eigene Stimme und eigenes Issue aus dem Zwischenspeicher.
    /// </summary>
    [Test]
    procedure QuickLookupKeepsOwnVote;
    /// <summary>Was der Tracker sicher sagt, gilt auch ohne Kommentare vor dem Gemerkten.</summary>
    [Test]
    procedure CertainAnswerBeatsTheCache;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Reactions;

/// <summary>Reaktion AName mit ACount Personen, davon mit Namen APeople.</summary>
function Reaction(const AName: string; ACount: Integer; const APeople: TArray<string>): TAtlasTrackerReaction;
begin
  Result := Default(TAtlasTrackerReaction);
  Result.Name := AName;
  Result.Count := ACount;
  Result.People := APeople;
end;

/// <summary>Reaktionen AReactions als „Name=Zahl[*][:OwnId] Personen“, mit „|“ getrennt; „*“ = eigene.</summary>
function Shown(const AReactions: TArray<TAtlasTrackerReaction>): string;
const
  cOwn: array[Boolean] of string = ('', '*');
var
  mReaction: TAtlasTrackerReaction;
begin
  Result := '';
  for mReaction in AReactions do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + Trim(mReaction.Name + '=' + IntToStr(mReaction.Count) + cOwn[mReaction.Own] + mReaction.OwnId +
      ' ' + string.Join(',', mReaction.People));
  end;
end;

/// <summary>Bekannte Stimmen: ACount, davon die eigene (AOwn).</summary>
function Votes(ACount: Integer; AOwn: Boolean): TAtlasTrackerVotes;
begin
  Result := Default(TAtlasTrackerVotes);
  Result.Known := True;
  Result.Count := ACount;
  Result.Own := AOwn;
end;

/// <summary>Issue mit 6 Stimmen und zwei Kommentaren: 4-1 mit AFirst, 4-2 mit einem „eyes“ von Anna.</summary>
function Details(const AFirst: TArray<TAtlasTrackerReaction>): TAtlasTrackerDetails;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Votes := Votes(6, False);
  SetLength(Result.Comments, 2);
  Result.Comments[0].Id := '4-1';
  Result.Comments[0].Reactions := AFirst;
  Result.Comments[1].Id := '4-2';
  Result.Comments[1].Reactions := [Reaction('eyes', 1, ['Anna'])];
end;

/// <summary>Stimmen und Reaktionen aller Kommentare von ADetails: „6; 4-1: …; 4-2: …“.</summary>
function Whole(const ADetails: TAtlasTrackerDetails): string;
const
  cOwn: array[Boolean] of string = ('', '*');
var
  mComment: TAtlasTrackerComment;
begin
  Result := IntToStr(ADetails.Votes.Count) + cOwn[ADetails.Votes.Own];
  for mComment in ADetails.Comments do
  begin
    Result := Result + '; ' + mComment.Id + ': ' + Shown(mComment.Reactions);
  end;
end;

/// <summary>Eigene Reaktion AName mit der ID AOwnId, dazu die von Anna.</summary>
function OwnReaction(const AName, AOwnId: string): TAtlasTrackerReaction;
begin
  Result := Reaction(AName, 2, ['Anna', 'Ich']);
  Result.Own := True;
  Result.OwnId := AOwnId;
end;

{ TAtlasReactionsTests }

procedure TAtlasReactionsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasReactionsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasReactionsTests.SymbolOfBothTrackers;
begin
  Assert.AreEqual(#$D83D#$DC4D, TAtlasReactions.Symbol('thumbs-up'));
  Assert.AreEqual(#$D83D#$DC4D, TAtlasReactions.Symbol('+1'));
  Assert.AreEqual(#$D83D#$DC4E, TAtlasReactions.Symbol('-1'));
  Assert.AreEqual(#$D83D#$DC4E, TAtlasReactions.Symbol('Thumbs-Down'), 'ohne Groß-/Kleinschreibung');
  Assert.AreEqual(#$2764, TAtlasReactions.Symbol('red-heart'));
  Assert.AreEqual(#$2764, TAtlasReactions.Symbol('heart'));
  Assert.AreEqual(#$D83C#$DF89, TAtlasReactions.Symbol('hooray'));
  Assert.AreEqual(#$D83C#$DF89, TAtlasReactions.Symbol('congratulations'));
  Assert.AreEqual(#$D83D#$DE80, TAtlasReactions.Symbol('rocket'));
  Assert.AreEqual(#$D83D#$DCAF, TAtlasReactions.Symbol('100'));
end;

procedure TAtlasReactionsTests.SymbolForEveryOfferedName;
const
  cNames: array[0..24] of string = ('thumbs-up', 'thumbs-down', 'red-heart', 'clapping', 'congratulations', 'joy',
    'surprised', 'tears', 'rocket', 'eyes', 'question', '100', 'ok', 'thanks', 'plus-one', 'minus-one', 'yes', 'no',
    'glad', '+1', '-1', 'laugh', 'hooray', 'confused', 'heart');
var
  mName: string;
begin
  for mName in cNames do
  begin
    Assert.AreNotEqual(mName, TAtlasReactions.Symbol(mName));
    Assert.IsTrue(Length(TAtlasReactions.Symbol(mName)) <= 2, mName);
  end;
end;

procedure TAtlasReactionsTests.UnknownNameStaysText;
begin
  Assert.AreEqual('party-parrot', TAtlasReactions.Symbol('party-parrot'));
  Assert.AreEqual('', TAtlasReactions.Symbol(''));
end;

procedure TAtlasReactionsTests.HintNamesEveryone;
begin
  Assert.AreEqual('Anna', TAtlasReactions.Hint(Reaction('eyes', 1, ['Anna'])));
  Assert.AreEqual('Anna und Ben', TAtlasReactions.Hint(Reaction('eyes', 2, ['Anna', 'Ben'])));
  Assert.AreEqual('Anna, Ben und Carla', TAtlasReactions.Hint(Reaction('eyes', 3, ['Anna', 'Ben', 'Carla'])));
end;

procedure TAtlasReactionsTests.HintCountsTheRest;
begin
  Assert.AreEqual('Anna, Ben und 3 weitere', TAtlasReactions.Hint(Reaction('eyes', 5, ['Anna', 'Ben'])));
  Assert.AreEqual('Anna und 1 weitere', TAtlasReactions.Hint(Reaction('eyes', 2, ['Anna'])));
end;

procedure TAtlasReactionsTests.HintWithoutNames;
begin
  Assert.AreEqual('4 Personen', TAtlasReactions.Hint(Reaction('eyes', 4, nil)));
  Assert.AreEqual('1 Person', TAtlasReactions.Hint(Reaction('eyes', 1, nil)));
  Assert.AreEqual('', TAtlasReactions.Hint(Reaction('eyes', 0, nil)));
end;

procedure TAtlasReactionsTests.HintKeepsShort;
var
  mPeople: TArray<string>;
  mIndex: Integer;
begin
  mPeople := nil;
  for mIndex := 1 to TAtlasReactions.cMaxPeople + 2 do
  begin
    mPeople := mPeople + ['P' + IntToStr(mIndex)];
  end;
  Assert.AreEqual('P1, P2, P3, P4, P5, P6, P7, P8, P9, P10 und 2 weitere',
    TAtlasReactions.Hint(Reaction('eyes', Integer(Length(mPeople)), mPeople)));
  Assert.AreEqual('Anna und 1 weitere', TAtlasReactions.Hint(Reaction('eyes', 2, ['', 'Anna'])));
end;

procedure TAtlasReactionsTests.HintInEnglish;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Anna, Ben and 3 more', TAtlasReactions.Hint(Reaction('eyes', 5, ['Anna', 'Ben'])));
  Assert.AreEqual('Anna and Ben', TAtlasReactions.Hint(Reaction('eyes', 2, ['Anna', 'Ben'])));
  Assert.AreEqual('4 people', TAtlasReactions.Hint(Reaction('eyes', 4, nil)));
end;

procedure TAtlasReactionsTests.ToggleOnCountsUp;
begin
  Assert.AreEqual('+1=3* Anna,Ben,Ich|eyes=1', Shown(TAtlasReactions.Toggled(
    [Reaction('+1', 2, ['Anna', 'Ben']), Reaction('eyes', 1, nil)], '+1', True, 'Ich')));
  Assert.AreEqual('+1=3* Anna,Ben', Shown(TAtlasReactions.Toggled([Reaction('+1', 2, ['Anna', 'Ben'])], '+1', True,
    '')), 'eigener Name unbekannt');
end;

procedure TAtlasReactionsTests.ToggleOnAddsNewReaction;
begin
  Assert.AreEqual('rocket=1* Ich', Shown(TAtlasReactions.Toggled(nil, 'rocket', True, 'Ich')));
  Assert.AreEqual('+1=2|rocket=1*', Shown(TAtlasReactions.Toggled([Reaction('+1', 2, nil)], 'rocket', True, '')));
end;

procedure TAtlasReactionsTests.ToggleOffCountsDownAndDropsZero;
var
  mOwn, mLast: TAtlasTrackerReaction;
begin
  mOwn := Reaction('+1', 2, ['Ich', 'Anna']);
  mOwn.Own := True;
  mOwn.OwnId := '7-3';
  mLast := Reaction('eyes', 1, ['Ich']);
  mLast.Own := True;
  Assert.AreEqual('+1=1 Anna|eyes=1* Ich', Shown(TAtlasReactions.Toggled([mOwn, mLast], '+1', False, 'ich')));
  Assert.AreEqual('+1=2*7-3 Ich,Anna', Shown(TAtlasReactions.Toggled([mOwn, mLast], 'eyes', False, 'Ich')));
end;

procedure TAtlasReactionsTests.ToggleTwiceKeepsState;
var
  mOwn: TAtlasTrackerReaction;
begin
  mOwn := Reaction('+1', 2, ['Anna', 'Ich']);
  mOwn.Own := True;
  mOwn.OwnId := '7-3';
  Assert.AreEqual('+1=2*7-3 Anna,Ich', Shown(TAtlasReactions.Toggled([mOwn], '+1', True, 'Ich')));
  Assert.AreEqual('eyes=1 Anna', Shown(TAtlasReactions.Toggled([Reaction('eyes', 1, ['Anna'])], 'eyes', False,
    'Ich')), 'fremde Reaktion bleibt');
  Assert.AreEqual('eyes=1 Anna', Shown(TAtlasReactions.Toggled([Reaction('eyes', 1, ['Anna'])], '+1', False, 'Ich')));
end;

procedure TAtlasReactionsTests.ToggleOffRemovesTheDisplayName;
var
  mOwn: TAtlasTrackerReaction;
begin
  mOwn := Reaction('+1', 2, ['Anna Berger', 'Ben']);
  mOwn.Own := True;
  mOwn.OwnName := 'Anna Berger';
  Assert.AreEqual('+1=1 Ben', Shown(TAtlasReactions.Toggled([mOwn], '+1', False, 'anna')));
  Assert.AreEqual('', TAtlasReactions.Toggled([mOwn], '+1', False, 'anna')[0].OwnName);
  Assert.AreEqual('Anna', TAtlasReactions.Toggled(nil, '+1', True, 'Anna')[0].OwnName);
end;

procedure TAtlasReactionsTests.PersonNameIsKnownFromTheIssue;
var
  mOwn: TAtlasTrackerReaction;
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := Details(nil);
  Assert.AreEqual('', TAtlasReactions.PersonName(mDetails, 'anna', False), 'unbekannt: lieber kein Name');
  Assert.AreEqual('anna', TAtlasReactions.PersonName(mDetails, 'anna', True));
  mDetails.Comments[1].User.Login := 'Anna';
  mDetails.Comments[1].Author := 'Anna B.';
  Assert.AreEqual('', TAtlasReactions.PersonName(mDetails, '', False), 'nicht angemeldet');
  Assert.AreEqual('Anna B.', TAtlasReactions.PersonName(mDetails, 'anna', False));
  mOwn := Reaction('+1', 1, ['Anna Berger']);
  mOwn.Own := True;
  mOwn.OwnName := 'Anna Berger';
  mDetails.Comments[0].Reactions := [mOwn];
  Assert.AreEqual('Anna Berger', TAtlasReactions.PersonName(mDetails, 'anna', False));
end;

procedure TAtlasReactionsTests.ToggleKeepsOriginal;
var
  mBefore, mAfter: TArray<TAtlasTrackerReaction>;
begin
  mBefore := [Reaction('+1', 2, ['Anna', 'Ben'])];
  mAfter := TAtlasReactions.Toggled(mBefore, '+1', True, 'Ich');
  Assert.AreEqual('+1=2 Anna,Ben', Shown(mBefore));
  mAfter := TAtlasReactions.Toggled(mAfter, '+1', False, 'Ich');
  Assert.AreEqual('+1=2 Anna,Ben', Shown(mAfter), 'zurück zum Anfang');
end;

procedure TAtlasReactionsTests.VotesToggle;
var
  mVotes: TAtlasTrackerVotes;
begin
  mVotes := TAtlasReactions.ToggledVotes(Votes(6, False), True);
  Assert.AreEqual(7, mVotes.Count);
  Assert.IsTrue(mVotes.Own);
  Assert.IsTrue(mVotes.Known);
  mVotes := TAtlasReactions.ToggledVotes(mVotes, False);
  Assert.AreEqual(6, mVotes.Count);
  Assert.IsFalse(mVotes.Own);
  Assert.AreEqual(0, TAtlasReactions.ToggledVotes(Votes(0, True), False).Count, 'nie unter 0');
end;

procedure TAtlasReactionsTests.VotesStayWithoutRight;
var
  mVotes: TAtlasTrackerVotes;
begin
  mVotes := Votes(3, False);
  mVotes.Mine := True;
  Assert.IsFalse(TAtlasReactions.ToggledVotes(mVotes, True).Own, 'eigenes Issue');
  Assert.AreEqual(3, TAtlasReactions.ToggledVotes(mVotes, True).Count);
  Assert.AreEqual(3, TAtlasReactions.ToggledVotes(Votes(3, True), True).Count, 'schon abgestimmt');
  mVotes := Votes(3, True);
  mVotes.OnDuplicate := True;
  Assert.AreEqual(3, TAtlasReactions.ToggledVotes(mVotes, False).Count, 'Stimme an einem Duplikat');
  mVotes := TAtlasReactions.ToggledVotes(Default(TAtlasTrackerVotes), True);
  Assert.IsFalse(mVotes.Own, 'unbekannt');
  Assert.AreEqual(0, mVotes.Count);
end;

procedure TAtlasReactionsTests.ChangeHitsItsTarget;
var
  mBefore: TAtlasTrackerDetails;
begin
  mBefore := Details([Reaction('+1', 1, ['Ben'])]);
  Assert.AreEqual('7*; 4-1: +1=1 Ben; 4-2: eyes=1 Anna',
    Whole(TAtlasReactions.Changed(mBefore, TAtlasReactionChange.Vote(True), 'Ich')));
  Assert.AreEqual('6; 4-1: +1=2* Ben,Ich; 4-2: eyes=1 Anna',
    Whole(TAtlasReactions.Changed(mBefore, TAtlasReactionChange.Reaction('4-1', '+1', True), 'Ich')));
  Assert.AreEqual('6; 4-1: +1=1 Ben; 4-2: eyes=1 Anna',
    Whole(TAtlasReactions.Changed(mBefore, TAtlasReactionChange.Reaction('4-9', '+1', True), 'Ich')), 'unbekannt');
  Assert.AreEqual('6; 4-1: +1=1 Ben; 4-2: eyes=1 Anna', Whole(mBefore), 'Vorlage');
end;

procedure TAtlasReactionsTests.OnlyRealChangesCount;
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := Details([OwnReaction('+1', '7-3')]);
  Assert.IsTrue(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Vote(True)));
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Vote(False)), 'nicht abgestimmt');
  Assert.IsTrue(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Reaction('4-1', '+1', False)));
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Reaction('4-1', '+1', True)), 'schon da');
  Assert.IsTrue(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Reaction('4-1', 'eyes', True)), 'neue');
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Reaction('4-2', 'eyes', False)), 'fremde');
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Reaction('4-9', '+1', True)), 'unbekannt');
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Reaction('4-1', '', True)), 'ohne Namen');
  mDetails.Comments[1].Id := '';
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Reaction('', '+1', True)), 'ohne ID');
  mDetails.Votes.Mine := True;
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Vote(True)), 'eigenes Issue');
  mDetails.Votes := Votes(3, True);
  mDetails.Votes.OnDuplicate := True;
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Vote(False)), 'Stimme an einem Duplikat');
  mDetails.Votes := Default(TAtlasTrackerVotes);
  Assert.IsFalse(TAtlasReactions.Alters(mDetails, TAtlasReactionChange.Vote(True)), 'keine Stimmen');
end;

procedure TAtlasReactionsTests.TargetIgnoresTheDirection;
var
  mThumb: TAtlasReactionChange;
begin
  mThumb := TAtlasReactionChange.Reaction('4-1', '+1', True);
  Assert.IsTrue(mThumb.SameTarget(TAtlasReactionChange.Reaction('4-1', '+1', False)));
  Assert.IsFalse(mThumb.SameTarget(TAtlasReactionChange.Reaction('4-2', '+1', True)), 'anderer Kommentar');
  Assert.IsFalse(mThumb.SameTarget(TAtlasReactionChange.Reaction('4-1', '-1', True)), 'andere Reaktion');
  Assert.IsFalse(mThumb.SameTarget(TAtlasReactionChange.Vote(True)), 'Stimme');
  Assert.IsTrue(TAtlasReactionChange.Vote(False).SameTarget(TAtlasReactionChange.Vote(True)));
end;

procedure TAtlasReactionsTests.ChangesAddUp;
var
  mBefore, mAfter: TAtlasTrackerDetails;
  mOnly: TAtlasTrackerReaction;
begin
  // Die eigene Reaktion war die einzige ihrer Art: Beim Entfernen fällt sie ganz weg.
  mOnly := Reaction('+1', 1, ['Ich']);
  mOnly.Own := True;
  mOnly.OwnId := '7-3';
  mBefore := Details([mOnly, Reaction('eyes', 1, ['Ben'])]);
  mAfter := TAtlasReactions.Changed(mBefore, TAtlasReactionChange.Reaction('4-1', '+1', False), 'Ich');
  Assert.AreEqual('6; 4-1: eyes=1 Ben; 4-2: eyes=1 Anna', Whole(mAfter));
  mAfter := TAtlasReactions.Changed(mAfter, TAtlasReactionChange.Reaction('4-1', 'eyes', True), 'Ich');
  mAfter := TAtlasReactions.Changed(mAfter, TAtlasReactionChange.Reaction('4-1', 'rocket', True), 'Ich');
  mAfter := TAtlasReactions.Changed(mAfter, TAtlasReactionChange.Vote(True), 'Ich');
  Assert.AreEqual('7*; 4-1: eyes=2* Ben,Ich|rocket=1* Ich; 4-2: eyes=1 Anna', Whole(mAfter));
  mAfter := TAtlasReactions.Changed(mBefore, TAtlasReactionChange.Reaction('4-1', 'eyes', True), 'Ich');
  mAfter := TAtlasReactions.Changed(mAfter, TAtlasReactionChange.Reaction('4-1', 'rocket', True), 'Ich');
  Assert.AreEqual('6; 4-1: +1=1*7-3 Ich|eyes=2* Ben,Ich|rocket=1* Ich; 4-2: eyes=1 Anna', Whole(mAfter));
end;

procedure TAtlasReactionsTests.QuickLookupKeepsOwnVote;
var
  mCached, mFresh: TAtlasTrackerDetails;
  mKept: TAtlasTrackerVotes;
begin
  mCached := TAtlasTrackerDetails.Empty;
  mCached.Votes := Votes(6, True);
  mCached.Votes.Mine := True;
  mFresh := TAtlasTrackerDetails.Empty;
  mFresh.Votes := Votes(8, False);
  mKept := TAtlasReactions.KeptVotes(mFresh, mCached);
  Assert.AreEqual(8, mKept.Count, 'Zahl der Abfrage');
  Assert.IsTrue(mKept.Own, 'eigene Stimme');
  Assert.IsTrue(mKept.Mine, 'eigenes Issue');
  Assert.IsTrue(mKept.Known);
  mKept := TAtlasReactions.KeptVotes(mFresh, TAtlasTrackerDetails.Empty);
  Assert.AreEqual(8, mKept.Count, 'nichts gemerkt');
  Assert.IsFalse(mKept.Own or mKept.Mine);
  mFresh.CommentsLoaded := True;
  mKept := TAtlasReactions.KeptVotes(mFresh, mCached);
  Assert.IsFalse(mKept.Own or mKept.Mine, 'mit Kommentaren gefragt zählt nur die Abfrage');
  mFresh := TAtlasTrackerDetails.Empty;
  mKept := TAtlasReactions.KeptVotes(mFresh, mCached);
  Assert.AreEqual(6, mKept.Count, 'Abfrage ohne Stimmen');
  Assert.IsTrue(mKept.Known);
  mFresh.Votes := Votes(8, True);
  mCached.Votes := Votes(6, False);
  mKept := TAtlasReactions.KeptVotes(mFresh, mCached);
  Assert.IsTrue(mKept.Own, 'die Abfrage weiß es besser');
end;

procedure TAtlasReactionsTests.CertainAnswerBeatsTheCache;
var
  mCached, mFresh: TAtlasTrackerDetails;
  mKept: TAtlasTrackerVotes;
begin
  mCached := TAtlasTrackerDetails.Empty;
  mCached.Votes := Votes(6, True);
  mCached.Votes.OnDuplicate := True;
  mFresh := TAtlasTrackerDetails.Empty;
  mFresh.Votes := Votes(6, True);
  Assert.IsTrue(TAtlasReactions.KeptVotes(mFresh, mCached).OnDuplicate, 'ohne Anmeldenamen gefragt');
  mFresh.Votes := Votes(5, False);
  mFresh.Votes.OwnKnown := True;
  mKept := TAtlasReactions.KeptVotes(mFresh, mCached);
  Assert.IsFalse(mKept.Own, 'im Browser zurückgenommen');
  Assert.IsFalse(mKept.OnDuplicate, 'ohne eigene Stimme auch keine am Duplikat');
  mCached.Votes.Mine := True;
  Assert.IsTrue(TAtlasReactions.KeptVotes(mFresh, mCached).Mine, 'ohne Anmeldenamen bleibt das Gemerkte');
  mFresh.Votes.MineKnown := True;
  Assert.IsFalse(TAtlasReactions.KeptVotes(mFresh, mCached).Mine, 'inzwischen anders angemeldet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReactionsTests);

end.
