unit Atlas.IDE.Base.Core.Generate.Gallery.Tests;

// Kategorie Atlas der Objektgalerie (#1821): Der Ablauf meldet die
// Assistenten der laufenden Module über die hereingereichte IDE an, folgt der Registry und der Einstellung
// generate.galleryWizards und führt einen Assistenten über die Id seines Befehls aus.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Generate.Gallery;

type
  /// <summary>Ablauf mit einer nachgebildeten Galerie und einem Modul in der Registry von Base.</summary>
  [TestFixture]
  TAtlasIdeGalleryTests = class
  private
    FPrevious: TAtlasSettingsSource;
    FGallery: TAtlasIdeGallery;
    procedure RegisterGalleryModule;
    procedure UnregisterGalleryModule;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Das Anlegen meldet den Assistenten des Moduls an; Refresh ohne Änderung meldet nicht neu an.</summary>
    [Test]
    procedure CreateAddsWizardOfRunningModule;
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
    /// <summary>Die Freigabe meldet ab, löscht die Kategorie und hört nicht mehr auf die Registry.</summary>
    [Test]
    procedure FreeRemovesAndStopsListening;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.Gallery,
  Atlas.IDE.Base.Core.Generate.GalleryItems,
  Atlas.Tests.FixedSettings;

const
  cModuleId = 'atlas.gallerytest';
  cCommandId = 'GalleryTest.New';

type
  /// <summary>Nachgebildete Galerie der IDE: zählt Anmelden, Abmelden und Löschen der Kategorie.</summary>
  TFakeGallery = class(TInterfacedObject, IAtlasGalleryIde)
  public
    Items: TArray<TAtlasGalleryItem>;
    Run: TProc<string>;
    AddCount: Integer;
    RemoveCount: Integer;
    DeleteCount: Integer;
    /// <summary>So viele Assistenten weniger meldet Add als angemeldet.</summary>
    Missing: Integer;
    function Add(const AItems: TArray<TAtlasGalleryItem>; const ARun: TProc<string>): Integer;
    procedure RemoveWizards;
    procedure DeleteCategory;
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
  /// <summary>Hält GFake bis zum TearDown.</summary>
  GFakeRef: IAtlasGalleryIde;
  GRuns: Integer;
  GRegistered: Boolean;

{ TFakeGallery }

function TFakeGallery.Add(const AItems: TArray<TAtlasGalleryItem>; const ARun: TProc<string>): Integer;
begin
  Inc(AddCount);
  Items := AItems;
  Run := ARun;
  Result := Length(AItems) - Missing;
end;

procedure TFakeGallery.RemoveWizards;
begin
  Inc(RemoveCount);
  Items := nil;
end;

procedure TFakeGallery.DeleteCategory;
begin
  Inc(DeleteCount);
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

procedure TAtlasIdeGalleryTests.RegisterGalleryModule;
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

procedure TAtlasIdeGalleryTests.UnregisterGalleryModule;
begin
  if GRegistered then
  begin
    GRegistered := False;
    AtlasModuleRegistry.UnregisterModule(cModuleId);
    // Die Registry merkt sich abgemeldete Module sonst für die ganze Sitzung.
    AtlasModuleRegistry.ForgetModule(cModuleId);
  end;
end;

procedure TAtlasIdeGalleryTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  GFake := TFakeGallery.Create;
  GFakeRef := GFake;
  GRuns := 0;
end;

procedure TAtlasIdeGalleryTests.TearDown;
begin
  FreeAndNil(FGallery);
  UnregisterGalleryModule;
  GFake := nil;
  GFakeRef := nil;
  TAtlasSettings.Use(FPrevious);
end;

procedure TAtlasIdeGalleryTests.CreateAddsWizardOfRunningModule;
begin
  RegisterGalleryModule;
  FGallery := TAtlasIdeGallery.Create(GFake);
  Assert.AreEqual(1, GFake.AddCount);
  Assert.AreEqual(1, Integer(Length(GFake.Items)));
  Assert.AreEqual(cCommandId, GFake.Items[0].CommandId);
  Assert.AreEqual('Neue Testunit', GFake.Items[0].Caption);
  Assert.AreEqual('Legt eine Testunit an', GFake.Items[0].Comment);
  Assert.AreEqual(0, GFake.DeleteCount, 'Kategorie bleibt');
  FGallery.Refresh;
  Assert.AreEqual(1, GFake.AddCount, 'gleiche Liste: nicht neu anmelden');
  Assert.AreEqual(1, GFake.RemoveCount, 'nur vor dem ersten Anmelden abgemeldet');
end;

procedure TAtlasIdeGalleryTests.WizardRunsCommandOfModule;
begin
  RegisterGalleryModule;
  FGallery := TAtlasIdeGallery.Create(GFake);
  Assert.IsTrue(Assigned(GFake.Run));
  GFake.Run(cCommandId);
  Assert.AreEqual(1, GRuns);
  GFake.Run('GalleryTest.Unknown');
  Assert.AreEqual(1, GRuns, 'unbekannter Befehl');
end;

procedure TAtlasIdeGalleryTests.UnregisteredModuleRemovesWizardsAndCategory;
var
  mRun: TProc<string>;
begin
  RegisterGalleryModule;
  FGallery := TAtlasIdeGallery.Create(GFake);
  mRun := GFake.Run;
  UnregisterGalleryModule;
  Assert.IsTrue(GFake.RemoveCount >= 1, 'Assistenten abgemeldet');
  Assert.AreEqual(1, GFake.DeleteCount, 'Kategorie gelöscht');
  Assert.AreEqual(0, Integer(Length(GFake.Items)));
  mRun(cCommandId);
  Assert.AreEqual(0, GRuns, 'Modul abgemeldet: Befehl nicht mehr erreichbar');
end;

procedure TAtlasIdeGalleryTests.ModuleAddedLaterBringsWizard;
begin
  FGallery := TAtlasIdeGallery.Create(GFake);
  Assert.AreEqual(0, GFake.AddCount, 'ohne Module nichts anzumelden');
  Assert.AreEqual(0, GFake.DeleteCount, 'unverändert leer');
  RegisterGalleryModule;
  Assert.IsTrue(GFake.AddCount >= 1);
  Assert.AreEqual(1, Integer(Length(GFake.Items)));
  Assert.AreEqual(cCommandId, GFake.Items[0].CommandId);
end;

procedure TAtlasIdeGalleryTests.SettingOffRemovesWizardsAndCategory;
var
  mSettings: TAtlasPluginSettings;
begin
  RegisterGalleryModule;
  FGallery := TAtlasIdeGallery.Create(GFake);
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.GalleryWizards := False;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  FGallery.Refresh;
  Assert.AreEqual(2, GFake.RemoveCount);
  Assert.AreEqual(1, GFake.DeleteCount);
  Assert.AreEqual(0, Integer(Length(GFake.Items)));
  FGallery.Refresh;
  Assert.AreEqual(2, GFake.RemoveCount, 'bleibt aus: nichts mehr zu tun');
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FGallery.Refresh;
  Assert.AreEqual(2, GFake.AddCount, 'wieder an');
  Assert.AreEqual(1, Integer(Length(GFake.Items)));
end;

procedure TAtlasIdeGalleryTests.RefreshRetriesWhenIdeAddedFewer;
begin
  RegisterGalleryModule;
  GFake.Missing := 1;
  FGallery := TAtlasIdeGallery.Create(GFake);
  Assert.AreEqual(1, GFake.AddCount);
  GFake.Missing := 0;
  FGallery.Refresh;
  Assert.AreEqual(2, GFake.AddCount, 'zu wenige angemeldet: erneut');
  Assert.AreEqual(2, GFake.RemoveCount, 'vorher abgemeldet');
  FGallery.Refresh;
  Assert.AreEqual(2, GFake.AddCount, 'jetzt vollständig');
end;

procedure TAtlasIdeGalleryTests.FreeRemovesAndStopsListening;
var
  mRun: TProc<string>;
begin
  RegisterGalleryModule;
  FGallery := TAtlasIdeGallery.Create(GFake);
  mRun := GFake.Run;
  FreeAndNil(FGallery);
  Assert.AreEqual(2, GFake.RemoveCount);
  Assert.AreEqual(0, Integer(Length(GFake.Items)));
  Assert.AreEqual(1, GFake.DeleteCount);
  mRun(cCommandId);
  Assert.AreEqual(0, GRuns, 'nach der Freigabe läuft kein Befehl');
  UnregisterGalleryModule;
  RegisterGalleryModule;
  Assert.AreEqual(1, GFake.AddCount, 'hört nicht mehr auf die Registry');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeGalleryTests);

end.
