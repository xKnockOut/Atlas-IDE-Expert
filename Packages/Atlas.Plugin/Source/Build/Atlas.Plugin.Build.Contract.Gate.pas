/// <summary>Vertrag des Features Build: Stufe der Prüfungen vor dem Compile und woher sie kommt.</summary>
/// <remarks>
/// Stufe build.gate (#529) und die für einen Lauf geltende Stufe samt Branch-Zuordnung (#2634). Einstellungen lesen
/// Atlas.Plugin.Build.PipelineSettings und Atlas.Plugin.Build.GateBranches, die die Typen als Alias
/// weiterführen.</remarks>
unit Atlas.Plugin.Build.Contract.Gate;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>build.gate (#529): off und warn melden nur, block bricht den Build ab.</summary>
  TAtlasBuildGate = (Off, Warn, Block);

  /// <summary>Geltende Stufe für einen Lauf und woher sie kommt.</summary>
  TAtlasGateLevel = record
    Gate: TAtlasBuildGate;
    /// <summary>Branch, für den eine Zeile der Zuordnung gegriffen hat; '' = es gilt build.gate.</summary>
    Branch: string;
    /// <summary>Muster der Zeile, die gegriffen hat; '' ohne.</summary>
    Pattern: string;
    /// <summary>Stammt die Stufe aus der Zuordnung nach Branch?</summary>
    function ByBranch: Boolean;
  end;

implementation

{ TAtlasGateLevel }

function TAtlasGateLevel.ByBranch: Boolean;
begin
  Result := Branch <> '';
end;

end.
