/// <summary>„Klasse herauslösen“: Texte und Hilfen, die Vorauswahl, Prüfung und Aufbau gemeinsam brauchen.</summary>
/// <remarks>
/// „Klasse herauslösen“ (#2151): Texte und Hilfen, die Vorauswahl, Prüfung und Aufbau gemeinsam
/// brauchen (#3096: aus Editing.Internals.ExtractClass gelöst).</remarks>
unit Editing.Internals.ExtractClass.Shared;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TEditingExtractClassText = (NoClass, GenericClass, NoCandidates, Published_, ClassMember, NotPrivateField,
    VirtualMethod, GenericMethod, NoBody, UsesSelf, IndexedProperty, AlsoUses, BadIdentifier, SameAsClass, NameTaken,
    FieldTaken, NotACandidate, CannotMove, SelectOne, NeedsRemaining, UsedOutside, PropertyNeeds, UsedBeforeCreate,
    UsedAfterFree, ClassUnreadable, NoImplementation, AccessorTaken, AfterConstructionTaken);

const
  cTexts: array[TEditingExtractClassText] of TAtlasText = (
    (De: 'An dieser Stelle steht keine Klasse.'; En: 'There is no class at this position.'),
    (De: 'Generische Klassen gehen noch nicht.'; En: 'Generic classes are not supported yet.'),
    (De: '%s hat keine Felder, Methoden oder Properties, die in eine eigene Klasse wandern können.';
     En: '%s has no fields, methods or properties that can move into a class of their own.'),
    (De: 'gehört als published zur Formulardatei'; En: 'belongs to the form file as published'),
    (De: 'class-Mitglieder bleiben'; En: 'class members stay'),
    (De: 'nur private Felder wandern'; En: 'only private fields move'),
    (De: 'virtuelle Methoden und Nachrichten bleiben'; En: 'virtual methods and message handlers stay'),
    (De: 'generische Methoden bleiben'; En: 'generic methods stay'),
    (De: 'hat keinen Rumpf in der Unit'; En: 'has no body in the unit'),
    (De: 'benutzt inherited oder Self allein'; En: 'uses inherited or Self on its own'),
    (De: 'Index- und Array-Properties bleiben'; En: 'index and array properties stay'),
    (De: 'nutzt auch %s'; En: 'also uses %s'),
    (De: '"%s" ist kein gültiger Bezeichner.'; En: '"%s" is not a valid identifier.'),
    (De: 'Die neue Klasse darf nicht wie die Klasse heißen.'; En: 'The new class must not have the class''s name.'),
    (De: 'Der Name %s ist schon vergeben.'; En: 'The name %s is already taken.'),
    (De: '%s hat schon ein Mitglied %s.'; En: '%s already has a member %s.'),
    (De: 'Mitglied %d ist kein Kandidat.'; En: 'Member %d is not a candidate.'),
    (De: '%s kann nicht wandern: %s.'; En: '%s cannot move: %s.'),
    (De: 'Bitte mindestens ein Mitglied wählen.'; En: 'Please select at least one member.'),
    (De: '%s braucht %s, das in %s bleibt. Bitte mitnehmen.';
     En: '%s needs %s, which stays in %s. Please take it along.'),
    (De: '%s wird außerhalb der Klasse benutzt. Bitte nicht wählen oder dort erst umstellen.';
     En: '%s is used outside the class. Please deselect it or change those places first.'),
    (De: 'Die Property %s greift auf %s zu. Bitte mitnehmen.';
     En: 'The property %s accesses %s. Please take it along.'),
    (De: '%s benutzt %s, bevor %s erzeugt ist.'; En: '%s uses %s before %s is created.'),
    (De: '%s benutzt %s, nachdem %s freigegeben ist.'; En: '%s uses %s after %s is freed.'),
    (De: 'Die Klasse ist nach dem Umbau nicht mehr lesbar.'; En: 'The class is no longer readable after the change.'),
    (De: 'Die Unit hat keinen implementation-Teil für die Rümpfe der neuen Klasse.';
     En: 'The unit has no implementation part for the bodies of the new class.'),
    (De: '%s hat schon ein Mitglied %s für die Weiterleitung von %s.';
     En: '%s already has a member %s for forwarding %s.'),
    (De: '%s hat keinen Konstruktor, aber schon AfterConstruction; bitte einen Konstruktor anlegen.';
     En: '%s has no constructor but already has AfterConstruction; please add a constructor.'));

{$SCOPEDENUMS OFF}

/// <summary>Setzt AOut auf AReason und liefert False, für „Exit(Fail(...))“.</summary>
function Fail(const AReason: string; out AOut: string): Boolean;

/// <summary>True, wenn AValue in AList steht.</summary>
function Has(const AList: TArray<Integer>; AValue: Integer): Boolean;

/// <summary>Namen einer Deklaration "A, B" bzw. "A,B".</summary>
function SplitNames(const ANames: string): TArray<string>;

/// <summary>Mitglieder, die AIndex benutzt (ohne andere Mitglieder wie Typen).</summary>
function UsesOf(ALayout: TClassLayout; AIndex: Integer): TArray<Integer>;

/// <summary>True für Felder und Klassenvariablen.</summary>
function IsFieldKind(const AMember: TClassMember): Boolean;

/// <summary>Methode oder Property, die außerhalb der Klasse zu sehen ist oder in der Unit über „.Name“ benutzt
/// wird.</summary>
function SeenFromOutside(ALayout: TClassLayout; AId: Integer): Boolean;

/// <summary>True, wenn AStatement einen inherited-Ausdruck enthält.</summary>
function IsInheritedStatement(AStatement: TSyntaxNode): Boolean;

/// <summary>True, wenn AMember ein Konstruktor bzw. Destruktor (AKind) der Instanz mit Rumpf ist.</summary>
function IsLifetimeMember(const AMember: TClassMember; AKind: TClassMemberKind): Boolean;

/// <summary>Name der Property auf das Feld AField: ohne führendes F vor einem Großbuchstaben, sonst mit
/// angehängtem „Part“.</summary>
function AccessorName(const AField: string): string;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.MemberTransfer;

function Fail(const AReason: string; out AOut: string): Boolean;
begin
  AOut := AReason;
  Result := False;
end;

function Has(const AList: TArray<Integer>; AValue: Integer): Boolean;
begin
  Result := TMemberTransfer.Has(AList, AValue);
end;

/// <summary>Namen einer Deklaration "A, B" bzw. "A,B".</summary>
function SplitNames(const ANames: string): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in ANames.Split([',']) do
  begin
    if Trim(mName) <> '' then
    begin
      Result := Result + [Trim(mName)];
    end;
  end;
end;

/// <summary>Mitglieder, die AIndex benutzt (ohne andere Mitglieder wie Typen).</summary>
function UsesOf(ALayout: TClassLayout; AIndex: Integer): TArray<Integer>;
var
  mUsed: Integer;
begin
  Result := nil;
  for mUsed in ALayout.UsedBy(AIndex) do
  begin
    if ALayout.Members[mUsed].Kind <> TClassMemberKind.Other then
    begin
      Result := Result + [mUsed];
    end;
  end;
end;

function IsFieldKind(const AMember: TClassMember): Boolean;
begin
  Result := AMember.Kind in [TClassMemberKind.Field, TClassMemberKind.ClassVar];
end;

/// <summary>Methode oder Property, die außerhalb der Klasse zu sehen ist oder in der Unit über „.Name“ benutzt
/// wird.</summary>
function SeenFromOutside(ALayout: TClassLayout; AId: Integer): Boolean;
var
  mMember: TClassMember;
begin
  mMember := ALayout.Members[AId];
  Result := (mMember.Kind in [TClassMemberKind.Method, TClassMemberKind.Property_]) and
    ((mMember.Visibility >= TClassVisibility.StrictProtected) or TMemberTransfer.UsedOutside(ALayout, mMember.Name));
end;

function IsInheritedStatement(AStatement: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNode.PreOrder(AStatement) do
  begin
    if mNode.Kind = TSyntaxKind.InheritedExpr then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function IsLifetimeMember(const AMember: TClassMember; AKind: TClassMemberKind): Boolean;
begin
  Result := (AMember.Kind = AKind) and not AMember.IsClassMember and (AMember.Body <> nil);
end;

function AccessorName(const AField: string): string;
begin
  if (Length(AField) > 1) and CharInSet(AField[1], ['F', 'f']) and CharInSet(AField[2], ['A'..'Z']) then
  begin
    Result := Copy(AField, 2, MaxInt);
  end
  else
  begin
    Result := AField + 'Part';
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.ExtractClass.Shared', cTexts);

end.
