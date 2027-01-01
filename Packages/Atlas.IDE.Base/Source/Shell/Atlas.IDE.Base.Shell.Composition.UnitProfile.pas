/// <summary>Teil „UnitProfile“ der Kompositionswurzel: Reiter „Atlas“ unter dem Editor (#2654).</summary>
/// <remarks>
/// Reiter „Atlas“ unter dem Editor (#2654) als Teil „UnitProfile“ der Feature-Tabelle: gibt dem Dienst die
/// Abschnitte der Module aus der Registry und meldet ihm jede Änderung, die einen Abschnitt bringt oder nimmt
/// (bereitgestellt, zurückgezogen, Modul entfernt).</remarks>
unit Atlas.IDE.Base.Shell.Composition.UnitProfile;

interface

/// <summary>Dienst mit den Abschnitten der Module aus der Registry starten; Änderungen der Registry erreichen
/// ihn.</summary>
procedure StartUnitProfile;
/// <summary>Dienst des Reiters „Atlas“ beenden.</summary>
procedure StopUnitProfile;
/// <summary>Läuft der Dienst des Reiters „Atlas“?</summary>
function UnitProfileStarted: Boolean;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Base.UnitProfile.Hosting.Service;

var
  GUnitProfile: TAtlasIdeUnitProfile;

/// <summary>Betrifft AChange die Abschnitte des Reiters?</summary>
function TouchesSections(const AChange: TAtlasRegistryChange): Boolean;
begin
  Result := TAtlasRegistryWatch.Touches(AChange, IAtlasUnitProfileSection);
end;

function Subscribe(const AOnChange: TProc): IAtlasRegistration;
begin
  Result := TAtlasRegistryWatch.Subscribe(AtlasModuleRegistry,
    procedure(const AChange: TAtlasRegistryChange)
    begin
      if TouchesSections(AChange) then
      begin
        AOnChange();
      end;
    end);
end;

function ActiveSections: TArray<IInterface>;
begin
  Result := TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasUnitProfileSection);
end;

procedure StartUnitProfile;
var
  mHooks: TAtlasUnitProfileHooks;
begin
  if GUnitProfile <> nil then
  begin
    Exit;
  end;
  mHooks := Default(TAtlasUnitProfileHooks);
  mHooks.Sections := ActiveSections;
  mHooks.Subscribe := Subscribe;
  GUnitProfile := TAtlasIdeUnitProfile.Create(mHooks);
end;

procedure StopUnitProfile;
begin
  FreeAndNil(GUnitProfile);
end;

function UnitProfileStarted: Boolean;
begin
  Result := GUnitProfile <> nil;
end;

end.
