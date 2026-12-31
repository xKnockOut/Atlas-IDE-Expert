/// <summary>Gemeinsamer Baustein der Listenregeln: Listentypen und der Lauf über die Anweisungen nach einer
/// Erzeugung.</summary>
/// <remarks>
/// Gemeinsamer Baustein der Prüfregeln für Listen und Indizes (#3385 bis #3389): welche Typen nullbasierte Listen,
/// Dictionaries und dynamische Arrays sind, und der Lauf über eine Anweisungsfolge, der eine „bekannte Anzahl“ mitführt
/// (Liste neu erzeugt und gezielt befüllt) oder eine „bewiesene Leere“ (Zweig einer Bedingung, die Count = 0 beweist).
///   Der Lauf folgt nur einem geraden Stück Code: begin-end-Blöcke, die Zweige eines if (jeder Zweig mit eigener Kopie
///   des Zustands) und der Rumpf eines try-finally. Jeder andere Gebrauch der Liste beendet die Zählung (Aufruf mit der
///   Liste als Argument, Zuweisung, Clear, Delete, Insert, Count in einer Bedingung, with, Schleifen und case, in
///   denen die Liste vorkommt, eine anonyme Methode); Add und Append zählen +1, Zugriffe X[c], X.Items[c], X.First und
///   X.Last werden gegen die Anzahl geprüft. Eine Anweisung, in der die Liste vorkommt, zählt nur, wenn alle Vorkommen
///   Zugriffe oder das eine Add sind. Felder und globale Variablen laufen streng: Jede Anweisung muss die Liste
///   nennen und ohne Aufruf auskommen, der sie verändern könnte (Aufruf einer eigenen Methode, Eigenschaft mit
///   Zugriffsmethode).
/// </remarks>
unit Rules.Internals.Builtin.Lists.Shared;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Rules.Internals.TypedScope;

const
  /// <summary>Eigenschaften einer Liste, die mit [Index] ein Element liefern (X.Items[I], X.Strings[I] …).</summary>
  cElementProperties: array[0..4] of string = ('Items', 'Strings', 'Objects', 'Names', 'ValueFromIndex');

type
  /// <summary>Art eines Typs für die Listen-Regeln.</summary>
  TListKind = (None, Strings, Items, DynArray, Dictionary);

  /// <summary>Form eines Zugriffs auf ein Element.</summary>
  TListAccessKind = (Index, First, Last);

  /// <summary>Ein Zugriff auf ein Element einer Liste.</summary>
  TListAccess = record
    /// <summary>Der ganze Zugriff (X[3], X.Items[3], X.First).</summary>
    Node: TSyntaxNode;
    Kind: TListAccessKind;
    /// <summary>Indexausdruck bei Index, sonst nil.</summary>
    IndexNode: TSyntaxNode;
  end;

  /// <summary>Sicher bekannte Anzahl der Elemente samt den Zeilen (0-basiert), die sie bestimmen.</summary>
  TKnownCount = record
    Count: Integer;
    FromLine: Integer;
    ToLine: Integer;
  end;

  /// <summary>Zugriff hinter dem Ende der sicher bekannten Anzahl.</summary>
  TListBreach = record
    /// <summary>Name der Liste, wie im Quelltext.</summary>
    Subject: string;
    Kind: TListKind;
    Access: TListAccess;
    Known: TKnownCount;
    /// <summary>Der Index ist eine Konstante: Index hält sie; sonst hat die Liste keine Elemente.</summary>
    HasIndex: Boolean;
    Index: Int64;
  end;

  TListBreachEvent = reference to procedure(const ABreach: TListBreach);

  /// <summary>Was ein Vorkommen der Liste im Beweis tut: ein Zugriff, der zum Beweis passt (Fehler), eine Abfrage, die
  /// nichts ändert, oder etwas anderes (Änderung, Weitergabe, nicht erkannt: der Lauf endet).</summary>
  TMentionRole = (Violating, Harmless, Unknown);

  /// <summary>Lauf über Anweisungsfolgen für eine Liste (Name einer Variablen); die abgeleitete Klasse sagt, was eine
  /// Anweisung mit ihr macht.</summary>
  TStatementWalk = class
  private
    FName: string;
    FTree: TSyntaxTree;
    /// <summary>Bedingungspfad der Stelle, an der die Liste entsteht: Anweisungen in anderen {$IFDEF}-Zweigen enden den
    /// Lauf, weil der Baum beide Zweige enthält.</summary>
    FPath: string;
    /// <summary>Wertet das if AIf aus; der Zustand gilt danach nur, wenn kein Zweig ihn geändert hat.</summary>
    function StepIf(AIf: TSyntaxNode): Boolean;
    /// <summary>Wertet das try ATry aus; nach einem except endet der Lauf, sofern es die Liste berührt oder der Lauf
    /// streng ist.</summary>
    function StepTry(ATry: TSyntaxNode): Boolean;
    /// <summary>Wertet die Anweisung AStatement aus; False beendet den Lauf.</summary>
    function Step(AStatement: TSyntaxNode): Boolean;
    /// <summary>Wertet die Kinder von AParent bis zum Index ALast aus; False beendet den Lauf.</summary>
    function RunChildren(AParent: TSyntaxNode; ALast: Integer): Boolean;
  protected
    FScope: TTypedScope;
    /// <summary>Felder und globale Variablen: jede Anweisung muss die Liste nennen.</summary>
    FStrict: Boolean;
    /// <summary>Ist ANode ein Vorkommen der Liste (X oder Self.X)?</summary>
    function IsSubject(ANode: TSyntaxNode): Boolean;
    /// <summary>Kommt die Liste unter ANode vor?</summary>
    function Touches(ANode: TSyntaxNode): Boolean;
    /// <summary>Ist der Knoten ANode selbst frei von Nebenwirkungen (die Kinder prüft SideEffectFree)?</summary>
    function NodeIsFree(ANode: TSyntaxNode): Boolean;
    /// <summary>Vorkommen der Liste unter ANode.</summary>
    function Mentions(ANode: TSyntaxNode): TArray<TSyntaxNode>;
    /// <summary>Ist ANode ohne Nebenwirkung auf die Liste (nur Namen von Variablen, Konstanten, Literale, Operatoren)?
    /// </summary>
    function SideEffectFree(ANode: TSyntaxNode): Boolean;
    /// <summary>Ist AMention die Liste in X[Index] oder X.Items[Index] (Strings, Objects …)? AAccess ist der Zugriff, AIndex
    /// der Index.</summary>
    function ElementOf(AMention: TSyntaxNode; out AAccess, AIndex: TSyntaxNode): Boolean;
    /// <summary>Die Rolle des Vorkommens AMention; AAccess ist der Knoten des Zugriffs (Index, Aufruf, Eigenschaft).
    /// Die Vorgabe kennt keinen Zugriff (Unknown).</summary>
    function RoleOf(AMention: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole; virtual;
    /// <summary>Ordnet alle Vorkommen der Liste in ANode mit RoleOf ein; ABreaches sind die Zugriffe der Rolle Violating.
    /// False, wenn ein Vorkommen Unknown ist oder in einer anonymen Methode steht, und bei Feldern und globalen
    /// Variablen, wenn ANode außerhalb der erkannten Zugriffe eine Nebenwirkung hat.</summary>
    function Judge(ANode: TSyntaxNode; out ABreaches: TArray<TSyntaxNode>): Boolean;
    /// <summary>Ist ANode ohne Nebenwirkung, von den Zugriffen ACovered selbst abgesehen (von ihnen zählen nur Index und
    /// Argumente)?</summary>
    function FreeOutside(ANode: TSyntaxNode; const ACovered: TArray<TSyntaxNode>): Boolean;
    /// <summary>Zustand zum Vergleich der Zweige eines if (für die Anzahl: die Anzahl).</summary>
    function Mark: Integer; virtual;
    /// <summary>Setzt den Zustand auf AMark zurück; die Vorgabe hat keinen eigenen Zustand.</summary>
    procedure Restore(AMark: Integer); virtual;
    /// <summary>Wertet eine Anweisung aus, in der die Liste vorkommt; False beendet den Lauf.</summary>
    function Simple(AStatement: TSyntaxNode): Boolean; virtual; abstract;
    /// <summary>Wertet einen Ausdruck aus (Bedingung eines if); False beendet den Lauf.</summary>
    function Expression(ANode: TSyntaxNode): Boolean; virtual; abstract;
  public
    /// <summary>Lauf über AScope und ATree für die Liste AName; AStrict: nur sichere Wege.</summary>
    constructor Create(AScope: TTypedScope; ATree: TSyntaxTree; const AName: string; AStrict: Boolean);
    /// <summary>Läuft über AStatements hinter AOrigin (der Anweisung, die die Liste erzeugt); True, wenn die Liste
    /// danach noch unverändert bekannt ist.</summary>
    function Run(AOrigin: TSyntaxNode; const AStatements: TArray<TSyntaxNode>): Boolean;
    /// <summary>Wertet den Ausdruck AExpression aus, der an der Stelle AOrigin steht (der rechte Operand von and und or
    /// sieht den Zustand nach dem linken); False, wenn die Liste danach nicht mehr bekannt ist.</summary>
    function RunExpression(AOrigin, AExpression: TSyntaxNode): Boolean;
  end;

  /// <summary>Lauf mit bekannter Anzahl: Add zählt, Zugriffe hinter dem Ende gehen an AOnBreach.</summary>
  TCountWalk = class(TStatementWalk)
  private
    FKnown: TKnownCount;
    FKind: TListKind;
    FOnBreach: TListBreachEvent;
    function IsAdd(AStatement: TSyntaxNode): Boolean;
    function IndexOf(AMention: TSyntaxNode; var AAccess: TListAccess): Boolean;
    function EndOf(AMember: TSyntaxNode; var AAccess: TListAccess): Boolean;
    function PropertyIndexOf(AMember: TSyntaxNode; var AAccess: TListAccess): Boolean;
    function AccessOf(AMention: TSyntaxNode; out AAccess: TListAccess): Boolean;
    /// <summary>Prüft den Zugriff AAccess gegen die bekannte Anzahl und meldet ihn, wenn er dahinter greift.</summary>
    procedure Check(const AAccess: TListAccess);
  protected
    function Mark: Integer; override;
    procedure Restore(AMark: Integer); override;
    function Simple(AStatement: TSyntaxNode): Boolean; override;
    function Expression(ANode: TSyntaxNode): Boolean; override;
  public
    /// <summary>Wie TStatementWalk.Create, dazu Art AKind, bekannte Anzahl AKnown und Meldung AOnBreach.</summary>
    constructor Create(AScope: TTypedScope; ATree: TSyntaxTree; const AName: string; AStrict: Boolean;
      AKind: TListKind; const AKnown: TKnownCount; const AOnBreach: TListBreachEvent);
  end;

  /// <summary>Wo und womit eine Liste entsteht: der Gegenstand einer Anweisung wie X := TStringList.Create.</summary>
  TListCreation = record
    Target: TSyntaxNode;
    Name: string;
    Kind: TListKind;
    Count: Integer;
    /// <summary>Feld oder globale Variable: der Lauf ist streng.</summary>
    IsStrict: Boolean;
  end;

  /// <summary>Grundlage der Regeln, die Listen verfolgen: Typen, Erzeugen und Anlauf eines Laufs.</summary>
  TListRun = class(TTypedExpressionRun)
  private
    function CreationCall(ACall: TSyntaxNode; out AKind: TListKind; out ACount: Integer): Boolean;
    function CreationValue(AValue: TSyntaxNode; out AKind: TListKind; out ACount: Integer): Boolean;
    function SetLengthCreation(AStatement: TSyntaxNode; var ACreation: TListCreation): Boolean;
    /// <summary>Ist die Liste AName in ATarget in einer anonymen oder verschachtelten Routine erfasst?</summary>
    function Captured(ATarget: TSyntaxNode; const ASymbol: TResolvedSymbol; const AName: string): Boolean;
    function DynamicArrayDeclared(const ASymbol: TResolvedSymbol): Boolean;
  protected
    /// <summary>Art des Typs von ANode; None, wenn der Typ nicht sicher bekannt ist.</summary>
    function KindOf(ANode: TSyntaxNode): TListKind;
    /// <summary>Wird die Liste ANode (X oder Self.X) in der Routine sicher nur hier benutzt? AStrict: Feld oder
    /// globale Variable (streng laufen); False bei Ausdrücken anderer Form, unbekanntem Typ, eingefangenen Variablen
    /// und Anweisungen in with.</summary>
    function Trackable(ANode: TSyntaxNode; out AName: string; out AStrict: Boolean): Boolean;
    /// <summary>Erzeugt AStatement eine neue Liste (X := TStringList.Create, SetLength(A, 3), A := [1, 2])? Der Typ von
    /// X muss zur erzeugten Art passen.</summary>
    function Creation(AStatement: TSyntaxNode; out ACreation: TListCreation): Boolean;
    /// <summary>Die Anweisungen hinter AStatement in derselben Anweisungsfolge (begin-end, try-Rumpf, finally); leer
    /// ohne.</summary>
    function Following(AStatement: TSyntaxNode): TArray<TSyntaxNode>;
    /// <summary>Verfolgt die Liste, die AStatement neu erzeugt, über die folgenden Anweisungen und meldet Zugriffe hinter
    /// ihrem Ende an AOnBreach.</summary>
    procedure TrackCreation(AStatement: TSyntaxNode; const AOnBreach: TListBreachEvent);
  end;

/// <summary>Art des Typs ATypeName (so geschrieben wie im Quelltext, mit oder ohne Unit-Präfix): TStrings und
/// TStringList sind Strings, TList und TList&lt;T&gt; Items, array of T und TArray&lt;T&gt; DynArray, TDictionary
/// Dictionary.</summary>
function ListKindOfType(const ATypeName: string): TListKind;

/// <summary>Ist ATypeName ein Typ, dessen Anzahl bei TStrings.Add und TList.Add um eins wächst (Strings, Items)?
/// </summary>
function GrowsByAdd(AKind: TListKind): Boolean;

/// <summary>Endet AStatement immer mit Exit, Break, Continue, Halt oder raise? Bei einem Block zählt die letzte
/// Anweisung, bei einem if beide Zweige (ohne else nie).</summary>
function EndsInJump(AStatement: TSyntaxNode): Boolean;

/// <summary>Ist ANode ein Name oder eine Kette A.B.C ohne Aufruf und Index? Nur sie liefert bei jeder Auswertung
/// dasselbe Objekt.</summary>
function IsPlainPath(ANode: TSyntaxNode): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Trees;

const
  cStringsTypes: array[0..2] of string = ('tstrings', 'tstringlist', 'thashedstringlist');
  cItemsTypes: array[0..6] of string = ('tlist', 'tobjectlist', 'tinterfacelist', 'tcomponentlist', 'tclasslist',
    'tthreadlist', 'tcollection');
  cDynArrayTypes: array[0..13] of string = ('tarray', 'tbytes', 'tstringdynarray', 'tintegerdynarray',
    'tcardinaldynarray', 'twordynarray', 'tsmallintdynarray', 'tbytedynarray', 'tint64dynarray', 'tlongworddynarray',
    'tsingledynarray', 'tdoubledynarray', 'tbooleandynarray', 'tpointerdynarray');
  cDictionaryTypes: array[0..1] of string = ('tdictionary', 'tobjectdictionary');
  cUnitPrefixes: array[0..4] of string = ('system.generics.collections.', 'system.classes.', 'system.contnrs.',
    'system.inifiles.', 'system.types.');
  /// <summary>Klassen, die eine neue Liste liefern, wenn ihr Create ohne Elemente aufgerufen wird.</summary>
  cCreatedStrings: array[0..1] of string = ('tstringlist', 'thashedstringlist');
  cCreatedItems: array[0..5] of string = ('tlist', 'tobjectlist', 'tinterfacelist', 'tcomponentlist', 'tclasslist',
    'tthreadlist');
  /// <summary>Elementzugriffe über eine Eigenschaft mit Index.</summary>
  cStringsIndexed: array[0..3] of string = ('Strings', 'Objects', 'Names', 'ValueFromIndex');
  cJumps: array[0..3] of string = ('Exit', 'Break', 'Continue', 'Halt');
  cSafeCalls: array[0..6] of string = ('Length', 'High', 'Low', 'Ord', 'Chr', 'Succ', 'Pred');
  cMaxCreatedCount = 100000;

function NormalizedType(const ATypeName: string): string;
var
  mPrefix: string;
begin
  Result := LowerCase(StringReplace(ATypeName, ' ', '', [rfReplaceAll]));
  for mPrefix in cUnitPrefixes do
  begin
    if StartsStr(mPrefix, Result) then
    begin
      Result := Copy(Result, Length(mPrefix) + 1, MaxInt);
    end;
  end;
end;

/// <summary>Ist AName einer der ANames, mit oder ohne generisches Argument (TList und TList&lt;string&gt;)?</summary>
function MatchesType(const AName: string; const ANames: array of string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in ANames do
  begin
    Result := Result or (AName = mItem) or StartsStr(mItem + '<', AName);
  end;
end;

function IsDynamicArrayText(const AName: string): Boolean;
begin
  Result := StartsStr('arrayof', AName) or MatchesType(AName, cDynArrayTypes);
end;

function ListKindOfType(const ATypeName: string): TListKind;
var
  mName: string;
begin
  mName := NormalizedType(ATypeName);
  Result := TListKind.None;
  if mName = '' then
  begin
    Exit;
  end;
  if IsDynamicArrayText(mName) then
  begin
    Result := TListKind.DynArray;
  end
  else if MatchesType(mName, cStringsTypes) then
  begin
    Result := TListKind.Strings;
  end
  else if MatchesType(mName, cItemsTypes) then
  begin
    Result := TListKind.Items;
  end
  else if MatchesType(mName, cDictionaryTypes) then
  begin
    Result := TListKind.Dictionary;
  end;
end;

function GrowsByAdd(AKind: TListKind): Boolean;
begin
  Result := AKind in [TListKind.Strings, TListKind.Items];
end;

/// <summary>Ist ANode der Aufruf einer Anweisung wie Exit, Break, Continue oder Halt (mit oder ohne Argument)?</summary>
function IsJumpStatement(AStatement: TSyntaxNode): Boolean;
var
  mTarget: TSyntaxNode;
begin
  Result := False;
  if (AStatement.Kind <> TSyntaxKind.CallStatement) or (AStatement.ChildCount <> 1) then
  begin
    Exit;
  end;
  mTarget := AStatement[0];
  if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount > 0) then
  begin
    mTarget := mTarget[0];
  end;
  Result := (mTarget.Kind = TSyntaxKind.Identifier) and MatchText(mTarget.Name, cJumps);
end;

function IsPlainPath(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Kind = TSyntaxKind.Identifier;
  if ANode.Kind = TSyntaxKind.MemberAccess then
  begin
    Result := (ANode.ChildCount = 1) and IsPlainPath(ANode[0]);
  end;
end;

function EndsInJump(AStatement: TSyntaxNode): Boolean;
begin
  case AStatement.Kind of
    TSyntaxKind.Block:
      Result := (AStatement.ChildCount > 0) and EndsInJump(AStatement[AStatement.ChildCount - 1]);
    TSyntaxKind.IfStatement:
      Result := (AStatement.ChildCount = 3) and EndsInJump(AStatement[1]) and EndsInJump(AStatement[2]);
    TSyntaxKind.RaiseStatement:
      Result := True;
  else
    Result := IsJumpStatement(AStatement);
  end;
end;

{ TStatementWalk }

constructor TStatementWalk.Create(AScope: TTypedScope; ATree: TSyntaxTree; const AName: string; AStrict: Boolean);
begin
  inherited Create;
  FScope := AScope;
  FTree := ATree;
  FName := AName;
  FStrict := AStrict;
end;

function TStatementWalk.IsSubject(ANode: TSyntaxNode): Boolean;
begin
  Result := False;
  if ANode.Kind = TSyntaxKind.Identifier then
  begin
    Result := ANode.IsIdentifierUse(FName);
  end
  else if ANode.Kind = TSyntaxKind.MemberAccess then
  begin
    Result := (ANode.ChildCount = 1) and (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'Self') and
      SameText(ANode.Name, FName);
  end;
end;

function TStatementWalk.Touches(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if IsSubject(AVisited) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

function TStatementWalk.Mentions(ANode: TSyntaxNode): TArray<TSyntaxNode>;
var
  mFound: TList<TSyntaxNode>;
begin
  mFound := TList<TSyntaxNode>.Create;
  try
    ANode.Walk(
      function(AVisited: TSyntaxNode): Boolean
      begin
        Result := True;
        if IsSubject(AVisited) then
        begin
          mFound.Add(AVisited);
        end;
      end);
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

/// <summary>Ist der Knoten ANode selbst frei von Nebenwirkungen (die Kinder prüft SideEffectFree)? Ein Bezeichner ohne
/// Klammern kann eine Funktion sein: nur Variablen, Felder, Konstanten und Eigenschaften gelten als frei.</summary>
function TStatementWalk.NodeIsFree(ANode: TSyntaxNode): Boolean;
var
  mSymbol: TResolvedSymbol;
begin
  case ANode.Kind of
    TSyntaxKind.AnonymousMethod, TSyntaxKind.AddressOf, TSyntaxKind.InheritedExpr:
      Result := False;
    TSyntaxKind.Call:
      Result := (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.Identifier) and
        MatchText(ANode[0].Name, cSafeCalls);
    TSyntaxKind.Identifier:
    begin
      mSymbol := FScope.Resolver.Resolve(FTree, FScope.FileName, ANode.StartPos);
      Result := MatchText(ANode.Name, ['Self', 'nil', 'True', 'False']) or (mSymbol.Found and
        ((mSymbol.Kind = TResolvedKind.Local) or (mSymbol.SymbolKind in [TIndexSymbolKind.Variable,
        TIndexSymbolKind.Field, TIndexSymbolKind.Constant, TIndexSymbolKind.EnumMember, TIndexSymbolKind.Property_])));
    end;
  else
    Result := True;
  end;
end;

function TStatementWalk.SideEffectFree(ANode: TSyntaxNode): Boolean;
var
  mChild, mFirst: Integer;
begin
  Result := NodeIsFree(ANode);
  mFirst := 0;
  if ANode.Kind = TSyntaxKind.Call then
  begin
    // Der Name der erlaubten Routine ist kein Bezeichner einer Variablen.
    mFirst := 1;
  end;
  for mChild := mFirst to ANode.ChildCount - 1 do
  begin
    Result := Result and SideEffectFree(ANode[mChild]);
  end;
end;

function TStatementWalk.ElementOf(AMention: TSyntaxNode; out AAccess, AIndex: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  AAccess := nil;
  AIndex := nil;
  mParent := AMention.Parent;
  if (mParent <> nil) and (mParent.Kind = TSyntaxKind.MemberAccess) and (mParent[0] = AMention) and
    MatchText(mParent.Name, cElementProperties) then
  begin
    AMention := mParent;
    mParent := mParent.Parent;
  end;
  Result := (mParent <> nil) and (mParent.Kind = TSyntaxKind.IndexAccess) and (mParent[0] = AMention) and
    (mParent.ChildCount = 2);
  if Result then
  begin
    AAccess := mParent;
    AIndex := mParent[1];
  end;
end;

function TStatementWalk.RoleOf(AMention: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
begin
  AAccess := nil;
  Result := TMentionRole.Unknown;
end;

function TStatementWalk.FreeOutside(ANode: TSyntaxNode; const ACovered: TArray<TSyntaxNode>): Boolean;
var
  mNode: TSyntaxNode;
  mChild, mFirst: Integer;
begin
  Result := NodeIsFree(ANode);
  mFirst := Ord(ANode.Kind = TSyntaxKind.Call);
  for mNode in ACovered do
  begin
    if mNode = ANode then
    begin
      Result := True;
      mFirst := 1;
    end;
  end;
  for mChild := mFirst to ANode.ChildCount - 1 do
  begin
    Result := Result and FreeOutside(ANode[mChild], ACovered);
  end;
end;

function TStatementWalk.Judge(ANode: TSyntaxNode; out ABreaches: TArray<TSyntaxNode>): Boolean;
var
  mMention, mAccess: TSyntaxNode;
  mRole: TMentionRole;
  mCovered: TArray<TSyntaxNode>;
begin
  ABreaches := nil;
  mCovered := nil;
  for mMention in Mentions(ANode) do
  begin
    mRole := RoleOf(mMention, mAccess);
    // Eine anonyme Methode läuft später, mit anderem Inhalt.
    if (mRole = TMentionRole.Unknown) or
      (TSyntaxNodes.Enclosing(mMention, [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl], ANode) <> nil) then
    begin
      Exit(False);
    end;
    mCovered := mCovered + [mAccess];
    if mRole = TMentionRole.Violating then
    begin
      ABreaches := ABreaches + [mAccess];
    end;
  end;
  Result := not FStrict or FreeOutside(ANode, mCovered);
end;

function TStatementWalk.Mark: Integer;
begin
  Result := 0;
end;

procedure TStatementWalk.Restore(AMark: Integer);
begin
  // Zustand ohne eigene Werte: nichts zurückzusetzen.
end;

function TStatementWalk.RunChildren(AParent: TSyntaxNode; ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 0 to ALast do
  begin
    Result := Step(AParent[mIndex]);
    if not Result then
    begin
      Exit;
    end;
  end;
end;

function TStatementWalk.StepIf(AIf: TSyntaxNode): Boolean;
var
  mMark, mBranch: Integer;
begin
  Result := Expression(AIf[0]);
  if not Result then
  begin
    Exit;
  end;
  // Jeder Zweig läuft mit dem Zustand vor dem if; danach gilt der Zustand nur, wenn kein Zweig ihn geändert hat.
  mMark := Mark;
  for mBranch := 1 to AIf.ChildCount - 1 do
  begin
    Result := Step(AIf[mBranch]) and (Mark = mMark);
    Restore(mMark);
    if not Result then
    begin
      Exit;
    end;
  end;
end;

function TStatementWalk.StepTry(ATry: TSyntaxNode): Boolean;
var
  mLast: TSyntaxNode;
begin
  mLast := ATry[ATry.ChildCount - 1];
  if mLast.Kind <> TSyntaxKind.FinallyBlock then
  begin
    // try-except: Der Zweig der Ausnahme kennt den Zustand nicht, hier endet der Lauf.
    Result := not Touches(ATry) and not FStrict;
    Exit;
  end;
  Result := RunChildren(ATry, ATry.ChildCount - 2) and not Touches(mLast);
end;

function TStatementWalk.Step(AStatement: TSyntaxNode): Boolean;
begin
  if FScope.PathOf(AStatement) <> FPath then
  begin
    Exit(False);
  end;
  case AStatement.Kind of
    TSyntaxKind.Block:
      Result := RunChildren(AStatement, AStatement.ChildCount - 1);
    TSyntaxKind.TryStatement:
      Result := StepTry(AStatement);
    TSyntaxKind.EmptyStatement:
      Result := True;
    TSyntaxKind.IfStatement:
      Result := (not FStrict or Touches(AStatement)) and StepIf(AStatement);
    TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst:
    begin
      if Touches(AStatement) then
      begin
        Result := Simple(AStatement);
      end
      else
      begin
        Result := not FStrict and not IsJumpStatement(AStatement);
      end;
    end;
  else
    // Schleifen, case, with, raise, goto, Marken, Assembler: ohne die Liste unberührt, sonst Ende.
    Result := not FStrict and not Touches(AStatement) and not (AStatement.Kind in [TSyntaxKind.RaiseStatement,
      TSyntaxKind.GotoStatement, TSyntaxKind.LabeledStatement, TSyntaxKind.AsmBlock]);
  end;
end;

function TStatementWalk.Run(AOrigin: TSyntaxNode; const AStatements: TArray<TSyntaxNode>): Boolean;
var
  mStatement: TSyntaxNode;
begin
  Result := True;
  FPath := FScope.PathOf(AOrigin);
  for mStatement in AStatements do
  begin
    Result := Step(mStatement);
    if not Result then
    begin
      Exit;
    end;
  end;
end;

function TStatementWalk.RunExpression(AOrigin, AExpression: TSyntaxNode): Boolean;
begin
  FPath := FScope.PathOf(AOrigin);
  Result := (FScope.PathOf(AExpression) = FPath) and Expression(AExpression);
end;

{ TCountWalk }

constructor TCountWalk.Create(AScope: TTypedScope; ATree: TSyntaxTree; const AName: string; AStrict: Boolean;
  AKind: TListKind; const AKnown: TKnownCount; const AOnBreach: TListBreachEvent);
begin
  inherited Create(AScope, ATree, AName, AStrict);
  FKind := AKind;
  FKnown := AKnown;
  FOnBreach := AOnBreach;
end;

function TCountWalk.Mark: Integer;
begin
  Result := FKnown.Count;
end;

procedure TCountWalk.Restore(AMark: Integer);
begin
  FKnown.Count := AMark;
end;

/// <summary>Zählt der Aufruf AName mit AArgs Argumenten bei einer Liste der Art AKind ein Element dazu (Add, Append, bei
/// Strings auch AddObject)?</summary>
function IsAddName(const AName: string; AArgs: Integer; AKind: TListKind): Boolean;
begin
  Result := False;
  if AArgs = 1 then
  begin
    Result := MatchText(AName, ['Add', 'Append']);
  end
  else if AArgs = 2 then
  begin
    Result := (AKind = TListKind.Strings) and SameText(AName, 'AddObject');
  end;
end;

/// <summary>Ist AStatement X.Add(Ausdruck), X.Append(Ausdruck) oder X.AddObject(Text, Objekt) mit einem Ergebnis, das
/// niemand liest, und Argumenten, die X nicht nennen?</summary>
function TCountWalk.IsAdd(AStatement: TSyntaxNode): Boolean;
var
  mCall, mCallee: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  if (AStatement.Kind <> TSyntaxKind.CallStatement) or (AStatement.ChildCount <> 1) or not GrowsByAdd(FKind) then
  begin
    Exit;
  end;
  mCall := AStatement[0];
  if (mCall.Kind <> TSyntaxKind.Call) or (mCall.ChildCount < 2) then
  begin
    Exit;
  end;
  mCallee := mCall[0];
  Result := (mCallee.Kind = TSyntaxKind.MemberAccess) and (mCallee.ChildCount = 1) and IsSubject(mCallee[0]) and
    IsAddName(mCallee.Name, mCall.ChildCount - 1, FKind);
  for mIndex := 1 to mCall.ChildCount - 1 do
  begin
    Result := Result and not Touches(mCall[mIndex]) and (not FStrict or SideEffectFree(mCall[mIndex]));
  end;
end;

/// <summary>Ist AMention die Liste in X[Index] (dann mit dem Index)?</summary>
function TCountWalk.IndexOf(AMention: TSyntaxNode; var AAccess: TListAccess): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := AMention.Parent;
  Result := (mParent.Kind = TSyntaxKind.IndexAccess) and (mParent[0] = AMention) and (mParent.ChildCount = 2);
  if Result then
  begin
    AAccess.Node := mParent;
    AAccess.Kind := TListAccessKind.Index;
    AAccess.IndexNode := mParent[1];
  end;
end;

/// <summary>Ist AMember (X.First, X.Last, auch mit Klammern) der Zugriff auf das erste oder letzte Element?</summary>
function TCountWalk.EndOf(AMember: TSyntaxNode; var AAccess: TListAccess): Boolean;
var
  mOuter: TSyntaxNode;
begin
  Result := (FKind = TListKind.Items) and MatchText(AMember.Name, ['First', 'Last']);
  if not Result then
  begin
    Exit;
  end;
  AAccess.Node := AMember;
  mOuter := AMember.Parent;
  if (mOuter <> nil) and (mOuter.Kind = TSyntaxKind.Call) and (mOuter[0] = AMember) and (mOuter.ChildCount = 1) then
  begin
    AAccess.Node := mOuter;
  end;
  AAccess.Kind := TListAccessKind.First;
  if SameText(AMember.Name, 'Last') then
  begin
    AAccess.Kind := TListAccessKind.Last;
  end;
end;

/// <summary>Ist AMember (X.Items, X.Strings, X.Objects …) eine Eigenschaft mit Index, die gerade indiziert wird?
/// </summary>
function TCountWalk.PropertyIndexOf(AMember: TSyntaxNode; var AAccess: TListAccess): Boolean;
var
  mOuter: TSyntaxNode;
begin
  mOuter := AMember.Parent;
  Result := (mOuter <> nil) and (mOuter.Kind = TSyntaxKind.IndexAccess) and (mOuter[0] = AMember) and
    (mOuter.ChildCount = 2) and ((FKind = TListKind.Items) and SameText(AMember.Name, 'Items') or
    (FKind = TListKind.Strings) and MatchText(AMember.Name, cStringsIndexed));
  if Result then
  begin
    AAccess.Node := mOuter;
    AAccess.Kind := TListAccessKind.Index;
    AAccess.IndexNode := mOuter[1];
  end;
end;

/// <summary>Zugriff, dessen Liste AMention ist (X[c], X.Items[c], X.Strings[c], X.First, X.Last); False bei jeder
/// anderen Verwendung.</summary>
function TCountWalk.AccessOf(AMention: TSyntaxNode; out AAccess: TListAccess): Boolean;
var
  mParent: TSyntaxNode;
begin
  AAccess := Default(TListAccess);
  mParent := AMention.Parent;
  Result := False;
  if mParent = nil then
  begin
    Exit;
  end;
  if mParent.Kind = TSyntaxKind.IndexAccess then
  begin
    Result := IndexOf(AMention, AAccess);
  end
  else if (mParent.Kind = TSyntaxKind.MemberAccess) and (mParent[0] = AMention) then
  begin
    Result := EndOf(mParent, AAccess) or PropertyIndexOf(mParent, AAccess);
  end;
end;

procedure TCountWalk.Check(const AAccess: TListAccess);
var
  mBreach: TListBreach;
begin
  mBreach := Default(TListBreach);
  mBreach.Subject := FName;
  mBreach.Kind := FKind;
  mBreach.Access := AAccess;
  mBreach.Known := FKnown;
  if AAccess.Kind = TListAccessKind.Index then
  begin
    mBreach.HasIndex := FScope.Values.EvaluateNode(AAccess.IndexNode, mBreach.Index);
    if mBreach.HasIndex and (mBreach.Index < FKnown.Count) then
    begin
      Exit;
    end;
    // Ohne Elemente scheitert jeder Index, auch ein berechneter.
    if not mBreach.HasIndex and (FKnown.Count <> 0) then
    begin
      Exit;
    end;
  end
  else if FKnown.Count <> 0 then
  begin
    Exit;
  end;
  FOnBreach(mBreach);
end;

function TCountWalk.Expression(ANode: TSyntaxNode): Boolean;
var
  mMentions: TArray<TSyntaxNode>;
  mMention: TSyntaxNode;
  mAccesses: TArray<TListAccess>;
  mAccess: TListAccess;
begin
  Result := not FStrict or SideEffectFree(ANode);
  if not Result then
  begin
    Exit;
  end;
  mMentions := Mentions(ANode);
  mAccesses := nil;
  for mMention in mMentions do
  begin
    // Eine anonyme Methode läuft später, mit einer anderen Anzahl.
    if (TSyntaxNodes.Enclosing(mMention, [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl], ANode) <> nil) or
      not AccessOf(mMention, mAccess) then
    begin
      Exit(False);
    end;
    mAccesses := mAccesses + [mAccess];
  end;
  for mAccess in mAccesses do
  begin
    Check(mAccess);
  end;
end;

function TCountWalk.Simple(AStatement: TSyntaxNode): Boolean;
begin
  if IsAdd(AStatement) then
  begin
    Inc(FKnown.Count);
    FKnown.ToLine := AStatement.EndPos.Line;
    Result := True;
    Exit;
  end;
  Result := Expression(AStatement);
end;

{ TListRun }

/// <summary>Ist die Variable oder das Feld ASymbol in dieser Datei als Array ohne Indextyp (array of T) deklariert?
/// Der Typ hat keinen Namen und steht nur in der Deklaration.</summary>
function TListRun.DynamicArrayDeclared(const ASymbol: TResolvedSymbol): Boolean;
var
  mDecl: TSyntaxNode;
  mName: string;
begin
  Result := False;
  if (ASymbol.Kind <> TResolvedKind.Local) and (ASymbol.FileName <> '') and
    not TPathKeys.Same(ASymbol.FileName, FScope.FileName) then
  begin
    Exit;
  end;
  for mDecl in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.VarDecl, TSyntaxKind.Field]) do
  begin
    if (mDecl.StartPos.Line <= ASymbol.SelectionRange.StartPos.Line) and
      (mDecl.EndPos.Line >= ASymbol.SelectionRange.StartPos.Line) and (mDecl.ChildCount > 0) and
      (mDecl[0].Kind = TSyntaxKind.ArrayType) and (mDecl[0].ChildCount = 1) then
    begin
      for mName in mDecl.Name.Split([',']) do
      begin
        Result := Result or SameText(Trim(mName), ASymbol.Name);
      end;
    end;
  end;
end;

function TListRun.KindOf(ANode: TSyntaxNode): TListKind;
var
  mName: string;
  mSymbol, mType: TResolvedSymbol;
  mFound: Boolean;
begin
  mName := TypeNameOf(ANode);
  // Ein Typ ohne Namen (array of string) steht nur in der Deklaration der Variablen.
  if (mName = '') and FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, mSymbol, mType, mFound) and
    DynamicArrayDeclared(mSymbol) then
  begin
    mName := 'array of';
  end;
  Result := ListKindOfType(mName);
end;

/// <summary>Ist ASymbol eine lokale Variable, die außerhalb von AScope deklariert ist (äußere Routine)?</summary>
function DeclaredOutside(const ASymbol: TResolvedSymbol; AScope: TSyntaxNode): Boolean;
var
  mRange: TTextRange;
begin
  mRange := TTextRange.Create(AScope.StartPos, AScope.EndPos);
  Result := (ASymbol.Kind = TResolvedKind.Local) and not mRange.Encloses(ASymbol.SelectionRange.StartPos);
end;

function TListRun.Captured(ATarget: TSyntaxNode; const ASymbol: TResolvedSymbol; const AName: string): Boolean;
var
  mScope, mNested: TSyntaxNode;
begin
  mScope := TSyntaxNodes.Enclosing(ATarget, [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
  if mScope = nil then
  begin
    Exit(False);
  end;
  Result := DeclaredOutside(ASymbol, mScope);
  if Result then
  begin
    Exit;
  end;
  // Eine lokale Routine oder anonyme Methode im Rumpf, die den Namen nennt, kann die Liste jederzeit verändern.
  for mNested in TSyntaxNodes.OfKinds(mScope, [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]) do
  begin
    if (mNested <> mScope) and (TSyntaxNode.IdentifierUses(mNested, AName) <> nil) then
    begin
      Exit(True);
    end;
  end;
end;

function TListRun.Trackable(ANode: TSyntaxNode; out AName: string; out AStrict: Boolean): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mScope: TSyntaxNode;
  mFound: Boolean;
begin
  AName := '';
  AStrict := False;
  Result := False;
  if ANode.Kind = TSyntaxKind.Identifier then
  begin
    AName := ANode.Name;
  end
  else if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and (ANode[0].Kind = TSyntaxKind.Identifier) and
    SameText(ANode[0].Name, 'Self') then
  begin
    AName := ANode.Name;
  end;
  mScope := TSyntaxNodes.Enclosing(ANode, [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
  // In with kann der Name zu einem Mitglied des with-Ausdrucks gehören. Der Typ muss nicht aufgelöst sein (die RTL kann
  // fehlen); nur die Deklaration einer Variablen oder eines Felds zählt, sicher immer mit dieser Stelle übersetzt.
  if (AName = '') or (TSyntaxNodes.Enclosing(ANode, [TSyntaxKind.WithStatement], mScope) <> nil) or
    not FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, mSymbol, mType, mFound) or
    (mSymbol.Kind = TResolvedKind.UnitName) or mSymbol.IsType or
    not (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field]) or
    not FScope.DeclarationSure(mSymbol, ANode) then
  begin
    Exit;
  end;
  AStrict := mSymbol.Kind <> TResolvedKind.Local;
  Result := not Captured(ANode, mSymbol, AName);
end;

/// <summary>Art und Anzahl, wenn ACall (T.Create oder T.Create(...)) eine neue, leere Liste anlegt.</summary>
function TListRun.CreationCall(ACall: TSyntaxNode; out AKind: TListKind; out ACount: Integer): Boolean;
var
  mCallee: TSyntaxNode;
  mText, mClass: string;
  mDot, mArgs: Integer;
begin
  AKind := TListKind.None;
  ACount := 0;
  Result := False;
  mCallee := ACall;
  mArgs := 0;
  if (ACall.Kind = TSyntaxKind.Call) and (ACall.ChildCount > 0) then
  begin
    mCallee := ACall[0];
    mArgs := ACall.ChildCount - 1;
  end;
  if mCallee.Kind <> TSyntaxKind.MemberAccess then
  begin
    Exit;
  end;
  mText := NormalizedType(FScope.Text(mCallee));
  mDot := LastDelimiter('.', mText);
  if (mDot = 0) or (Copy(mText, mDot + 1, MaxInt) <> 'create') then
  begin
    Exit;
  end;
  mClass := Copy(mText, 1, mDot - 1);
  // Ein Argument nur als Wahrheitswert (OwnsObjects); alles andere kann Elemente mitbringen oder die Reihenfolge ändern.
  if (mArgs > 1) or ((mArgs = 1) and not MatchText(FScope.Text(ACall[1]), ['True', 'False'])) then
  begin
    Exit;
  end;
  if MatchesType(mClass, cCreatedStrings) then
  begin
    AKind := TListKind.Strings;
  end
  else if MatchesType(mClass, cCreatedItems) then
  begin
    AKind := TListKind.Items;
  end;
  Result := AKind <> TListKind.None;
end;

/// <summary>Art und Anzahl, wenn AValue ein Array-Ausdruck mit bekannter Länge ([1, 2], TArray&lt;T&gt;.Create(1, 2)) ist
/// oder eine leere Liste anlegt.</summary>
function TListRun.CreationValue(AValue: TSyntaxNode; out AKind: TListKind; out ACount: Integer): Boolean;
begin
  AKind := TListKind.DynArray;
  ACount := 0;
  if AValue.Kind = TSyntaxKind.SetConstructor then
  begin
    // Ein Bereich (1..3) steht für mehrere Elemente: die Länge ist dann nicht sicher.
    Result := Length(TSyntaxNodes.OfKind(AValue, TSyntaxKind.RangeExpr)) = 0;
    ACount := AValue.ChildCount;
  end
  else if (AValue.Kind = TSyntaxKind.Call) and (AValue.ChildCount > 0) and (AValue[0].Kind = TSyntaxKind.MemberAccess) and
    StartsStr('tarray<', NormalizedType(FScope.Text(AValue[0]))) and SameText(AValue[0].Name, 'Create') then
  begin
    ACount := AValue.ChildCount - 1;
    Result := True;
  end
  else
  begin
    Result := CreationCall(AValue, AKind, ACount);
  end;
end;

/// <summary>SetLength(A, N) mit konstanter Länge N als Anweisung.</summary>
function TListRun.SetLengthCreation(AStatement: TSyntaxNode; var ACreation: TListCreation): Boolean;
var
  mCall: TSyntaxNode;
  mLength: Int64;
begin
  Result := False;
  if (AStatement.Kind <> TSyntaxKind.CallStatement) or (AStatement.ChildCount <> 1) or
    (AStatement[0].Kind <> TSyntaxKind.Call) then
  begin
    Exit;
  end;
  mCall := AStatement[0];
  if (mCall.ChildCount <> 3) or not SameText(FScope.Text(mCall[0]), 'SetLength') or
    not FScope.Values.EvaluateNode(mCall[2], mLength) or (mLength < 0) or (mLength > cMaxCreatedCount) then
  begin
    Exit;
  end;
  ACreation.Target := mCall[1];
  ACreation.Kind := TListKind.DynArray;
  ACreation.Count := Integer(mLength);
  Result := True;
end;

function TListRun.Creation(AStatement: TSyntaxNode; out ACreation: TListCreation): Boolean;
begin
  ACreation := Default(TListCreation);
  Result := False;
  if (AStatement.Kind = TSyntaxKind.AssignStatement) and (AStatement.ChildCount = 2) then
  begin
    ACreation.Target := AStatement[0];
    Result := CreationValue(AStatement[1], ACreation.Kind, ACreation.Count);
  end
  else if AStatement.Kind = TSyntaxKind.CallStatement then
  begin
    Result := SetLengthCreation(AStatement, ACreation);
  end;
  // Der Typ der Variablen muss eine Liste derselben Art sein (TStrings für TStringList, TList<T> für TList<T>).
  Result := Result and (KindOf(ACreation.Target) = ACreation.Kind) and
    Trackable(ACreation.Target, ACreation.Name, ACreation.IsStrict);
end;

function TListRun.Following(AStatement: TSyntaxNode): TArray<TSyntaxNode>;
var
  mParent: TSyntaxNode;
  mIndex, mLast: Integer;
begin
  Result := nil;
  mParent := AStatement.Parent;
  if (mParent = nil) or not (mParent.Kind in [TSyntaxKind.Block, TSyntaxKind.TryStatement, TSyntaxKind.FinallyBlock,
    TSyntaxKind.CaseElse]) then
  begin
    Exit;
  end;
  mLast := mParent.ChildCount - 1;
  // Hinter dem Rumpf eines try steht der finally- oder except-Teil: gehört nicht zur Folge.
  if (mParent.Kind = TSyntaxKind.TryStatement) and (mParent[mLast].Kind in [TSyntaxKind.FinallyBlock,
    TSyntaxKind.ExceptBlock]) then
  begin
    Dec(mLast);
  end;
  for mIndex := TSyntaxNodes.IndexOf(mParent, AStatement) + 1 to mLast do
  begin
    Result := Result + [mParent[mIndex]];
  end;
end;

procedure TListRun.TrackCreation(AStatement: TSyntaxNode; const AOnBreach: TListBreachEvent);
var
  mCreation: TListCreation;
  mKnown: TKnownCount;
  mWalk: TCountWalk;
begin
  if not Creation(AStatement, mCreation) then
  begin
    Exit;
  end;
  mKnown.Count := mCreation.Count;
  mKnown.FromLine := AStatement.StartPos.Line;
  mKnown.ToLine := AStatement.EndPos.Line;
  mWalk := TCountWalk.Create(FScope, FContext.Tree, mCreation.Name, mCreation.IsStrict, mCreation.Kind, mKnown, AOnBreach);
  try
    mWalk.Run(AStatement, Following(AStatement));
  finally
    mWalk.Free;
  end;
end;

end.
