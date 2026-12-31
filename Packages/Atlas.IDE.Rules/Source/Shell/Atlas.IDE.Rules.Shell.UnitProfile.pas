/// <summary>Abschnitt „Befunde“ des Reiters „Atlas“ mit Problemspeicher und Befehlen von Base bereitstellen.</summary>
/// <remarks>Teil der Komposition (#2654): Der Abschnitt selbst liegt in
/// Atlas.IDE.Rules.UnitProfile.Adapters.Section.</remarks>
unit Atlas.IDE.Rules.Shell.UnitProfile;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasRulesUnitProfile = class
  public
    /// <summary>Stellt den Abschnitt über AScope bereit.</summary>
    class procedure ProvideIn(const AScope: IAtlasModuleScope); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Rules.UnitProfile.Adapters.Section;

/// <summary>Problemspeicher von Base; nil ohne.</summary>
function ProblemStore: IAtlasProblemStore;
var
  mItem: IInterface;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemStore, mItem) then
  begin
    Supports(mItem, IAtlasProblemStore, Result);
  end;
end;

/// <summary>Befehle des Fensters „Atlas-Prüfung“; nil ohne.</summary>
function ProblemsCommands: IAtlasProblemsCommands;
var
  mItem: IInterface;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemsCommands, mItem) then
  begin
    Supports(mItem, IAtlasProblemsCommands, Result);
  end;
end;

{ TAtlasRulesUnitProfile }

class procedure TAtlasRulesUnitProfile.ProvideIn(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasUnitProfileSection, TAtlasRulesFindingsSection.Create(ProblemStore, ProblemsCommands)
    as IAtlasUnitProfileSection);
end;

end.
