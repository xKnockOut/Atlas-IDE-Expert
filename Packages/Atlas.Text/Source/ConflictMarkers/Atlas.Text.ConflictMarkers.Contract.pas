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
    /// <summary>Zeile der Anfangsmarke (sieben Kleiner-Zeichen).</summary>
    StartLine: Integer;
    /// <summary>Zeile der Basismarke (sieben senkrechte Striche); -1 ohne Basis (Zweiwege).</summary>
    BaseLine: Integer;
    /// <summary>Zeile der Trennmarke (sieben Gleichheitszeichen).</summary>
    SeparatorLine: Integer;
    /// <summary>Zeile der Endmarke (sieben Größer-Zeichen).</summary>
    EndLine: Integer;
    /// <summary>Bezeichnung hinter der Anfangsmarke.</summary>
    MineLabel: string;
    /// <summary>Bezeichnung hinter der Basismarke.</summary>
    BaseLabel: string;
    /// <summary>Bezeichnung hinter der Endmarke.</summary>
    TheirsLabel: string;
    /// <summary>Zeilen der eigenen Fassung.</summary>
    Mine: TArray<string>;
    /// <summary>Zeilen der Basis; leer ohne.</summary>
    Base: TArray<string>;
    /// <summary>Zeilen der anderen Fassung.</summary>
    Theirs: TArray<string>;
  end;

  /// <summary>Ganze Zeilen First bis vor Next (0-basiert).</summary>
  TConflictLines = record
    /// <summary>Erste Zeile.</summary>
    First: Integer;
    /// <summary>Zeile hinter der letzten.</summary>
    Next: Integer;
  end;

implementation

end.
