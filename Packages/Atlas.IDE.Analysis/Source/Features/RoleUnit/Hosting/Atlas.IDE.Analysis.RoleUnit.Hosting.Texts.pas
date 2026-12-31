/// <summary>Oberflächentexte des Assistenten „Unit nach Architekturrolle“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Analyse auf Deutsch und Englisch (#1455): Assistent „Unit nach Architekturrolle“
/// (#1821). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel
/// braucht daher keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Analysis.RoleUnit.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRoleUnitTextId = (
    RoleUnitCommand, RoleUnitPrefix, RoleUnitFeature, RoleUnitRole, RoleUnitThing, RoleUnitRoot, RoleUnitRootShort,
    RoleUnitPreview, RoleUnitOwn, RoleUnitForeign, RoleUnitCreate, RoleUnitCancel, RoleUnitNoPrefix,
    RoleUnitBadPrefix, RoleUnitNoFeature, RoleUnitBadFeature, RoleUnitReservedFeature, RoleUnitBadThing,
    RoleUnitReservedThing, RoleUnitFailed);

  TAtlasRoleUnitStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRoleUnitTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRoleUnitTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRoleUnitTextId] of string = (
    ('Unit nach Architekturrolle …',
     'Ausgabeartefakt:',
     'Feature:',
     'Rolle:',
     'Sache:',
     'Wurzel des Features (ohne Rolle)',
     'Wurzel',
     'Unit: %s',
     'Darf aus dem eigenen Feature importieren: %s',
     'Darf aus fremden Features importieren: %s',
     'Anlegen',
     'Abbrechen',
     'Das Ausgabeartefakt fehlt.',
     'Ausgabeartefakt: nur Bezeichner, durch Punkte getrennt.',
     'Das Feature fehlt.',
     'Feature: ein Bezeichner ohne Punkt.',
     'Feature: Rollenbezeichner (Contract, Core …) sind reserviert.',
     'Sache: nur Bezeichner, durch Punkte getrennt.',
     'Sache: Rollenbezeichner (Contract, Core …) sind reserviert.',
     'Unit nach Architekturrolle: %s'),
    ('Unit by architecture role…',
     'Output artifact:',
     'Feature:',
     'Role:',
     'Thing:',
     'Feature root (no role)',
     'Root',
     'Unit: %s',
     'May import from its own feature: %s',
     'May import from other features: %s',
     'Create',
     'Cancel',
     'The output artifact is missing.',
     'Output artifact: identifiers separated by dots only.',
     'The feature is missing.',
     'Feature: one identifier without a dot.',
     'Feature: role names (Contract, Core …) are reserved.',
     'Thing: identifiers separated by dots only.',
     'Thing: role names (Contract, Core …) are reserved.',
     'Unit by architecture role: %s'));

class function TAtlasRoleUnitStrings.Text(AId: TAtlasRoleUnitTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRoleUnitStrings.Fmt(AId: TAtlasRoleUnitTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
