/// <summary>TAtlasBranchOverviewPlanProvider: stellt die Entscheidungen der Branch-Übersicht als
/// IAtlasBranchOverviewPlan bereit (#2586).</summary>
/// <remarks>Reines Weiterreichen an TAtlasBranchOverviewPlan. Die Schnittstelle dokumentiert die Einzelheiten.
/// </remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Providers.Plan;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.VersionControl.BranchOverview.Contract;

type
  /// <summary>IAtlasBranchOverviewPlan über TAtlasBranchOverviewPlan.</summary>
  TAtlasBranchOverviewPlanProvider = class(TInterfacedObject, IAtlasBranchOverviewPlan)
  private
    /// <inheritdoc/>
    function Read(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const AConfigured, ABase: string): TAtlasBranchOverviewData;
    /// <inheritdoc/>
    function Measure(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const AData: TAtlasBranchOverviewData; AIndex: Integer): TAtlasVcsBranchStatus;
    /// <inheritdoc/>
    function Switch(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Arranged(const ABranches: TArray<TAtlasVcsBranchStatus>): TArray<TAtlasVcsBranchStatus>;
    /// <inheritdoc/>
    function MainOf(AKind: TAtlasVcsKind; const AConfigured: string;
      const ABranches: TArray<TAtlasVcsBranchStatus>): string;
    /// <inheritdoc/>
    function Bases(const AData: TAtlasBranchOverviewData): TArray<string>;
    /// <inheritdoc/>
    function Shown(const AData: TAtlasBranchOverviewData; AFilter: TAtlasBranchFilter;
      const ASearch: string): TArray<Integer>;
    /// <inheritdoc/>
    function RoleOf(const AData: TAtlasBranchOverviewData; AIndex: Integer): TAtlasBranchRole;
    /// <inheritdoc/>
    function Counts(const AData: TAtlasBranchOverviewData): TAtlasBranchCounts;
    /// <inheritdoc/>
    function Block(const AData: TAtlasBranchOverviewData; AIndex: Integer): TAtlasVcsCleanupBlock;
    /// <inheritdoc/>
    function Merged(const AData: TAtlasBranchOverviewData): TArray<Integer>;
    /// <inheritdoc/>
    function Selected(const AData: TAtlasBranchOverviewData; const ASelected: TArray<Integer>): TArray<Integer>;
    /// <inheritdoc/>
    function Choice(const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>): TAtlasBranchDeleteChoice;
    /// <inheritdoc/>
    function Request(const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>;
      const AOptions: TAtlasBranchDeleteOptions): TAtlasVcsCleanupRequest;
    /// <inheritdoc/>
    function CanSwitch(const AData: TAtlasBranchOverviewData; AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function RestoreText(const ARequest: TAtlasVcsCleanupRequest; const ARoot: string; AWhen: TDateTime): string;
    /// <inheritdoc/>
    function Run(const ABranching: IAtlasVcsBranching;
      const ASteps: TArray<TAtlasVcsBranchStep>): TAtlasBranchDeleteRun;
    /// <inheritdoc/>
    function Delete(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const ARequest: TAtlasVcsCleanupRequest; const ASave: TAtlasBranchRestoreSave): TAtlasBranchDeleteRun;
  end;

implementation

uses
  Atlas.IDE.VersionControl.BranchOverview.Plan;

{ TAtlasBranchOverviewPlanProvider }

function TAtlasBranchOverviewPlanProvider.Read(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const AConfigured, ABase: string): TAtlasBranchOverviewData;
begin
  Result := TAtlasBranchOverviewPlan.Read(AVcs, AOptions, AConfigured, ABase);
end;

function TAtlasBranchOverviewPlanProvider.Measure(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const AData: TAtlasBranchOverviewData;
  AIndex: Integer): TAtlasVcsBranchStatus;
begin
  Result := TAtlasBranchOverviewPlan.Measure(AVcs, AOptions, AData, AIndex);
end;

function TAtlasBranchOverviewPlanProvider.Switch(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
begin
  Result := TAtlasBranchOverviewPlan.Switch(AVcs, AOptions, ABranch);
end;

function TAtlasBranchOverviewPlanProvider.Arranged(const ABranches: TArray<TAtlasVcsBranchStatus>)
  : TArray<TAtlasVcsBranchStatus>;
begin
  Result := TAtlasBranchOverviewPlan.Arranged(ABranches);
end;

function TAtlasBranchOverviewPlanProvider.MainOf(AKind: TAtlasVcsKind; const AConfigured: string;
  const ABranches: TArray<TAtlasVcsBranchStatus>): string;
begin
  Result := TAtlasBranchOverviewPlan.MainOf(AKind, AConfigured, ABranches);
end;

function TAtlasBranchOverviewPlanProvider.Bases(const AData: TAtlasBranchOverviewData): TArray<string>;
begin
  Result := TAtlasBranchOverviewPlan.Bases(AData);
end;

function TAtlasBranchOverviewPlanProvider.Shown(const AData: TAtlasBranchOverviewData;
  AFilter: TAtlasBranchFilter; const ASearch: string): TArray<Integer>;
begin
  Result := TAtlasBranchOverviewPlan.Shown(AData, AFilter, ASearch);
end;

function TAtlasBranchOverviewPlanProvider.RoleOf(const AData: TAtlasBranchOverviewData;
  AIndex: Integer): TAtlasBranchRole;
begin
  Result := TAtlasBranchOverviewPlan.RoleOf(AData, AIndex);
end;

function TAtlasBranchOverviewPlanProvider.Counts(const AData: TAtlasBranchOverviewData): TAtlasBranchCounts;
begin
  Result := TAtlasBranchOverviewPlan.Counts(AData);
end;

function TAtlasBranchOverviewPlanProvider.Block(const AData: TAtlasBranchOverviewData;
  AIndex: Integer): TAtlasVcsCleanupBlock;
begin
  Result := TAtlasBranchOverviewPlan.Block(AData, AIndex);
end;

function TAtlasBranchOverviewPlanProvider.Merged(const AData: TAtlasBranchOverviewData): TArray<Integer>;
begin
  Result := TAtlasBranchOverviewPlan.Merged(AData);
end;

function TAtlasBranchOverviewPlanProvider.Selected(const AData: TAtlasBranchOverviewData;
  const ASelected: TArray<Integer>): TArray<Integer>;
begin
  Result := TAtlasBranchOverviewPlan.Selected(AData, ASelected);
end;

function TAtlasBranchOverviewPlanProvider.Choice(const AData: TAtlasBranchOverviewData;
  const AIndexes: TArray<Integer>): TAtlasBranchDeleteChoice;
begin
  Result := TAtlasBranchOverviewPlan.Choice(AData, AIndexes);
end;

function TAtlasBranchOverviewPlanProvider.Request(const AData: TAtlasBranchOverviewData;
  const AIndexes: TArray<Integer>; const AOptions: TAtlasBranchDeleteOptions): TAtlasVcsCleanupRequest;
begin
  Result := TAtlasBranchOverviewPlan.Request(AData, AIndexes, AOptions);
end;

function TAtlasBranchOverviewPlanProvider.CanSwitch(const AData: TAtlasBranchOverviewData; AIndex: Integer): Boolean;
begin
  Result := TAtlasBranchOverviewPlan.CanSwitch(AData, AIndex);
end;

function TAtlasBranchOverviewPlanProvider.RestoreText(const ARequest: TAtlasVcsCleanupRequest;
  const ARoot: string; AWhen: TDateTime): string;
begin
  Result := TAtlasBranchOverviewPlan.RestoreText(ARequest, ARoot, AWhen);
end;

function TAtlasBranchOverviewPlanProvider.Run(const ABranching: IAtlasVcsBranching;
  const ASteps: TArray<TAtlasVcsBranchStep>): TAtlasBranchDeleteRun;
begin
  Result := TAtlasBranchOverviewPlan.Run(ABranching, ASteps);
end;

function TAtlasBranchOverviewPlanProvider.Delete(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const ARequest: TAtlasVcsCleanupRequest;
  const ASave: TAtlasBranchRestoreSave): TAtlasBranchDeleteRun;
begin
  Result := TAtlasBranchOverviewPlan.Delete(AVcs, AOptions, ARequest, ASave);
end;

end.
