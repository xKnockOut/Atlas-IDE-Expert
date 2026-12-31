/// <summary>Oberflächentexte der Code Lens mit Code-Metriken auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Analyse auf Deutsch und Englisch (#1455): Code Lens mit Code-Metriken (#66, #1756).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Analysis.MetricsLens.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasMetricsLensTextId = (
    MetricsLensLines, MetricsLensDepth, MetricsLensCyclomatic, MetricsLensCognitive, MetricsLensParameters,
    MetricsLensLimit, MetricsLensMembers, MetricsLensUses, MetricsLensOperands, MetricsLensLocals, MetricsLensExits,
    MetricsLensInheritance, MetricsLensInheritanceAtLeast);

  TAtlasMetricsLensStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMetricsLensTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMetricsLensTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMetricsLensTextId] of string = (
    ('%d Zeilen',
     'Tiefe %d',
     'zyklomatisch %d',
     'kognitiv %d',
     '%d Parameter',
     '%s (> %d)',
     '%d Member',
     '%d Units im uses',
     'Operanden %d',
     '%d lokale',
     '%d Ausstiege',
     'Vererbungstiefe %d',
     'Vererbungstiefe mindestens %d'),
    ('%d lines',
     'depth %d',
     'cyclomatic %d',
     'cognitive %d',
     '%d parameters',
     '%s (> %d)',
     '%d members',
     '%d units in uses',
     'operands %d',
     '%d locals',
     '%d exits',
     'inheritance depth %d',
     'inheritance depth at least %d'));

class function TAtlasMetricsLensStrings.Text(AId: TAtlasMetricsLensTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMetricsLensStrings.Fmt(AId: TAtlasMetricsLensTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
