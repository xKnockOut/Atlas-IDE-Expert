unit Editing.MoveClass;

// „Klasse in eigene Unit verschieben“ (#103 Teil B): Die Deklaration einer
// Klasse (oder eines Records) samt Attributen, Doku-Kommentar, Vorwärts-
// deklaration und allen Methodenrümpfen kommt in eine neue Unit.
//
// Die uses der neuen Unit entstehen aus den Bezeichnern, die der verschobene
// Code braucht: Was die Deklaration braucht, steht im interface, was nur die
// Rümpfe brauchen, im implementation. Braucht die Klasse Namen aus dem
// interface der Ursprungs-Unit, bindet die neue Unit diese ein; die Ursprungs-
// Unit erhält die neue Unit im uses des Abschnitts, in dem sie die Klasse
// noch verwendet.
//
// Nicht angeboten: Zugriff auf Namen aus dem implementation-Teil der
// Ursprungs-Unit, Kreisverweis zweier interface-Teile, Formularklassen,
// gleichnamige generische Typen, bedingte Übersetzung um die verschobenen
// Teile, ein Ergebnis, das nicht parst.
//
// Bezeichner ohne Namensauflösung (Lookup nil oder unbekannter Name): lokale
// Namen und Mitglieder der Klasse kennt die Unit selbst, ebenso die Namen der
// Ursprungs-Unit; für alles andere übernimmt die neue Unit die uses der
// Ursprungs-Unit.

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Bedeutung eines Namens an einer Stelle der Ursprungs-Unit.</summary>
  TMoveClassMeaning = record
    Found: Boolean;
    /// <summary>Lokale Variable, Parameter, Typparameter: braucht kein uses.</summary>
    IsLocal: Boolean;
    /// <summary>Unit der Deklaration; '' ohne (eingebaute Namen).</summary>
    UnitName: string;
    /// <summary>Datei und Stelle der Deklaration.</summary>
    FileName: string;
    Position: TTextPosition;
  end;

  /// <summary>Löst ANames (z. B. ['System', 'Classes', 'TList']) an AOffset der Ursprungs-Unit auf.</summary>
  TMoveClassLookup = reference to function(ATree: TSyntaxTree; const AFileName: string;
    const ANames: TArray<string>; AOffset: Integer): TMoveClassMeaning;

  /// <summary>Ursprungs-Unit, aus der die Klasse wandert.</summary>
  TMoveClassSource = record
    FileName: string;
    Text: string;
    Tree: TSyntaxTree;
    /// <summary>Typkommentar über den Rümpfen ({ TKunde }) mitnehmen (#1838); Create setzt True.</summary>
    TypeComments: Boolean;
    class function Create(const AFileName, AText: string; ATree: TSyntaxTree): TMoveClassSource; static;
  end;

  /// <summary>Namen eines Verschiebens: Ursprungs-Unit, neue Unit, Klasse.</summary>
  TMoveClassNames = record
    OriginUnit: string;
    NewUnit: string;
    ClassName: string;
    class function Create(const AOriginUnit, ANewUnit, AClassName: string): TMoveClassNames; static;
  end;

  TMoveClassPlan = record
    ClassName: string;
    OriginUnit: string;
    NewUnit: string;
    /// <summary>Text der neuen Unit, Zeilenenden wie die Ursprungs-Unit.</summary>
    Text: string;
    /// <summary>Änderungen an der Ursprungs-Unit.</summary>
    OriginEdits: TArray<TTextEdit>;
    /// <summary>Die neue Unit bindet die Ursprungs-Unit ein.</summary>
    UsesOrigin: Boolean;
    /// <summary>Namen ohne bekannte Unit: Für sie übernimmt die neue Unit die uses der Ursprungs-Unit.</summary>
    Unresolved: TArray<string>;
    function Names: TMoveClassNames;
  end;

  TMoveClass = class
  public const
    cKind = 'refactor.move';
  public
    /// <summary>Klassen- oder Record-Deklaration, auf deren erster Zeile APosition steht; nil ohne.</summary>
    class function ClassAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode; static;
    /// <summary>Vorgeschlagener Unit-Name: Klassenname ohne führendes T (TKunde → Kunde).</summary>
    class function DefaultUnitName(const AClassName: string): string; static;
    /// <summary>Neue Unit und Änderungen an der Ursprungs-Unit; False mit Grund, wenn nicht verschiebbar.</summary>
    class function Plan(const ASource: TMoveClassSource; const APosition: TTextPosition; const ANewUnit: string;
      const ALookup: TMoveClassLookup; out APlan: TMoveClassPlan; out AReason: string): Boolean; static;
    /// <summary>Änderungen an einer Unit, die die Klasse verwendet: qualifizierte Namen (Alt.TKunde) auf die neue
    /// Unit umstellen und, mit AAddUses, die neue Unit neben die Ursprungs-Unit ins uses. AReferences: Stellen
    /// aus der Referenzsuche; leer = jedes Vorkommen des Namens. False ohne Änderung.</summary>
    class function UpdateUser(const AText: string; ATree: TSyntaxTree; const ANames: TMoveClassNames;
      const AReferences: TArray<TTextRange>; AAddUses: Boolean; out AEdits: TArray<TTextEdit>): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Text.Names,
  Editing.MoveClass.Pieces,
  Editing.MoveClass.Needs,
  Editing.MoveClass.UsesLists;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TEditingMoveClassText = (NoClassAtThisPosition, IsNotAValidUnit, TheNewUnitWouldHave, TheUnitHasNoInterface,
    SeveralTypesAreNamed, PartOfTheClassIs, TheClassUsesFromThe, CircularReferenceTheClassNeeds, NoRoomForTheNew,
    TheOriginalUnitNoLonger, TheNewUnitDoesNot, FormClassesStayWithTheir);

const
  cTexts: array[TEditingMoveClassText] of TAtlasText = (
    (De: 'keine Klasse an dieser Stelle'; En: 'no class at this position'),
    (De: '„%s“ ist kein gültiger Unit-Name'; En: '“%s” is not a valid unit name'),
    (De: 'die neue Unit hieße wie die Ursprungs-Unit';
     En: 'the new unit would have the same name as the original unit'),
    (De: 'die Unit hat keinen interface- und implementation-Teil';
     En: 'the unit has no interface and implementation part'),
    (De: 'mehrere Typen heißen %s'; En: 'several types are named %s'),
    (De: 'ein Teil der Klasse steht in bedingter Übersetzung'; En: 'part of the class is in conditional compilation'),
    (De: 'die Klasse verwendet %s aus dem implementation-Teil von %s';
     En: 'the class uses %s from the implementation part of %s'),
    (De: 'Kreisverweis: die Klasse braucht Typen aus dem interface von %s, das sie selbst verwendet';
     En: 'circular reference: the class needs types from the interface of %s, which itself uses it'),
    (De: 'kein Platz für die neue Unit im uses'; En: 'no room for the new unit in uses'),
    (De: 'die Ursprungs-Unit parst danach nicht mehr'; En: 'the original unit no longer parses afterwards'),
    (De: 'die neue Unit parst nicht'; En: 'the new unit does not parse'),
    (De: 'Formularklassen bleiben bei ihrer Formulardatei'; En: 'Form classes stay with their form file'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Namen aus System, die jede Unit ohne uses kennt; gelten auch ohne Namensauflösung als bekannt.
  /// </summary>
  cSystemNames: array[0..93] of string = ('string', 'Integer', 'Cardinal', 'ShortInt', 'SmallInt', 'LongInt',
    'Int64', 'Byte', 'Word', 'LongWord', 'UInt64', 'NativeInt', 'NativeUInt', 'Boolean', 'ByteBool', 'WordBool',
    'LongBool', 'Char', 'AnsiChar', 'WideChar', 'Single', 'Double', 'Extended', 'Real', 'Currency', 'Comp',
    'Pointer', 'PChar', 'AnsiString', 'WideString', 'UnicodeString', 'ShortString', 'RawByteString', 'UTF8String',
    'Variant', 'OleVariant', 'TObject', 'TClass', 'IInterface', 'IUnknown', 'TGUID', 'TArray', 'TDateTime',
    'True', 'False', 'Exit', 'Inc', 'Dec', 'Length', 'SetLength', 'High', 'Low', 'Ord', 'Chr', 'Assigned', 'Copy',
    'Pos', 'Insert', 'Delete', 'Trunc', 'Round', 'Abs', 'Sqr', 'SizeOf', 'Default', 'New', 'Dispose', 'FreeMem',
    'GetMem', 'Move', 'FillChar', 'Include', 'Exclude', 'Succ', 'Pred', 'Odd', 'Assert', 'Break', 'Continue',
    'Halt', 'TypeInfo', 'Write', 'Writeln', 'Read', 'Readln', 'Concat', 'Str', 'Val', 'Random', 'Randomize',
    'Initialize', 'Finalize', 'IsManagedType', 'GetTypeKind');

type
  /// <summary>Arbeitsstand von TMoveClass.Plan; jeder Schritt liefert einen Grund oder ''.</summary>
  TMovePlanning = record
    Source: TMoveClassSource;
    Lookup: TMoveClassLookup;
    Lines: TLineTable;
    LineBreak: string;
    Decl: TSyntaxNode;
    TypeNode: TSyntaxNode;
    TypeSection: TSyntaxNode;
    Section: TSyntaxNode;
    InterfaceNode: TSyntaxNode;
    ImplementationNode: TSyntaxNode;
    Forwards: TArray<TSyntaxNode>;
    Attributes: TArray<TSyntaxNode>;
    Methods: TArray<TSyntaxNode>;
    DeclRange: TOffsetRange;
    /// <summary>Typkommentar über den Rümpfen (#1838); Start = Stop ohne.</summary>
    HeaderRange: TOffsetRange;
    Moved: TArray<TOffsetRange>;
    TopLevel: TDictionary<string, Integer>;
    Own: TDictionary<string, Boolean>;
    OriginUses: TArray<string>;
    DeclUnits: TArray<string>;
    BodyUnits: TArray<string>;
    DeclNeedsOrigin: Boolean;
    BodyNeedsOrigin: Boolean;
    UnknownInDecl: Boolean;
    UnknownInBody: Boolean;
    InterfaceRef: Boolean;
    ImplementationRef: Boolean;
    Plan: TMoveClassPlan;
    class function Create(const ASource: TMoveClassSource; const ALookup: TMoveClassLookup): TMovePlanning; static;
    function Start(const APosition: TTextPosition; const ANewUnit: string): string;
    function NamesIssue: string;
    function ForwardsIssue: string;
    function FormIssue: string;
    function PieceOf(ANode: TSyntaxNode): TOffsetRange;
    procedure CollectPieces;
    function ConditionalIssue: string;
    procedure CollectNames;
    function ResolveIssue: string;
    function NeedsIssue(const ANeeds: TArray<TNeed>; AInDecl: Boolean): string;
    function LookupMeaning(const ANeed: TNeed): TMoveClassMeaning;
    function ResolveLocally(const ANeed: TNeed; AInDecl: Boolean; var AMeaning: TMoveClassMeaning): Boolean;
    procedure MarkUnknown(const ANeed: TNeed; AInDecl: Boolean);
    function IsOrigin(const AMeaning: TMoveClassMeaning): Boolean;
    function OriginNeedIssue(const AMeaning: TMoveClassMeaning; const AName: string; AInDecl: Boolean): string;
    function NeedIssue(const ANeed: TNeed; AInDecl: Boolean): string;
    function IsRemainingUse(AIndex: Integer): Boolean;
    procedure CollectReferences;
    function CircularIssue: string;
    function InterfaceUsesOfNew: TArray<string>;
    function ImplementationUsesOfNew(const AInterfaceUses: TArray<string>): TArray<string>;
    function MethodsText: string;
    procedure BuildNewUnit;
    function CoversTypeSection: Boolean;
    function InsideTypeSection(const APiece: TOffsetRange): Boolean;
    function RemovalPieces: TArray<TOffsetRange>;
    function RemovalEdits: TArray<TTextEdit>;
    function QualifierEdits: TArray<TTextEdit>;
    function OriginEditsIssue: string;
    function ParseIssue: string;
  end;

{ TMovePlanning }

class function TMovePlanning.Create(const ASource: TMoveClassSource; const ALookup: TMoveClassLookup): TMovePlanning;
begin
  Result := Default(TMovePlanning);
  Result.Source := ASource;
  Result.Lookup := ALookup;
end;

function TMovePlanning.Start(const APosition: TTextPosition; const ANewUnit: string): string;
begin
  Decl := TMoveClass.ClassAt(Source.Tree, APosition);
  if Decl = nil then
  begin
    Exit(cTexts[TEditingMoveClassText.NoClassAtThisPosition].Text);
  end;
  TypeNode := TSyntaxNodes.FirstChildExcept(Decl, [TSyntaxKind.GenericParams]);
  TypeSection := Decl.Parent;
  Section := TypeSection.Parent;
  Plan.ClassName := TTextNames.WithoutAmpersand(Decl.Name);
  Plan.OriginUnit := Source.Tree.Root.Name;
  Plan.NewUnit := Trim(ANewUnit);
  InterfaceNode := Source.Tree.Root.FindChild(TSyntaxKind.InterfaceSection);
  ImplementationNode := Source.Tree.Root.FindChild(TSyntaxKind.ImplementationSection);
  Lines := TLineTable.Build(Source.Text);
  LineBreak := TTextLines.LineBreakOf(Source.Text);
  Result := NamesIssue;
end;

function TMovePlanning.NamesIssue: string;
begin
  Result := '';
  if not IsValidIdent(Plan.NewUnit, True) then
  begin
    Result := cTexts[TEditingMoveClassText.IsNotAValidUnit].Fmt([Plan.NewUnit]);
  end
  else if SameText(Plan.NewUnit, Plan.OriginUnit) then
  begin
    Result := cTexts[TEditingMoveClassText.TheNewUnitWouldHave].Text;
  end
  else if (InterfaceNode = nil) or (ImplementationNode = nil) then
  begin
    Result := cTexts[TEditingMoveClassText.TheUnitHasNoInterface].Text;
  end;
end;

/// <summary>Gleichnamige Typen verhindern das Verschieben; Vorwärtsdeklarationen wandern mit.</summary>
function TMovePlanning.ForwardsIssue: string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  Forwards := nil;
  for mNode in TypeDecls(Source.Tree.Root) do
  begin
    if (mNode = Decl) or not SameText(TTextNames.WithoutAmpersand(mNode.Name), Plan.ClassName) then
    begin
      Continue;
    end;
    if not IsForward(mNode) then
    begin
      Exit(cTexts[TEditingMoveClassText.SeveralTypesAreNamed].Fmt([Plan.ClassName]));
    end;
    Forwards := Forwards + [mNode];
  end;
end;

/// <summary>Formularklassen bleiben bei ihrer .dfm bzw. .fmx.</summary>
function TMovePlanning.FormIssue: string;
var
  mAncestor: string;
begin
  Result := '';
  mAncestor := AncestorName(TypeNode);
  if (mAncestor <> '') and HasFormResource(Source.Text) and IsFormAncestor(mAncestor) then
  begin
    Result := cTexts[TEditingMoveClassText.FormClassesStayWithTheir].Text;
  end;
end;

function TMovePlanning.PieceOf(ANode: TSyntaxNode): TOffsetRange;
begin
  Result := MakeRange(WithLeadingComments(Source.Text, Lines, Source.Tree.Tokens, ANode.StartOffset),
    ANode.EndOffset);
end;

/// <summary>Verschobene Stücke: Deklaration samt Attributen und Kommentar, Vorwärtsdeklarationen, Methoden.</summary>
procedure TMovePlanning.CollectPieces;
var
  mNode: TSyntaxNode;
begin
  Attributes := AttributesBefore(TypeSection, Decl);
  DeclRange := MakeRange(Decl.StartOffset, Decl.EndOffset);
  if Attributes <> nil then
  begin
    DeclRange.Start := Attributes[0].StartOffset;
  end;
  DeclRange.Start := WithLeadingComments(Source.Text, Lines, Source.Tree.Tokens, DeclRange.Start);
  Methods := MethodsOf(ImplementationNode, Plan.ClassName);
  Moved := [DeclRange];
  for mNode in Forwards do
  begin
    Moved := Moved + [PieceOf(mNode)];
  end;
  for mNode in Methods do
  begin
    Moved := Moved + [PieceOf(mNode)];
  end;
  HeaderRange := MakeRange(0, 0);
  if Methods <> nil then
  begin
    HeaderRange := TypeHeaderRange(Source, Lines, Lines.PositionAt(PieceOf(Methods[0]).Start).Line, Plan.ClassName);
  end;
  if HeaderRange.Stop > HeaderRange.Start then
  begin
    Moved := Moved + [HeaderRange];
  end;
end;

function TMovePlanning.ConditionalIssue: string;
var
  mPiece: TOffsetRange;
begin
  Result := '';
  for mPiece in Moved do
  begin
    if not Unconditional(Source.Tree.Tokens, mPiece) then
    begin
      Exit(cTexts[TEditingMoveClassText.PartOfTheClassIs].Text);
    end;
  end;
end;

/// <summary>Namen der Ursprungs-Unit und die eigenen Namen der Klasse.</summary>
procedure TMovePlanning.CollectNames;
var
  mNode: TSyntaxNode;
begin
  CollectTopLevel(InterfaceNode, TopLevel);
  CollectTopLevel(ImplementationNode, TopLevel);
  CollectOwnNames(Decl, Own);
  for mNode in Methods do
  begin
    CollectOwnNames(mNode, Own);
  end;
  Own.AddOrSetValue('result', True);
  Own.AddOrSetValue('self', True);
  OriginUses := SectionUses(InterfaceNode) + SectionUses(ImplementationNode);
end;

/// <summary>Benötigte Namen der Deklaration und der Rümpfe den uses zuordnen.</summary>
function TMovePlanning.ResolveIssue: string;
begin
  TopLevel := TDictionary<string, Integer>.Create;
  Own := TDictionary<string, Boolean>.Create;
  try
    CollectNames;
    Result := NeedsIssue(NeedsOf(TArray<TSyntaxNode>.Create(Decl) + Attributes), True);
    if Result = '' then
    begin
      Result := NeedsIssue(NeedsOf(Methods), False);
    end;
  finally
    Own.Free;
    TopLevel.Free;
    Own := nil;
    TopLevel := nil;
  end;
end;

function TMovePlanning.NeedsIssue(const ANeeds: TArray<TNeed>; AInDecl: Boolean): string;
var
  mNeed: TNeed;
begin
  Result := '';
  for mNeed in ANeeds do
  begin
    Result := NeedIssue(mNeed, AInDecl);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Bedeutung über die Namensauflösung; Attribute: [Weak] meint WeakAttribute.</summary>
function TMovePlanning.LookupMeaning(const ANeed: TNeed): TMoveClassMeaning;
begin
  Result := Default(TMoveClassMeaning);
  if not Assigned(Lookup) then
  begin
    Exit;
  end;
  Result := Lookup(Source.Tree, Source.FileName, ANeed.Names, ANeed.Node.StartOffset);
  if not Result.Found and IsAttributeName(ANeed.Node) then
  begin
    Result := Lookup(Source.Tree, Source.FileName, TArray<string>.Create(ANeed.Names[0] + 'Attribute'),
      ANeed.Node.StartOffset);
  end;
end;

/// <summary>Ohne Namensauflösung: eigene Namen, dann die der Ursprungs-Unit. True mit Bedeutung in AMeaning;
/// False, wenn der Name nichts braucht oder unbekannt bleibt.</summary>
function TMovePlanning.ResolveLocally(const ANeed: TNeed; AInDecl: Boolean;
  var AMeaning: TMoveClassMeaning): Boolean;
var
  mName: string;
  mOffset: Integer;
begin
  Result := False;
  mName := ANeed.Names[0];
  if (Length(ANeed.Names) = 1) and (Own.ContainsKey(LowerCase(mName)) or MatchText(mName, cSystemNames)) then
  begin
    Exit;
  end;
  if TopLevel.TryGetValue(LowerCase(mName), mOffset) then
  begin
    AMeaning.Found := True;
    AMeaning.UnitName := Plan.OriginUnit;
    AMeaning.FileName := Source.FileName;
    AMeaning.Position := Lines.PositionAt(mOffset);
    Exit(True);
  end;
  if not SameText(mName, Plan.OriginUnit) then
  begin
    MarkUnknown(ANeed, AInDecl);
  end;
end;

procedure TMovePlanning.MarkUnknown(const ANeed: TNeed; AInDecl: Boolean);
begin
  AddUnique(Plan.Unresolved, string.Join('.', ANeed.Names));
  if AInDecl then
  begin
    UnknownInDecl := True;
  end
  else
  begin
    UnknownInBody := True;
  end;
end;

function TMovePlanning.IsOrigin(const AMeaning: TMoveClassMeaning): Boolean;
begin
  Result := SameText(AMeaning.UnitName, Plan.OriginUnit) or
    ((AMeaning.FileName <> '') and SameText(AMeaning.FileName, Source.FileName));
end;

/// <summary>Name aus der Ursprungs-Unit: verschoben, aus deren interface oder (nicht erreichbar) aus deren
/// implementation.</summary>
function TMovePlanning.OriginNeedIssue(const AMeaning: TMoveClassMeaning; const AName: string;
  AInDecl: Boolean): string;
var
  mOffset: Integer;
begin
  Result := '';
  mOffset := Lines.OffsetAt(AMeaning.Position);
  if InRanges(Moved, mOffset) then
  begin
    Exit;
  end;
  if mOffset >= ImplementationNode.StartOffset then
  begin
    Exit(cTexts[TEditingMoveClassText.TheClassUsesFromThe].Fmt([AName, Plan.OriginUnit]));
  end;
  if AInDecl then
  begin
    DeclNeedsOrigin := True;
  end
  else
  begin
    BodyNeedsOrigin := True;
  end;
end;

function TMovePlanning.NeedIssue(const ANeed: TNeed; AInDecl: Boolean): string;
var
  mMeaning: TMoveClassMeaning;
begin
  Result := '';
  mMeaning := LookupMeaning(ANeed);
  if not mMeaning.Found and not ResolveLocally(ANeed, AInDecl, mMeaning) then
  begin
    Exit;
  end;
  if mMeaning.IsLocal or (mMeaning.UnitName = '') or MatchText(mMeaning.UnitName, ['System', 'SysInit']) then
  begin
    Exit;
  end;
  if IsOrigin(mMeaning) then
  begin
    Exit(OriginNeedIssue(mMeaning, ANeed.Names[0], AInDecl));
  end;
  if AInDecl then
  begin
    AddUnique(DeclUnits, Spelling(OriginUses, mMeaning.UnitName));
  end
  else
  begin
    AddUnique(BodyUnits, Spelling(OriginUses, mMeaning.UnitName));
  end;
end;

/// <summary>Verwendung der Klasse, die in der Ursprungs-Unit bleibt.</summary>
function TMovePlanning.IsRemainingUse(AIndex: Integer): Boolean;
begin
  Result := IsClassToken(Source.Tree.Tokens, AIndex, Plan.ClassName) and
    not InRanges(Moved, Source.Tree.Tokens[AIndex].Offset);
end;

/// <summary>Verwendet die Ursprungs-Unit die Klasse noch, im interface bzw. im implementation?</summary>
procedure TMovePlanning.CollectReferences;
var
  mIndex, mOffset: Integer;
begin
  InterfaceRef := False;
  ImplementationRef := False;
  for mIndex := Source.Tree.FirstTokenFrom(InterfaceNode.StartOffset) to High(Source.Tree.Tokens) do
  begin
    mOffset := Source.Tree.Tokens[mIndex].Offset;
    if not IsRemainingUse(mIndex) or (mOffset < InterfaceNode.StartOffset) then
    begin
      Continue;
    end;
    if mOffset < ImplementationNode.StartOffset then
    begin
      InterfaceRef := True;
    end
    else
    begin
      ImplementationRef := True;
    end;
  end;
end;

function TMovePlanning.CircularIssue: string;
begin
  Result := '';
  CollectReferences;
  if DeclNeedsOrigin and InterfaceRef then
  begin
    Result := cTexts[TEditingMoveClassText.CircularReferenceTheClassNeeds].Fmt([Plan.OriginUnit]);
  end;
end;

function TMovePlanning.InterfaceUsesOfNew: TArray<string>;
begin
  Result := DeclUnits;
  if UnknownInDecl then
  begin
    AddAll(Result, SectionUses(InterfaceNode));
    if Section = ImplementationNode then
    begin
      AddAll(Result, SectionUses(ImplementationNode));
    end;
  end;
  Result := Ordered(OriginUses, Result);
  if DeclNeedsOrigin then
  begin
    Result := Result + [Plan.OriginUnit];
  end;
end;

function TMovePlanning.ImplementationUsesOfNew(const AInterfaceUses: TArray<string>): TArray<string>;
begin
  Result := nil;
  AddMissing(Result, BodyUnits, AInterfaceUses);
  if UnknownInBody then
  begin
    AddMissing(Result, OriginUses, AInterfaceUses);
  end;
  Result := Ordered(OriginUses, Result);
  if BodyNeedsOrigin and not DeclNeedsOrigin then
  begin
    Result := Result + [Plan.OriginUnit];
  end;
end;

function TMovePlanning.MethodsText: string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  if HeaderRange.Stop > HeaderRange.Start then
  begin
    Result := PieceText(Source.Text, Lines, HeaderRange);
  end;
  for mNode in Methods do
  begin
    if Result <> '' then
    begin
      Result := Result + LineBreak + LineBreak;
    end;
    Result := Result + PieceText(Source.Text, Lines, PieceOf(mNode));
  end;
  if Result <> '' then
  begin
    Result := Result + LineBreak + LineBreak;
  end;
end;

procedure TMovePlanning.BuildNewUnit;
var
  mInterfaceUses, mImplementationUses: TArray<string>;
begin
  mInterfaceUses := InterfaceUsesOfNew;
  mImplementationUses := ImplementationUsesOfNew(mInterfaceUses);
  Plan.UsesOrigin := DeclNeedsOrigin or BodyNeedsOrigin;
  Plan.Text := 'unit ' + Plan.NewUnit + ';' + LineBreak + LineBreak + 'interface' + LineBreak + LineBreak +
    UsesText(mInterfaceUses, LineBreak) + 'type' + LineBreak + PieceText(Source.Text, Lines, DeclRange) + LineBreak +
    LineBreak + 'implementation' + LineBreak + LineBreak + UsesText(mImplementationUses, LineBreak) + MethodsText +
    'end.' + LineBreak;
end;

/// <summary>Wird der Typabschnitt durch das Verschieben leer?</summary>
function TMovePlanning.CoversTypeSection: Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to TypeSection.ChildCount - 1 do
  begin
    if not InRanges(Moved, TypeSection[mIndex].StartOffset) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TMovePlanning.InsideTypeSection(const APiece: TOffsetRange): Boolean;
begin
  Result := (APiece.Start >= TypeSection.StartOffset) and (APiece.Stop <= TypeSection.EndOffset);
end;

/// <summary>Zu entfernende Stücke; ein Typabschnitt, der leer würde, entfällt ganz.</summary>
function TMovePlanning.RemovalPieces: TArray<TOffsetRange>;
var
  mWhole: Boolean;
  mPiece: TOffsetRange;
begin
  Result := nil;
  mWhole := CoversTypeSection;
  if mWhole then
  begin
    Result := [PieceOf(TypeSection)];
  end;
  for mPiece in Moved do
  begin
    if not (mWhole and InsideTypeSection(mPiece)) then
    begin
      Result := Result + [mPiece];
    end;
  end;
end;

function TMovePlanning.RemovalEdits: TArray<TTextEdit>;
var
  mRemovals: TArray<TOffsetRange>;
  mIndex: Integer;
begin
  mRemovals := RemovalPieces;
  for mIndex := 0 to High(mRemovals) do
  begin
    mRemovals[mIndex] := RemovalRange(Source.Text, Lines, mRemovals[mIndex]);
  end;
  SortByStart(mRemovals);
  Result := MergedEdits(mRemovals, Lines);
end;

/// <summary>Qualifizierte Verwendungen (Alt.TKunde), die in der Ursprungs-Unit bleiben.</summary>
function TMovePlanning.QualifierEdits: TArray<TTextEdit>;
var
  mIndex: Integer;
  mEdit: TTextEdit;
begin
  Result := nil;
  for mIndex := 0 to High(Source.Tree.Tokens) do
  begin
    if IsRemainingUse(mIndex) and QualifierEdit(Source.Tree.Tokens, mIndex, Plan.OriginUnit, Plan.NewUnit,
      mEdit) then
    begin
      Result := Result + [mEdit];
    end;
  end;
end;

/// <summary>Änderungen der Ursprungs-Unit; sie bindet die neue Unit ein, wo sie die Klasse noch verwendet.
/// </summary>
function TMovePlanning.OriginEditsIssue: string;
var
  mEdits: TArray<TTextEdit>;
  mEdit: TTextEdit;
  mOffset: Integer;
begin
  Result := '';
  mEdits := RemovalEdits;
  if InterfaceRef or ImplementationRef then
  begin
    mOffset := ImplementationNode.StartOffset;
    if InterfaceRef then
    begin
      mOffset := InterfaceNode.StartOffset;
    end;
    if not TPascalUsesEdits.AddUnit(Source.Tree.Tokens, mOffset, Plan.NewUnit, LineBreak, mEdit) then
    begin
      Exit(cTexts[TEditingMoveClassText.NoRoomForTheNew].Text);
    end;
    mEdits := mEdits + [mEdit];
  end;
  Plan.OriginEdits := mEdits + QualifierEdits;
end;

/// <summary>Vorher fehlerfrei, nachher auch; die Unit der Klasse gemessen an ihrem Text vorher (beide aus allen
/// Zweigen, #3136).</summary>
function TMovePlanning.ParseIssue: string;
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  Result := '';
  if Length(Source.Tree.Diagnostics) > 0 then
  begin
    Exit;
  end;
  if TSyntaxTreeCache.MoreErrors(Source.Text, TTextChanges.Apply(Source.Text, Plan.OriginEdits), mDiagnostic) then
  begin
    Result := cTexts[TEditingMoveClassText.TheOriginalUnitNoLonger].Text;
  end
  else if not ParsesCleanly(Plan.Text) then
  begin
    Result := cTexts[TEditingMoveClassText.TheNewUnitDoesNot].Text;
  end;
end;

{ TMoveClassSource }

class function TMoveClassSource.Create(const AFileName, AText: string; ATree: TSyntaxTree): TMoveClassSource;
begin
  Result.FileName := AFileName;
  Result.Text := AText;
  Result.Tree := ATree;
  Result.TypeComments := True;
end;

{ TMoveClassNames }

class function TMoveClassNames.Create(const AOriginUnit, ANewUnit, AClassName: string): TMoveClassNames;
begin
  Result.OriginUnit := AOriginUnit;
  Result.NewUnit := ANewUnit;
  Result.ClassName := AClassName;
end;

{ TMoveClassPlan }

function TMoveClassPlan.Names: TMoveClassNames;
begin
  Result := TMoveClassNames.Create(OriginUnit, NewUnit, ClassName);
end;

{ TMoveClass }

class function TMoveClass.ClassAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode;
var
  mDecl: TSyntaxNode;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) or (ATree.Root.Kind <> TSyntaxKind.UnitFile) then
  begin
    Exit;
  end;
  for mDecl in TypeDecls(ATree.Root) do
  begin
    if (mDecl.StartPos.Line = APosition.Line) and IsClassOrRecord(mDecl) then
    begin
      Exit(mDecl);
    end;
  end;
end;

class function TMoveClass.DefaultUnitName(const AClassName: string): string;
begin
  Result := AClassName;
  if (Length(Result) > 1) and CharInSet(Result[1], ['T', 't']) and CharInSet(Result[2], ['A'..'Z']) then
  begin
    Result := Result.Substring(1);
  end;
end;

class function TMoveClass.Plan(const ASource: TMoveClassSource; const APosition: TTextPosition;
  const ANewUnit: string; const ALookup: TMoveClassLookup; out APlan: TMoveClassPlan; out AReason: string): Boolean;
var
  mPlanning: TMovePlanning;
begin
  mPlanning := TMovePlanning.Create(ASource, ALookup);
  AReason := mPlanning.Start(APosition, ANewUnit);
  if AReason = '' then
  begin
    AReason := mPlanning.ForwardsIssue;
  end;
  if AReason = '' then
  begin
    AReason := mPlanning.FormIssue;
  end;
  if AReason = '' then
  begin
    mPlanning.CollectPieces;
    AReason := mPlanning.ConditionalIssue;
  end;
  if AReason = '' then
  begin
    AReason := mPlanning.ResolveIssue;
  end;
  if AReason = '' then
  begin
    AReason := mPlanning.CircularIssue;
  end;
  if AReason = '' then
  begin
    mPlanning.BuildNewUnit;
    AReason := mPlanning.OriginEditsIssue;
  end;
  if AReason = '' then
  begin
    AReason := mPlanning.ParseIssue;
  end;
  APlan := mPlanning.Plan;
  Result := AReason = '';
end;

class function TMoveClass.UpdateUser(const AText: string; ATree: TSyntaxTree; const ANames: TMoveClassNames;
  const AReferences: TArray<TTextRange>; AAddUses: Boolean; out AEdits: TArray<TTextEdit>): Boolean;
var
  mFirst, mFallback: Integer;
begin
  AEdits := QualifierEditsFor(ATree.Tokens, ANames, AReferences, mFirst);
  if mFirst < 0 then
  begin
    Exit(False);
  end;
  if AAddUses and not MatchText(ANames.NewUnit, TPascalUses.UsedUnits(ATree.Tokens)) then
  begin
    mFallback := -1;
    if AReferences <> nil then
    begin
      mFallback := mFirst;
    end;
    AddUserUses(AText, ATree, ANames.NewUnit, ANames.OriginUnit, mFallback, AEdits);
  end;
  Result := AEdits <> nil;
end;

initialization
  TAtlasTextTables.Add('Editing.MoveClass', cTexts);

end.
