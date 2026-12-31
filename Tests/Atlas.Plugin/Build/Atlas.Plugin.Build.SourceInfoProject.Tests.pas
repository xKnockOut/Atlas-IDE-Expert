unit Atlas.Plugin.Build.SourceInfoProject.Tests;

// Tests der Angaben zum Quelltextstand (build.sourceInfo, #2628) aus der atlas.json des Projekts: welche Schlüssel
// gelesen werden, dass nur gesetzte Schlüssel die persönlichen Einstellungen überdecken und kaputte Dateien nichts
// ändern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSourceInfoProjectTests = class
  public
    [Test]
    procedure ReadsAllKeys;
    [Test]
    procedure OnlyPresentKeysOverride;
    [Test]
    procedure WrongTypesAndBrokenFilesChangeNothing;
    [Test]
    procedure CommentsInTheFileAreAllowed;
    [Test]
    procedure ParsesTheIncludeFile;
    [Test]
    procedure IncludeWithoutConstantsIsNotFound;
    [Test]
    procedure IncludeFileIsFoundNextToTheProjectAndOverriddenByAtlasJson;
    /// <summary>Dateien ohne UTF-8 (Windows-1252) werden gelesen (#4574).</summary>
    [Test]
    procedure AnsiFilesAreRead;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Build.SourceInfoProject,
  Atlas.Text.Encoding;

procedure TAtlasSourceInfoProjectTests.ReadsAllKeys;
var
  mValues: TAtlasSourceInfoProject;
begin
  mValues := TAtlasSourceInfoProjects.FromProjectFile(
    '{"build": {"sourceInfo": {"enabled": true, "file": "Src\\Info.inc", "versionKey": "Comments",' +
    ' "incrementBuild": true}}}');
  Assert.IsTrue(mValues.HasEnabled and mValues.Enabled, 'enabled');
  Assert.IsTrue(mValues.HasFile, 'file');
  Assert.AreEqual('Src\Info.inc', mValues.FileName);
  Assert.IsTrue(mValues.HasVersionKey, 'key');
  Assert.AreEqual('Comments', mValues.VersionKey);
  Assert.IsTrue(mValues.HasIncrement and mValues.Increment, 'increment');
end;

procedure TAtlasSourceInfoProjectTests.OnlyPresentKeysOverride;
var
  mValues: TAtlasSourceInfoProject;
  mEnabled: Boolean;
  mFile: string;
begin
  mValues := TAtlasSourceInfoProjects.FromProjectFile('{"build": {"sourceInfo": {"enabled": false}}}');
  mEnabled := True;
  mFile := 'mine.inc';
  Assert.IsTrue(mValues.HasEnabled);
  Assert.IsFalse(mValues.HasFile);
  Assert.IsFalse(mValues.HasVersionKey);
  Assert.IsFalse(mValues.HasIncrement);
  mValues.ApplyEnabled(mEnabled);
  mValues.ApplyFile(mFile);
  Assert.IsFalse(mEnabled, 'enabled by project');
  Assert.AreEqual('mine.inc', mFile, 'file stays personal');
end;

procedure TAtlasSourceInfoProjectTests.WrongTypesAndBrokenFilesChangeNothing;
var
  mValues: TAtlasSourceInfoProject;
begin
  mValues := TAtlasSourceInfoProjects.FromProjectFile('{"build": {"sourceInfo": {"enabled": "yes", "file": true}}}');
  Assert.IsFalse(mValues.HasEnabled, 'enabled');
  Assert.IsFalse(mValues.HasFile, 'file');
  Assert.IsFalse(TAtlasSourceInfoProjects.FromProjectFile('{kaputt').HasEnabled, 'broken');
  Assert.IsFalse(TAtlasSourceInfoProjects.FromProjectFile('').HasEnabled, 'empty');
  Assert.IsFalse(TAtlasSourceInfoProjects.FromProjectFile('{"build": {"sourceInfo": true}}').HasEnabled, 'bool');
end;

procedure TAtlasSourceInfoProjectTests.CommentsInTheFileAreAllowed;
begin
  Assert.IsTrue(TAtlasSourceInfoProjects.FromProjectFile(
    '{ // Team' + #10 + '"build": {"sourceInfo": {"enabled": true}}}').Enabled);
end;

const
  cInclude =
    '// Erzeugt von Atlas' + #13#10 + 'const' + #13#10 + '  cBuildVcs = ''git'';' + #13#10 +
    '  cBuildCommit = ''abc1234'';' + #13#10 + '  cBuildBranch = ''it''''s'';' + #13#10 +
    '  cBuildDirty = True;' + #13#10 + '  cBuildDate = ''2026-12-09T08:00:00Z'';' + #13#10 +
    '  cBuildConfig = ''Release'';' + #13#10 + '  cBuildPlatform = ''Win64'';' + #13#10;

procedure TAtlasSourceInfoProjectTests.ParsesTheIncludeFile;
var
  mValues: TAtlasSourceInfoInclude;
begin
  mValues := TAtlasSourceInfoProjects.ParseInclude(cInclude);
  Assert.IsTrue(mValues.Found);
  Assert.AreEqual('git', mValues.Vcs);
  Assert.AreEqual('abc1234', mValues.Commit);
  Assert.AreEqual('it''s', mValues.Branch);
  Assert.IsTrue(mValues.Dirty);
  Assert.AreEqual('2026-12-09T08:00:00Z', mValues.Date);
  Assert.AreEqual('Release', mValues.Configuration);
  Assert.AreEqual('Win64', mValues.Platform);
end;

procedure TAtlasSourceInfoProjectTests.IncludeWithoutConstantsIsNotFound;
begin
  Assert.IsFalse(TAtlasSourceInfoProjects.ParseInclude('const x = 1;').Found);
  Assert.IsFalse(TAtlasSourceInfoProjects.ParseInclude('').Found);
end;

procedure TAtlasSourceInfoProjectTests.IncludeFileIsFoundNextToTheProjectAndOverriddenByAtlasJson;
var
  mFolder: string;
  mProject: string;
begin
  mFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath, 'atlas-srcinfo-' + TGUID.NewGuid.ToString));
  ForceDirectories(mFolder);
  try
    mProject := mFolder + 'App.dproj';
    Assert.IsFalse(TAtlasSourceInfoProjects.ReadInclude(mProject, '').Found, 'keine Datei');
    TFile.WriteAllText(mFolder + 'App.BuildInfo.inc', cInclude);
    Assert.AreEqual('abc1234', TAtlasSourceInfoProjects.ReadInclude(mProject, '').Commit, 'Vorgabe');
    TFile.WriteAllText(mFolder + 'Other.inc', StringReplace(cInclude, 'abc1234', 'def5678', []));
    Assert.AreEqual('def5678', TAtlasSourceInfoProjects.ReadInclude(mProject, 'Other.inc').Commit, 'persönlich');
    TFile.WriteAllText(mFolder + 'atlas.json', '{"build": {"sourceInfo": {"file": "App.BuildInfo.inc"}}}');
    Assert.AreEqual('abc1234', TAtlasSourceInfoProjects.ReadInclude(mProject, 'Other.inc').Commit, 'atlas.json');
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TAtlasSourceInfoProjectTests.AnsiFilesAreRead;
var
  mFolder: string;
  mJson: string;
begin
  mFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath, 'atlas-srcinfo-' + TGUID.NewGuid.ToString));
  ForceDirectories(mFolder);
  try
    TFile.WriteAllText(mFolder + 'Prüf.inc', cInclude);
    mJson := '{"build": {"sourceInfo": {"file": "Prüf.inc"}}}';
    TFile.WriteAllBytes(mFolder + 'atlas.json', TTextEncodingProbe.EncodeCp1252(mJson));
    Assert.AreEqual('abc1234', TAtlasSourceInfoProjects.ReadInclude(mFolder + 'App.dproj', '').Commit);
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

end.
