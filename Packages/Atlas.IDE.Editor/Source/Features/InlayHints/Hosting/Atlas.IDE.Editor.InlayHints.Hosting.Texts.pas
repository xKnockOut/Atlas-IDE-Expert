/// <summary>Texte der Inlay-Hints auf Deutsch und Englisch, dazu die Texte der Marken als Record des Contracts.
/// </summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.InlayHints.Hosting.Texts;

interface

uses
  Atlas.IDE.Editor.InlayHints.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Marken: „braucht kein Self“ (#686) und die Vorlage „definiert %s“ (#860).</summary>
  TAtlasInlayUiTextId = (MethodWithoutSelf, DefineFormat);

  /// <summary>Texte der Inlay-Hints.</summary>
  TAtlasInlayUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasInlayUiTextId): string; static;
    /// <summary>Texte der Marken in der Sprache von Atlas, für den Speicher der Marken.</summary>
    class function Marks: TAtlasInlayTexts; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasInlayUiTextId] of string = (
    ('braucht kein Self',
     'definiert %s'),
    ('Self unused',
     'defines %s'));

{ TAtlasInlayUiTexts }

class function TAtlasInlayUiTexts.Text(AId: TAtlasInlayUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasInlayUiTexts.Marks: TAtlasInlayTexts;
begin
  Result.MethodWithoutSelf := Text(TAtlasInlayUiTextId.MethodWithoutSelf);
  Result.DefineFormat := Text(TAtlasInlayUiTextId.DefineFormat);
end;

end.
