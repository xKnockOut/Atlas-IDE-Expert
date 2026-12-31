/// <summary>Entscheidungen von „Branch anlegen“ in der IDE ohne VCL und Open Tools API: Suchort eines SVN-Branchs und
/// Meldungen nach dem Lauf.</summary>
/// <remarks>
/// Entscheidungen von „Branch anlegen“ in der IDE (#1288), ohne VCL und Open Tools API: Ort, an dem nach einem
/// SVN-Branch gesucht wird, und was nach dem Lauf im Hintergrund gemeldet wird. Das Hosting erreicht sie über
/// IAtlasVcsBranchingPlan (Contract, Atlas.IDE.VersionControl.Branching.Providers.Plan).</remarks>
unit Atlas.IDE.VersionControl.Branching.Internals.Plan;

interface

uses
  Atlas.IDE.VersionControl.Branching.Contract;

type
  TAtlasVcsBranchingPlan = record
  public
    /// <summary>Ort der Suche nach dem Branch: der Ort aus dem Dialog (ALocation, unter „^/“), sonst ADefault.
    /// </summary>
    class function SearchLocation(const ALocation, ADefault: string): string; static;
    /// <summary>Was nach dem Lauf folgt: AExists Branch da, ATaken Ordner da, ACreated angelegt (oder nur der Push
    /// scheiterte), AOfferLocal Rückfrage nach gescheitertem Abruf erlaubt, AFetchFailed der Abruf scheiterte.
    /// </summary>
    class function BranchFinish(AExists, ATaken, ACreated, AOfferLocal, AFetchFailed: Boolean): TAtlasVcsBranchFinish;
      static;
  end;

implementation

{ TAtlasVcsBranchingPlan }

class function TAtlasVcsBranchingPlan.SearchLocation(const ALocation, ADefault: string): string;
begin
  Result := ADefault;
  if ALocation <> '' then
  begin
    Result := '^/' + ALocation;
  end;
end;

class function TAtlasVcsBranchingPlan.BranchFinish(AExists, ATaken, ACreated, AOfferLocal,
  AFetchFailed: Boolean): TAtlasVcsBranchFinish;
begin
  if AExists then
  begin
    Result := TAtlasVcsBranchFinish.Exists;
  end
  else if ATaken then
  begin
    Result := TAtlasVcsBranchFinish.FolderTaken;
  end
  else if ACreated then
  begin
    Result := TAtlasVcsBranchFinish.Created;
  end
  else if AOfferLocal and AFetchFailed then
  begin
    Result := TAtlasVcsBranchFinish.OfferLocal;
  end
  else
  begin
    Result := TAtlasVcsBranchFinish.Failed;
  end;
end;

end.
