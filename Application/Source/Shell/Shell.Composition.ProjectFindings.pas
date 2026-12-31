/// <summary>Erzeugt den Befund-Cache für Läufe über das ganze Projekt.</summary>
/// <remarks>
/// Host-Rolle Shell: verbindet Adapters.Checks.ProjectFindings (#3957) mit den Rückrufen über die Arbeitsbereiche
/// (Core.ProjectFindings.Sources) und der Reichweite der Regeln.</remarks>
unit Shell.Composition.ProjectFindings;

interface

uses
  Core.ProjectFindings.Sources,
  Adapters.Checks.ProjectFindings;

type
  /// <summary>Erzeugt den Befund-Cache der Projektprüfung.</summary>
  TShellProjectFindings = class
  public
    /// <summary>Befund-Cache über AServices mit der Reichweite aus dem Regelkatalog; gilt, solange die Arbeitsbereiche
    /// in AServices leben.</summary>
    class function NewStore(const AServices: TCoreProjectFindingsServices): IProjectFindingsCache; static;
  end;

implementation

uses
  Atlas.Common.Checks.Contract,
  Shell.Composition.Rules;

{ TShellProjectFindings }

class function TShellProjectFindings.NewStore(const AServices: TCoreProjectFindingsServices): IProjectFindingsCache;
var
  mServices: TCoreProjectFindingsServices;
begin
  mServices := AServices;
  mServices.ReachOf :=
    function(const ARuleId: string): TRuleReach
    begin
      Result := TShellRules.Selection.ReachOf(ARuleId);
    end;
  Result := TProjectFindingsCache.Create(TCoreProjectFindings.HooksOf(mServices));
end;

end.
