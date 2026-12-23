unit Atlas.Common.Testing.Coverage.Tests;

// Tests der Testabdeckung aus coverage-lines.json (#4054): Zeilendaten und Untergrenzen lesen, Bereiche mit Abstand
// zur Untergrenze, Units eines Bereichs, Suche nach Name oder Datei, Spannen und fehlende Zeilen je Routine.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestCoverageTests = class
  public
    /// <summary>Units mit Bereich, Datei und Zeilen; Prozent und fehlende Zeilen daraus.</summary>
    [Test]
    procedure ParsesUnitsAndMissingLines;
    /// <summary>Unbekanntes Format und kaputtes JSON: ETestCoverageError statt stiller Leere.</summary>
    [Test]
    procedure RejectsUnknownFormat;
    /// <summary>Bereiche summiert, mit Untergrenze und Abstand; schwächster Abstand zuerst, ohne Untergrenze zuletzt.
    /// </summary>
    [Test]
    procedure AreasCompareWithBaseline;
    /// <summary>Units eines Bereichs, schwächste zuerst; Suche nach Name oder Datei ohne Groß-/Kleinschreibung.
    /// </summary>
    [Test]
    procedure FindsUnitsAndAreaMembers;
    /// <summary>Aufeinanderfolgende Zeilen werden zu Spannen.</summary>
    [Test]
    procedure JoinsLinesToSpans;
    /// <summary>Fehlende Zeilen je Routine: innerste Routine gewinnt, Zeilen außerhalb in eigener Gruppe, Routinen
    /// ohne Lücke fehlen, interface-Deklarationen und Routinen aus $I-Dateien zählen nicht.</summary>
    [Test]
    procedure GroupsMissingLinesByRoutine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Testing.Coverage;

const
  cLines =
    '{"format":1,"units":[' +
    '{"unit":"Atlas.Text.Foo","area":"Atlas.Text","file":"Packages/Atlas.Text/Source/Atlas.Text.Foo.pas",' +
    '"lines":[3,4,5,7,9],"executed":[3,9]},' +
    '{"unit":"Atlas.Text.Bar","area":"Atlas.Text","file":"Packages/Atlas.Text/Source/Atlas.Text.Bar.pas",' +
    '"lines":[1,2],"executed":[1,2]},' +
    '{"unit":"Mcp.Tools","area":"Application (Server)","file":"Application/Source/Mcp.Tools.pas",' +
    '"lines":[1,2,3,4],"executed":[1,2,3]},' +
    '{"unit":"Neu","area":"Neu","file":"Packages/Neu/Neu.pas","lines":[1],"executed":[1]}]}';
  cBaseline = '{"tolerance": 0.3, "total": 60.0, "areas": {"Atlas.Text": 50.0, "Application (Server)": 80.0}}';

procedure TTestCoverageTests.ParsesUnitsAndMissingLines;
var
  mUnits: TArray<TTestCoverageUnit>;
begin
  mUnits := TTestCoverage.ParseUnits(cLines);
  Assert.AreEqual(4, Integer(Length(mUnits)));
  Assert.AreEqual('Atlas.Text.Foo', mUnits[0].UnitName);
  Assert.AreEqual('Atlas.Text', mUnits[0].Area);
  Assert.AreEqual('Packages/Atlas.Text/Source/Atlas.Text.Foo.pas', mUnits[0].FileName);
  Assert.AreEqual(40.0, mUnits[0].Percent, 0.001);
  Assert.AreEqual('4-5, 7', TTestCoverage.Spans(mUnits[0].Missing));
  Assert.AreEqual(0, Integer(Length(mUnits[1].Missing)));
end;

procedure TTestCoverageTests.RejectsUnknownFormat;
begin
  Assert.WillRaise(
    procedure
    begin
      TTestCoverage.ParseUnits('{"format":2,"units":[]}');
    end, ETestCoverageError);
  Assert.WillRaise(
    procedure
    begin
      TTestCoverage.ParseUnits('{"format":');
    end, ETestCoverageError);
end;

procedure TTestCoverageTests.AreasCompareWithBaseline;
var
  mBaseline: TTestCoverageBaseline;
  mAreas: TArray<TTestCoverageArea>;
begin
  mBaseline := TTestCoverage.ParseBaseline(cBaseline);
  Assert.AreEqual(60.0, mBaseline.Total, 0.001);
  Assert.AreEqual(0.3, mBaseline.Tolerance, 0.001);
  mAreas := TTestCoverage.Areas(TTestCoverage.ParseUnits(cLines), mBaseline);
  Assert.AreEqual(3, Integer(Length(mAreas)));
  // Application 75 % bei 80 % (-5), Atlas.Text 4 von 7 = 57,1 % bei 50 % (+7,1), Neu ohne Untergrenze.
  Assert.AreEqual('Application (Server)', mAreas[0].Name);
  Assert.AreEqual(-5.0, mAreas[0].Gap, 0.001);
  Assert.AreEqual('Atlas.Text', mAreas[1].Name);
  Assert.AreEqual(2, mAreas[1].Units);
  Assert.AreEqual(7, mAreas[1].Lines);
  Assert.AreEqual(4, mAreas[1].Executed);
  Assert.IsTrue(mAreas[1].HasFloor);
  Assert.AreEqual('Neu', mAreas[2].Name);
  Assert.IsFalse(mAreas[2].HasFloor);
end;

procedure TTestCoverageTests.FindsUnitsAndAreaMembers;
var
  mUnits, mMembers: TArray<TTestCoverageUnit>;
  mUnit: TTestCoverageUnit;
begin
  mUnits := TTestCoverage.ParseUnits(cLines);
  mMembers := TTestCoverage.UnitsOfArea(mUnits, 'atlas.text');
  Assert.AreEqual(2, Integer(Length(mMembers)));
  Assert.AreEqual('Atlas.Text.Foo', mMembers[0].UnitName);
  Assert.AreEqual('Atlas.Text.Bar', mMembers[1].UnitName);
  Assert.IsTrue(TTestCoverage.FindUnit(mUnits, 'mcp.tools', mUnit));
  Assert.AreEqual('Mcp.Tools', mUnit.UnitName);
  Assert.IsTrue(TTestCoverage.FindUnit(mUnits, 'C:\Repo\Packages\Atlas.Text\Source\Atlas.Text.Bar.pas', mUnit));
  Assert.AreEqual('Atlas.Text.Bar', mUnit.UnitName);
  Assert.IsFalse(TTestCoverage.FindUnit(mUnits, 'Gibtesnicht', mUnit));
  Assert.AreEqual(1, Integer(Length(TTestCoverage.UnitsOfArea(mUnits, 'NEU'))));
  Assert.AreEqual(0, Integer(Length(TTestCoverage.UnitsOfArea(mUnits, 'Fehlt'))));
end;

procedure TTestCoverageTests.JoinsLinesToSpans;
begin
  Assert.AreEqual('120-122, 128, 140', TTestCoverage.Spans([120, 121, 122, 128, 140]));
  Assert.AreEqual('', TTestCoverage.Spans(nil));
  Assert.AreEqual('7', TTestCoverage.Spans([7]));
end;

/// <summary>Symbol einer Routine mit Zeilen ab 0 wie im Index.</summary>
function Routine(const AName, AContainer: string; AStart, AEnd: Integer): TIndexSymbol;
begin
  Result := Default(TIndexSymbol);
  Result.Name := AName;
  Result.Container := AContainer;
  Result.Kind := TIndexSymbolKind.Routine;
  if AContainer <> '' then
  begin
    Result.Kind := TIndexSymbolKind.Method;
  end;
  Result.Range.StartPos.Line := AStart - 1;
  Result.Range.EndPos.Line := AEnd - 1;
end;

procedure TTestCoverageTests.GroupsMissingLinesByRoutine;
var
  mUnit: TTestCoverageUnit;
  mSymbols: TArray<TIndexSymbol>;
  mRoutines: TArray<TTestCoverageRoutine>;
begin
  mUnit := Default(TTestCoverageUnit);
  mUnit.Lines := [7, 8, 10, 11, 12, 14, 15, 16, 18];
  mUnit.Executed := [10, 11, 12, 14, 15, 16];
  // Eins 5-12 mit verschachtelter Innen 6-9, TFoo.Zwei 13-16; Deklaration im interface und Routine aus einer
  // $I-Datei zählen nicht.
  mSymbols := [Routine('Eins', '', 5, 12), Routine('Innen', '', 6, 9), Routine('Zwei', 'TFoo', 13, 16),
    Routine('Eins', '', 3, 3), Routine('Fremd', '', 1, 20)];
  mSymbols[3].InInterface := True;
  mSymbols[4].FileName := 'Fremd.inc';
  mRoutines := TTestCoverage.Routines(mUnit, mSymbols);
  Assert.AreEqual(2, Integer(Length(mRoutines)));
  Assert.AreEqual('Innen', mRoutines[0].Name);
  Assert.AreEqual(6, mRoutines[0].StartLine);
  Assert.AreEqual(9, mRoutines[0].EndLine);
  Assert.AreEqual('7-8', TTestCoverage.Spans(mRoutines[0].Missing));
  Assert.AreEqual(2, mRoutines[0].Lines);
  Assert.AreEqual(0, mRoutines[0].Executed);
  Assert.AreEqual('', mRoutines[1].Name, 'Zeile 18 liegt außerhalb jeder Routine');
  Assert.AreEqual('18', TTestCoverage.Spans(mRoutines[1].Missing));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestCoverageTests);

end.
