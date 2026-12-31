/// <summary>Gemeinsame Teile der Regeln für Datenmengen und Transaktionen.</summary>
/// <remarks>
/// Texte der Regeln unter Statements.Datasets, die diese Unit anmeldet, und die Frage, ob ein Empfänger eine
/// Datenmenge sein kann.
/// </remarks>
unit Rules.Internals.Builtin.Statements.Datasets.Shared;

interface

uses
  Rules.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TStatementsDatasetsText = (NextTitle, InsertNext, NextMissing, NextNotAlways, PostTitle, AddPost, PostMissing,
    RollbackTitle, CreateTry, Rollback);

const
  cTexts: array[TStatementsDatasetsText] of TAtlasText = (
    (De: 'Datenmengen-Schleife ohne Next'; En: 'Dataset loop without Next'),
    (De: '%s.Next; am Ende des Rumpfs einfügen'; En: 'Insert %s.Next; at the end of the body'),
    (De: 'Im Rumpf fehlt %s.Next; die Schleife läuft endlos.'; En: 'The body lacks %s.Next; the loop runs endlessly.'),
    (De: 'Nicht jeder Weg durch den Rumpf ruft %s.Next auf; dort läuft die Schleife endlos.';
     En: 'Not every path through the body calls %s.Next; there the loop runs endlessly.'),
    (De: 'Edit oder Append ohne Post'; En: 'Edit or Append without Post'),
    (De: '%s.Post mit try … except Cancel ergänzen'; En: 'Add %s.Post with try … except Cancel'),
    (De: 'Nach %s fehlt Post oder Cancel; die Änderung bleibt offen.';
     En: 'After %s, Post or Cancel is missing; the change stays open.'),
    (De: 'Transaktion ohne Rollback'; En: 'Transaction without rollback'),
    (De: 'try … except %s.%s; raise; end erzeugen'; En: 'Create try … except %s.%s; raise; end'),
    (De: 'Kein Rollback bei einer Exception; die Transaktion bleibt offen und hält Sperren.';
     En: 'No rollback on an exception; the transaction stays open and holds locks.'));

{$SCOPEDENUMS OFF}

/// <summary>Methode bzw. Routine einer Aufrufanweisung (Break, Q.Next, Q.Insert(…)); AReceiver ist der Text vor
/// dem Punkt, AArguments die Zahl der Argumente. '' bei anderen Anweisungen.</summary>
function StatementCall(const AText: string; ANode: TSyntaxNode; out AReceiver: string;
  out AArguments: Integer): string;

type
  /// <summary>Kann ein Empfänger eine Datenmenge sein (#1326)? Fragt den Resolver des Laufs, den sie beim ersten
  /// Bedarf öffnet und an den Baum heftet.</summary>
  TDataSetReceivers = class
  private
    FContext: TRuleContext;
    FFileName: string;
    FCache: IRuleDerivedCache;
    FResolver: TNameResolver;
    function ConstraintType(ARoutine: TSyntaxNode; const ATypeName: string; out AType: TResolvedSymbol): Boolean;
  public
    /// <summary>Empfänger in der Datei aus AContext; den Resolver legt der erste Zugriff an.</summary>
    constructor Create(const AContext: TRuleContext);
    destructor Destroy; override;
    /// <summary>Nein, wenn der Typ von AReceiver bekannt ist und die Vorfahrenkette ohne TDataSet vollständig endet
    /// oder er keine Klasse ist; bei unbekanntem Typ oder abgebrochener Kette ja.</summary>
    function MayBeDataSet(AReceiver: TSyntaxNode): Boolean;
    /// <summary>Wie MayBeDataSet; ein Typparameter der Klasse von ARoutine hat den Typ seiner Klassen-Einschränkung
    /// (TMVCRepository&lt;T: TMVCActiveRecord&gt;).</summary>
    function MayBeDataSetIn(AReceiver, ARoutine: TSyntaxNode): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Rules.Internals.Builtin.Generics.Shared,
  Rules.Internals.Builtin.Generics.GenericConstraintViolated,
  Rules.Internals.Trees,
  Rules.Internals.Derived;

/// <summary>Methode bzw. Routine einer Aufrufanweisung (Break, Q.Next, Q.Insert(…)); AReceiver ist der Text vor
/// dem Punkt, AArguments die Zahl der Argumente. '' bei anderen Anweisungen.</summary>
function StatementCall(const AText: string; ANode: TSyntaxNode; out AReceiver: string;
  out AArguments: Integer): string;
var
  mTarget: TSyntaxNode;
begin
  Result := '';
  AReceiver := '';
  AArguments := 0;
  if (ANode.Kind <> TSyntaxKind.CallStatement) or (ANode.ChildCount = 0) then
  begin
    Exit;
  end;
  mTarget := ANode[0];
  if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount > 0) then
  begin
    AArguments := mTarget.ChildCount - 1;
    mTarget := mTarget[0];
  end;
  if mTarget.Kind = TSyntaxKind.MemberAccess then
  begin
    if mTarget.ChildCount > 0 then
    begin
      AReceiver := Copy(AText, mTarget[0].StartOffset + 1, mTarget[0].EndOffset - mTarget[0].StartOffset);
    end;
    Result := mTarget.Name;
  end
  else if mTarget.Kind = TSyntaxKind.Identifier then
  begin
    Result := mTarget.Name;
  end;
end;

constructor TDataSetReceivers.Create(const AContext: TRuleContext);
begin
  inherited Create;
  FContext := AContext;
  FFileName := AContext.ResolverFileName;
end;

destructor TDataSetReceivers.Destroy;
begin
  if FResolver <> nil then
  begin
    FResolver.UnpinTree;
  end;
  inherited;
end;

/// <summary>Typ, den der Typparameter ATypeName der Klasse von ARoutine mindestens hat: bei
/// TAblage&lt;T: TSatz&gt; ist ein T ein TSatz. False ohne genau eine Typ-Einschränkung.</summary>
function TDataSetReceivers.ConstraintType(ARoutine: TSyntaxNode; const ATypeName: string;
  out AType: TResolvedSymbol): Boolean;
var
  mOwner: string;
  mUnit: TUnitIndex;
  mHeader, mParams: TSyntaxNode;
  mGeneric: TResolvedSymbol;
  mParam: TGenericParam;
  mConstraints: TArray<string>;
begin
  Result := False;
  if ARoutine = nil then
  begin
    Exit;
  end;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  mParams := nil;
  if mHeader <> nil then
  begin
    mParams := mHeader.FindChild(TSyntaxKind.GenericParams);
  end;
  // Der Name trägt keine Typparameter (TAblage.Neu); die erste Gruppe gehört zur Klasse. Gehört sie zur Methode,
  // passt die Zahl der Typparameter nicht und der Typ bleibt unbekannt.
  if (ATypeName = '') or (mParams = nil) or (LastDelimiter('.', ARoutine.Name) = 0) then
  begin
    Exit;
  end;
  mOwner := Copy(ARoutine.Name, 1, LastDelimiter('.', ARoutine.Name) - 1) +
    Copy(FContext.Text, mParams.StartOffset + 1, mParams.EndOffset - mParams.StartOffset);
  mUnit := FResolver.ExtractedUnit(FContext.Tree, FFileName);
  if not FResolver.ResolveTypeTextFrom(mUnit, mOwner, mGeneric) then
  begin
    Exit;
  end;
  for mParam in TGenericConstraintViolatedRule.ParseParams(mGeneric.Signature) do
  begin
    if SameText(mParam.Name, ATypeName) then
    begin
      mConstraints := mParam.TypeConstraints;
      Exit((Length(mConstraints) = 1) and FResolver.ResolveTypeTextFrom(mUnit, mConstraints[0], AType));
    end;
  end;
end;

function TDataSetReceivers.MayBeDataSet(AReceiver: TSyntaxNode): Boolean;
begin
  Result := MayBeDataSetIn(AReceiver, nil);
end;

function TDataSetReceivers.MayBeDataSetIn(AReceiver, ARoutine: TSyntaxNode): Boolean;
var
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound, mComplete: Boolean;
  mNames: TArray<string>;
begin
  Result := True;
  if FResolver = nil then
  begin
    // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
    FCache := TRuleDerived.Open(FContext);
    FResolver := TRuleDerived.Resolver(FCache, FContext);
    FResolver.PinTree(FContext.Tree, FFileName);
  end;
  if not FResolver.NodeType(FContext.Tree, FFileName, AReceiver, mSymbol, mTypeInfo, mTypeFound) then
  begin
    Exit;
  end;
  if not mTypeFound and not ConstraintType(ARoutine, mSymbol.TypeName, mTypeInfo) then
  begin
    Exit;
  end;
  if mTypeInfo.Builtin or (mTypeInfo.SymbolKind in [TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType,
    TIndexSymbolKind.EnumType]) then
  begin
    Exit(False);
  end;
  if mTypeInfo.SymbolKind <> TIndexSymbolKind.ClassType then
  begin
    Exit;
  end;
  mNames := FResolver.Queries.AncestorNames(mTypeInfo, mComplete);
  // Eine Kette, die bei TObject abbricht (System fehlt im Index), endet an der Wurzel ohne TDataSet.
  Result := (IndexText('TDataSet', mNames) >= 0) or
    (not mComplete and not SameText(mNames[High(mNames)], 'TObject'));
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Statements.Datasets.Shared', cTexts);

end.
