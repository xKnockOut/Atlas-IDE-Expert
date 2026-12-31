/// <summary>Vertrag von „Blockkommentar umschalten“: Einstellungen, Ergebnis und Rechnungen für den
/// Editorteil.</summary>
/// <remarks>
/// Vertrag von „Blockkommentar umschalten“ (#703): Einstellungen, Ergebnis und die Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Typing.Hosting.BlockComment) braucht. Gerechnet wird in
/// Atlas.IDE.Editor.Typing.Internals.BlockComment; Atlas.IDE.Editor.Typing.Providers.BlockComment stellt das als
/// IAtlasBlockCommentRules bereit.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.BlockComment;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Bevorzugte Form (keys.toggleBlockComment.style).</summary>
  TAtlasBlockCommentStyle = (Braces, Parens);

  /// <summary>Wenn } und *) vorkommen (keys.toggleBlockComment.fallback).</summary>
  TAtlasBlockCommentFallback = (LineComments, Refuse);

  /// <summary>Was ohne Markierung kommentiert wird (keys.toggleBlockComment.withoutSelection).</summary>
  TAtlasBlockCommentScope = (Statement, Line);

  TAtlasBlockCommentKind = (None, Added, Removed, LineComments, Refused);
  {$SCOPEDENUMS OFF}

  TAtlasBlockCommentOptions = record
    Style: TAtlasBlockCommentStyle;
    Fallback: TAtlasBlockCommentFallback;
    /// <summary>Mehrzeilig: Kommentarzeichen in eigene Zeilen.</summary>
    OwnLines: Boolean;
    Scope: TAtlasBlockCommentScope;
    /// <summary>Vorgaben: { }, // als Rückfall, Zeichen an Anfang und Ende, Anweisung.</summary>
    class function Defaults: TAtlasBlockCommentOptions; static;
  end;

  TAtlasBlockCommentResult = record
    Kind: TAtlasBlockCommentKind;
    /// <summary>Neuer Text; bei None und Refused der alte.</summary>
    Lines: TArray<string>;
    /// <summary>Markierung danach; ohne Markierung beide gleich (Cursor).</summary>
    SelectionStart: TLspTextPosition;
    SelectionEnd: TLspTextPosition;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasBlockCommentRules = interface
    ['{72C148B0-7035-4EF2-998D-9CF8C3A2C89C}']
    /// <summary>Umschalten für die Markierung ASelectionStart bis ASelectionEnd; sind beide gleich, gilt das als
    /// Cursor ohne Markierung.</summary>
    function Toggle(const ALines: TArray<string>; const ASelectionStart, ASelectionEnd: TLspTextPosition;
      const AOptions: TAtlasBlockCommentOptions): TAtlasBlockCommentResult;
    /// <summary>Werte der Einstellungen ("braces"/"parens", "lineComments"/"refuse", "statement"/"line").
    /// </summary>
    function StyleOf(const AValue: string): TAtlasBlockCommentStyle;
    /// <summary>Wert von keys.toggleBlockComment.fallback; nur "refuse" lehnt ab, sonst Zeilenkommentare.</summary>
    function FallbackOf(const AValue: string): TAtlasBlockCommentFallback;
    /// <summary>Wert von keys.toggleBlockComment.withoutSelection; nur "line" nimmt die Zeile, sonst die
    /// Anweisung.</summary>
    function ScopeOf(const AValue: string): TAtlasBlockCommentScope;
  end;

implementation

class function TAtlasBlockCommentOptions.Defaults: TAtlasBlockCommentOptions;
begin
  Result.Style := TAtlasBlockCommentStyle.Braces;
  Result.Fallback := TAtlasBlockCommentFallback.LineComments;
  Result.OwnLines := False;
  Result.Scope := TAtlasBlockCommentScope.Statement;
end;

end.
