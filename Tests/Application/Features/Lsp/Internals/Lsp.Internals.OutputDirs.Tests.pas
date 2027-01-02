unit Lsp.Internals.OutputDirs.Tests;

// Ausgabeordner der Gruppe (#562): gemeinsamer DCU-Ordner mit Unterschied, ohne Unterschied, Variablen, gleiche
// Ausgabedatei; Projekte aus Texten, ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TOutputDirsTests = class
  public
    [Test]
    procedure SharedFolderWithDifferentDefineIsReported;
    [Test]
    procedure SharedFolderWithEqualOptionsIsNotReported;
    [Test]
    procedure PlatformVariableIsResolved;
    [Test]
    procedure DifferentFoldersAreNotReported;
    [Test]
    procedure SharedFolderWithDifferentSwitchIsReported;
    [Test]
    procedure SharedFolderWithDifferentPlatformIsReported;
    [Test]
    procedure SameExecutableOfTwoProjectsIsReported;
    [Test]
    procedure SamePackageFilesOfTwoProjectsAreReported;
    [Test]
    procedure DifferentExecutablesAreNotReported;
    [Test]
    procedure UnreadableProjectIsSkipped;
    [Test]
    procedure OneFindingPerProjectPairAndFolder;
    [Test]
    procedure DifferentAssertionsAreReported;
    /// <summary>#4619: Eine Bibliothek schreibt eine .dll.</summary>
    [Test]
    procedure LibraryWritesADll;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.GroupOrder,
  Lsp.Internals.OutputDirs;

const
  cServer = 'C:\Work\Grp\Server.dproj';
  cTests = 'C:\Work\Grp\Tests.dproj';

/// <summary>Projekt mit AMain als Hauptdatei und den Eigenschaften AProps (Tags ohne Einrückung).</summary>
function Proj(const AMain, AProps: string; const APlatform: string = 'Win32'): string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>' + AMain + '</MainSource><Config Condition="''$(Config)''==''''">Debug</Config>' +
    '<Platform Condition="''$(Platform)''==''''">' + APlatform + '</Platform>' + AProps +
    '</PropertyGroup></Project>';
end;

function Member(const AFile: string): TGroupMember;
begin
  Result := Default(TGroupMember);
  Result.FileName := AFile;
end;

/// <summary>Befunde zu den zwei Projekten; AMain ist der Text beider Hauptdateien ('' = nicht lesbar).</summary>
function Run(const AServer, ATests: string; const AMain: string = ''): TArray<TOutputDirFinding>;
begin
  Result := TOutputDirs.Check([Member(cServer), Member(cTests)],
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := True;
      if SameText(AFileName, cServer) then
      begin
        AText := AServer;
      end
      else if SameText(AFileName, cTests) then
      begin
        AText := ATests;
      end
      else
      begin
        AText := AMain;
        Result := AMain <> '';
      end;
    end);
end;

procedure TOutputDirsTests.SharedFolderWithDifferentDefineIsReported;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  mFindings := Run(Proj('Server.dpr', '<DCC_DcuOutput>Output\Dcu</DCC_DcuOutput>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Output\Dcu</DCC_DcuOutput><DCC_Define>TESTING</DCC_Define>'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TOutputDirKind.SharedDcu);
  Assert.AreEqual('C:\Work\Grp\Output\Dcu', mFindings[0].Target);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Differences)));
  Assert.IsTrue(mFindings[0].Differences[0].Kind = TOutputDirDifferenceKind.Defines);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Differences[0].OnlyA)));
  Assert.AreEqual('TESTING', mFindings[0].Differences[0].OnlyB[0]);
  Assert.AreEqual(cServer, mFindings[0].A.Project);
  Assert.AreEqual(cTests, mFindings[0].B.Project);
  Assert.AreEqual('Debug', mFindings[0].A.Config);
end;

procedure TOutputDirsTests.SharedFolderWithEqualOptionsIsNotReported;
begin
  Assert.AreEqual(0, Integer(Length(Run(
    Proj('Server.dpr', '<DCC_DcuOutput>Output\Dcu</DCC_DcuOutput><DCC_Define>A</DCC_Define>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Output\Dcu</DCC_DcuOutput><DCC_Define>A</DCC_Define>')))));
end;

procedure TOutputDirsTests.PlatformVariableIsResolved;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  // Beide lösen $(Platform) zu Win32 auf: derselbe Ordner; verschiedene Plattformen ergäben verschiedene.
  mFindings := Run(Proj('Server.dpr', '<DCC_DcuOutput>Output\$(Platform)\Dcu</DCC_DcuOutput>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Output\$(Platform)\Dcu</DCC_DcuOutput><DCC_Define>X</DCC_Define>'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('C:\Work\Grp\Output\Win32\Dcu', mFindings[0].Target);
  mFindings := Run(Proj('Server.dpr', '<DCC_DcuOutput>Output\$(Platform)\Dcu</DCC_DcuOutput>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Output\$(Platform)\Dcu</DCC_DcuOutput><DCC_Define>X</DCC_Define>', 'Win64'));
  Assert.AreEqual(0, Integer(Length(mFindings)));
end;

procedure TOutputDirsTests.DifferentFoldersAreNotReported;
begin
  Assert.AreEqual(0, Integer(Length(Run(
    Proj('Server.dpr', '<DCC_DcuOutput>Output\Server</DCC_DcuOutput>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Output\Tests</DCC_DcuOutput><DCC_Define>TESTING</DCC_Define>')))));
end;

procedure TOutputDirsTests.SharedFolderWithDifferentSwitchIsReported;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  mFindings := Run(Proj('Server.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput><DCC_RangeChecking>true</DCC_RangeChecking>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput>'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Differences[0].Kind = TOutputDirDifferenceKind.Switch);
  Assert.AreEqual('DCC_RangeChecking', mFindings[0].Differences[0].Name);
  Assert.AreEqual('true', mFindings[0].Differences[0].ValueA);
  Assert.AreEqual('false', mFindings[0].Differences[0].ValueB);
end;

procedure TOutputDirsTests.SharedFolderWithDifferentPlatformIsReported;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  mFindings := Run(Proj('Server.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput>', 'Win64'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Differences[0].Kind = TOutputDirDifferenceKind.Platform);
  Assert.AreEqual('Win32', mFindings[0].Differences[0].ValueA);
  Assert.AreEqual('Win64', mFindings[0].Differences[0].ValueB);
end;

procedure TOutputDirsTests.SameExecutableOfTwoProjectsIsReported;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  mFindings := Run(Proj('App.dpr', '<DCC_ExeOutput>Bin</DCC_ExeOutput>'),
    Proj('App.dpr', '<DCC_ExeOutput>Bin</DCC_ExeOutput>'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TOutputDirKind.SharedFile);
  Assert.AreEqual('C:\Work\Grp\Bin\App.exe', mFindings[0].Target);
end;

procedure TOutputDirsTests.SamePackageFilesOfTwoProjectsAreReported;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  mFindings := Run(
    Proj('Core.dpk', '<DCC_BplOutput>Bpl</DCC_BplOutput><DCC_DcpOutput>Dcp</DCC_DcpOutput>'),
    Proj('Core.dpk', '<DCC_BplOutput>Bpl</DCC_BplOutput><DCC_DcpOutput>Dcp</DCC_DcpOutput>'));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('C:\Work\Grp\Bpl\Core.bpl', mFindings[0].Target);
  Assert.AreEqual('C:\Work\Grp\Dcp\Core.dcp', mFindings[1].Target);
end;

procedure TOutputDirsTests.DifferentExecutablesAreNotReported;
begin
  Assert.AreEqual(0, Integer(Length(Run(Proj('Server.dpr', '<DCC_ExeOutput>Bin</DCC_ExeOutput>'),
    Proj('Tests.dpr', '<DCC_ExeOutput>Bin</DCC_ExeOutput>')))));
end;

procedure TOutputDirsTests.UnreadableProjectIsSkipped;
begin
  Assert.AreEqual(0, Integer(Length(Run('<Project><kaputt', Proj('Tests.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput>')))));
end;

procedure TOutputDirsTests.OneFindingPerProjectPairAndFolder;
begin
  // Zwei Unterschiede (Symbol und Schalter) ergeben einen Befund mit zwei Unterschieden.
  Assert.AreEqual(1, Integer(Length(Run(
    Proj('Server.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput><DCC_Define>T</DCC_Define>' +
    '<DCC_Optimize>false</DCC_Optimize><DCC_RangeChecking>true</DCC_RangeChecking>')))));
end;

procedure TOutputDirsTests.DifferentAssertionsAreReported;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  mFindings := Run(Proj('Server.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput>' +
    '<DCC_AssertionsAtRuntime>false</DCC_AssertionsAtRuntime>'),
    Proj('Tests.dpr', '<DCC_DcuOutput>Dcu</DCC_DcuOutput>'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('DCC_AssertionsAtRuntime', mFindings[0].Differences[0].Name);
end;

procedure TOutputDirsTests.LibraryWritesADll;
var
  mFindings: TArray<TOutputDirFinding>;
begin
  mFindings := Run(Proj('App.dpr', '<DCC_ExeOutput>Bin</DCC_ExeOutput>'),
    Proj('App.dpr', '<DCC_ExeOutput>Bin</DCC_ExeOutput>'), '{ Kopf: program } library App;'#10'begin end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('C:\Work\Grp\Bin\App.dll', mFindings[0].Target);
end;

end.
