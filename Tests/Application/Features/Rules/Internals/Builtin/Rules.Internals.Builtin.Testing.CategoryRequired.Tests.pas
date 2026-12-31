unit Rules.Internals.Builtin.Testing.CategoryRequired.Tests;

// Tests der Regel dunitx-category-required (#2747): fehlende Kategorie, Kategorie eines anderen Bereichs,
// mehrere Kategorien, Testunit ohne Zuordnung, Testunit ohne Namen .Tests, Schnellkorrekturen und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDUnitXCategoryRequiredTests = class
  public
    [Test]
    procedure ReportsMissingCategory;
    [Test]
    procedure InsertFixAddsTheAttribute;
    [Test]
    procedure CategoryCarriedIsSilent;
    [Test]
    procedure ReportsCategoryOfAnotherArea;
    [Test]
    procedure ReplaceFixSwapsTheCategory;
    [Test]
    procedure SeveralCategoriesAndCommaList;
    [Test]
    procedure UnitWithoutRowIsSilent;
    [Test]
    procedure NoOptionIsSilent;
    [Test]
    procedure CoreTestClassWithModuleCategory;
    [Test]
    procedure UsesClauseWhenNoTestsSuffix;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Testing.CategoryRequired,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cOptions = '{"rules": {"dunitx-category-required": {"categories": [' +
    '{"units": "Atlas.IDE.Debugger.*", "category": "Atlas.IDE.Debugger"},' +
    '{"units": "Atlas.IDE.Tracker.*", "category": "Atlas.IDE.Tracker"}]}}}';

/// <summary>Testunit AUnitName mit der Klasse TWatchesTests, davor die Attribute AAttributes (je eine Zeile).</summary>
function TestUnit(const AUnitName, AUses, AAttributes: string): string;
begin
  Result := 'unit ' + AUnitName + ';'#10'interface'#10'uses'#10'  ' + AUses + ';'#10'type'#10 + AAttributes +
    '  TWatchesTests = class'#10'  public'#10'    [Test]'#10'    procedure Pruefe;'#10'  end;'#10'implementation'#10 +
    'procedure TWatchesTests.Pruefe;'#10'begin'#10'  Assert.IsTrue(True);'#10'end;'#10'end.';
end;

function Findings(const ASource: string; const AOptions: string = cOptions): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TDUnitXCategoryRequiredRule.Create, ASource, AOptions, 'Fall.pas');
end;

function FixedSource(const ASource: string; const AFinding: TRuleFinding): string;
begin
  Result := TTextChanges.Apply(ASource, AFinding.Fixes[0].Edits);
end;

{ TDUnitXCategoryRequiredTests }

procedure TDUnitXCategoryRequiredTests.ReportsMissingCategory;
var
  mFound: TArray<TRuleFinding>;
  mMessage: string;
begin
  mFound := Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework', '  [TestFixture]'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  mMessage := TRuleAssert.NumberedMessages(mFound, ' | ', 0);
  Assert.IsTrue(Pos('TWatchesTests ohne [Category(''Atlas.IDE.Debugger'')]', mMessage) > 0, mMessage);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TDUnitXCategoryRequiredTests.InsertFixAddsTheAttribute;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework', '  [TestFixture]'#10);
  mFound := Findings(mSource);
  mFixed := FixedSource(mSource, mFound[0]);
  Assert.IsTrue(Pos('  [TestFixture]'#10'  [Category(''Atlas.IDE.Debugger'')]'#10'  TWatchesTests', mFixed) > 0, mFixed);
  Assert.AreEqual(0, Integer(Length(Findings(mFixed))));
  mFound := nil;
end;

procedure TDUnitXCategoryRequiredTests.CategoryCarriedIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10'  [Category(''Atlas.IDE.Debugger'')]'#10)))));
  // Beide Attribute in einer Klammer.
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture, Category(''Atlas.IDE.Debugger'')]'#10)))));
end;

procedure TDUnitXCategoryRequiredTests.ReportsCategoryOfAnotherArea;
var
  mFound: TArray<TRuleFinding>;
  mMessage: string;
begin
  mFound := Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10'  [Category(''Atlas.IDE.Tracker'')]'#10));
  // Die richtige fehlt, die falsche steht da: eine Meldung zur falschen mit Ersetzen, keine zweite Meldung.
  Assert.AreEqual(1, Integer(Length(mFound)));
  mMessage := TRuleAssert.NumberedMessages(mFound, ' | ', 0);
  Assert.IsTrue(Pos('trägt [Category(''Atlas.IDE.Tracker'')], gehört aber zu Atlas.IDE.Debugger', mMessage) > 0,
    mMessage);
  mFound := nil;
end;

procedure TDUnitXCategoryRequiredTests.ReplaceFixSwapsTheCategory;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10'  [Category(''Atlas.IDE.Tracker'')]'#10);
  mFound := Findings(mSource);
  mFixed := FixedSource(mSource, mFound[0]);
  Assert.IsTrue(Pos('[Category(''Atlas.IDE.Debugger'')]', mFixed) > 0, mFixed);
  Assert.IsFalse(Pos('Atlas.IDE.Tracker', mFixed) > 0, mFixed);
  Assert.AreEqual(0, Integer(Length(Findings(mFixed))));
  mFound := nil;
end;

procedure TDUnitXCategoryRequiredTests.SeveralCategoriesAndCommaList;
begin
  // Mehrere Attribute: die richtige unter anderen zählt.
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10'  [Category(''Langsam'')]'#10'  [Category(''Atlas.IDE.Debugger'')]'#10)))));
  // Kommagetrennt in einer Klammer.
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10'  [Category(''Langsam, Atlas.IDE.Debugger'')]'#10)))));
  // Kategorie außerhalb der Tabelle stört nicht.
  Assert.AreEqual(1, Integer(Length(Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10'  [Category(''Langsam'')]'#10)))));
end;

procedure TDUnitXCategoryRequiredTests.UnitWithoutRowIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('Atlas.Common.Strings.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10)))));
end;

procedure TDUnitXCategoryRequiredTests.NoOptionIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('Atlas.IDE.Debugger.Watches.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10), ''))));
end;

procedure TDUnitXCategoryRequiredTests.CoreTestClassWithModuleCategory;
begin
  // Ein Test des Kerns trägt keine Modulkategorie.
  Assert.AreEqual(1, Integer(Length(Findings(TestUnit('Atlas.Common.Strings.Tests', 'DUnitX.TestFramework',
    '  [TestFixture]'#10'  [Category(''Atlas.IDE.Debugger'')]'#10)))));
end;

procedure TDUnitXCategoryRequiredTests.UsesClauseWhenNoTestsSuffix;
begin
  Assert.AreEqual(1, Integer(Length(Findings(TestUnit('WatchesCheck', 'DUnitX.TestFramework, Atlas.IDE.Debugger.Watches',
    '  [TestFixture]'#10)))));
end;

procedure TDUnitXCategoryRequiredTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cDUnitXCategoryRequiredRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TDUnitXCategoryRequiredTests);

end.
