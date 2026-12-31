/// <summary>Teil der Kompositionswurzel, der die Verträge von Base für den Selbsttest anmeldet.</summary>
/// <remarks>
/// Was das Modul Atlas.IDE.SelfTest von Base braucht:
/// - den Prüfpunkt problems.forFile (IAtlasSelfTestSource, #3638), weil Base den Problemspeicher besitzt, window.rows
///   (#4381), weil Base die Dockfenster aller Module sieht, und die Prüfpunkte der Notfallpfade (#4013)
/// - das Ab- und Anmelden von Modulen in der laufenden IDE (IAtlasModuleCycle, #3926)
/// - das harte Beenden des Servers (IAtlasServerFault, #4013)
/// Dazu hört Base auf den Störvorrat des Selbsttests (TAtlasFaultFeed). Ohne das Modul bleibt es bei den Einträgen in
/// der Registry. Atlas.IDE.Base.Shell.Composition.BaseContracts meldet sie mit den übrigen Verträgen an und nimmt sie
/// zurück.</remarks>
unit Atlas.IDE.Base.Shell.Composition.SelfTestContracts;

interface

uses
  Atlas.Plugin.Registration.Contract;

/// <summary>Meldet die Verträge in der Registry an; der Aufrufer löst sie rückwärts.</summary>
function ProvideSelfTestContracts: TArray<IAtlasRegistration>;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Lines,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Foundation.FaultInjection,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Base.Adapters.SelfTestRecovery,
  Atlas.IDE.Base.Core.Diagnostics.FaultFeed,
  Atlas.IDE.Base.Core.Diagnostics.ServerFault,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.Cycle,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Shell.Composition.SelfTestSources,
  Atlas.IDE.Base.Shell.Composition.HangGuard,
  Atlas.IDE.Base.Shell.Composition.Session;

/// <summary>Registry von Base; bei jedem Aufruf neu gelesen, nil nach ihrem Abbau.</summary>
function RegistrySource: TFunc<TAtlasModuleRegistry>;
begin
  Result :=
    function: TAtlasModuleRegistry
    begin
      Result := AtlasModuleRegistryInstance;
    end;
end;

/// <summary>Ab- und Anmelden der Module in der laufenden IDE.</summary>
function NewModuleCycle: IAtlasModuleCycle;
begin
  Result := TAtlasModuleCycle.Create(RegistrySource(),
    procedure(AModuleId: string)
    begin
      TAtlasModuleHost.Withdraw(AtlasModuleRegistry, AModuleId);
    end);
end;

/// <summary>Teile der laufenden IDE für die Prüfpunkte der Notfallpfade; AServer weiß, ob der Server neu gestartet
/// wurde.</summary>
function RecoveryHost(const ACycle: IAtlasModuleCycle; const AServer: IAtlasServerFault): TAtlasSelfTestRecoveryHost;
begin
  Result.ServerRunning :=
    function: Boolean
    begin
      Result := ServerInfo.Phase = TAtlasServerPhase.Running;
    end;
  Result.ServerRestarted :=
    function: Boolean
    begin
      Result := AServer.Restarted;
    end;
  Result.ServerStatus :=
    function: string
    var
      mLine: IAtlasStatusItem;
    begin
      Result := '';
      mLine := TAtlasStatusRegistry.Default.Find(TAtlasStatusLines.cServerId);
      if mLine <> nil then
      begin
        Result := mLine.Text;
      end;
    end;
  Result.Braked :=
    function: TAtlasFeatures
    begin
      Result := BrakedFeatures;
    end;
  Result.Cycle := ACycle;
end;

/// <summary>Vertrag über den Server dieser IDE.</summary>
function NewServerFault: IAtlasServerFault;
begin
  Result := TAtlasServerFault.Create(
    function(AExitCode: Cardinal): Boolean
    begin
      Result := KillServer(AExitCode);
    end,
    function: Integer
    begin
      Result := ServerRestarts;
    end);
end;

function ProvideSelfTestContracts: TArray<IAtlasRegistration>;
var
  mCycle: IAtlasModuleCycle;
  mServer: IAtlasServerFault;
begin
  mCycle := NewModuleCycle;
  mServer := NewServerFault;
  Result := TArray<IAtlasRegistration>.Create(
    AtlasModuleRegistry.Provide(IAtlasSelfTestSource, ProblemsSelfTestSource),
    AtlasModuleRegistry.Provide(IAtlasSelfTestSource, WindowsSelfTestSource),
    AtlasModuleRegistry.Provide(IAtlasSelfTestSource,
      TAtlasSelfTestRecovery.Create(RecoveryHost(mCycle, mServer)) as IAtlasSelfTestSource),
    AtlasModuleRegistry.Provide(IAtlasModuleCycle, mCycle),
    AtlasModuleRegistry.Provide(IAtlasServerFault, mServer),
    TAtlasFaultFeed.Create(AtlasModuleRegistry, ReleaseFeature) as IAtlasRegistration);
end;

end.
