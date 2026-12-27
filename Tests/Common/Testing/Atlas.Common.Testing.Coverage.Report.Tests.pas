unit Atlas.Common.Testing.Coverage.Report.Tests;

// Tests der Antwort von get_test_coverage und --coverage (#4054) auf einem kleinen Bericht im Temp-Ordner: Bereiche
// mit Untergrenze, Units eines Bereichs, fehlende Zeilen je Routine, Hinweis ohne Bericht und Fehler bei unbekannten
// Namen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestCoverageReportTests = class
  private
    FRoot: string;
    function Ask(const AArea, AUnit: string; AJson: Boolean): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Bereich und Unit: je Bereich gemessen, Untergrenze und Abstand, schwächster zuerst.</summary>
    [Test]
    procedure ListsAreasWithFloors;
    /// <summary>Die Toleranz der Prüfung (Check-Coverage.py) steht dabei: Ein Abstand von -0,2 fällt sonst als Fehler
    /// auf, obwohl die CI ihn hinnimmt. Ohne Untergrenzen keine Toleranz.</summary>
    [Test]
    procedure NamesTheTolerance;
    /// <summary>Mit Bereich: seine Units, schwächste zuerst, als Markdown und JSON.</summary>
    [Test]
    procedure ListsUnitsOfArea;
    /// <summary>Mit Unit: fehlende Zeilen je Routine aus der Quelldatei, als Markdown und JSON.</summary>
    [Test]
    procedure ListsMissingLinesPerRoutine;
    /// <summary>Symbole über den Rückruf (Index des Servers) statt aus der Datei.</summary>
    [Test]
    procedure UsesSymbolCallback;
    /// <summary>Ohne coverage-lines.json: Hinweis auf Measure-Coverage.sh, kein Fehler.</summary>
    [Test]
    procedure ExplainsMissingReport;
    /// <summary>Unbekannter Bereich und unbekannte Unit: ETestCoverageError.</summary>
    [Test]
    procedure RejectsUnknownNames;
    /// <summary>Prozent mit Punkt und einer Nachkommastelle, auch negativ.</summary>
    [Test]
    procedure FormatsPercent;
  end;

implementation

uses
  Atlas.Tests.TempFolder,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Testing.Coverage,
  Atlas.Common.Testing.Coverage.Report;

const
  cLines =
    '{"format":1,"units":[' +
    '{"unit":"Atlas.Text.Foo","area":"Atlas.Text","file":"Packages/Atlas.Text/Source/Atlas.Text.Foo.pas",' +
    '"lines":[6,7,8,11,12,13],"executed":[6,11]},' +
    '{"unit":"Atlas.Text.Bar","area":"Atlas.Text","file":"Packages/Atlas.Text/Source/Atlas.Text.Bar.pas",' +
    '"lines":[1,2],"executed":[1,2]},' +
    '{"unit":"Mcp.Tools","area":"Application (Server)","file":"Application/Source/Mcp.Tools.pas",' +
    '"lines":[1,2,3,4],"executed":[1,2,3]}]}';
  cBaseline = '{"tolerance": 0.3, "total": 60.0, "areas": {"Atlas.Text": 50.0, "Application (Server)": 80.0}}';
  cSource =
    'unit Atlas.Text.Foo;'#10 +       // 1
    'interface'#10 +                  // 2
    'implementation'#10 +             // 3
    'procedure Eins;'#10 +            // 4
    'begin'#10 +                      // 5
    '  A;'#10 +                       // 6
    '  B;'#10 +                       // 7
    '  C;'#10 +                       // 8
    'end;'#10 +                       // 9
    'procedure Zwei;'#10 +            // 10
    'begin'#10 +                      // 11
    '  D;'#10 +                       // 12
    'end;'#10 +                       // 13
    'end.'#10;                        // 14

procedure TTestCoverageReportTests.Setup;
var
  mFolder: string;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasTestCoverage' + IntToStr(Random(1000000)));
  mFolder := TPath.Combine(FRoot, TTestCoverageReport.cDefaultFolder);
  TDirectory.CreateDirectory(mFolder);
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Packages' + PathDelim + 'Atlas.Text' + PathDelim + 'Source'));
  TFile.WriteAllText(TPath.Combine(mFolder, TTestCoverage.cLinesFile), cLines);
  TFile.WriteAllText(TPath.Combine(FRoot, TTestCoverageReport.cBaselineFile), cBaseline);
  TFile.WriteAllText(TPath.Combine(FRoot, 'Packages' + PathDelim + 'Atlas.Text' + PathDelim + 'Source' + PathDelim +
    'Atlas.Text.Foo.pas'), cSource);
end;

procedure TTestCoverageReportTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
end;

function TTestCoverageReportTests.Ask(const AArea, AUnit: string; AJson: Boolean): string;
var
  mQuery: TTestCoverageQuery;
  mHasReport: Boolean;
begin
  mQuery := Default(TTestCoverageQuery);
  mQuery.Root := FRoot;
  mQuery.Area := AArea;
  mQuery.UnitName := AUnit;
  mQuery.Json := AJson;
  Result := TTestCoverageReport.Answer(mQuery, mHasReport);
  Assert.IsTrue(mHasReport, Result);
end;

procedure TTestCoverageReportTests.ListsAreasWithFloors;
var
  mText: string;
  mJson: TJSONObject;
begin
  mText := Ask('', '', False);
  Assert.Contains(mText, '| Application (Server) | 75.0 % | 80.0 % | -5.0 | 1 |');
  Assert.Contains(mText, '| Atlas.Text | 50.0 % | 50.0 % | 0.0 | 2 |');
  Assert.IsTrue(Pos('Application (Server)', mText) < Pos('| Atlas.Text', mText), 'kleinster Abstand zuerst');
  mJson := TJSONObject.ParseJSONValue(Ask('', '', True)) as TJSONObject;
  try
    Assert.AreEqual(1, mJson.GetValue<Integer>('format'));
    Assert.IsTrue(mJson.GetValue<Boolean>('report'));
    Assert.AreEqual(60.0, mJson.GetValue<TJSONObject>('total').GetValue<Double>('floor'), 0.001);
    Assert.AreEqual(2, Integer(mJson.GetValue<TJSONArray>('areas').Count));
    Assert.AreEqual(-5.0, mJson.GetValue<TJSONArray>('areas').Items[0].GetValue<Double>('gap'), 0.001);
  finally
    mJson.Free;
  end;
end;

procedure TTestCoverageReportTests.NamesTheTolerance;
const
  cTolerance = 'Toleranz: 0.3';
var
  mJson: TJSONObject;
begin
  Assert.Contains(Ask('', '', False), cTolerance);
  Assert.Contains(Ask('Atlas.Text', '', False), cTolerance);
  mJson := TJSONObject.ParseJSONValue(Ask('', '', True)) as TJSONObject;
  try
    Assert.AreEqual(0.3, mJson.GetValue<Double>('tolerance'), 0.001);
  finally
    mJson.Free;
  end;
  mJson := TJSONObject.ParseJSONValue(Ask('Atlas.Text', '', True)) as TJSONObject;
  try
    Assert.AreEqual(0.3, mJson.GetValue<Double>('tolerance'), 0.001);
  finally
    mJson.Free;
  end;
  TFile.Delete(TPath.Combine(FRoot, TTestCoverageReport.cBaselineFile));
  Assert.DoesNotContain(Ask('', '', False), 'Toleranz');
  Assert.DoesNotContain(Ask('', '', True), 'tolerance');
end;

procedure TTestCoverageReportTests.ListsUnitsOfArea;
var
  mText: string;
  mJson: TJSONObject;
begin
  mText := Ask('atlas.text', '', False);
  Assert.Contains(mText, '| Atlas.Text.Foo | 33.3 % | 2 | 6 | 4 |');
  Assert.IsTrue(Pos('Atlas.Text.Foo', mText) < Pos('Atlas.Text.Bar', mText), 'schwächste Unit zuerst');
  Assert.DoesNotContain(mText, 'Mcp.Tools');
  mJson := TJSONObject.ParseJSONValue(Ask('Atlas.Text', '', True)) as TJSONObject;
  try
    Assert.AreEqual('Atlas.Text', mJson.GetValue<string>('area'));
    Assert.AreEqual('Atlas.Text.Foo', mJson.GetValue<TJSONArray>('units').Items[0].GetValue<string>('unit'));
    Assert.AreEqual(4, mJson.GetValue<TJSONArray>('units').Items[0].GetValue<Integer>('missing'));
  finally
    mJson.Free;
  end;
end;

procedure TTestCoverageReportTests.ListsMissingLinesPerRoutine;
var
  mText: string;
  mJson: TJSONObject;
  mRoutines: TJSONArray;
begin
  mText := Ask('', 'Atlas.Text.Foo', False);
  Assert.Contains(mText, '33.3 %');
  Assert.Contains(mText, '7-8, 12-13');
  Assert.Contains(mText, '| `Eins` (4-9) | 33.3 % | 3 | 7-8 |');
  Assert.Contains(mText, '| `Zwei` (10-13) | 33.3 % | 3 | 12-13 |');
  mJson := TJSONObject.ParseJSONValue(Ask('', 'Atlas.Text.Foo', True)) as TJSONObject;
  try
    Assert.AreEqual('7-8, 12-13', mJson.GetValue<string>('spans'));
    mRoutines := mJson.GetValue<TJSONArray>('routines');
    Assert.AreEqual(2, Integer(mRoutines.Count));
    Assert.AreEqual('Eins', mRoutines.Items[0].GetValue<string>('name'));
    Assert.AreEqual(4, mRoutines.Items[0].GetValue<Integer>('startLine'));
    Assert.AreEqual(2, Integer(mRoutines.Items[0].GetValue<TJSONArray>('missing').Count));
  finally
    mJson.Free;
  end;
  Assert.DoesNotContain(Ask('', 'Atlas.Text.Bar', False), '|---', 'keine Routinen ohne Lücke');
end;

procedure TTestCoverageReportTests.UsesSymbolCallback;
var
  mQuery: TTestCoverageQuery;
  mHasReport: Boolean;
  mAsked: string;
  mText: string;
begin
  mQuery := Default(TTestCoverageQuery);
  mQuery.Root := FRoot;
  mQuery.UnitName := 'Mcp.Tools';
  mQuery.Symbols :=
    function(const AFileName: string): TArray<TIndexSymbol>
    var
      mSymbol: TIndexSymbol;
    begin
      mAsked := AFileName;
      mSymbol := Default(TIndexSymbol);
      mSymbol.Name := 'Vier';
      mSymbol.Kind := TIndexSymbolKind.Routine;
      mSymbol.Range.StartPos.Line := 3;
      mSymbol.Range.EndPos.Line := 3;
      Result := [mSymbol];
    end;
  mText := TTestCoverageReport.Answer(mQuery, mHasReport);
  Assert.AreEqual(TPath.Combine(FRoot, 'Application' + PathDelim + 'Source' + PathDelim + 'Mcp.Tools.pas'), mAsked);
  Assert.Contains(mText, '| `Vier` (4-4) | 0.0 % | 1 | 4 |');
end;

procedure TTestCoverageReportTests.ExplainsMissingReport;
var
  mQuery: TTestCoverageQuery;
  mHasReport: Boolean;
  mJson: TJSONObject;
begin
  mQuery := Default(TTestCoverageQuery);
  mQuery.Root := FRoot;
  mQuery.Folder := TPath.Combine(FRoot, 'Leer');
  Assert.Contains(TTestCoverageReport.Answer(mQuery, mHasReport), 'Measure-Coverage.sh');
  Assert.IsFalse(mHasReport);
  mQuery.Json := True;
  mJson := TJSONObject.ParseJSONValue(TTestCoverageReport.Answer(mQuery, mHasReport)) as TJSONObject;
  try
    Assert.IsFalse(mJson.GetValue<Boolean>('report'));
    Assert.Contains(mJson.GetValue<string>('hint'), 'Measure-Coverage.sh');
  finally
    mJson.Free;
  end;
end;

procedure TTestCoverageReportTests.RejectsUnknownNames;
begin
  Assert.WillRaise(
    procedure
    begin
      Ask('Gibtesnicht', '', False);
    end, ETestCoverageError);
  Assert.WillRaise(
    procedure
    begin
      Ask('', 'Gibtesnicht', False);
    end, ETestCoverageError);
end;

procedure TTestCoverageReportTests.FormatsPercent;
begin
  Assert.AreEqual('96.5', TTestCoverageReport.PercentText(96.45001));
  Assert.AreEqual('0.0', TTestCoverageReport.PercentText(0));
  Assert.AreEqual('-5.0', TTestCoverageReport.PercentText(-5));
  Assert.AreEqual('100.0', TTestCoverageReport.PercentText(100));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestCoverageReportTests);

end.
