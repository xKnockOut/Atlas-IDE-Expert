/// <summary>Regel fieldbyname-not-selected: Feldname steht nicht in der SELECT-Liste der Datenmenge.</summary>
/// <remarks>
/// Regel fieldbyname-not-selected (#3399): FieldByName('X'), Fields.FieldByName('X') und FieldValues['X'] auf einer
/// Datenmenge, deren SQL der Code sicher kennt und deren SELECT-Liste X nicht liefert, lösen EDatabaseError
/// "Field 'X' not found" aus. Das SQL kommt aus dem Code der Routine (TSqlTracking: SQL.Text := …, SQL.Clear und
/// SQL.Add, Open('…') mit Literalen, Konstanten und +) oder, wenn der Code es nirgends ändert, aus der Formulardatei
/// (SQL.Strings, CommandText). Persistente Felder der Formulardatei, auch berechnete und Lookup-Felder, zählen als
/// vorhanden. Still bei *, Ausdrücken ohne Namen, Makros, mehreren Anweisungen, SQL, das sich ändern kann, und
/// FindField (liefert nil).
/// </remarks>
unit Rules.Internals.Builtin.Database.FieldNames;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cFieldByNameNotSelectedRuleId = 'fieldbyname-not-selected';

type
  TFieldByNameNotSelectedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Registriert fieldbyname-not-selected.</summary>
procedure RegisterFieldNameRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Dfm.DataFieldNames,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Database.SqlTracking;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TFieldNamesText = (Title, Message);

const
  cTexts: array[TFieldNamesText] of TAtlasText = (
    (De: 'Feldname steht nicht in der SELECT-Liste der Datenmenge';
     En: 'Field name is not in the SELECT list of the dataset'),
    (De: '''%s'' steht nicht in der Spaltenliste von %s (%s). Löst EDatabaseError "Field not found" aus.';
     En: '''%s'' is not in the column list of %s (%s). Raises EDatabaseError "Field not found".'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Endungen der Typnamen, die eine Datenmenge meinen (TFDQuery, TADOQuery, TSQLQuery, TFDTable …).</summary>
  cDataSetSuffixes: array[0..4] of string = ('DataSet', 'Query', 'Table', 'StoredProc', 'Cds');
  /// <summary>So viele Spalten zählt die Meldung auf.</summary>
  cShownColumns = 8;

type
  /// <summary>FieldByName('X') bzw. FieldValues['X'].</summary>
  TFieldAccess = record
    Receiver: TSyntaxNode;
    Literal: TSyntaxNode;
    Name: string;
  end;

  /// <summary>Was die Formulardatei über eine Datenmenge sagt: SQL und die Namen (persistente Felder, Spalten).
  /// </summary>
  TFormData = record
    Found: Boolean;
    Sql: string;
    Names: TArray<string>;
  end;

  /// <summary>Eine Prüfung einer Datei.</summary>
  TFieldNameCheck = class(TTypedExpressionRun)
  private
    FTracking: TSqlTracking;
    FDeclared: TDeclaredTypes;
    FForms: TDictionary<string, TFormData>;
    function AccessOf(ANode: TSyntaxNode; out AAccess: TFieldAccess): Boolean;
    function IsDataSet(AReceiver: TSyntaxNode): Boolean;
    function IsLocal(AReceiver: TSyntaxNode): Boolean;
    function FormDataOf(AReceiver: TSyntaxNode; const AKey: string): TFormData;
    function ColumnsFor(const AAccess: TFieldAccess; ANode: TSyntaxNode; const AKey: string;
      out AColumns: TArray<string>): Boolean;
    procedure CheckNode(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TFieldNameCheck }

constructor TFieldNameCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FTracking := TSqlTracking.Create(FScope, AContext.Tree);
  FDeclared := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
  FForms := TDictionary<string, TFormData>.Create;
end;

destructor TFieldNameCheck.Destroy;
begin
  FForms.Free;
  FDeclared.Free;
  FTracking.Free;
  inherited Destroy;
end;

/// <summary>Ist ANode FieldByName('X') bzw. Fields.FieldByName('X') mit einem Literal oder FieldValues['X']?
/// </summary>
function TFieldNameCheck.AccessOf(ANode: TSyntaxNode; out AAccess: TFieldAccess): Boolean;
var
  mCallee: TSyntaxNode;
begin
  AAccess := Default(TFieldAccess);
  Result := (ANode.ChildCount = 2) and (ANode[0].Kind = TSyntaxKind.MemberAccess) and (ANode[0].ChildCount = 1) and
    (ANode[1].Kind = TSyntaxKind.Literal) and (Copy(ANode[1].Name, 1, 1) = '''');
  if not Result then
  begin
    Exit;
  end;
  mCallee := ANode[0];
  Result := ((ANode.Kind = TSyntaxKind.Call) and SameText(mCallee.Name, 'FieldByName')) or
    ((ANode.Kind = TSyntaxKind.IndexAccess) and SameText(mCallee.Name, 'FieldValues'));
  if not Result then
  begin
    Exit;
  end;
  AAccess.Receiver := mCallee[0];
  if (AAccess.Receiver.Kind = TSyntaxKind.MemberAccess) and SameText(AAccess.Receiver.Name, 'Fields') and
    (AAccess.Receiver.ChildCount = 1) then
  begin
    AAccess.Receiver := AAccess.Receiver[0];
  end;
  AAccess.Literal := ANode[1];
  AAccess.Name := TPascalLexer.UnquotedString(ANode[1].Name);
end;

/// <summary>Hat der Empfänger den deklarierten Typ einer Datenmenge (Endung DataSet, Query, Table …)?</summary>
function TFieldNameCheck.IsDataSet(AReceiver: TSyntaxNode): Boolean;
var
  mType, mSuffix: string;
begin
  mType := TypeNameOf(AReceiver);
  if (mType = '') and (AReceiver.Kind = TSyntaxKind.Identifier) then
  begin
    mType := FDeclared.DeclaredType(AReceiver.Name, AReceiver.StartPos);
  end;
  mType := Copy(mType, LastDelimiter('.', mType) + 1, MaxInt);
  Result := False;
  for mSuffix in cDataSetSuffixes do
  begin
    Result := Result or ((mType <> '') and EndsText(mSuffix, mType));
  end;
end;

/// <summary>Meint der Empfänger eine lokale Variable oder einen Parameter? Dann ist er keine Komponente der
/// Formulardatei, auch wenn er so heißt.</summary>
function TFieldNameCheck.IsLocal(AReceiver: TSyntaxNode): Boolean;
begin
  Result := (AReceiver.Kind = TSyntaxKind.Identifier) and
    (FScope.Resolver.ResolveChain(FContext.Tree, FScope.FileName, [AReceiver.Name], AReceiver.StartOffset).Kind =
    TResolvedKind.Local);
end;

/// <summary>SQL und Namen der Komponente AKey in der Formulardatei neben der Unit; Found nur für eine einfache
/// Komponente der eigenen Formulardatei.</summary>
function TFieldNameCheck.FormDataOf(AReceiver: TSyntaxNode; const AKey: string): TFormData;
var
  mNames: TArray<TDataName>;
  mName: TDataName;
begin
  Result := Default(TFormData);
  if (FContext.FormText = '') or (Pos('.', AKey) > 0) or IsLocal(AReceiver) then
  begin
    Exit;
  end;
  if FForms.TryGetValue(AKey, Result) then
  begin
    Exit;
  end;
  mNames := TDataFieldNames.FromForm(FContext.FormText, AKey, TDataNameKind.Field, Result.Sql, Result.Found);
  for mName in mNames do
  begin
    Result.Names := Result.Names + [mName.Name];
  end;
  FForms.Add(AKey, Result);
end;

/// <summary>Die Spalten, die die Datenmenge an ANode sicher hat: die SELECT-Liste des SQL und die Namen der
/// Formulardatei; False, wenn das SQL nicht sicher feststeht.</summary>
function TFieldNameCheck.ColumnsFor(const AAccess: TFieldAccess; ANode: TSyntaxNode; const AKey: string;
  out AColumns: TArray<string>): Boolean;
var
  mSql: string;
  mForm: TFormData;
begin
  AColumns := nil;
  mForm := FormDataOf(AAccess.Receiver, AKey);
  case FTracking.SqlAt(ANode, AKey, mSql) of
    TSqlKnowledge.Known:
      Result := TDataFieldNames.SelectedColumns(mSql, AColumns);
    TSqlKnowledge.Untouched:
      Result := mForm.Found and not FTracking.ChangedAnywhere(AKey) and
        TDataFieldNames.SelectedColumns(mForm.Sql, AColumns);
  else
    Result := False;
  end;
  if Result then
  begin
    AColumns := AColumns + mForm.Names;
  end;
end;

procedure TFieldNameCheck.CheckNode(ANode: TSyntaxNode);
var
  mAccess: TFieldAccess;
  mKey, mShown: string;
  mColumns: TArray<string>;
begin
  if not AccessOf(ANode, mAccess) then
  begin
    Exit;
  end;
  mKey := FTracking.KeyOf(mAccess.Receiver);
  if (mKey = '') or not IsDataSet(mAccess.Receiver) or not ColumnsFor(mAccess, ANode, mKey, mColumns) or
    MatchText(mAccess.Name, mColumns) then
  begin
    Exit;
  end;
  mShown := string.Join(', ', Copy(mColumns, 0, cShownColumns));
  if Length(mColumns) > cShownColumns then
  begin
    mShown := mShown + ', …';
  end;
  FReport.Add(TTextRange.Create(mAccess.Literal.StartPos, mAccess.Literal.EndPos),
    cTexts[TFieldNamesText.Message].Fmt([mAccess.Name, FScope.Text(mAccess.Receiver), mShown]),
    TRuleConfidence.High);
end;

procedure TFieldNameCheck.Run;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.Call, TSyntaxKind.IndexAccess]) do
  begin
    CheckNode(mNode);
  end;
end;

{ TFieldByNameNotSelectedRule }

function TFieldByNameNotSelectedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cFieldByNameNotSelectedRuleId, TRuleSeverity.Error,
    cTexts[TFieldNamesText.Title].Text);
end;

procedure TFieldByNameNotSelectedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TFieldNameCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mCheck := TFieldNameCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterFieldNameRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TFieldByNameNotSelectedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Database.FieldNames', cTexts);

end.
