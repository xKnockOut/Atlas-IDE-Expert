/// <summary>Projektaufgaben einrichten (#2298), Teil ohne VCL: gewählte Kandidaten nach neuen Namen teilen und als JSON
/// zeigen.</summary>
/// <remarks>
/// Ein Name zählt ohne Groß-/Kleinschreibung.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Setup.Selection;

interface

uses
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  TAtlasTaskSetupSelection = class
  public
    /// <summary>ASelected aufteilen: neue Aufgaben (in der Reihenfolge von ASelected) und die Namen, die in AExisting
    /// schon stehen.</summary>
    class procedure Split(const ASelected: TAtlasTaskCandidates; const AExisting: TArray<string>;
      out ANew: TAtlasTaskCandidates; out ASkipped: TArray<string>); static;
    /// <summary>JSON der Einträge, die Apply schreiben würde (ohne die schon vorhandenen Namen); Zeilenumbruch #10.
    /// </summary>
    class function Preview(const APlan: TAtlasTaskSetupPlan; const ASelected: TAtlasTaskCandidates;
      ABeforeBuildWarn: Boolean): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.IDE.Build.Tasks.Internals.Setup.Json;

{ TAtlasTaskSetupSelection }

class procedure TAtlasTaskSetupSelection.Split(const ASelected: TAtlasTaskCandidates; const AExisting: TArray<string>;
  out ANew: TAtlasTaskCandidates; out ASkipped: TArray<string>);
var
  mCandidate: TAtlasTaskCandidate;
begin
  ANew := nil;
  ASkipped := nil;
  for mCandidate in ASelected do
  begin
    if MatchText(mCandidate.Name, AExisting) then
    begin
      ASkipped := ASkipped + [mCandidate.Name];
    end
    else
    begin
      ANew := ANew + [mCandidate];
    end;
  end;
end;

class function TAtlasTaskSetupSelection.Preview(const APlan: TAtlasTaskSetupPlan; const ASelected: TAtlasTaskCandidates;
  ABeforeBuildWarn: Boolean): string;
var
  mNew: TAtlasTaskCandidates;
  mSkipped: TArray<string>;
begin
  Split(ASelected, APlan.Existing, mNew, mSkipped);
  Result := TAtlasTaskSetupJson.Render(mNew, ABeforeBuildWarn, TAtlasTaskSetupJson.cDefaultIndent, #10, 0);
end;

end.
