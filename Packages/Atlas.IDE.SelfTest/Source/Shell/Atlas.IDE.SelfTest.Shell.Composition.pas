unit Atlas.IDE.SelfTest.Shell.Composition;

// Modul Selbsttest (#3638): einzige Unit, die das Modul „atlas.selftest“ bei der Registry von Base anmeldet (in
// ihrer Initialisierung) und in der Finalisierung abmeldet, solange Base läuft (Regel 5). Passt die Vertragsversion
// von Base nicht, meldet sich das Modul nicht an (Regel 7). Requiret nur das Kern-Package, kein anderes Modul
// (Regel 9); was die anderen Module anzeigen, liest der Selbsttest über deren Prüfpunkte aus der Registry.

interface

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.SelfTest.Shell.Texts,
  Atlas.IDE.SelfTest.Adapters.Module;

var
  GScope: IAtlasModuleScope;

/// <summary>Modul anmelden; False, wenn Base fehlt oder die Vertragsversion nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: IAtlasModule;
begin
  Result := TAtlasModuleHost.Admit(TAtlasSelfTestModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry);
  if Result then
  begin
    mModule := TAtlasSelfTestModule.Create(TAtlasSelfTestStrings.Text(TAtlasSelfTestTextId.ModuleName));
    GScope := mRegistry.RegisterModule(mModule);
  end;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasSelfTestModule.cModuleId, HInstance, nil);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
