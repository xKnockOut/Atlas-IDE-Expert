unit Atlas.IDE.Build.UnitSources.Hosting.Rows.Tests;

// Zeilen des Suchpfad-Doktors (#2624): Fundorte in Zeilen legen, Dateien beschreiben und was sich mit einem Fundort
// tun lässt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasUnitSourcesRowsTests = class
  public
    [Test]
    procedure RowsMarkTheWinnerOfAUnit;
    [Test]
    procedure RowsKeepAUnitWithoutFinds;
    /// <summary>Hervorgehoben (fett) ist nur der Fund, der gegen andere Fundorte derselben Unit gewinnt (#3884).
    /// </summary>
    [Test]
    procedure RowsStandOutOnlyWhenTheWinnerBeatsOtherFinds;
    [Test]
    procedure HitOfIsEmptyWithoutFind;
    [Test]
    procedure DescribeShowsDateAndSize;
    [Test]
    procedure DescribeIsEmptyWithoutFile;
    [Test]
    procedure DescribeWithoutFactsShowsDash;
    [Test]
    procedure SizeTextUsesBytesAndKilobytes;
    [Test]
    procedure OnlySearchPathFindsCanChangeThePath;
    [Test]
    procedure OnlyExistingCompiledFilesCanBeDeleted;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Providers.Logic,
  Atlas.IDE.Build.UnitSources.Hosting.Rows;

const
  cReport =
    '{"format":1,"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","examined":5,"issueCount":1,' +
    '"uncertain":true,"openFolders":["$(Lib)\\Src"],"units":[{"unit":"DUnitX.TestFramework","issues":["multiple",' +
    '"compiledOlder"],"hits":[{"origin":"searchPath","folder":"C:\\Libs\\DUnitX\\Source",' +
    '"unit":"DUnitX.TestFramework",' +
    '"source":{"file":"C:\\Libs\\DUnitX\\Source\\DUnitX.TestFramework.pas","stamp":"2026-10-02T09:12:30Z",' +
    '"size":2048},"compiled":null},{"origin":"library","folder":"C:\\BDS\\source","unit":"DUnitX.TestFramework",' +
    '"source":{"file":"C:\\BDS\\source\\DUnitX.TestFramework.pas","stamp":"2024-06-11T08:00:00Z","size":512},' +
    '"compiled":{"file":"C:\\BDS\\source\\DUnitX.TestFramework.dcu"}}]},{"unit":"Fehlt","issues":[],"hits":[]}]}';

function ReportOf(const AText: string): TAtlasUnitSourcesReport;
var
  mLogic: IAtlasUnitSourcesLogic;
begin
  mLogic := TAtlasUnitSourcesReader.Create;
  Assert.IsTrue(mLogic.Read(AText, Result), 'Bericht lesbar');
end;

function FileOf(const AName: string; AExists: Boolean; const AStamp: string; ASize: Int64): TAtlasUnitFile;
begin
  Result := Default(TAtlasUnitFile);
  Result.Exists := AExists;
  Result.FileName := AName;
  Result.Stamp := AStamp;
  Result.Size := ASize;
end;

{ TAtlasUnitSourcesRowsTests }

procedure TAtlasUnitSourcesRowsTests.RowsMarkTheWinnerOfAUnit;
var
  mRows: TArray<TAtlasUnitRow>;
begin
  mRows := TAtlasUnitSourcesRows.Build(ReportOf(cReport));
  Assert.AreEqual(3, Integer(Length(mRows)), 'zwei Funde und eine Unit ohne Fund');
  Assert.IsTrue(mRows[0].Winner);
  Assert.AreEqual(0, mRows[0].HitIndex);
  Assert.IsFalse(mRows[1].Winner);
  Assert.AreEqual(1, mRows[1].HitIndex);
  Assert.AreEqual(0, mRows[1].EntryIndex);
end;

procedure TAtlasUnitSourcesRowsTests.RowsKeepAUnitWithoutFinds;
var
  mRows: TArray<TAtlasUnitRow>;
begin
  mRows := TAtlasUnitSourcesRows.Build(ReportOf(cReport));
  Assert.AreEqual(1, mRows[2].EntryIndex);
  Assert.AreEqual(-1, mRows[2].HitIndex);
  Assert.IsTrue(mRows[2].Winner, 'die eine Zeile der Unit zeigt ihren Namen');
end;

procedure TAtlasUnitSourcesRowsTests.RowsStandOutOnlyWhenTheWinnerBeatsOtherFinds;
const
  cSingle = '{"units":[{"unit":"Allein","issues":[],"hits":[{"origin":"searchPath","folder":"C:\\Src",' +
    '"unit":"Allein","source":null,"compiled":null}]}]}';
var
  mRows: TArray<TAtlasUnitRow>;
begin
  mRows := TAtlasUnitSourcesRows.Build(ReportOf(cReport));
  Assert.IsTrue(mRows[0].StandsOut, 'gewinnt gegen einen zweiten Fundort');
  Assert.IsFalse(mRows[1].StandsOut, 'außerdem');
  Assert.IsFalse(mRows[2].StandsOut, 'nicht gefunden');
  mRows := TAtlasUnitSourcesRows.Build(ReportOf(cSingle));
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.IsTrue(mRows[0].Winner);
  Assert.IsFalse(mRows[0].StandsOut, 'einziger Fundort: Fett unterschiede nichts');
end;

procedure TAtlasUnitSourcesRowsTests.HitOfIsEmptyWithoutFind;
var
  mReport: TAtlasUnitSourcesReport;
  mRows: TArray<TAtlasUnitRow>;
begin
  mReport := ReportOf(cReport);
  mRows := TAtlasUnitSourcesRows.Build(mReport);
  Assert.AreEqual('', TAtlasUnitSourcesRows.HitOf(mReport, mRows[2]).Folder);
  Assert.AreEqual('C:\BDS\source', TAtlasUnitSourcesRows.HitOf(mReport, mRows[1]).Folder);
  Assert.AreEqual('C:\Libs\DUnitX\Source', TAtlasUnitSourcesRows.HitOf(mReport, mRows[0]).Folder);
end;

procedure TAtlasUnitSourcesRowsTests.DescribeShowsDateAndSize;
begin
  Assert.AreEqual('2026-10-02 09:12 · 2 KB',
    TAtlasUnitSourcesRows.Describe(FileOf('a.pas', True, '2026-10-02T09:12:30Z', 2048)));
  Assert.AreEqual('2026-10-02 09:12 · 512 B',
    TAtlasUnitSourcesRows.Describe(FileOf('a.pas', True, '2026-10-02T09:12:30Z', 512)));
end;

procedure TAtlasUnitSourcesRowsTests.DescribeIsEmptyWithoutFile;
begin
  Assert.AreEqual('', TAtlasUnitSourcesRows.Describe(FileOf('', False, '', -1)));
end;

procedure TAtlasUnitSourcesRowsTests.DescribeWithoutFactsShowsDash;
begin
  Assert.AreEqual('–', TAtlasUnitSourcesRows.Describe(FileOf('a.dcu', True, '', -1)));
  Assert.AreEqual('2026-10-02 09:12',
    TAtlasUnitSourcesRows.Describe(FileOf('a.dcu', True, '2026-10-02T09:12:30Z', -1)));
end;

procedure TAtlasUnitSourcesRowsTests.SizeTextUsesBytesAndKilobytes;
begin
  Assert.AreEqual('0 B', TAtlasUnitSourcesRows.SizeText(0));
  Assert.AreEqual('1023 B', TAtlasUnitSourcesRows.SizeText(1023));
  Assert.AreEqual('1 KB', TAtlasUnitSourcesRows.SizeText(1024));
  Assert.AreEqual('', TAtlasUnitSourcesRows.SizeText(-1));
end;

procedure TAtlasUnitSourcesRowsTests.OnlySearchPathFindsCanChangeThePath;
var
  mHit: TAtlasUnitHit;
  mOrigin: TAtlasUnitHitOrigin;
begin
  mHit := Default(TAtlasUnitHit);
  mHit.Folder := 'C:\A';
  for mOrigin := Low(TAtlasUnitHitOrigin) to High(TAtlasUnitHitOrigin) do
  begin
    mHit.Origin := mOrigin;
    Assert.AreEqual(mOrigin = TAtlasUnitHitOrigin.SearchPath, TAtlasUnitSourcesRows.CanChangePath(mHit),
      'Herkunft ' + IntToStr(Ord(mOrigin)));
  end;
  mHit.Origin := TAtlasUnitHitOrigin.SearchPath;
  mHit.Folder := '';
  Assert.IsFalse(TAtlasUnitSourcesRows.CanChangePath(mHit), 'ohne Ordner');
end;

procedure TAtlasUnitSourcesRowsTests.OnlyExistingCompiledFilesCanBeDeleted;
var
  mHit: TAtlasUnitHit;
begin
  mHit := Default(TAtlasUnitHit);
  Assert.IsFalse(TAtlasUnitSourcesRows.CanDeleteCompiled(mHit));
  mHit.Compiled := FileOf('C:\A\X.dcu', True, '', -1);
  Assert.IsTrue(TAtlasUnitSourcesRows.CanDeleteCompiled(mHit));
  mHit.Compiled := FileOf('', True, '', -1);
  Assert.IsFalse(TAtlasUnitSourcesRows.CanDeleteCompiled(mHit), 'ohne Dateiname');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesRowsTests);

end.
