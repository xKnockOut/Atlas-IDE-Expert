unit Atlas.IDE.Editor.Overview.Hosting.Minimap.Tests;

// Übersichtsleiste und Minimap als Objekte ihrer Composition: anlegen und freigeben ohne IDE, und die Knöpfe des
// Hinweises, der länger lebt als die Minimap, gehen an den Besitzer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMinimapLifeTests = class
  public
    /// <summary>Anlegen, Einstellungen, Thema und Freigeben ohne Editordienste; ohne Streifen bleibt alles still.
    /// </summary>
    [Test]
    procedure MinimapLivesWithoutEditors;
    /// <summary>Dasselbe für die Übersichtsleiste.</summary>
    [Test]
    procedure RulerLivesWithoutEditors;
    /// <summary>Ohne Install (minimaler abgesicherter Start) folgt die Composition den Einstellungen; Uninstall ist
    /// mehrfach aufrufbar.</summary>
    [Test]
    procedure CompositionWorksWithoutInstall;
  end;

implementation

uses
  Atlas.IDE.Editor.Overview.Composition,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Hosting.Marks,
  Atlas.IDE.Editor.Overview.Hosting.Minimap,
  Atlas.IDE.Editor.Overview.Hosting.Ruler,
  Atlas.IDE.Editor.Overview.Providers.MinimapPlan;

{ TAtlasMinimapLifeTests }

procedure TAtlasMinimapLifeTests.MinimapLivesWithoutEditors;
var
  mPlan: IAtlasMinimapPlan;
  mMarks: TAtlasIdeOverviewMarks;
  mMinimap: TAtlasIdeMinimap;
  mHooks: TAtlasMinimapHooks;
  mCalls: Integer;
begin
  mCalls := 0;
  mHooks := Default(TAtlasMinimapHooks);
  mHooks.Refresh :=
    procedure
    begin
      Inc(mCalls);
    end;
  mPlan := TAtlasMinimapPlanProvider.Create;
  mMarks := TAtlasIdeOverviewMarks.Create(nil, nil, nil);
  try
    mMinimap := TAtlasIdeMinimap.Create(mPlan, mMarks, mHooks);
    try
      mMinimap.ApplySettings;
      mMinimap.ApplyTheme;
      mMinimap.HideIdeMinimap;
    finally
      mMinimap.Free;
    end;
  finally
    mMarks.Free;
  end;
  Assert.AreEqual(0, mCalls, 'ohne Takt meldet sich die Minimap nicht beim Besitzer');
end;

procedure TAtlasMinimapLifeTests.RulerLivesWithoutEditors;
var
  mMarks: TAtlasIdeOverviewMarks;
  mRuler: TAtlasIdeOverviewRuler;
begin
  mMarks := TAtlasIdeOverviewMarks.Create(nil, nil, nil);
  try
    mRuler := TAtlasIdeOverviewRuler.Create(mMarks);
    try
      mRuler.Reset;
      mRuler.ApplyTheme;
      Assert.IsNotNull(mRuler);
    finally
      mRuler.Free;
    end;
  finally
    mMarks.Free;
  end;
end;

procedure TAtlasMinimapLifeTests.CompositionWorksWithoutInstall;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasOverviewComposition.ThemeChanged;
      TAtlasOverviewComposition.ApplySettings;
      TAtlasOverviewComposition.ApplySettings;
      TAtlasOverviewComposition.ThemeChanged;
      TAtlasOverviewComposition.Uninstall;
      TAtlasOverviewComposition.Uninstall;
      TAtlasOverviewComposition.ThemeChanged;
    end);
end;

end.
