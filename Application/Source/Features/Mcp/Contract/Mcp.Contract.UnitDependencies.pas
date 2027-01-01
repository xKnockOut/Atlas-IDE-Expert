/// <summary>Was get_unit_dependencies (#64) vom Host braucht: uses, Nutzer und Zyklen einer Unit.</summary>
/// <remarks>
/// Der Host liest sie aus dem Uses-Graphen der Gruppe (Adapters.Mcp.UnitDependencies); die MCP-Werkzeuge kennen nur diese
/// Unit und formen daraus Text und JSON.</remarks>
unit Mcp.Contract.UnitDependencies;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Gefragte Richtung: eigene uses, Nutzer oder beides.</summary>
  TMcpUsesDirection = (Uses_, UsedBy, Both);

  /// <summary>Anfrage aus den Argumenten von get_unit_dependencies.</summary>
  TMcpUnitDependencyQuery = record
    /// <summary>Name der Unit oder absoluter Pfad.</summary>
    UnitName: string;
    Direction: TMcpUsesDirection;
    /// <summary>Auch die transitiven Hüllen in der gefragten Richtung.</summary>
    Transitive: Boolean;
    /// <summary>Die eigenen uses sind gefragt.</summary>
    function WantsUses: Boolean;
    /// <summary>Die Nutzer sind gefragt.</summary>
    function WantsUsedBy: Boolean;
  end;

  /// <summary>Andere Unit eines uses-Eintrags und der Abschnitt, in dem er steht.</summary>
  TMcpUsesEntry = record
    UnitName: string;
    /// <summary>Der Eintrag steht im interface-Abschnitt, sonst in implementation.</summary>
    InInterface: Boolean;
  end;

  /// <summary>Zyklus durch die Unit.</summary>
  TMcpUsesCycle = record
    /// <summary>Units in Laufrichtung; die gefragte Unit steht am Anfang und am Ende.</summary>
    Path: TArray<string>;
    /// <summary>Alle Kanten stehen im interface-Abschnitt (Compilerfehler F2047).</summary>
    InterfaceOnly: Boolean;
  end;

  /// <summary>Abhängigkeiten einer Unit; nicht gefragte Listen bleiben leer.</summary>
  TMcpUnitDependencies = record
    UnitName: string;
    FileName: string;
    /// <summary>uses-Einträge in der Reihenfolge des Quelltexts.</summary>
    Uses_: TArray<TMcpUsesEntry>;
    /// <summary>Einträge anderer Units auf diese, in Ladereihenfolge; InInterface gilt für den Abschnitt des Nutzers.
    /// </summary>
    UsedBy: TArray<TMcpUsesEntry>;
    /// <summary>Alle Abhängigkeiten, transitiv.</summary>
    AllUses: TArray<string>;
    /// <summary>Alle Nutzer, transitiv.</summary>
    AllUsedBy: TArray<string>;
    /// <summary>Je verwendeter Unit der kürzeste Weg zurück, wie die Regel uses-cycle.</summary>
    Cycles: TArray<TMcpUsesCycle>;
  end;

  /// <summary>Abhängigkeiten der Units der Gruppe, ohne Bibliotheks-Units.</summary>
  IMcpUnitDependencies = interface
    ['{2F7C94B1-6E0D-4A58-9C3B-71D5E8A20F46}']
    /// <summary>Abhängigkeiten zu AQuery; False, wenn die Unit nicht im Uses-Graphen steht.</summary>
    function TryRead(const AQuery: TMcpUnitDependencyQuery; out ADependencies: TMcpUnitDependencies): Boolean;
  end;

implementation

{ TMcpUnitDependencyQuery }

function TMcpUnitDependencyQuery.WantsUses: Boolean;
begin
  Result := Direction in [TMcpUsesDirection.Uses_, TMcpUsesDirection.Both];
end;

function TMcpUnitDependencyQuery.WantsUsedBy: Boolean;
begin
  Result := Direction in [TMcpUsesDirection.UsedBy, TMcpUsesDirection.Both];
end;

end.
