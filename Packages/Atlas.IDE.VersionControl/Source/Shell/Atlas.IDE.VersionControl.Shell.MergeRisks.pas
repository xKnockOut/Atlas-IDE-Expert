/// <summary>Merge-Risiken für andere Module: IAtlasMergeRisks über den Ablauf der Versionsverwaltung.</summary>
/// <remarks>
/// Merge-Risiken für andere Module (#3637): TAtlasMergeRisksAdapter erfüllt IAtlasMergeRisks
/// (Atlas.IDE.Base.Foundation.MergeRisks) über TAtlasIdeMergeRisks. Die Composition stellt ihn über den Scope des
/// Moduls bereit; solange der Teil „Vcs“ nicht läuft, tut er nichts.</remarks>
unit Atlas.IDE.VersionControl.Shell.MergeRisks;

interface

uses
  Atlas.IDE.Base.Foundation.MergeRisks;

type
  /// <summary>IAtlasMergeRisks über TAtlasIdeMergeRisks.</summary>
  TAtlasMergeRisksAdapter = class(TInterfacedObject, IAtlasMergeRisks)
  public
    /// <inheritdoc/>
    procedure IssueEnded(const AProject: string);
  end;

implementation

uses
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Flow;

{ TAtlasMergeRisksAdapter }

procedure TAtlasMergeRisksAdapter.IssueEnded(const AProject: string);
begin
  TAtlasIdeMergeRisks.IssueEnded(AProject);
end;

end.
