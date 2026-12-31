/// <summary>Marken des Moduls Tests hinter dem Zeilenende im Editor: Ablauf bestimmt Inhalt, Ansicht
/// zeichnet.</summary>
/// <remarks>
/// Marken des Moduls Tests hinter dem Zeilenende im Editor (#3093): Code Lens „Test ausführen“ (#69, #585), Marke
/// „getestet von“ (#1778) und „n von m Methoden getestet“ (#1783). Der Ablauf bestimmt Zeilen, Beschriftungen und
/// Farben und führt Klicks aus; die Ansicht zeichnet die Knöpfe, merkt ihre Rechtecke und meldet Klicks.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Lens;

interface

uses
  System.Types;

{$SCOPEDENUMS ON}

type
  /// <summary>Farbe eines Knopfs: Akzent, grau, grün, rot oder gelb.</summary>
  TAtlasTestLensTone = (Accent, Muted, Passed, Failed, Warn);
  /// <summary>Knopf einer Marke: ausführen, „Debuggen“ (#585), „Debuggen bis zum Fehlschlag“ (#2403), „Vergleichen“
  /// (#1779), „Tabelle“ (#1879), „Benchmark messen“ (#2622); die Marken „getestet von“ und „n von m“ haben nur Run.
  /// </summary>
  TAtlasTestLensButton = (Run, Debug, DebugFailure, Compare, Table, Benchmark);

  /// <summary>Ein Knopf; Caption '' = keiner.</summary>
  TAtlasTestLensPill = record
    Caption: string;
    Tone: TAtlasTestLensTone;
  end;

  /// <summary>Eine Marke, wie sie zu zeichnen ist.</summary>
  TAtlasTestLensItem = record
    /// <summary>Zeile (0-basiert).</summary>
    Line: Integer;
    /// <summary>Anker für das Ausblenden am Element (#628).</summary>
    Anchor: string;
    /// <summary>Veralteter Stand (#1770): Schrift kursiv.</summary>
    Italic: Boolean;
    /// <summary>Knöpfe von links nach rechts.</summary>
    Pills: array[TAtlasTestLensButton] of TAtlasTestLensPill;
  end;

  /// <summary>Stand der Marken einer Art; alle Aufrufe im Hauptthread.</summary>
  IAtlasTestsLensModel = interface
    ['{8A2927BE-5BF2-4815-977D-1A18BC120955}']
    /// <summary>Takt: der obere Editor zeigt AFileName mit AText (AFileName '' ohne Unit). Neu zeichnen lässt der
    /// Ablauf über den Rückruf, den er von der Shell bekommt.</summary>
    procedure Tick(const AFileName, AText: string);
    /// <summary>Marken zeigen und Klicks annehmen (Einstellungen, Sicherung).</summary>
    function Wanted: Boolean;
    /// <summary>Gibt es Marken, die gezeichnet sein können?</summary>
    function Showing: Boolean;
    /// <summary>Datei der Marken.</summary>
    function FileName: string;
    /// <summary>Zahl der Marken; Indizes gelten bis zum nächsten Takt.</summary>
    function Count: Integer;
    /// <summary>Marke an ALine (0-basiert) mit dem Text ALineText im Editor; -1 ohne (verschoben).</summary>
    function ItemAt(ALine: Integer; const ALineText: string): Integer;
    /// <summary>Marke AIndex mit Beschriftungen und Farben zum Stand jetzt.</summary>
    function Item(AIndex: Integer): TAtlasTestLensItem;
    /// <summary>Klick auf Knopf AButton der Marke AIndex an AAt (Bildschirm), mit Strg AList; im Mausereignis.
    /// Der Ablauf merkt die Marke sofort und reiht die Handlung ein (danach setzt der Editor den Cursor).</summary>
    procedure Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean; const AAt: TPoint);
  end;

implementation

end.
