/// <summary>Kennung des Stands einer Vergleichsbasis: IAtlasLineRevisions über TAtlasLineStands.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Providers.Revisions;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison;

type
  /// <summary>IAtlasLineRevisions; ohne Zustand.</summary>
  TAtlasLineRevisions = class(TInterfacedObject, IAtlasLineRevisions)
  public
    /// <inheritdoc/>
    function RevisionOf(const AVcs: IAtlasVersionControl; const ABase: TAtlasVcsBase;
      const AMainBranch: string): string;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Internals.Comparison;

{ TAtlasLineRevisions }

function TAtlasLineRevisions.RevisionOf(const AVcs: IAtlasVersionControl; const ABase: TAtlasVcsBase;
  const AMainBranch: string): string;
begin
  Result := TAtlasLineStands.RevisionOf(AVcs, ABase, AMainBranch);
end;

end.
