/// <summary>Vertrag des Hinweises „N offene Issues erwähnen diese Unit“ an der unit-Zeile.</summary>
/// <remarks>
/// Zwischen dem Dienst (Internals) und dem Zeichner (Hosting) von
/// issues.counts.editor (#2440). Beide Methoden antworten sofort aus der Ablage;
/// gefragt wird im Hintergrund. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.UnitCounts;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Counts;

const
  /// <summary>Höchstens so viele Kennungen nennt der Hinweis.</summary>
  cAtlasUnitCountKeys = 3;

type
  /// <summary>Offene Issues je Unit für den Editor.</summary>
  IAtlasUnitCounts = interface
    ['{63B8271A-73FA-4A90-9627-3AF19A115107}']
    /// <summary>Hinweis hinter der Zeile ALine von AFileName: True an der Zeile „unit …“, wenn offene Issues die Unit
    /// erwähnen; dann nennt ACount Zahl und Kennungen.</summary>
    function HintAt(const AFileName, ALine: string; out ACount: TAtlasMentionCount): Boolean;
    /// <summary>Klick auf den Hinweis: zeigt die Issues, die die Unit AFileName erwähnen.</summary>
    procedure Open(const AFileName: string);
  end;

implementation

end.
