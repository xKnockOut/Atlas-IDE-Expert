/// <summary>Stellt Prüflauf und Entscheidungen der Merge-Risiken als IAtlasMergeRisksPlan für das Hosting
/// bereit.</summary>
/// <remarks>
/// Stellt Atlas.IDE.VersionControl.MergeRisks.Internals.Plan und das Zusammenführen aus
/// Atlas.VersionControl.Repository.Merge (#3637) als IAtlasMergeRisksPlan für das Hosting bereit; reicht nur
/// weiter.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Providers.Plan;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

type
  /// <summary>IAtlasMergeRisksPlan über TAtlasMergeRisksPlan und TAtlasVcsMerge.</summary>
  TAtlasMergeRisksPlanProvider = class(TInterfacedObject, IAtlasMergeRisksPlan)
  public
    /// <inheritdoc/>
    function TargetOf(const AVcs: IAtlasVersionControl; const ABranch, AMainBranch: string; AFetch: Boolean):
      TAtlasVcsMergeTarget;
    /// <inheritdoc/>
    function Check(const ARunner: IAtlasVcsRunner; const ARequest: TAtlasMergeRiskRequest): TAtlasMergeRiskReport;
    /// <inheritdoc/>
    function Next(ATrigger: TAtlasMergeRiskTrigger; const ATarget: TAtlasVcsMergeTarget;
      const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext;
    /// <inheritdoc/>
    function Merge(const AVcs: IAtlasVersionControl; const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Merge,
  Atlas.IDE.VersionControl.MergeRisks.Internals.Plan;

{ TAtlasMergeRisksPlanProvider }

function TAtlasMergeRisksPlanProvider.TargetOf(const AVcs: IAtlasVersionControl; const ABranch, AMainBranch: string;
  AFetch: Boolean): TAtlasVcsMergeTarget;
begin
  Result := TAtlasMergeRisksPlan.TargetOf(AVcs, ABranch, AMainBranch, AFetch);
end;

function TAtlasMergeRisksPlanProvider.Check(const ARunner: IAtlasVcsRunner;
  const ARequest: TAtlasMergeRiskRequest): TAtlasMergeRiskReport;
begin
  Result := TAtlasMergeRisksPlan.Check(ARunner, ARequest);
end;

function TAtlasMergeRisksPlanProvider.Next(ATrigger: TAtlasMergeRiskTrigger; const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext;
begin
  Result := TAtlasMergeRisksPlan.Next(ATrigger, ATarget, AReport);
end;

function TAtlasMergeRisksPlanProvider.Merge(const AVcs: IAtlasVersionControl;
  const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
begin
  Result := TAtlasVcsMerge.Run(AVcs, ATarget);
end;

end.
