unit Atlas.IDE.Editor.Templates.Internals.Expressions.Tests;

// Code-Vorlagen mit Atlas-Platzhaltern (#2656): Auswertung der Ausdrücke, Präfixe je Art, leere Werte ohne Modul
// und Server, unbekannte Ausdrücke, Abfrage beim Server und die mitgelieferten Vorlagen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasTemplateExpressionsTests = class
  public
    [Test]
    procedure IssueAndTitle;
    [Test]
    procedure PlaceValues;
    [Test]
    procedure PrefixPerKind;
    [Test]
    [TestCase('OhnePraefix', 'Count,,Count')]
    [TestCase('Klein', 'count,F,FCount')]
    [TestCase('SchonMitPraefix', 'FCount,F,FCount')]
    [TestCase('PraefixAlsWortanfang', 'menu,m,mMenu')]
    [TestCase('Unterstrich', 'Count,_,_Count')]
    [TestCase('UnterstrichDa', '_Count,_,_Count')]
    procedure PrefixedNames(const AName, APrefix, AExpected: string);
    [Test]
    procedure EmptyValuesWithoutModules;
    [Test]
    procedure UnknownExpressionStaysEmpty;
    [Test]
    procedure TextsAndConcatenation;
    [Test]
    procedure PointOfTemplate;
    [Test]
    procedure NeedsServerOnlyForServerValues;
    [Test]
    procedure ServerArguments;
    [Test]
    procedure ServerAnswer;
    [Test]
    procedure ForeignAnswerKeepsValues;
    [Test]
    procedure IssueKeyWithoutHash;
    [Test]
    procedure BuiltinTemplates;
    [Test]
    procedure UsesAtlasLanguage;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Editor.Templates.Contract,
  Atlas.IDE.Editor.Templates.Internals.Expressions,
  Atlas.IDE.Editor.Templates.Internals.Answer,
  Atlas.IDE.Editor.Templates.Internals.Builtins;

function Values: TAtlasTemplateValues;
begin
  Result := Default(TAtlasTemplateValues);
  Result.Issue := '2434';
  Result.IssueTitle := 'Feldleiste im Issue-Fenster';
  Result.UnitName := 'Kunden';
  Result.ClassName := 'TKunde';
  Result.MethodName := 'Laden';
  Result.TestedClass := 'TKunde';
  Result.Date := '2026-12-03';
  Result.User := 'Anna';
  Result.Prefixes[TAtlasTemplateNameKind.Local] := 'm';
  Result.Prefixes[TAtlasTemplateNameKind.Field] := 'F';
  Result.Prefixes[TAtlasTemplateNameKind.Parameter] := 'A';
  Result.Prefixes[TAtlasTemplateNameKind.Constant] := 'c';
end;

/// <summary>Wert des Platzhalters AName im Ergebnis; Assert.Fail ohne.</summary>
function ValueOf(const ARun: TAtlasTemplateRun; const AName: string): string;
var
  mPoint: TAtlasCodeTemplatePoint;
begin
  for mPoint in ARun.Points do
  begin
    if mPoint.Name = AName then
    begin
      Exit(mPoint.Value);
    end;
  end;
  Assert.Fail('Platzhalter fehlt: ' + AName);
  Result := '';
end;

{ TAtlasTemplateExpressionsTests }

procedure TAtlasTemplateExpressionsTests.IssueAndTitle;
var
  mRun: TAtlasTemplateRun;
begin
  mRun := TAtlasTemplateExpressions.Run('issue := atlas.issue; issueTitle := atlas.issueTitle', Values);
  Assert.AreEqual(2, Integer(Length(mRun.Points)));
  Assert.AreEqual('issue', mRun.Points[0].Name);
  Assert.AreEqual('2434', mRun.Points[0].Value);
  Assert.AreEqual('issueTitle', mRun.Points[1].Name);
  Assert.AreEqual('Feldleiste im Issue-Fenster', mRun.Points[1].Value);
  Assert.AreEqual(0, Integer(Length(mRun.Unknown)));
end;

procedure TAtlasTemplateExpressionsTests.PlaceValues;
var
  mRun: TAtlasTemplateRun;
begin
  // Zeilenumbrüche trennen wie ";", Groß-/Kleinschreibung hinter atlas. ist egal.
  mRun := TAtlasTemplateExpressions.Run('u := atlas.unitName'#13#10'c := ATLAS.CLASSNAME'#10 +
    'm := atlas.methodName; t := atlas.testedClass; d := atlas.date; who := atlas.user', Values);
  Assert.AreEqual('Kunden', ValueOf(mRun, 'u'));
  Assert.AreEqual('TKunde', ValueOf(mRun, 'c'));
  Assert.AreEqual('Laden', ValueOf(mRun, 'm'));
  Assert.AreEqual('TKunde', ValueOf(mRun, 't'));
  Assert.AreEqual('2026-12-03', ValueOf(mRun, 'd'));
  Assert.AreEqual('Anna', ValueOf(mRun, 'who'));
end;

procedure TAtlasTemplateExpressionsTests.PrefixPerKind;
var
  mRun: TAtlasTemplateRun;
begin
  mRun := TAtlasTemplateExpressions.Run('f := atlas.prefix(field, Count); l := atlas.prefix(local, Count); ' +
    'p := atlas.prefix(Parameter, Count); k := atlas.prefix(constant, ''Count'')', Values);
  Assert.AreEqual('FCount', ValueOf(mRun, 'f'));
  Assert.AreEqual('mCount', ValueOf(mRun, 'l'));
  Assert.AreEqual('ACount', ValueOf(mRun, 'p'));
  Assert.AreEqual('cCount', ValueOf(mRun, 'k'));
end;

procedure TAtlasTemplateExpressionsTests.PrefixedNames(const AName, APrefix, AExpected: string);
begin
  Assert.AreEqual(AExpected, TAtlasTemplateExpressions.Prefixed(AName, APrefix));
end;

procedure TAtlasTemplateExpressionsTests.EmptyValuesWithoutModules;
var
  mRun: TAtlasTemplateRun;
  mPoint: TAtlasCodeTemplatePoint;
begin
  // Ohne Tracker, Tests und Server: alle Werte leer, kein Abbruch; ohne Präfix bleibt der Name.
  mRun := TAtlasTemplateExpressions.Run('issue := atlas.issue; t := atlas.testedClass; ' +
    'f := atlas.prefix(field, Count)', Default(TAtlasTemplateValues));
  Assert.AreEqual(3, Integer(Length(mRun.Points)));
  for mPoint in mRun.Points do
  begin
    if mPoint.Name = 'f' then
    begin
      Assert.AreEqual('Count', mPoint.Value);
    end
    else
    begin
      Assert.AreEqual('', mPoint.Value, mPoint.Name);
    end;
  end;
  Assert.AreEqual(0, Integer(Length(mRun.Unknown)));
end;

procedure TAtlasTemplateExpressionsTests.UnknownExpressionStaysEmpty;
var
  mRun: TAtlasTemplateRun;
begin
  mRun := TAtlasTemplateExpressions.Run('x := atlas.wetter; y := atlas.prefix(global, Count); ' +
    'ohne Zuweisung; z := atlas.issue', Values);
  Assert.AreEqual('', ValueOf(mRun, 'x'));
  Assert.AreEqual('', ValueOf(mRun, 'y'));
  Assert.AreEqual('2434', ValueOf(mRun, 'z'), 'die übrigen Zuweisungen gelten weiter');
  Assert.AreEqual(3, Integer(Length(mRun.Unknown)));
  Assert.AreEqual('atlas.wetter', mRun.Unknown[0]);
  Assert.AreEqual('ohne Zuweisung', mRun.Unknown[2]);
end;

procedure TAtlasTemplateExpressionsTests.TextsAndConcatenation;
var
  mRun: TAtlasTemplateRun;
begin
  mRun := TAtlasTemplateExpressions.Run('name := ''Test'' + atlas.methodName; ' +
    'note := ''Kunde''''s; Teil'' + '' '' + atlas.user', Values);
  Assert.AreEqual('TestLaden', ValueOf(mRun, 'name'));
  Assert.AreEqual('Kunde''s; Teil Anna', ValueOf(mRun, 'note'), '";" in Hochkommas trennt nicht');
end;

procedure TAtlasTemplateExpressionsTests.PointOfTemplate;
var
  mValues: TAtlasTemplateValues;
  mPoint: TAtlasCodeTemplatePoint;
  mRun: TAtlasTemplateRun;
begin
  mValues := Values;
  mPoint.Name := 'name';
  mPoint.Value := 'Total';
  mValues.Points := TArray<TAtlasCodeTemplatePoint>.Create(mPoint);
  mRun := TAtlasTemplateExpressions.Run('field := atlas.prefix(field, atlas.point(name)); ' +
    'copy := atlas.point(NAME); none := atlas.point(fehlt)', mValues);
  Assert.AreEqual('FTotal', ValueOf(mRun, 'field'));
  Assert.AreEqual('Total', ValueOf(mRun, 'copy'));
  Assert.AreEqual('', ValueOf(mRun, 'none'));
end;

procedure TAtlasTemplateExpressionsTests.NeedsServerOnlyForServerValues;
begin
  Assert.IsFalse(TAtlasTemplateExpressions.NeedsServer('issue := atlas.issue; d := atlas.date'));
  Assert.IsTrue(TAtlasTemplateExpressions.NeedsServer('c := atlas.className'));
  Assert.IsTrue(TAtlasTemplateExpressions.NeedsServer('f := atlas.prefix(field, Count)'));
  Assert.IsTrue(TAtlasTemplateExpressions.NeedsServer('u := atlas.user'));
end;

procedure TAtlasTemplateExpressionsTests.ServerArguments;
begin
  Assert.AreEqual('["file:///C:/Q/Kunden.pas",{"line":4,"character":2}]',
    TAtlasTemplateAnswer.Arguments('file:///C:/Q/Kunden.pas', 4, 2));
end;

procedure TAtlasTemplateExpressionsTests.ServerAnswer;
var
  mAnswer: TJSONValue;
  mValues: TAtlasTemplateValues;
begin
  mValues := Default(TAtlasTemplateValues);
  mValues.Issue := '7';
  mAnswer := TJSONObject.ParseJSONValue('{"unitName": "Kunden.Tests", "className": "TKundeTests", ' +
    '"methodName": "Laedt", "testedClass": "TKunde", "prefixes": {"local": "", "field": "F", "parameter": "A", ' +
    '"constant": "c"}, "user": "Anna"}');
  try
    Assert.IsTrue(TAtlasTemplateAnswer.Read(mAnswer, mValues));
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('Kunden.Tests', mValues.UnitName);
  Assert.AreEqual('TKundeTests', mValues.ClassName);
  Assert.AreEqual('Laedt', mValues.MethodName);
  Assert.AreEqual('TKunde', mValues.TestedClass);
  Assert.AreEqual('Anna', mValues.User);
  Assert.AreEqual('', mValues.Prefixes[TAtlasTemplateNameKind.Local]);
  Assert.AreEqual('F', mValues.Prefixes[TAtlasTemplateNameKind.Field]);
  Assert.AreEqual('7', mValues.Issue, 'Werte ohne Server bleiben');
end;

procedure TAtlasTemplateExpressionsTests.ForeignAnswerKeepsValues;
var
  mValues: TAtlasTemplateValues;
  mAnswer: TJSONValue;
begin
  mValues := Values;
  mAnswer := TJSONArray.Create;
  try
    Assert.IsFalse(TAtlasTemplateAnswer.Read(mAnswer, mValues));
    Assert.IsFalse(TAtlasTemplateAnswer.Read(nil, mValues));
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('Kunden', mValues.UnitName);
end;

procedure TAtlasTemplateExpressionsTests.IssueKeyWithoutHash;
begin
  Assert.AreEqual('2434', TAtlasTemplateAnswer.IssueKey('#2434'));
  Assert.AreEqual('ATL-12', TAtlasTemplateAnswer.IssueKey('ATL-12'));
  Assert.AreEqual('', TAtlasTemplateAnswer.IssueKey(''));
end;

procedure TAtlasTemplateExpressionsTests.BuiltinTemplates;
var
  mFiles: TArray<TAtlasTemplateFile>;
  mFile: TAtlasTemplateFile;
begin
  mFiles := TAtlasTemplateBuiltins.All('de');
  Assert.AreEqual(3, Integer(Length(mFiles)));
  Assert.AreEqual('atodo', mFiles[0].Shortcut);
  Assert.AreEqual('atest', mFiles[1].Shortcut);
  Assert.AreEqual('afield', mFiles[2].Shortcut);
  for mFile in mFiles do
  begin
    Assert.AreEqual('atlas-' + mFile.Shortcut + '.xml', mFile.FileName);
    Assert.IsTrue(mFile.Xml.Contains('<template name="' + mFile.Shortcut + '"'), mFile.Shortcut);
    Assert.IsTrue(mFile.Xml.Contains('<script language="atlas"'), mFile.Shortcut);
    Assert.IsTrue(mFile.Xml.Contains('<![CDATA['), mFile.Shortcut);
  end;
  Assert.IsTrue(mFiles[0].Xml.Contains('// TODO #|issue|: |issueTitle|'));
  Assert.IsTrue(mFiles[0].Xml.Contains('TODO mit dem begonnenen Issue'));
  Assert.IsTrue(mFiles[2].Xml.Contains('field := atlas.prefix(field, atlas.point(name))'));
  Assert.IsTrue(TAtlasTemplateBuiltins.All('en')[0].Xml.Contains('TODO with the issue in progress'));
end;

procedure TAtlasTemplateExpressionsTests.UsesAtlasLanguage;
begin
  Assert.IsTrue(TAtlasTemplateBuiltins.UsesAtlas(TArray<string>.Create('Delphi', ' Atlas ')));
  Assert.IsFalse(TAtlasTemplateBuiltins.UsesAtlas(TArray<string>.Create('Delphi')));
  Assert.IsFalse(TAtlasTemplateBuiltins.UsesAtlas(nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTemplateExpressionsTests);

end.
