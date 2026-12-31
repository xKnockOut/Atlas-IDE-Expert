unit Atlas.IDE.Build.UnitSources.Providers.Logic.Tests;

// Kern des Suchpfad-Doktors (#2624): die Antwort des Servers lesen und die Liste des Suchpfads umbauen
// (Ordner nehmen, nach vorn oder hinten schieben).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasUnitSourcesLogicTests = class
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
  Atlas.IDE.Build.UnitSources.Providers.Logic;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasUnitSourcesLogic;
begin
  Result := TAtlasUnitSourcesReader.Create;
end;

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
  Assert.IsTrue(Logic.Read(AText, Result), 'Bericht lesbar');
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
  AChanged := Logic.ApplyPath(AEntries, AEntries, AFolder, AAction, mNew);
  Result := Joined(mNew);
end;

{ TAtlasUnitSourcesLogicTests }

procedure TAtlasUnitSourcesLogicTests.ReadsReportWithTwoFinds;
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

procedure TAtlasUnitSourcesLogicTests.ReadsFilesOfAFind;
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

procedure TAtlasUnitSourcesLogicTests.RejectsTextWithoutUnits;
var
  mReport: TAtlasUnitSourcesReport;
begin
  Assert.IsFalse(Logic.Read('', mReport));
  Assert.IsFalse(Logic.Read('kein JSON', mReport));
  Assert.IsFalse(Logic.Read('{"project":"x"}', mReport));
  Assert.IsFalse(Logic.Read('null', mReport));
end;

procedure TAtlasUnitSourcesLogicTests.ArgumentsQuoteTheProject;
begin
  Assert.AreEqual('[{"project":"C:\\P\\App.dproj","all":false}]',
    Logic.Arguments('C:\P\App.dproj', False));
  Assert.AreEqual('[{"project":"","all":true}]', Logic.Arguments('', True));
end;

procedure TAtlasUnitSourcesLogicTests.RemoveDropsEveryMatchingEntry;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('A|C', Applied(TArray<string>.Create('A', 'B', 'C', 'b'), 'B', TAtlasSearchPathAction.Remove,
    mChanged));
  Assert.IsTrue(mChanged);
end;

procedure TAtlasUnitSourcesLogicTests.MoveFirstPutsTheEntryAtTheFront;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('C|A|B', Applied(TArray<string>.Create('A', 'B', 'C'), 'C', TAtlasSearchPathAction.MoveFirst,
    mChanged));
  Assert.IsTrue(mChanged);
end;

procedure TAtlasUnitSourcesLogicTests.MoveLastPutsTheEntryAtTheEnd;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('B|C|A', Applied(TArray<string>.Create('A', 'B', 'C'), 'A', TAtlasSearchPathAction.MoveLast,
    mChanged));
  Assert.IsTrue(mChanged);
end;

procedure TAtlasUnitSourcesLogicTests.MoveKeepsMacrosOfTheOtherEntries;
var
  mNew: TArray<string>;
begin
  Assert.IsTrue(Logic.ApplyPath(TArray<string>.Create('$(DCC_UnitSearchPath)', '..\Lib', 'Src'),
    TArray<string>.Create('', 'C:\P\Lib', 'C:\P\Src'), 'C:\p\src', TAtlasSearchPathAction.MoveFirst, mNew));
  Assert.AreEqual('Src|$(DCC_UnitSearchPath)|..\Lib', Joined(mNew), 'die Einträge bleiben, wie sie gespeichert sind');
end;

procedure TAtlasUnitSourcesLogicTests.NoChangeWhenAlreadyInPlace;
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

procedure TAtlasUnitSourcesLogicTests.NoChangeWhenFolderIsNotInTheList;
var
  mChanged: Boolean;
begin
  Assert.AreEqual('A|B', Applied(TArray<string>.Create('A', 'B'), 'X', TAtlasSearchPathAction.Remove, mChanged));
  Assert.IsFalse(mChanged);
  Assert.AreEqual('', Applied(nil, 'X', TAtlasSearchPathAction.MoveFirst, mChanged));
  Assert.IsFalse(mChanged);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesLogicTests);

end.
