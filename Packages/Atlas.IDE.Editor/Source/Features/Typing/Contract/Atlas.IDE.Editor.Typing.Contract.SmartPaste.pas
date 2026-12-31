/// <summary>Vertrag von „Einfügen mit uses-Ergänzung“ (#515): Modus, Einrückung, Analyse und Rechnungen für den
/// Editorteil.</summary>
/// <remarks>Gerechnet wird in Atlas.IDE.Editor.Typing.Internals.SmartPaste, bereitgestellt von
/// Atlas.IDE.Editor.Typing.Providers.SmartPaste.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.SmartPaste;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

const
  /// <summary>Befehl des Servers.</summary>
  cAtlasSmartPasteCommand = 'atlas.server.pasteUses';
  /// <summary>Reindent ohne Spalte vom Server: die Heuristik bestimmt sie.</summary>
  cAtlasSmartPasteNoColumn = -1;

type
  {$SCOPEDENUMS ON}
  TAtlasPasteMode = (Off, UsesOnly, IndentOnly, Both);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile der Einrückung: in Zeile Line (relativ zur ersten Zeile des Blocks) die ersten Remove
  /// Zeichen durch Indent ersetzen.</summary>
  TAtlasIndentEdit = record
    Line: Integer;
    Remove: Integer;
    Indent: string;
  end;

  /// <summary>Maße der Einrückung beim Einfügen: Tabulatorweite, Schritt eines Blocks und Spalte vom Server nach der
  /// Blockstruktur (#1832; cAtlasSmartPasteNoColumn für die Heuristik).</summary>
  TAtlasPasteIndent = record
    TabWidth: Integer;
    Step: Integer;
    Column: Integer;
    /// <summary>Einrückung aus Tabweite, Einrückschritt und Spalte der Einfügestelle.</summary>
    class function Create(ATabWidth, AStep, AColumn: Integer): TAtlasPasteIndent; static;
  end;

  /// <summary>Mehrdeutiger Bezeichner: Units zur Wahl, Chosen = Index oder -1 (keine).</summary>
  TAtlasPasteChoice = record
    Name: string;
    Units: TArray<string>;
    Chosen: Integer;
  end;

  TAtlasPasteAnalysis = record
    Valid: Boolean;
    Units: TArray<string>;
    Choices: TArray<TAtlasPasteChoice>;
  end;

  /// <summary>Antwort des Servers zu den gewählten Units.</summary>
  TAtlasPasteUses = record
    Edit: TLspWorkspaceEdit;
    /// <summary>Ergänzte Units.</summary>
    Added: TArray<string>;
    /// <summary>Davon die, die wegen eines Zirkelbezugs in die uses-Klausel des implementation-Teils kommen.</summary>
    Moved: TArray<string>;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasSmartPasteRules = interface
    ['{B7CC5FCB-5BBF-4B83-8828-AAF3AAA3FEAB}']
    /// <summary>Modus aus editor.smartPaste ("both", "uses", "indent"); alles andere ist Off.</summary>
    function ModeOf(const AValue: string): TAtlasPasteMode;
    /// <summary>Ergänzt der Modus die uses-Klausel?</summary>
    function WantsUses(AMode: TAtlasPasteMode): Boolean;
    /// <summary>Rückt der Modus den eingefügten Block ein?</summary>
    function WantsIndent(AMode: TAtlasPasteMode): Boolean;
    /// <summary>Zählt das als Einfügen eines Blocks (Zeilenumbruch oder ab MinChars Zeichen)?</summary>
    function Qualifies(const AText: string): Boolean;
    /// <summary>Stehen die Zeilen APasted direkt vor dem Cursor? ALines: die letzten Length(APasted) Zeilen des
    /// Puffers bis zur Cursorzeile; ACaret: Zeichenindex (0-basiert) in der letzten. AStart: Zeichenindex des
    /// Anfangs in ALines[0].</summary>
    function Match(const ALines: TArray<string>; ACaret: Integer; const APasted: TArray<string>;
      out AStart: Integer): Boolean;
    /// <summary>Einrückung für den eingefügten Block APasted; APrefix: Zeile vor der Einfügestelle, AAbove: die
    /// nächste nicht leere Zeile darüber ('' ohne). False ohne Änderung.</summary>
    function Reindent(const APrefix, AAbove: string; const APasted: TArray<string>;
      const AIndent: TAtlasPasteIndent; out AEdits: TArray<TAtlasIndentEdit>): Boolean;
    /// <summary>Führt Anfang und Ende des eingefügten Blocks mit der Einrückung AEdits mit: AStartCharacter in Zeile 0,
    /// AEndCharacter in der letzten Zeile ALastLine.</summary>
    procedure MoveEnds(const AEdits: TArray<TAtlasIndentEdit>; ALastLine: Integer; var AStartCharacter,
      AEndCharacter: Integer);
    /// <summary>Antwort des Servers ohne gewählte Units; Valid = False ohne gültige Antwort.</summary>
    function ReadAnalysis(AValue: TJSONValue): TAtlasPasteAnalysis;
    /// <summary>Antwort des Servers mit gewählten Units; ohne gültige Antwort eine leere Änderung.</summary>
    function ReadUses(AValue: TJSONValue): TAtlasPasteUses;
    /// <summary>Eindeutige und gewählte Units ohne Doppelte.</summary>
    function Selected(const AAnalysis: TAtlasPasteAnalysis): TArray<string>;
    /// <summary>Namen für die Überschrift: höchstens MaxNamed, dann „…“.</summary>
    function Named(const AUnits: TArray<string>): string;
    /// <summary>JSON-Argumente [uri, range] bzw. [uri, range, [Units]] (Zeilen und Zeichen 0-basiert).</summary>
    function Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer):
      string; overload;
    /// <summary>Wie oben, mit den gewählten Units als drittem Argument.</summary>
    function Arguments(const AUri: string; AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer;
      const AUnits: TArray<string>): string; overload;
    /// <summary>Einfügen mit Einrückung gibt es in Pascal-Quelltexten (.pas, .dpr, .dpk, .inc).</summary>
    function Handles(const AFileName: string): Boolean;
    /// <summary>Fehlende uses-Einträge bietet es nur in Units und Programmen an.</summary>
    function OffersUses(const AFileName: string): Boolean;
  end;

implementation

class function TAtlasPasteIndent.Create(ATabWidth, AStep, AColumn: Integer): TAtlasPasteIndent;
begin
  Result.TabWidth := ATabWidth;
  Result.Step := AStep;
  Result.Column := AColumn;
end;

end.
