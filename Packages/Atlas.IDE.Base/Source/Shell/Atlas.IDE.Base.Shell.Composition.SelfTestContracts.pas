/// <summary>Teil der Kompositionswurzel, der die Verträge von Base für den Selbsttest anmeldet.</summary>
/// <remarks>
/// Was das Modul Atlas.IDE.SelfTest von Base braucht: den Prüfpunkt problems.forFile (IAtlasSelfTestSource, #3638), weil
/// Base den Problemspeicher besitzt, und das Ab- und Anmelden von Modulen in der laufenden IDE (IAtlasModuleCycle,
/// #3926). Ohne das Modul bleibt es bei den Einträgen in der Registry. Atlas.IDE.Base.Shell.Composition.BaseContracts
/// meldet sie mit den übrigen Verträgen an und nimmt sie zurück.</remarks>
unit Atlas.IDE.Base.Shell.Composition.SelfTestContracts;

interface

uses
  Atlas.Plugin.Registration.Contract;

/// <summary>Meldet die Verträge in der Registry an; der Aufrufer löst sie rückwärts.</summary>
function ProvideSelfTestContracts: TArray<IAtlasRegistration>;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Base.Core.Modules.Cycle,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Shell.Adapters.SelfTest;

/// <summary>Registry von Base; bei jedem Aufruf neu gelesen, nil nach ihrem Abbau.</summary>
function RegistrySource: TFunc<TAtlasModuleRegistry>;
begin
  Result :=
    function: TAtlasModuleRegistry
    begin
      Result := AtlasModuleRegistryInstance;
    end;
end;

function ProvideSelfTestContracts: TArray<IAtlasRegistration>;
begin
  Result := TArray<IAtlasRegistration>.Create(
    AtlasModuleRegistry.Provide(IAtlasSelfTestSource, ProblemsSelfTestSource),
    AtlasModuleRegistry.Provide(IAtlasModuleCycle,
      TAtlasModuleCycle.Create(RegistrySource()) as IAtlasModuleCycle));
end;

end.
