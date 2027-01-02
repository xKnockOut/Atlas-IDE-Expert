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

implementation

uses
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

initialization
  TDUnitX.RegisterTestFixture(TKeptVcsToolsTests);

end.
