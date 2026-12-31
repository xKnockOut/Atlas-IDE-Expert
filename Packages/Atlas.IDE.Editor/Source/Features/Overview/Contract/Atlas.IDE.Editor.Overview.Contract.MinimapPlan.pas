/// <summary>Vertrag der Minimap: was sie aus Quelltext und Gliederung wissen muss.</summary>
/// <remarks>
/// Das Hosting der Minimap (#873) zeichnet Strecken je Wort, Überschriften und die Routine am Cursor; gelesen und
/// gerechnet wird dahinter. Zeilen und Spalten sind 0-basiert.</remarks>
unit Atlas.IDE.Editor.Overview.Contract.MinimapPlan;

interface

uses
  Atlas.Plugin.Outline.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Strecke; sie bestimmt die Farbe.</summary>
  TAtlasMinimapRunKind = (Plain, Keyword, StringLiteral, Comment, Number);
{$SCOPEDENUMS OFF}

  /// <summary>Strecke eines Worts in Spalten, Tabulatoren ausgeklappt.</summary>
  TAtlasMinimapRun = record
    /// <summary>Erste Spalte.</summary>
    Start: Integer;
    /// <summary>Spalte hinter dem Wort.</summary>
    Stop: Integer;
    /// <summary>Art des Worts.</summary>
    Kind: TAtlasMinimapRunKind;
  end;

  /// <summary>Strecken einer Zeile von links nach rechts.</summary>
  TAtlasMinimapLine = TArray<TAtlasMinimapRun>;
  /// <summary>Strecken je Zeile.</summary>
  TAtlasMinimapLines = TArray<TAtlasMinimapLine>;

  /// <summary>Überschrift eines Typs oder einer Routine.</summary>
  TAtlasMinimapHeading = record
    /// <summary>Anfangszeile.</summary>
    Line: Integer;
    /// <summary>Name aus der Gliederung.</summary>
    Text: string;
    /// <summary>Typ (Klasse, Record, Interface); sonst Routine.</summary>
    IsType: Boolean;
  end;

  /// <summary>Überschriften, aufsteigend nach Zeile.</summary>
  TAtlasMinimapHeadings = TArray<TAtlasMinimapHeading>;

  /// <summary>Rechnung der Minimap; zustandslos, Runs darf ein Hintergrund-Thread rufen.</summary>
  IAtlasMinimapPlan = interface
    ['{B0EABEBF-5661-4467-91A1-92937FCF3757}']
    /// <summary>Strecken je Zeile von ALines: Wörter der Syntaxfärbung, an Leerraum getrennt, bis zur Spalte
    /// AMaxColumn; Tabulatoren sind ATabWidth breit.</summary>
    function Runs(const ALines: TArray<string>; AMaxColumn, ATabWidth: Integer): TAtlasMinimapLines;
    /// <summary>Überschriften für Klassen, Records und Interfaces sowie für Routinen außerhalb von Typen (Rümpfe im
    /// implementation-Teil und globale Routinen).</summary>
    function Headings(const ANodes: TAtlasOutlineNodes): TAtlasMinimapHeadings;
    /// <summary>Innerste Routine, die ALine enthält; False ohne, dann sind beide Zeilen -1.</summary>
    function MethodAt(const ANodes: TAtlasOutlineNodes; ALine: Integer; out AStartLine, AEndLine: Integer): Boolean;
  end;

implementation

end.
