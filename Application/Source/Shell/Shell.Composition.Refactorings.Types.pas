/// <summary>Refactorings an Typen und Routinen: Typ-Alias, Namenstabellen, Überladung und Typ ändern.</summary>
/// <remarks>
/// Internals-Rolle Shell: Refactorings an Typen und Routinen: Typ-Alias einführen und auflösen, Namenstabellen zu
/// Aufzählungen anlegen und nachziehen, Überladung anlegen, Typ ändern über den Datenfluss (#2153; die Kanten
/// kommen aus Lsp.DataFlow, die Prüfung danach aus den Regeln der Gruppe „Compiler vorab“).</remarks>
unit Shell.Composition.Refactorings.Types;

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Adapters.Commands,
  Editing.ChangeType.Protocol,
  Shell.Composition.Refactorings.Services;

type
  TShellTypeRefactorings = class(TShellRefactoringPart)
  private
    /// <summary>Code-Aktionen zum Typ-Alias an APosition der Datei AUri.</summary>
    function TypeAliasActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Typ-Alias einführen“.</summary>
    function TypeAlias(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Typ-Alias auflösen“.</summary>
    function InlineTypeAlias(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen zu Namenstabellen von Aufzählungen an APosition.</summary>
    function EnumTableActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Namenstabelle anlegen“.</summary>
    function EnumTable(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Namenstabellen nachziehen“.</summary>
    function EnumTablesSync(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Überladung anlegen“ an APosition.</summary>
    function OverloadActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Überladung anlegen“.</summary>
    function CreateOverload(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Typ ändern“ an APosition.</summary>
    function ChangeTypeActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Kontext für „Typ ändern“ in der Datei AUri mit dem Namensauflöser AResolver.</summary>
    function ChangeTypeContext(const AUri: string; AResolver: TNameResolver): TChangeTypeProtocolContext;
    /// <summary>Befehl „Typ ändern“ vorbereiten.</summary>
    function ChangeTypePrepare(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Typ ändern“.</summary>
    function ChangeType(const AArguments: TJSONArray): TJSONValue;
  public
    procedure Register(ACommands: TLspCommands); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.References,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract,
  Rules.Catalog,
  Rules.CheckContext,
  Editing.TypeAlias,
  Editing.ChangeType,
  Lsp.DataFlow,
  Atlas.Common.JsonRpc.Positions,
  Editing.TypeAlias.Protocol,
  Lsp.EnumTables,
  Editing.Overloads.Protocol,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Contract;

type
{$SCOPEDENUMS ON}
  TTypeRefactoringText = (TypeAlias, ResolveAlias, EnumTables, UpdateTables, Overloads, ChangeType);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TTypeRefactoringText] of TAtlasText = (
    (De: 'Typ-Alias einführen'; En: 'Introduce type alias'),
    (De: 'Alias auflösen'; En: 'Resolve alias'),
    (De: 'Namenstabelle anlegen'; En: 'Create name table'),
    (De: 'Tabellen nachziehen'; En: 'Update tables'),
    (De: 'Überladung anlegen'; En: 'Create overload'),
    (De: 'Typ ändern'; En: 'Change type'));

/// <summary>Erste Stelle eines Knotens des Datenflusses.</summary>
function FlowPlace(const ANode: TDataFlowNode): TChangeTypePlace;
begin
  Result := Default(TChangeTypePlace);
  if ANode.Places <> nil then
  begin
    Result := TChangeTypePlace.Create(ANode.Places[0].FileName, ANode.Places[0].Position, ANode.Places[0].LineText);
  end;
end;

/// <summary>Kanten von „Typ ändern“ aus einem Knoten des Datenflusses: unsichere Kante, Symbole des Projekts und
/// von außen, ein Wert, der das Projekt verlässt; Konstanten und Zyklen zählen nicht.</summary>
function NodeLinks(const ANode: TDataFlowNode): TArray<TChangeTypeLink>;
var
  mLink: TChangeTypeLink;
  mSymbol: TDataFlowSymbol;
begin
  Result := nil;
  mLink := Default(TChangeTypeLink);
  mLink.Via := ANode.Via;
  mLink.Place := FlowPlace(ANode);
  if ANode.Unsafe then
  begin
    mLink.Kind := TChangeTypeLinkKind.Unsafe;
    mLink.Reason := ANode.UnsafeReason;
    Exit(TArray<TChangeTypeLink>.Create(mLink));
  end;
  for mSymbol in ANode.Sources do
  begin
    mLink.Name := mSymbol.Name;
    mLink.FileName := mSymbol.FileName;
    mLink.Position := mSymbol.Position;
    if mSymbol.Leaf = TDataFlowLeaf.None then
    begin
      mLink.Kind := TChangeTypeLinkKind.Symbol;
      Result := Result + [mLink];
    end
    else if mSymbol.Leaf = TDataFlowLeaf.Outside then
    begin
      mLink.Kind := TChangeTypeLinkKind.Outside;
      Result := Result + [mLink];
    end;
  end;
  if (ANode.Sources = nil) and (ANode.Kind in [TDataFlowKind.Output, TDataFlowKind.Outside]) then
  begin
    mLink.Kind := TChangeTypeLinkKind.Leaves;
    Result := Result + [mLink];
  end;
end;

/// <summary>Datenfluss in beide Richtungen als Kanten von „Typ ändern“ (#2153); eigene Routine, damit die anonyme
/// Methode nur ihre Parameter einfängt.</summary>
function FlowOf(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AFiles: TArray<string>;
  const AReadText: TReferenceReadText): TChangeTypeFlow;
begin
  Result :=
    function(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypeLink>
    var
      mText: string;
      mRequest: TDataFlowRequest;
      mDirection: TDataFlowDirection;
      mNode: TDataFlowNode;
    begin
      Result := nil;
      if not AReadText(AFileName, mText) then
      begin
        Exit;
      end;
      mRequest := Default(TDataFlowRequest);
      mRequest.Resolver := AResolver;
      mRequest.Index := AIndex;
      mRequest.Tree := TSyntaxTreeCache.Parse(mText);
      try
        mRequest.FileName := AFileName;
        mRequest.Position := APosition;
        mRequest.Files := AFiles;
        mRequest.ReadText := AReadText;
        for mDirection := Low(TDataFlowDirection) to High(TDataFlowDirection) do
        begin
          mRequest.Direction := mDirection;
          for mNode in TLspDataFlow.Analyze(mRequest).Nodes do
          begin
            Result := Result + NodeLinks(mNode);
          end;
        end;
      finally
        mRequest.Tree.Free;
      end;
    end;
end;

/// <summary>Regeln der Gruppe „Compiler vorab“ (#1024) aus ARules.</summary>
function CompilerRules(const ARules: TArray<IRule>): TArray<IRule>;
var
  mRule: IRule;
  mEntry: TRuleCatalogEntry;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if TRuleCatalog.Shared.TryFind(mRule.Descriptor.Id, mEntry) and (mEntry.Group = TRuleGroup.Compiler) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

/// <summary>Treffer der Regeln aus AContext für AText.</summary>
function FindingsOf(const AContext: TRuleCheckContext; const AText: string): TArray<TRuleFinding>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := AContext.Findings(AText, mTree);
  finally
    mTree.Free;
  end;
end;

/// <summary>Schlüssel eines Treffers ohne Zeile: Verschobene Zeilen gelten als derselbe Treffer.</summary>
function FindingKey(const AFinding: TRuleFinding): string;
begin
  Result := LowerCase(AFinding.RuleId) + #0 + AFinding.Message;
end;

/// <summary>AContext nur mit den Regeln „Compiler vorab“ im Profil strict (auch narrowing-assignment); Einstellungen
/// je Regel gelten weiter. False ohne solche Regeln.</summary>
function NarrowToCompiler(var AContext: TRuleCheckContext): Boolean;
begin
  AContext.Rules := CompilerRules(AContext.Rules);
  AContext.Memo := nil;
  AContext.Settings.Profile := 'strict';
  if AContext.Settings.TestProfile <> '' then
  begin
    AContext.Settings.TestProfile := 'strict';
  end;
  Result := AContext.Rules <> nil;
end;

/// <summary>Treffer für ANewText, die es für AOldText nicht gab (je Regel und Meldung gezählt).</summary>
function NewFindings(const AContext: TRuleCheckContext; const AOldText, ANewText: string): TArray<TChangeTypeFinding>;
var
  mOld: TDictionary<string, Integer>;
  mFinding: TRuleFinding;
  mCount: Integer;
  mItem: TChangeTypeFinding;
begin
  Result := nil;
  mOld := TDictionary<string, Integer>.Create;
  try
    for mFinding in FindingsOf(AContext, AOldText) do
    begin
      if not mOld.TryGetValue(FindingKey(mFinding), mCount) then
      begin
        mCount := 0;
      end;
      mOld.AddOrSetValue(FindingKey(mFinding), mCount + 1);
    end;
    for mFinding in FindingsOf(AContext, ANewText) do
    begin
      if mOld.TryGetValue(FindingKey(mFinding), mCount) and (mCount > 0) then
      begin
        mOld[FindingKey(mFinding)] := mCount - 1;
        Continue;
      end;
      mItem := Default(TChangeTypeFinding);
      mItem.Line := mFinding.Range.StartPos.Line;
      mItem.Rule := mFinding.RuleId;
      mItem.Message := mFinding.Message;
      Result := Result + [mItem];
    end;
  finally
    mOld.Free;
  end;
end;

/// <summary>Prüfung nach „Typ ändern“ (#2153): Treffer der Regeln „Compiler vorab“, die der neue Text hat und der
/// alte nicht. Eigene Routine, damit die anonyme Methode nur ihren Parameter einfängt.</summary>
function CheckOf(const AProvider: TRuleContextProvider): TChangeTypeCheck;
begin
  Result :=
    function(const AFileName, AOldText, ANewText: string): TArray<TChangeTypeFinding>
    var
      mContext: TRuleCheckContext;
    begin
      Result := nil;
      if Assigned(AProvider) and AProvider(TDocumentUris.FromPath(AFileName), mContext) and
        NarrowToCompiler(mContext) then
      begin
        Result := NewFindings(mContext, AOldText, ANewText);
      end;
    end;
end;

{ TShellTypeRefactorings }

procedure TShellTypeRefactorings.Register(ACommands: TLspCommands);
begin
  ACommands.Register(TTypeAliasProtocol.cApplyCommand, TypeAlias);
  ACommands.Register(TTypeAliasProtocol.cInlineApplyCommand, InlineTypeAlias);
  ACommands.Register(TLspEnumTables.cApplyCommand, EnumTable);
  ACommands.Register(TLspEnumTables.cSyncApplyCommand, EnumTablesSync);
  ACommands.Register(TOverloadsProtocol.cApplyCommand, CreateOverload);
  ACommands.Register(TChangeTypeProtocol.cPrepareCommand, ChangeTypePrepare);
  ACommands.Register(TChangeTypeProtocol.cApplyCommand, ChangeType);
end;

function TShellTypeRefactorings.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := TypeAliasActions(AUri, ARange.StartPos);
  Result := Result + EnumTableActions(AUri, ARange.StartPos);
  Result := Result + OverloadActions(AUri, ARange.StartPos);
  Result := Result + ChangeTypeActions(AUri, ARange.StartPos);
end;

function TShellTypeRefactorings.TypeAliasActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mSettings: TRefactoringSettings;
  mScope: TTypeAliasScope;
begin
  Result := nil;
  mSettings := Settings(AUri);
  if not TryOpen(AUri, mSettings.TypeAlias, mDocument) then
  begin
    Exit;
  end;
  if not TTypeAlias.ScopeOf(mSettings.TypeAliasScope, mScope) then
  begin
    mScope := TTypeAliasScope.InUnit;
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, nil);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, TDocumentUris.ToPath(AUri));
    try
      Result := TTypeAliasProtocol.Actions(mShared.Tree, mDocument.Text, AUri, APosition, mScope,
        TTypeAliasProtocol.Lookup(mResolver));
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
end;

function TShellTypeRefactorings.TypeAlias(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mContext: TTypeAliasContext;
begin
  // Argumente: URI, Position, Name, Reichweite.
  Require(AArguments, ['uri', 'position', 'name', 'scope']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).TypeAlias, Disabled(cTexts[TTypeRefactoringText.TypeAlias].Text,
    'refactoring.typeAlias'));
  mContext := Default(TTypeAliasContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.Name := AArguments.Items[2].Value;
  mContext.Scope := Trim(AArguments.Items[3].Value);
  mResolver := NewResolver;
  try
    mAnswer := TTypeAliasProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Typ-Alias einführen: %d Stellen, %d Dateien, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'files'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TShellTypeRefactorings.InlineTypeAlias(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mContext: TTypeAliasContext;
begin
  // Argumente: URI, Position des Alias-Namens.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).TypeAlias, Disabled(cTexts[TTypeRefactoringText.ResolveAlias].Text,
    'refactoring.typeAlias'));
  mContext := Default(TTypeAliasContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mResolver := NewResolver;
  try
    mAnswer := TTypeAliasProtocol.ExecuteInline(mResolver, TSyntaxTreeCache.Get(mDocument, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Alias auflösen: %d Stellen, %d Dateien, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'files'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TShellTypeRefactorings.EnumTableActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
begin
  Result := nil;
  if not TryOpen(AUri, Settings(AUri).EnumTables, ['.pas', '.dpr'], mDocument) then
  begin
    Exit;
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, nil);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, TDocumentUris.ToPath(AUri));
    try
      Result := TLspEnumTables.Actions(mResolver, Index, mShared.Tree, mDocument.Text, AUri, APosition);
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
end;

function TShellTypeRefactorings.EnumTable(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mContext: TEnumTablesContext;
begin
  // Argumente: URI, Position, Name, Stelle.
  Require(AArguments, ['uri', 'position', 'name', 'placement']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.EnumTables, Disabled(cTexts[TTypeRefactoringText.EnumTables].Text,
    'refactoring.enumTables'));
  mContext := Default(TEnumTablesContext);
  mContext.ResourceStrings := mSettings.EnumTablesResourceStrings;
  Result := TLspEnumTables.Execute(TEnumTablesDocument.Create(TSyntaxTreeCache.Get(mDocument, nil).Tree,
    TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1])),
    AArguments.Items[2].Value, Trim(AArguments.Items[3].Value), mContext);
  Log('Namenstabelle angelegt');
end;

function TShellTypeRefactorings.EnumTablesSync(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mContext: TEnumTablesContext;
begin
  // Argumente: URI, Position des Typnamens.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).EnumTables, Disabled(cTexts[TTypeRefactoringText.UpdateTables].Text,
    'refactoring.enumTables'));
  mContext := Default(TEnumTablesContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mResolver := NewResolver;
  try
    mAnswer := TLspEnumTables.Sync(mResolver, TEnumTablesDocument.Create(TSyntaxTreeCache.Get(mDocument, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1])), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Tabellen nachziehen: %d Stellen, %d Dateien, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'files'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TShellTypeRefactorings.OverloadActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).Overloads, ['.pas', '.dpr'], mDocument) then
  begin
    Result := TOverloadsProtocol.Actions(TSyntaxTreeCache.Get(mDocument, nil).Tree, mDocument.Text, AUri, APosition);
  end;
end;

function TShellTypeRefactorings.CreateOverload(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mFileName: string;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
begin
  // Argumente: URI, Position, Art (copy bzw. forward).
  Require(AArguments, ['uri', 'position', 'kind']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).Overloads, Disabled(cTexts[TTypeRefactoringText.Overloads].Text,
    'refactoring.overloads'));
  mFileName := TDocumentUris.ToPath(mUri);
  mShared := TSyntaxTreeCache.Get(mDocument, nil);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, mFileName);
    try
      Result := TOverloadsProtocol.Execute(mShared.Tree, mFileName, mDocument.Text,
        TLspPositions.ReadPosition(AArguments.Items[1]), Trim(AArguments.Items[2].Value),
        TOverloadsProtocol.DefaultFunc(mResolver, Index, mShared.Tree, mFileName, mDocument.Text));
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
  Log('Überladung angelegt');
end;

function TShellTypeRefactorings.ChangeTypeActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).ChangeType, mDocument) then
  begin
    Result := TChangeTypeProtocol.Actions(TSyntaxTreeCache.Get(mDocument, nil).Tree, mDocument.Text, AUri,
      APosition);
  end;
end;

function TShellTypeRefactorings.ChangeTypeContext(const AUri: string;
  AResolver: TNameResolver): TChangeTypeProtocolContext;
begin
  Open(AUri, Settings(AUri).ChangeType, Disabled(cTexts[TTypeRefactoringText.ChangeType].Text,
    'refactoring.changeType'));
  Result := Default(TChangeTypeProtocolContext);
  Result.Index := Index;
  Result.Files := ProjectFiles;
  Result.ReadText := Reader;
  Result.Flow := FlowOf(AResolver, Index, Result.Files, Reader);
  Result.Check := CheckOf(RuleContextProvider);
  Result.Namespaces := ContextFor(AUri).Namespaces;
end;

function TShellTypeRefactorings.ChangeTypePrepare(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mResolver := NewResolver;
  try
    mAnswer := TChangeTypeProtocol.Prepare(mResolver, TDocumentUris.ToPath(mUri),
      TLspPositions.ReadPosition(AArguments.Items[1]), ChangeTypeContext(mUri, mResolver));
  finally
    mResolver.Free;
  end;
  Log(Format('Change type prepared: %d declarations, %d to check', [Count(mAnswer, 'candidates'),
    Count(mAnswer, 'issues')]));
  Result := mAnswer;
end;

function TShellTypeRefactorings.ChangeType(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, {"newType", "members"}.
  Require(AArguments, ['uri', 'position', 'options']);
  mUri := AArguments.Items[0].Value;
  mResolver := NewResolver;
  try
    mAnswer := TChangeTypeProtocol.Execute(mResolver, TDocumentUris.ToPath(mUri),
      TLspPositions.ReadPosition(AArguments.Items[1]), AArguments.Items[2], ChangeTypeContext(mUri, mResolver));
  finally
    mResolver.Free;
  end;
  Log(Format('Change type: %d declarations, %d files, %d to check', [Number(mAnswer, 'declarations'),
    Number(mAnswer, 'files'), Count(mAnswer, 'issues')]));
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.Refactorings.Types', cTexts);

end.
