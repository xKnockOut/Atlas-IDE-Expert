unit Atlas.Common.Projects.UnitSources.Tests;

// Tests für den Suchpfad-Doktor (#2624): alle Fundorte einer Unit in der Reihenfolge des Compilers (die gewinnende
// ist die, die TUnitLookup findet), Namespaces und Aliase, Einträge des Projekts mit Pfad, der eigene Bau, .dcu ohne
// .pas, .dcu älter als .pas, offene Makros und der Bericht als Markdown und JSON. Das Dateisystem ist gefälscht.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.Contract.UnitSources;

type
  /// <summary>Eine Datei des gefälschten Dateisystems.</summary>
  TFakeFile = record
    Name: string;
    Stamp: TDateTime;
    Size: Int64;
  end;

  [TestFixture]
  TUnitSourcesTests = class
  private
    FFiles: TList<TFakeFile>;
    FLookup: IUnitLookup;
    FHits: IUnitHits;
    procedure AddFile(const AName: string; AStamp: TDateTime = 0);
    function FolderFiles(const AFolder: string): TArray<string>;
    function StatOf(const AName: string; out AStamp: TDateTime; out ASize: Int64): Boolean;
    function ProjectSetup: TUnitLookupSetup;
    procedure Open(const ASetup: TUnitLookupSetup);
    function Report(const AUnits: TArray<string>; AAll: Boolean = False): TUnitSourceReport;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HitsFollowCompilerOrderAndFirstIsTheWinnerOfTheLookup;
    [Test]
    procedure NamespacesAndAliasesAreSearched;
    [Test]
    procedure ProjectEntryWithPathIsAlone;
    [Test]
    procedure FolderListedTwiceCountsOnce;
    [Test]
    procedure OwnBuildOutputIsNotAMultipleFind;
    [Test]
    procedure CompiledWithoutSourceCountsOnlyForOwnUnits;
    [Test]
    procedure CompiledOlderThanALaterSource;
    [Test]
    procedure InstallationWithoutSourceIsNoFinding;
    [Test]
    procedure FoldersWithOpenMacroAreReported;
    [Test]
    procedure ReportIsSortedAndCountsExaminedUnits;
    [Test]
    procedure MarkdownAndJsonCarryHitsAndIssues;
    [Test]
    procedure HeadingShowsOnlyTheProjectFileName;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.Providers.UnitLookup,
  Atlas.Common.Projects.UnitSources,
  Atlas.Common.Projects.UnitSources.Report;

const
  cOld = 46000.5;
  cMiddle = 46100.5;
  cNew = 46200.5;

{ TUnitSourcesTests }

procedure TUnitSourcesTests.Setup;
begin
  FFiles := TList<TFakeFile>.Create;
end;

procedure TUnitSourcesTests.TearDown;
begin
  FHits := nil;
  FLookup := nil;
  FFiles.Free;
end;

procedure TUnitSourcesTests.AddFile(const AName: string; AStamp: TDateTime);
var
  mFile: TFakeFile;
begin
  mFile.Name := AName;
  mFile.Stamp := AStamp;
  mFile.Size := Length(AName) * 100;
  FFiles.Add(mFile);
end;

function TUnitSourcesTests.FolderFiles(const AFolder: string): TArray<string>;
var
  mFile: TFakeFile;
begin
  Result := nil;
  for mFile in FFiles do
  begin
    if SameText(TProjectPaths.DirectoryOf(mFile.Name), AFolder) then
    begin
      Result := Result + [mFile.Name];
    end;
  end;
end;

function TUnitSourcesTests.StatOf(const AName: string; out AStamp: TDateTime; out ASize: Int64): Boolean;
var
  mFile: TFakeFile;
begin
  Result := False;
  AStamp := 0;
  ASize := 0;
  for mFile in FFiles do
  begin
    if SameText(mFile.Name, AName) then
    begin
      AStamp := mFile.Stamp;
      ASize := mFile.Size;
      Exit(True);
    end;
  end;
end;

function TUnitSourcesTests.ProjectSetup: TUnitLookupSetup;
begin
  Result := Default(TUnitLookupSetup);
  Result.Project.FileName := 'C:\P\App.dproj';
  Result.Project.Config := 'Debug';
  Result.Project.Platform := 'Win64';
  Result.Project.SearchPaths := ['C:\P\Src', 'C:\Libs\DUnitX\Source'];
  Result.Project.Namespaces := ['System', 'Vcl'];
  Result.Project.Properties := [TPair<string, string>.Create('DCC_DcuOutput', 'C:\P\Out')];
  Result.LibraryPaths := ['C:\BDS\lib', 'C:\BDS\source\DUnitX'];
  Result.LibraryKnown := True;
  Result.ListFiles :=
    function(AFolder: string): TArray<string>
    begin
      Result := FolderFiles(AFolder);
    end;
  Result.FileStat :=
    function(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean
    begin
      Result := StatOf(AFileName, AStamp, ASize);
    end;
end;

procedure TUnitSourcesTests.Open(const ASetup: TUnitLookupSetup);
begin
  FLookup := TUnitLookup.Create(ASetup);
  Assert.IsTrue(Supports(FLookup, IUnitHits, FHits), 'TUnitLookup liefert alle Funde');
end;

function TUnitSourcesTests.Report(const AUnits: TArray<string>; AAll: Boolean): TUnitSourceReport;
begin
  Result := TUnitSourceAnalysis.Analyze(FHits, AUnits, AAll);
end;

procedure TUnitSourcesTests.HitsFollowCompilerOrderAndFirstIsTheWinnerOfTheLookup;
var
  mHits: TUnitHits;
begin
  AddFile('C:\BDS\source\DUnitX\DUnitX.TestFramework.pas', cOld);
  AddFile('C:\Libs\DUnitX\Source\DUnitX.TestFramework.pas', cNew);
  Open(ProjectSetup);
  mHits := FHits.Hits('DUnitX.TestFramework');
  Assert.AreEqual(2, Integer(Length(mHits)));
  Assert.AreEqual('C:\Libs\DUnitX\Source', mHits[0].Folder, 'Suchpfad vor Bibliothekspfad');
  Assert.AreEqual(Ord(TUnitHitOrigin.SearchPath), Ord(mHits[0].Origin));
  Assert.AreEqual(Ord(TUnitHitOrigin.Library_), Ord(mHits[1].Origin));
  Assert.IsTrue(mHits[0].Source.Known, 'Datum und Größe gelesen');
  Assert.AreEqual(Double(cNew), Double(mHits[0].Source.Stamp));
  Assert.AreEqual(Double(cOld), Double(mHits[1].Source.Stamp));
  Assert.IsFalse(mHits[0].Compiled.Exists);
  Assert.AreEqual(Ord(TUnitAnswer.Found), Ord(FLookup.Find('DUnitX.TestFramework', '', 'C:\P\Main.pas',
    [TUnitSource.Project])), 'dieselbe Unit findet TUnitLookup');
  Assert.AreEqual(Integer(0), Integer(Length(FHits.Hits('Gibt.Es.Nicht'))));
end;

procedure TUnitSourcesTests.NamespacesAndAliasesAreSearched;
var
  mHits: TUnitHits;
begin
  AddFile('C:\BDS\lib\System.SysUtils.dcu', cOld);
  AddFile('C:\BDS\lib\Winapi.Windows.dcu', cOld);
  Open(ProjectSetup);
  mHits := FHits.Hits('SysUtils');
  Assert.AreEqual(Integer(1), Integer(Length(mHits)), 'Namespace System davor');
  Assert.AreEqual('System.SysUtils', mHits[0].UnitName);
  mHits := FHits.Hits('WinTypes');
  Assert.AreEqual(Integer(1), Integer(Length(mHits)), 'Unit-Alias WinTypes');
  Assert.AreEqual('Winapi.Windows', mHits[0].UnitName);
end;

procedure TUnitSourcesTests.ProjectEntryWithPathIsAlone;
var
  mData: TUnitLookupSetup;
  mEntry: TProjectUnit;
  mHits: TUnitHits;
begin
  AddFile('C:\P\Src\Kunden.Daten.pas', cNew);
  AddFile('C:\Libs\DUnitX\Source\Kunden.Daten.pas', cOld);
  mData := ProjectSetup;
  mEntry.Name := 'Kunden.Daten';
  mEntry.FileName := 'Src\Kunden.Daten.pas';
  mData.Project.Units := [mEntry];
  Open(mData);
  mHits := FHits.Hits('Kunden.Daten');
  Assert.AreEqual(Integer(1), Integer(Length(mHits)), 'Der Compiler sucht nicht weiter');
  Assert.AreEqual(Ord(TUnitHitOrigin.ProjectFile), Ord(mHits[0].Origin));
  Assert.AreEqual('C:\P\Src\Kunden.Daten.pas', mHits[0].Source.FileName, 'relativ zur .dproj');
  Assert.IsTrue(Report(['Kunden.Daten']).IssueCount = 0, 'kein Mehrfachfund');
end;

procedure TUnitSourcesTests.FolderListedTwiceCountsOnce;
var
  mData: TUnitLookupSetup;
begin
  AddFile('C:\P\Src\Eins.pas', cNew);
  mData := ProjectSetup;
  mData.Project.SearchPaths := ['C:\P\Src', 'c:\p\src\'];
  Open(mData);
  Assert.AreEqual(Integer(1), Integer(Length(FHits.Hits('Eins'))));
  Assert.AreEqual(Integer(0), Integer(Report(['Eins']).IssueCount));
end;

procedure TUnitSourcesTests.OwnBuildOutputIsNotAMultipleFind;
var
  mReport: TUnitSourceReport;
begin
  AddFile('C:\P\Src\Rechnung.pas', cNew);
  AddFile('C:\P\Out\Rechnung.dcu', cNew);
  Open(ProjectSetup);
  mReport := Report(['Rechnung'], True);
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Entries)));
  Assert.AreEqual(Integer(2), Integer(Length(mReport.Entries[0].Hits)), 'beide Fundorte sind bekannt');
  Assert.IsTrue(mReport.Entries[0].Issues = [], 'das Ergebnis des eigenen Baus fällt nicht auf');
end;

procedure TUnitSourcesTests.CompiledWithoutSourceCountsOnlyForOwnUnits;
var
  mData: TUnitLookupSetup;
  mOutput: TUnitLookupGroupOutput;
  mReport: TUnitSourceReport;
begin
  AddFile('C:\P\Out\Atlas.Text.Paths.dcu', cMiddle);
  AddFile('C:\P\Out\Fremd.Lib.dcu', cMiddle);
  mData := ProjectSetup;
  mOutput.ProjectName := 'Atlas.Text';
  mOutput.DcuFolder := 'C:\P\Out';
  mOutput.Units := ['Atlas.Text.Paths'];
  mData.GroupOutputs := [mOutput];
  Open(mData);
  mReport := Report(['Atlas.Text.Paths', 'Fremd.Lib']);
  Assert.AreEqual(Integer(2), mReport.Examined);
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Entries)), 'nur die Unit der Gruppe');
  Assert.AreEqual('Atlas.Text.Paths', mReport.Entries[0].UnitName);
  Assert.IsTrue(mReport.Entries[0].Issues = [TUnitSourceIssue.CompiledWithoutSource]);
end;

procedure TUnitSourcesTests.CompiledOlderThanALaterSource;
var
  mReport: TUnitSourceReport;
begin
  AddFile('C:\P\Out\Run.dcu', cOld);
  AddFile('C:\BDS\source\DUnitX\Run.pas', cNew);
  Open(ProjectSetup);
  mReport := Report(['Run']);
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Entries)));
  Assert.IsTrue(TUnitSourceIssue.CompiledOlder in mReport.Entries[0].Issues, '.pas ist neuer');
  Assert.IsFalse(TUnitSourceIssue.Multiple in mReport.Entries[0].Issues, 'der eigene Bau zählt nicht');
  Assert.AreEqual(Ord(TUnitHitOrigin.DcuOutput), Ord(mReport.Entries[0].Hits[0].Origin), 'die .dcu gewinnt');
end;

procedure TUnitSourcesTests.InstallationWithoutSourceIsNoFinding;
var
  mReport: TUnitSourceReport;
begin
  AddFile('C:\BDS\lib\System.SysUtils.dcu', cOld);
  AddFile('C:\BDS\source\DUnitX\System.SysUtils.dcu', cOld);
  Open(ProjectSetup);
  mReport := Report(['SysUtils']);
  Assert.AreEqual(Integer(1), mReport.Examined);
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Entries)), 'nur .dcu der Installation');
end;

procedure TUnitSourcesTests.FoldersWithOpenMacroAreReported;
var
  mData: TUnitLookupSetup;
  mReport: TUnitSourceReport;
begin
  AddFile('C:\P\Src\Eins.pas', cNew);
  mData := ProjectSetup;
  mData.Project.SearchPaths := ['$(Fremd)\Src', 'C:\P\Src'];
  Open(mData);
  mReport := Report(['Eins']);
  Assert.IsTrue(mReport.IsUncertain, 'offenes Makro: unsicher');
  Assert.AreEqual(Integer(1), Integer(Length(mReport.OpenFolders)));
  Assert.AreEqual('$(Fremd)\Src', mReport.OpenFolders[0]);
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Entries)), 'keine falschen Funde aus dem Makro-Ordner');
end;

procedure TUnitSourcesTests.ReportIsSortedAndCountsExaminedUnits;
var
  mReport: TUnitSourceReport;
begin
  AddFile('C:\P\Src\Zebra.pas', cNew);
  AddFile('C:\Libs\DUnitX\Source\Zebra.pas', cOld);
  AddFile('C:\P\Src\apfel.pas', cNew);
  AddFile('C:\Libs\DUnitX\Source\Apfel.pas', cOld);
  AddFile('C:\P\Src\Birne.pas', cNew);
  Open(ProjectSetup);
  mReport := Report(['Zebra', 'Apfel', 'zebra', 'Birne', 'Fehlt', '']);
  Assert.AreEqual(Integer(3), mReport.Examined, 'Mehrfachnennung zählt einmal, Fehlende nicht');
  Assert.AreEqual(Integer(2), mReport.IssueCount);
  Assert.AreEqual('Apfel', mReport.Entries[0].UnitName);
  Assert.AreEqual('Zebra', mReport.Entries[1].UnitName);
  Assert.AreEqual(Integer(3), Integer(Length(Report(['Zebra', 'Apfel', 'Birne'], True).Entries)), 'alle verlangt');
end;

procedure TUnitSourcesTests.MarkdownAndJsonCarryHitsAndIssues;
var
  mReport: TUnitSourceReport;
  mJson, mUnit, mHit: TJSONObject;
  mText: string;
begin
  AddFile('C:\BDS\source\DUnitX\DUnitX.TestFramework.pas', cOld);
  AddFile('C:\Libs\DUnitX\Source\DUnitX.TestFramework.pas', cNew);
  Open(ProjectSetup);
  mReport := Report(['DUnitX.TestFramework']);
  mText := TUnitSourceReports.Markdown(mReport);
  Assert.IsTrue(Pos('DUnitX.TestFramework', mText) > 0);
  Assert.IsTrue(Pos('C:\Libs\DUnitX\Source', mText) > 0, 'gewinnender Ordner');
  Assert.IsTrue(Pos('C:\BDS\source\DUnitX', mText) > 0, 'weiterer Fundort');
  mJson := TJSONObject(TJSONObject.ParseJSONValue(TUnitSourceReports.Json(mReport)));
  try
    Assert.AreEqual(Integer(1), Integer(mJson.GetValue<Integer>('format')));
    Assert.AreEqual(Integer(1), Integer(mJson.GetValue<Integer>('issueCount')));
    Assert.IsFalse(mJson.GetValue<Boolean>('uncertain'));
    mUnit := TJSONObject((mJson.GetValue('units') as TJSONArray).Items[0]);
    Assert.AreEqual('multiple', (mUnit.GetValue('issues') as TJSONArray).Items[0].Value);
    mHit := TJSONObject((mUnit.GetValue('hits') as TJSONArray).Items[0]);
    Assert.AreEqual('searchPath', mHit.GetValue<string>('origin'));
    Assert.IsTrue(mHit.GetValue('compiled') is TJSONNull, 'keine .dcu');
    Assert.AreEqual(Int64(Length('C:\Libs\DUnitX\Source\DUnitX.TestFramework.pas') * 100),
      TJSONObject(mHit.GetValue('source')).GetValue<Int64>('size'));
  finally
    mJson.Free;
  end;
end;

procedure TUnitSourcesTests.HeadingShowsOnlyTheProjectFileName;
var
  mReport: TUnitSourceReport;
  mText: string;
begin
  // Windows- und Unix-Schreibweise: Die Überschrift nennt nur den Dateinamen (#115).
  mReport := Default(TUnitSourceReport);
  mReport.ProjectFile := 'C:\Proj\App.dproj';
  mText := TUnitSourceReports.Markdown(mReport);
  Assert.IsTrue(Pos('App.dproj', mText) > 0, 'Dateiname');
  Assert.AreEqual(0, Pos('Proj\', mText), 'kein Ordner mit \');
  Assert.AreEqual(0, Pos('/Proj', mText), 'kein Ordner mit /');
  mReport.ProjectFile := '/home/proj/Lib.dproj';
  mText := TUnitSourceReports.Markdown(mReport);
  Assert.IsTrue(Pos('Lib.dproj', mText) > 0, 'Dateiname unter Unix');
  Assert.AreEqual(0, Pos('/home', mText), 'kein Ordner unter Unix');

  mReport := Default(TUnitSourceReport);
end;

end.

