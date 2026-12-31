unit Atlas.IDE.Editor.Signature.Internals.ServerAnswer.Tests;

// Antwort des Servers auf textDocument/signatureHelp: Signaturen, Argumenttypen (#498), Platzhalter (#451) und
// erlaubte Werte (#2584).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSignatureServerAnswerTests = class
  public
    [Test]
    procedure ReadsLspSignatureHelp;
    [Test]
    procedure ReadsArgumentFitFromServer;
    [Test]
    procedure ReadsFormatPlaceholders;
    [Test]
    procedure ReadsParameterValues;
    [Test]
    procedure ReadsFormatProblemKinds;
    [Test]
    procedure FindsTextLabelInSignature;
  end;

implementation

uses
  System.JSON,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Internals.ServerAnswer;

function HelpOf(const AJson: string): TAtlasSignatureHelp;
var
  mResponse: TJSONValue;
begin
  mResponse := TJSONObject.ParseJSONValue(AJson);
  try
    Result := TAtlasSignatureServerAnswer.Read(mResponse);
  finally
    mResponse.Free;
  end;
end;

{ TAtlasSignatureServerAnswerTests }

procedure TAtlasSignatureServerAnswerTests.ReadsLspSignatureHelp;
var
  mHelp: TAtlasSignatureHelp;
begin
  mHelp := HelpOf(
    '{"signatures":[{"label":"procedure Add(const S: string; Index: Integer)",' +
    '"documentation":{"kind":"markdown","value":"Fügt ein."},' +
    '"parameters":[{"label":[14,29],"documentation":"Der Text"},{"label":"Index: Integer"}]}],' +
    '"activeSignature":0,"activeParameter":1}');
  Assert.AreEqual(1, Integer(Length(mHelp.Signatures)));
  Assert.AreEqual(0, mHelp.ActiveSignature);
  Assert.AreEqual(1, mHelp.ActiveParameter);
  Assert.AreEqual('Fügt ein.', mHelp.Signatures[0].Documentation);
  Assert.AreEqual('const S: string', mHelp.Signatures[0].Parameters[0].Text(mHelp.Signatures[0].Label_));
  Assert.AreEqual('Der Text', mHelp.Signatures[0].Parameters[0].Documentation);
  Assert.AreEqual('Index: Integer', mHelp.Signatures[0].Parameters[1].Text(mHelp.Signatures[0].Label_));
  Assert.IsTrue(TAtlasSignatureServerAnswer.Read(nil).IsEmpty);
end;

procedure TAtlasSignatureServerAnswerTests.ReadsArgumentFitFromServer;
var
  mHelp: TAtlasSignatureHelp;
begin
  mHelp := HelpOf(
    '{"signatures":[{"label":"constructor Create(OwnsObjects: Boolean)","parameters":[{"label":[19,39]}],' +
    '"data":{"fits":false,"mismatch":0}},{"label":"constructor Create(QuoteChar, Delimiter: Char)",' +
    '"parameters":[{"label":[19,28]},{"label":[30,39]}],"data":{"fits":true,"mismatch":-1}},' +
    '{"label":"constructor Create","parameters":[]}],"activeSignature":1,"activeParameter":0}');
  Assert.AreEqual(3, Integer(Length(mHelp.Signatures)));
  Assert.IsTrue(mHelp.Signatures[0].TypeMismatch);
  Assert.IsFalse(mHelp.Signatures[1].TypeMismatch);
  Assert.IsFalse(mHelp.Signatures[2].TypeMismatch, 'Ohne Angabe passend');
end;

procedure TAtlasSignatureServerAnswerTests.ReadsFormatPlaceholders;
var
  mHelp: TAtlasSignatureHelp;
begin
  // Platzhalter (#451) wie vom Server.
  mHelp := HelpOf(
    '{"signatures":[{"label":"function Format(const Format: string; const Args: array of const): string",' +
    '"parameters":[{"label":[16,37]},{"label":[39,66]}]}],"activeSignature":0,"activeParameter":1,' +
    '"format":{"formatParameter":0,"listParameter":1,"argumentCount":2,"activeArgument":1,"placeholders":[' +
    '{"text":"%s","type":"s","valid":true,"argument":0,"width":-1,"precision":-1,' +
    '"range":{"start":{"line":3,"character":15},"end":{"line":3,"character":17}}},' +
    '{"text":"%q","valid":false,"argument":-1,"width":-1,"precision":-1}],' +
    '"arguments":[{"start":{"line":3,"character":35},"end":{"line":3,"character":43}}],' +
    '"problem":{"kind":"typeConflict","placeholder":1,"argument":0,"argumentKind":"string"}}}');
  Assert.IsTrue(mHelp.Format.Found);
  Assert.AreEqual(1, mHelp.Format.ActiveArgument);
  Assert.AreEqual(2, mHelp.Format.ArgumentCount);
  Assert.AreEqual(2, Integer(Length(mHelp.Format.Placeholders)));
  Assert.AreEqual('s', mHelp.Format.Placeholders[0].TypeChar);
  Assert.IsTrue(mHelp.Format.Placeholders[0].HasRange);
  Assert.AreEqual(15, mHelp.Format.Placeholders[0].Range.StartCharacter);
  Assert.IsFalse(mHelp.Format.Placeholders[1].Valid);
  Assert.IsFalse(mHelp.Format.Placeholders[1].HasRange);
  Assert.AreEqual(35, mHelp.Format.Arguments[0].StartCharacter);
  Assert.AreEqual(Ord(TAtlasFormatProblem.TypeConflict), Ord(mHelp.Format.Problem));
  Assert.AreEqual('string', mHelp.Format.ProblemKind);
  // Ohne "format" keine Platzhalter.
  Assert.IsFalse(TAtlasSignatureServerAnswer.Read(nil).Format.Found);
end;

procedure TAtlasSignatureServerAnswerTests.ReadsParameterValues;
var
  mHelp: TAtlasSignatureHelp;
begin
  mHelp := HelpOf(
    '{"signatures":[{"label":"procedure Open(AMode: TMode; AOptions: TOptions = [])",' +
    '"parameters":[{"label":[15,27]},{"label":[29,52]}],"data":{"values":{"type":"TOptions",' +
    '"values":["TOption.Read","TOption.Write"],"more":3,"set":true,"scoped":true,"defaultValue":"Read"}}},' +
    '{"label":"procedure Open(AMode: TMode)","parameters":[{"label":[15,27]}]}],' +
    '"activeSignature":0,"activeParameter":1}');
  Assert.IsTrue(mHelp.Signatures[0].Values.Found);
  Assert.AreEqual(1, mHelp.Signatures[0].Values.Parameter);
  Assert.AreEqual(2, Integer(Length(mHelp.Signatures[0].Values.Values)));
  Assert.AreEqual('TOption.Write', mHelp.Signatures[0].Values.Values[1]);
  Assert.AreEqual(3, mHelp.Signatures[0].Values.More);
  Assert.IsTrue(mHelp.Signatures[0].Values.IsSet);
  Assert.AreEqual('Read', mHelp.Signatures[0].Values.DefaultValue);
  Assert.IsFalse(mHelp.Signatures[1].Values.Found, 'ohne data.values keine Werte');
end;

procedure TAtlasSignatureServerAnswerTests.ReadsFormatProblemKinds;
begin
  Assert.AreEqual(Ord(TAtlasFormatProblem.Invalid),
    Ord(HelpOf('{"format":{"problem":{"kind":"invalid","placeholder":0}}}').Format.Problem));
  Assert.AreEqual(Ord(TAtlasFormatProblem.TooManyArguments),
    Ord(HelpOf('{"format":{"problem":{"kind":"tooManyArguments","argument":2}}}').Format.Problem));
  Assert.AreEqual(2, HelpOf('{"format":{"problem":{"kind":"tooManyArguments","argument":2}}}').Format.ProblemArgument);
  Assert.AreEqual(Ord(TAtlasFormatProblem.None),
    Ord(HelpOf('{"format":{"problem":{"kind":"other"}}}').Format.Problem), 'unbekannte Art');
  Assert.AreEqual(-1, HelpOf('[]').ActiveSignature, 'keine Antwort');
end;

procedure TAtlasSignatureServerAnswerTests.FindsTextLabelInSignature;
var
  mHelp: TAtlasSignatureHelp;
begin
  mHelp := HelpOf('{"signatures":[{"label":"procedure Add(const S: string)",' +
    '"parameters":[{"label":"const S: string"},{"label":"missing"}]}],"activeParameter":0}');
  Assert.AreEqual(14, mHelp.Signatures[0].Parameters[0].Start);
  Assert.AreEqual(29, mHelp.Signatures[0].Parameters[0].Stop);
  Assert.AreEqual(-1, mHelp.Signatures[0].Parameters[1].Start, 'nicht im Text: ohne Bereich');
  Assert.AreEqual(-1, mHelp.Signatures[0].Parameters[1].Stop);
  Assert.AreEqual('const S: string', mHelp.Signatures[0].Parameters[0].Text(mHelp.Signatures[0].Label_));
  Assert.AreEqual('', mHelp.Signatures[0].Parameters[1].Text(mHelp.Signatures[0].Label_), 'ohne Bereich kein Text');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSignatureServerAnswerTests);

end.
