unit Editing.NestedRoutines.Shared;

// Gemeinsames von „Lokale Routine und Methode ineinander umwandeln“ (#663): die Texte der Aktionen in beiden
// Sprachen und Hilfen, die Herauslösen und Einbetten beide brauchen.

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts,
  Editing.RoutineParts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TNestedRoutinesText = (NoTree, NoLocalRoutine, UnsupportedForm, ClassNotInTheFile, ResultOfTheOuterRoutine,
    CallsTheOuterRoutine, UsesTheLocalRoutine, UsesTheLocalType, WritesTheConstant, HasNoType,
    AnAnonymousMethodCaptures, UnsupportedParameters, IsNotOnlyCalled, HeaderNotReadable,
    ClassDeclarationCannotBeExtended, ChangedCalls, LiesInTheLocalRoutine, NoRoutineOfTheImplementation, Overloaded,
    DeclarationMissing, NotPrivate, VirtualMessageOrOverloaded, UsedViaAnotherObject, NotExactlyOneCall,
    NotUsedAsACall, CallerIsNotARoutine, CallerIsNotAMethod, NoParametersPassedThrough, AMemberOfTheClass,
    BeginOfTheCallerIs, ChangedCalls1, RoutineWithoutBody, ANameHides, NewSignature, AlsoDeclaredElsewhere,
    AlreadyKnows, NameResult, NewLocalRoutineIn, Recursive, Hides, ConvertToPrivateMethod, ExtractFromRoutine,
    EmbedAsLocalRoutine, ConvertToLocalRoutine, RemovePassedThroughParameters);

const
  cTexts: array[TNestedRoutinesText] of TAtlasText = (
    (De: 'kein Baum'; En: 'no tree'),
    (De: 'keine lokale Routine'; En: 'no local routine'),
    (De: 'nicht unterstützte Form'; En: 'unsupported form'),
    (De: 'Klasse %s nicht in der Datei'; En: 'Class %s not in the file'),
    (De: 'Result der äußeren Routine'; En: 'Result of the outer routine'),
    (De: 'ruft die äußere Routine auf'; En: 'calls the outer routine'),
    (De: 'nutzt die lokale Routine '; En: 'uses the local routine '),
    (De: 'nutzt den lokalen Typ '; En: 'uses the local type '),
    (De: 'schreibt die Konstante '; En: 'writes the constant '),
    (De: ' hat keinen Typ'; En: ' has no type'),
    (De: 'eine anonyme Methode fängt %s ein'; En: 'an anonymous method captures %s'),
    (De: 'nicht unterstützte Parameter'; En: 'unsupported parameters'),
    (De: ' wird nicht nur aufgerufen'; En: ' is not only called'),
    (De: 'Kopf nicht lesbar'; En: 'header not readable'),
    (De: 'Klassendeklaration nicht erweiterbar'; En: 'class declaration cannot be extended'),
    (De: 'Geänderte Aufrufe: %d'; En: 'Changed calls: %d'),
    (De: '%s liegt in der lokalen Routine %s; erst diese umwandeln';
     En: '%s lies in the local routine %s; convert that one first'),
    (De: 'keine Routine der Implementierung'; En: 'no routine of the implementation'),
    (De: 'überladen'; En: 'overloaded'),
    (De: 'Deklaration fehlt'; En: 'declaration missing'),
    (De: 'nicht privat'; En: 'not private'),
    (De: 'virtuell, Botschaft oder überladen'; En: 'virtual, message or overloaded'),
    (De: 'über ein anderes Objekt benutzt'; En: 'used via another object'),
    (De: 'nicht genau ein Aufruf'; En: 'not exactly one call'),
    (De: 'nicht als Aufruf benutzt'; En: 'not used as a call'),
    (De: 'Aufrufer ist keine Routine der Implementierung'; En: 'caller is not a routine of the implementation'),
    (De: 'Aufrufer ist keine Methode derselben Art'; En: 'caller is not a method of the same kind'),
    (De: 'keine durchgereichten Parameter'; En: 'no parameters passed through'),
    (De: 'ein Mitglied der Klasse verdeckt '; En: 'a member of the class hides '),
    (De: 'begin des Aufrufers steht nicht am Zeilenanfang';
     En: 'begin of the caller is not at the beginning of the line'),
    (De: 'Geänderte Aufrufe: 1'; En: 'Changed calls: 1'),
    (De: 'Routine ohne Rumpf'; En: 'routine without body'),
    (De: 'ein Name verdeckt '; En: 'a name hides '),
    (De: 'Neue Signatur: %s'; En: 'New signature: %s'),
    (De: 'auch anderswo deklariert'; En: 'also declared elsewhere'),
    (De: ' kennt schon '; En: ' already knows '),
    (De: 'Name Result'; En: 'name Result'),
    (De: 'Neue lokale Routine in %s: %s'; En: 'New local routine in %s: %s'),
    (De: 'rekursiv'; En: 'recursive'),
    (De: ' verdeckt '; En: ' hides '),
    (De: 'In private Methode umwandeln'; En: 'Convert to private method'),
    (De: 'Aus Routine herauslösen'; En: 'Extract from routine'),
    (De: 'Als lokale Routine einbetten'; En: 'Embed as local routine'),
    (De: 'In lokale Routine umwandeln'; En: 'Convert to local routine'),
    (De: ' (durchgereichte Parameter entfernen)'; En: ' (remove passed-through parameters)'));

{$SCOPEDENUMS OFF}

/// <summary>Hat der Kopf AHeader Parameter, die ParameterTexts nicht lesen konnte?</summary>
function UnreadableParameters(AHeader: TSyntaxNode; const AParameters: TArray<TParameterText>): Boolean;

implementation

function UnreadableParameters(AHeader: TSyntaxNode; const AParameters: TArray<TParameterText>): Boolean;
var
  mParameters: TSyntaxNode;
begin
  mParameters := AHeader.FindChild(TSyntaxKind.Parameters);
  Result := (AParameters = nil) and (mParameters <> nil) and (mParameters.ChildCount > 0);
end;

initialization
  TAtlasTextTables.Add('Editing.NestedRoutines', cTexts);

end.
