/// <summary>Regel linear-lookup-in-loop: lineare Suche in einer Liste, die in der Schleife wächst.</summary>
/// <remarks>
/// linear-lookup-in-loop (#3319, Gruppe Performance, Hinweis): Contains oder IndexOf auf einer ungeordneten Liste,
/// die in derselben Schleife wächst (Add, Insert, AddRange, AddObject am selben Empfänger): das Dedupe-Muster
/// „if not L.Contains(X) then L.Add(X)“ durchsucht die Liste in jeder Runde linear und wird quadratisch.
///   Listen: TList&lt;T>, TObjectList&lt;T>, TList, TObjectList und TStringList; der Typ des Empfängers muss sicher
///   bekannt sein. Still bei TStringList, deren Sorted irgendwo in der Unit gesetzt wird (Suche dann binär), bei
///   for-Schleifen mit fester Grenze (Konstanten, Low/High eines Aufzählungstyps), bei Dictionary und HashSet und
///   wenn die Liste in der Schleife nicht wächst oder je Runde neu zugewiesen wird (Zuweisung auf oberster Ebene des
///   Rumpfs vor der Suche; in einem Zweig zählt sie nicht, #3869) und wenn die Größe der Liste selbst begrenzt ist
///   (&lt;Liste>.Count &lt; Konstante in der Bedingung des umschließenden if oder while, die Suche im Bedingungs- oder
///   then-Teil; Konstanten der Unit oder der Klasse). Die Laufvariable der wachsenden for-Schleife begrenzt ebenso,
///   wenn die Schleife höchstens ein Add je Runde macht und die Grenze eine benannte Konstante oder ein Literal mit
///   einem Wert bis 1000 ist (#3869; Konstanten ohne auswertbaren Wert zählen immer); andere Zähler bleiben gemeldet. Keine automatische Korrektur: Groß-/Kleinschreibung und
///   Reihenfolge entscheidet der Mensch. Angemeldet mit den übrigen Performance-Regeln.
/// </remarks>
unit Rules.Internals.Builtin.Performance.LinearLookup;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cLinearLookupInLoopRuleId = 'linear-lookup-in-loop';

type
  TLinearLookupInLoopRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterLinearLookupRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Localization.Texts,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees;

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
  cUnitPrefixes: array[0..2] of string = ('System.Generics.Collections.', 'System.Classes.', 'System.');
  /// <summary>Größtes Literal, das als Grenze der Laufvariablen zählt (#3869).</summary>
  cSmallIndexBound = 1000;

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TLinearLookupCheck = class(TTypedExpressionRun)
  private
    function IsList(const ATypeName: string): Boolean;
    /// <summary>Hat die for-Schleife ALoop eine feste Grenze (Konstanten, Low/High eines Aufzählungstyps)?</summary>
    function FixedBounds(ALoop: TSyntaxNode): Boolean;
    function FixedBound(ANode: TSyntaxNode): Boolean;
    /// <summary>Zahl der Wachstums-Adds an der Liste AReceiver in ALoop; eins in einer inneren Schleife zählt
    /// 2.</summary>
    function GrowCount(ALoop: TSyntaxNode; const AReceiver: string): Integer;
    /// <summary>Wächst die Liste AReceiver in ALoop, ohne vor der Suche ACall je Runde neu zugewiesen zu
    /// werden?</summary>
    function GrowsIn(ALoop, ACall: TSyntaxNode; const AReceiver: string): Boolean;
    /// <summary>Begrenzt eine Bedingung zwischen ACall und ALoop die Größe der Liste AReceiver gegen eine Konstante
    /// (AReceiver.Count &lt; cMax, Laufvariable &lt; cTopCount)?</summary>
    function BoundedByConstant(ACall, ALoop: TSyntaxNode; const AReceiver: string): Boolean;
    function HasConstantBound(ACondition: TSyntaxNode; const AReceiver, ALoopVar: string): Boolean;
    /// <summary>Ist ANode eine Konstante (Wert auswertbar oder benannte Konstante der Unit oder Klasse)?</summary>
    function IsConstant(ANode: TSyntaxNode): Boolean;
    /// <summary>Ist ANode eine benannte Konstante oder ein Wert bis cSmallIndexBound?</summary>
    function IsSmallConstant(ANode: TSyntaxNode): Boolean;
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

/// <summary>Liegt zwischen ANode und ALoop eine weitere Schleife?</summary>
function InNestedLoop(ANode, ALoop: TSyntaxNode): Boolean;
begin
  Result := False;
  ANode := ANode.Parent;
  while (ANode <> nil) and (ANode <> ALoop) and not Result do
  begin
    Result := IsLoop(ANode);
    ANode := ANode.Parent;
  end;
end;

function TLinearLookupCheck.GrowCount(ALoop: TSyntaxNode; const AReceiver: string): Integer;
var
  mCount: Integer;
  mReceiverText: string;
begin
  mCount := 0;
  mReceiverText := AReceiver;
  ALoop.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mReceiver: TSyntaxNode;
    begin
      Result := True;
      if IsMethodCall(ANode, cGrowMethods, mReceiver) and SameText(FScope.Text(mReceiver), mReceiverText) then
      begin
        // Ein Add in einer inneren Schleife kann je Runde beliebig oft laufen: zählt wie mehrere.
        if InNestedLoop(ANode, ALoop) then
        begin
          Inc(mCount, 2);
        end
        else
        begin
          Inc(mCount);
        end;
      end;
    end);
  Result := mCount;
end;

function TLinearLookupCheck.GrowsIn(ALoop, ACall: TSyntaxNode; const AReceiver: string): Boolean;
var
  mBody, mStatement: TSyntaxNode;
  mIndex: Integer;
begin
  Result := GrowCount(ALoop, AReceiver) > 0;
  if not Result or (ALoop.ChildCount = 0) then
  begin
    Exit;
  end;
  // Wird die Liste je Runde neu zugewiesen, durchsucht jede Runde eine andere Liste. Das gilt nur für eine
  // Zuweisung auf oberster Ebene des Schleifenrumpfs vor der Suche (#3869); eine Zuweisung in einem Zweig läuft
  // nicht in jeder Runde, in den übrigen bleibt die Suche quadratisch.
  if ALoop.Kind = TSyntaxKind.RepeatStatement then
  begin
    mBody := ALoop;
  end
  else
  begin
    mBody := ALoop[ALoop.ChildCount - 1];
  end;
  // Ohne begin/end ist der Rumpf eine einzelne Anweisung: je Runde nur, wenn sie selbst die Zuweisung ist; die
  // Kinder eines if oder while sind Zweige.
  if (mBody.Kind <> TSyntaxKind.Block) and (mBody <> ALoop) then
  begin
    Result := not ((mBody.Kind = TSyntaxKind.AssignStatement) and (mBody.ChildCount > 0) and
      SameText(FScope.Text(mBody[0]), AReceiver));
    Exit;
  end;
  for mIndex := 0 to mBody.ChildCount - 1 do
  begin
    mStatement := mBody[mIndex];
    if (mStatement.Kind = TSyntaxKind.AssignStatement) and (mStatement.ChildCount > 0) and
      (mStatement.StartOffset < ACall.StartOffset) and SameText(FScope.Text(mStatement[0]), AReceiver) then
    begin
      Result := False;
      Exit;
    end;
  end;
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

// Grenze für den Schleifenindex (#3869): Eine Konstante, die mindestens so groß ist wie die Zahl der Runden,
// begrenzt nichts (mZahl < 1000000). Die Zahl der Runden ist unbekannt; als Begrenzung zählen daher nur benannte
// Konstanten (cTopCount, ausdrücklich als Obergrenze gedacht) und Literale mit einem Wert bis cSmallIndexBound;
// Konstanten ohne auswertbaren Wert zählen immer.
function TLinearLookupCheck.IsSmallConstant(ANode: TSyntaxNode): Boolean;
var
  mValue: Int64;
  mPos: TTextPosition;
  mSymbol: TResolvedSymbol;
begin
  // Mit bekanntem Wert gilt die Schranke auch für benannte Konstanten (cRiesig = 1000000 begrenzt nichts).
  if FScope.Values.EvaluateNode(ANode, mValue) then
  begin
    Result := mValue <= cSmallIndexBound;
    Exit;
  end;
  // Ohne Wert (Klassenkonstante ohne Auswertung): großzügig, wenn die Namensauflösung eine Konstante findet; bei
  // TFoo.cMax am letzten Zeichen des Mitgliedsnamens.
  Result := False;
  if ANode.Kind = TSyntaxKind.Identifier then
  begin
    Result := IsConstant(ANode);
  end
  else if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.EndPos.Character > 0) then
  begin
    mPos := ANode.EndPos;
    Dec(mPos.Character);
    mSymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, mPos);
    Result := mSymbol.Found and (mSymbol.SymbolKind = TIndexSymbolKind.Constant);
  end;
end;

// Nur die Bedingung selbst oder ein Glied einer and-Kette zählt: In "(L.Count < cMax) or AForce" begrenzt die
// Konstante nichts, weil AForce allein genügt. ALoopVar ist die Laufvariable der wachsenden for-Schleife, wenn die
// Schleife höchstens ein Add je Runde macht, sonst leer: dann begrenzt auch "ALoopVar < Konstante" die Adds.
function TLinearLookupCheck.HasConstantBound(ACondition: TSyntaxNode; const AReceiver, ALoopVar: string): Boolean;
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
    Result := HasConstantBound(mNode[0], AReceiver, ALoopVar) or HasConstantBound(mNode[1], AReceiver, ALoopVar);
  end
  // Liste.Count < Konstante, Liste.Count <= Konstante, Konstante > Liste.Count, Konstante >= Liste.Count; ebenso
  // mit der Laufvariablen und einer kleinen Konstanten.
  else if MatchText(mNode.Name, ['<', '<=']) then
  begin
    Result := (SameText(FScope.Text(mNode[0]), mCount) and IsConstant(mNode[1])) or
      ((ALoopVar <> '') and SameText(FScope.Text(mNode[0]), ALoopVar) and IsSmallConstant(mNode[1]));
  end
  else if MatchText(mNode.Name, ['>', '>=']) then
  begin
    Result := (SameText(FScope.Text(mNode[1]), mCount) and IsConstant(mNode[0])) or
      ((ALoopVar <> '') and SameText(FScope.Text(mNode[1]), ALoopVar) and IsSmallConstant(mNode[0]));
  end;
end;

function TLinearLookupCheck.BoundedByConstant(ACall, ALoop: TSyntaxNode; const AReceiver: string): Boolean;
var
  mNode, mChild: TSyntaxNode;
  mLoopVar: string;
begin
  Result := False;
  // Die Laufvariable einer for-Schleife zählt jede Runde eins weiter; mit höchstens einem Add je Runde begrenzt
  // "Laufvariable < Konstante" die Größe der Liste.
  mLoopVar := '';
  if (ALoop.Kind = TSyntaxKind.ForStatement) and (GrowCount(ALoop, AReceiver) <= 1) then
  begin
    mLoopVar := ALoop.Name;
  end;
  mChild := ACall;
  mNode := ACall.Parent;
  while (mNode <> nil) and not Result do
  begin
    // Bedingung und then-Teil zählen, der else-Teil nicht.
    if (mNode.Kind in [TSyntaxKind.IfStatement, TSyntaxKind.WhileStatement]) and (mNode.ChildCount > 0) and
      not ((mNode.Kind = TSyntaxKind.IfStatement) and (mNode.ChildCount > 2) and (mNode[2] = mChild)) then
    begin
      Result := HasConstantBound(mNode[0], AReceiver, mLoopVar);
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
var
  mCall: TSyntaxNode;
begin
  Result := nil;
  mCall := ANode;
  ANode := ANode.Parent;
  while (ANode <> nil) and (Result = nil) do
  begin
    if ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod] then
    begin
      Exit;
    end;
    if IsLoop(ANode) and not FixedBounds(ANode) and GrowsIn(ANode, mCall, AReceiver) then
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
  TAtlasTextTables.Add('Rules.Internals.Builtin.Performance.LinearLookup', cTexts);

end.
