/// <summary>Datentypen der Merge-Konfliktblöcke: Wahl, Block und Zeilen (#1892).</summary>
/// <remarks>
/// Datentypen der Merge-Konfliktblöcke (#1892), gemeinsam für den Server und das Plugin; erkannt und aufgelöst werden
/// die Blöcke in Atlas.Text.ConflictMarkers.</remarks>
unit Atlas.Text.ConflictMarkers.Contract;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Wahl beim Auflösen: eigene, andere oder beide Fassungen (eigene zuerst, ohne Basis).</summary>
  TConflictChoice = (Mine, Theirs, Both);

  /// <summary>Ein vollständiger Konfliktblock; Zeilen 0-basiert, Seiten ohne Zeilenumbruch.</summary>
  TConflictBlock = record
    StartLine: Integer;
    /// <summary>Zeile von "|||||||"; -1 ohne Basis (Zweiwege).</summary>
    BaseLine: Integer;
    SeparatorLine: Integer;
    EndLine: Integer;
    MineLabel: string;
    BaseLabel: string;
    TheirsLabel: string;
    Mine: TArray<string>;
    Base: TArray<string>;
    Theirs: TArray<string>;
  end;

  /// <summary>Ganze Zeilen First bis vor Next (0-basiert).</summary>
  TConflictLines = record
    First: Integer;
    Next: Integer;
  end;

implementation

end.
