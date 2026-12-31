unit Atlas.IDE.Editor.Signature.Tests;

// Tests für den Parameter-Hint ohne IDE (#436, #437).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCallScannerTests = class
  public
    [Test]
    procedure CountsParametersOfFormat;
    [Test]
    procedure IgnoresCommasInStringsAndComments;
    [Test]
    procedure IgnoresInnerCallsAndGrouping;
    [Test]
    procedure KeywordParenthesesAreNoCall;
    [Test]
    procedure ClosedCallIsLeft;
    [Test]
    procedure NamesCallAndOuterCalls;
    [Test]
    procedure DetectsRemovedClosingParen;
    [Test]
    procedure OtherEditsAreNoRemovedParen;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSignatureControllerTests = class
  public
    [Test]
    procedure SwitchesToFittingOverload;
    [Test]
    procedure ManualOverloadSwitchWraps;
    [Test]
    procedure ReadsLspSignatureHelp;
    [Test]
    procedure TypeMismatchDimsAndSkipsOverload;
    [Test]
    procedure ReadsArgumentFitFromServer;
    [Test]
    procedure TooManyArgumentsCountsOnly;
    [Test]
    procedure ReadsFormatPlaceholders;
    /// <summary>#2584: data.values je Signatur gilt für activeParameter der Antwort.</summary>
    [Test]
    procedure ReadsParameterValues;
    [Test]
    procedure UpdateFormatKeepsOverload;
  end;

  /// <summary>Quelle Server des Parameter-Hints über eine gefälschte Sitzung: Anfrage im Hintergrund, Rückruf im
  /// Hauptthread nur für die jüngste Anfrage.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasServerSignatureSourceTests = class
  public
    [Test]
    procedure AsksServerAndAnswersInMainThread;
    [Test]
    procedure NothingWithoutFileOrServer;
    [Test]
    procedure ServerErrorGivesEmptyHelp;
    [Test]
    procedure CancelDropsTheAnswer;
    [Test]
    procedure ReadsFormatProblemKinds;
    [Test]
    procedure FindsTextLabelInSignature;
    [Test]
    procedure FormatRangeEmptyOnlyWithoutText;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Internals.CallScanner,
  Atlas.IDE.Editor.Signature.Internals.Controller,
  Atlas.IDE.Editor.Signature.Providers.Server,
  Atlas.Plugin.Lsp.Session,
  Atlas.Tests.LspSessionFake,
  Atlas.Tests.Wait;

type
  TFakeSignatureView = class(TInterfacedObject, IAtlasSignatureView)
  public
    Shown: Boolean;
    Signature: Integer;
    Parameter: Integer;
    procedure ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
    procedure HideSignature;
  end;

{ TFakeSignatureView }

procedure TFakeSignatureView.ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
begin
  Shown := True;
  Signature := ASignature;
  Parameter := AParameter;
end;

procedure TFakeSignatureView.HideSignature;
begin
  Shown := False;
end;

/// <summary>Caret am Ende von AText.</summary>
function ScanEnd(const AText: string): TAtlasCallSite;
begin
  Result := TAtlasCallScanner.Scan(AText, Length(AText));
end;

function Signature(const ALabel: string; const AParameters: array of string): TAtlasSignature;
var
  mName: string;
  mParameter: TAtlasSignatureParameter;
begin
  Result := Default(TAtlasSignature);
  Result.Label_ := ALabel;
  for mName in AParameters do
  begin
    mParameter := Default(TAtlasSignatureParameter);
    mParameter.Start := Pos(mName, ALabel) - 1;
    mParameter.Stop := mParameter.Start + Length(mName);
    Result.Parameters := Result.Parameters + [mParameter];
  end;
end;

function FormatHelp: TAtlasSignatureHelp;
begin
  Result := Default(TAtlasSignatureHelp);
  Result.ActiveSignature := -1;
  Result.ActiveParameter := -1;
  Result.Signatures := [
    Signature('function Format(const Format: string; const Args: array of const): string',
      ['const Format: string', 'const Args: array of const']),
    Signature('function Format(const Format: string; const Args: array of const; ' +
      'const AFormatSettings: TFormatSettings): string',
      ['const Format: string', 'const Args: array of const', 'const AFormatSettings: TFormatSettings'])];
end;

function StringListHelp: TAtlasSignatureHelp;
begin
  // Wie TStringList.Create('"', ';', (#498): Der Server hat die Variante mit TDuplicates als unverträglich markiert.
  Result := Default(TAtlasSignatureHelp);
  Result.ActiveSignature := -1;
  Result.ActiveParameter := 2;
  Result.Signatures := [
    Signature('constructor Create(Duplicates: TDuplicates; Sorted: Boolean; CaseSensitive: Boolean)',
      ['Duplicates: TDuplicates', 'Sorted: Boolean', 'CaseSensitive: Boolean']),
    Signature('constructor Create(QuoteChar, Delimiter: Char; Options: TStringsOptions)',
      ['QuoteChar', 'Delimiter', 'Options: TStringsOptions'])];
  Result.Signatures[0].TypeMismatch := True;
  Result.Signatures[0].MismatchArgument := 0;
end;

{ TAtlasCallScannerTests }

procedure TAtlasCallScannerTests.CountsParametersOfFormat;
var
  mSite: TAtlasCallSite;
begin
  mSite := ScanEnd('  S := Format(''%d'', [');
  Assert.IsTrue(mSite.Found);
  Assert.AreEqual(1, mSite.ActiveParameter, 'Format(''%d'', [ hebt Args hervor');
  Assert.AreEqual(Pos('(', '  S := Format(''%d'', [') - 1, mSite.OpenParen);
  Assert.AreEqual(0, ScanEnd('Foo(').ActiveParameter);
  Assert.AreEqual(2, ScanEnd('Foo(1, X,').ActiveParameter);
end;

procedure TAtlasCallScannerTests.IgnoresCommasInStringsAndComments;
begin
  Assert.AreEqual(1, ScanEnd('Foo(''a,b'', ').ActiveParameter, 'Kommas im String zählen nicht');
  Assert.AreEqual(1, ScanEnd('Foo(''it''''s, ok'', ').ActiveParameter, 'Doppeltes Anführungszeichen');
  Assert.AreEqual(1, ScanEnd('Foo(1 { , } , (* , *) ').ActiveParameter, 'Kommentare');
  Assert.AreEqual(1, ScanEnd('Foo(1, // a, b'#13#10'  ').ActiveParameter, 'Zeilenkommentar');
end;

procedure TAtlasCallScannerTests.IgnoresInnerCallsAndGrouping;
var
  mSite: TAtlasCallSite;
begin
  Assert.AreEqual(1, ScanEnd('Foo(Bar(1, 2), ').ActiveParameter, 'Innerer Aufruf ist geschlossen');
  mSite := ScanEnd('Foo(1, Bar(2, ');
  Assert.AreEqual(1, mSite.ActiveParameter, 'Im inneren Aufruf zählt dessen Komma');
  Assert.AreEqual(Integer(Length('Foo(1, Bar')), mSite.OpenParen);
  Assert.AreEqual(1, ScanEnd('Foo(1, (2 + 3').ActiveParameter, 'Klammer zur Gruppierung gehört zu Foo');
  Assert.AreEqual(1, ScanEnd('Foo(1, [2, 3').ActiveParameter, 'Mengen- bzw. Array-Klammern');
end;

procedure TAtlasCallScannerTests.KeywordParenthesesAreNoCall;
begin
  Assert.IsFalse(ScanEnd('if (A').Found);
  Assert.IsFalse(ScanEnd('while not (A').Found);
  Assert.IsTrue(ScanEnd('X := Liste[0].Add(').Found, 'Nach ] und Punkt ist es ein Aufruf');
end;

procedure TAtlasCallScannerTests.ClosedCallIsLeft;
begin
  Assert.IsFalse(ScanEnd('Foo(1, 2)').Found, 'Nach ) ist der Aufruf verlassen');
  Assert.IsFalse(ScanEnd('Foo(1);'#13#10'  ').Found);
end;

procedure TAtlasCallScannerTests.NamesCallAndOuterCalls;
var
  mSite: TAtlasCallSite;
begin
  // Beispiel aus #438.
  mSite := ScanEnd('  ShowMessage(Format(''%d Zeilen'', [');
  Assert.AreEqual('Format', mSite.Name);
  Assert.AreEqual(1, Integer(Length(mSite.Outer)));
  Assert.AreEqual('ShowMessage', mSite.Outer[0]);
  // Nach der schließenden Klammer von Format wieder ShowMessage, ohne äußere Aufrufe.
  mSite := ScanEnd('  ShowMessage(Format(''%d'', [N])');
  Assert.AreEqual('ShowMessage', mSite.Name);
  Assert.AreEqual(0, Integer(Length(mSite.Outer)));
  // Qualifizierter Aufruf: letzter Bezeichner; Gruppierungsklammern zählen nicht als Ebene.
  mSite := ScanEnd('A(B((1 + 2), TStringList.Create(');
  Assert.AreEqual('Create', mSite.Name);
  Assert.AreEqual('A,B', String.Join(',', mSite.Outer));
  Assert.AreEqual('', ScanEnd('Liste[0](').Name, 'Nach ] kein Name');
end;

{ TAtlasSignatureControllerTests }

procedure TAtlasSignatureControllerTests.SwitchesToFittingOverload;
var
  mView: TFakeSignatureView;
  mViewRef: IAtlasSignatureView;
  mController: TAtlasSignatureController;
begin
  mView := TFakeSignatureView.Create;
  mViewRef := mView;
  mController := TAtlasSignatureController.Create(mViewRef);
  try
    mController.Show(FormatHelp, 0);
    Assert.AreEqual(0, mView.Signature, 'Kürzeste passende Variante zuerst');
    mController.UpdateParameter(1);
    Assert.AreEqual(0, mView.Signature);
    Assert.AreEqual(1, mView.Parameter);
    // #437: Beim dritten Argument wechselt der Hint auf die Variante mit TFormatSettings.
    mController.UpdateParameter(2);
    Assert.AreEqual(1, mView.Signature);
    Assert.AreEqual(2, mView.Parameter);
    // Zurück (Rücktaste über das Komma): die gezeigte Variante passt weiter und bleibt.
    mController.UpdateParameter(1);
    Assert.AreEqual(1, mView.Signature);
    mController.Close;
    Assert.IsFalse(mView.Shown);
  finally
    mController.Free;
  end;
end;

procedure TAtlasSignatureControllerTests.ManualOverloadSwitchWraps;
var
  mView: TFakeSignatureView;
  mViewRef: IAtlasSignatureView;
  mController: TAtlasSignatureController;
  mHelp: TAtlasSignatureHelp;
begin
  mView := TFakeSignatureView.Create;
  mViewRef := mView;
  mController := TAtlasSignatureController.Create(mViewRef);
  try
    mHelp := FormatHelp;
    mHelp.ActiveSignature := 1;
    mController.Show(mHelp, 0);
    Assert.AreEqual(1, mView.Signature, 'Vom Server gewählte Variante, wenn sie passt');
    mController.NextOverload;
    Assert.AreEqual(0, mView.Signature, 'Alt+↓ läuft im Kreis');
    mController.PreviousOverload;
    Assert.AreEqual(1, mView.Signature);
    // Klick auf eine Überladung im Hint.
    mController.SelectOverload(0);
    Assert.AreEqual(0, mView.Signature);
    // Beim dritten Argument passt nur noch die Variante mit TFormatSettings.
    mController.UpdateParameter(2);
    Assert.IsFalse(mController.OverloadFits(0));
    Assert.IsTrue(mController.OverloadFits(1));
    // Leere Hilfe schließt.
    mController.Show(Default(TAtlasSignatureHelp), 0);
    Assert.IsFalse(mController.Active);
  finally
    mController.Free;
  end;
end;

procedure TAtlasSignatureControllerTests.ReadsLspSignatureHelp;
var
  mResponse: TJSONValue;
  mHelp: TAtlasSignatureHelp;
begin
  mResponse := TJSONObject.ParseJSONValue(
    '{"signatures":[{"label":"procedure Add(const S: string; Index: Integer)",' +
    '"documentation":{"kind":"markdown","value":"Fügt ein."},' +
    '"parameters":[{"label":[14,29],"documentation":"Der Text"},{"label":"Index: Integer"}]}],' +
    '"activeSignature":0,"activeParameter":1}');
  try
    mHelp := TAtlasServerSignatureProvider.HelpFromLsp(mResponse);
  finally
    mResponse.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mHelp.Signatures)));
  Assert.AreEqual(0, mHelp.ActiveSignature);
  Assert.AreEqual(1, mHelp.ActiveParameter);
  Assert.AreEqual('Fügt ein.', mHelp.Signatures[0].Documentation);
  Assert.AreEqual('const S: string', mHelp.Signatures[0].Parameters[0].Text(mHelp.Signatures[0].Label_));
  Assert.AreEqual('Der Text', mHelp.Signatures[0].Parameters[0].Documentation);
  Assert.AreEqual('Index: Integer', mHelp.Signatures[0].Parameters[1].Text(mHelp.Signatures[0].Label_));
  Assert.IsTrue(TAtlasServerSignatureProvider.HelpFromLsp(nil).IsEmpty);
end;

procedure TAtlasSignatureControllerTests.TypeMismatchDimsAndSkipsOverload;
var
  mView: TFakeSignatureView;
  mViewRef: IAtlasSignatureView;
  mController: TAtlasSignatureController;
  mHelp: TAtlasSignatureHelp;
begin
  mView := TFakeSignatureView.Create;
  mViewRef := mView;
  mController := TAtlasSignatureController.Create(mViewRef);
  try
    // Gleich viele Parameter, aber nur die Variante mit Char passt nach den Typen.
    mController.Show(StringListHelp, 2);
    Assert.AreEqual(1, mView.Signature, 'Verträgliche Variante vorgewählt');
    Assert.IsFalse(mController.OverloadFits(0), 'TDuplicates gedämpft');
    Assert.IsTrue(mController.OverloadFits(1));
    // Auch eine vom Server gewählte, aber unverträgliche Variante wird nicht genommen.
    mHelp := StringListHelp;
    mHelp.ActiveSignature := 0;
    mController.Show(mHelp, 2);
    Assert.AreEqual(1, mView.Signature);
    // Von Hand bleibt sie erreichbar.
    mController.SelectOverload(0);
    Assert.AreEqual(0, mView.Signature);
    Assert.IsFalse(mController.OverloadFits(0));
  finally
    mController.Free;
  end;
end;

procedure TAtlasSignatureControllerTests.ReadsArgumentFitFromServer;
var
  mResponse: TJSONValue;
  mHelp: TAtlasSignatureHelp;
begin
  mResponse := TJSONObject.ParseJSONValue(
    '{"signatures":[{"label":"constructor Create(OwnsObjects: Boolean)","parameters":[{"label":[19,39]}],' +
    '"data":{"fits":false,"mismatch":0}},{"label":"constructor Create(QuoteChar, Delimiter: Char)",' +
    '"parameters":[{"label":[19,28]},{"label":[30,39]}],"data":{"fits":true,"mismatch":-1}},' +
    '{"label":"constructor Create","parameters":[]}],"activeSignature":1,"activeParameter":0}');
  try
    mHelp := TAtlasServerSignatureProvider.HelpFromLsp(mResponse);
  finally
    mResponse.Free;
  end;
  Assert.AreEqual(3, Integer(Length(mHelp.Signatures)));
  Assert.IsTrue(mHelp.Signatures[0].TypeMismatch);
  Assert.AreEqual(0, mHelp.Signatures[0].MismatchArgument);
  Assert.IsFalse(mHelp.Signatures[1].TypeMismatch);
  Assert.IsFalse(mHelp.Signatures[2].TypeMismatch, 'Ohne Angabe passend');
end;

procedure TAtlasSignatureControllerTests.TooManyArgumentsCountsOnly;
var
  mHelp: TAtlasSignatureHelp;
begin
  // StrToInt(Edit1.Text, 10 (#439): eine Überladung mit einem Parameter, zweites Argument zu viel.
  mHelp := Default(TAtlasSignatureHelp);
  SetLength(mHelp.Signatures, 2);
  SetLength(mHelp.Signatures[0].Parameters, 1);
  SetLength(mHelp.Signatures[1].Parameters, 1);
  Assert.IsFalse(TAtlasSignatureController.TooManyArguments(mHelp, 0));
  Assert.IsTrue(TAtlasSignatureController.TooManyArguments(mHelp, 1));
  // Nur die Anzahl zählt: ein unverträglicher Typ ist kein Fehlerzustand.
  mHelp.Signatures[0].TypeMismatch := True;
  Assert.IsFalse(TAtlasSignatureController.TooManyArguments(mHelp, 0));
  // Leere Klammern passen immer, ohne Signaturen gibt es keinen Fehler.
  Assert.IsTrue(TAtlasSignatureController.CountFits(Default(TAtlasSignature), 0));
  Assert.IsFalse(TAtlasSignatureController.CountFits(Default(TAtlasSignature), 1));
  Assert.IsFalse(TAtlasSignatureController.TooManyArguments(Default(TAtlasSignatureHelp), 3));
  mHelp := Default(TAtlasSignatureHelp);
end;

procedure TAtlasSignatureControllerTests.ReadsFormatPlaceholders;
var
  mResponse: TJSONValue;
  mHelp: TAtlasSignatureHelp;
begin
  // Platzhalter (#451) wie vom Server.
  mResponse := TJSONObject.ParseJSONValue(
    '{"signatures":[{"label":"function Format(const Format: string; const Args: array of const): string",' +
    '"parameters":[{"label":[16,37]},{"label":[39,66]}]}],"activeSignature":0,"activeParameter":1,' +
    '"format":{"formatParameter":0,"listParameter":1,"argumentCount":2,"activeArgument":1,"placeholders":[' +
    '{"text":"%s","type":"s","valid":true,"argument":0,"width":-1,"precision":-1,' +
    '"range":{"start":{"line":3,"character":15},"end":{"line":3,"character":17}}},' +
    '{"text":"%q","valid":false,"argument":-1,"width":-1,"precision":-1}],' +
    '"arguments":[{"start":{"line":3,"character":35},"end":{"line":3,"character":43}}],' +
    '"problem":{"kind":"typeConflict","placeholder":1,"argument":0,"argumentKind":"string"}}}');
  try
    mHelp := TAtlasServerSignatureProvider.HelpFromLsp(mResponse);
  finally
    mResponse.Free;
  end;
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
  Assert.IsFalse(TAtlasServerSignatureProvider.HelpFromLsp(nil).Format.Found);
end;

procedure TAtlasSignatureControllerTests.ReadsParameterValues;
var
  mResponse: TJSONValue;
  mHelp: TAtlasSignatureHelp;
begin
  mResponse := TJSONObject.ParseJSONValue(
    '{"signatures":[{"label":"procedure Open(AMode: TMode; AOptions: TOptions = [])",' +
    '"parameters":[{"label":[15,27]},{"label":[29,52]}],"data":{"values":{"type":"TOptions",' +
    '"values":["TOption.Read","TOption.Write"],"more":3,"set":true,"scoped":true,"defaultValue":"Read"}}},' +
    '{"label":"procedure Open(AMode: TMode)","parameters":[{"label":[15,27]}]}],' +
    '"activeSignature":0,"activeParameter":1}');
  try
    mHelp := TAtlasServerSignatureProvider.HelpFromLsp(mResponse);
  finally
    mResponse.Free;
  end;
  Assert.IsTrue(mHelp.Signatures[0].Values.Found);
  Assert.AreEqual(1, mHelp.Signatures[0].Values.Parameter);
  Assert.AreEqual(2, Integer(Length(mHelp.Signatures[0].Values.Values)));
  Assert.AreEqual('TOption.Write', mHelp.Signatures[0].Values.Values[1]);
  Assert.AreEqual(3, mHelp.Signatures[0].Values.More);
  Assert.IsTrue(mHelp.Signatures[0].Values.IsSet);
  Assert.IsTrue(mHelp.Signatures[0].Values.Scoped);
  Assert.AreEqual('TOptions', mHelp.Signatures[0].Values.TypeName);
  Assert.AreEqual('Read', mHelp.Signatures[0].Values.DefaultValue);
  Assert.IsFalse(mHelp.Signatures[1].Values.Found, 'ohne data.values keine Werte');
  mHelp := Default(TAtlasSignatureHelp);
end;

procedure TAtlasCallScannerTests.DetectsRemovedClosingParen;
const
  cTyped = '  myList := TStringList.Create(True)';
begin
  // Rücktaste hinter ")".
  Assert.IsTrue(TAtlasCallScanner.RemovedClosingParen(cTyped + ';', '  myList := TStringList.Create(True;'));
  Assert.IsTrue(TAtlasCallScanner.RemovedClosingParen(cTyped, '  myList := TStringList.Create(True'));
  // Entf vor ")" mitten in der Zeile, auch bei doppelter Klammer.
  Assert.IsTrue(TAtlasCallScanner.RemovedClosingParen('Foo(Bar()) + 1', 'Foo(Bar() + 1'));
  // Danach steht der Caret wieder im Aufruf.
  Assert.IsTrue(TAtlasCallScanner.Scan('  myList := TStringList.Create(True', 35).Found);
end;

procedure TAtlasCallScannerTests.OtherEditsAreNoRemovedParen;
begin
  Assert.IsFalse(TAtlasCallScanner.RemovedClosingParen('Foo(True)', 'Foo(Tru)'));
  Assert.IsFalse(TAtlasCallScanner.RemovedClosingParen('Foo(True)', 'Foo(True)'));
  Assert.IsFalse(TAtlasCallScanner.RemovedClosingParen('Foo(True)', 'Foo(True));'));
  Assert.IsFalse(TAtlasCallScanner.RemovedClosingParen('Foo(True)', 'Foo(Tr)'));
  Assert.IsFalse(TAtlasCallScanner.RemovedClosingParen('Foo(', 'Foo'));
  Assert.IsFalse(TAtlasCallScanner.RemovedClosingParen('', ''));
end;

procedure TAtlasSignatureControllerTests.UpdateFormatKeepsOverload;
var
  mView: TFakeSignatureView;
  mViewRef: IAtlasSignatureView;
  mController: TAtlasSignatureController;
  mHelp: TAtlasSignatureHelp;
  mFormat: TAtlasSignatureFormat;
begin
  mView := TFakeSignatureView.Create;
  mViewRef := mView;
  mController := TAtlasSignatureController.Create(mViewRef);
  try
    mHelp := Default(TAtlasSignatureHelp);
    SetLength(mHelp.Signatures, 2);
    SetLength(mHelp.Signatures[0].Parameters, 1);
    SetLength(mHelp.Signatures[1].Parameters, 2);
    mHelp.ActiveSignature := 1;
    mController.Show(mHelp, 1);
    mFormat := Default(TAtlasSignatureFormat);
    mFormat.Found := True;
    mFormat.ActiveArgument := 2;
    mController.UpdateFormat(mFormat);
    Assert.AreEqual(1, mController.Signature);
    Assert.AreEqual(2, mController.Help.Format.ActiveArgument);
    mController.Close;
    // Geschlossen: nichts mehr.
    mController.UpdateFormat(mFormat);
    Assert.IsFalse(mController.Active);
  finally
    mController.Free;
  end;
end;

{ TAtlasServerSignatureSourceTests }

const
  cSignatureReply = '"result":{"signatures":[{"label":"procedure Add(const S: string)",' +
    '"parameters":[{"label":[14,29]}]}],"activeSignature":0,"activeParameter":0}';

function SignatureSource(ASession: TLspSession): IAtlasSignatureSource;
begin
  Result := TAtlasServerSignatureProvider.Create(
    function: TLspSession
    begin
      Result := ASession;
    end, 1000);
end;

/// <summary>Fragt ASource nach Zeile 2, Zeichen 6 von C:\P\A.pas; True, wenn binnen AWaitMs der Rückruf kam.
/// </summary>
function AskSignature(const ASource: IAtlasSignatureSource; AWaitMs: Cardinal; out AHelp: TAtlasSignatureHelp;
  ACancel: Boolean = False): Boolean;
var
  mCalled: Boolean;
  mHelp: TAtlasSignatureHelp;
begin
  mCalled := False;
  Assert.IsTrue(ASource.Query('C:\P\A.pas', 'begin'#13#10'  Add('#13#10'end.', 1, 6,
    procedure(const AValue: TAtlasSignatureHelp)
    begin
      mHelp := AValue;
      mCalled := True;
    end), 'Anfrage gestartet');
  if ACancel then
  begin
    ASource.Cancel;
  end;
  Result := TTestWait.Synchronized(
    function: Boolean
    begin
      Result := mCalled;
    end, AWaitMs);
  ASource.Shutdown;
  AHelp := mHelp;
end;

function HelpOf(const AJson: string): TAtlasSignatureHelp;
var
  mResponse: TJSONValue;
begin
  mResponse := TJSONObject.ParseJSONValue(AJson);
  try
    Result := TAtlasServerSignatureProvider.HelpFromLsp(mResponse);
  finally
    mResponse.Free;
  end;
end;

procedure TAtlasServerSignatureSourceTests.AsksServerAndAnswersInMainThread;
var
  mFake: TAtlasLspSessionFake;
  mHelp: TAtlasSignatureHelp;
begin
  mFake := TAtlasLspSessionFake.Create(cSignatureReply);
  try
    Assert.IsTrue(AskSignature(SignatureSource(mFake.Session), TTestWait.cSynchronizedMs, mHelp), 'Rückruf kam nicht');
    Assert.AreEqual(1, Integer(Length(mHelp.Signatures)));
    Assert.AreEqual('procedure Add(const S: string)', mHelp.Signatures[0].Label_);
    Assert.AreEqual(14, mHelp.Signatures[0].Parameters[0].Start);
    Assert.Contains(mFake.Sent, 'textDocument/signatureHelp');
    Assert.Contains(mFake.Sent, '"line":1');
    Assert.Contains(mFake.Sent, '"character":6');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerSignatureSourceTests.NothingWithoutFileOrServer;
var
  mFake: TAtlasLspSessionFake;
  mSource: IAtlasSignatureSource;
  mCallback: TAtlasSignatureCallback;
begin
  mCallback :=
    procedure(const AValue: TAtlasSignatureHelp)
    begin
    end;
  mFake := TAtlasLspSessionFake.Create(cSignatureReply);
  try
    mSource := SignatureSource(mFake.Session);
    Assert.IsFalse(mSource.Query('', 'begin', 0, 0, mCallback), 'ohne Datei');
    mSource := nil;
    Assert.AreEqual('', mFake.Sent, 'nichts gefragt');
  finally
    mFake.Free;
  end;
  Assert.IsFalse(SignatureSource(nil).Query('C:\P\A.pas', 'begin', 0, 0, mCallback), 'ohne Server');
end;

procedure TAtlasServerSignatureSourceTests.ServerErrorGivesEmptyHelp;
var
  mFake: TAtlasLspSessionFake;
  mHelp: TAtlasSignatureHelp;
begin
  mFake := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":"kaputt"}');
  try
    Assert.IsTrue(AskSignature(SignatureSource(mFake.Session), TTestWait.cSynchronizedMs, mHelp), 'Rückruf kam nicht');
    Assert.AreEqual(0, Integer(Length(mHelp.Signatures)));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerSignatureSourceTests.CancelDropsTheAnswer;
var
  mFake: TAtlasLspSessionFake;
  mHelp: TAtlasSignatureHelp;
begin
  mFake := TAtlasLspSessionFake.Create(cSignatureReply);
  try
    Assert.IsFalse(AskSignature(SignatureSource(mFake.Session), 300, mHelp, True), 'abgebrochen, trotzdem Rückruf');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerSignatureSourceTests.ReadsFormatProblemKinds;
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

procedure TAtlasServerSignatureSourceTests.FindsTextLabelInSignature;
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

procedure TAtlasServerSignatureSourceTests.FormatRangeEmptyOnlyWithoutText;
var
  mRange: TAtlasFormatRange;
begin
  mRange := Default(TAtlasFormatRange);
  Assert.IsTrue(mRange.IsEmpty);
  mRange.StartCharacter := 3;
  mRange.EndCharacter := 5;
  Assert.IsFalse(mRange.IsEmpty, 'zwei Zeichen');
  mRange.EndCharacter := 3;
  mRange.EndLine := 1;
  Assert.IsFalse(mRange.IsEmpty, 'über die Zeile hinaus');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCallScannerTests);
  TDUnitX.RegisterTestFixture(TAtlasSignatureControllerTests);
  TDUnitX.RegisterTestFixture(TAtlasServerSignatureSourceTests);

end.
