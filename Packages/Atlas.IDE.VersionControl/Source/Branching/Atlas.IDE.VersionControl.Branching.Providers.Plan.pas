unit Atlas.IDE.VersionControl.Branching.Providers.Plan;

// Stellt die Entscheidungen von „Branch anlegen“ (Atlas.IDE.VersionControl.Branching.Plan) als
// IAtlasVcsBranchingPlan für das Hosting bereit; reicht nur weiter.

interface

uses
  Atlas.IDE.VersionControl.Branching.Contract;

type
  TAtlasVcsBranchingPlanProvider = class(TInterfacedObject, IAtlasVcsBranchingPlan)
  public
    function SearchLocation(const ALocation, ADefault: string): string;
    function BranchFinish(AExists, ATaken, ACreated, AOfferLocal, AFetchFailed: Boolean): TAtlasVcsBranchFinish;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Branching.Plan;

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
