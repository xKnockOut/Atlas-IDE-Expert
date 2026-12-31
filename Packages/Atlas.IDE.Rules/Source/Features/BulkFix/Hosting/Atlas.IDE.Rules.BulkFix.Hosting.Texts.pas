/// <summary>Oberflächentexte der Vorschau der Sammelkorrektur auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Vorschau der Sammelkorrektur (#1352).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.BulkFix.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesFixPreviewTextId = (
    FixPreviewTitle, FixPreviewRejected, FixPreviewCycle, FixPreviewSelection, FixPreviewApply, FixPreviewCancel);

  TAtlasRulesFixPreviewStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesFixPreviewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesFixPreviewTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesFixPreviewTextId] of string = (
    ('Sichere Korrekturen: %s',
     '%s: verworfen, die Korrektur ergäbe neue Syntaxfehler',
     '%s: Kreis %s, nicht korrigiert',
     '%d Korrekturen in %d Dateien gewählt',
     'Korrigieren',
     'Abbrechen'),
    ('Safe fixes: %s',
     '%s: rejected, the fix would cause new syntax errors',
     '%s: cycle %s, not fixed',
     '%d fixes in %d files selected',
     'Fix',
     'Cancel'));

{ TAtlasRulesFixPreviewStrings }

class function TAtlasRulesFixPreviewStrings.Text(AId: TAtlasRulesFixPreviewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesFixPreviewStrings.Fmt(AId: TAtlasRulesFixPreviewTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
