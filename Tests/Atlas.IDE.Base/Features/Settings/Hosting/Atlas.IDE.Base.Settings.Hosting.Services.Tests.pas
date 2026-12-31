unit Atlas.IDE.Base.Settings.Hosting.Services.Tests;

// Tests zu TAtlasSettingsHost (#3093): Ohne Dienste liefern die Abfragen leere Werte und Befehle tun nichts; mit
// Diensten reicht der Host jede Abfrage an die Shell weiter, Default nimmt die Dienste zurück.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Settings.Hosting.Services;

type
  [TestFixture]
  TSettingsHostServicesTests = class
  private
    FBefore: TAtlasSettingsServices;
    FSavedText: string;
    FOpened: Integer;
    FSessionSet: Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutServicesEmptyValues;
    [Test]
    procedure WithoutServicesPopupAnchorFromCaller;
    [Test]
    procedure ServicesAreAsked;
    [Test]
    procedure FirstTakesActiveContribution;
    [Test]
    procedure DefaultRevokesServices;
    /// <summary>Mit Registry nennt der Host deren Module und bekannte Module und reicht Subscribe mit ihr weiter.
    /// </summary>
    [Test]
    procedure RegistryIsForwarded;
    /// <summary>Schnellschalter, Sitzung und Projektdatei kommen von den Diensten.</summary>
    [Test]
    procedure TogglesSessionAndTeamFileAreAsked;
    /// <summary>Befehl, Argumente und Pfad des Servers kommen unverändert von den Diensten.</summary>
    [Test]
    procedure ServerIsAsked;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.JSON,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry;

type
  ISettingsHostProbe = interface
    ['{5E0C4D2B-8A61-4F3E-9B7D-2C1F6A93E405}']
    function Name: string;
  end;

  TSettingsHostProbe = class(TInterfacedObject, ISettingsHostProbe)
  public
    function Name: string;
  end;

function TSettingsHostProbe.Name: string;
begin
  Result := 'probe';
end;

type
  /// <summary>Modul, das nur seine Kennung nennt.</summary>
  TSettingsHostModule = class(TInterfacedObject, IAtlasModule)
  public
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

function TSettingsHostModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := 'atlas.settings.probe';
  Result.Name := 'Settings probe';
end;

procedure TSettingsHostModule.Start;
begin
end;

procedure TSettingsHostModule.Stop;
begin
end;

function TSettingsHostModule.IsActive: Boolean;
begin
  Result := False;
end;

/// <summary>Dienste, die feste Werte liefern; Befehle zählt ATarget mit.</summary>
function FixedServices(ATarget: TSettingsHostServicesTests): TAtlasSettingsServices;
begin
  Result := Default(TAtlasSettingsServices);
  Result.Active :=
    function(const AIID: TGUID): TArray<IInterface>
    begin
      Result := nil;
      if IsEqualGUID(AIID, ISettingsHostProbe) then
      begin
        SetLength(Result, 2);
        Result[0] := TInterfacedObject.Create;
        Result[1] := TSettingsHostProbe.Create;
      end;
    end;
  Result.ModuleOn :=
    function(const AModule: string): Boolean
    begin
      Result := AModule = 'on';
    end;
  Result.ActiveExperimental :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('experimental.a');
    end;
  Result.GlobalText :=
    function: string
    begin
      Result := '{"global": true}';
    end;
  Result.LocateTeamFile :=
    function(const AProject: string): string
    begin
      Result := ChangeFileExt(AProject, '.atlas');
    end;
  Result.PopupAnchor :=
    function(const AOnAnchor: TFunc<TPoint>): TPoint
    begin
      Result := TPoint.Create(7, 8);
    end;
end;

{ TSettingsHostServicesTests }

procedure TSettingsHostServicesTests.Setup;
begin
  FBefore := TAtlasSettingsHost.Services;
  TAtlasSettingsHost.Use(Default(TAtlasSettingsServices));
  FSavedText := '';
  FOpened := 0;
  FSessionSet := False;
end;

procedure TSettingsHostServicesTests.TearDown;
begin
  TAtlasSettingsHost.Use(FBefore);
  FBefore := Default(TAtlasSettingsServices);
  FSavedText := '';
end;

procedure TSettingsHostServicesTests.WithoutServicesEmptyValues;
var
  mProbe: ISettingsHostProbe;
begin
  Assert.IsNull(TAtlasSettingsHost.Registry);
  Assert.IsNull(TAtlasSettingsHost.Subscribe(nil));
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsHost.Active(ISettingsHostProbe))));
  Assert.IsFalse(TAtlasSettingsHost.First(ISettingsHostProbe, mProbe));
  Assert.IsNull(mProbe);
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsHost.Modules)));
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsHost.Known)));
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsHost.QuickToggles)));
  Assert.IsFalse(TAtlasSettingsHost.Session.AllOff);
  Assert.IsTrue(TAtlasSettingsHost.ModuleOn('any'), 'Ohne Dienste gilt jedes Modul als an');
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsHost.ActiveExperimental)));
  Assert.AreEqual('', TAtlasSettingsHost.GlobalText);
  Assert.IsFalse(TAtlasSettingsHost.SaveGlobalText('{}'));
  Assert.AreEqual('', TAtlasSettingsHost.ReadTeamFile('C:\P\App.dproj').FileName);
  Assert.AreEqual('', TAtlasSettingsHost.LocateTeamFile('C:\P\App.dproj'));
  Assert.IsNull(TAtlasSettingsHost.RunServer('atlas.server.checkSettings', '[]'));
  Assert.AreEqual('', TAtlasSettingsHost.ServerPath);
  // Befehle ohne Dienste tun nichts und werfen nicht.
  TAtlasSettingsHost.OpenTeamFile;
  TAtlasSettingsHost.SetSession(Default(TAtlasToggleSession));
end;

procedure TSettingsHostServicesTests.WithoutServicesPopupAnchorFromCaller;
var
  mPoint: TPoint;
begin
  mPoint := TAtlasSettingsHost.PopupAnchor(
    function: TPoint
    begin
      Result := TPoint.Create(3, 4);
    end);
  Assert.AreEqual(3, mPoint.X);
  Assert.AreEqual(4, mPoint.Y);
  mPoint := TAtlasSettingsHost.PopupAnchor(nil);
  Assert.AreEqual(0, mPoint.X);
  Assert.AreEqual(0, mPoint.Y);
end;

procedure TSettingsHostServicesTests.ServicesAreAsked;
var
  mServices: TAtlasSettingsServices;
  mSession: TAtlasToggleSession;
begin
  mServices := FixedServices(Self);
  mServices.SaveGlobalText :=
    function(const AText: string): Boolean
    begin
      FSavedText := AText;
      Result := True;
    end;
  mServices.OpenTeamFile :=
    procedure
    begin
      Inc(FOpened);
    end;
  mServices.SetSession :=
    procedure(ASession: TAtlasToggleSession)
    begin
      FSessionSet := ASession.AllOff;
    end;
  TAtlasSettingsHost.Use(mServices);
  Assert.IsTrue(TAtlasSettingsHost.ModuleOn('on'));
  Assert.IsFalse(TAtlasSettingsHost.ModuleOn('off'));
  Assert.AreEqual('experimental.a', TAtlasSettingsHost.ActiveExperimental[0]);
  Assert.AreEqual('{"global": true}', TAtlasSettingsHost.GlobalText);
  Assert.IsTrue(TAtlasSettingsHost.SaveGlobalText('{"a": 1}'));
  Assert.AreEqual('{"a": 1}', FSavedText);
  Assert.AreEqual('C:\P\App.atlas', TAtlasSettingsHost.LocateTeamFile('C:\P\App.dproj'));
  TAtlasSettingsHost.OpenTeamFile;
  Assert.AreEqual(1, FOpened);
  mSession := Default(TAtlasToggleSession);
  mSession.AllOff := True;
  TAtlasSettingsHost.SetSession(mSession);
  Assert.IsTrue(FSessionSet);
  Assert.AreEqual(7, TAtlasSettingsHost.PopupAnchor(nil).X, 'Der Anker der Shell gilt');
end;

procedure TSettingsHostServicesTests.FirstTakesActiveContribution;
var
  mProbe: ISettingsHostProbe;
begin
  TAtlasSettingsHost.Use(FixedServices(Self));
  Assert.AreEqual(2, Integer(Length(TAtlasSettingsHost.Active(ISettingsHostProbe))));
  Assert.IsTrue(TAtlasSettingsHost.First(ISettingsHostProbe, mProbe), 'Der erste Beitrag mit dem Interface');
  Assert.AreEqual('probe', mProbe.Name);
end;

procedure TSettingsHostServicesTests.DefaultRevokesServices;
begin
  TAtlasSettingsHost.Use(FixedServices(Self));
  TAtlasSettingsHost.Use(Default(TAtlasSettingsServices));
  Assert.IsTrue(TAtlasSettingsHost.ModuleOn('off'));
  Assert.AreEqual('', TAtlasSettingsHost.GlobalText);
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsHost.Active(ISettingsHostProbe))));
end;

procedure TSettingsHostServicesTests.RegistryIsForwarded;
var
  mRegistry: IAtlasModuleRegistry;
  mServices: TAtlasSettingsServices;
  mSubscribedTo: IAtlasModuleRegistry;
  mChanged: Integer;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mRegistry.RegisterModule(TSettingsHostModule.Create);
  mSubscribedTo := nil;
  mChanged := 0;
  mServices := Default(TAtlasSettingsServices);
  mServices.Registry := mRegistry;
  mServices.Subscribe :=
    function(const ARegistry: IAtlasModuleRegistry; const AOnChange: TAtlasRegistryChangeProc): IAtlasRegistration
    begin
      mSubscribedTo := ARegistry;
      AOnChange(Default(TAtlasRegistryChange));
      Result := nil;
    end;
  TAtlasSettingsHost.Use(mServices);
  Assert.AreSame(mRegistry, TAtlasSettingsHost.Registry);
  TAtlasSettingsHost.Subscribe(
    procedure(const AChange: TAtlasRegistryChange)
    begin
      Inc(mChanged);
    end);
  Assert.AreSame(mRegistry, mSubscribedTo, 'Subscribe erhält die Registry der Dienste');
  Assert.AreEqual(1, mChanged, 'AOnChange kommt an');
  Assert.AreEqual(1, Integer(Length(TAtlasSettingsHost.Modules)));
  Assert.AreEqual('atlas.settings.probe', TAtlasSettingsHost.Modules[0].Info.Id);
  Assert.AreEqual(1, Integer(Length(TAtlasSettingsHost.Known)));
  Assert.AreEqual('atlas.settings.probe', TAtlasSettingsHost.Known[0].Info.Id);
  // Ohne Subscribe-Dienst bleibt es bei nil, auch mit Registry.
  mServices.Subscribe := nil;
  TAtlasSettingsHost.Use(mServices);
  mSubscribedTo := nil;
  Assert.IsNull(TAtlasSettingsHost.Subscribe(nil));
  Assert.IsNull(mSubscribedTo);
end;

procedure TSettingsHostServicesTests.TogglesSessionAndTeamFileAreAsked;
var
  mServices: TAtlasSettingsServices;
begin
  mServices := Default(TAtlasSettingsServices);
  mServices.QuickToggles :=
    function: TArray<TAtlasQuickToggle>
    begin
      SetLength(Result, 1);
      Result[0] := Default(TAtlasQuickToggle);
      Result[0].Key := 'editor.inlayHints';
    end;
  mServices.Session :=
    function: TAtlasToggleSession
    begin
      Result := Default(TAtlasToggleSession);
      Result.AllOff := True;
    end;
  mServices.ReadTeamFile :=
    function(const AProject: string): TAtlasTeamSettings
    begin
      Result := Default(TAtlasTeamSettings);
      Result.Project := AProject;
      Result.FileName := ChangeFileExt(AProject, '.atlas');
    end;
  TAtlasSettingsHost.Use(mServices);
  Assert.AreEqual(1, Integer(Length(TAtlasSettingsHost.QuickToggles)));
  Assert.AreEqual('editor.inlayHints', TAtlasSettingsHost.QuickToggles[0].Key);
  Assert.IsTrue(TAtlasSettingsHost.Session.AllOff);
  Assert.AreEqual('C:\P\App.atlas', TAtlasSettingsHost.ReadTeamFile('C:\P\App.dproj').FileName);
  Assert.AreEqual('C:\P\App.dproj', TAtlasSettingsHost.ReadTeamFile('C:\P\App.dproj').Project);
end;

procedure TSettingsHostServicesTests.ServerIsAsked;
var
  mServices: TAtlasSettingsServices;
  mAnswer: TJSONValue;
begin
  mServices := Default(TAtlasSettingsServices);
  mServices.RunServer :=
    function(const ACommand, AArgumentsJson: string): TJSONValue
    begin
      Result := TJSONString.Create(ACommand + AArgumentsJson);
    end;
  mServices.ServerPath :=
    function: string
    begin
      Result := 'C:\Atlas\AtlasServer.exe';
    end;
  TAtlasSettingsHost.Use(mServices);
  mAnswer := TAtlasSettingsHost.RunServer('atlas.server.settingsCatalog', '["de"]');
  try
    Assert.AreEqual('atlas.server.settingsCatalog["de"]', mAnswer.Value);
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('C:\Atlas\AtlasServer.exe', TAtlasSettingsHost.ServerPath);
end;

initialization
  TDUnitX.RegisterTestFixture(TSettingsHostServicesTests);

end.
