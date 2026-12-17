/// <summary>Texte der Fenster der Refactorings im Editor auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Fenster der Refactorings im Editor (#3093) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Texte der Abläufe stehen in
/// Atlas.IDE.Editor.Refactoring.Texts.</remarks>
unit Atlas.IDE.Editor.Refactoring.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRefactoringUiTextId = (
    SigTitle, SigCancel, SigPreviewButton, SigModeOverload, SigModeCallers, SigModeForced, SigVirtual, SigFieldName,
    SigFieldType, SigFieldModifier, SigFieldValue, SigAdd, SigRemove, SigUp, SigDown, SigColName, SigColType,
    SigColModifier, SigColValue, SigNewName, SigBadName, SigDuplicate, SigMissingType, SigMissingValue,
    SigAfterDefault, SigTypesFixed, ExtractMembersName, ExtractMembersUnit, ExtractMembersOwnUnit,
    ExtractMembersColMember, ExtractMembersColKind, ExtractMembersColVisibility, ExtractMembersColReason,
    ExtractMembersAll, ExtractMembersNone, ExtractMembersPreview, ExtractMembersCancel, ExtractMembersBadName,
    ExtractMembersSameName, ExtractMembersNoMembers, ExtractMembersBadUnit, ExtractMembersMethod,
    ExtractMembersProperty, ExtractMembersField, ExtractMembersAbstractMethod, ExtractMembersAbstract,
    ExtractMembersTakeNeeds, ExtractMembersMissing, ExtractMembersTarget, ExtractMembersTargets,
    ExtractMembersTargetItem, ExtractMembersNoTarget, ExtractMembersOverrideSiblings, ExtractMembersKeepAbstract,
    ChoicesText, ChoicesApply, ChoicesCancel, ExtractMembersFieldName, ExtractMembersRewriteCallers,
    ExtractMembersBadField);

  TAtlasRefactoringUiStrings = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasRefactoringUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRefactoringUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRefactoringUiTextId] of string = (
    ( 'Signatur ändern: %s',
     'Abbrechen',
     'Vorschau …',
     'Neue Parameter: alte Signatur als Überladung behalten (Aufrufer bleiben unverändert)',
     'Neue Parameter: alle Aufrufer ändern',
     'nicht möglich bei Interface-Methoden und gebundenen Ereignissen',
     'Überladung bei virtuellen Methoden ebenfalls virtual',
     '&Name:',
     '&Typ:',
     '&Modifizierer:',
     'Wert für die &Aufrufer:',
     '&Hinzufügen',
     '&Entfernen',
     'Nach &oben',
     'Nach &unten',
     'Name',
     'Typ',
     'Modifizierer',
     'Wert / Standard',
     'Neu',
     '„%s“ ist kein gültiger Parametername.',
     'Der Parameter „%s“ steht zweimal in der Liste.',
     'Für den neuen Parameter „%s“ fehlt der Typ.',
     'Für den neuen Parameter „%s“ fehlt der Wert, den die bisherigen Aufrufer übergeben.',
     'Der neue Parameter „%s“ stünde hinter einem Parameter mit Standardwert. Bitte weiter vorn einfügen.',
     'Die Methode ist an %s gebunden; der Ereignistyp stammt nicht aus dem Projekt. Parameter lassen sich nur ' +
     'umbenennen.',
     'Name:',
     'Ziel-Unit:',
     '%s (diese Unit)',
     'Mitglied',
     'Art',
     'Sichtbarkeit',
     'Hinweis',
     'Alle',
     'Keine',
     'Vorschau …',
     'Abbrechen',
     '„%s“ ist kein gültiger Bezeichner.',
     'Der neue Typ darf nicht wie die Klasse heißen.',
     'Bitte mindestens ein Mitglied wählen.',
     '„%s“ ist kein gültiger Unit-Name.',
     'Methode',
     'Property',
     'Feld',
     'Methode (abstrakt)',
     'Nur abstrakt',
     'Abhängigkeiten',
     '„%s“ benutzt „%s“: bitte mitnehmen oder abstrakt deklarieren.',
     'Ziel:',
     'Nachfahren:',
     '%s (%s)',
     'Bitte mindestens ein Ziel wählen.',
     'Gleichnamige Methoden anderer Nachfahren überschreiben (override)',
     'Methoden im Vorfahren abstrakt lassen (Nachfahren überschreiben sie)',
     'Diese Stellen werden mit ersetzt. Abgewählte Stellen bleiben unverändert.',
     'Weiter',
     'Abbrechen',
     'Feld:',
     'Aufrufer umschreiben statt weiterleiten',
     '„%s“ ist kein gültiger Feldname.'),
    ( 'Change signature: %s',
     'Cancel',
     'Preview …',
     'New parameters: keep the old signature as an overload (callers stay unchanged)',
     'New parameters: change all callers',
     'not possible for interface methods and bound events',
     'Make the overload virtual as well for virtual methods',
     '&Name:',
     '&Type:',
     '&Modifier:',
     'Value for &callers:',
     '&Add',
     '&Remove',
     'Move &up',
     'Move &down',
     'Name',
     'Type',
     'Modifier',
     'Value / default',
     'New',
     '“%s” is not a valid parameter name.',
     'The parameter “%s” appears twice in the list.',
     'The new parameter “%s” has no type.',
     'The new parameter “%s” has no value for the existing callers.',
     'The new parameter “%s” would follow a parameter with a default value. Please insert it further up.',
     'The method is bound to %s; the event type does not come from the project. Parameters can only be renamed.',
     'Name:',
     'Target unit:',
     '%s (this unit)',
     'Member',
     'Kind',
     'Visibility',
     'Note',
     'All',
     'None',
     'Preview …',
     'Cancel',
     '“%s” is not a valid identifier.',
     'The new type must not have the class''s name.',
     'Select at least one member.',
     '“%s” is not a valid unit name.',
     'Method',
     'Property',
     'Field',
     'Method (abstract)',
     'Abstract only',
     'Dependencies',
     '“%s” uses “%s”: take it along or declare it abstract.',
     'Target:',
     'Descendants:',
     '%s (%s)',
     'Select at least one target.',
     'Override methods of the same name in other descendants',
     'Keep the methods abstract in the ancestor (descendants override them)',
     'These places are replaced as well. Deselected places stay unchanged.',
     'Continue',
     'Cancel',
     'Field:',
     'Rewrite callers instead of forwarding',
     '“%s” is not a valid field name.'));

{ TAtlasRefactoringUiStrings }

class function TAtlasRefactoringUiStrings.Text(AId: TAtlasRefactoringUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRefactoringUiStrings.Fmt(AId: TAtlasRefactoringUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
