/// <summary>Tests der Hilfe beim Tippen von YouTrack-Abfragen (#2438) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryAssist.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Anfrage, Vorschläge, Fehlerstellen und Verschiebung um das Projekt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackQueryAssistTests = class
  public
    /// <summary>Text und Einfügemarke gehen mit dem Projekt davor hinaus.</summary>
    [Test]
    procedure SendsProjectAndCaret;
    /// <summary>Nennt der Text selbst ein Projekt, geht er unverändert hinaus, auch mit Einfügemarke 0.</summary>
    [Test]
    procedure OwnProjectIsSentAsIs;
    /// <summary>Stellen der Antwort beziehen sich auf den getippten Text.</summary>
    [Test]
    procedure SuggestionsAreShiftedBack;
    /// <summary>Leere Felder der Antwort: ergänzt wird an der Einfügemarke.</summary>
    [Test]
    procedure MissingFieldsUseTheCaret;
    /// <summary>Vorschläge für das vorangestellte Projekt und ohne Wort entfallen.</summary>
    [Test]
    procedure ForeignPlacesAreSkipped;
    /// <summary>Nur der Stil „error“ ist ein Fehler; Stellen enden mit dem Text.</summary>
    [Test]
    procedure OnlyErrorsAreMarked;
    /// <summary>Fehler des Servers und Antworten ohne Objekt.</summary>
    [Test]
    procedure ErrorsAreReported;
    /// <summary>Der Anbieter bietet die Hilfe an.</summary>
    [Test]
    procedure ProviderOffersAssist;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryAssist,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Anfang der Adresse.</summary>
  cAssistUrl = 'https://beispiel.youtrack.cloud/api/search/assist?fields=';
  /// <summary>Länge von „project: ATL “.</summary>
  cLead = 13;
  /// <summary>Zeit je Aufruf.</summary>
  cTimeoutMs = 5000;

/// <summary>Aufruf beim YouTrack-Ziel über ATransport.</summary>
function CallOf(const ATransport: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(YouTrackTarget, ATransport, cTimeoutMs);
end;

/// <summary>Vorschläge als „Wort@Anfang+Länge^Einfügemarke“, mit Semikolon.</summary>
function Shown(const AAnswer: TAtlasQueryAnswer): string;
var
  mItem: TAtlasQuerySuggestion;
begin
  Result := '';
  for mItem in AAnswer.Suggestions do
  begin
    Result := Result + Format('%s@%d+%d^%d;', [mItem.Inserted, mItem.Completion.Start, mItem.Completion.Length,
      mItem.Caret]);
  end;
end;

/// <summary>Fehlerstellen als „Anfang+Länge“, mit Semikolon.</summary>
function Marked(const AAnswer: TAtlasQueryAnswer): string;
var
  mRange: TAtlasQueryRange;
begin
  Result := '';
  for mRange in AAnswer.Errors do
  begin
    Result := Result + Format('%d+%d;', [mRange.Start, mRange.Length]);
  end;
end;

{ TAtlasYouTrackQueryAssistTests }

procedure TAtlasYouTrackQueryAssistTests.SendsProjectAndCaret;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mAnswer: TAtlasQueryAnswer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cAssistUrl, 200, '{"suggestions":[]}');
  Assert.IsTrue(TAtlasYouTrackQueryAssist.Ask(CallOf(mTransport), 'Status: Of', 10, mAnswer, mError));
  Assert.AreEqual('{"query":"project: ATL Status: Of","caret":23}', mFake.Bodies[0]);
  Assert.AreEqual('Status: Of', mAnswer.Text);
  Assert.AreEqual(10, mAnswer.Caret);
end;

procedure TAtlasYouTrackQueryAssistTests.OwnProjectIsSentAsIs;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mAnswer: TAtlasQueryAnswer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cAssistUrl, 200, '{"suggestions":[]}');
  Assert.IsTrue(TAtlasYouTrackQueryAssist.Ask(CallOf(mTransport), 'project: K', 0, mAnswer, mError));
  Assert.AreEqual('{"query":"project: K","caret":0}', mFake.Bodies[0]);
end;

procedure TAtlasYouTrackQueryAssistTests.SuggestionsAreShiftedBack;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasYouTrackQueryAssist.Parse('{"suggestions":[{"option":"Offen","description":"Wert",' +
    '"prefix":"","suffix":" ","completionStart":21,"completionEnd":23,"caret":27},{"option":"in Arbeit",' +
    '"prefix":"{","suffix":"}","completionStart":21,"completionEnd":23,"caret":null}]}', 'Status: Of', 10, cLead,
    mAnswer));
  Assert.AreEqual('Offen @8+2^14;{in Arbeit}@8+2^-1;', Shown(mAnswer));
  Assert.AreEqual('Wert', mAnswer.Suggestions[0].Description);
end;

procedure TAtlasYouTrackQueryAssistTests.MissingFieldsUseTheCaret;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasYouTrackQueryAssist.Parse('{"suggestions":[{"option":"me","prefix":null,"suffix":null,' +
    '"completionStart":null,"completionEnd":null}]}', 'for: ', 5, cLead, mAnswer));
  Assert.AreEqual('me@5+0^-1;', Shown(mAnswer));
end;

procedure TAtlasYouTrackQueryAssistTests.ForeignPlacesAreSkipped;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasYouTrackQueryAssist.Parse('{"suggestions":[{"option":"KTR","completionStart":9,' +
    '"completionEnd":12},{"option":"","completionStart":13,"completionEnd":13},{"option":"weit",' +
    '"completionStart":13,"completionEnd":99},{"option":"for:","completionStart":13,"completionEnd":14}]}', 'f', 1,
    cLead, mAnswer));
  Assert.AreEqual('for:@0+1^-1;', Shown(mAnswer));
end;

procedure TAtlasYouTrackQueryAssistTests.OnlyErrorsAreMarked;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasYouTrackQueryAssist.Parse('{"styleRanges":[{"start":0,"length":8,"style":"field_name"},' +
    '{"start":21,"length":4,"style":"error"},{"start":2,"length":4,"style":"error"},' +
    '{"start":21,"length":40,"style":"Error"}]}', 'Status: Offn', 12, cLead, mAnswer));
  Assert.AreEqual('8+4;8+4;', Marked(mAnswer));
end;

procedure TAtlasYouTrackQueryAssistTests.ErrorsAreReported;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mAnswer: TAtlasQueryAnswer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cAssistUrl, 404, '');
  mFake.Answer('POST', cAssistUrl, 200, '[]');
  Assert.IsFalse(TAtlasYouTrackQueryAssist.Ask(CallOf(mTransport), 'x', 1, mAnswer, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotFound), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackQueryAssist.Ask(CallOf(mTransport), 'x', 1, mAnswer, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
end;

procedure TAtlasYouTrackQueryAssistTests.ProviderOffersAssist;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mAssist: IAtlasTrackerQueryAssist;
  mAnswer: TAtlasQueryAnswer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cAssistUrl, 200, '{"suggestions":[{"option":"for:","completionStart":13,"completionEnd":14}]}');
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerQueryAssist, mAssist));
  Assert.IsTrue(mAssist.AssistQuery(CallOf(mTransport), 'f', 1, mAnswer, mError));
  Assert.AreEqual('for:@0+1^-1;', Shown(mAnswer));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackQueryAssistTests);

end.
