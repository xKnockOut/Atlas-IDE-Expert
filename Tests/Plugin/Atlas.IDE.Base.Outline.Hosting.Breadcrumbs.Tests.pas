unit Atlas.IDE.Base.Outline.Hosting.Breadcrumbs.Tests;

// Brotkrumen ohne IDE: melden ihren Bedarf an Metriken an, solange die Leiste an ist, und mit Abschalten oder
// Freigabe wieder ab.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Outline.Hosting.Breadcrumbs;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TBreadcrumbsServiceTests = class
  private
    FBefore: TAtlasSettingsSource;
    FBreadcrumbs: TAtlasIdeBreadcrumbs;
    /// <summary>Meldungen zum Bedarf: „+“ an, „-“ ab.</summary>
    FWants: string;
    /// <summary>Schaltet die Leiste für den Test; Karte und Interface-Marke sind an.</summary>
    procedure UseBreadcrumbs(AEnabled: Boolean);
    /// <summary>Brotkrumen mit einem Haken, der den Bedarf notiert.</summary>
    procedure NewBreadcrumbs;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FreeReleasesTheMetrics;
    [Test]
    procedure SettingSwitchesTheBar;
    [Test]
    procedure SwitchedOffNeverAsksForMetrics;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Outline.Hosting.CrumbMenu,
  Atlas.Tests.FixedSettings;

{ TBreadcrumbsServiceTests }

procedure TBreadcrumbsServiceTests.UseBreadcrumbs(AEnabled: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Breadcrumbs := AEnabled;
  mSettings.BreadcrumbsMetrics := True;
  mSettings.BreadcrumbsInterfaces := True;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TBreadcrumbsServiceTests.NewBreadcrumbs;
var
  mCard: TAtlasCrumbCardHooks;
begin
  mCard := Default(TAtlasCrumbCardHooks);
  mCard.WantMetrics :=
    procedure(AWanted: Boolean)
    begin
      if AWanted then
      begin
        FWants := FWants + '+';
      end
      else
      begin
        FWants := FWants + '-';
      end;
    end;
  FBreadcrumbs := TAtlasIdeBreadcrumbs.Create(Default(TAtlasCrumbMenuHooks), mCard);
end;

procedure TBreadcrumbsServiceTests.Setup;
begin
  FBefore := TAtlasSettings.Source;
  FWants := '';
end;

procedure TBreadcrumbsServiceTests.TearDown;
begin
  FreeAndNil(FBreadcrumbs);
  TAtlasSettings.Use(FBefore);
  FBefore := Default(TAtlasSettingsSource);
  FWants := '';
end;

procedure TBreadcrumbsServiceTests.FreeReleasesTheMetrics;
begin
  UseBreadcrumbs(True);
  NewBreadcrumbs;
  Assert.AreEqual('+', FWants);
  Assert.IsTrue(FBreadcrumbs.WantsInterfaces);
  FreeAndNil(FBreadcrumbs);
  Assert.AreEqual('+-', FWants);
end;

procedure TBreadcrumbsServiceTests.SettingSwitchesTheBar;
begin
  UseBreadcrumbs(True);
  NewBreadcrumbs;
  UseBreadcrumbs(False);
  FBreadcrumbs.ApplySettings;
  Assert.AreEqual('+-', FWants);
  Assert.IsFalse(FBreadcrumbs.WantsInterfaces);
  UseBreadcrumbs(True);
  FBreadcrumbs.ApplySettings;
  // Unverändert: nicht noch einmal anmelden.
  FBreadcrumbs.ApplySettings;
  Assert.AreEqual('+-+', FWants);
end;

procedure TBreadcrumbsServiceTests.SwitchedOffNeverAsksForMetrics;
begin
  UseBreadcrumbs(False);
  NewBreadcrumbs;
  FBreadcrumbs.Focus;
  FBreadcrumbs.ThemeChanged;
  FreeAndNil(FBreadcrumbs);
  Assert.AreEqual('', FWants);
end;

initialization
  TDUnitX.RegisterTestFixture(TBreadcrumbsServiceTests);

end.
