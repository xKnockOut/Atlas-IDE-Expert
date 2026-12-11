unit Adapters.Lsp.CompanionFiles.Tests;

// Tests für die Suche nach Begleitdateien von „Unit aufteilen“ (#3851) auf einem echten Ordnerbaum.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspCompanionFilesTests = class
  private
    FRoot: string;
    procedure Write(const ARelative: string);
    function Names(const AFiles: TArray<string>): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsProjectListAndDocFilesBelowTheGitRoot;
    [Test]
    procedure SkipsBuildOutputAndToolFolders;
    [Test]
    procedure SkipsSourceFilesAndChangelogs;
    [Test]
    procedure WithoutGitRootSearchesNextToTheFile;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Adapters.Lsp.CompanionFiles;

procedure TLspCompanionFilesTests.SetUp;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'atlas-companions-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FRoot);
end;

procedure TLspCompanionFilesTests.TearDown;
begin
  if (FRoot <> '') and TDirectory.Exists(FRoot) then
  begin
    TDirectory.Delete(FRoot, True);
  end;
  FRoot := '';
end;

procedure TLspCompanionFilesTests.Write(const ARelative: string);
var
  mFile: string;
begin
  mFile := TPath.Combine(FRoot, StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]));
  TDirectory.CreateDirectory(ExtractFilePath(mFile));
  TFile.WriteAllText(mFile, 'Lager');
end;

function TLspCompanionFilesTests.Names(const AFiles: TArray<string>): string;
var
  mFile: string;
begin
  Result := '|';
  for mFile in AFiles do
  begin
    Result := Result + StringReplace(Copy(mFile, Length(FRoot) + 2, MaxInt), PathDelim, '/', [rfReplaceAll]) + '|';
  end;
end;

procedure TLspCompanionFilesTests.FindsProjectListAndDocFilesBelowTheGitRoot;
var
  mNames: string;
begin
  TDirectory.CreateDirectory(TPath.Combine(FRoot, '.git'));
  Write('Src/Lager.pas');
  Write('Tests/Tests.dpr');
  Write('Tests/Tests.dproj');
  Write('Tools/Liste.txt');
  Write('docs/Architektur.md');
  mNames := Names(TLspCompanionFiles.Find(TPath.Combine(FRoot, 'Src' + PathDelim + 'Lager.pas')));
  Assert.AreEqual('|Tests/Tests.dpr|Tests/Tests.dproj|Tools/Liste.txt|docs/Architektur.md|', mNames);
end;

procedure TLspCompanionFilesTests.SkipsBuildOutputAndToolFolders;
var
  mNames: string;
begin
  TDirectory.CreateDirectory(TPath.Combine(FRoot, '.git'));
  Write('Src/Lager.pas');
  Write('Output/Linux64/x.txt');
  Write('node_modules/y/readme.md');
  Write('Win64/Debug/z.dproj');
  Write('Doku/a.md');
  mNames := Names(TLspCompanionFiles.Find(TPath.Combine(FRoot, 'Src' + PathDelim + 'Lager.pas')));
  Assert.AreEqual('|Doku/a.md|', mNames);
end;

procedure TLspCompanionFilesTests.SkipsSourceFilesAndChangelogs;
var
  mNames: string;
begin
  TDirectory.CreateDirectory(TPath.Combine(FRoot, '.git'));
  Write('Src/Lager.pas');
  Write('Src/Andere.pas');
  Write('CHANGELOG.md');
  Write('changelog.d/eintrag.md');
  Write('README.md');
  mNames := Names(TLspCompanionFiles.Find(TPath.Combine(FRoot, 'Src' + PathDelim + 'Lager.pas')));
  Assert.AreEqual('|README.md|', mNames);
end;

procedure TLspCompanionFilesTests.WithoutGitRootSearchesNextToTheFile;
var
  mNames: string;
begin
  Write('Src/Lager.pas');
  Write('Src/Liste.txt');
  Write('Anderswo/b.txt');
  mNames := Names(TLspCompanionFiles.Find(TPath.Combine(FRoot, 'Src' + PathDelim + 'Lager.pas')));
  Assert.AreEqual('|Src/Liste.txt|', mNames);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCompanionFilesTests);

end.
