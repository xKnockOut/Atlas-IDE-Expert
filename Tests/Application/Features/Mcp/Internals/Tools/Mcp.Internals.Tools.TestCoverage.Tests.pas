unit Mcp.Internals.Tools.TestCoverage.Tests;

// Tests des Werkzeugs get_test_coverage (#4054) auf einem kleinen Bericht im Temp-Ordner: Ordner relativ zum
// Arbeitsordner, Hinweis ohne Bericht, Routinen aus dem Index des Servers und Fehler bei unbekannten Namen. Dazu
// measure_test_coverage (#4052) mit einem nachgestellten Host: Argumente, Vorgaben und Fehler.

interface

uses
  DUnitX.TestFramework,
  Mcp.Contract.CoverageMeasure;

type
  [TestFixture]
  TMcpTestCoverageToolTests = class
  private
    FRoot: string;
    function Invoke(const AArguments: string; out AText: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Bericht im Standardordner: Hinweis auf Measure-Coverage.sh, kein Fehler.</summary>
    [Test]
    procedure ExplainsMissingReport;
    /// <summary>folder relativ zum Arbeitsordner; Bereiche als JSON mit Untergrenze.</summary>
    [Test]
    procedure ReadsReportFromFolder;
    /// <summary>unit: Routinen aus dem Index des Servers.</summary>
    [Test]
    procedure GroupsByRoutinesFromIndex;
    /// <summary>Unbekannte Unit, unbekannter Bereich und unbekanntes Format: Fehler des Werkzeugs.</summary>
    [Test]
    procedure RejectsUnknownNames;
  end;

  [TestFixture]
  TMcpMeasureCoverageToolTests = class
  private
    FQueries: TArray<TMcpCoverageMeasureQuery>;
    FFailed: Boolean;
    function Invoke(const AArguments: string; out AText: string): Boolean;
  public
    /// <summary>Leert die gesammelten Anfragen: Alle Tests der Klasse teilen sich eine Instanz.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>area, timeoutMinutes, status und format kommen beim Host an; ohne timeoutMinutes 60 Minuten;
    /// tests als Liste.</summary>
    [Test]
    procedure PassesQueryToHost;
    /// <summary>timeoutMinutes außerhalb von 1 bis 240, area und tests zugleich, Fehler des Hosts: Fehler des
    /// Werkzeugs.</summary>
    [Test]
    procedure RejectsBadArguments;
  end;

implementation

uses
  Atlas.Tests.TempFolder,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.TestCoverage;

type
  /// <summary>Host von measure_test_coverage, der die Anfragen sammelt.</summary>
  TFakeCoverageMeasure = class(TInterfacedObject, IMcpCoverageMeasure)
  private
    FTests: TMcpMeasureCoverageToolTests;
  public
    constructor Create(ATests: TMcpMeasureCoverageToolTests);
    function Run(const AQuery: TMcpCoverageMeasureQuery; out AFailed: Boolean): string;
  end;

const
  cLines =
    '{"format":1,"units":[{"unit":"Kunden","area":"Application (Server)","file":"Src/Kunden.pas",' +
    '"lines":[5,6,9],"executed":[5]}]}';
  cBaseline = '{"tolerance": 0.3, "total": 30.0, "areas": {"Application (Server)": 30.0}}';
  cSource =
    'unit Kunden;'#10 +           // 1
    'interface'#10 +              // 2
    'implementation'#10 +         // 3
    'procedure Laden;'#10 +       // 4
    'begin'#10 +                  // 5
    '  A;'#10 +                   // 6
    'end;'#10 +                   // 7
    'initialization'#10 +         // 8
    '  Laden;'#10 +               // 9
    'end.'#10;                    // 10

procedure TMcpTestCoverageToolTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasMcpTestCoverage' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Bericht'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux'));
  TFile.WriteAllText(TPath.Combine(FRoot, 'Bericht' + PathDelim + 'coverage-lines.json'), cLines);
  TFile.WriteAllText(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux' + PathDelim + 'CoverageBaseline.json'),
    cBaseline);
end;

procedure TMcpTestCoverageToolTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
end;

function TMcpTestCoverageToolTests.Invoke(const AArguments: string; out AText: string): Boolean;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mArguments: TJSONObject;
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  // Die Datei gibt es nicht: Die Routinen können nur aus dem Index kommen.
  mIndex.AddUnit(TIndexExtractor.ExtractText(cSource, TPath.Combine(FRoot, 'Src' + PathDelim + 'Kunden.pas'), nil));
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    mContext.Root := FRoot;
    mContext.Index := mIndex;
    RegisterTestCoverageTool(mContext);
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
    try
      Result := mServer.InvokeTool('get_test_coverage', mArguments, AText);
    finally
      mArguments.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TMcpTestCoverageToolTests.ExplainsMissingReport;
var
  mText: string;
begin
  Assert.IsTrue(Invoke('{}', mText), mText);
  Assert.Contains(mText, 'Measure-Coverage.sh');
  Assert.Contains(mText, 'Linux64');
end;

procedure TMcpTestCoverageToolTests.ReadsReportFromFolder;
var
  mText: string;
  mJson: TJSONObject;
begin
  Assert.IsTrue(Invoke('{"folder": "Bericht", "format": "json"}', mText), mText);
  mJson := TJSONObject.ParseJSONValue(mText) as TJSONObject;
  try
    Assert.IsTrue(mJson.GetValue<Boolean>('report'));
    Assert.AreEqual('Application (Server)', mJson.GetValue<TJSONArray>('areas').Items[0].GetValue<string>('area'));
    Assert.AreEqual(3.3, mJson.GetValue<TJSONArray>('areas').Items[0].GetValue<Double>('gap'), 0.001);
  finally
    mJson.Free;
  end;
  Assert.IsTrue(Invoke('{"folder": "Bericht", "area": "Application (Server)"}', mText), mText);
  Assert.Contains(mText, '| Kunden | 33.3 % | 1 | 3 | 2 |');
end;

procedure TMcpTestCoverageToolTests.GroupsByRoutinesFromIndex;
var
  mText: string;
begin
  Assert.IsTrue(Invoke('{"folder": "Bericht", "unit": "kunden"}', mText), mText);
  Assert.Contains(mText, '| `Laden` (4-7) | 50.0 % | 2 | 6 |');
  Assert.Contains(mText, '| 0.0 % | 1 | 9 |');
end;

procedure TMcpTestCoverageToolTests.RejectsUnknownNames;
var
  mText: string;
begin
  Assert.IsFalse(Invoke('{"folder": "Bericht", "unit": "Gibtesnicht"}', mText), mText);
  Assert.Contains(mText, 'Gibtesnicht');
  Assert.IsFalse(Invoke('{"folder": "Bericht", "area": "Fehlt"}', mText), mText);
  Assert.IsFalse(Invoke('{"folder": "Bericht", "format": "xml"}', mText), mText);
end;

{ TFakeCoverageMeasure }

constructor TFakeCoverageMeasure.Create(ATests: TMcpMeasureCoverageToolTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFakeCoverageMeasure.Run(const AQuery: TMcpCoverageMeasureQuery; out AFailed: Boolean): string;
begin
  FTests.FQueries := FTests.FQueries + [AQuery];
  AFailed := FTests.FFailed;
  Result := 'Antwort des Hosts';
end;

{ TMcpMeasureCoverageToolTests }

procedure TMcpMeasureCoverageToolTests.TearDown;
begin
  FQueries := nil;
  FFailed := False;
end;

function TMcpMeasureCoverageToolTests.Invoke(const AArguments: string; out AText: string): Boolean;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mArguments: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    mContext.Root := '/repo';
    mContext.Adapters.CoverageMeasure := TFakeCoverageMeasure.Create(Self);
    RegisterMeasureCoverageTool(mContext);
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
    try
      Result := mServer.InvokeTool('measure_test_coverage', mArguments, AText);
    finally
      mArguments.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TMcpMeasureCoverageToolTests.PassesQueryToHost;
var
  mText: string;
begin
  Assert.IsTrue(Invoke('{"area": "Atlas.Text", "timeoutMinutes": 30, "format": "json"}', mText), mText);
  Assert.AreEqual('Antwort des Hosts', mText);
  Assert.AreEqual('/repo', FQueries[0].Root);
  Assert.AreEqual('Atlas.Text', FQueries[0].Area);
  Assert.AreEqual(30, FQueries[0].TimeoutMinutes);
  Assert.IsTrue(FQueries[0].Json);
  Assert.IsFalse(FQueries[0].StatusOnly);
  Assert.IsTrue(Invoke('{"tests": ["A.Tests", "B.Tests"], "status": true}', mText), mText);
  Assert.AreEqual('A.Tests|B.Tests', string.Join('|', FQueries[1].Tests));
  Assert.AreEqual(60, FQueries[1].TimeoutMinutes);
  Assert.IsTrue(FQueries[1].StatusOnly);
  Assert.IsFalse(FQueries[1].Json);
end;

procedure TMcpMeasureCoverageToolTests.RejectsBadArguments;
var
  mText: string;
begin
  Assert.IsFalse(Invoke('{"area": "Atlas.Text", "timeoutMinutes": 0}', mText), mText);
  Assert.IsFalse(Invoke('{"area": "Atlas.Text", "timeoutMinutes": 241}', mText), mText);
  Assert.IsFalse(Invoke('{"area": "Atlas.Text", "tests": ["A.Tests"]}', mText), mText);
  Assert.AreEqual(0, Integer(Length(FQueries)));
  FFailed := True;
  Assert.IsFalse(Invoke('{"area": "Atlas.Gibtsnicht"}', mText), mText);
  Assert.Contains(mText, 'Antwort des Hosts');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTestCoverageToolTests);
  TDUnitX.RegisterTestFixture(TMcpMeasureCoverageToolTests);

end.
