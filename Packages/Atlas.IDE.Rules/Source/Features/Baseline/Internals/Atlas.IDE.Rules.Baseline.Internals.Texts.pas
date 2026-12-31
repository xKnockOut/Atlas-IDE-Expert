/// <summary>Texte der Wartung von Baseline und Unterdrückungen auf Deutsch und Englisch (#1455, #97, #147).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.Baseline.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesMaintenanceTextId = (BaselineCount, BaselineNone, SuppressionRow, SuppressionsNone);

  TAtlasRulesMaintenanceStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesMaintenanceTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesMaintenanceTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesMaintenanceTextId] of string = (
    ('%d Treffer in %d Einträgen',
     'Keine Baseline im aktiven Projekt',
     '%s: %d (ungenutzt %d, in %d Dateien)',
     'Keine Unterdrückungen'),
    ('%d findings in %d entries',
     'No baseline in the active project',
     '%s: %d (unused %d, in %d files)',
     'No suppressions'));

{ TAtlasRulesMaintenanceStrings }

class function TAtlasRulesMaintenanceStrings.Text(AId: TAtlasRulesMaintenanceTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesMaintenanceStrings.Fmt(AId: TAtlasRulesMaintenanceTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
