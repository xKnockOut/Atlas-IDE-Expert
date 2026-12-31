/// <summary>Vertrag von „Typ des markierten Ausdrucks“: Antwort, Zeilen und Texte des Tooltips, gezeigter Stand,
/// Rechnungen.</summary>
/// <remarks>
/// Vertrag von „Typ des markierten Ausdrucks“ (#689): Daten der Antwort, Zeilen und Texte des Tooltips, gezeigter
/// Stand und die Rechnungen, die der Editorteil (Atlas.IDE.Editor.ExpressionType.Hosting.Command) braucht.
/// Gerechnet wird in Atlas.IDE.Editor.ExpressionType.Internals.Answer; Atlas.IDE.Editor.ExpressionType.Providers.Answer
/// stellt das als IAtlasExpressionTypeAnswers bereit.</remarks>
unit Atlas.IDE.Editor.ExpressionType.Contract;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Contract;

const
  /// <summary>Befehl des Servers.</summary>
  cAtlasExpressionTypeCommand = 'atlas.server.expressionType';

type
  /// <summary>Implizite Umwandlung eines Teilausdrucks.</summary>
  TAtlasExpressionConversion = record
    Expression: string;
    FromType: string;
    ToType: string;
    /// <summary>True: umgewandelt (etwa Variant zu string); False: erweitert (Integer zu Int64).</summary>
    Convert: Boolean;
  end;

  /// <summary>Antwort des Servers auf atlas.server.expressionType.</summary>
  TAtlasExpressionTypeInfo = record
    /// <summary>Bereich des beschriebenen Ausdrucks (Zeilen und Zeichen ab 0).</summary>
    Range: TLspRange;
    Expression: string;
    TypeName: string;
    /// <summary>Grundtyp eines Alias; '' ohne Alias.</summary>
    BaseName: string;
    /// <summary>Deklaration des Typs; FileName '' ohne Fundort.</summary>
    FileName: string;
    Line: Integer;
    Character: Integer;
    Conversions: TArray<TAtlasExpressionConversion>;
    /// <summary>Signatur der gewählten Überladung; '' ohne.</summary>
    Overload: string;
    HasValue: Boolean;
    Value: Int64;
    /// <summary>Wert eines Gleitkomma-, Text- oder Mengenausdrucks (#2561), wie der Server ihn schreibt; '' ohne.
    /// </summary>
    ValueText: string;
    /// <summary>noExpression, unknownName, operator, noResult, unknown; '' ohne Fehler.</summary>
    Error: string;
    ErrorDetail: string;
    /// <summary>Ist die Deklaration des Typs bekannt (FileName nicht leer)?</summary>
    function HasLocation: Boolean;
    /// <summary>Typ oder Fehler vorhanden: verwertbare Antwort.</summary>
    function Usable: Boolean;
    /// <summary>Ganzzahl oder Wert als Text vorhanden (#2561).</summary>
    function HasAnyValue: Boolean;
  end;

  {$SCOPEDENUMS ON}
  TAtlasExpressionTypeRowKind = (Expression, TypeName, Value, Conversion, Overload, Error, Hint, Action);
  /// <summary>Was ein Klick auf eine Zeile tut (#2561): nichts, Payload kopieren, die Markierung durch Payload
  /// ersetzen bzw. Payload als Kommentar hinter den Ausdruck setzen.</summary>
  TAtlasExpressionTypeAction = (None, Copy, Insert, Comment);
  {$SCOPEDENUMS OFF}

  TAtlasExpressionTypeRow = record
    Kind: TAtlasExpressionTypeRowKind;
    Text: string;
    /// <summary>Anklickbar (Sprung zur Deklaration des Typs).</summary>
    Link: Boolean;
    /// <summary>Steht in der Zeile davor, abgesetzt mit „ · “ (Schreibweisen des Werts, Aktionen; #2561).</summary>
    Join: Boolean;
    Action: TAtlasExpressionTypeAction;
    /// <summary>Text, den Action kopiert bzw. einsetzt.</summary>
    Payload: string;
    /// <summary>Anklickbar: Sprung oder Aktion.</summary>
    function Clickable: Boolean;
  end;

  /// <summary>Texte des Tooltips; die UI füllt sie aus Atlas.Plugin.Localization.Strings. Format-Texte mit %s.
  /// </summary>
  TAtlasExpressionTypeTexts = record
    /// <summary>„= %s“.</summary>
    Value: string;
    /// <summary>„%s: %s wird zu %s erweitert“ (Ausdruck, von, nach).</summary>
    Widen: string;
    /// <summary>„%s: %s wird zu %s umgewandelt“.</summary>
    Convert: string;
    /// <summary>„Überladung: %s“.</summary>
    Overload: string;
    NoExpression: string;
    /// <summary>„Kein Typ: unbekannter Name %s“.</summary>
    UnknownName: string;
    /// <summary>„Kein Typ: %s passt nicht zu %s und %s“ (Operator, linker und rechter Typ).</summary>
    OperatorMismatch: string;
    /// <summary>„Kein Typ: %s passt nicht zu %s“ (Operator, Typ des Operanden).</summary>
    OperatorUnary: string;
    /// <summary>„Kein Typ: %s liefert keinen Wert“.</summary>
    NoResult: string;
    /// <summary>„Kein Typ: %s nicht auflösbar“.</summary>
    Unknown: string;
    /// <summary>„%s erneut: umschließender Ausdruck“ (Tastenkürzel); '' = keine Zeile.</summary>
    Expand: string;
    /// <summary>„Wert einsetzen“ (#2561); '' = keine Aktionszeile.</summary>
    InsertValue: string;
    /// <summary>„Als Kommentar anhängen“ (#2561); '' = keine solche Aktion.</summary>
    AppendComment: string;
  end;

  /// <summary>Was der Tooltip gerade zeigt; für die Entscheidung über das Erweitern.</summary>
  TAtlasExpressionTypeShown = record
    Active: Boolean;
    FileName: string;
    Text: string;
    /// <summary>Markierung bzw. Schreibmarke beim Zeigen.</summary>
    Selection: TLspRange;
    /// <summary>Bereich des gezeigten Ausdrucks.</summary>
    Range: TLspRange;
  end;

  /// <summary>Teil einer Zeile, den die Hervorhebung des Ausdrucks deckt; Zeichen ab 0, Ende ausschließlich.
  /// </summary>
  TAtlasExpressionTypeSpan = record
    Start: Integer;
    Stop: Integer;
  end;

  /// <summary>Rechnungen des Features für den Editorteil.</summary>
  IAtlasExpressionTypeAnswers = interface
    ['{342AE9F5-C5EB-4E26-BEA1-88B0420ECEDD}']
    /// <summary>[uri, {start, end}, {expand, conversions, constValue}].</summary>
    function Arguments(const AUri: string; const ARange: TLspRange; AExpand, AConversions,
      AConstValue: Boolean): string;
    /// <summary>Antwort lesen; False bei leerer oder fremder Antwort (dann ist AInfo.Usable False).</summary>
    function Read(const AAnswer: TJSONValue; out AInfo: TAtlasExpressionTypeInfo): Boolean;
    /// <summary>Zeilen des Tooltips in der Reihenfolge der Anzeige; ARadix zeigt Ganzzahlen zusätzlich
    /// hexadezimal und binär (#2561, hints.expressionType.radix).</summary>
    function Rows(const AInfo: TAtlasExpressionTypeInfo; const ATexts: TAtlasExpressionTypeTexts;
      ARadix: Boolean): TArray<TAtlasExpressionTypeRow>;
    /// <summary>Bereich und expand für das nächste Drücken.</summary>
    procedure NextRequest(const AShown: TAtlasExpressionTypeShown; const AFileName, AText: string;
      const ASelection: TLspRange; out ARange: TLspRange; out AExpand: Boolean);
    /// <summary>Beim Erweitern ohne größeren Ausdruck bleibt der Tooltip stehen.</summary>
    function KeepShown(AExpand: Boolean; const AInfo: TAtlasExpressionTypeInfo): Boolean;
    /// <summary>Teil von Zeile ALine (ab 0, Länge ALength), den ARange deckt; False ohne.</summary>
    function SpanOnLine(const ARange: TLspRange; ALine, ALength: Integer;
      out ASpan: TAtlasExpressionTypeSpan): Boolean;
    /// <summary>Typ des Ausdrucks gibt es in Pascal-Quelltexten (.pas, .dpr, .dpk, .inc).</summary>
    function Handles(const AFileName: string): Boolean;
  end;

  /// <summary>Befehle des Features für Tasten, Menü und Editor-Ereignisse; leer (Default), solange das Feature nicht
  /// läuft. Die Composition des Features füllt sie aus dem Hosting.</summary>
  TAtlasExpressionTypeActions = record
    /// <summary>Befehl „Typ des Ausdrucks“.</summary>
    Command: TProc;
    /// <summary>Beim Wechsel der Ansicht schließen.</summary>
    Dismiss: TProc;
    /// <summary>Jede Änderung schließt.</summary>
    Modified: TProc;
  end;

implementation

{ TAtlasExpressionTypeInfo }

function TAtlasExpressionTypeInfo.HasLocation: Boolean;
begin
  Result := FileName <> '';
end;

function TAtlasExpressionTypeInfo.Usable: Boolean;
begin
  Result := (TypeName <> '') or (Error <> '');
end;

function TAtlasExpressionTypeInfo.HasAnyValue: Boolean;
begin
  Result := HasValue or (ValueText <> '');
end;

{ TAtlasExpressionTypeRow }

function TAtlasExpressionTypeRow.Clickable: Boolean;
begin
  Result := Link or (Action <> TAtlasExpressionTypeAction.None);
end;

end.
