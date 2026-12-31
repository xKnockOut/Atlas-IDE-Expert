/// <summary>IAtlasBranchSessionPlan über TAtlasBranchSessionPlan.</summary>
unit Atlas.IDE.VersionControl.Sessions.Providers.Plan;

interface

uses
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Contract.Flow;

type
  /// <summary>IAtlasBranchSessionPlan; ohne Zustand.</summary>
  TAtlasBranchSessionPlanProvider = class(TInterfacedObject, IAtlasBranchSessionPlan)
  public
    /// <inheritdoc/>
    function ModeOf(const AText: string): TAtlasBranchSessionMode;
    /// <inheritdoc/>
    function TextOf(AMode: TAtlasBranchSessionMode): string;
    /// <inheritdoc/>
    function Obsolete(const AOpen: TArray<TAtlasBranchOpenFile>; const ASession: TAtlasBranchSession): TArray<string>;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Sessions.Internals.Plan;

{ TAtlasBranchSessionPlanProvider }

function TAtlasBranchSessionPlanProvider.ModeOf(const AText: string): TAtlasBranchSessionMode;
begin
  Result := TAtlasBranchSessionPlan.ModeOf(AText);
end;

function TAtlasBranchSessionPlanProvider.TextOf(AMode: TAtlasBranchSessionMode): string;
begin
  Result := TAtlasBranchSessionPlan.TextOf(AMode);
end;

function TAtlasBranchSessionPlanProvider.Obsolete(const AOpen: TArray<TAtlasBranchOpenFile>;
  const ASession: TAtlasBranchSession): TArray<string>;
begin
  Result := TAtlasBranchSessionPlan.Obsolete(AOpen, ASession);
end;

end.
