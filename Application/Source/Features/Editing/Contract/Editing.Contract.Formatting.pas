/// <summary>Schnittstelle des Formatierers für andere Teile des Servers (#1358).</summary>
/// <remarks>
/// Text nach einem Stil formatieren und die Abweichungen beschreiben. Ein Host-Adapter reicht sie an Konsumenten wie
/// die MCP-Werkzeuge weiter (Adapters.Mcp.Formatting). Erzeugt in Editing.Composition.</remarks>
unit Editing.Contract.Formatting;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Formatting.Contract,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>Was formatiert werden soll.</summary>
  TEditingFormatRequest = record
    Text: string;
    Style: TFormatStyle;
    /// <summary>Datei, Symbole und Include-Suche für die Syntaxprüfung.</summary>
    Source: TPascalSource;
    /// <summary>True: ganze Datei; sonst die Zeilen FirstLine bis LastLine (0-basiert, einschließlich).</summary>
    WholeFile: Boolean;
    FirstLine: Integer;
    LastLine: Integer;
  end;

  /// <summary>Abweichung von den Formatregeln.</summary>
  TEditingFormatDeviation = record
    /// <summary>Zeile im Original, 0-basiert.</summary>
    Line: Integer;
    Message: string;
  end;

  TEditingFormatResult = record
    /// <summary>Ergebnis; bei Syntaxfehlern gleich dem Original.</summary>
    Formatted: string;
    /// <summary>Formatted weicht vom Original ab.</summary>
    Changed: Boolean;
    Deviations: TArray<TEditingFormatDeviation>;
    HasSyntaxError: Boolean;
    /// <summary>Erster Syntaxfehler, nur mit HasSyntaxError; Zeile 0-basiert.</summary>
    SyntaxErrorLine: Integer;
    SyntaxErrorMessage: string;
    /// <summary>Ein zweiter Lauf auf Formatted ändert nichts mehr.</summary>
    Stable: Boolean;
  end;

  IEditingFormatting = interface
    ['{F5430700-FD16-4D4D-B38C-F6CE4EC37F98}']
    /// <summary>Prüft auf Syntaxfehler, formatiert und beschreibt die Abweichungen.</summary>
    function Check(const ARequest: TEditingFormatRequest): TEditingFormatResult;
    /// <summary>Wie Check mit den Typen der Kommandozeile (--format-check, --format-write): AText nach AStyle in
    /// AScope; ASource nennt Datei, Symbole und Include-Suche.</summary>
    function Run(const AText: string; const AStyle: TFormatStyle; const AScope: TFormatScope;
      const ASource: TPascalSource): TFormatOutcome;
    /// <summary>Formatregeln für AFileName ohne Optionen eines Editors: .editorconfig von der Platte über den
    /// Vorgaben, darüber die in AConfigured ausdrücklich gesetzten Werte (#43).</summary>
    function StyleOf(const AFileName: string; const AConfigured: TFormatStyle): TFormatStyle;
  end;

implementation

end.
