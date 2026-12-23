/// <summary>Oberflächentexte des Fensters „Unit aufteilen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Unit aufteilen“ (#2154) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Analysis.UnitSplit.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnitSplitTextId = (
    UnitSplitCommand, UnitSplitTitle, UnitSplitSummary, UnitSplitGroups, UnitSplitGroupCaption,
    UnitSplitKeeps, UnitSplitUses, UnitSplitColumnUnit, UnitSplitColumnUses,
    UnitSplitColumnLines, UnitSplitWarnings, UnitSplitWarnCycle, UnitSplitWarnWidelyUsed, UnitSplitWarnMembers,
    UnitSplitWarnToInterface, UnitSplitNoWarnings, UnitSplitNewGroup, UnitSplitPreview, UnitSplitCancel,
    UnitSplitCalculating, UnitSplitProblemSingle, UnitSplitProblemEmptyName, UnitSplitProblemBadName,
    UnitSplitProblemDuplicate, UnitSplitProblemKeeper, UnitSplitProblemCycle, UnitSplitNoServer, UnitSplitNoUnit,
    UnitSplitFailed, UnitSplitNoAnswer, UnitSplitPreviewHint, UnitSplitApply, UnitSplitDone, UnitSplitNoCodeEdits,
    UnitSplitServerWarning);

  TAtlasUnitSplitStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasUnitSplitTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnitSplitTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitSplitTextId] of string = (
    ('Unit aufteilen …',
     'Unit aufteilen: %s',
     '%s: %d Codezeilen, Grenze %d. Deklarationen zwischen Gruppen ziehen; F2 benennt eine Gruppe um.',
     'Gruppen',
     '%s (%d Codezeilen)',
     '%s (bleibt)',
     'uses zwischen den Gruppen',
     'Unit',
     'Verwendet',
     'Codezeilen',
     'Warnungen',
     '%s liegt auf einem Zyklus aus uses im interface.',
     '%s brauchen viele Gruppen; eine eigene Gruppe (….Internals) liegt nahe.',
     'Private oder geschützte Mitglieder, die eine andere Gruppe braucht: %s.',
     '%s: ins interface kommen %s.',
     'Keine Warnungen.',
     'Neue Gruppe',
     'Vorschau …',
     'Abbrechen',
     'Rechne …',
     'Mindestens zwei Gruppen brauchen Deklarationen.',
     'Eine Gruppe hat keinen Namen.',
     '„%s“ ist kein gültiger Unit-Name.',
     'Der Unit-Name %s kommt mehrfach vor.',
     'Eine Gruppe muss %s heißen; sie bleibt die Ausgangsunit.',
     '%s liegt auf einem Zyklus im interface: Deklarationen anders verteilen.',
     'Unit aufteilen: Der Server läuft nicht.',
     'Unit aufteilen: Im Editor ist keine Unit offen.',
     'Unit aufteilen: %s',
     'Unit aufteilen: Keine Antwort vom Server (refactoring.splitUnit aus oder Unit nicht lesbar).',
     '%d neue Units, %d Änderungen in %d Dateien.',
     'Aufteilen',
     'Unit aufteilen: %s in %d Units aufgeteilt.',
     'Unit aufteilen: Änderungen am Code sind nicht verfügbar.',
     'Unit aufteilen, Hinweis: %s'),
    ('Split unit…',
     'Split unit: %s',
     '%s: %d code lines, limit %d. Drag declarations between groups; F2 renames a group.',
     'Groups',
     '%s (%d code lines)',
     '%s (stays)',
     'uses between the groups',
     'Unit',
     'Uses',
     'Code lines',
     'Warnings',
     '%s is on a cycle of uses in the interface.',
     '%s is needed by many groups; consider a group of its own (….Internals).',
     'Private or protected members another group needs: %s.',
     '%s: moving into the interface: %s.',
     'No warnings.',
     'New group',
     'Preview…',
     'Cancel',
     'Calculating…',
     'At least two groups need declarations.',
     'A group has no name.',
     '“%s” is not a valid unit name.',
     'The unit name %s occurs more than once.',
     'One group must be named %s; it stays the original unit.',
     '%s is on a cycle in the interface: distribute the declarations differently.',
     'Split unit: the server is not running.',
     'Split unit: no unit is open in the editor.',
     'Split unit: %s',
     'Split unit: no answer from the server (refactoring.splitUnit off or unit not readable).',
     '%d new units, %d changes in %d files.',
     'Split',
     'Split unit: %s split into %d units.',
     'Split unit: code changes are not available.',
     'Split unit, note: %s'));

class function TAtlasUnitSplitStrings.Text(AId: TAtlasUnitSplitTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnitSplitStrings.Fmt(AId: TAtlasUnitSplitTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
