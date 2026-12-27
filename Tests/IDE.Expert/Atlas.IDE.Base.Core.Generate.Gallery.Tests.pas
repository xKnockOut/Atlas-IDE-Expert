unit Atlas.IDE.Base.Core.Generate.Gallery.Tests;

// Kategorie Atlas der Objektgalerie (#1821): ohne Install tut der Ablauf nichts; mit Install meldet er die
// Assistenten der laufenden Module über die hereingereichte IDE an, folgt der Registry und der Einstellung
// generate.galleryWizards und führt einen Assistenten über die Id seines Befehls aus.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TAtlasIdeGalleryTests = class
  public
    [Test]
    procedure NotInstalledAtStart;
    [Test]
    procedure RefreshWithoutInstallDoesNothing;
    [Test]
    procedure UninstallWithoutInstallDoesNothing;
  end;

  /// <summary>Install mit einer nachgebildeten Galerie und einem Modul in der Registry von Base.</summary>
  [TestFixture]
  TAtlasIdeGalleryInstalledTests = class
  private
    FPrevious: TAtlasSettingsSource;
    procedure RegisterGalleryModule;
    procedure UnregisterGalleryModule;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Install meldet den Assistenten des Moduls an; Refresh ohne Änderung meldet nicht neu an.</summary>
    [Test]
    procedure InstallAddsWizardOfRunningModule;
    /// <summary>Der Assistent führt den Befehl über seine Id aus; ein unbekannter Befehl tut nichts.</summary>
    [Test]
    procedure WizardRunsCommandOfModule;
    /// <summary>Geht das Modul, fallen die Assistenten und die Kategorie weg; der Assistent erreicht es nicht mehr.
    /// </summary>
    [Test]
    procedure UnregisteredModuleRemovesWizardsAndCategory;
    /// <summary>Ein später angemeldetes Modul bringt seinen Assistenten mit.</summary>
    [Test]
    procedure ModuleAddedLaterBringsWizard;
    /// <summary>generate.galleryWizards aus: keine Assistenten und keine Kategorie.</summary>
    [Test]
    procedure SettingOffRemovesWizardsAndCategory;
    /// <summary>Meldet die IDE weniger Assistenten an als verlangt, versucht Refresh es erneut.</summary>
    [Test]
    procedure RefreshRetriesWhenIdeAddedFewer;
    /// <summary>Uninstall meldet ab, löscht die Kategorie und hört nicht mehr auf die Registry.</summary>
    [Test]
    procedure UninstallRemovesAndStopsListening;
    /// <summary>Ein zweites Install ändert nichts; ohne Add der IDE wird nichts angemeldet.</summary>
    [Test]
    procedure SecondInstallAndIdeWithoutAddChangeNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Generate.GalleryItems,
  Atlas.IDE.Base.Core.Generate.Gallery,
  Atlas.Tests.FixedSettings;

const
  cModuleId = 'atlas.gallerytest';
  cCommandId = 'GalleryTest.New';

type
  /// <summary>Nachgebildete Galerie der IDE: zählt Anmelden, Abmelden und Löschen der Kategorie.</summary>
  TFakeGallery = class
  public
    Items: TArray<TAtlasGalleryItem>;
    Run: TProc<string>;
    AddCount: Integer;
    RemoveCount: Integer;
    DeleteCount: Integer;
    /// <summary>So viele Assistenten weniger meldet Add als angemeldet.</summary>
    Missing: Integer;
    function Ide: TAtlasGalleryIde;
  end;

  TGalleryModule = class(TInterfacedObject, IAtlasModule)
  public
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

  TGallerySource = class(TInterfacedObject, IAtlasCommandSource, IAtlasMenuSource)
  public
    function Commands: TArray<TAtlasModuleCommand>;
    function MenuEntries: TArray<TAtlasMenuEntry>;
  end;

var
  GFake: TFakeGallery;
  GRuns: Integer;
  GRegistered: Boolean;

{ TFakeGallery }

function TFakeGallery.Ide: TAtlasGalleryIde;
var
  mSelf: TFakeGallery;
begin
  mSelf := Self;
  Result := Default(TAtlasGalleryIde);
  Result.Add :=
    function(const AItems: TArray<TAtlasGalleryItem>; const ARun: TProc<string>): Integer
    begin
      Inc(mSelf.AddCount);
      mSelf.Items := AItems;
      mSelf.Run := ARun;
      Result := Length(AItems) - mSelf.Missing;
    end;
  Result.RemoveWizards :=
    procedure
    begin
      Inc(mSelf.RemoveCount);
      mSelf.Items := nil;
    end;
  Result.DeleteCategory :=
    procedure
    begin
      Inc(mSelf.DeleteCount);
    end;
end;

{ TGalleryModule }

function TGalleryModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := cModuleId;
end;

procedure TGalleryModule.Start;
begin
end;

procedure TGalleryModule.Stop;
begin
end;

function TGalleryModule.IsActive: Boolean;
begin
  Result := True;
end;

{ TGallerySource }

function TGallerySource.Commands: TArray<TAtlasModuleCommand>;
var
  mCommand: TAtlasModuleCommand;
begin
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := cCommandId;
  mCommand.Caption := 'Neue Testunit';
  mCommand.Description := 'Legt eine Testunit an';
  mCommand.Run :=
    procedure
    begin
      Inc(GRuns);
    end;
  Result := [mCommand];
end;

function TGallerySource.MenuEntries: TArray<TAtlasMenuEntry>;
var
  mEntry: TAtlasMenuEntry;
begin
  mEntry := Default(TAtlasMenuEntry);
  mEntry.CommandId := cCommandId;
  mEntry.Place := TAtlasMenuPlace.Gallery;
  Result := [mEntry];
end;

{ TAtlasIdeGalleryTests }

procedure TAtlasIdeGalleryTests.NotInstalledAtStart;
begin
  Assert.IsFalse(TAtlasIdeGallery.Installed);
end;

procedure TAtlasIdeGalleryTests.RefreshWithoutInstallDoesNothing;
begin
  TAtlasIdeGallery.Refresh;
  Assert.IsFalse(TAtlasIdeGallery.Installed);
end;

procedure TAtlasIdeGalleryTests.UninstallWithoutInstallDoesNothing;
begin
  TAtlasIdeGallery.Uninstall;
  Assert.IsFalse(TAtlasIdeGallery.Installed);
end;

{ TAtlasIdeGalleryInstalledTests }

procedure TAtlasIdeGalleryInstalledTests.RegisterGalleryModule;
var
  mScope: IAtlasModuleScope;
  mSource: IInterface;
begin
  mScope := AtlasModuleRegistry.RegisterModule(TGalleryModule.Create as IAtlasModule);
  GRegistered := True;
  mSource := TGallerySource.Create;
  mScope.Provide(IAtlasCommandSource, mSource);
  mScope.Provide(IAtlasMenuSource, mSource);
end;

procedure TAtlasIdeGalleryInstalledTests.UnregisterGalleryModule;
begin
  if GRegistered then
  begin
    GRegistered := False;
    AtlasModuleRegistry.UnregisterModule(cModuleId);
    // Die Registry merkt sich abgemeldete Module sonst für die ganze Sitzung.
    AtlasModuleRegistry.ForgetModule(cModuleId);
  end;
end;

procedure TAtlasIdeGalleryInstalledTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  GFake := TFakeGallery.Create;
  GRuns := 0;
end;

procedure TAtlasIdeGalleryInstalledTests.TearDown;
begin
  TAtlasIdeGallery.Uninstall;
  UnregisterGalleryModule;
  FreeAndNil(GFake);
  TAtlasSettings.Use(FPrevious);
end;

procedure TAtlasIdeGalleryInstalledTests.InstallAddsWizardOfRunningModule;
begin
  RegisterGalleryModule;
  TAtlasIdeGallery.Install(GFake.Ide);
  Assert.IsTrue(TAtlasIdeGallery.Installed);
  Assert.AreEqual(1, GFake.AddCount);
  Assert.AreEqual(1, Integer(Length(GFake.Items)));
  Assert.AreEqual(cCommandId, GFake.Items[0].CommandId);
  Assert.AreEqual('Neue Testunit', GFake.Items[0].Caption);
  Assert.AreEqual('Legt eine Testunit an', GFake.Items[0].Comment);
  Assert.AreEqual(0, GFake.DeleteCount, 'Kategorie bleibt');
  TAtlasIdeGallery.Refresh;
  Assert.AreEqual(1, GFake.AddCount, 'gleiche Liste: nicht neu anmelden');
  Assert.AreEqual(1, GFake.RemoveCount, 'nur vor dem ersten Anmelden abgemeldet');
end;

procedure TAtlasIdeGalleryInstalledTests.WizardRunsCommandOfModule;
begin
  RegisterGalleryModule;
  TAtlasIdeGallery.Install(GFake.Ide);
  Assert.IsTrue(Assigned(GFake.Run));
  GFake.Run(cCommandId);
  Assert.AreEqual(1, GRuns);
  GFake.Run('GalleryTest.Unknown');
  Assert.AreEqual(1, GRuns, 'unbekannter Befehl');
end;

procedure TAtlasIdeGalleryInstalledTests.UnregisteredModuleRemovesWizardsAndCategory;
var
  mRun: TProc<string>;
begin
  RegisterGalleryModule;
  TAtlasIdeGallery.Install(GFake.Ide);
  mRun := GFake.Run;
  UnregisterGalleryModule;
  Assert.IsTrue(GFake.RemoveCount >= 1, 'Assistenten abgemeldet');
  Assert.AreEqual(1, GFake.DeleteCount, 'Kategorie gelöscht');
  Assert.AreEqual(0, Integer(Length(GFake.Items)));
  mRun(cCommandId);
  Assert.AreEqual(0, GRuns, 'Modul abgemeldet: Befehl nicht mehr erreichbar');
end;

procedure TAtlasIdeGalleryInstalledTests.ModuleAddedLaterBringsWizard;
begin
  TAtlasIdeGallery.Install(GFake.Ide);
  Assert.AreEqual(0, GFake.AddCount, 'ohne Module nichts anzumelden');
  Assert.AreEqual(0, GFake.DeleteCount, 'unverändert leer');
  RegisterGalleryModule;
  Assert.IsTrue(GFake.AddCount >= 1);
  Assert.AreEqual(1, Integer(Length(GFake.Items)));
  Assert.AreEqual(cCommandId, GFake.Items[0].CommandId);
end;

procedure TAtlasIdeGalleryInstalledTests.SettingOffRemovesWizardsAndCategory;
var
  mSettings: TAtlasPluginSettings;
begin
  RegisterGalleryModule;
  TAtlasIdeGallery.Install(GFake.Ide);
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.GalleryWizards := False;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  TAtlasIdeGallery.Refresh;
  Assert.AreEqual(2, GFake.RemoveCount);
  Assert.AreEqual(1, GFake.DeleteCount);
  Assert.AreEqual(0, Integer(Length(GFake.Items)));
  TAtlasIdeGallery.Refresh;
  Assert.AreEqual(2, GFake.RemoveCount, 'bleibt aus: nichts mehr zu tun');
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  TAtlasIdeGallery.Refresh;
  Assert.AreEqual(2, GFake.AddCount, 'wieder an');
  Assert.AreEqual(1, Integer(Length(GFake.Items)));
end;

procedure TAtlasIdeGalleryInstalledTests.RefreshRetriesWhenIdeAddedFewer;
begin
  RegisterGalleryModule;
  GFake.Missing := 1;
  TAtlasIdeGallery.Install(GFake.Ide);
  Assert.AreEqual(1, GFake.AddCount);
  GFake.Missing := 0;
  TAtlasIdeGallery.Refresh;
  Assert.AreEqual(2, GFake.AddCount, 'zu wenige angemeldet: erneut');
  Assert.AreEqual(2, GFake.RemoveCount, 'vorher abgemeldet');
  TAtlasIdeGallery.Refresh;
  Assert.AreEqual(2, GFake.AddCount, 'jetzt vollständig');
end;

procedure TAtlasIdeGalleryInstalledTests.UninstallRemovesAndStopsListening;
var
  mRun: TProc<string>;
begin
  RegisterGalleryModule;
  TAtlasIdeGallery.Install(GFake.Ide);
  mRun := GFake.Run;
  TAtlasIdeGallery.Uninstall;
  Assert.IsFalse(TAtlasIdeGallery.Installed);
  Assert.AreEqual(2, GFake.RemoveCount);
  Assert.AreEqual(0, Integer(Length(GFake.Items)));
  Assert.AreEqual(1, GFake.DeleteCount);
  mRun(cCommandId);
  Assert.AreEqual(0, GRuns, 'nach Uninstall läuft kein Befehl');
  UnregisterGalleryModule;
  RegisterGalleryModule;
  Assert.AreEqual(1, GFake.AddCount, 'hört nicht mehr auf die Registry');
end;

procedure TAtlasIdeGalleryInstalledTests.SecondInstallAndIdeWithoutAddChangeNothing;
var
  mOther: TFakeGallery;
begin
  RegisterGalleryModule;
  TAtlasIdeGallery.Install(Default(TAtlasGalleryIde));
  Assert.IsTrue(TAtlasIdeGallery.Installed, 'auch ohne IDE');
  mOther := TFakeGallery.Create;
  try
    TAtlasIdeGallery.Install(mOther.Ide);
    Assert.AreEqual(0, mOther.AddCount, 'zweites Install ohne Wirkung');
    TAtlasIdeGallery.Uninstall;
    Assert.AreEqual(0, mOther.DeleteCount, 'erste IDE gilt');
  finally
    mOther.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeGalleryTests);
  TDUnitX.RegisterTestFixture(TAtlasIdeGalleryInstalledTests);

end.
