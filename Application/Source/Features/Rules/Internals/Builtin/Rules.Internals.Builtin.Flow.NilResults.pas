/// <summary>Regel nil-result-dereferenced: Ergebnis, das nil sein kann, ohne Prüfung benutzt.</summary>
/// <remarks>
/// Regel nil-result-dereferenced (#3397): Ergebnis einer Routine, die bei „nicht gefunden“ nil liefert
/// (FindComponent, GetValue, FindField, RTTI …), wird ohne Prüfung benutzt: direkt (Mitgliedszugriff, harte
/// Umwandlung oder as mit Zugriff) oder über eine lokale Variable, die als Nächstes dereferenziert wird. Die Quellen
/// stehen in der Option nilSources als Typ.Mitglied (TJSONObject.GetValue) bzw. Routine (FindControl). Aufgelöst wird
/// über den Index: Eine eigene Methode gleichen Namens bleibt still. Ohne Index (Bibliothek nicht im Suchpfad)
/// entscheidet der deklarierte Typ des Empfängers, bei FindComponent ohne Empfänger eine Klasse mit unbekanntem
/// Vorfahren. Still bei GetValue&lt;T> (wirft selbst), bei einer gleichen Abfrage davor (Assigned(J.GetValue('k')) …),
/// innerhalb eines try mit except und bei Free. Korrektur nur für X := J.GetValue('k').Value mit String-Ziel:
/// TryGetValue mit leerem Ersatzwert.
/// </remarks>
unit Rules.Internals.Builtin.Flow.NilResults;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cNilResultDereferencedRuleId = 'nil-result-dereferenced';

type
  TNilResultDereferencedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Registriert nil-result-dereferenced.</summary>
procedure RegisterFlowNilResultRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin.MemberSources,
  Rules.Internals.Builtin.RoutineScans,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TNilResultText = (Title, Direct, ViaVariable, UseTryGetValue, TryGetValueFix);

const
  cTexts: array[TNilResultText] of TAtlasText = (
    (De: 'Ergebnis, das nil sein kann, ohne Prüfung benutzt';
     En: 'Result that can be nil used without a check'),
    (De: '%s liefert nil, wenn nichts gefunden wird; der Zugriff auf das Ergebnis löst dann eine Zugriffsverletzung ' +
      'aus, die den fehlenden Namen nicht verrät. Mit Assigned prüfen%s.';
     En: '%s returns nil when nothing is found; accessing the result then raises an access violation that does not ' +
      'name the missing entry. Check with Assigned%s.'),
    (De: '%s hält das Ergebnis von %s (Zeile %d), das nil sein kann, und wird hier ohne Prüfung benutzt; eine ' +
      'Zugriffsverletzung verrät den fehlenden Namen nicht. Vorher mit Assigned prüfen.';
     En: '%s holds the result of %s (line %d), which can be nil, and is used here without a check; an access ' +
      'violation does not name the missing entry. Check with Assigned first.'),
    (De: ' oder TryGetValue verwenden'; En: ' or use TryGetValue'),
    (De: 'Mit TryGetValue lesen, bei fehlendem Namen leer lassen';
     En: 'Read with TryGetValue, leave empty if missing'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Vorgabe von nilSources: Typ.Mitglied bzw. freie Routine.</summary>
  cDefaultSources: array[0..14] of string = ('TComponent.FindComponent', 'TDataSet.FindField',
    'TJSONObject.GetValue', 'TJSONValue.FindValue', 'TJSONObject.Get', 'TRttiContext.GetType',
    'TRttiContext.FindType', 'TRttiType.GetProperty', 'TRttiType.GetField', 'TRttiType.GetMethod',
    'TRttiType.GetIndexedProperty', 'FindControl', 'GetParentForm', 'TScreen.ActiveForm', 'GetClass');
  /// <summary>Quellen mit Typ, die ohne Empfänger in einer Klasse mit unbekanntem Vorfahren aufgerufen werden
  /// dürfen (Form, Frame, Datenmodul).</summary>
  cImplicitSelfTypes: array[0..1] of string = ('TComponent', 'TDataSet');
  /// <summary>Globale Variablen der VCL und ihr Typ, falls der Index sie nicht kennt.</summary>
  cKnownGlobals: array[0..0] of string = ('Screen=TScreen');
  cFreeMethods: array[0..0] of string = ('Free');

type

  /// <summary>Eine Prüfung einer Datei.</summary>
  TNilResultCheck = class(TTypedExpressionRun)
  private
    FSources: TArray<TMemberSource>;
    FDeclared: TDeclaredTypes;
    FForm: TDfmDocument;
    FFormLoaded: Boolean;
    function ListedInForm(ASource: TSyntaxNode): Boolean;
    function IsCalleeNode(ANode: TSyntaxNode): Boolean;
    function MemberOfSource(ANode: TSyntaxNode; out ACallee: TSyntaxNode): Boolean;
    function ReceiverType(ACallee: TSyntaxNode): string;
    function ResolvedAsSource(ANode, ACallee: TSyntaxNode; out AResolved: Boolean): Boolean;
    function FallbackSource(ACallee: TSyntaxNode): Boolean;
    function IsSource(ANode: TSyntaxNode; out ASourceText: string): Boolean;
    function IsCastCall(ANode: TSyntaxNode): Boolean;
    function Unwrapped(ANode: TSyntaxNode): TSyntaxNode;
    function DerefOf(ANode: TSyntaxNode): TSyntaxNode;
    function Normal(ANode: TSyntaxNode): string;
    function GuardKey(ANode: TSyntaxNode): string;
    function NeverNil(ANode: TSyntaxNode): Boolean;
    function GuardedBefore(ASource: TSyntaxNode): Boolean;
    function AssignedTo(ASource: TSyntaxNode; out AStatement: TSyntaxNode; out AVariable: string): Boolean;
    function FirstUseAfter(AStatement: TSyntaxNode; const AVariable: string): TSyntaxNode;
    function FixFor(ASource, ADeref: TSyntaxNode): TArray<TRuleFix>;
    procedure CheckDirect(ASource, ADeref: TSyntaxNode; const ASourceText: string);
    procedure CheckVariable(ASource: TSyntaxNode; const ASourceText: string);
    procedure CheckNode(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TNilResultCheck }

constructor TNilResultCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mEntry: string;
  mDefaults: TArray<string>;
begin
  inherited Create(AContext, AReport);
  FDeclared := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
  mDefaults := nil;
  for mEntry in cDefaultSources do
  begin
    mDefaults := mDefaults + [mEntry];
  end;
  FSources := TMemberSources.Parse(TRuleOptions.Strings(AContext.Options, 'nilSources', mDefaults));
end;

destructor TNilResultCheck.Destroy;
begin
  FForm.Free;
  FDeclared.Free;
  inherited Destroy;
end;

/// <summary>Ist ASource FindComponent('Name') des eigenen Formulars (ohne Empfänger oder Self) und steht Name als
/// Komponente in der Formulardatei neben der Unit? Dann liefert der Aufruf sicher eine Komponente.</summary>
function TNilResultCheck.ListedInForm(ASource: TSyntaxNode): Boolean;
var
  mCallee: TSyntaxNode;
  mChild: TDfmObject;
  mName: string;
begin
  Result := False;
  if (FContext.FormText = '') or (ASource.Kind <> TSyntaxKind.Call) or (ASource.ChildCount <> 2) or
    not SameText(ASource.Name, 'FindComponent') or (ASource[1].Kind <> TSyntaxKind.Literal) or
    (Copy(ASource[1].Name, 1, 1) <> '''') then
  begin
    Exit;
  end;
  mCallee := ASource[0];
  if (mCallee.Kind = TSyntaxKind.MemberAccess) and ((mCallee.ChildCount = 0) or
    not SameText(mCallee[0].Name, 'Self') or (mCallee[0].Kind <> TSyntaxKind.Identifier)) then
  begin
    Exit;
  end;
  if not FFormLoaded then
  begin
    FFormLoaded := True;
    FForm := TDfmParser.Parse(FContext.FormText);
  end;
  if (FForm = nil) or (FForm.Root = nil) then
  begin
    Exit;
  end;
  mName := TPascalLexer.UnquotedString(ASource[1].Name);
  for mChild in FForm.Root.Children do
  begin
    Result := Result or (mChild.FindNamed(mName) <> nil);
  end;
end;

/// <summary>Quelltext von ANode ohne Leerraum, klein geschrieben: zum Vergleichen gleicher Ausdrücke.</summary>
function TNilResultCheck.Normal(ANode: TSyntaxNode): string;
begin
  Result := LowerCase(StringReplace(FScope.Text(ANode), ' ', '', [rfReplaceAll]));
end;

/// <summary>Steht ANode vor der Klammer eines Aufrufs (J.GetValue in J.GetValue('a')), auch mit Typargumenten
/// (J.GetValue&lt;string&gt;('a'), dort hängt GenericArgs am äußeren Zugriff)?</summary>
function TNilResultCheck.IsCalleeNode(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  Result := False;
  if mParent = nil then
  begin
    Exit;
  end;
  Result := (mParent.Kind = TSyntaxKind.Call) and (mParent[0] = ANode);
  if not Result and (mParent.Kind = TSyntaxKind.MemberAccess) and (mParent.ChildCount > 0) and (mParent[0] = ANode) then
  begin
    Result := mParent.FindChild(TSyntaxKind.GenericArgs) <> nil;
  end;
end;

/// <summary>Ist ANode ein Aufruf oder Zugriff, dessen Mitglied in nilSources steht und der nicht GetValue&lt;T&gt;
/// ist? ACallee ist der Bezeichner bzw. Mitgliedszugriff vor der Klammer.</summary>
function TNilResultCheck.MemberOfSource(ANode: TSyntaxNode; out ACallee: TSyntaxNode): Boolean;
begin
  Result := False;
  ACallee := nil;
  if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0) then
  begin
    ACallee := ANode[0];
  end
  else if (ANode.Kind = TSyntaxKind.MemberAccess) and not IsCalleeNode(ANode) then
  begin
    ACallee := ANode;
  end;
  if (ACallee = nil) or not (ACallee.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    (ACallee.FindChild(TSyntaxKind.GenericArgs) <> nil) then
  begin
    Exit;
  end;
  Result := TMemberSources.HasMember(FSources, ACallee.Name);
end;

/// <summary>Typ des Empfängers vor dem Punkt: aufgelöst, sonst deklariert, sonst bekannte globale Variable (Screen).
/// '' ohne Empfänger oder unbekannt.</summary>
function TNilResultCheck.ReceiverType(ACallee: TSyntaxNode): string;
var
  mReceiver: TSyntaxNode;
  mGlobal: string;
begin
  Result := '';
  if (ACallee.Kind <> TSyntaxKind.MemberAccess) or (ACallee.ChildCount = 0) then
  begin
    Exit;
  end;
  mReceiver := ACallee[0];
  Result := TypeNameOf(mReceiver);
  if (Result = '') and (mReceiver.Kind = TSyntaxKind.Identifier) then
  begin
    Result := FDeclared.DeclaredType(mReceiver.Name, mReceiver.StartPos);
  end;
  if (Result = '') and (mReceiver.Kind = TSyntaxKind.Identifier) then
  begin
    for mGlobal in cKnownGlobals do
    begin
      if SameText(Copy(mGlobal, 1, Pos('=', mGlobal) - 1), mReceiver.Name) then
      begin
        Result := Copy(mGlobal, Pos('=', mGlobal) + 1, MaxInt);
      end;
    end;
  end;
  Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
end;

/// <summary>Löst ANode über den Index auf. AResolved: Der Index kennt die Deklaration; dann zählt nur sie. Quelle ist
/// ANode, wenn jede Deklaration eine Quelle meint (eine eigene Methode gleichen Namens bleibt still).</summary>
function TNilResultCheck.ResolvedAsSource(ANode, ACallee: TSyntaxNode; out AResolved: Boolean): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
  mCandidate: TResolvedSymbol;
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  Result := False;
  mCandidates := nil;
  if ANode.Kind = TSyntaxKind.Call then
  begin
    mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ACallee);
  end
  else if FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, mSymbol, mType, mTypeFound) and
    mSymbol.Found then
  begin
    mCandidates := [mSymbol];
  end;
  AResolved := Length(mCandidates) > 0;
  if not AResolved then
  begin
    Exit;
  end;
  Result := True;
  for mCandidate in mCandidates do
  begin
    Result := Result and TMemberSources.MatchesAny(FSources, mCandidate, FContext.Index) and
      FScope.DeclarationSure(mCandidate, ACallee);
  end;
end;

/// <summary>Ohne Auflösung (Bibliothek nicht im Index): Der deklarierte Typ des Empfängers nennt die Quelle, oder ein
/// Aufruf ohne Empfänger in einer Klasse mit unbekanntem Vorfahren (Form, Frame, Datenmodul) nennt ein Mitglied von
/// TComponent bzw. TDataSet.</summary>
function TNilResultCheck.FallbackSource(ACallee: TSyntaxNode): Boolean;
var
  mSource: TMemberSource;
  mType: string;
begin
  Result := False;
  mType := ReceiverType(ACallee);
  for mSource in FSources do
  begin
    if not SameText(mSource.Member, ACallee.Name) or (mSource.TypeName = '') then
    begin
      Continue;
    end;
    if ACallee.Kind = TSyntaxKind.MemberAccess then
    begin
      Result := Result or SameText(mSource.TypeName, mType);
    end
    else
    begin
      Result := Result or (MatchText(mSource.TypeName, cImplicitSelfTypes) and
        FScope.Resolver.HasUnknownAncestor);
    end;
  end;
end;

function TNilResultCheck.IsSource(ANode: TSyntaxNode; out ASourceText: string): Boolean;
var
  mCallee: TSyntaxNode;
  mResolved: Boolean;
begin
  ASourceText := '';
  Result := MemberOfSource(ANode, mCallee);
  if Result then
  begin
    Result := ResolvedAsSource(ANode, mCallee, mResolved);
    if not mResolved then
    begin
      Result := FallbackSource(mCallee);
    end;
  end;
  Result := Result and not NeverNil(ANode);
  if Result then
  begin
    ASourceText := FScope.Text(ANode);
  end;
end;

/// <summary>Harte Umwandlung TButton(X): Aufruf mit einem Argument und dem Namen eines Typs (T…, I…).</summary>
function TNilResultCheck.IsCastCall(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and
    (ANode[0].Kind = TSyntaxKind.Identifier) and (Length(ANode[0].Name) > 1) and
    CharInSet(ANode[0].Name[1], ['T', 'I']) and CharInSet(ANode[0].Name[2], ['A'..'Z']);
end;

/// <summary>Der äußerste Ausdruck, der ANode nur umhüllt: Klammern, harte Umwandlung TFoo(…) und as.</summary>
function TNilResultCheck.Unwrapped(ANode: TSyntaxNode): TSyntaxNode;
var
  mParent: TSyntaxNode;
begin
  Result := ANode;
  mParent := Result.Parent;
  while (mParent <> nil) and ((mParent.Kind = TSyntaxKind.ParenExpr) or (IsCastCall(mParent) and
    (mParent[1] = Result)) or ((mParent.Kind = TSyntaxKind.BinaryExpr) and SameText(mParent.Name, 'as') and
    (mParent[0] = Result))) do
  begin
    Result := mParent;
    mParent := Result.Parent;
  end;
end;

/// <summary>Zugriff X.Mitglied bzw. X^, dessen Empfänger der Ausdruck ANode ist (auch durch Klammern, TFoo(…) und
/// as hindurch); nil, wenn ANode anders benutzt wird oder der Zugriff nil verträgt (Free).</summary>
function TNilResultCheck.DerefOf(ANode: TSyntaxNode): TSyntaxNode;
var
  mCurrent, mParent: TSyntaxNode;
begin
  Result := nil;
  mCurrent := Unwrapped(ANode);
  mParent := mCurrent.Parent;
  if (mParent <> nil) and (mParent.ChildCount > 0) and (mParent[0] = mCurrent) and
    (((mParent.Kind = TSyntaxKind.MemberAccess) and not MatchText(mParent.Name, cFreeMethods)) or
    (mParent.Kind = TSyntaxKind.Dereference)) then
  begin
    Result := mParent;
  end;
end;

/// <summary>Schlüssel, unter dem eine Prüfung zur Quelle passt: Bei einem Aufruf, dessen Argumente nur Literale sind,
/// der Name mit den Argumenten ohne den Empfänger (geprüft wird oft an einer Umwandlung oder einem Alias desselben
/// Objekts: TJSONObject(V).GetValue('a') und R.GetValue('a')); sonst der ganze Ausdruck.</summary>
function TNilResultCheck.GuardKey(ANode: TSyntaxNode): string;
var
  mIndex: Integer;
begin
  Result := Normal(ANode);
  if (ANode.Kind <> TSyntaxKind.Call) or (ANode.ChildCount < 2) or (ANode[0].Kind <> TSyntaxKind.MemberAccess) then
  begin
    Exit;
  end;
  Result := LowerCase(ANode[0].Name) + '(';
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    if ANode[mIndex].Kind <> TSyntaxKind.Literal then
    begin
      Exit(Normal(ANode));
    end;
    Result := Result + Normal(ANode[mIndex]) + ',';
  end;
end;

/// <summary>Liefert die Quelle bei diesen Argumenten sicher ein Ergebnis? GetType(X.ClassType) und
/// GetType(X.ClassInfo) kennt jede Klasse; ebenso GetType(TClass): ein Klassenname (TStringList) oder eine Variable
/// vom Typ TClass bzw. einer Klassenreferenz (…Class). Nur die Fassung mit PTypeInfo kann bei nil nil liefern.</summary>
function TNilResultCheck.NeverNil(ANode: TSyntaxNode): Boolean;
var
  mArgument: TSyntaxNode;
  mType: string;
  mSymbol: TResolvedSymbol;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and SameText(ANode[0].Name, 'GetType');
  if not Result then
  begin
    Exit;
  end;
  mArgument := ANode[1];
  if mArgument.Kind = TSyntaxKind.MemberAccess then
  begin
    Result := MatchText(mArgument.Name, ['ClassType', 'ClassInfo']);
    Exit;
  end;
  Result := False;
  if mArgument.Kind <> TSyntaxKind.Identifier then
  begin
    Exit;
  end;
  mType := FDeclared.DeclaredType(mArgument.Name, mArgument.StartPos);
  if mType <> '' then
  begin
    // Variable oder Parameter: nur eine Klassenreferenz ist sicher, PTypeInfo nicht.
    Result := SameText(mType, 'TClass') or (EndsText('Class', mType) and not SameText(mType, 'PTypeInfo'));
    Exit;
  end;
  // Ohne Variable dieses Namens entscheidet der Resolver (#3870): still nur bei einem Klassentyp (TStringList) oder
  // einer Klassenreferenz (TFooClass = class of TFoo); Konstanten, Felder und Funktionen mit PTypeInfo melden.
  mSymbol := FScope.Resolver.ResolveChain(FContext.Tree, FScope.FileName, [mArgument.Name], mArgument.StartOffset);
  if mSymbol.Found then
  begin
    // Lokale Namen (Konstanten, Variablen der Routine) sind nie ein Klassentyp der Unit-Ebene.
    Result := (mSymbol.Kind = TResolvedKind.Symbol) and ((mSymbol.SymbolKind = TIndexSymbolKind.ClassType) or
      ((mSymbol.SymbolKind = TIndexSymbolKind.TypeAlias) and ContainsText(mSymbol.Signature, 'class of')));
    Exit;
  end;
  // Rückfall ohne Index-Eintrag (Bibliothek nicht im Suchpfad, Testläufe ohne RTL): Namensheuristik T+Großbuchstabe
  // als Typname. Bewusst beibehalten, sonst meldete jedes GetType(TKlasse) ohne Index.
  Result := (Length(mArgument.Name) > 1) and (mArgument.Name[1] = 'T') and
    CharInSet(mArgument.Name[2], ['A'..'Z']);
end;

/// <summary>Stand dieselbe Abfrage schon vorher in der Routine in einer Prüfung auf nil (Assigned(Q), Q &lt;&gt;
/// nil, Q = nil, Q is T)? Wer dieselbe Quelle zweimal ruft, hat sie geprüft.</summary>
function TNilResultCheck.GuardedBefore(ASource: TSyntaxNode): Boolean;
var
  mText: string;
begin
  mText := GuardKey(ASource);
  Result := TRoutineScans.AnyBefore(ASource, FContext.Tree.Root,
    function(ANode: TSyntaxNode): Boolean
    var
      mOperator: string;
    begin
      mOperator := ANode.Name;
      Result := ((ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and
        SameText(ANode[0].Name, 'Assigned') and (GuardKey(ANode[1]) = mText)) or
        ((ANode.Kind = TSyntaxKind.BinaryExpr) and (ANode.ChildCount = 2) and
        ((MatchText(mOperator, ['=', '<>']) and
        (((GuardKey(ANode[0]) = mText) and SameText(ANode[1].Name, 'nil')) or
        ((GuardKey(ANode[1]) = mText) and SameText(ANode[0].Name, 'nil')))) or
        (SameText(mOperator, 'is') and (GuardKey(ANode[0]) = mText))));
    end);
end;

/// <summary>Wird die Quelle (auch als TFoo(…) oder … as TFoo) einer lokalen Variablen zugewiesen: X := Q oder
/// var X := Q? AStatement ist die Zuweisung bzw. Deklaration.</summary>
function TNilResultCheck.AssignedTo(ASource: TSyntaxNode; out AStatement: TSyntaxNode;
  out AVariable: string): Boolean;
var
  mCurrent, mParent: TSyntaxNode;
  mSymbol: TResolvedSymbol;
begin
  Result := False;
  AStatement := nil;
  AVariable := '';
  mCurrent := Unwrapped(ASource);
  mParent := mCurrent.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  if (mParent.Kind = TSyntaxKind.InlineVar) and (mParent[mParent.ChildCount - 1] = mCurrent) then
  begin
    AStatement := mParent;
    AVariable := mParent.Name;
    Exit(AVariable <> '');
  end;
  if (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent.ChildCount = 2) and
    (mParent[1] = mCurrent) and (mParent[0].Kind = TSyntaxKind.Identifier) then
  begin
    // Nur eine lokale Variable: Felder und globale Variablen kann eine andere Routine prüfen.
    mSymbol := FScope.Resolver.ResolveChain(FContext.Tree, FScope.FileName, [mParent[0].Name], mParent[0].StartOffset);
    if mSymbol.Kind = TResolvedKind.Local then
    begin
      AStatement := mParent;
      AVariable := mParent[0].Name;
      Result := True;
    end;
  end;
end;

/// <summary>Erste Verwendung der Variablen AVariable nach der Zuweisung AStatement, wenn sie im selben Umfeld
/// (Eltern der Zuweisung) steht; nil sonst.</summary>
function TNilResultCheck.FirstUseAfter(AStatement: TSyntaxNode; const AVariable: string): TSyntaxNode;
var
  mRoot, mUse, mScope: TSyntaxNode;
begin
  Result := nil;
  mScope := AStatement.Parent;
  mRoot := TSyntaxNodes.Enclosing(AStatement, [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
  if (mScope = nil) or (mRoot = nil) then
  begin
    Exit;
  end;
  for mUse in TSyntaxNode.IdentifierUses(mRoot, AVariable) do
  begin
    if mUse.StartOffset >= AStatement.EndOffset then
    begin
      if mUse.EndOffset <= mScope.EndOffset then
      begin
        Result := mUse;
      end;
      Exit;
    end;
  end;
end;

/// <summary>Korrektur für X := J.GetValue('k').Value mit String-Ziel: TryGetValue&lt;string&gt;, bei fehlendem Namen
/// bleibt X leer. Das ändert das Verhalten (statt der Zugriffsverletzung ein leerer Text): nie sicher.</summary>
function TNilResultCheck.FixFor(ASource, ADeref: TSyntaxNode): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
  mTarget, mIndent, mBreak: string;
begin
  Result := nil;
  mStatement := ADeref.Parent;
  if not SameText(ADeref.Name, 'Value') or (ASource.Kind <> TSyntaxKind.Call) or (ASource.ChildCount <> 2) or
    not SameText(ASource.Name, 'GetValue') or (ASource[0].Kind <> TSyntaxKind.MemberAccess) or
    (ADeref[0] <> ASource) or (mStatement = nil) or (mStatement.Kind <> TSyntaxKind.AssignStatement) or
    (mStatement[1] <> ADeref) or
    (mStatement[0].Kind <> TSyntaxKind.Identifier) or (mStatement.Parent = nil) or
    not (mStatement.Parent.Kind in [TSyntaxKind.Block, TSyntaxKind.TryStatement]) then
  begin
    Exit;
  end;
  if not SameText(FDeclared.DeclaredType(mStatement[0].Name, mStatement[0].StartPos), 'string') then
  begin
    Exit;
  end;
  mTarget := mStatement[0].Name;
  mIndent := StringOfChar(' ', mStatement.StartPos.Character);
  mBreak := #10;
  if Pos(#13#10, FContext.Text) > 0 then
  begin
    mBreak := #13#10;
  end;
  Result := [TRuleFix.Create(cTexts[TNilResultText.TryGetValueFix].Text,
    [TTextEdit.Create(TTextRange.Create(mStatement.StartPos, mStatement.EndPos), 'if not ' +
    FScope.Text(ASource[0][0]) + '.TryGetValue<string>(' + FScope.Text(ASource[1]) + ', ' + mTarget + ') then' +
    mBreak + mIndent + '  ' + mTarget + ' := ''''')])];
end;

procedure TNilResultCheck.CheckDirect(ASource, ADeref: TSyntaxNode; const ASourceText: string);
var
  mHint: string;
begin
  if TRoutineScans.InCatchingTry(ASource) or GuardedBefore(ASource) then
  begin
    Exit;
  end;
  mHint := '';
  if MatchText(ASource.Name, ['GetValue', 'FindValue']) then
  begin
    mHint := cTexts[TNilResultText.UseTryGetValue].Text;
  end;
  FReport.Add(TTextRange.Create(ASource.StartPos, ASource.EndPos),
    cTexts[TNilResultText.Direct].Fmt([ASourceText, mHint]), TRuleConfidence.High, FixFor(ASource, ADeref));
end;

procedure TNilResultCheck.CheckVariable(ASource: TSyntaxNode; const ASourceText: string);
var
  mStatement, mUse: TSyntaxNode;
  mVariable: string;
begin
  if not AssignedTo(ASource, mStatement, mVariable) or TRoutineScans.InCatchingTry(ASource) or
    GuardedBefore(ASource) then
  begin
    Exit;
  end;
  mUse := FirstUseAfter(mStatement, mVariable);
  if (mUse = nil) or (mUse.Parent = nil) or ((mUse.Parent.Kind = TSyntaxKind.AssignStatement) and
    (mUse.Parent[0] = mUse)) or (DerefOf(mUse) = nil) or TRoutineScans.InCatchingTry(mUse) then
  begin
    Exit;
  end;
  FReport.Add(TTextRange.Create(mUse.StartPos, mUse.EndPos), cTexts[TNilResultText.ViaVariable].Fmt([mVariable,
    ASourceText, ASource.StartPos.Line + 1]), TRuleConfidence.High);
end;

procedure TNilResultCheck.CheckNode(ANode: TSyntaxNode);
var
  mText: string;
  mDeref: TSyntaxNode;
begin
  if not IsSource(ANode, mText) or ListedInForm(ANode) then
  begin
    Exit;
  end;
  mDeref := DerefOf(ANode);
  if mDeref <> nil then
  begin
    CheckDirect(ANode, mDeref, mText);
  end
  else
  begin
    CheckVariable(ANode, mText);
  end;
end;

procedure TNilResultCheck.Run;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.Call, TSyntaxKind.MemberAccess]) do
  begin
    CheckNode(mNode);
  end;
end;

{ TNilResultDereferencedRule }

function TNilResultDereferencedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cNilResultDereferencedRuleId, TRuleSeverity.Warning,
    cTexts[TNilResultText.Title].Text);
end;

procedure TNilResultDereferencedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TNilResultCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mCheck := TNilResultCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterFlowNilResultRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TNilResultDereferencedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Flow.NilResults', cTexts);

end.
