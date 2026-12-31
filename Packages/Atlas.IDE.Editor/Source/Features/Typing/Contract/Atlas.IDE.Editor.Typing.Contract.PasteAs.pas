/// <summary>Vertrag von „Einfügen als Delphi-Typen“: Anfrage, Antwort des Servers und Rechnungen für den
/// Editorteil.</summary>
/// <remarks>
/// Vertrag von „Einfügen als Delphi-Typen“ (#2558): Art und Antwort des Servers und die Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Typing.Hosting.PasteAs) braucht. Der Server (atlas.server.pasteAs) erkennt JSON und Tabellen in
/// der Zwischenablage und erzeugt den Code; gerechnet wird hier nur, was der Editor schickt und einfügt
/// (Atlas.IDE.Editor.Typing.Internals.PasteAs, bereitgestellt von Atlas.IDE.Editor.Typing.Providers.PasteAs).</remarks>
unit Atlas.IDE.Editor.Typing.Contract.PasteAs;

interface

uses
  System.JSON;

const
  /// <summary>Befehl des Servers.</summary>
  cAtlasPasteAsCommand = 'atlas.server.pasteAs';
  /// <summary>Wartezeit auf den Server; große JSON-Texte brauchen etwas.</summary>
  cAtlasPasteAsTimeoutMs = 10000;
  /// <summary>Vorgabe des Wurzelnamens in der Eingabe.</summary>
  cAtlasPasteAsDefaultRoot = 'TRoot';

type
  {$SCOPEDENUMS ON}
  /// <summary>Was der Server erkannt hat; Invalid bei ungültiger Antwort.</summary>
  TAtlasPasteAsKind = (Invalid, None, Json, Table, TooLarge);
  {$SCOPEDENUMS OFF}

  TAtlasPasteAsAnswer = record
    Kind: TAtlasPasteAsKind;
    /// <summary>Ganze Zeilen samt Zeilenende; leer ohne Code.</summary>
    Code: string;
  end;

  /// <summary>Was der Editor schickt: Datei, Zeile der Einfügestelle (0-basiert), Inhalt der Zwischenablage,
  /// Wurzelname, Art der Objekte (editor.pasteAs.objectKind) und Einrückung.</summary>
  TAtlasPasteAsRequest = record
    Uri: string;
    Line: Integer;
    Text: string;
    RootName: string;
    ObjectKind: string;
    TabSize: Integer;
    InsertSpaces: Boolean;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasPasteAsRules = interface
    ['{5B8E2D47-9C13-4A6F-B0E8-71D4C2A39F56}']
    /// <summary>Einfügen als Delphi-Typen gibt es in Pascal-Quelltexten (.pas, .dpr, .dpk, .inc).</summary>
    function Handles(const AFileName: string): Boolean;
    /// <summary>JSON-Argumente [uri, line, text, {rootName, objectKind}, {tabSize, insertSpaces}].</summary>
    function Arguments(const ARequest: TAtlasPasteAsRequest): string;
    /// <summary>Antwort des Servers; Kind Invalid bei nil oder unbekannter Form.</summary>
    function ReadAnswer(AValue: TJSONValue): TAtlasPasteAsAnswer;
    /// <summary>AText mit ACode am Anfang der Zeile ALine (0-basiert; hinter dem Ende: angehängt); Zeilenenden des
    /// Codes wie in AText.</summary>
    function Inserted(const AText: string; ALine: Integer; const ACode: string): string;
    /// <summary>Zeilen von ACode.</summary>
    function LineCount(const ACode: string): Integer;
  end;

implementation

end.
