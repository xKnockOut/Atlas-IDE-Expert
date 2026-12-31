/// <summary>Vertrag von „Einrückung beim Tippen“: gefragter Stand, Antwort und Rechnungen für den Editorteil.</summary>
/// <remarks>
/// Vertrag von „Einrückung beim Tippen“ (#1827): Stand, Antwort und die Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Typing.Hosting.SmartIndent, .Hosting.Ghost) braucht. Gerechnet wird in
/// Atlas.IDE.Editor.Typing.Internals.SmartIndent; Atlas.IDE.Editor.Typing.Providers.SmartIndent stellt das als
/// IAtlasSmartIndentRules bereit.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.SmartIndent;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Contract;

const
  /// <summary>Befehl des Servers.</summary>
  cAtlasSmartIndentCommand = 'atlas.server.smartIndent';
  /// <summary>Viertes Argument: begin getippt.</summary>
  cAtlasSmartIndentBeginMode = 'begin';
  /// <summary>Beim Tippen: lieber nichts tun als spät noch einrücken.</summary>
  cAtlasSmartIndentTimeoutMs = 1500;

type
  /// <summary>Stand, für den gefragt wurde.</summary>
  TAtlasSmartIndentAsked = record
    FileName: string;
    /// <summary>Neue Zeile, 0-basiert.</summary>
    Line: Integer;
    /// <summary>Text der neuen Zeile und der Zeile darüber.</summary>
    LineText: string;
    PreviousText: string;
    /// <summary>Stand aus Datei, neuer Zeile (0-basiert), ihrem Text und dem Text der Zeile darüber.</summary>
    class function Create(const AFileName: string; ALine: Integer; const ALineText, APreviousText: string):
      TAtlasSmartIndentAsked; static;
  end;

  TAtlasSmartIndentAnswer = record
    Edits: TArray<TLspTextEdit>;
    Cursor: TLspTextPosition;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasSmartIndentRules = interface
    ['{FC49A627-4D12-4080-9A60-4E900EEEF93B}']
    /// <summary>Soll Atlas nach Enter fragen? Nicht unter einer Zeile "/befehl" (Schnellbefehl, #293).</summary>
    function Applies(const APreviousText: string): Boolean;
    /// <summary>Pascal-Quelltext (.pas, .dpr, .dpk, .inc)? Nur dort fragt Atlas.</summary>
    function IsSource(const AFileName: string): Boolean;
    /// <summary>Argumente als JSON-Text: URI, Zeile, Editor-Optionen; AColumnOnly für das Einfügen.</summary>
    function Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces, AColumnOnly: Boolean):
      string; overload;
    /// <summary>Wie oben mit Modus AMode als viertem Argument ('' ohne).</summary>
    function Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces: Boolean;
      const AMode: string): string; overload;
    /// <summary>Die Zeile enthält nur begin, und die Schreibmarke (ACursorIndex, 0-basiert) steht direkt dahinter.
    /// </summary>
    function TypedBegin(const ALineText: string; ACursorIndex: Integer): Boolean;
    /// <summary>Gilt die Antwort auf "begin getippt" für AAsked noch? Wie StillValid, die Schreibmarke aber hinter
    /// begin.</summary>
    function StillTyped(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine, ACursorIndex: Integer):
      Boolean;
    /// <summary>Antwort nach Enter; False bei null oder ungültiger Antwort.</summary>
    function ReadAnswer(const AValue: TJSONValue; out AAnswer: TAtlasSmartIndentAnswer): Boolean;
    /// <summary>Antwort im Spaltenmodus; False bei null.</summary>
    function ReadColumn(const AValue: TJSONValue; out AColumn: Integer): Boolean;
    /// <summary>Gilt die Antwort für AAsked noch? ANow: Stand jetzt; ACursorCharacter: Schreibmarke in der neuen
    /// Zeile (0-basiert), ACursorLine ihre Zeile.</summary>
    function StillValid(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine, ACursorCharacter: Integer):
      Boolean;
  end;

implementation

class function TAtlasSmartIndentAsked.Create(const AFileName: string; ALine: Integer;
  const ALineText, APreviousText: string): TAtlasSmartIndentAsked;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.LineText := ALineText;
  Result.PreviousText := APreviousText;
end;

end.
