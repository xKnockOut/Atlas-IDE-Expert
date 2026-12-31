/// <summary>Oberflächentexte der Unit-Beziehungen und der Kosten einer interface-Änderung auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Analyse auf Deutsch und Englisch (#1455): Unit-Beziehungen (#593) und Kosten einer
/// interface-Änderung (#554). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein
/// Sprachwechsel braucht daher keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.
/// </remarks>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnitRelationsTextId = (
    UnitRelationsCaption, UnitRelationsUses, UnitRelationsUsedBy, UnitRelationsLibrary, UnitRelationsInterface,
    UnitRelationsImplementation, UnitRelationsCycle, UnitRelationsCyclePath, UnitRelationsUnused,
    UnitRelationsRepeated, UnitRelationsRecompile, UnitRelationsRecompileOne, UnitRelationsNotInGraph,
    UnitRelationsDirect, UnitRelationsAllLevels, UnitRelationsFilterHint, UnitRelationsMoveImplementation,
    UnitRelationsMoveInterface, UnitRelationsRemove, UnitRelationsCopyPath, UnitRelationsNoFile, UnitRelationsLoading,
    UnitRelationsNoServer, UnitRelationsFailed, UnitRelationsEditFailed, UnitRelationsEditRefused,
    UnitRelationsEditAction, InterfaceCostStatus, InterfaceCostStatusOne, InterfaceCostHint, InterfaceCostMore,
    InterfaceCostPending, InterfaceCostPendingHint, UnitRelationsOnlyImplementation,
    UnitRelationsOnlyImplementationHint, UnitRelationsUsedByInterface, UnitRelationsUsedByImplementation,
    UnitRelationsUsesInterface, UnitRelationsUsesImplementation, UnitRelationsMovable, DependentsTitle,
    DependentsNoServer);

  TAtlasUnitRelationsStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasUnitRelationsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnitRelationsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitRelationsTextId] of string = (
    ('Unit-Beziehungen',
     'Verwendet (%d)',
     'Wird verwendet von (%d)',
     'Bibliothek (%d)',
     'intf',
     'impl',
     'Zyklus',
     'Zyklus über interface-uses: %s',
     'ungenutzt',
     'siehe oben',
     '%d Units neu übersetzen',
     '1 Unit neu übersetzen',
     'Nicht im Index: nur die uses der Datei',
     'direkt',
     'alle Ebenen',
     'Units filtern',
     'In implementation verschieben',
     'In interface verschieben',
     'Eintrag entfernen',
     'Pfad kopieren',
     'Keine Pascal-Datei im Editor',
     'Beziehungen werden geladen …',
     'Der Atlas-Server läuft nicht',
     'Keine Antwort vom Atlas-Server',
     'uses nicht geändert: %s',
     'Der Server hat die Änderung abgelehnt (Liste mit Direktiven oder Kommentaren, Programm, Eintrag wird verwendet)',
     'uses ändern',
     'interface-Änderung: %d Units werden neu kompiliert',
     'interface-Änderung: 1 Unit wird neu kompiliert',
     'Eine Änderung im interface von %s übersetzt neu: %s. Klick: Abhängigkeiten dieser Unit',
     '%s und %d weitere',
     'interface-Änderung: wird berechnet …',
     'Atlas baut den Uses-Graphen für dieses Projekt im Hintergrund auf. Klick: Abhängigkeiten dieser Unit',
     'nur in implementation gebraucht',
     '%s wird nur im implementation-Teil gebraucht: ins implementation-uses verschieben, dann kostet eine Änderung dort weniger',
     'über interface-uses (%d)',
     'über implementation-uses (%d)',
     'Interface (%d)',
     'Implementation (%d)',
     '%d ins implementation-uses verschiebbar',
     'Units, die %s verwenden (%d)',
     'Abhängige Units: Atlas-Server läuft nicht'),
    ('Unit relations',
     'Uses (%d)',
     'Used by (%d)',
     'Library (%d)',
     'intf',
     'impl',
     'cycle',
     'Cycle over interface uses: %s',
     'unused',
     'see above',
     '%d units to recompile',
     '1 unit to recompile',
     'Not indexed: only the uses of the file',
     'direct',
     'all levels',
     'Filter units',
     'Move to implementation',
     'Move to interface',
     'Remove entry',
     'Copy path',
     'No Pascal file in the editor',
     'Loading relations …',
     'The Atlas server is not running',
     'No answer from the Atlas server',
     'uses not changed: %s',
     'The server refused the change (list with directives or comments, program, entry in use)',
     'Change uses',
     'interface change: %d units will be recompiled',
     'interface change: 1 unit will be recompiled',
     'A change in the interface of %s recompiles: %s. Click: dependencies of this unit',
     '%s and %d more',
     'interface change: calculating …',
     'Atlas is building the uses graph for this project in the background. Click: dependencies of this unit',
     'only needed in implementation',
     '%s is only needed in the implementation part: move it to the implementation uses, then a change there costs less',
     'via interface uses (%d)',
     'via implementation uses (%d)',
     'Interface (%d)',
     'Implementation (%d)',
     '%d movable to the implementation uses',
     'Units using %s (%d)',
     'Dependent units: Atlas server is not running'));

class function TAtlasUnitRelationsStrings.Text(AId: TAtlasUnitRelationsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnitRelationsStrings.Fmt(AId: TAtlasUnitRelationsTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
