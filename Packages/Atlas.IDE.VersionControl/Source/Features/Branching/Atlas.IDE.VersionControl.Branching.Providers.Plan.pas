/// <summary>Stellt die Entscheidungen von „Branch anlegen“ als IAtlasVcsBranchingPlan für das Hosting bereit.</summary>
/// <remarks>
/// Stellt die Entscheidungen von „Branch anlegen“ (Atlas.IDE.VersionControl.Branching.Internals.Plan) als
/// IAtlasVcsBranchingPlan für das Hosting bereit; reicht nur weiter.</remarks>
unit Atlas.IDE.VersionControl.Branching.Providers.Plan;

interface

uses
  Atlas.IDE.VersionControl.Branching.Contract;

type
  TAtlasVcsBranchingPlanProvider = class(TInterfacedObject, IAtlasVcsBranchingPlan)
  public
    /// <inheritdoc/>
    function SearchLocation(const ALocation, ADefault: string): string;
    /// <inheritdoc/>
    function BranchFinish(AExists, ATaken, ACreated, AOfferLocal, AFetchFailed: Boolean): TAtlasVcsBranchFinish;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Branching.Internals.Plan;

{ TAtlasVcsBranchingPlanProvider }

function TAtlasVcsBranchingPlanProvider.SearchLocation(const ALocation, ADefault: string): string;
begin
  Result := TAtlasVcsBranchingPlan.SearchLocation(ALocation, ADefault);
end;

function TAtlasVcsBranchingPlanProvider.BranchFinish(AExists, ATaken, ACreated, AOfferLocal,
  AFetchFailed: Boolean): TAtlasVcsBranchFinish;
begin
  Result := TAtlasVcsBranchingPlan.BranchFinish(AExists, ATaken, ACreated, AOfferLocal, AFetchFailed);
end;

end.
