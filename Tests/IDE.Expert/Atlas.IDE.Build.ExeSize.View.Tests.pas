unit Atlas.IDE.Build.ExeSize.View.Tests;

// Kern „Größe der exe“ (#559): Antwort lesen, Argumente, Vergleich mit dem letzten Build, Größen als Text, Liste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasExeSizeViewTests = class
  public
    [Test]
    procedure ReadsEntryWithGroupsAndUnits;
    [Test]
    procedure UnreadableAnswerFails;
    [Test]
    procedure ArgumentsCarryProjectConfigAndPlatform;
    [Test]
    procedure CompareListsBiggestGrowthFirst;
    [Test]
    procedure CompareFindsNewAndRemovedUnits;
    [Test]
    procedure SameBuildHasSameSizes;
    [Test]
    procedure SizeTextUsesKilobytesAndMegabytes;
    [Test]
    procedure DeltaTextHasSign;
    [Test]
    procedure ListTextHasOneLinePerUnit;
    [Test]
    procedure SortDefaultIsUnitAscending;
    [Test]
    procedure SortBySizeIsNumeric;
    [Test]
    procedure SortDescendingReverses;
    [Test]
    procedure SortTieFallsBackToUnit;
    [Test]
    procedure SortTextColumnsIgnoreCase;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ExeSize.Contract,
  Atlas.IDE.Build.ExeSize.View;

const
  cAnswer = '{"entries":[{"project":"C:\\p\\App.dproj","config":"Release","platform":"Win32","state":"ok",' +
    '"stale":false,"mapFile":"C:\\p\\App.map","total":3000000,"threshold":64,' +
    '"groups":[{"origin":"project","units":1,"total":2000000},{"origin":"installation","units":1,"total":1000000}],' +
    '"units":[{"name":"MainForm","code":1500000,"data":400000,"bss":50000,"tls":0,"total":2000000,' +
    '"origin":"project","small":false,"initOnly":false},{"name":"System","code":900000,"data":100000,"bss":0,' +
    '"tls":0,"total":1000000,"origin":"installation","small":false,"initOnly":false}]}]}';

function UnitOf(const AName: string; ATotal: Int64): TAtlasExeSizeUnit;
begin
  Result := Default(TAtlasExeSizeUnit);
  Result.Name := AName;
  Result.Total := ATotal;
  Result.Origin := 'project';
end;

function ReportOf(const AUnits: array of TAtlasExeSizeUnit): TAtlasExeSizeReport;
var
  mUnit: TAtlasExeSizeUnit;
begin
  Result := Default(TAtlasExeSizeReport);
  Result.State := 'ok';
  for mUnit in AUnits do
  begin
    Result.Units := Result.Units + [mUnit];
    Inc(Result.Total, mUnit.Total);
  end;
end;

function RowOf(AIndex: Integer; const AName: string; ASize: Int64; const AOrigin, ANote: string):
  TAtlasExeSizeRow;
begin
  Result := Default(TAtlasExeSizeRow);
  Result.Index := AIndex;
  Result.Name := AName;
  Result.Size := ASize;
  Result.Origin := AOrigin;
  Result.Note := ANote;
  Result.Change := '';
end;

function SampleRows: TArray<TAtlasExeSizeRow>;
begin
  // Größen als Text: „1,7 MB“ wäre textuell kleiner als „454 KB“.
  Result := TArray<TAtlasExeSizeRow>.Create(
    RowOf(0, 'Vcl.Forms', 1782579, 'installation', ''),
    RowOf(1, 'MainForm', 464896, 'project', ''),
    RowOf(2, 'app.Tools', 2048, 'project', 'small'));
end;

function NamesOf(const ARows: TArray<TAtlasExeSizeRow>): string;
var
  mRow: TAtlasExeSizeRow;
begin
  Result := '';
  for mRow in ARows do
  begin
    Result := Result + mRow.Name + ';';
  end;
end;

{ TAtlasExeSizeViewTests }

procedure TAtlasExeSizeViewTests.ReadsEntryWithGroupsAndUnits;
var
  mReport: TAtlasExeSizeReport;
begin
  Assert.IsTrue(TAtlasExeSizeReader.FromText(cAnswer, mReport));
  Assert.AreEqual('ok', mReport.State);
  Assert.AreEqual('Release', mReport.Config);
  Assert.AreEqual(Int64(3000000), mReport.Total);
  Assert.AreEqual(2, Integer(Length(mReport.Groups)));
  Assert.AreEqual('installation', mReport.Groups[1].Origin);
  Assert.AreEqual(2, Integer(Length(mReport.Units)));
  Assert.AreEqual('MainForm', mReport.Units[0].Name);
  Assert.AreEqual(Int64(1500000), mReport.Units[0].Code);
  Assert.IsFalse(mReport.Units[0].Small);
end;

procedure TAtlasExeSizeViewTests.UnreadableAnswerFails;
var
  mReport: TAtlasExeSizeReport;
begin
  Assert.IsFalse(TAtlasExeSizeReader.FromText('', mReport));
  Assert.IsFalse(TAtlasExeSizeReader.FromText('[1]', mReport));
  Assert.IsFalse(TAtlasExeSizeReader.FromText('{"entries":[]}', mReport));
  mReport := Default(TAtlasExeSizeReport);
end;

procedure TAtlasExeSizeViewTests.ArgumentsCarryProjectConfigAndPlatform;
begin
  Assert.AreEqual('[{"project":"App.dproj","config":"Release","platform":"Win32"}]',
    TAtlasExeSizeReader.Arguments('App.dproj', 'Release', 'Win32'));
  Assert.AreEqual('[{"project":"App.dproj"}]', TAtlasExeSizeReader.Arguments('App.dproj', '', ''));
end;

procedure TAtlasExeSizeViewTests.CompareListsBiggestGrowthFirst;
var
  mChanges: TArray<TAtlasExeSizeChange>;
begin
  mChanges := TAtlasExeSizeReader.Compare(
    ReportOf([UnitOf('A', 1000), UnitOf('B', 5000), UnitOf('C', 700)]),
    ReportOf([UnitOf('A', 1500), UnitOf('B', 9000), UnitOf('C', 700)]));
  Assert.AreEqual(2, Integer(Length(mChanges)));
  Assert.AreEqual('B', mChanges[0].Name);
  Assert.AreEqual(Int64(5000), mChanges[0].Before);
  Assert.AreEqual(Int64(9000), mChanges[0].Now);
  Assert.AreEqual('A', mChanges[1].Name);
  mChanges := nil;
end;

procedure TAtlasExeSizeViewTests.CompareFindsNewAndRemovedUnits;
var
  mChanges: TArray<TAtlasExeSizeChange>;
begin
  mChanges := TAtlasExeSizeReader.Compare(ReportOf([UnitOf('Old', 400)]), ReportOf([UnitOf('New', 900)]));
  Assert.AreEqual(2, Integer(Length(mChanges)));
  Assert.AreEqual('New', mChanges[0].Name);
  Assert.AreEqual(Int64(0), mChanges[0].Before);
  Assert.AreEqual('Old', mChanges[1].Name);
  Assert.AreEqual(Int64(0), mChanges[1].Now);
  mChanges := nil;
end;

procedure TAtlasExeSizeViewTests.SameBuildHasSameSizes;
begin
  Assert.IsTrue(TAtlasExeSizeReader.Same(ReportOf([UnitOf('A', 1000)]), ReportOf([UnitOf('A', 1000)])));
  Assert.IsFalse(TAtlasExeSizeReader.Same(ReportOf([UnitOf('A', 1000)]), ReportOf([UnitOf('A', 2000)])));
  Assert.IsFalse(TAtlasExeSizeReader.Same(ReportOf([UnitOf('A', 1000)]),
    ReportOf([UnitOf('A', 500), UnitOf('B', 500)])));
end;

procedure TAtlasExeSizeViewTests.SizeTextUsesKilobytesAndMegabytes;
begin
  Assert.AreEqual('1 KB', TAtlasExeSizeReader.SizeText(1));
  Assert.AreEqual('2 KB', TAtlasExeSizeReader.SizeText(1025));
  Assert.IsTrue(TAtlasExeSizeReader.SizeText(3 * 1024 * 1024).EndsWith(' MB'));
  Assert.IsTrue(TAtlasExeSizeReader.SizeText(3 * 1024 * 1024).StartsWith('3'));
end;

procedure TAtlasExeSizeViewTests.DeltaTextHasSign;
begin
  Assert.AreEqual('+2 KB', TAtlasExeSizeReader.DeltaText(2048));
  Assert.AreEqual('-1 KB', TAtlasExeSizeReader.DeltaText(-1024));
end;

procedure TAtlasExeSizeViewTests.ListTextHasOneLinePerUnit;
var
  mReport: TAtlasExeSizeReport;
  mText: string;
  mChanges: TArray<TAtlasExeSizeChange>;
begin
  Assert.IsTrue(TAtlasExeSizeReader.FromText(cAnswer, mReport));
  mChanges := TArray<TAtlasExeSizeChange>.Create(Default(TAtlasExeSizeChange));
  mChanges[0].Name := 'mainform';
  mChanges[0].Before := 1048576;
  mChanges[0].Now := 2097152;
  mText := TAtlasExeSizeReader.ListText(mReport, mChanges);
  Assert.IsTrue(mText.StartsWith('MainForm' + #9 + '2000000' + #9 + 'project' + #9 + '+1.0 MB'.Replace('.',
    TFormatSettings.Create.DecimalSeparator)), mText);
  Assert.IsTrue(mText.Contains(sLineBreak + 'System' + #9 + '1000000'), mText);
  mChanges := nil;
end;

procedure TAtlasExeSizeViewTests.SortDefaultIsUnitAscending;
begin
  Assert.AreEqual(0, TAtlasExeSizeReader.cDefaultSortColumn);
  Assert.AreEqual('app.Tools;MainForm;Vcl.Forms;',
    NamesOf(TAtlasExeSizeReader.SortRows(SampleRows, TAtlasExeSizeReader.cDefaultSortColumn, False)));
end;

procedure TAtlasExeSizeViewTests.SortBySizeIsNumeric;
begin
  Assert.AreEqual('app.Tools;MainForm;Vcl.Forms;', NamesOf(TAtlasExeSizeReader.SortRows(SampleRows, 1, False)));
  Assert.AreEqual('Vcl.Forms;MainForm;app.Tools;', NamesOf(TAtlasExeSizeReader.SortRows(SampleRows, 1, True)));
end;

procedure TAtlasExeSizeViewTests.SortDescendingReverses;
begin
  Assert.AreEqual('Vcl.Forms;MainForm;app.Tools;', NamesOf(TAtlasExeSizeReader.SortRows(SampleRows, 0, True)));
  Assert.AreEqual('app.Tools;MainForm;Vcl.Forms;', NamesOf(TAtlasExeSizeReader.SortRows(SampleRows, 2, True)));
end;

procedure TAtlasExeSizeViewTests.SortTieFallsBackToUnit;
var
  mRows: TArray<TAtlasExeSizeRow>;
begin
  mRows := TArray<TAtlasExeSizeRow>.Create(
    RowOf(0, 'Zeta', 100, 'project', ''),
    RowOf(1, 'alpha', 100, 'project', ''),
    RowOf(2, 'Mitte', 100, 'project', ''));
  // Gleiche Größe und Herkunft: nach Unit aufsteigend, auch bei absteigender Spalte.
  Assert.AreEqual('alpha;Mitte;Zeta;', NamesOf(TAtlasExeSizeReader.SortRows(mRows, 1, False)));
  Assert.AreEqual('alpha;Mitte;Zeta;', NamesOf(TAtlasExeSizeReader.SortRows(mRows, 1, True)));
  Assert.AreEqual('alpha;Mitte;Zeta;', NamesOf(TAtlasExeSizeReader.SortRows(mRows, 2, False)));
  mRows := nil;
end;

procedure TAtlasExeSizeViewTests.SortTextColumnsIgnoreCase;
var
  mRows: TArray<TAtlasExeSizeRow>;
begin
  mRows := TArray<TAtlasExeSizeRow>.Create(
    RowOf(0, 'B', 1, 'project', 'Small'),
    RowOf(1, 'A', 1, 'project', 'zebra'),
    RowOf(2, 'C', 1, 'project', ''));
  Assert.AreEqual('C;B;A;', NamesOf(TAtlasExeSizeReader.SortRows(mRows, 3, False)));
  Assert.AreEqual(2, TAtlasExeSizeReader.SortRows(mRows, 3, False)[0].Index);
  mRows := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExeSizeViewTests);

end.
