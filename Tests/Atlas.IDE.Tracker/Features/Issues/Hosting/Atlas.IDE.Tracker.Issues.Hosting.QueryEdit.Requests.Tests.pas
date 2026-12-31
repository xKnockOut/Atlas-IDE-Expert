/// <summary>Tests der Fragen eines Eingabefelds für Abfragen (#2438) mit festen Antworten.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Requests.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Requests,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport;

type
  /// <summary>Entprellen, veraltete Antworten und Ersatz einer Fehlerstelle.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryEditRequestsTests = class
  private
    /// <summary>Feste Antworten.</summary>
    FFake: TFakeQueryAssist;
    /// <summary>Hält FFake.</summary>
    FFakeRef: IAtlasQueryAssist;
    /// <summary>Prüfling.</summary>
    FRequests: TAtlasQueryEditRequests;
    /// <summary>Hält den Prüfling.</summary>
    FRequestsRef: IInterface;
    /// <summary>Gemeldete Antworten.</summary>
    FAnswers: Integer;
    /// <summary>Es gibt keine Verbindung.</summary>
    FNoTarget: Boolean;
    /// <summary>Zählt eine gemeldete Antwort.</summary>
    procedure Answered(Sender: TObject);
    /// <summary>YouTrack-Ziel; False ohne Verbindung.</summary>
    function Target(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Text AText mit Einfügemarke am Ende getippt.</summary>
    procedure TypeText(const AText: string);
  public
    /// <summary>Prüfling ohne Wartezeit.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Prüfling anhalten.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Getippter Text wird gefragt, die Antwort gemeldet.</summary>
    [Test]
    procedure TypedTextIsAsked;
    /// <summary>Mit Wartezeit geht erst der Zeitgeber hinaus; Strg+Leertaste wartet nicht.</summary>
    [Test]
    procedure DelayWaitsForTheTimer;
    /// <summary>Leerer Text wird nur auf Verlangen gefragt.</summary>
    [Test]
    procedure EmptyTextIsAskedOnDemandOnly;
    /// <summary>Ohne Hilfe oder ohne Verbindung keine Frage.</summary>
    [Test]
    procedure WithoutTargetNothingIsAsked;
    /// <summary>Eine neue Eingabe bricht ab; die alte Antwort zählt nicht mehr.</summary>
    [Test]
    procedure OldAnswersAreDropped;
    /// <summary>Bis zur nächsten Antwort gilt, was von der letzten noch passt.</summary>
    [Test]
    procedure LastAnswerIsCarriedOn;
    /// <summary>Fremd gesetzter Text vergisst die Antwort und fragt nicht.</summary>
    [Test]
    procedure ForgetDropsTheAnswer;
    /// <summary>Nach Stop kommt nichts mehr an.</summary>
    [Test]
    procedure NothingArrivesAfterStop;
    /// <summary>Der Ersatz einer Fehlerstelle kostet höchstens eine Frage je Text.</summary>
    [Test]
    procedure ReplacementIsAskedOnce;
    /// <summary>Kennt die Antwort den Ersatz schon, wird nicht gefragt.</summary>
    [Test]
    procedure KnownReplacementNeedsNoQuestion;
    /// <summary>Solange die Antwort zum Text aussteht, stört keine Frage nach dem Ersatz.</summary>
    [Test]
    procedure ReplacementWaitsForTheAnswer;
    /// <summary>Ohne Verbindung kommt nie eine Antwort: Nach der Zeitgrenze gilt keine mehr als ausstehend.</summary>
    [Test]
    procedure WaitingEndsWithoutAnswer;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Wartezeit für die Prüfung des Zeitgebers.</summary>
  cDelayMs = 300;

{ TAtlasQueryEditRequestsTests }

procedure TAtlasQueryEditRequestsTests.Setup;
begin
  FFake := TFakeQueryAssist.Create;
  FFakeRef := FFake;
  FFake.Options := ['Offen', 'Behoben'];
  FFake.Unknown := ['Offn'];
  FRequests := TAtlasQueryEditRequests.Create(Answered);
  FRequestsRef := FRequests;
  FRequests.DelayMs := 0;
  FRequests.OnTarget := Target;
  FRequests.Assist := FFakeRef;
  FAnswers := 0;
  FNoTarget := False;
end;

procedure TAtlasQueryEditRequestsTests.TearDown;
begin
  FRequests.Stop;
  FRequests := nil;
  FRequestsRef := nil;
  FFake := nil;
  FFakeRef := nil;
end;

procedure TAtlasQueryEditRequestsTests.Answered(Sender: TObject);
begin
  Inc(FAnswers);
end;

function TAtlasQueryEditRequestsTests.Target(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := YouTrackTarget;
  Result := not FNoTarget;
end;

procedure TAtlasQueryEditRequestsTests.TypeText(const AText: string);
begin
  FRequests.Typed(AText, Length(AText), False);
end;

procedure TAtlasQueryEditRequestsTests.TypedTextIsAsked;
begin
  TypeText('Status: Of');
  Assert.AreEqual('Status: Of^10;', FFake.Questions);
  Assert.AreEqual('ATL;', FFake.Projects);
  Assert.AreEqual(1, FAnswers);
  Assert.AreEqual('Offen', FRequests.Answer.Suggestions[0].Option);
  Assert.IsFalse(FRequests.OnDemand);
end;

procedure TAtlasQueryEditRequestsTests.DelayWaitsForTheTimer;
begin
  FRequests.DelayMs := cDelayMs;
  TypeText('Status: Of');
  Assert.AreEqual('', FFake.Questions, 'erst nach der Wartezeit');
  FRequests.Typed('Status: Of', 10, True);
  Assert.AreEqual('Status: Of^10;', FFake.Questions, 'Strg+Leertaste sofort');
  Assert.IsTrue(FRequests.OnDemand);
end;

procedure TAtlasQueryEditRequestsTests.EmptyTextIsAskedOnDemandOnly;
begin
  TypeText('  ');
  Assert.AreEqual('', FFake.Questions);
  FRequests.Typed('', 0, True);
  Assert.AreEqual('^0;', FFake.Questions);
end;

procedure TAtlasQueryEditRequestsTests.WithoutTargetNothingIsAsked;
begin
  FNoTarget := True;
  TypeText('Status: Of');
  Assert.AreEqual('', FFake.Questions, 'ohne Verbindung');
  FNoTarget := False;
  FRequests.Assist := nil;
  TypeText('Status: Off');
  Assert.AreEqual('', FFake.Questions, 'ohne Hilfe');
  Assert.AreEqual(0, FAnswers);
end;

procedure TAtlasQueryEditRequestsTests.OldAnswersAreDropped;
begin
  FFake.Held := True;
  TypeText('Status: O');
  TypeText('Status: B');
  Assert.AreEqual(1, FFake.Cancels, 'die laufende Frage endet');
  FFake.Release;
  Assert.AreEqual(1, FAnswers);
  Assert.AreEqual('Behoben', FRequests.Answer.Suggestions[0].Option);
end;

procedure TAtlasQueryEditRequestsTests.LastAnswerIsCarriedOn;
begin
  TypeText('Status: ');
  Assert.AreEqual(2, Integer(Length(FRequests.Answer.Suggestions)));
  FFake.Held := True;
  TypeText('Status: B');
  Assert.AreEqual(1, Integer(Length(FRequests.Answer.Suggestions)));
  Assert.AreEqual('Behoben', FRequests.Answer.Suggestions[0].Option);
  Assert.AreEqual('Status: B', FRequests.Answer.Text);
end;

procedure TAtlasQueryEditRequestsTests.ForgetDropsTheAnswer;
begin
  FFake.Held := True;
  TypeText('Status: Offn');
  FRequests.Forget('Typ: Bug');
  FFake.Release;
  Assert.AreEqual(0, FAnswers);
  Assert.AreEqual('Typ: Bug', FRequests.Answer.Text);
  Assert.AreEqual(0, Integer(Length(FRequests.Answer.Errors)));
  Assert.AreEqual('Status: Offn^12;', FFake.Questions, 'keine neue Frage');
end;

procedure TAtlasQueryEditRequestsTests.NothingArrivesAfterStop;
begin
  FFake.Held := True;
  TypeText('Status: Of');
  FRequests.Stop;
  FFake.Release;
  TypeText('Status: Off');
  Assert.AreEqual(0, FAnswers);
  Assert.AreEqual('Status: Of^10;', FFake.Questions);
end;

procedure TAtlasQueryEditRequestsTests.ReplacementIsAskedOnce;
var
  mPlace: TAtlasQueryRange;
begin
  TypeText('Status: Offn');
  mPlace := FRequests.Answer.Errors[0];
  Assert.AreEqual('Offen', FRequests.Replacement(mPlace));
  Assert.AreEqual('Status: Offn^12;Status: Offn^9;', FFake.Questions);
  Assert.AreEqual('Offen', FRequests.Replacement(mPlace));
  Assert.AreEqual('Status: Offn^12;Status: Offn^9;', FFake.Questions, 'gemerkt');
  Assert.AreEqual('Status: Offn', FRequests.Answer.Text);
  Assert.AreEqual(12, FRequests.Answer.Caret, 'die Antwort zum Text bleibt');
end;

procedure TAtlasQueryEditRequestsTests.KnownReplacementNeedsNoQuestion;
begin
  FRequests.Typed('Status: Offn', 9, False);
  Assert.AreEqual('Offen', FRequests.Replacement(FRequests.Answer.Errors[0]));
  Assert.AreEqual('Status: Offn^9;', FFake.Questions);
end;

procedure TAtlasQueryEditRequestsTests.ReplacementWaitsForTheAnswer;
var
  mPlace: TAtlasQueryRange;
begin
  TypeText('Offn ');
  mPlace := FRequests.Answer.Errors[0];
  FFake.Held := True;
  TypeText('Offn B');
  Assert.AreEqual('', FRequests.Replacement(mPlace));
  Assert.IsTrue(FRequests.Waiting, 'steht noch aus');
  Assert.AreEqual('Offn ^5;Offn B^6;', FFake.Questions, 'die laufende Frage bleibt');
  FFake.Release;
  FFake.Held := False;
  Assert.AreEqual('Offen', FRequests.Replacement(mPlace), 'danach');
  Assert.IsFalse(FRequests.Waiting);
end;

procedure TAtlasQueryEditRequestsTests.WaitingEndsWithoutAnswer;
var
  mNow: UInt64;
begin
  mNow := 0;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := mNow;
    end);
  try
    FFake.Held := True;
    TypeText('Status: Of');
    Assert.IsTrue(FRequests.Waiting);
    mNow := TAtlasQueryEditRequests.cPatienceMs;
    Assert.IsFalse(FRequests.Waiting);
  finally
    TAtlasTicks.SetClock(nil);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryEditRequestsTests);

end.
