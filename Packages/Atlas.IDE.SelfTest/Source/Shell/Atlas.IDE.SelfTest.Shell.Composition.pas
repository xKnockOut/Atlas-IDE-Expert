/// <summary>Modul Selbsttest: meldet „atlas.selftest“ bei der Registry von Base an und in der Finalisierung wieder
/// ab.</summary>
/// <remarks>
/// Modul Selbsttest (#3638): einzige Unit, die das Modul „atlas.selftest“ bei der Registry von Base anmeldet (in ihrer
/// Initialisierung) und in der Finalisierung abmeldet, solange Base läuft (Regel 5). Passt die Vertragsversion von Base
/// nicht, meldet sich das Modul nicht an (Regel 7). Requiret nur das Kern-Package, kein anderes Modul (Regel 9); was
/// die anderen Module anzeigen, liest der Selbsttest über deren Prüfpunkte aus der Registry. Der Befehl „Selbsttest“
/// (Palette, Atlas-Menü) und das Thema kommen über die Modulklasse, Sitzung und Fenster startet und stoppt Base über
/// das Teil „SelfTest“ der Feature-Tabelle (Atlas.IDE.SelfTest.Shell.Service).</remarks>
unit Atlas.IDE.SelfTest.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.SelfTest.Shell.Texts,
  Atlas.IDE.SelfTest.Shell.Commands,
  Atlas.IDE.SelfTest.Shell.Service,
  Atlas.IDE.SelfTest.Adapters.Module;

var
  GScope: IAtlasModuleScope;
  GModule: TAtlasSelfTestModule;
  /// <summary>Sitzung und Fenster dieser Anmeldung; nil, solange das Modul nicht angemeldet ist (Regel 3).</summary>
  GService: TAtlasSelfTestService;

/// <summary>Dienst dieser Anmeldung für die Beiträge der Modulklasse.</summary>
function Service: TAtlasSelfTestService;
begin
  Result := GService;
end;

/// <summary>Das Teil der Feature-Tabelle: Sitzung und Fenster starten und stoppen, nur im normalen Start.</summary>
function SessionPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.AtLevel('SelfTest', TAtlasSafeLevel.Normal,
    function: Boolean
    begin
      Result := (GService <> nil) and GService.Active;
    end,
    procedure
    begin
      GService.Start;
    end,
    procedure
    begin
      GService.Stop;
    end);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion nicht
/// passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasSelfTestModule;
  mRef: IInterface;
begin
  Result := TAtlasModuleHost.Admit(TAtlasSelfTestModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry);
  if Result then
  begin
    mModule := TAtlasSelfTestModule.Create(TAtlasSelfTestStrings.Text(TAtlasSelfTestTextId.ModuleName),
      SelfTestModuleParts(Service));
    mRef := mModule as IAtlasModule;
    GScope := mRegistry.RegisterModule(mModule);
    GService := TAtlasSelfTestService.Create(mRegistry, GScope);
    GScope.Provide(IAtlasFeaturePart, SessionPart);
    GScope.Provide(IAtlasCommandSource, mRef);
    GScope.Provide(IAtlasMenuSource, mRef);
    GScope.Provide(IAtlasFollowsTheme, mRef);
    GModule := mModule;
  end;
end;

/// <summary>Nach dem Abmelden erreicht nichts mehr das Modul (Regel 3): Sitzung und Fenster sind gestoppt, die
/// Teile der Modulklasse und die Registry gelöst.</summary>
procedure ReleaseModule;
begin
  FreeAndNil(GService);
  if GModule <> nil then
  begin
    GModule.ReleaseParts;
    GModule := nil;
  end;
end;

procedure UnregisterModule;
begin
  if GService <> nil then
  begin
    GService.EndRun;
  end;
  TAtlasModuleHost.Unregister(GScope, TAtlasSelfTestModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
