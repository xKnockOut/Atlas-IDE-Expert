/// <summary>Verdrahtet das absichtliche Stören der IDE: Base, Packages dieses Prozesses, Erkennen von
/// Zeitgebern.</summary>
/// <remarks>
/// Szenarien melden Module ab, entladen Packages und lösen Störfälle aus (#3926, #4013). Hier entstehen die Adapter
/// dafür: Ab- und Anmelden und das Beenden des Servers stellt Base in der Registry bereit, den Vorrat an Störungen
/// meldet der Selbsttest über seinen eigenen Scope an, solange ein Szenario stört. Fehlt Base ein Teil, scheitern nur die
/// Schritte, die es brauchen.</remarks>
unit Atlas.IDE.SelfTest.Shell.Disruption;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasSelfTestDisruption = class
  public
    /// <summary>Stört die IDE über ARegistry und meldet Störungen über AScope an; AOwnModule meldet kein Schritt
    /// ab.</summary>
    class function New(const ARegistry: IAtlasModuleRegistry; const AScope: IAtlasModuleScope;
      const AOwnModule: string): IAtlasScenarioDisruption; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.FaultInjection,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.SelfTest.Adapters.Disruption,
  Atlas.IDE.SelfTest.Adapters.PackageSwitch,
  Atlas.IDE.SelfTest.Adapters.TimerWatch;

/// <summary>Zugriff auf die Packages dieses Prozesses; HMODULE eines Moduls aus ARegistry.</summary>
function PackageSystem(const ARegistry: IAtlasModuleRegistry): TAtlasPackageSystem;
begin
  Result.HandleOf :=
    function(AModuleId: string): NativeUInt
    var
      mModule: IAtlasModule;
    begin
      Result := 0;
      if (ARegistry <> nil) and ARegistry.FindModule(AModuleId, mModule) then
      begin
        Result := mModule.Info.Handle;
      end;
    end;
  Result.FileOf :=
    function(AHandle: NativeUInt): string
    begin
      Result := GetModuleName(HMODULE(AHandle));
    end;
  Result.IsLoaded :=
    function(AFileName: string): Boolean
    begin
      Result := GetModuleHandle(PChar(AFileName)) <> 0;
    end;
  Result.Unload :=
    procedure(AHandle: NativeUInt)
    begin
      UnloadPackage(HMODULE(AHandle));
    end;
  Result.Load :=
    procedure(AFileName: string)
    begin
      LoadPackage(AFileName);
    end;
end;

/// <summary>Teile, die Base in ARegistry bereitstellt, und der Weg für den Vorrat über AScope.</summary>
procedure UseBase(var AHost: TAtlasDisruptionHost; const ARegistry: IAtlasModuleRegistry;
  const AScope: IAtlasModuleScope);
begin
  AHost.Cycle :=
    function: IAtlasModuleCycle
    var
      mCycle: IAtlasModuleCycle;
    begin
      Result := nil;
      if TAtlasModuleContributions.First(ARegistry, IAtlasModuleCycle, mCycle) then
      begin
        Result := mCycle;
      end;
    end;
  AHost.ServerFault :=
    function: IAtlasServerFault
    var
      mServer: IAtlasServerFault;
    begin
      Result := nil;
      if TAtlasModuleContributions.First(ARegistry, IAtlasServerFault, mServer) then
      begin
        Result := mServer;
      end;
    end;
  AHost.Provide :=
    function(AInjection: IAtlasFaultInjection): IAtlasRegistration
    begin
      Result := nil;
      if (AScope <> nil) and AScope.IsOpen then
      begin
        Result := AScope.Provide(IAtlasFaultInjection, AInjection);
      end;
    end;
end;

/// <summary>Packages von ARegistry und das Erkennen von Zeitgebern; die Methodenreferenzen halten beide am Leben.
/// </summary>
procedure UseProcess(var AHost: TAtlasDisruptionHost; const ARegistry: IAtlasModuleRegistry);
var
  mPackages: IAtlasPackageSwitch;
  mTimers: IAtlasTimerWatch;
begin
  mPackages := TAtlasPackageSwitch.Create(PackageSystem(ARegistry));
  mTimers := TAtlasTimerWatch.Create;
  AHost.UnloadPackage :=
    function(const AModuleId: string; out AError: string): Boolean
    begin
      Result := mPackages.Unload(AModuleId, AError);
    end;
  AHost.LoadPackage :=
    function(const AModuleId: string; out AError: string): Boolean
    begin
      Result := mPackages.Load(AModuleId, AError);
    end;
  AHost.WatchTimers :=
    procedure(AOn: Boolean)
    begin
      mTimers.Switch(AOn);
    end;
end;

{ TAtlasSelfTestDisruption }

class function TAtlasSelfTestDisruption.New(const ARegistry: IAtlasModuleRegistry; const AScope: IAtlasModuleScope;
  const AOwnModule: string): IAtlasScenarioDisruption;
var
  mHost: TAtlasDisruptionHost;
begin
  mHost := Default(TAtlasDisruptionHost);
  mHost.OwnModule := AOwnModule;
  mHost.NowMs :=
    function: Int64
    begin
      Result := Int64(TThread.GetTickCount64);
    end;
  UseBase(mHost, ARegistry, AScope);
  UseProcess(mHost, ARegistry);
  Result := TAtlasIdeDisruption.Create(mHost);
end;

end.
