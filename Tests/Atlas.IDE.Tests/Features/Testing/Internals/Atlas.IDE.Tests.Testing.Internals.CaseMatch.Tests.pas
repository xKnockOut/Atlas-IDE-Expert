/// <summary>Tests der Zuordnung von Ergebnissen eines Laufs zu den Tests im Quelltext.</summary>
/// <remarks>Die Berichte haben die Form des NUnit-Loggers von DUnitX: kein Unit-Name, Namensräume mit nur einem Kind
/// fehlen.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.CaseMatch.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults;

type
  /// <summary>Tests von TAtlasTestCaseMatch.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestCaseMatchTests = class
  private
    /// <summary>Ergebnis ohne Unit: AScope sind die Namensräume des Berichts.</summary>
    class function Bare(const AScope, AFixture, AMethod: string): TTestCaseResult; static;
    /// <summary>Ergebnis des Tests AUnit.AFixture.AMethod[.ACase]; ohne AUnit nur mit dem kurzen Namen.</summary>
    class function CaseOf(const AUnit, AFixture, AMethod, ACase: string): TTestCaseResult; static;
    /// <summary>Unit AName mit den Methoden AMethods in der Fixture AFixture.</summary>
    class function UnitOf(const AName, AFixture: string; const AMethods: TArray<string>): TDUnitXUnit; static;
    /// <summary>Volle Namen der Ergebnisse, mit Komma verbunden.</summary>
    class function NamesOf(const ACases: TArray<TTestCaseResult>): string; static;
  public
    /// <summary>Aus einem Bericht des Standard-Loggers werden volle Namen, auch bei [TestCase].</summary>
    [Test]
    procedure ReportOfTheStandardLoggerGetsUnits;
    /// <summary>Der Namensraum ist nicht die Unit: Die Ebene „Tests“ fehlt im Bericht.</summary>
    [Test]
    procedure NamespaceIsOnlyAHint;
    /// <summary>Gibt es den Test in zwei Units und passen beide zum Namensraum, bleibt die Unit leer.</summary>
    [Test]
    procedure AmbiguousTestStaysWithoutUnit;
    /// <summary>Der Namensraum entscheidet zwischen zwei Units mit gleicher Fixture.</summary>
    [Test]
    procedure NamespaceDecidesBetweenUnits;
    /// <summary>Eine geerbte Testmethode steht nicht in der Unit der Fixture: Die Fixture genügt.</summary>
    [Test]
    procedure InheritedMethodFollowsItsFixture;
    /// <summary>Ergebnisse mit Unit bleiben, wie sie sind.</summary>
    [Test]
    procedure KnownUnitIsKept;
    /// <summary>Zu lesen sind nur Units, die zu einem Namensraum ohne Unit passen.</summary>
    [Test]
    procedure FilesMatchTheNamespaces;
    /// <summary>Auch ein großer Umlaut am Anfang des Namens findet seine Unit.</summary>
    [Test]
    procedure FilesMatchNamespacesWithUmlauts;
    /// <summary>Gleiche Methode in einer anderen Fixture ist ein anderer Test.</summary>
    [Test]
    procedure SameTestComparesTheFixture;
    /// <summary>Ein Lauf ersetzt nur seine Tests, auch wenn der kurze Name gleich ist.</summary>
    [Test]
    procedure MergedKeepsTheOtherFixture;
    /// <summary>Lief die Methode ganz, fällt das Ergebnis eines umbenannten Falls weg.</summary>
    [Test]
    procedure MergedDropsOldCasesOfWholeMethods;
    /// <summary>Ohne Namen lief jede Methode ganz; Optionen wählen nach Kategorie, nicht nach Fall.</summary>
    [Test]
    procedure WithoutNamesEveryMethodIsWhole;
    /// <summary>Name der Fixture, der Methode oder aller Fälle: ganz; nur ein Fall: nicht.</summary>
    [Test]
    procedure NamesDecideWhatIsWhole;
    /// <summary>Es bleiben nur Ergebnisse, die es noch gibt.</summary>
    [Test]
    procedure AmongKeepsKnownTests;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.CaseMatch;

const
  /// <summary>Bericht des Standard-Loggers: Die Unit heißt Rechner.Tests, die Ebene „Tests“ hat nur eine Fixture und
  /// fehlt darum.</summary>
  cReport = '<?xml version="1.0" encoding="UTF-8" standalone="yes" ?><test-results name="P.exe" total="3">' +
    '<test-suite type="Assembly" name="P.exe" result="Failure"><results>' +
    '<test-suite type="Namespace" name="Rechner" result="Failure"><results>' +
    '<test-suite type="Fixture" name="TRechnerTests" result="Failure"><results>' +
    '<test-case name="Addiert" executed="True" result="Success" success="True" time="0.001"/>' +
    '<test-case name="Summe.Eins" executed="True" result="Success" success="True" time="0.001"/>' +
    '<test-case name="Summe(1,2)" executed="True" result="Failure" success="False" time="0.001"/>' +
    '</results></test-suite></results></test-suite></results></test-suite></test-results>';

class function TAtlasTestCaseMatchTests.Bare(const AScope, AFixture, AMethod: string): TTestCaseResult;
begin
  Result := CaseOf('', AFixture, AMethod, '');
  Result.UnitScope := AScope;
end;

class function TAtlasTestCaseMatchTests.CaseOf(const AUnit, AFixture, AMethod, ACase: string): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := AUnit;
  Result.Fixture := AFixture;
  Result.Method := AMethod;
  Result.CaseName := ACase;
  Result.FullName := AMethod;
  if AUnit <> '' then
  begin
    Result.FullName := AUnit + '.' + AFixture + '.' + AMethod;
  end;
  if ACase <> '' then
  begin
    Result.FullName := Result.FullName + '.' + ACase;
  end;
end;

class function TAtlasTestCaseMatchTests.UnitOf(const AName, AFixture: string;
  const AMethods: TArray<string>): TDUnitXUnit;
var
  mIndex: Integer;
begin
  Result := Default(TDUnitXUnit);
  Result.UnitName := AName;
  SetLength(Result.Fixtures, 1);
  Result.Fixtures[0].Name := AFixture;
  SetLength(Result.Fixtures[0].Tests, Length(AMethods));
  for mIndex := 0 to High(AMethods) do
  begin
    Result.Fixtures[0].Tests[mIndex].Method := AMethods[mIndex];
  end;
end;

class function TAtlasTestCaseMatchTests.NamesOf(const ACases: TArray<TTestCaseResult>): string;
var
  mCase: TTestCaseResult;
begin
  Result := '';
  for mCase in ACases do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mCase.FullName;
  end;
end;

procedure TAtlasTestCaseMatchTests.ReportOfTheStandardLoggerGetsUnits;
var
  mCases: TArray<TTestCaseResult>;
begin
  mCases := TTestResults.Parse(cReport).Cases;
  Assert.IsTrue(TAtlasTestCaseMatch.LackUnits(mCases), 'der Logger nennt keine Unit');
  mCases := TAtlasTestCaseMatch.WithUnits(mCases, TArray<TDUnitXUnit>.Create(
    UnitOf('Rechner.Tests', 'TRechnerTests', TArray<string>.Create('Addiert', 'Summe'))));
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Addiert,Rechner.Tests.TRechnerTests.Summe.Eins,' +
    'Rechner.Tests.TRechnerTests.Summe(1,2)', NamesOf(mCases));
  Assert.AreEqual('Rechner.Tests', mCases[2].UnitName);
  Assert.IsFalse(TAtlasTestCaseMatch.LackUnits(mCases));
end;

procedure TAtlasTestCaseMatchTests.NamespaceIsOnlyAHint;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := TArray<TDUnitXUnit>.Create(UnitOf('A.B.C.D', 'TFoo', TArray<string>.Create('Test')));
  Assert.AreEqual('A.B.C.D.TFoo.Test', NamesOf(TAtlasTestCaseMatch.WithUnits(
    TArray<TTestCaseResult>.Create(Bare('A.C', 'TFoo', 'Test')), mUnits)), 'Ebenen fehlen in der Mitte und am Ende');
  Assert.AreEqual('A.B.C.D.TFoo.Test', NamesOf(TAtlasTestCaseMatch.WithUnits(
    TArray<TTestCaseResult>.Create(Bare('', 'TFoo', 'Test')), mUnits)), 'ohne Namensraum');
  Assert.AreEqual('Test', NamesOf(TAtlasTestCaseMatch.WithUnits(
    TArray<TTestCaseResult>.Create(Bare('B.C', 'TFoo', 'Test')), mUnits)), 'die oberste Ebene fehlt nie');
  Assert.AreEqual('Test', NamesOf(TAtlasTestCaseMatch.WithUnits(
    TArray<TTestCaseResult>.Create(Bare('A.C.B', 'TFoo', 'Test')), mUnits)), 'andere Reihenfolge');
end;

procedure TAtlasTestCaseMatchTests.AmbiguousTestStaysWithoutUnit;
var
  mCases: TArray<TTestCaseResult>;
begin
  mCases := TAtlasTestCaseMatch.WithUnits(TArray<TTestCaseResult>.Create(Bare('A', 'TFoo', 'Test')),
    TArray<TDUnitXUnit>.Create(UnitOf('A.Eins', 'TFoo', TArray<string>.Create('Test')),
    UnitOf('A.Zwei', 'TFoo', TArray<string>.Create('Test'))));
  Assert.AreEqual('', mCases[0].UnitName);
  Assert.AreEqual('Test', mCases[0].FullName);
end;

procedure TAtlasTestCaseMatchTests.NamespaceDecidesBetweenUnits;
var
  mCases: TArray<TTestCaseResult>;
begin
  mCases := TAtlasTestCaseMatch.WithUnits(TArray<TTestCaseResult>.Create(Bare('B', 'TFoo', 'Test')),
    TArray<TDUnitXUnit>.Create(UnitOf('A.Tests', 'TFoo', TArray<string>.Create('Test')),
    UnitOf('B.Tests', 'TFoo', TArray<string>.Create('Test'))));
  Assert.AreEqual('B.Tests.TFoo.Test', mCases[0].FullName);
end;

procedure TAtlasTestCaseMatchTests.InheritedMethodFollowsItsFixture;
var
  mCases: TArray<TTestCaseResult>;
begin
  mCases := TAtlasTestCaseMatch.WithUnits(
    TArray<TTestCaseResult>.Create(Bare('A', 'TFoo', 'Geerbt'), Bare('A', 'TFremd', 'Geerbt')),
    TArray<TDUnitXUnit>.Create(UnitOf('A.Tests', 'TFoo', TArray<string>.Create('Test'))));
  Assert.AreEqual('A.Tests.TFoo.Geerbt,Geerbt', NamesOf(mCases), 'unbekannte Fixture bleibt ohne Unit');
end;

procedure TAtlasTestCaseMatchTests.KnownUnitIsKept;
begin
  Assert.AreEqual('A.Tests.TFoo.Test', NamesOf(TAtlasTestCaseMatch.WithUnits(
    TArray<TTestCaseResult>.Create(CaseOf('A.Tests', 'TFoo', 'Test', '')),
    TArray<TDUnitXUnit>.Create(UnitOf('B.Tests', 'TFoo', TArray<string>.Create('Test'))))));
end;

procedure TAtlasTestCaseMatchTests.FilesMatchTheNamespaces;
const
  cUnit = 'C:\P\A.Rechner.Tests.pas';
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create(cUnit, 'C:\P\B.Tests.pas', 'C:\P\A.Rechner.Tests.dfm', cUnit);
  Assert.AreEqual(cUnit, string.Join(',', TAtlasTestCaseMatch.UnitFiles(
    TArray<TTestCaseResult>.Create(Bare('A.Tests', 'TFoo', 'Test')), mFiles)));
  Assert.AreEqual(2, Integer(Length(TAtlasTestCaseMatch.UnitFiles(
    TArray<TTestCaseResult>.Create(Bare('', 'TFoo', 'Test')), mFiles))), 'ohne Namensraum kommt jede Unit infrage');
  Assert.AreEqual(0, Integer(Length(TAtlasTestCaseMatch.UnitFiles(
    TArray<TTestCaseResult>.Create(CaseOf('A.Tests', 'TFoo', 'Test', '')), mFiles))), 'Unit bekannt');
end;

procedure TAtlasTestCaseMatchTests.FilesMatchNamespacesWithUmlauts;
const
  cUnit = 'C:\P\Übersicht.Tests.pas';
begin
  Assert.AreEqual(cUnit, string.Join(',', TAtlasTestCaseMatch.UnitFiles(
    TArray<TTestCaseResult>.Create(Bare('Übersicht', 'TFoo', 'Test')), TArray<string>.Create(cUnit))));
end;

procedure TAtlasTestCaseMatchTests.SameTestComparesTheFixture;
begin
  Assert.IsTrue(TAtlasTestCaseMatch.SameTest(CaseOf('A', 'TFoo', 'Test', ''), CaseOf('a', 'tfoo', 'test', '')));
  Assert.IsTrue(TAtlasTestCaseMatch.SameTest(CaseOf('A', 'TFoo', 'Test', ''), CaseOf('', 'TFoo', 'Test', '')),
    'eine Seite ohne Unit');
  Assert.IsFalse(TAtlasTestCaseMatch.SameTest(CaseOf('', 'TFoo', 'Test', ''), CaseOf('', 'TBar', 'Test', '')));
  Assert.IsFalse(TAtlasTestCaseMatch.SameTest(CaseOf('A', 'TFoo', 'Test', ''), CaseOf('B', 'TFoo', 'Test', '')));
  Assert.IsFalse(TAtlasTestCaseMatch.SameTest(CaseOf('A', 'TFoo', 'Test', 'X'), CaseOf('A', 'TFoo', 'Test', '')));
end;

procedure TAtlasTestCaseMatchTests.MergedKeepsTheOtherFixture;
var
  mCases: TArray<TTestCaseResult>;
begin
  mCases := TAtlasTestCaseMatch.Merged(
    TArray<TTestCaseResult>.Create(CaseOf('', 'TKasseTests', 'Summe', ''), CaseOf('', 'TRechnungTests', 'Summe', '')),
    TArray<TTestCaseResult>.Create(CaseOf('', 'TRechnungTests', 'Summe', '')), nil);
  Assert.AreEqual(2, Integer(Length(mCases)));
  Assert.AreEqual('TKasseTests', mCases[0].Fixture, 'nicht dabei: bleibt');
  Assert.AreEqual('TRechnungTests', mCases[1].Fixture);
end;

procedure TAtlasTestCaseMatchTests.MergedDropsOldCasesOfWholeMethods;
var
  mOld, mNew: TArray<TTestCaseResult>;
begin
  mOld := TArray<TTestCaseResult>.Create(CaseOf('U', 'TFoo', 'Summe', 'Eins'), CaseOf('U', 'TFoo', 'Summe', 'Zwei'),
    CaseOf('U', 'TFoo', 'Andere', 'Zwei'));
  mNew := TArray<TTestCaseResult>.Create(CaseOf('U', 'TFoo', 'Summe', 'Eins'), CaseOf('U', 'TFoo', 'Summe', 'Drei'));
  Assert.AreEqual('U.TFoo.Andere.Zwei,U.TFoo.Summe.Eins,U.TFoo.Summe.Drei',
    NamesOf(TAtlasTestCaseMatch.Merged(mOld, mNew, TArray<string>.Create('u.tfoo.summe'))));
  Assert.AreEqual('U.TFoo.Summe.Zwei,U.TFoo.Andere.Zwei,U.TFoo.Summe.Eins,U.TFoo.Summe.Drei',
    NamesOf(TAtlasTestCaseMatch.Merged(mOld, mNew, nil)), 'nur einzelne Fälle liefen');
end;

procedure TAtlasTestCaseMatchTests.WithoutNamesEveryMethodIsWhole;
var
  mCases: TArray<TTestCaseResult>;
begin
  mCases := TArray<TTestCaseResult>.Create(CaseOf('U', 'TFoo', 'Summe', 'Eins'), CaseOf('U', 'TFoo', 'Summe', 'Zwei'),
    CaseOf('', 'TBar', 'Test', ''));
  Assert.AreEqual('U.TFoo.Summe,TBar.Test', string.Join(',', TAtlasTestCaseMatch.WholeMethods(mCases, nil, nil)));
  Assert.AreEqual('U.TFoo.Summe,TBar.Test', string.Join(',', TAtlasTestCaseMatch.WholeMethods(mCases,
    TArray<string>.Create('--include:Schnell'), nil)));
end;

procedure TAtlasTestCaseMatchTests.NamesDecideWhatIsWhole;
var
  mCases: TArray<TTestCaseResult>;
  mUnits: TArray<TDUnitXUnit>;

  function Whole(const ANames: TArray<string>): string;
  begin
    Result := string.Join(',', TAtlasTestCaseMatch.WholeMethods(mCases, ANames, mUnits));
  end;

begin
  mCases := TArray<TTestCaseResult>.Create(CaseOf('U', 'TFoo', 'Summe', 'Eins'), CaseOf('U', 'TFoo', 'Test', ''));
  mUnits := TArray<TDUnitXUnit>.Create(UnitOf('U', 'TFoo', TArray<string>.Create('Summe', 'Test')));
  mUnits[0].Fixtures[0].Tests[0].Cases := TArray<string>.Create('Eins', '(1,2)');
  Assert.AreEqual('U.TFoo.Summe,U.TFoo.Test', Whole(TArray<string>.Create('u.tfoo')), 'ganze Fixture');
  Assert.AreEqual('U.TFoo.Test', Whole(TArray<string>.Create('U.TFoo.Summe.Eins', 'U.TFoo.Test')), 'ein Fall fehlt');
  Assert.AreEqual('U.TFoo.Summe', Whole(TArray<string>.Create('U.TFoo.Summe.Eins', 'U.TFoo.Summe(1,2)')),
    'alle Fälle');
  Assert.AreEqual('', Whole(TArray<string>.Create('U.TFo', 'U.TFoo.Summe.Eins')), 'Anfang eines anderen Namens');
  Assert.AreEqual('U.TFoo.Summe,U.TFoo.Test', Whole(TArray<string>.Create('U')), 'ganze Unit');
  mUnits := nil;
  Assert.AreEqual('', Whole(TArray<string>.Create('U.TFoo.Summe.Eins')), 'Quelltext unbekannt');
end;

procedure TAtlasTestCaseMatchTests.AmongKeepsKnownTests;
begin
  Assert.AreEqual('U.TFoo.Eins', NamesOf(TAtlasTestCaseMatch.Among(
    TArray<TTestCaseResult>.Create(CaseOf('U', 'TFoo', 'Eins', ''), CaseOf('U', 'TFoo', 'Zwei', '')),
    TArray<TTestCaseResult>.Create(CaseOf('U', 'TFoo', 'Eins', ''), CaseOf('V', 'TFoo', 'Zwei', '')))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestCaseMatchTests);

end.
