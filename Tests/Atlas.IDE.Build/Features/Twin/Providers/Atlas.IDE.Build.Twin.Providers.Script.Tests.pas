unit Atlas.IDE.Build.Twin.Providers.Script.Tests;

// Suche nach Build-Ide.ps1 (#2303) in einem Ordner im Temp-Verzeichnis.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Twin.Contract.Process;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinScriptTests = class
  private
    FFolder: string;
    FScript: IAtlasTwinScript;
    /// <summary>Legt ARelative unter dem Testordner an und liefert den Pfad.</summary>
    function Put(const ARelative: string): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SettingWinsIfItsFileExists;
    [Test]
    procedure MissingSettingFallsBackToTheProject;
    [Test]
    procedure NearestFolderAboveTheProjectWins;
    [Test]
    procedure SearchEndsAfterSomeLevels;
    [Test]
    procedure WithoutProjectNothingIsFound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.Twin.Providers.Script,
  Atlas.Tests.TempFolder;

const
  cScript = 'Tools' + PathDelim + 'Build-Ide.ps1';

{ TAtlasTwinScriptTests }

procedure TAtlasTwinScriptTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-twinscript-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FScript := TAtlasTwinScript.Create;
end;

procedure TAtlasTwinScriptTests.TearDown;
begin
  FScript := nil;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function TAtlasTwinScriptTests.Put(const ARelative: string): string;
begin
  Result := TPath.Combine(FFolder, ARelative);
  ForceDirectories(ExtractFileDir(Result));
  TFile.WriteAllText(Result, '#');
end;

procedure TAtlasTwinScriptTests.SettingWinsIfItsFileExists;
var
  mOwn, mProject: string;
begin
  Put(cScript);
  mOwn := Put('Eigenes.ps1');
  mProject := Put('App.dproj');
  Assert.AreEqual(mOwn, FScript.Find(mOwn, mProject));
end;

procedure TAtlasTwinScriptTests.MissingSettingFallsBackToTheProject;
var
  mScript, mProject: string;
begin
  mScript := Put(cScript);
  mProject := Put('App.dproj');
  Assert.AreEqual(mScript, FScript.Find(TPath.Combine(FFolder, 'Fehlt.ps1'), mProject));
end;

procedure TAtlasTwinScriptTests.NearestFolderAboveTheProjectWins;
var
  mNear, mProject: string;
begin
  Put(cScript);
  mNear := Put('Source' + PathDelim + cScript);
  mProject := Put('Source' + PathDelim + 'App' + PathDelim + 'App.dproj');
  Assert.AreEqual(mNear, FScript.Find('', mProject));
end;

procedure TAtlasTwinScriptTests.SearchEndsAfterSomeLevels;
var
  mScript, mFolder, mLast, mBeyond: string;
  mLevel: Integer;
begin
  mScript := Put(cScript);
  mFolder := '';
  for mLevel := 2 to TAtlasTwinScript.cMaxFolderLevels do
  begin
    mFolder := mFolder + 'E' + PathDelim;
  end;
  mLast := Put(mFolder + 'App.dproj');
  mBeyond := Put(mFolder + 'E' + PathDelim + 'App.dproj');
  Assert.AreEqual(mScript, FScript.Find('', mLast));
  Assert.AreEqual('', FScript.Find('', mBeyond));
end;

procedure TAtlasTwinScriptTests.WithoutProjectNothingIsFound;
begin
  Assert.AreEqual('', FScript.Find('', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinScriptTests);

end.
