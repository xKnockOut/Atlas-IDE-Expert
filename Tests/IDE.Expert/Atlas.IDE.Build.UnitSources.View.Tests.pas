unit Atlas.IDE.Build.UnitSources.View.Tests;

// Kern des Suchpfad-Doktors (#2624): die Antwort des Servers lesen, Fundorte in Zeilen legen, Dateien beschreiben und
// die Liste des Suchpfads umbauen (Ordner nehmen, nach vorn oder hinten schieben).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasUnitSourcesViewTests = class
  public
    [Test]
    procedure ReadsReportWithTwoFinds;
    [Test]
    procedure ReadsFilesOfAFind;
    [Test]
    procedure RejectsTextWithoutUnits;
    [Test]
    procedure ArgumentsQuoteTheProject;
    [Test]
    procedure RowsMarkWinnerAndFirstRowOfAUnit;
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
    [Test]
    procedure SameFolderIgnoresCaseAndSeparators;
    [Test]
    procedure RemoveDropsEveryMatchingEntry;
    [Test]
    procedure MoveFirstPutsTheEntryAtTheFront;
    [Test]
    procedure MoveLastPutsTheEntryAtTheEnd;
    [Test]
    procedure MoveKeepsMacrosOfTheOtherEntries;
    [Test]
    procedure NoChangeWhenAlreadyInPlace;
    [Test]
    procedure NoChangeWhenFolderIsNotInTheList;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.View;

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
begin
  Assert.IsTrue(TAtlasUnitSourcesReader.FromText(AText, Result), 'Bericht lesbar');
end;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join('|', AItems);
end;

/// <summary>Ändert die Liste; die aufgelösten Einträge sind die Einträge selbst.</summary>
function Applied(const AEntries: TArray<string>; const AFolder: string; AAction: TAtlasSearchPathAction;
  out AChanged: Boolean): string;
var
  mNew: TArray<string>;
begin
  AChanged := TAtlasUnitSourcesPaths.Apply(AEntries, AEntries, AFolder, AAction, mNew);
  Result := Joined(mNew);
end;

function FileOf(const AName: string; AExists: Boolean; const AStamp: string; ASize: Int64): TAtlasUnitFile;
begin
  Result := Default(TAtlasUnitFile);
  Result.Exists := AExists;
  Result.FileName := AName;
  Result.Stamp := AStamp;
  Result.Size := ASize;
end;

{ TAtlasUnitSourcesViewTests }

procedure TAtlasUnitSourcesViewTests.ReadsReportWithTwoFinds;
var
  mReport: TAtlasUnitSourcesReport;
begin
  mReport := ReportOf(cReport);
  Assert.AreEqual('C:\P\App.dproj', mReport.Project);
  Assert.AreEqual('Debug', mReport.Config);
  Assert.AreEqual('Win32', mReport.Platform);
  Assert.AreEqual(5, mReport.Examined);
  Assert.AreEqual(1, mReport.IssueCount);
  Assert.IsTrue(mReport.Uncertain);
  Assert.AreEqual('$(Lib)\Src', Joined(mReport.OpenFolders));
  Assert.AreEqual(2, Integer(Length(mReport.Entries)));
  Assert.AreEqual('DUnitX.TestFramework', mReport.Entries[0].UnitName);
  Assert.IsTrue(TAtlasUnitIssue.Multiple in mReport.Entries[0].Issues);
  Assert.IsTrue(TAtlasUnitIssue.CompiledOlder in mReport.Entries[0].Issues);
  Assert.IsFalse(TAtlasUnitIssue.CompiledWithoutSource in mReport.Entries[0].Issues);
  Assert.AreEqual(2, Integer(Length(mReport.Entries[0].Hits)));
  Assert.IsTrue(mReport.Entries[0].Hits[0].Origin = TAtlasUnitHitOrigin.SearchPath);
  Assert.IsTrue(mReport.Entries[0].Hits[1].Origin = TAtlasUnitHitOrigin.Library_);
  Assert.AreEqual('C:\Libs\DUnitX\Source', mReport.Entries[0].Hits[0].Folder);
end;

procedure TAtlasUnitSourcesViewTests.ReadsFilesOfAFind;
var
  mHit: TAtlasUnitHit;
begin
  mHit := ReportOf(cReport).Entries[0].Hits[0];
  Assert.IsTrue(mHit.Source.Exists);
  Assert.AreEqual('C:\Libs\DUnitX\Source\DUnitX.TestFramework.pas', mHit.Source.FileName);
  Assert.AreEqual('2026-10-02T09:12:30Z', mHit.Source.Stamp);
  Assert.AreEqual(Int64(2048), mHit.Source.Size);
  Assert.IsFalse(mHit.Compiled.Exists, 'null: keine .dcu an diesem Fundort');
  mHit := ReportOf(cReport).Entries[0].Hits[1];
  Assert.IsTrue(mHit.Compiled.Exists);
  Assert.AreEqual(Int64(-1), mHit.Compiled.Size, 'ohne Größe');
  Assert.AreEqual('', mHit.Compiled.Stamp);
end;

procedure TAtlasUnitSourcesViewTests.RejectsTextWithoutUnits;
var
  mReport: TAtlasUnitSourcesReport;
begin
  Assert.IsFalse(TAtlasUnitSourcesReader.FromText('', mReport));
  Assert.IsFalse(TAtlasUnitSourcesReader.FromText('kein JSON', mReport));
  Assert.IsFalse(TAtlasUnitSourcesReader.FromText('{"project":"x"}', mReport));
  Assert.IsFalse(TAtlasUnitSourcesReader.FromText('null', mReport));
end;

procedure TAtlasUnitSourcesViewTests.ArgumentsQuoteTheProject;
begin
  Assert.AreEqual('[{"project":"C:\\P\\App.dproj","all":false}]',
    TAtlasUnitSourcesReader.Arguments('C:\P\App.dproj', False));
  Assert.AreEqual('[{"project":"","all":true}]', TAtlasUnitSourcesReader.Arguments('', True));
end;

procedure TAtlasUnitSourcesViewTests.RowsMarkWinnerAndFirstRowOfAUnit;
var
  mRows: TArray<TAtlasUnitRow>;
begin
  mRows := TAtlasUnitSourcesRows.Build(ReportOf(cReport));
  Assert.AreEqual(3, Integer(Length(mRows)), 'zwei Funde und eine Unit ohne Fund');
  Assert.IsTrue(mRows[0].Winner and mRows[0].First);
  Assert.AreEqual(0, mRows[0].HitIndex);
  Assert.IsFalse(mRows[1].Winner or mRows[1].First);
  Assert.AreEqual(1, mRows[1].HitIndex);
  Assert.AreEqual(0, mRows[1].EntryIndex);
end;

procedure TAtlasUnitSourcesViewTests.RowsKeepAUnitWithoutFinds;
var
  mRows: TArray<TAtlasUnitRow>;
begin
  mRows := TAtlasUnitSourcesRows.Build(ReportOf(cReport));
  Assert.AreEqual(1, mRows[2].EntryIndex);
  Assert.AreEqual(-1, mRows[2].HitIndex);
  Assert.IsTrue(mRows[2].First);
end;

procedure TAtlasUnitSourcesViewTests.RowsStandOutOnlyWhenTheWinnerBeatsOtherFinds;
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

procedure TAtlasUnitSourcesViewTests.HitOfIsEmptyWithoutFind;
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

procedure TAtlasUnitSourcesViewTests.DescribeShowsDateAndSize;
begin
  Assert.AreEqual('2026-10-02 09:12 · 2 KB',
    TAtlasUnitSourcesRows.Describe(FileOf('a.pas', True, '2026-10-02T09:12:30Z', 2048)));
  Assert.AreEqual('2026-10-02 09:12 · 512 B',
    TAtlasUnitSourcesRows.Describe(FileOf('a.pas', True, '2026-10-02T09:12:30Z', 512)));
end;

procedure TAtlasUnitSourcesViewTests.DescribeIsEmptyWithoutFile;
begin
  Assert.AreEqual('', TAtlasUnitSourcesRows.Describe(FileOf('', False, '', -1)));
end;

procedure TAtlasUnitSourcesViewTests.DescribeWithoutFactsShowsDash;
begin
  Assert.AreEqual('–', TAtlasUnitSourcesRows.Describe(FileOf('a.dcu', True, '', -1)));
  Assert.AreEqual('2026-10-02 09:12',
    TAtlasUnitSourcesRows.Describe(FileOf('a.dcu', True, '2026-10-02T09:12:30Z', -1)));
end;

procedure TAtlasUnitSourcesViewTests.SizeTextUsesBytesAndKilobytes;
begin
  Assert.AreEqual('0 B', TAtlasUnitSourcesRows.SizeText(0));
  Assert.AreEqual('1023 B', TAtlasUnitSourcesRows.SizeText(1023));
  Assert.AreEqual('1 KB', TAtlasUnitSourcesRows.SizeText(1024));
  Assert.AreEqual('', TAtlasUnitSourcesRows.SizeText(-1));
end;

procedure TAtlasUnitSourcesViewTests.OnlySearchPathFindsCanChangeThePath;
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

procedure TAtlasUnitSourcesViewTests.OnlyExistingCompiledFilesCanBeDeleted;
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

procedure TAtlasUnitSourcesViewTests.SameFolderIgnoresCaseAndSeparators;
begin
  Assert.IsTrue(TAtlasUnitSourcesPaths.SameFolder('C:\Libs\Src', 'c:\libs\SRC\'));
  Assert.IsTrue(TAtlasUnitSourcesPaths.SameFolder('C:/Libs/Src', 'C:\Libs\Src'));
  Assert.IsFalse(TAtlasUnitSourcesPaths.SameFolder('C:\Libs\Src', 'C:\Libs\Src2'));
  Assert.IsFalse(TAtlasUnitSourcesPaths.SameFolder('', ''), 'leer ist kein Ordner');
end;

procedure TAtlasUnitSourcesViewTests.RemoveDropsEveryMatchingEntry;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('A|C', Applied(TArray<string>.Create('A', 'B', 'C', 'b'), 'B', TAtlasSearchPathAction.Remove,
    mChanged));
  Assert.IsTrue(mChanged);
end;

procedure TAtlasUnitSourcesViewTests.MoveFirstPutsTheEntryAtTheFront;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('C|A|B', Applied(TArray<string>.Create('A', 'B', 'C'), 'C', TAtlasSearchPathAction.MoveFirst,
    mChanged));
  Assert.IsTrue(mChanged);
end;

procedure TAtlasUnitSourcesViewTests.MoveLastPutsTheEntryAtTheEnd;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('B|C|A', Applied(TArray<string>.Create('A', 'B', 'C'), 'A', TAtlasSearchPathAction.MoveLast,
    mChanged));
  Assert.IsTrue(mChanged);
end;

procedure TAtlasUnitSourcesViewTests.MoveKeepsMacrosOfTheOtherEntries;
var
  mNew: TArray<string>;
begin
  Assert.IsTrue(TAtlasUnitSourcesPaths.Apply(TArray<string>.Create('$(DCC_UnitSearchPath)', '..\Lib', 'Src'),
    TArray<string>.Create('', 'C:\P\Lib', 'C:\P\Src'), 'C:\p\src', TAtlasSearchPathAction.MoveFirst, mNew));
  Assert.AreEqual('Src|$(DCC_UnitSearchPath)|..\Lib', Joined(mNew), 'die Einträge bleiben, wie sie gespeichert sind');
end;

procedure TAtlasUnitSourcesViewTests.NoChangeWhenAlreadyInPlace;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('A|B|C', Applied(TArray<string>.Create('A', 'B', 'C'), 'A', TAtlasSearchPathAction.MoveFirst,
    mChanged));
  Assert.IsFalse(mChanged);
  Assert.AreEqual('A|B|C', Applied(TArray<string>.Create('A', 'B', 'C'), 'C', TAtlasSearchPathAction.MoveLast,
    mChanged));
  Assert.IsFalse(mChanged);
end;

procedure TAtlasUnitSourcesViewTests.NoChangeWhenFolderIsNotInTheList;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('A|B', Applied(TArray<string>.Create('A', 'B'), 'X', TAtlasSearchPathAction.Remove, mChanged));
  Assert.IsFalse(mChanged);
  Assert.AreEqual('', Applied(nil, 'X', TAtlasSearchPathAction.MoveFirst, mChanged));
  Assert.IsFalse(mChanged);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesViewTests);

end.
