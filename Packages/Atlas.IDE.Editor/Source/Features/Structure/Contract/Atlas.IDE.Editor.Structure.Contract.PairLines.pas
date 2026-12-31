/// <summary>Vertrag der Paaranalyse je Zeile (#514): Klammer- und Blockpaare, Blocklinien und Bänder lokaler
/// Routinen in Editorspalten.</summary>
/// <remarks>
/// Das Hosting (Atlas.IDE.Editor.Structure.Hosting.Pairs) holt sich mit IAtlasPairAnalysis je Stand des Puffers einmal
/// ein IAtlasPairLines und fragt es beim Zeichnen je Lauf und Zeile. Die Rechnung steht in
/// Atlas.IDE.Editor.Structure.Internals.PairLines.</remarks>
unit Atlas.IDE.Editor.Structure.Contract.PairLines;

interface

uses
  Atlas.Plugin.Editor.Contract.Pairs;

type
  /// <summary>Blocklinie in einer Zeile.</summary>
  TAtlasPairLineGuide = record
    /// <summary>1-basierte Editorspalte, vor der die Linie steht (Tabs aufgelöst).</summary>
    Column: Integer;
    Depth: Integer;
    /// <summary>Verschachtelung der Routine des Blocks (#1788).</summary>
    Routine: Integer;
    /// <summary>Zeile des Öffners.</summary>
    First: Boolean;
    /// <summary>Zeile des Schließers.</summary>
    Last: Boolean;
  end;

  /// <summary>Zeichen eines Textlaufs, das zu einem Paar gehört.</summary>
  TAtlasPairMark = record
    /// <summary>0-basiert im Text des Laufs.</summary>
    Index: Integer;
    /// <summary>Klammer oder Blockwort; Character ist die 1-basierte Editorspalte (Tabs aufgelöst).</summary>
    Token: TAtlasPairToken;
  end;

  /// <summary>Woraus die Paare je Zeile gerechnet werden.</summary>
  TAtlasPairSource = record
    Text: string;
    TabWidth: Integer;
    /// <summary>Besitzer (if, then, procedure …) mitfärben und Blocklinien ab der Anweisung (#653).</summary>
    Owners: Boolean;
    /// <summary>Färbung lokaler Routinen (highlight.nestedRoutines, #1788).</summary>
    RoutineStyle: string;
    /// <summary>Lokale Routinen als Band hinterlegen (highlight.nestedRoutineBand, #1788).</summary>
    RoutineBand: Boolean;
  end;

  /// <summary>Paare, Blocklinien und Bänder eines Texts, unveränderlich. Zeilen sind 0-basiert.</summary>
  IAtlasPairLines = interface
    ['{FB312606-A84F-47AD-80DC-9E83D858F8F5}']
    /// <summary>Gilt die Analyse noch für ASource? Eine geänderte Tabweite allein zählt nicht.</summary>
    function Current(const ASource: TAtlasPairSource): Boolean;
    /// <summary>Zeichen des Laufs AText ab Editorspalte AColumn der Zeile ALine, die zu einem Paar gehören. False,
    /// wenn der Lauf in der analysierten Zeile nicht an dieser Stelle steht.</summary>
    function RunMarks(ALine: Integer; const AText: string; AColumn: Integer;
      out AMarks: TArray<TAtlasPairMark>): Boolean;
    /// <summary>Blocklinien, die die Zeile ALine kreuzen; leer außerhalb des Texts.</summary>
    function Guides(ALine: Integer): TArray<TAtlasPairLineGuide>;
    /// <summary>True, wenn die Zeile ALine des Editors mit dem Text AText der analysierten gleicht (Leerraum am Ende
    /// zählt nicht).</summary>
    function LineMatches(ALine: Integer; const AText: string): Boolean;
    /// <summary>Tiefe und Verschachtelung des innersten Bands lokaler Routinen in Zeile ALine; False ohne
    /// Band.</summary>
    function BandAt(ALine: Integer; out ADepth, ARoutine: Integer): Boolean;
  end;

  /// <summary>Rechnet die Paare je Zeile.</summary>
  IAtlasPairAnalysis = interface
    ['{5D9271CC-51B8-4BCD-8BE1-016BEB3E26AE}']
    /// <summary>Paare, Blocklinien und Bänder zu ASource.</summary>
    function Analyze(const ASource: TAtlasPairSource): IAtlasPairLines;
  end;

implementation

end.
