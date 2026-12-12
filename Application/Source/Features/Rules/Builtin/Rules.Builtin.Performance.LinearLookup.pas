unit Rules.Builtin.Performance.LinearLookup;

// linear-lookup-in-loop (#3319, Gruppe Performance, Hinweis): Contains oder IndexOf auf einer ungeordneten Liste,
// die in derselben Schleife wächst (Add, Insert, AddRange, AddObject am selben Empfänger): das Dedupe-Muster
// „if not L.Contains(X) then L.Add(X)“ durchsucht die Liste in jeder Runde linear und wird quadratisch.
//   Listen: TList<T>, TObjectList<T>, TList, TObjectList und TStringList; der Typ des Empfängers muss sicher
//   bekannt sein. Still bei TStringList, deren Sorted irgendwo in der Unit gesetzt wird (Suche dann binär), bei
//   for-Schleifen mit fester Grenze (Konstanten, Low/High eines Aufzählungstyps), bei Dictionary und HashSet und
//   wenn die Liste in der Schleife nicht wächst oder je Runde neu zugewiesen wird (jede Runde eine andere Liste) und
//   wenn die Größe der Liste selbst begrenzt ist (<Liste>.Count < Konstante in der Bedingung des umschließenden if
//   oder while, die Suche im Bedingungs- oder then-Teil; Konstanten der Unit oder der Klasse). Andere Zähler
//   (Schleifenindex < Konstante) begrenzen die Zahl der Adds nicht sicher und bleiben gemeldet. Keine automatische Korrektur: Groß-/Kleinschreibung und
//   Reihenfolge entscheidet der Mensch. Angemeldet mit den übrigen Performance-Regeln.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cLinearLookupInLoopRuleId = 'linear-lookup-in-loop';

type
  TLinearLookupInLoopRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterLinearLookupRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.TypedScope,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TLookupText = (Title, Explanation);

const
  cTexts: array[TLookupText] of TAtlasText = (
    (De: 'Lineare Suche in einer Liste, die in der Schleife wächst';
     En: 'Linear search in a list that grows in the loop'),
    (De: '%s sucht in jeder Runde linear durch %s, das in derselben Schleife wächst (quadratisch). Für Mengen ' +
      'THashSet<T> oder TDictionary, für Reihenfolge Liste und Menge zusammen.';
     En: '%s searches %s linearly in every round, and it grows in the same loop (quadratic). Use THashSet<T> or ' +
      'TDictionary for sets, a list and a set together when the order matters.'));

{$SCOPEDENUMS OFF}

const
  cSearchMethods: array[0..1] of string = ('Contains', 'IndexOf');
  cGrowMethods: array[0..3] of string = ('Add', 'Insert', 'AddRange', 'AddObject');
  cListTypes: array[0..5] of string = ('TList', 'TObjectList', 'TStringList', 'TList<', 'TObjectList<', 'TStrings');
  cUnitPrefixes: array[0..2] of string = ('System.Generics.Collections.', 'System.Classes.', 'System.');

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TLinearLookupCheck = class(TTypedExpressionRun)
  private
    function IsList(const ATypeName: string): Boolean;
    /// <summary>Hat die for-Schleife ALoop eine feste Grenze (Konstanten, Low/High eines Aufzählungstyps)?</summary>
    function FixedBounds(ALoop: TSyntaxNode): Boolean;
    function FixedBound(ANode: TSyntaxNode): Boolean;
    /// <summary>Ruft die Schleife ALoop irgendwo ein Wachstums-Add an der Liste AReceiver?</summary>
    function GrowsIn(ALoop: TSyntaxNode; const AReceiver: string): Boolean;
    /// <summary>Begrenzt eine Bedingung zwischen ACall und ALoop die Größe der Liste AReceiver gegen eine Konstante
    /// (AReceiver.Count < cMax)?</summary>
    function BoundedByConstant(ACall, ALoop: TSyntaxNode; const AReceiver: string): Boolean;
    function HasConstantBound(ACondition: TSyntaxNode; const AReceiver: string): Boolean;
    /// <summary>Ist ANode eine Konstante (Wert auswertbar oder benannte Konstante der Unit oder Klasse)?</summary>
    function IsConstant(ANode: TSyntaxNode): Boolean;
    /// <summary>Schleife um ANode in derselben Routine, in der die Liste AReceiver wächst; nil ohne.</summary>
    function GrowingLoop(ANode: TSyntaxNode; const AReceiver: string): TSyntaxNode;
  protected
    procedure CheckCall(ACall: TSyntaxNode); override;
  end;

function IsLoop(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.RepeatStatement];
end;

/// <summary>Aufruf Empfänger.Name(...) mit einem Namen aus ANames; der Empfänger kommt in AReceiver.</summary>
function IsMethodCall(ANode: TSyntaxNode; const ANames: array of string; out AReceiver: TSyntaxNode): Boolean;
begin
  AReceiver := nil;
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount >= 2) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) and (ANode[0].ChildCount = 1) and MatchText(ANode[0].Name, ANames);
  if Result then
  begin
    AReceiver := ANode[0][0];
  end;
end;

{ TLinearLookupCheck }

function TLinearLookupCheck.IsList(const ATypeName: string): Boolean;
var
  mName, mPrefix: string;
begin
  mName := StringReplace(ATypeName, ' ', '', [rfReplaceAll]);
  for mPrefix in cUnitPrefixes do
  begin
    if StartsText(mPrefix, mName) then
    begin
      mName := Copy(mName, Length(mPrefix) + 1, MaxInt);
    end;
  end;
  Result := MatchText(mName, ['TList', 'TObjectList', 'TStringList']) or StartsText('TList<', mName) or
    StartsText('TObjectList<', mName);
end;

function TLinearLookupCheck.FixedBound(ANode: TSyntaxNode): Boolean;
var
  mValue: Int64;
  mSymbol: TResolvedSymbol;
begin
  Result := FScope.Values.EvaluateNode(ANode, mValue);
  // Low(TArt) und High(TArt): Das Argument ist ein Typname, bei einer Variablen kennt die Namensauflösung ihren Typ.
  if not Result and (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and
    MatchText(ANode[0].Name, ['Low', 'High']) then
  begin
    mSymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ANode[1].StartPos);
    Result := (mSymbol.Found and (mSymbol.SymbolKind in [TIndexSymbolKind.EnumType, TIndexSymbolKind.TypeAlias])) or
      (not mSymbol.Found and (TypeNameOf(ANode[1]) = ''));
  end;
end;

function TLinearLookupCheck.FixedBounds(ALoop: TSyntaxNode): Boolean;
begin
  Result := (ALoop.Kind = TSyntaxKind.ForStatement) and (ALoop.ChildCount >= 3) and
    FixedBound(ALoop[ALoop.ChildCount - 3]) and FixedBound(ALoop[ALoop.ChildCount - 2]);
end;

function TLinearLookupCheck.GrowsIn(ALoop: TSyntaxNode; const AReceiver: string): Boolean;
var
  mFound, mAssigned: Boolean;
  mReceiverText: string;
begin
  mFound := False;
  mAssigned := False;
  mReceiverText := AReceiver;
  ALoop.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mReceiver: TSyntaxNode;
    begin
      Result := True;
      if IsMethodCall(ANode, cGrowMethods, mReceiver) and SameText(FScope.Text(mReceiver), mReceiverText) then
      begin
        mFound := True;
      end;
      // Wird die Liste in der Schleife neu zugewiesen, durchsucht jede Runde eine andere Liste.
      if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount > 0) and
        SameText(FScope.Text(ANode[0]), mReceiverText) then
      begin
        mAssigned := True;
      end;
    end);
  Result := mFound and not mAssigned;
end;

function TLinearLookupCheck.IsConstant(ANode: TSyntaxNode): Boolean;
var
  mValue: Int64;
  mSymbol: TResolvedSymbol;
begin
  Result := FScope.Values.EvaluateNode(ANode, mValue);
  if not Result and (ANode.Kind = TSyntaxKind.Identifier) then
  begin
    // Klassenkonstanten kennt die Auswertung nicht immer: die Namensauflösung sagt, dass es eine Konstante ist.
    mSymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ANode.StartPos);
    Result := mSymbol.Found and (mSymbol.SymbolKind = TIndexSymbolKind.Constant);
  end;
end;

// Nur die Bedingung selbst oder ein Glied einer and-Kette zählt: In "(L.Count < cMax) or AForce" begrenzt die
// Konstante nichts, weil AForce allein genügt.
function TLinearLookupCheck.HasConstantBound(ACondition: TSyntaxNode; const AReceiver: string): Boolean;
var
  mNode: TSyntaxNode;
  mCount: string;
begin
  Result := False;
  mNode := ACondition;
  while (mNode <> nil) and (mNode.Kind = TSyntaxKind.ParenExpr) and (mNode.ChildCount = 1) do
  begin
    mNode := mNode[0];
  end;
  if (mNode = nil) or (mNode.Kind <> TSyntaxKind.BinaryExpr) or (mNode.ChildCount <> 2) then
  begin
    Exit;
  end;
  mCount := AReceiver + '.Count';
  if SameText(mNode.Name, 'and') then
  begin
    Result := HasConstantBound(mNode[0], AReceiver) or HasConstantBound(mNode[1], AReceiver);
  end
  // Liste.Count < Konstante, Liste.Count <= Konstante, Konstante > Liste.Count, Konstante >= Liste.Count.
  else if MatchText(mNode.Name, ['<', '<=']) then
  begin
    Result := SameText(FScope.Text(mNode[0]), mCount) and IsConstant(mNode[1]);
  end
  else if MatchText(mNode.Name, ['>', '>=']) then
  begin
    Result := SameText(FScope.Text(mNode[1]), mCount) and IsConstant(mNode[0]);
  end;
end;

function TLinearLookupCheck.BoundedByConstant(ACall, ALoop: TSyntaxNode; const AReceiver: string): Boolean;
var
  mNode, mChild: TSyntaxNode;
begin
  Result := False;
  mChild := ACall;
  mNode := ACall.Parent;
  while (mNode <> nil) and not Result do
  begin
    // Bedingung und then-Teil zählen, der else-Teil nicht.
    if (mNode.Kind in [TSyntaxKind.IfStatement, TSyntaxKind.WhileStatement]) and (mNode.ChildCount > 0) and
      not ((mNode.Kind = TSyntaxKind.IfStatement) and (mNode.ChildCount > 2) and (mNode[2] = mChild)) then
    begin
      Result := HasConstantBound(mNode[0], AReceiver);
    end;
    if mNode = ALoop then
    begin
      Break;
    end;
    mChild := mNode;
    mNode := mNode.Parent;
  end;
end;

function TLinearLookupCheck.GrowingLoop(ANode: TSyntaxNode; const AReceiver: string): TSyntaxNode;
begin
  Result := nil;
  ANode := ANode.Parent;
  while (ANode <> nil) and (Result = nil) do
  begin
    if ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod] then
    begin
      Exit;
    end;
    if IsLoop(ANode) and not FixedBounds(ANode) and GrowsIn(ANode, AReceiver) then
    begin
      Result := ANode;
    end;
    ANode := ANode.Parent;
  end;
end;

procedure TLinearLookupCheck.CheckCall(ACall: TSyntaxNode);
var
  mReceiver, mLoop: TSyntaxNode;
  mText, mType: string;
begin
  if not IsMethodCall(ACall, cSearchMethods, mReceiver) or (ACall.ChildCount <> 2) then
  begin
    Exit;
  end;
  mType := TypeNameOf(mReceiver);
  mText := FScope.Text(mReceiver);
  // Eine sortierte TStringList sucht binär; ob Sorted irgendwo gesetzt wird, zählt unabhängig vom Ort.
  if not IsList(mType) or ContainsText(FContext.Text, mText + '.Sorted') then
  begin
    Exit;
  end;
  mLoop := GrowingLoop(ACall, mText);
  // Eine durch eine Konstante begrenzte Größe (mSeen.Count < cMax) wächst nicht beliebig.
  if (mLoop = nil) or BoundedByConstant(ACall, mLoop, mText) then
  begin
    Exit;
  end;
  FReport.Add(TTextRange.Create(ACall.StartPos, ACall.EndPos),
    cTexts[TLookupText.Explanation].Fmt([FScope.Text(ACall[0]), mText]), TRuleConfidence.Medium, []);
end;

{ TLinearLookupInLoopRule }

function TLinearLookupInLoopRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cLinearLookupInLoopRuleId, TRuleSeverity.Hint, cTexts[TLookupText.Title].Text);
end;

procedure TLinearLookupInLoopRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TLinearLookupCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Contains') and
    not ContainsText(AContext.Text, 'IndexOf') then
  begin
    Exit;
  end;
  mCheck := TLinearLookupCheck.Create(AContext, AReport);
  try
    mCheck.RunCalls;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterLinearLookupRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TLinearLookupInLoopRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Performance.LinearLookup', cTexts);

end.
