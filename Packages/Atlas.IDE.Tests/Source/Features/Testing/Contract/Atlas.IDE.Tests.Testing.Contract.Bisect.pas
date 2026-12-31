/// <summary>Ergebnis der Suche nach dem Verursacher eines reihenfolgeabhängigen Fehlschlags für das Fenster.</summary>
/// <remarks>
/// Ergebnis der Suche nach dem Verursacher eines reihenfolgeabhängigen Fehlschlags (#2400) für das Fenster; Texte und
/// Namen bereitet der Ablauf vor (Atlas.IDE.Tests.Testing.Internals.BisectRun), das Fenster zeigt sie nur.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Bisect;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Wahl im Fenster „Verursacher suchen“.</summary>
  TAtlasBisectChoice = (
    /// <summary>Geschlossen.</summary>
    Close,
    /// <summary>Zum gewählten Verursacher springen.</summary>
    GoToCulprit,
    /// <summary>Zieltest und alle Verursacher im Debugger ausführen.</summary>
    DebugBoth);
{$SCOPEDENUMS OFF}

  /// <summary>Was das Fenster zeigt: die Aussage, die Verursacher (ein Test oder die kleinste Gruppe) und die Zahlen
  /// der Suche.</summary>
  TAtlasBisectInfo = record
    /// <summary>„X wird rot, wenn Y vorher läuft.“ bzw. „X wird rot, wenn diese 3 Tests vorher laufen:“.</summary>
    Summary: string;
    /// <summary>Verursacher in der Reihenfolge der Läufe, ein Name je Zeile.</summary>
    Culprits: TArray<string>;
    /// <summary>„11 Läufe in 3:40 min.“</summary>
    Stats: string;
  end;

implementation

end.
