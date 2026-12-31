/// <summary>Oberflächentexte des Assistenten „Eigene Prüfregel“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Assistent „Eigene Prüfregel“ (#1821).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.CustomRule.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesCustomTextId = (
    RulesGalleryNoProject, RulesGalleryAdded, RulesGalleryFailed);

  TAtlasRulesCustomStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesCustomTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesCustomTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesCustomTextId] of string = (
    ('Eigene Prüfregel: Kein Projekt geöffnet.',
     'Eigene Prüfregel: neue Schicht „%s“ in forbidden-uses von %s; verbotene Units unter „deny“ eintragen.',
     'Eigene Prüfregel: %s nicht geschrieben.'),
    ('Custom rule: No project open.',
     'Custom rule: new layer “%s” in forbidden-uses of %s; enter the forbidden units under “deny”.',
     'Custom rule: %s not written.'));

{ TAtlasRulesCustomStrings }

class function TAtlasRulesCustomStrings.Text(AId: TAtlasRulesCustomTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesCustomStrings.Fmt(AId: TAtlasRulesCustomTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
