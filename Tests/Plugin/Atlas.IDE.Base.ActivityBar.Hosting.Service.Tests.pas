unit Atlas.IDE.Base.ActivityBar.Hosting.Service.Tests;

// Gastgeber der Aktivitätsleisten (#3055) ohne IDE: hört ab dem Anlegen auf die Registry, meldet sich mit der
// Freigabe ab; ToggleSetting schaltet nur die gespeicherte Einstellung um.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.ActivityBar.Hosting.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TActivityBarServiceTests = class
  private
    FBefore: TAtlasSettingsSource;
    FBars: TAtlasActivityBars;
    FSubscribed: Integer;
    FRevoked: Integer;
    FRead: Integer;
    /// <summary>Zählt An- und Abmeldungen an der Registry.</summary>
    function Subscribe(const AOnChange: TAtlasRegistryChangeProc): IAtlasRegistration;
    /// <summary>Keine Einträge; zählt die Fragen.</summary>
    function Items: TArray<IInterface>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListensUntilFreed;
    [Test]
    procedure SwitchedOffReadsNothing;
    [Test]
    procedure ToggleChangesOnlyTheSetting;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.CountedRegistration,
  Atlas.Tests.FixedSettings;

{ TActivityBarServiceTests }

function TActivityBarServiceTests.Subscribe(const AOnChange: TAtlasRegistryChangeProc): IAtlasRegistration;
begin
  Inc(FSubscribed);
  Result := TCountedRegistration.New(
    procedure
    begin
      Inc(FRevoked);
    end);
end;

function TActivityBarServiceTests.Items: TArray<IInterface>;
begin
  Inc(FRead);
  Result := nil;
end;

procedure TActivityBarServiceTests.Setup;
var
  mHooks: TAtlasActivityBarHooks;
  mSettings: TAtlasPluginSettings;
begin
  FBefore := TAtlasSettings.Source;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.ActivityBar := False;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  FSubscribed := 0;
  FRevoked := 0;
  FRead := 0;
  mHooks := Default(TAtlasActivityBarHooks);
  mHooks.Items := Items;
  mHooks.Subscribe := Subscribe;
  FBars := TAtlasActivityBars.Create(mHooks);
end;

procedure TActivityBarServiceTests.TearDown;
begin
  FreeAndNil(FBars);
  TAtlasSettings.Use(FBefore);
  FBefore := Default(TAtlasSettingsSource);
end;

procedure TActivityBarServiceTests.ListensUntilFreed;
begin
  Assert.AreEqual(1, FSubscribed);
  Assert.AreEqual(0, FRevoked);
  FreeAndNil(FBars);
  Assert.AreEqual(1, FRevoked);
end;

procedure TActivityBarServiceTests.SwitchedOffReadsNothing;
begin
  FBars.ApplySettings;
  Assert.AreEqual(0, FRead);
end;

procedure TActivityBarServiceTests.ToggleChangesOnlyTheSetting;
begin
  TAtlasActivityBars.ToggleSetting;
  Assert.IsTrue(TAtlasSettings.Stored.ActivityBar);
  // Die Leisten folgen erst mit ApplySettings (Komposition).
  Assert.AreEqual(0, FRead);
  TAtlasActivityBars.ToggleSetting;
  Assert.IsFalse(TAtlasSettings.Stored.ActivityBar);
end;

initialization
  TDUnitX.RegisterTestFixture(TActivityBarServiceTests);

end.
