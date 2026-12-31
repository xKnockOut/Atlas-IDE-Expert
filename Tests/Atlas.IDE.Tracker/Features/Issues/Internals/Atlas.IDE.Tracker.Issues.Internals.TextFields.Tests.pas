/// <summary>Tests für die Textfelder eines Issues (#3640): Auswahl, Fortschritt, Lesen und Schreiben bei YouTrack.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.TextFields.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Auswahl und Fortschritt ohne Netz.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueTextFieldsTests = class
  public
    /// <summary>Namen ohne Groß-/Kleinschreibung und Rand; leere Namen zählen nie.</summary>
    [TestCase('Gleich', 'Testanleitung,True')]
    [TestCase('Schreibweise', 'AKZEPTANZKRITERIEN,True')]
    [TestCase('Rand', ' testanleitung ,True')]
    [TestCase('Teil', 'Test,False')]
    [TestCase('Leer', ',False')]
    procedure Named(const AName: string; AExpected: Boolean);
    /// <summary>Leere und ausgeblendete Felder fehlen, die Reihenfolge bleibt.</summary>
    [Test]
    procedure VisibleKeepsOrder;
    /// <summary>Nur Punkte der Akzeptanzfelder zählen, über mehrere Felder zusammen.</summary>
    [Test]
    procedure ProgressOfAcceptance;
    /// <summary>Ersetzen trifft genau ein Feld und legt keines an.</summary>
    [Test]
    procedure FindAndReplace;
  end;

  /// <summary>YouTrack gegen einen Transport im Speicher.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackTextFieldsTests = class
  public
    /// <summary>Die Vorschau fragt Typ und Text ab und liest nur Textfelder, auch leere.</summary>
    [Test]
    procedure DetailsCarryTextFields;
    /// <summary>Lange Texte werden für die Anzeige gekürzt, zum Schreiben nicht.</summary>
    [Test]
    procedure OnlyTheViewShortens;
    /// <summary>Geschrieben wird genau ein Feld; leer heißt null.</summary>
    [Test]
    procedure WritesOneField;
    /// <summary>Fehlendes Feld, fehlendes Recht und ein Transport, der nur liest.</summary>
    [Test]
    procedure Failures;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.TextFields,
  Atlas.IDE.Tracker.Issues.YouTrackApi,
  Atlas.IDE.Tracker.Issues.YouTrackParse,
  Atlas.IDE.Tracker.Issues.YouTrackTextFields;

const
  /// <summary>Issue mit zwei Textfeldern, einem leeren und einem Auswahlfeld.</summary>
  cIssue = '{"idReadable":"ATL-7","customFields":[' +
    '{"$type":"StateIssueCustomField","id":"1","name":"State","value":{"name":"Offen"}},' +
    '{"$type":"TextIssueCustomField","id":"2","name":"Akzeptanzkriterien","value":{"text":"- [x] a\n- [ ] b"}},' +
    '{"$type":"TextIssueCustomField","id":"3","name":"Notiz","value":null},' +
    '{"$type":"TextIssueCustomField","id":"4","name":"Testanleitung","value":{"text":"- [ ] c"}}]}';

/// <summary>Felder „Akzeptanzkriterien“, „Leer“ und „Testanleitung“.</summary>
function Fields: TArray<TAtlasTrackerTextField>;
begin
  Result := TArray<TAtlasTrackerTextField>.Create(
    TAtlasTrackerTextField.Create('Akzeptanzkriterien', '- [x] a'#10'- [ ] b'),
    TAtlasTrackerTextField.Create('Leer', ' '#10),
    TAtlasTrackerTextField.Create('Testanleitung', '- [ ] c'));
end;

{ TAtlasIssueTextFieldsTests }

procedure TAtlasIssueTextFieldsTests.Named(const AName: string; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TAtlasIssueTextFields.IsNamed(AName,
    TArray<string>.Create('', 'Akzeptanzkriterien', 'Testanleitung ')));
end;

procedure TAtlasIssueTextFieldsTests.VisibleKeepsOrder;
var
  mShown: TArray<TAtlasTrackerTextField>;
begin
  mShown := TAtlasIssueTextFields.Visible(Fields, nil);
  Assert.AreEqual(2, Integer(Length(mShown)));
  Assert.AreEqual('Akzeptanzkriterien', mShown[0].Name);
  Assert.AreEqual('Testanleitung', mShown[1].Name);
  mShown := TAtlasIssueTextFields.Visible(Fields, TArray<string>.Create('akzeptanzkriterien'));
  Assert.AreEqual(1, Integer(Length(mShown)), 'ausgeblendet');
  Assert.AreEqual('Testanleitung', mShown[0].Name);
end;

procedure TAtlasIssueTextFieldsTests.ProgressOfAcceptance;
begin
  Assert.AreEqual('1/2', TAtlasIssueTextFields.Progress(TAtlasIssueTextFields.Acceptance(Fields,
    TArray<string>.Create('Akzeptanzkriterien'))).Text);
  Assert.AreEqual('1/3', TAtlasIssueTextFields.Progress(TAtlasIssueTextFields.Acceptance(Fields,
    TArray<string>.Create('Akzeptanzkriterien', 'Testanleitung'))).Text, 'beide Felder');
  Assert.IsFalse(TAtlasIssueTextFields.Progress(TAtlasIssueTextFields.Acceptance(Fields, nil)).Any, 'keines genannt');
end;

procedure TAtlasIssueTextFieldsTests.FindAndReplace;
var
  mFields: TArray<TAtlasTrackerTextField>;
  mText: string;
begin
  mFields := TAtlasTrackerTextField.Replaced(Fields, 'testanleitung', '- [x] c');
  Assert.AreEqual(3, Integer(Length(mFields)));
  Assert.IsTrue(TAtlasIssueTextFields.Find(mFields, 'Testanleitung', mText));
  Assert.AreEqual('- [x] c', mText);
  Assert.IsTrue(TAtlasIssueTextFields.Find(mFields, 'Akzeptanzkriterien', mText));
  Assert.AreEqual('- [x] a'#10'- [ ] b', mText, 'das andere bleibt');
  mFields := TAtlasTrackerTextField.Replaced(Fields, 'Fremd', 'x');
  Assert.AreEqual(3, Integer(Length(mFields)), 'kein neues Feld');
  Assert.IsFalse(TAtlasIssueTextFields.Find(mFields, 'Fremd', mText));
end;

{ TAtlasYouTrackTextFieldsTests }

procedure TAtlasYouTrackTextFieldsTests.DetailsCarryTextFields;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.Contains(TAtlasYouTrackApi.cDetailFields, 'customFields($type,name,value(text,');
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(cIssue, YouTrackTarget, False, mDetails));
  Assert.AreEqual('Offen', mDetails.State);
  Assert.AreEqual(3, Integer(Length(mDetails.TextFields)));
  Assert.AreEqual('Akzeptanzkriterien', mDetails.TextFields[0].Name);
  Assert.AreEqual('- [x] a'#10'- [ ] b', mDetails.TextFields[0].Text);
  Assert.AreEqual('', mDetails.TextFields[1].Text, 'leer');
  Assert.AreEqual('Testanleitung', mDetails.TextFields[2].Name);
end;

procedure TAtlasYouTrackTextFieldsTests.OnlyTheViewShortens;
var
  mIssue: TJSONObject;
begin
  mIssue := TJSONObject.ParseJSONValue(cIssue) as TJSONObject;
  try
    Assert.AreEqual('- [', TAtlasYouTrackTextFields.OfIssue(mIssue, 3)[0].Text);
    Assert.AreEqual(15, Length(TAtlasYouTrackTextFields.OfIssue(mIssue, 0)[0].Text));
  finally
    mIssue.Free;
  end;
end;

procedure TAtlasYouTrackTextFieldsTests.WritesOneField;
var
  mTransport: TFakeMethodTransport;
  mCall: TAtlasTrackerCall;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeMethodTransport.Create;
  mCall := TAtlasTrackerCall.Create(YouTrackTarget, mTransport, 5000);
  mTransport.Answer('GET', 'https://beispiel.youtrack.cloud/api/issues/ATL-7?fields=idReadable%2CcustomFields', 200,
    cIssue);
  mTransport.Answer('POST', 'https://beispiel.youtrack.cloud/api/issues/ATL-7?fields=idReadable', 200, '{}');
  Assert.IsTrue(TAtlasYouTrackTextFields.Read(mCall, 'ATL-7', 'akzeptanzkriterien', mText, mError));
  Assert.AreEqual('- [x] a'#10'- [ ] b', mText);
  Assert.IsTrue(TAtlasYouTrackTextFields.Write(mCall, 'ATL-7', 'Akzeptanzkriterien', '- [x] "a"', mError));
  Assert.AreEqual('{"customFields":[{"name":"Akzeptanzkriterien","$type":"TextIssueCustomField",' +
    '"value":{"text":"- [x] \"a\""}}]}', mTransport.Bodies[High(mTransport.Bodies)]);
  Assert.AreEqual('{"customFields":[{"name":"A","$type":"TextIssueCustomField","value":null}]}',
    TAtlasYouTrackTextFields.Json('A', ''));
end;

procedure TAtlasYouTrackTextFieldsTests.Failures;
var
  mTransport: TFakeMethodTransport;
  mReader: TFakeTransport;
  mCall: TAtlasTrackerCall;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeMethodTransport.Create;
  mCall := TAtlasTrackerCall.Create(YouTrackTarget, mTransport, 5000);
  mTransport.Answer('GET', 'https://beispiel.youtrack.cloud/api/issues/ATL-7', 200, cIssue);
  mTransport.Answer('POST', 'https://beispiel.youtrack.cloud/api/issues/ATL-7', 403, '{}');
  Assert.IsFalse(TAtlasYouTrackTextFields.Read(mCall, 'ATL-7', 'Fremd', mText, mError), 'Feld fehlt');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(TAtlasYouTrackTextFields.Write(mCall, 'ATL-7', 'Akzeptanzkriterien', 'x', mError), 'kein Recht');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  Assert.IsFalse(TAtlasYouTrackTextFields.Read(mCall, 'ATL 7', 'Akzeptanzkriterien', mText, mError), 'Kennung');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  mReader := TFakeTransport.Create;
  mCall := TAtlasTrackerCall.Create(YouTrackTarget, mReader, 5000);
  Assert.IsFalse(TAtlasYouTrackTextFields.Write(mCall, 'ATL-7', 'Akzeptanzkriterien', 'x', mError), 'nur lesen');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTextFieldsTests);
  TDUnitX.RegisterTestFixture(TAtlasYouTrackTextFieldsTests);

end.
