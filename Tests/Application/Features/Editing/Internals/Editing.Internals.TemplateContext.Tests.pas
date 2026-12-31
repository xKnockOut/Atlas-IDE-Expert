unit Editing.Internals.TemplateContext.Tests;

// Tests für den Ort der Schreibmarke der Code-Vorlagen (#2656): Unit, Klasse und Methode im Rumpf, in lokalen
// Prozeduren, in der Klassendeklaration und außerhalb; Klasse unter Test nur in Testunits; die Antwort als JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTemplateContextTests = class
  public
    [Test]
    procedure MethodBodyGivesClassAndMethod;
    [Test]
    procedure LocalProcedureBelongsToItsMethod;
    [Test]
    procedure ClassDeclarationGivesClass;
    [Test]
    procedure OutsideOfEverythingOnlyUnit;
    [Test]
    procedure PlainRoutineHasNoClass;
    [Test]
    procedure TestUnitNamesTestedClass;
    [Test]
    procedure NoTestedClassOutsideTestUnits;
    [Test]
    [TestCase('Tests', 'TKundeTests,TKunde')]
    [TestCase('Test', 'TKundeTest,TKunde')]
    [TestCase('Verschachtelt', 'TAussen.TKundeTests,TKunde')]
    [TestCase('OhneEndung', 'TKunde,')]
    [TestCase('NurEndung', 'TTests,')]
    procedure TestedClassFromFixture(const AFixture, AExpected: string);
    [Test]
    procedure AnswerAsJson;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Editing.Internals.TemplateContext,
  Editing.Internals.TemplateContext.Protocol;

const
  cUnit =
    'unit Kunden;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TKunde = class'#13#10 +
    '  private'#13#10 +
    '    FName: string;'#13#10 +
    '  public'#13#10 +
    '    procedure Laden;'#13#10 +
    '  end;'#13#10 +
    'procedure Frei;'#13#10 +
    'implementation'#13#10 +
    'procedure TKunde.Laden;'#13#10 +
    '  procedure Lokal;'#13#10 +
    '  begin'#13#10 +
    '    Writeln(''lokal'');'#13#10 +
    '  end;'#13#10 +
    'begin'#13#10 +
    '  Writeln(''rumpf'');'#13#10 +
    'end;'#13#10 +
    'procedure Frei;'#13#10 +
    'begin'#13#10 +
    '  Writeln(''frei'');'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;

  cTestUnit =
    'unit Kunden.Tests;'#13#10 +
    'interface'#13#10 +
    'uses'#13#10 +
    '  DUnitX.TestFramework;'#13#10 +
    'type'#13#10 +
    '  [TestFixture]'#13#10 +
    '  TKundeTests = class'#13#10 +
    '  public'#13#10 +
    '    [Test]'#13#10 +
    '    procedure Laedt;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TKundeTests.Laedt;'#13#10 +
    'begin'#13#10 +
    '  Assert.Pass;'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;

function ContextAt(const AText, ANeedle: string): TTemplateContext;
var
  mTree: TSyntaxTree;
  mOffset: Integer;
begin
  mOffset := Pos(ANeedle, AText);
  Assert.IsTrue(mOffset > 0, 'nicht gefunden: ' + ANeedle);
  mTree := TPascalParser.Parse(AText);
  try
    // Offsets des Baums zählen ab 0.
    Result := TTemplateContexts.At(mTree, 'C:\Quellen\Datei.pas', mOffset - 1);
  finally
    mTree.Free;
  end;
end;

procedure TTemplateContextTests.MethodBodyGivesClassAndMethod;
var
  mContext: TTemplateContext;
begin
  mContext := ContextAt(cUnit, 'Writeln(''rumpf'')');
  Assert.AreEqual('Kunden', mContext.UnitName);
  Assert.AreEqual('TKunde', mContext.ClassName);
  Assert.AreEqual('Laden', mContext.MethodName);
  Assert.AreEqual('', mContext.TestedClass);
end;

procedure TTemplateContextTests.LocalProcedureBelongsToItsMethod;
var
  mContext: TTemplateContext;
begin
  mContext := ContextAt(cUnit, 'Writeln(''lokal'')');
  Assert.AreEqual('TKunde', mContext.ClassName);
  Assert.AreEqual('Laden', mContext.MethodName);
end;

procedure TTemplateContextTests.ClassDeclarationGivesClass;
var
  mContext: TTemplateContext;
begin
  mContext := ContextAt(cUnit, 'FName: string');
  Assert.AreEqual('TKunde', mContext.ClassName);
  Assert.AreEqual('', mContext.MethodName);
end;

procedure TTemplateContextTests.OutsideOfEverythingOnlyUnit;
var
  mContext: TTemplateContext;
begin
  mContext := ContextAt(cUnit, 'implementation');
  Assert.AreEqual('Kunden', mContext.UnitName);
  Assert.AreEqual('', mContext.ClassName);
  Assert.AreEqual('', mContext.MethodName);
end;

procedure TTemplateContextTests.PlainRoutineHasNoClass;
var
  mContext: TTemplateContext;
begin
  mContext := ContextAt(cUnit, 'Writeln(''frei'')');
  Assert.AreEqual('', mContext.ClassName);
  Assert.AreEqual('Frei', mContext.MethodName);
end;

procedure TTemplateContextTests.TestUnitNamesTestedClass;
var
  mContext: TTemplateContext;
begin
  mContext := ContextAt(cTestUnit, 'Assert.Pass');
  Assert.AreEqual('Kunden.Tests', mContext.UnitName);
  Assert.AreEqual('TKundeTests', mContext.ClassName);
  Assert.AreEqual('Laedt', mContext.MethodName);
  Assert.AreEqual('TKunde', mContext.TestedClass);
end;

procedure TTemplateContextTests.NoTestedClassOutsideTestUnits;
var
  mContext: TTemplateContext;
begin
  // Ohne DUnitX.TestFramework im uses ist TKundeTests eine gewöhnliche Klasse.
  mContext := ContextAt(StringReplace(cTestUnit, 'DUnitX.TestFramework', 'System.Classes', []), 'Assert.Pass');
  Assert.AreEqual('TKundeTests', mContext.ClassName);
  Assert.AreEqual('', mContext.TestedClass);
end;

procedure TTemplateContextTests.TestedClassFromFixture(const AFixture, AExpected: string);
begin
  Assert.AreEqual(AExpected, TTemplateContexts.TestedClassOf(AFixture));
end;

procedure TTemplateContextTests.AnswerAsJson;
var
  mContext: TTemplateContext;
  mPrefixes: TPascalNamePrefixes;
  mAnswer: TJSONObject;
begin
  mContext := Default(TTemplateContext);
  mContext.UnitName := 'Kunden';
  mContext.ClassName := 'TKunde';
  mContext.MethodName := 'Laden';
  mPrefixes := TPascalNamePrefixes.None;
  mPrefixes.FieldPrefix := 'F';
  mAnswer := TTemplateContextProtocol.ToJson(mContext, mPrefixes, 'Anna');
  try
    Assert.AreEqual('Kunden', mAnswer.GetValue<string>('unitName'));
    Assert.AreEqual('TKunde', mAnswer.GetValue<string>('className'));
    Assert.AreEqual('Laden', mAnswer.GetValue<string>('methodName'));
    Assert.AreEqual('', mAnswer.GetValue<string>('testedClass'));
    Assert.AreEqual('F', mAnswer.GetValue<string>('prefixes.field'));
    Assert.AreEqual('', mAnswer.GetValue<string>('prefixes.local'));
    Assert.AreEqual('Anna', mAnswer.GetValue<string>('user'));
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTemplateContextTests);

end.
