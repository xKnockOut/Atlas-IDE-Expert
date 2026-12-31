/// <summary>Vertrag der geänderten Mitglieder in der Gliederung: Änderungen je Knoten und ihre Berechnung.</summary>
/// <remarks>
/// Quelle ist der Vergleich der Versionsverwaltung mit der Vergleichsbasis (#2576). Wie Marken und gelöschte Zeilen in
/// der Liste stehen, entscheidet das Fenster.</remarks>
unit Atlas.IDE.Editor.Outline.Contract.Changes;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Outline.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Stand eines Eintrags gegenüber der Vergleichsbasis: gleich, ganz neu oder geändert.</summary>
  TAtlasOutlineNodeChange = (None, Added, Modified);
{$SCOPEDENUMS OFF}

  /// <summary>Änderungen einer Gliederung, je Knoten; alle Felder leer ohne Vergleichsstand.</summary>
  TAtlasOutlineChangeSet = record
    /// <summary>Punkt vor dem Namen.</summary>
    Marks: TArray<TAtlasOutlineNodeChange>;
    /// <summary>Selbst geändert: Treffer des Filters „Nur geänderte“.</summary>
    Own: TArray<Boolean>;
    /// <summary>Je Typ: gelöschte Zeilen außerhalb seiner Mitglieder; sonst 0.</summary>
    Deleted: TArray<Integer>;
  end;

  /// <summary>Zuordnung der geänderten Zeilen zu den Einträgen der Gliederung.</summary>
  IAtlasOutlineChangePlan = interface
    ['{91B6E3AD-7F48-4C05-B2D9-0A8E4C6F3D17}']
    /// <summary>AChanges mit hinzugefügten und gelöschten Blöcken so weit unten, wie derselbe Vergleich es zulässt;
    /// ein geänderter Block gibt dabei seine überzähligen Zeilen ab, wenn sie sich verschieben lassen. ALines sind
    /// die Zeilen des Puffers.</summary>
    function Aligned(const AChanges: TAtlasLineChangeList; const ALines: TArray<string>): TAtlasLineChangeList;
    /// <summary>Änderungen AChanges (Zeilen des Puffers) auf die Knoten ANodes verteilt.</summary>
    function Build(const ANodes: TAtlasOutlineNodes; const AChanges: TAtlasLineChangeList): TAtlasOutlineChangeSet;
  end;

implementation

end.
