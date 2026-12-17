/// <summary>Oberflächentexte der Atlas-Spalte und der Rekursionssymbole auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Atlas-Spalte (#768) und der Rekursionssymbole (#623) auf Deutsch und Englisch. Die Sprache
/// bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Gemeinsame Texte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Editor.Gutter.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasGutterTextId = (
    RecursionTipDirect, RecursionTipChain, GutterSeverityError, GutterSeverityWarning, GutterSeverityHint,
    GutterAllActions, GutterNoFix, GutterOverridesTitle, GutterOverriddenTitle, GutterActionTitle, GutterActionText,
    GutterFixesFailed);

  TAtlasGutterTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasGutterTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasGutterTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasGutterTextId] of string = (
    ('Rekursion: ruft sich selbst auf',
     'Rekursion über %d Methoden',
     'Fehler',
     'Warnung',
     'Hinweis',
     'Alle Code-Aktionen …',
     'Keine Korrektur verfügbar.',
     'Überschreibt',
     'Überschrieben in',
     'Code-Aktionen verfügbar',
     'Ein Klick öffnet die Code-Aktionen dieser Zeile.',
     'Korrekturen nicht abrufbar: %s'),
    ('Recursion: calls itself',
     'Recursion over %d methods',
     'Error',
     'Warning',
     'Hint',
     'All code actions …',
     'No fix available.',
     'Overrides',
     'Overridden in',
     'Code actions available',
     'Click opens the code actions for this line.',
     'Fixes not available: %s'));

{ TAtlasGutterTexts }

class function TAtlasGutterTexts.Text(AId: TAtlasGutterTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasGutterTexts.Fmt(AId: TAtlasGutterTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
