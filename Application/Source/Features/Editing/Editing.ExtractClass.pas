unit Editing.ExtractClass;

// „Klasse herauslösen“ (#2151): Gewählte Felder, Methoden und Properties einer
// Klasse wandern in eine neue, eigenständige Klasse, die die alte als Feld
// besitzt (Komposition statt Vererbung). Die neue Klasse entsteht direkt über
// der alten in derselben Unit; eine neue Unit macht daraus
// Editing.ExtractClass.Protocol über „Klasse verschieben“.
//
//   - Kandidaten: private Felder, Methoden mit Rumpf ohne virtual/dynamic/
//     override/message, ohne inherited und ohne Self allein (Self.X geht),
//     Properties ohne Index und Array; nie published oder class-Mitglieder.
//   - Vorauswahl: ab dem Mitglied an der Stelle alle Methoden und Properties,
//     die nur gewählte Mitglieder benutzen; wer auch andere benutzt, bekommt
//     den Hinweis „nutzt auch …“.
//   - Weiterleitung: Methoden und Properties, die außerhalb der Klasse zu
//     sehen sind (protected, public) oder in der Unit über „.Name“ benutzt
//     werden, bleiben in der alten Klasse; der Rumpf ruft FTeil.Name auf, eine
//     Property mit Feldzugriff bekommt GetName/SetName. So ändert sich kein
//     Aufrufer.
//   - Die übrigen Rümpfe der alten Klasse greifen über FTeil. zu.
//   - Erzeugen in jedem Konstruktor direkt hinter inherited (ohne einen: ein
//     neuer Create bzw. AfterConstruction), Freigeben im Destruktor vor
//     inherited (refactoring.freeFieldsStyle). Freigaben gewählter Felder
//     wandern in einen Destruktor der neuen Klasse.
//   - Aufrufer umschreiben (RewriteCallers): Statt Weiterleitungen bekommt die
//     alte Klasse eine öffentliche Property (FAdresse → Adresse), die von außen
//     sichtbaren Mitglieder wandern mit und werden in der neuen Klasse public.
//     Die Aufrufer schreibt Editing.ExtractClass.Protocol über die
//     Referenzsuche um, bevor der Plan rechnet; Mitglieder mit Stellen, die
//     sich nicht sicher umschreiben lassen, stehen in Keep und bleiben
//     Weiterleitungen.
//
// Gerechnet wird in Schritten (Änderungen anwenden, neu parsen): erst die
// alte Klasse und ihre Rümpfe ändern, dann Feld und neue Mitglieder einfügen,
// dann Erzeugen und Freigeben, zuletzt die neue Klasse und ihre Rümpfe.

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.ClassLayout.Edits,
  Atlas.Common.Pascal.MemberTransfer,
  Atlas.Common.Pascal.Destructors,
  Editing.ExtractInterface;

type
  TExtractClassCandidate = record
    /// <summary>Id, Name, Art, Anzeige, Sichtbarkeit, wählbar und Grund wie bei „Basisklasse herauslösen“.
    /// </summary>
    Item: TTransferCandidate;
    /// <summary>Vorausgewählt.</summary>
    Checked: Boolean;
    /// <summary>Warum das Mitglied bleibt, obwohl es Gewähltes benutzt („nutzt auch FName“); '' sonst.</summary>
    Note: string;
  end;

  TExtractClassInfo = record
    ClassName: string;
    SuggestedName: string;
    SuggestedField: string;
    Candidates: TArray<TExtractClassCandidate>;
  end;

  TExtractClassRequest = record
    Name: string;
    Field: string;
    /// <summary>Ids der gewählten Mitglieder.</summary>
    Members: TArray<Integer>;
    /// <summary>Die neue Klasse bleibt in der Unit der Klasse.</summary>
    SameUnit: Boolean;
    FreeStyle: TFreeFieldsStyle;
    /// <summary>Aufrufer umschreiben statt weiterleiten; die alte Klasse bekommt die Property Accessor.</summary>
    RewriteCallers: Boolean;
    /// <summary>Name der Property auf das neue Feld; '' = TExtractClass.AccessorOf(Field).</summary>
    Accessor: string;
    /// <summary>Mit RewriteCallers: Mitglieder, die trotzdem als Weiterleitung bleiben.</summary>
    Keep: TArray<string>;
  end;

  TExtractClassPlan = record
    ClassName: string;
    NewName: string;
    FieldName: string;
    /// <summary>Neuer Text der Unit samt neuer Klasse.</summary>
    Text: string;
    /// <summary>Kopfzeile der neuen Klasse in Text.</summary>
    NewLine: Integer;
    Moved: TArray<string>;
    /// <summary>Mitglieder, die in der alten Klasse als Weiterleitung bleiben.</summary>
    Forwarded: TArray<string>;
    /// <summary>Property der alten Klasse auf das neue Feld; '' ohne (nur mit RewriteCallers).</summary>
    Accessor: string;
    Warnings: TArray<string>;
  end;

  TExtractClass = class
  public const
    cKind = 'refactor.extract';
  public
    /// <summary>Klasse, deren Kopf oder Rumpf ALine enthält; nil ohne.</summary>
    class function ClassAt(ATree: TSyntaxTree; ALine: Integer): TSyntaxNode; static;
    /// <summary>Kandidaten, Vorauswahl ab dem Mitglied auf ASource.Line und Namensvorschläge; False mit Grund
    /// ohne Klasse, bei generischer Klasse oder ohne wählbare Mitglieder.</summary>
    class function Prepare(const ASource: TClassSource; const ANameInUse: TNameInUse; out AInfo: TExtractClassInfo;
      out AReason: string): Boolean; static;
    /// <summary>Name der Property auf das Feld AField: ohne führendes F vor einem Großbuchstaben, sonst mit
    /// angehängtem „Part“.</summary>
    class function AccessorOf(const AField: string): string; static;
    /// <summary>Mitglieder (Ids), die ohne RewriteCallers Weiterleitungen würden: Methoden und Properties unter
    /// AMembers, die außerhalb der Klasse zu sehen sind oder in der Unit über „.Name“ benutzt werden.</summary>
    class function SeenOutside(ALayout: TClassLayout; const AMembers: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Neuer Text der Unit für ARequest; False mit Grund.</summary>
    class function Plan(const ASource: TClassSource; const ARequest: TExtractClassRequest;
      const ANameInUse: TNameInUse; out APlan: TExtractClassPlan; out AReason: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextChanges,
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
    (De: '%s braucht %s, das in %s bleibt. Bitte mitnehmen.'; En: '%s needs %s, which stays in %s. Please take it along.'),
    (De: '%s wird außerhalb der Klasse benutzt. Bitte nicht wählen oder dort erst umstellen.';
     En: '%s is used outside the class. Please deselect it or change those places first.'),
    (De: 'Die Property %s greift auf %s zu. Bitte mitnehmen.'; En: 'The property %s accesses %s. Please take it along.'),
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

/// <summary>Benutzt der Rumpf inherited oder Self allein (nicht Self.X)?</summary>
function UsesSelfOrInherited(ABody: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNode.PreOrder(ABody) do
  begin
    if mNode.Kind = TSyntaxKind.InheritedExpr then
    begin
      Exit(True);
    end;
    if mNode.IsIdentifierUse('Self') and not ((mNode.Parent <> nil) and
      (mNode.Parent.Kind = TSyntaxKind.MemberAccess) and (mNode.Parent[0] = mNode)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function MethodBlocker(const AMember: TClassMember): string;
begin
  Result := '';
  if AMember.IsVirtual or AMember.HasDirective('dynamic') or AMember.HasDirective('message') or
    AMember.HasDirective('reintroduce') then
  begin
    Result := cTexts[TEditingExtractClassText.VirtualMethod].Text;
  end
  else if AMember.IsGeneric then
  begin
    Result := cTexts[TEditingExtractClassText.GenericMethod].Text;
  end
  else if AMember.Body = nil then
  begin
    Result := cTexts[TEditingExtractClassText.NoBody].Text;
  end
  else if UsesSelfOrInherited(AMember.Body) then
  begin
    Result := cTexts[TEditingExtractClassText.UsesSelf].Text;
  end;
end;

/// <summary>Warum AMember nicht in eine eigene Klasse wandern kann; '' wenn doch.</summary>
function CandidateBlocker(const AMember: TClassMember): string;
begin
  Result := '';
  if AMember.Visibility = TClassVisibility.Published_ then
  begin
    Result := cTexts[TEditingExtractClassText.Published_].Text;
  end
  else if AMember.IsClassMember or (AMember.Kind = TClassMemberKind.ClassVar) then
  begin
    Result := cTexts[TEditingExtractClassText.ClassMember].Text;
  end
  else if AMember.Kind = TClassMemberKind.Field then
  begin
    if not (AMember.Visibility in [TClassVisibility.StrictPrivate, TClassVisibility.Private_]) then
    begin
      Result := cTexts[TEditingExtractClassText.NotPrivateField].Text;
    end;
  end
  else if AMember.Kind = TClassMemberKind.Method then
  begin
    Result := MethodBlocker(AMember);
  end
  else if AMember.IsDefaultArray or (AMember.Parameters <> '') or (AMember.IndexSpecifier <> '') then
  begin
    Result := cTexts[TEditingExtractClassText.IndexedProperty].Text;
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

/// <summary>Anfangsauswahl ab dem Mitglied ASeed: ein Feld mit seiner ganzen Gruppe, sonst das Mitglied mit
/// den Feldern, die es benutzt.</summary>
function SeedOf(ALayout: TClassLayout; const ACandidates: TArray<TExtractClassCandidate>;
  ASeed: Integer): TArray<Integer>;
var
  mItem: TExtractClassCandidate;
  mUsed: Integer;
begin
  Result := nil;
  if ASeed < 0 then
  begin
    Exit;
  end;
  for mItem in ACandidates do
  begin
    if mItem.Item.Enabled and ((mItem.Item.Id = ASeed) or IsFieldKind(ALayout.Members[ASeed]) and
      (ALayout.Members[mItem.Item.Id].Node = ALayout.Members[ASeed].Node)) then
    begin
      Result := Result + [mItem.Item.Id];
    end;
  end;
  if (Result = nil) or IsFieldKind(ALayout.Members[ASeed]) then
  begin
    Exit;
  end;
  for mUsed in UsesOf(ALayout, ASeed) do
  begin
    if IsFieldKind(ALayout.Members[mUsed]) and not Has(Result, mUsed) then
    begin
      Result := Result + [mUsed];
    end;
  end;
end;

function IsEnabled(const ACandidates: TArray<TExtractClassCandidate>; AId: Integer): Boolean;
var
  mItem: TExtractClassCandidate;
begin
  for mItem in ACandidates do
  begin
    if mItem.Item.Id = AId then
    begin
      Exit(mItem.Item.Enabled);
    end;
  end;
  Result := False;
end;

/// <summary>Nimmt wiederholt Methoden und Properties dazu, die nur Gewähltes benutzen.</summary>
procedure Close(ALayout: TClassLayout; const ACandidates: TArray<TExtractClassCandidate>;
  var AChosen: TArray<Integer>);
var
  mChanged: Boolean;
  mItem: TExtractClassCandidate;
  mUses: TArray<Integer>;
begin
  repeat
    mChanged := False;
    for mItem in ACandidates do
    begin
      if not mItem.Item.Enabled or Has(AChosen, mItem.Item.Id) or (mItem.Item.Kind = TTransferKind.Field) then
      begin
        Continue;
      end;
      mUses := UsesOf(ALayout, mItem.Item.Id);
      if (mUses <> nil) and TMemberTransfer.HasAll(mUses, AChosen) then
      begin
        AChosen := AChosen + [mItem.Item.Id];
        mChanged := True;
      end;
    end;
  until not mChanged;
end;

/// <summary>„nutzt auch …“ für ein bleibendes Mitglied, das Gewähltes und anderes benutzt; '' sonst.</summary>
function NoteOf(ALayout: TClassLayout; AId: Integer; const AChosen: TArray<Integer>): string;
var
  mUsed: Integer;
  mOthers: TArray<string>;
  mTouches: Boolean;
begin
  mOthers := nil;
  mTouches := False;
  for mUsed in UsesOf(ALayout, AId) do
  begin
    if Has(AChosen, mUsed) then
    begin
      mTouches := True;
    end
    else if not MatchText(ALayout.Members[mUsed].Name, mOthers) then
    begin
      mOthers := mOthers + [ALayout.Members[mUsed].Name];
    end;
  end;
  Result := '';
  if mTouches and (mOthers <> nil) then
  begin
    Result := cTexts[TEditingExtractClassText.AlsoUses].Fmt([string.Join(', ', mOthers)]);
  end;
end;

function CandidatesOf(ALayout: TClassLayout): TArray<TExtractClassCandidate>;
var
  mTransfer: TTransferCandidate;
  mItem: TExtractClassCandidate;
  mReason: string;
begin
  Result := nil;
  for mTransfer in TMemberTransfer.Candidates(ALayout) do
  begin
    mItem := Default(TExtractClassCandidate);
    mItem.Item := mTransfer;
    mItem.Item.CanAbstract := False;
    if mItem.Item.Enabled then
    begin
      mReason := CandidateBlocker(ALayout.Members[mTransfer.Id]);
      mItem.Item.Enabled := mReason = '';
      mItem.Item.Reason := mReason;
    end;
    Result := Result + [mItem];
  end;
end;

/// <summary>Freier Name: AName, sonst mit Zahl ab 2.</summary>
function FreeTypeName(const AName: string; const ANameInUse: TNameInUse): string;
var
  mNumber: Integer;
begin
  Result := AName;
  mNumber := 2;
  while Assigned(ANameInUse) and ANameInUse(Result) and (mNumber < 100) do
  begin
    Result := AName + IntToStr(mNumber);
    Inc(mNumber);
  end;
end;

/// <summary>Letztes Wort in CamelCase (TKundenAdresse → Adresse).</summary>
function LastWord(const AName: string): string;
var
  mIndex: Integer;
begin
  for mIndex := Length(AName) downto 2 do
  begin
    if CharInSet(AName[mIndex], ['A'..'Z']) and CharInSet(AName[mIndex - 1], ['a'..'z', '0'..'9']) then
    begin
      Exit(Copy(AName, mIndex, MaxInt));
    end;
  end;
  Result := TTextNames.WithoutTypePrefix(AName);
end;

/// <summary>Vorschläge: TKunde mit Feld FStrasse an der Stelle → TKundeStrasse und FStrasse… bzw. TKundePart
/// und FPart.</summary>
procedure SuggestNames(ALayout: TClassLayout; ASeed: Integer; const ANameInUse: TNameInUse;
  var AInfo: TExtractClassInfo);
var
  mWord: string;
begin
  mWord := 'Part';
  if ASeed >= 0 then
  begin
    mWord := ALayout.Members[ASeed].Name;
    if (Length(mWord) > 1) and CharInSet(mWord[1], ['F', 'f']) and CharInSet(mWord[2], ['A'..'Z']) then
    begin
      mWord := Copy(mWord, 2, MaxInt);
    end;
    mWord := UpperCase(Copy(mWord, 1, 1)) + Copy(mWord, 2, MaxInt);
  end;
  AInfo.SuggestedName := FreeTypeName('T' + TTextNames.WithoutTypePrefix(ALayout.Name) + mWord, ANameInUse);
  AInfo.SuggestedField := 'F' + LastWord(AInfo.SuggestedName);
  if ALayout.Find(AInfo.SuggestedField) <> nil then
  begin
    AInfo.SuggestedField := 'F' + TTextNames.WithoutTypePrefix(AInfo.SuggestedName);
  end;
  while ALayout.Find(AInfo.SuggestedField) <> nil do
  begin
    AInfo.SuggestedField := AInfo.SuggestedField + '_';
  end;
end;

procedure FillChecks(ALayout: TClassLayout; ASeed: Integer; var AInfo: TExtractClassInfo);
var
  mChosen: TArray<Integer>;
  mIndex: Integer;
begin
  mChosen := SeedOf(ALayout, AInfo.Candidates, ASeed);
  if mChosen = nil then
  begin
    Exit;
  end;
  Close(ALayout, AInfo.Candidates, mChosen);
  for mIndex := 0 to High(AInfo.Candidates) do
  begin
    AInfo.Candidates[mIndex].Checked := Has(mChosen, AInfo.Candidates[mIndex].Item.Id);
    if not AInfo.Candidates[mIndex].Checked then
    begin
      AInfo.Candidates[mIndex].Note := NoteOf(ALayout, AInfo.Candidates[mIndex].Item.Id, mChosen);
    end;
  end;
end;

function HasEnabled(const ACandidates: TArray<TExtractClassCandidate>): Boolean;
var
  mItem: TExtractClassCandidate;
begin
  for mItem in ACandidates do
  begin
    if mItem.Item.Enabled then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TExtractClass }

class function TExtractClass.ClassAt(ATree: TSyntaxTree; ALine: Integer): TSyntaxNode;
begin
  Result := TClassLayout.DeclAt(ATree, ALine, True);
end;

class function TExtractClass.Prepare(const ASource: TClassSource; const ANameInUse: TNameInUse;
  out AInfo: TExtractClassInfo; out AReason: string): Boolean;
var
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
  mSeed: Integer;
begin
  AInfo := Default(TExtractClassInfo);
  AReason := '';
  mDecl := ClassAt(ASource.Tree, ASource.Line);
  if mDecl = nil then
  begin
    Exit(Fail(cTexts[TEditingExtractClassText.NoClass].Text, AReason));
  end;
  mLayout := TClassLayout.Read(ASource.Tree, ASource.Text, mDecl);
  try
    AInfo.ClassName := mLayout.Name;
    if mLayout.GenericParams <> '' then
    begin
      Exit(Fail(cTexts[TEditingExtractClassText.GenericClass].Text, AReason));
    end;
    AInfo.Candidates := CandidatesOf(mLayout);
    if not HasEnabled(AInfo.Candidates) then
    begin
      Exit(Fail(cTexts[TEditingExtractClassText.NoCandidates].Fmt([mLayout.Name]), AReason));
    end;
    mSeed := mLayout.MemberAtLine(ASource.Line);
    if (mSeed >= 0) and not IsEnabled(AInfo.Candidates, mSeed) then
    begin
      mSeed := -1;
    end;
    SuggestNames(mLayout, mSeed, ANameInUse, AInfo);
    FillChecks(mLayout, mSeed, AInfo);
  finally
    mLayout.Free;
  end;
  Result := True;
end;

type
  TStatementRef = record
    Member: Integer;
    Node: TSyntaxNode;
  end;

  /// <summary>Baut aus Klasse und Auswahl den neuen Text der Unit samt neuer Klasse.</summary>
  TClassExtractionBuilder = class
  strict private
    FLayout: TClassLayout;
    FRequest: TExtractClassRequest;
    FName: string;
    FField: string;
    /// <summary>Property auf das neue Feld mit RewriteCallers; '' sonst.</summary>
    FAccessor: string;
    FBreak: string;
    FChosen: TArray<Integer>;
    FForwarded: TArray<Integer>;
    /// <summary>Gewählte Mitglieder, auf die die alte Klasse weiter zugreift.</summary>
    FAccessed: TArray<Integer>;
    /// <summary>Properties mit Feldzugriff, die Get/Set-Weiterleitungen bekommen.</summary>
    FAccessorProperties: TArray<Integer>;
    /// <summary>Freigaben gewählter Felder im Destruktor; sie wandern in den der neuen Klasse.</summary>
    FFrees: TArray<TStatementRef>;
    /// <summary>Zeilen vor dem Kopf der neuen Klasse (Vorwärtsdeklaration).</summary>
    FLeadLines: Integer;
    function NeedsAfterConstruction: Boolean;
    function Moving: TArray<Integer>;
    function IsChosenName(const AName: string; AOnlyMoving: Boolean): Boolean;
    function MemberOfName(const AName: string): Integer;
    procedure ChooseForwards;
    function CheckNames(const ANameInUse: TNameInUse): string;
    function CheckAccessor: string;
    function CheckChoice(const ACandidates: TArray<TExtractClassCandidate>): string;
    function CheckNeeds: string;
    function CheckOutside: string;
    function CheckRemainingProperties: string;
    function CheckConstruction: string;
    function CheckDestruction: string;
    function CreationIndex(AMember: Integer; ABlock: TSyntaxNode; out AIndex: Integer): Boolean;
    function UsesChosen(ANode: TSyntaxNode; out AName: string): Boolean;
    procedure CollectFrees;
    function IsFree(AStatement: TSyntaxNode; out AName: string): Boolean;
    function IsFreed(ANode: TSyntaxNode): Boolean;
    function ShadowNames(ABody: TSyntaxNode): TArray<string>;
    procedure MarkAccessed(const AName: string);
    function IsSeenOutside(AId: Integer): Boolean;
    procedure ForwardAccessor(AProperty: Integer; const AName: string);
    function CreationEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
      var AEdits: TArray<TTextEdit>): Boolean;
    procedure ReleaseEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
      var AEdits: TArray<TTextEdit>);
    procedure RewriteBody(AMember: Integer; var AEdits: TArray<TTextEdit>);
    function ForwardBody(AMember: Integer): TTextEdit;
    function Arguments(AMember: Integer): string;
    function AccessorEdits: TArray<TTextEdit>;
    function OldClassEdits: TArray<TTextEdit>;
    function Creation: string;
    function Release: string;
    function Declarations(out ABodies: TArray<string>): TArray<TTransferDeclaration>;
    function PropertyBodies(AMember: Integer; var ADeclarations: TArray<TTransferDeclaration>): TArray<string>;
    function HasConstructor: Boolean;
    function HasDestructor: Boolean;
    function LifetimeEdits(const AText: string; out AEdits: TArray<TTextEdit>): string;
    function FinalVisibility(AId: Integer): TClassVisibility;
    function NewClassLines: TArray<string>;
    function NewClassText(ATree: TSyntaxTree): string;
    function NewBodies: TArray<string>;
    function InsertNewClass(const AText: string; var APlan: TExtractClassPlan): string;
  public
    constructor Create(ALayout: TClassLayout; const ARequest: TExtractClassRequest);
    function Check(const ACandidates: TArray<TExtractClassCandidate>; const ANameInUse: TNameInUse): string;
    function Build(var APlan: TExtractClassPlan): string;
  end;

constructor TClassExtractionBuilder.Create(ALayout: TClassLayout; const ARequest: TExtractClassRequest);
var
  mId: Integer;
begin
  inherited Create;
  FLayout := ALayout;
  FRequest := ARequest;
  FName := Trim(ARequest.Name);
  FField := Trim(ARequest.Field);
  FAccessor := '';
  if ARequest.RewriteCallers then
  begin
    FAccessor := Trim(ARequest.Accessor);
    if FAccessor = '' then
    begin
      FAccessor := TExtractClass.AccessorOf(FField);
    end;
  end;
  FBreak := ALayout.LineBreak;
  FChosen := nil;
  for mId in ARequest.Members do
  begin
    if not Has(FChosen, mId) then
    begin
      FChosen := FChosen + [mId];
    end;
  end;
end;

function TClassExtractionBuilder.Moving: TArray<Integer>;
var
  mId: Integer;
begin
  Result := nil;
  for mId in FChosen do
  begin
    if not Has(FForwarded, mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

function TClassExtractionBuilder.IsChosenName(const AName: string; AOnlyMoving: Boolean): Boolean;
var
  mId: Integer;
begin
  for mId in FChosen do
  begin
    if SameText(FLayout.Members[mId].Name, AName) and not (AOnlyMoving and Has(FForwarded, mId)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionBuilder.MemberOfName(const AName: string): Integer;
var
  mFound: TArray<Integer>;
begin
  mFound := FLayout.Find(AName);
  Result := -1;
  if mFound <> nil then
  begin
    Result := mFound[0];
  end;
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

function TClassExtractionBuilder.IsSeenOutside(AId: Integer): Boolean;
begin
  // Mit RewriteCallers schreibt das Protokoll die Aufrufer um; nur Mitglieder in Keep bleiben Weiterleitungen.
  Result := SeenFromOutside(FLayout, AId) and (not FRequest.RewriteCallers or
    MatchText(FLayout.Members[AId].Name, FRequest.Keep));
end;

procedure TClassExtractionBuilder.ForwardAccessor(AProperty: Integer; const AName: string);
var
  mAccessor: Integer;
begin
  // Eine Zugriffsmethode bleibt als Weiterleitung, ein Feld bekommt Get/Set.
  mAccessor := MemberOfName(AName);
  if mAccessor < 0 then
  begin
    Exit;
  end;
  if FLayout.Members[mAccessor].Kind = TClassMemberKind.Method then
  begin
    if not Has(FForwarded, mAccessor) then
    begin
      FForwarded := FForwarded + [mAccessor];
    end;
  end
  else if not Has(FAccessorProperties, AProperty) then
  begin
    FAccessorProperties := FAccessorProperties + [AProperty];
  end;
end;

procedure TClassExtractionBuilder.ChooseForwards;
var
  mId: Integer;
begin
  // Was außerhalb der Klasse zu sehen ist oder in der Unit über „.Name“ benutzt wird, bleibt als Weiterleitung.
  FForwarded := nil;
  FAccessorProperties := nil;
  for mId in FChosen do
  begin
    if IsSeenOutside(mId) then
    begin
      FForwarded := FForwarded + [mId];
    end;
  end;
  for mId in Copy(FForwarded) do
  begin
    if FLayout.Members[mId].Kind = TClassMemberKind.Property_ then
    begin
      ForwardAccessor(mId, FLayout.Members[mId].ReadAccessor);
      ForwardAccessor(mId, FLayout.Members[mId].WriteAccessor);
    end;
  end;
end;

function TClassExtractionBuilder.CheckNames(const ANameInUse: TNameInUse): string;
begin
  Result := '';
  if not IsIdentifier(FName) then
  begin
    Result := cTexts[TEditingExtractClassText.BadIdentifier].Fmt([FName]);
  end
  else if not IsIdentifier(FField) then
  begin
    Result := cTexts[TEditingExtractClassText.BadIdentifier].Fmt([FField]);
  end
  else if SameText(FName, FLayout.Name) then
  begin
    Result := cTexts[TEditingExtractClassText.SameAsClass].Text;
  end
  else if Assigned(ANameInUse) and ANameInUse(FName) then
  begin
    Result := cTexts[TEditingExtractClassText.NameTaken].Fmt([FName]);
  end
  else if FLayout.Find(FField) <> nil then
  begin
    Result := cTexts[TEditingExtractClassText.FieldTaken].Fmt([FLayout.Name, FField]);
  end
  else if FRequest.RewriteCallers then
  begin
    Result := CheckAccessor;
  end;
end;

function TClassExtractionBuilder.CheckAccessor: string;
begin
  Result := '';
  if not IsIdentifier(FAccessor) then
  begin
    Result := cTexts[TEditingExtractClassText.BadIdentifier].Fmt([FAccessor]);
  end
  else if SameText(FAccessor, FField) or (FLayout.Find(FAccessor) <> nil) then
  begin
    Result := cTexts[TEditingExtractClassText.FieldTaken].Fmt([FLayout.Name, FAccessor]);
  end;
end;

function TClassExtractionBuilder.CheckChoice(const ACandidates: TArray<TExtractClassCandidate>): string;
var
  mId: Integer;
  mItem: TExtractClassCandidate;
  mFound: Boolean;
begin
  if FChosen = nil then
  begin
    Exit(cTexts[TEditingExtractClassText.SelectOne].Text);
  end;
  for mId in FChosen do
  begin
    mFound := False;
    for mItem in ACandidates do
    begin
      if mItem.Item.Id = mId then
      begin
        mFound := True;
        if not mItem.Item.Enabled then
        begin
          Exit(cTexts[TEditingExtractClassText.CannotMove].Fmt([mItem.Item.Name, mItem.Item.Reason]));
        end;
      end;
    end;
    if not mFound then
    begin
      Exit(cTexts[TEditingExtractClassText.NotACandidate].Fmt([mId]));
    end;
  end;
  Result := '';
end;

function TClassExtractionBuilder.CheckNeeds: string;
var
  mId, mUsed: Integer;
begin
  // Die neue Klasse kennt die alte nicht: Was wandert, darf nur Gewähltes benutzen.
  for mId in FChosen do
  begin
    for mUsed in UsesOf(FLayout, mId) do
    begin
      if not Has(FChosen, mUsed) then
      begin
        Exit(cTexts[TEditingExtractClassText.NeedsRemaining].Fmt([FLayout.Members[mId].Name,
          FLayout.Members[mUsed].Name, FLayout.Name]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionBuilder.CheckOutside: string;
var
  mId: Integer;
begin
  for mId in Moving do
  begin
    // Umgeschriebene Aufrufer von Methoden und Properties erreichen das Mitglied über die Property.
    if TMemberTransfer.UsedOutside(FLayout, FLayout.Members[mId].Name) and not (FRequest.RewriteCallers and
      SeenFromOutside(FLayout, mId)) then
    begin
      Exit(cTexts[TEditingExtractClassText.UsedOutside].Fmt([FLayout.Members[mId].Name]));
    end;
  end;
  Result := '';
end;

function TClassExtractionBuilder.CheckRemainingProperties: string;
var
  mIndex: Integer;
  mMember: TClassMember;
  mName: string;
begin
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mMember := FLayout.Members[mIndex];
    if (mMember.Kind <> TClassMemberKind.Property_) or Has(FChosen, mIndex) then
    begin
      Continue;
    end;
    for mName in TArray<string>.Create(mMember.ReadAccessor, mMember.WriteAccessor, mMember.StoredSpecifier) do
    begin
      if (mName <> '') and IsChosenName(mName, True) then
      begin
        Exit(cTexts[TEditingExtractClassText.PropertyNeeds].Fmt([mMember.Name, mName]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionBuilder.UsesChosen(ANode: TSyntaxNode; out AName: string): Boolean;
var
  mId: Integer;
begin
  for mId in FChosen do
  begin
    if TSyntaxNode.IdentifierUses(ANode, FLayout.Members[mId].Name) <> nil then
    begin
      AName := FLayout.Members[mId].Name;
      Exit(True);
    end;
  end;
  AName := '';
  Result := False;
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

function TClassExtractionBuilder.CreationIndex(AMember: Integer; ABlock: TSyntaxNode; out AIndex: Integer): Boolean;
var
  mIndex, mOther: Integer;
begin
  // Hinter inherited; ohne inherited am Anfang, außer der Konstruktor ruft einen anderen der Klasse.
  AIndex := -1;
  for mIndex := 0 to ABlock.ChildCount - 1 do
  begin
    if IsInheritedStatement(ABlock[mIndex]) then
    begin
      AIndex := mIndex;
      Exit(True);
    end;
  end;
  for mOther := 0 to High(FLayout.Members) do
  begin
    if (mOther <> AMember) and (FLayout.Members[mOther].Kind = TClassMemberKind.Constructor_) and
      (TSyntaxNode.IdentifierUses(ABlock, FLayout.Members[mOther].Name) <> nil) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function IsLifetimeMember(const AMember: TClassMember; AKind: TClassMemberKind): Boolean;
begin
  Result := (AMember.Kind = AKind) and not AMember.IsClassMember and (AMember.Body <> nil);
end;

function TClassExtractionBuilder.CheckConstruction: string;
var
  mIndex, mCreate, mStatement: Integer;
  mBlock: TSyntaxNode;
  mName: string;
begin
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mBlock := FLayout.Members[mIndex].BodyBlock;
    if not IsLifetimeMember(FLayout.Members[mIndex], TClassMemberKind.Constructor_) or (mBlock = nil) or
      not CreationIndex(mIndex, mBlock, mCreate) then
    begin
      Continue;
    end;
    for mStatement := 0 to mCreate do
    begin
      if UsesChosen(mBlock[mStatement], mName) then
      begin
        Exit(cTexts[TEditingExtractClassText.UsedBeforeCreate].Fmt([FLayout.Members[mIndex].Name, mName, FField]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionBuilder.IsFree(AStatement: TSyntaxNode; out AName: string): Boolean;
var
  mText: string;
begin
  // FListe.Free; bzw. FreeAndNil(FListe); mit einem gewählten Feld.
  mText := Trim(FLayout.TextOf(AStatement));
  if mText.EndsWith(';') then
  begin
    mText := Trim(Copy(mText, 1, Length(mText) - 1));
  end;
  AName := '';
  if EndsText('.Free', mText) then
  begin
    AName := Copy(mText, 1, Length(mText) - Length('.Free'));
  end
  else if StartsText('FreeAndNil(', mText) and mText.EndsWith(')') then
  begin
    AName := Copy(mText, Length('FreeAndNil(') + 1, Length(mText) - Length('FreeAndNil(') - 1);
  end;
  AName := Trim(AName);
  if StartsText('Self.', AName) then
  begin
    AName := Copy(AName, Length('Self.') + 1, MaxInt);
  end;
  Result := IsIdentifier(AName) and IsChosenName(AName, True) and
    IsFieldKind(FLayout.Members[MemberOfName(AName)]);
end;

procedure TClassExtractionBuilder.CollectFrees;
var
  mIndex, mStatement: Integer;
  mBlock: TSyntaxNode;
  mName: string;
  mRef: TStatementRef;
begin
  FFrees := nil;
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mBlock := FLayout.Members[mIndex].BodyBlock;
    if not IsLifetimeMember(FLayout.Members[mIndex], TClassMemberKind.Destructor_) or (mBlock = nil) then
    begin
      Continue;
    end;
    for mStatement := 0 to mBlock.ChildCount - 1 do
    begin
      if IsFree(mBlock[mStatement], mName) then
      begin
        mRef.Member := mIndex;
        mRef.Node := mBlock[mStatement];
        FFrees := FFrees + [mRef];
      end;
    end;
  end;
end;

function TClassExtractionBuilder.IsFreed(ANode: TSyntaxNode): Boolean;
var
  mRef: TStatementRef;
begin
  for mRef in FFrees do
  begin
    if (ANode.StartOffset >= mRef.Node.StartOffset) and (ANode.EndOffset <= mRef.Node.EndOffset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionBuilder.CheckDestruction: string;
var
  mIndex, mStatement, mInherit: Integer;
  mBlock: TSyntaxNode;
  mName: string;
begin
  // Die Freigabe kommt vor inherited: Was danach Gewähltes benutzt, liefe ins Leere.
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mBlock := FLayout.Members[mIndex].BodyBlock;
    if not IsLifetimeMember(FLayout.Members[mIndex], TClassMemberKind.Destructor_) or (mBlock = nil) then
    begin
      Continue;
    end;
    mInherit := mBlock.ChildCount;
    for mStatement := mBlock.ChildCount - 1 downto 0 do
    begin
      if IsInheritedStatement(mBlock[mStatement]) then
      begin
        mInherit := mStatement;
      end;
    end;
    for mStatement := mInherit to mBlock.ChildCount - 1 do
    begin
      if not IsFreed(mBlock[mStatement]) and UsesChosen(mBlock[mStatement], mName) then
      begin
        Exit(cTexts[TEditingExtractClassText.UsedAfterFree].Fmt([FLayout.Members[mIndex].Name, mName, FField]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionBuilder.Check(const ACandidates: TArray<TExtractClassCandidate>;
  const ANameInUse: TNameInUse): string;
var
  mId: Integer;
  mName: string;
begin
  Result := CheckNames(ANameInUse);
  if Result = '' then
  begin
    Result := CheckChoice(ACandidates);
  end;
  if Result = '' then
  begin
    Result := CheckNeeds;
  end;
  if Result <> '' then
  begin
    Exit;
  end;
  ChooseForwards;
  CollectFrees;
  Result := CheckOutside;
  if Result = '' then
  begin
    Result := CheckRemainingProperties;
  end;
  if Result = '' then
  begin
    Result := CheckConstruction;
  end;
  if Result = '' then
  begin
    Result := CheckDestruction;
  end;
  if (Result = '') and not HasConstructor and NeedsAfterConstruction and (FLayout.Find('AfterConstruction') <> nil) then
  begin
    Result := cTexts[TEditingExtractClassText.AfterConstructionTaken].Fmt([FLayout.Name]);
  end;
  for mId in FAccessorProperties do
  begin
    for mName in TArray<string>.Create('Get' + FLayout.Members[mId].Name, 'Set' + FLayout.Members[mId].Name) do
    begin
      if (Result = '') and (FLayout.Find(mName) <> nil) then
      begin
        Result := cTexts[TEditingExtractClassText.AccessorTaken].Fmt([FLayout.Name, mName, FLayout.Members[mId].Name]);
      end;
    end;
  end;
end;

function TClassExtractionBuilder.ShadowNames(ABody: TSyntaxNode): TArray<string>;
var
  mNode: TSyntaxNode;
begin
  // Parameter und lokale Namen (auch verschachtelter Routinen) verdecken Mitglieder.
  Result := nil;
  for mNode in TSyntaxNode.PreOrder(ABody) do
  begin
    if mNode.Kind in [TSyntaxKind.Parameter, TSyntaxKind.VarDecl, TSyntaxKind.ConstDecl, TSyntaxKind.InlineVar,
      TSyntaxKind.InlineConst] then
    begin
      Result := Result + SplitNames(mNode.Name);
    end;
  end;
end;

/// <summary>Name hinter Self in Self.X; '' ohne.</summary>
function SelfMember(ANode: TSyntaxNode): string;
begin
  Result := '';
  if (ANode.Kind <> TSyntaxKind.MemberAccess) or (ANode.ChildCount = 0) or not ANode[0].IsIdentifierUse('Self') then
  begin
    Exit;
  end;
  Result := ANode.Name;
  if (Result = '') and (ANode.ChildCount > 1) then
  begin
    Result := ANode[1].Name;
  end;
end;

procedure TClassExtractionBuilder.MarkAccessed(const AName: string);
var
  mId: Integer;
begin
  mId := MemberOfName(AName);
  if (mId >= 0) and not Has(FAccessed, mId) then
  begin
    FAccessed := FAccessed + [mId];
  end;
end;

procedure TClassExtractionBuilder.RewriteBody(AMember: Integer; var AEdits: TArray<TTextEdit>);
var
  mBody, mNode: TSyntaxNode;
  mShadow: TArray<string>;
  mName: string;
begin
  // FOrt wird FTeil.FOrt, Self.FOrt wird FTeil.FOrt; lokale Namen verdecken.
  mBody := FLayout.Members[AMember].Body;
  mShadow := ShadowNames(mBody);
  for mNode in TSyntaxNode.PreOrder(mBody.FindChild(TSyntaxKind.Block)) do
  begin
    mName := SelfMember(mNode);
    if IsFreed(mNode) then
    begin
      Continue;
    end;
    if (mNode.Kind = TSyntaxKind.Identifier) and IsChosenName(mNode.Name, True) and
      mNode.IsIdentifierUse(mNode.Name) and not MatchText(mNode.Name, mShadow) then
    begin
      AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNode.StartPos, mNode.StartPos), FField + '.')];
      MarkAccessed(mNode.Name);
    end
    else if (mName <> '') and IsChosenName(mName, True) then
    begin
      AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNode[0].StartPos, mNode[0].EndPos), FField)];
      MarkAccessed(mName);
    end;
  end;
end;

function TClassExtractionBuilder.Arguments(AMember: Integer): string;
var
  mParameters: TSyntaxNode;
  mIndex: Integer;
  mNames: TArray<string>;
begin
  mNames := nil;
  mParameters := FLayout.Members[AMember].Body.FindChild(TSyntaxKind.RoutineHeader);
  if mParameters <> nil then
  begin
    mParameters := mParameters.FindChild(TSyntaxKind.Parameters);
  end;
  if mParameters <> nil then
  begin
    for mIndex := 0 to mParameters.ChildCount - 1 do
    begin
      if mParameters[mIndex].Kind = TSyntaxKind.Parameter then
      begin
        mNames := mNames + SplitNames(mParameters[mIndex].Name);
      end;
    end;
  end;
  Result := '';
  if mNames <> nil then
  begin
    Result := '(' + string.Join(', ', mNames) + ')';
  end;
end;

function TClassExtractionBuilder.ForwardBody(AMember: Integer): TTextEdit;
var
  mBody, mHeader: TSyntaxNode;
  mIndent, mCall, mText: string;
begin
  // Kopf bleibt, der Rumpf ruft die gleichnamige Methode der neuen Klasse.
  mBody := FLayout.Members[AMember].Body;
  mHeader := mBody.FindChild(TSyntaxKind.RoutineHeader);
  mIndent := TTextLines.IndentOf(FLayout.Lines[mBody.StartPos.Line]);
  mText := Copy(FLayout.Text, mBody.StartOffset + 1, mHeader.EndOffset - mBody.StartOffset);
  if not mText.EndsWith(';') then
  begin
    mText := mText + ';';
  end;
  mCall := FField + '.' + FLayout.Members[AMember].Name + Arguments(AMember);
  if FLayout.Members[AMember].IsFunction then
  begin
    mCall := 'Result := ' + mCall;
  end;
  mText := mText + FBreak + mIndent + 'begin' + FBreak + mIndent + '  ' + mCall + ';' + FBreak + mIndent + 'end';
  if Copy(FLayout.Text, mBody.EndOffset, 1) = ';' then
  begin
    mText := mText + ';';
  end;
  Result := TTextEdit.Create(TTextRange.Create(mBody.StartPos, mBody.EndPos), mText);
  if not Has(FAccessed, AMember) then
  begin
    FAccessed := FAccessed + [AMember];
  end;
end;

function TClassExtractionBuilder.AccessorEdits: TArray<TTextEdit>;
var
  mId, mField: Integer;
  mMember: TClassMember;
  mEdit: TTextEdit;
begin
  Result := nil;
  for mId in FAccessorProperties do
  begin
    mMember := FLayout.Members[mId];
    mField := MemberOfName(mMember.ReadAccessor);
    if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) and
      TClassEdits.ReplaceAccessor(FLayout, mId, 'read', 'Get' + mMember.Name, mEdit) then
    begin
      Result := Result + [mEdit];
      FAccessed := FAccessed + [mField];
    end;
    mField := MemberOfName(mMember.WriteAccessor);
    if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) and
      TClassEdits.ReplaceAccessor(FLayout, mId, 'write', 'Set' + mMember.Name, mEdit) then
    begin
      Result := Result + [mEdit];
      FAccessed := FAccessed + [mField];
    end;
  end;
end;

function TClassExtractionBuilder.OldClassEdits: TArray<TTextEdit>;
var
  mIndex, mId: Integer;
  mRef: TStatementRef;
begin
  // Was ganz wandert, verschwindet samt Rumpf; Abschnitte, die dabei leer werden, fallen weg.
  Result := TClassEdits.DeleteMembers(FLayout, Moving, True) + TMemberTransfer.EmptiedSections(FLayout, Moving);
  for mId in FForwarded do
  begin
    if FLayout.Members[mId].Kind = TClassMemberKind.Method then
    begin
      Result := Result + [ForwardBody(mId)];
    end;
  end;
  Result := Result + AccessorEdits;
  for mRef in FFrees do
  begin
    Result := Result + [TClassEdits.DeleteLines(FLayout, mRef.Node.StartPos.Line, mRef.Node.EndPos.Line)];
  end;
  for mIndex := 0 to High(FLayout.Members) do
  begin
    if not Has(FChosen, mIndex) and (FLayout.Members[mIndex].Body <> nil) then
    begin
      RewriteBody(mIndex, Result);
    end;
  end;
end;

function TClassExtractionBuilder.Creation: string;
begin
  Result := FField + ' := ' + FName + '.Create;';
end;

function TClassExtractionBuilder.Release: string;
begin
  Result := TPascalDestructors.Statement(FField, FRequest.FreeStyle);
end;

function TClassExtractionBuilder.HasConstructor: Boolean;
var
  mMember: TClassMember;
begin
  for mMember in FLayout.Members do
  begin
    if IsLifetimeMember(mMember, TClassMemberKind.Constructor_) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionBuilder.HasDestructor: Boolean;
var
  mMember: TClassMember;
begin
  for mMember in FLayout.Members do
  begin
    if IsLifetimeMember(mMember, TClassMemberKind.Destructor_) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionBuilder.PropertyBodies(AMember: Integer;
  var ADeclarations: TArray<TTransferDeclaration>): TArray<string>;
var
  mMember: TClassMember;
  mField: Integer;
  mHead: string;
begin
  Result := nil;
  mMember := FLayout.Members[AMember];
  mField := MemberOfName(mMember.ReadAccessor);
  if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) then
  begin
    mHead := 'function %sGet' + mMember.Name + ': ' + mMember.TypeName + ';';
    ADeclarations := ADeclarations + [TTransferDeclaration.Create(Format(mHead, ['']), TClassVisibility.Private_,
      False)];
    Result := Result + [Format(mHead, [FLayout.Name + '.']) + FBreak + 'begin' + FBreak + '  Result := ' + FField +
      '.' + mMember.ReadAccessor + ';' + FBreak + 'end;'];
  end;
  mField := MemberOfName(mMember.WriteAccessor);
  if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) then
  begin
    mHead := 'procedure %sSet' + mMember.Name + '(const AValue: ' + mMember.TypeName + ');';
    ADeclarations := ADeclarations + [TTransferDeclaration.Create(Format(mHead, ['']), TClassVisibility.Private_,
      False)];
    Result := Result + [Format(mHead, [FLayout.Name + '.']) + FBreak + 'begin' + FBreak + '  ' + FField + '.' +
      mMember.WriteAccessor + ' := AValue;' + FBreak + 'end;'];
  end;
end;

function TClassExtractionBuilder.NeedsAfterConstruction: Boolean;
begin
  Result := (FLayout.Ancestors <> nil) and not SameText(FLayout.Ancestors[0], 'TObject');
end;

function TClassExtractionBuilder.Declarations(out ABodies: TArray<string>): TArray<TTransferDeclaration>;
var
  mId: Integer;
begin
  Result := TArray<TTransferDeclaration>.Create(TTransferDeclaration.Create(FField + ': ' + FName + ';',
    TClassVisibility.Private_, True));
  if FAccessor <> '' then
  begin
    Result := Result + [TTransferDeclaration.Create('property ' + FAccessor + ': ' + FName + ' read ' + FField + ';',
      TClassVisibility.Public_, False)];
  end;
  ABodies := nil;
  for mId in FAccessorProperties do
  begin
    ABodies := ABodies + PropertyBodies(mId, Result);
  end;
  // Ohne Konstruktor: Create bei einer Klasse ohne Vorfahren, sonst AfterConstruction (der geerbte Konstruktor
  // kann Parameter haben, ein eigener Create ohne sie würde ihn verdecken).
  if not HasConstructor then
  begin
    if not NeedsAfterConstruction then
    begin
      Result := Result + [TTransferDeclaration.Create('constructor Create;', TClassVisibility.Public_, False)];
      ABodies := ABodies + ['constructor ' + FLayout.Name + '.Create;' + FBreak + 'begin' + FBreak +
        '  inherited Create;' + FBreak + '  ' + Creation + FBreak + 'end;'];
    end
    else
    begin
      Result := Result + [TTransferDeclaration.Create('procedure AfterConstruction; override;',
        TClassVisibility.Public_, False)];
      ABodies := ABodies + ['procedure ' + FLayout.Name + '.AfterConstruction;' + FBreak + 'begin' + FBreak +
        '  inherited;' + FBreak + '  ' + Creation + FBreak + 'end;'];
    end;
  end;
  if not HasDestructor then
  begin
    Result := Result + [TTransferDeclaration.Create('destructor Destroy; override;', TClassVisibility.Public_, False)];
    ABodies := ABodies + ['destructor ' + FLayout.Name + '.Destroy;' + FBreak + 'begin' + FBreak + '  ' + Release +
      FBreak + '  inherited;' + FBreak + 'end;'];
  end;
end;

/// <summary>Einfügen am Anfang von ALine mit der Einrückung von AIndentLine.</summary>
function LineInsert(ALayout: TClassLayout; ALine, AIndentLine: Integer; const AExtra, AStatement: string): TTextEdit;
begin
  Result := TClassEdits.InsertBeforeLine(ALine, TTextLines.IndentOf(ALayout.Lines[AIndentLine]) + AExtra +
    AStatement + ALayout.LineBreak);
end;

/// <summary>Erzeugen in jedem Konstruktor hinter inherited, Freigeben vor inherited im Destruktor; nur die schon
/// vorhandenen (neue tragen es schon).</summary>
function TClassExtractionBuilder.CreationEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
  var AEdits: TArray<TTextEdit>): Boolean;
var
  mAt: Integer;
begin
  Result := IsLifetimeMember(ALayout.Members[AMember], TClassMemberKind.Constructor_);
  if not Result or ContainsText(ALayout.TextOf(ABlock), Creation) or not CreationIndex(AMember, ABlock, mAt) then
  begin
    Exit;
  end;
  if mAt < 0 then
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock[0].StartPos.Line, ABlock[0].StartPos.Line, '', Creation)];
  end
  else
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock[mAt].EndPos.Line + 1, ABlock[mAt].StartPos.Line, '', Creation)];
  end;
end;

procedure TClassExtractionBuilder.ReleaseEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
  var AEdits: TArray<TTextEdit>);
var
  mAt: Integer;
begin
  if not IsLifetimeMember(ALayout.Members[AMember], TClassMemberKind.Destructor_) or
    ContainsText(ALayout.TextOf(ABlock), Release) then
  begin
    Exit;
  end;
  // Vor das letzte inherited, ohne eines vor end.
  mAt := ABlock.ChildCount;
  while (mAt > 0) and not IsInheritedStatement(ABlock[mAt - 1]) do
  begin
    Dec(mAt);
  end;
  if mAt = 0 then
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock.EndPos.Line, ABlock.StartPos.Line, '  ', Release)];
  end
  else
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock[mAt - 1].StartPos.Line, ABlock[mAt - 1].StartPos.Line, '',
      Release)];
  end;
end;

/// <summary>Erzeugen in jedem Konstruktor hinter inherited, Freigeben vor inherited im Destruktor; nur die schon
/// vorhandenen (neue tragen es schon).</summary>
function TClassExtractionBuilder.LifetimeEdits(const AText: string; out AEdits: TArray<TTextEdit>): string;
var
  mLayout, mOld: TClassLayout;
  mTree: TSyntaxTree;
  mIndex: Integer;
  mBlock: TSyntaxNode;
begin
  AEdits := nil;
  mLayout := TMemberTransfer.ParseLayout(AText, FLayout.Name, mTree);
  if mLayout = nil then
  begin
    Exit(cTexts[TEditingExtractClassText.ClassUnreadable].Text);
  end;
  // CreationIndex liest die Mitglieder aus FLayout: für die Dauer auf den neuen Stand.
  mOld := FLayout;
  try
    FLayout := mLayout;
    for mIndex := 0 to High(mLayout.Members) do
    begin
      mBlock := mLayout.Members[mIndex].BodyBlock;
      if (mBlock <> nil) and (mBlock.ChildCount > 0) and not CreationEdit(mLayout, mIndex, mBlock, AEdits) then
      begin
        ReleaseEdit(mLayout, mIndex, mBlock, AEdits);
      end;
    end;
  finally
    FLayout := mOld;
    mLayout.Free;
    mTree.Free;
  end;
  Result := '';
end;

function TClassExtractionBuilder.FinalVisibility(AId: Integer): TClassVisibility;
begin
  Result := FLayout.Members[AId].Visibility;
  // Umgeschriebene Aufrufer erreichen das Mitglied über die Property von außen: public.
  if FRequest.RewriteCallers and SeenFromOutside(FLayout, AId) and not Has(FForwarded, AId) then
  begin
    Exit(TClassVisibility.Public_);
  end;
  // Was die alte Klasse weiter erreicht, muss sie sehen: strict nie, aus einer anderen Unit nur public.
  if Has(FAccessed, AId) and ((Result in [TClassVisibility.StrictPrivate, TClassVisibility.StrictProtected]) or
    not FRequest.SameUnit) then
  begin
    Result := TClassVisibility.Public_;
  end;
end;

function TClassExtractionBuilder.NewClassLines: TArray<string>;
var
  mLines: array[TClassVisibility] of TArray<string>;
  mVisibility: TClassVisibility;
  mPass, mId: Integer;
begin
  for mVisibility := Low(TClassVisibility) to High(TClassVisibility) do
  begin
    mLines[mVisibility] := nil;
  end;
  // Je Abschnitt Felder vor Methoden und Properties, in Reihenfolge der alten Klasse.
  for mPass := 0 to 1 do
  begin
    for mId := 0 to High(FLayout.Members) do
    begin
      if Has(FChosen, mId) and (IsFieldKind(FLayout.Members[mId]) = (mPass = 0)) then
      begin
        mVisibility := FinalVisibility(mId);
        mLines[mVisibility] := mLines[mVisibility] + TMemberTransfer.MemberLines(FLayout, mId);
      end;
    end;
  end;
  if FFrees <> nil then
  begin
    mLines[TClassVisibility.Public_] := mLines[TClassVisibility.Public_] +
      [FLayout.MemberIndent + 'destructor Destroy; override;'];
  end;
  Result := TArray<string>.Create(FLayout.Indent + FName + ' = class');
  for mVisibility := Low(TClassVisibility) to High(TClassVisibility) do
  begin
    if mLines[mVisibility] <> nil then
    begin
      Result := Result + [FLayout.Indent + TClassEdits.VisibilityName(mVisibility)] + mLines[mVisibility];
    end;
  end;
  Result := Result + [FLayout.Indent + 'end;'];
end;

/// <summary>Kommt AName in den Zeilen als Wort vor?</summary>
function HasWord(const ALines: TArray<string>; const AName: string): Boolean;
var
  mLine: string;
  mPosition: Integer;
begin
  for mLine in ALines do
  begin
    mPosition := Pos(LowerCase(AName), LowerCase(mLine));
    while mPosition > 0 do
    begin
      if ((mPosition = 1) or not IsIdentifier('A' + mLine[mPosition - 1])) and
        ((mPosition + Length(AName) > Length(mLine)) or not IsIdentifier('A' + mLine[mPosition + Length(AName)])) then
      begin
        Exit(True);
      end;
      mPosition := PosEx(LowerCase(AName), LowerCase(mLine), mPosition + 1);
    end;
  end;
  Result := False;
end;

/// <summary>Ist ALayout schon vor seiner Kopfzeile (vorwärts) deklariert?</summary>
function HasForward(ATree: TSyntaxTree; ALayout: TClassLayout): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if (mNode.Kind = TSyntaxKind.TypeDecl) and SameText(mNode.Name, ALayout.Name) and
      (mNode.StartPos.Line < ALayout.HeaderLine) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionBuilder.NewClassText(ATree: TSyntaxTree): string;
var
  mLines: TArray<string>;
begin
  mLines := NewClassLines;
  Result := string.Join(FBreak, mLines) + FBreak;
  if FRequest.SameUnit then
  begin
    Result := Result + FBreak;
  end;
  // Nennt die neue Klasse die alte (etwa als Parametertyp), braucht diese eine Vorwärtsdeklaration.
  FLeadLines := 0;
  if HasWord(Copy(mLines, 1, MaxInt), FLayout.Name) and not HasForward(ATree, FLayout) then
  begin
    Result := FLayout.Indent + FLayout.Name + ' = class;' + FBreak + FBreak + Result;
    FLeadLines := 2;
  end;
end;

function TClassExtractionBuilder.NewBodies: TArray<string>;
var
  mId: Integer;
  mRef: TStatementRef;
  mText: string;
begin
  Result := nil;
  if FFrees <> nil then
  begin
    mText := 'destructor ' + FName + '.Destroy;' + FBreak + 'begin' + FBreak;
    for mRef in FFrees do
    begin
      mText := mText + FLayout.LinesText(mRef.Node.StartPos.Line, mRef.Node.EndPos.Line);
    end;
    Result := Result + [mText + '  inherited;' + FBreak + 'end;'];
  end;
  for mId := 0 to High(FLayout.Members) do
  begin
    if Has(FChosen, mId) and (FLayout.Members[mId].Body <> nil) then
    begin
      Result := Result + [TClassEdits.BodyText(FLayout, mId, FName)];
    end;
  end;
end;

function TClassExtractionBuilder.InsertNewClass(const AText: string; var APlan: TExtractClassPlan): string;
var
  mNext: TClassLayout;
  mTree: TSyntaxTree;
  mEdits: TArray<TTextEdit>;
  mClass: string;
  mBodies: TArray<string>;
  mLine: Integer;
begin
  mNext := TMemberTransfer.ParseLayout(AText, FLayout.Name, mTree);
  if mNext = nil then
  begin
    Exit(cTexts[TEditingExtractClassText.ClassUnreadable].Text);
  end;
  try
    mClass := NewClassText(mTree);
    mEdits := [TClassEdits.InsertBeforeLine(mNext.FirstLine, mClass)];
    APlan.NewLine := mNext.FirstLine + FLeadLines;
    mBodies := NewBodies;
    Result := '';
    mLine := mNext.FirstBodyLine;
    if mBodies = nil then
    begin
      // Keine Rümpfe.
    end
    else if mLine >= 0 then
    begin
      mEdits := mEdits + [TClassEdits.InsertBeforeLine(mLine, string.Join(FBreak + FBreak, mBodies) + FBreak +
        FBreak)];
    end
    else
    begin
      mLine := TClassEdits.BodiesEnd(mTree, FLayout.Name);
      if mLine < 0 then
      begin
        Exit(cTexts[TEditingExtractClassText.NoImplementation].Text);
      end;
      mEdits := mEdits + [TClassEdits.InsertBodies(AText, mLine, mBodies)];
    end;
    APlan.Text := TTextChanges.Apply(AText, mEdits);
  finally
    mNext.Free;
    mTree.Free;
  end;
end;

function TClassExtractionBuilder.Build(var APlan: TExtractClassPlan): string;
var
  mText: string;
  mDeclarations: TArray<TTransferDeclaration>;
  mBodies: TArray<string>;
  mEdits: TArray<TTextEdit>;
  mId: Integer;
begin
  APlan.ClassName := FLayout.Name;
  APlan.NewName := FName;
  APlan.FieldName := FField;
  APlan.Accessor := FAccessor;
  FAccessed := nil;
  for mId := 0 to High(FLayout.Members) do
  begin
    if Has(Moving, mId) then
    begin
      APlan.Moved := APlan.Moved + [FLayout.Members[mId].Name];
    end
    else if Has(FForwarded, mId) then
    begin
      APlan.Forwarded := APlan.Forwarded + [FLayout.Members[mId].Name];
    end;
  end;
  // Schritt 1: alte Klasse und Rümpfe; Schritt 2: Feld und neue Mitglieder; Schritt 3: Erzeugen und Freigeben;
  // Schritt 4: neue Klasse und ihre Rümpfe.
  mText := TTextChanges.Apply(FLayout.Text, OldClassEdits);
  mDeclarations := Declarations(mBodies);
  if not TMemberTransfer.InsertInto(mText, FLayout.Name, mDeclarations, mBodies, Result) then
  begin
    Exit;
  end;
  Result := LifetimeEdits(mText, mEdits);
  if Result = '' then
  begin
    mText := TTextChanges.Apply(mText, mEdits);
    Result := InsertNewClass(mText, APlan);
  end;
end;

class function TExtractClass.Plan(const ASource: TClassSource; const ARequest: TExtractClassRequest;
  const ANameInUse: TNameInUse; out APlan: TExtractClassPlan; out AReason: string): Boolean;
var
  mInfo: TExtractClassInfo;
  mLayout: TClassLayout;
  mBuilder: TClassExtractionBuilder;
begin
  APlan := Default(TExtractClassPlan);
  if not Prepare(ASource, nil, mInfo, AReason) then
  begin
    Exit(False);
  end;
  mLayout := TClassLayout.Read(ASource.Tree, ASource.Text, ClassAt(ASource.Tree, ASource.Line));
  try
    mBuilder := TClassExtractionBuilder.Create(mLayout, ARequest);
    try
      AReason := mBuilder.Check(mInfo.Candidates, ANameInUse);
      if AReason = '' then
      begin
        AReason := mBuilder.Build(APlan);
      end;
    finally
      mBuilder.Free;
    end;
  finally
    mLayout.Free;
  end;
  Result := AReason = '';
end;

class function TExtractClass.AccessorOf(const AField: string): string;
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

class function TExtractClass.SeenOutside(ALayout: TClassLayout; const AMembers: TArray<Integer>): TArray<Integer>;
var
  mId: Integer;
begin
  Result := nil;
  for mId in AMembers do
  begin
    if (mId >= 0) and (mId <= High(ALayout.Members)) and SeenFromOutside(ALayout, mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.ExtractClass', cTexts);

end.
