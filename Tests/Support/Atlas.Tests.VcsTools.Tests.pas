/// <summary>Tests der Testhilfe für die Fundorte von git und svn.</summary>
unit Atlas.Tests.VcsTools.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Nach Restore gilt wieder der Fund von Keep.</summary>
  [TestFixture]
  TKeptVcsToolsTests = class
  public
    /// <summary>Ein eigener Pfad verdrängt den Fund nur bis Restore; gemerkt ist danach derselbe Text, nicht ein neu
    /// gesuchter (#4700).</summary>
    [Test]
    procedure RestoreBringsBackTheSameFind;
  end;

  /// <summary>Zählung der Tests ohne git oder svn (#4340).</summary>
  [TestFixture]
  TMissingVcsToolsTests = class
  public
    /// <summary>Je Werkzeug die Zahl der Tests und ihre Testunits; ohne Fehlen nichts.</summary>
    [Test]
    procedure SummaryNamesToolsAndUnits;
    /// <summary>Verlangt die Umgebung das Werkzeug, scheitert der Test und nennt die Variable.</summary>
    [Test]
    procedure RequiredToolFailsTheTest;
    /// <summary>svn allein genügt nicht: Die Tests legen ihre Ablage mit svnadmin an.</summary>
    [Test]
    procedure SvnAdminLiesBesideSvn;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.Tests.VcsTools;

{ TKeptVcsToolsTests }

procedure TKeptVcsToolsTests.RestoreBringsBackTheSameFind;
var
  mOuter, mInner: TKeptVcsTools;
begin
  mOuter.Keep;
  try
    TAtlasVcsTools.Preset(TAtlasVcsKind.Git, 'gemerkt/git');
    mInner.Keep;
    TAtlasVcsTools.Configure(TAtlasVcsKind.Git, 'eigenes/git');
    Assert.AreNotEqual('gemerkt/git', TAtlasVcsTools.Find(TAtlasVcsKind.Git), 'eigener Pfad');
    mInner.Restore;
    Assert.AreEqual('', TAtlasVcsTools.Configured(TAtlasVcsKind.Git));
    Assert.AreEqual('gemerkt/git', TAtlasVcsTools.Find(TAtlasVcsKind.Git), 'nicht neu gesucht');
  finally
    mOuter.Restore;
  end;
end;

{ TMissingVcsToolsTests }

procedure TMissingVcsToolsTests.SummaryNamesToolsAndUnits;
var
  mMissing: TMissingVcsTools;
begin
  mMissing := Default(TMissingVcsTools);
  Assert.AreEqual('', mMissing.Summary);
  mMissing.Miss(TAtlasVcsKind.Svn, 'Eins.Tests', False);
  mMissing.Miss(TAtlasVcsKind.Git, 'Eins.Tests', False);
  mMissing.Miss(TAtlasVcsKind.Git, 'Zwei.Tests', False);
  mMissing.Miss(TAtlasVcsKind.Git, 'Eins.Tests', False);
  Assert.AreEqual(
    '3 Test(s) ohne Prüfung, git fehlt:' + sLineBreak + '  Eins.Tests: 2' + sLineBreak + '  Zwei.Tests: 1' +
    sLineBreak + '1 Test(s) ohne Prüfung, svn fehlt:' + sLineBreak + '  Eins.Tests: 1' + sLineBreak,
    mMissing.Summary);
end;

procedure TMissingVcsToolsTests.RequiredToolFailsTheTest;
var
  mMissing: TMissingVcsTools;
  mMessage: string;
begin
  mMissing := Default(TMissingVcsTools);
  mMessage := '';
  try
    mMissing.Miss(TAtlasVcsKind.Git, 'Eins.Tests', True);
  except
    on E: Exception do
      mMessage := E.Message;
  end;
  Assert.Contains(mMessage, 'ATLAS_TESTS_REQUIRE_GIT');
  Assert.AreEqual('', mMissing.Summary, 'gescheitert, nicht ausgelassen');
end;

procedure TMissingVcsToolsTests.SvnAdminLiesBesideSvn;
var
  mFolder: string;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-SvnAdmin-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(mFolder);
  try
    Assert.AreEqual('', TNeededVcsTools.SvnAdminOf(''));
    Assert.AreEqual('', TNeededVcsTools.SvnAdminOf(TPath.Combine(mFolder, 'svn.exe')));
    TFile.WriteAllText(TPath.Combine(mFolder, 'svnadmin.exe'), '');
    Assert.AreEqual(TPath.Combine(mFolder, 'svnadmin.exe'),
      TNeededVcsTools.SvnAdminOf(TPath.Combine(mFolder, 'svn.exe')));
  finally
    TTestTempFolder.Remove(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TKeptVcsToolsTests);
  TDUnitX.RegisterTestFixture(TMissingVcsToolsTests);

end.
