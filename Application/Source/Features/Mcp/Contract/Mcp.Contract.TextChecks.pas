/// <summary>Was die prüfenden MCP-Werkzeuge vom Server brauchen: die Prüfregeln über einen Text.</summary>
/// <remarks>
/// Was get_diagnostics, hook_check, check_code, apply_code_action und explain_finding vom Server brauchen: die
/// Prüfregeln über einen Text, get_merge_risks (#3637) auch gegen eine Kopie des Index. Der Host verbindet es mit
/// Rules (Adapters.Mcp.TextChecks) und bindet dabei Regeln, Projekt und Symbole je Datei; die MCP-Werkzeuge kennen
/// nur diese Unit.</remarks>
unit Mcp.Contract.TextChecks;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract;

type
  /// <summary>Prüfregeln und Korrekturen über einen Text.</summary>
  IMcpTextChecks = interface
    ['{9B069E67-971F-4FA1-BA6E-8A63DC32C7B3}']
    /// <summary>Syntaxfehler, Sprachmerkmale und Treffer der Regeln in AText, dem Inhalt von AFileName (absoluter
    /// Pfad); ARelativePath (relativ zum Arbeitsordner) für Regeln, overrides und Ausschlüsse aus ASettings.
    /// </summary>
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <summary>Beginnt einen Lauf über alle Dateien des Projekts und liefert seine Nummer für EndProject. Bis dahin darf
    /// CheckInProject Befunde aus dem Befund-Cache übernehmen (#3957).</summary>
    function BeginProject: Integer;
    /// <summary>Wie Check für eine Datei des Laufs; ohne Befund-Cache genau wie Check.</summary>
    function CheckInProject(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <summary>Beendet den Lauf ARun und schreibt den Befund-Cache.</summary>
    procedure EndProject(ARun: Integer);
    /// <summary>Wie Check, aber gegen AIndex statt gegen den Index des Projekts (eine Kopie mit einem anderen
    /// Stand, get_merge_risks #3637, check_changes) und nur mit den Regeln ARules (Ids, Groß-/Kleinschreibung egal;
    /// leer = alle außer denen, die in den Rümpfen anderer Units lesen, und gespeicherten Abfragen).</summary>
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    /// <summary>Korrekturen und Unterdrückungen der Treffer in ARange samt try/finally um Create-Zuweisungen der
    /// Startzeile (#42), geprüft wie Check.</summary>
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

implementation

end.
