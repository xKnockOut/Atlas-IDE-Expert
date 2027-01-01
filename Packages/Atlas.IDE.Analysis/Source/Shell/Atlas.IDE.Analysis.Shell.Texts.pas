/// <summary>Oberflächentexte des Moduls Analyse auf Deutsch und Englisch: Befehle und Menüeinträge
/// (#1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Analysis.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAnalysisTextId = (
    ArchitectureCommand, ArchitectureViewMenu, UnitRelationsCommand, UnitRelationsViewMenu, UnitDependenciesCommand,
    InterfaceCostRankingCommand, SymbolPathCommand, SymbolPathFromHere, HotspotsCommand, HotspotsViewMenu,
    ProjectUnitRelations, ProjectDependents, ProjectDependentsCount, RoleUnitHint, MenuGroupAnalysis, ModuleName);

  TAtlasAnalysisStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAnalysisTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAnalysisTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAnalysisTextId] of string = (
    ('Architekturübersicht',
     'Architektur',
     'Unit-Beziehungen',
     'Unit-Beziehungen',
     'Abhängigkeiten dieser Unit',
     'Teuerste Units bei interface-Änderungen',
     'Weg zwischen Symbolen …',
     'Weg von hier nach …',
     'Hotspots im Code',
     'Hotspots',
     'Unit-Beziehungen',
     'Abhängige Units',
     'Abhängige Units (%d)',
     'Legt eine Unit Ausgabeartefakt.Feature.Rolle.Sache an, mit uses nach den Importregeln der Rolle ' +
       '(docs/Architektur.md, Prüfregel architecture-role-import).',
     'Analyse',
     'Analyse'),
    ('Architecture overview',
     'Architecture',
     'Unit relations',
     'Unit relations',
     'Dependencies of this unit',
     'Most expensive units for interface changes',
     'Path between symbols …',
     'Path from here to …',
     'Code hotspots',
     'Hotspots',
     'Unit relations',
     'Dependent units',
     'Dependent units (%d)',
     'Creates a unit OutputArtifact.Feature.Role.Thing with a uses clause following the import rules of the role ' +
       '(docs/Architektur.md, rule architecture-role-import).',
     'Analysis',
     'Analysis'));

class function TAtlasAnalysisStrings.Text(AId: TAtlasAnalysisTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAnalysisStrings.Fmt(AId: TAtlasAnalysisTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
