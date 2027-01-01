/// <summary>Befehle an Typen und Routinen: Typ-Alias, Überladung und Typ ändern.</summary>
/// <remarks>Typ-Alias einführen und auflösen, Überladung anlegen, Typ ändern über den Datenfluss (#2153). Datenfluss,
/// Prüfung danach und die Aktionen zu Namenstabellen von Aufzählungen reicht der Host herein
/// (TEditingCommandServices).</remarks>
unit Editing.Internals.CommandParts.Types;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Internals.ChangeType.Protocol,
  Editing.Internals.CommandParts;

type
  TEditingTypeCommands = class(TEditingCommandPart)
  private
    /// <summary>Code-Aktionen zum Typ-Alias an APosition der Datei AUri.</summary>
    function TypeAliasActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Typ-Alias einführen“.</summary>
    function TypeAlias(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Typ-Alias auflösen“.</summary>
    function InlineTypeAlias(const AArguments: TJSONArray): TJSONValue;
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
    procedure Register(const ACommands: IServerCommandRegistrar); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Contract,
  Editing.Internals.TypeAlias,
  Editing.Internals.TypeAlias.Protocol,
  Editing.Internals.Overloads.Protocol;

type
{$SCOPEDENUMS ON}
  TTypeRefactoringText = (TypeAlias, ResolveAlias, Overloads, ChangeType);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TTypeRefactoringText] of TAtlasText = (
    (De: 'Typ-Alias einführen'; En: 'Introduce type alias'),
    (De: 'Alias auflösen'; En: 'Resolve alias'),
    (De: 'Überladung anlegen'; En: 'Create overload'),
    (De: 'Typ ändern'; En: 'Change type'));

{ TEditingTypeCommands }

procedure TEditingTypeCommands.Register(const ACommands: IServerCommandRegistrar);
begin
  ACommands.Register(TTypeAliasProtocol.cApplyCommand, TypeAlias);
  ACommands.Register(TTypeAliasProtocol.cInlineApplyCommand, InlineTypeAlias);
  ACommands.Register(TOverloadsProtocol.cApplyCommand, CreateOverload);
  ACommands.Register(TChangeTypeProtocol.cPrepareCommand, ChangeTypePrepare);
  ACommands.Register(TChangeTypeProtocol.cApplyCommand, ChangeType);
end;

function TEditingTypeCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := TypeAliasActions(AUri, ARange.StartPos);
  Result := Result + Foreign(Services.EnumTableActions, AUri, ARange);
  Result := Result + OverloadActions(AUri, ARange.StartPos);
  Result := Result + ChangeTypeActions(AUri, ARange.StartPos);
end;

function TEditingTypeCommands.TypeAliasActions(const AUri: string;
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
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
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

function TEditingTypeCommands.TypeAlias(const AArguments: TJSONArray): TJSONValue;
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
    mAnswer := TTypeAliasProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Typ-Alias einführen: %d Stellen, %d Dateien, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'files'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TEditingTypeCommands.InlineTypeAlias(const AArguments: TJSONArray): TJSONValue;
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
    mAnswer := TTypeAliasProtocol.ExecuteInline(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Alias auflösen: %d Stellen, %d Dateien, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'files'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TEditingTypeCommands.OverloadActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).Overloads, ['.pas', '.dpr'], mDocument) then
  begin
    Result := TOverloadsProtocol.Actions(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text, AUri,
      APosition);
  end;
end;

function TEditingTypeCommands.CreateOverload(const AArguments: TJSONArray): TJSONValue;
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
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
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

function TEditingTypeCommands.ChangeTypeActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).ChangeType, mDocument) then
  begin
    Result := TChangeTypeProtocol.Actions(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text, AUri,
      APosition);
  end;
end;

function TEditingTypeCommands.ChangeTypeContext(const AUri: string;
  AResolver: TNameResolver): TChangeTypeProtocolContext;
begin
  Open(AUri, Settings(AUri).ChangeType, Disabled(cTexts[TTypeRefactoringText.ChangeType].Text,
    'refactoring.changeType'));
  Result := Default(TChangeTypeProtocolContext);
  Result.Index := Index;
  Result.Files := ProjectFiles;
  Result.ReadText := Reader;
  Result.Flow := Services.ChangeTypeFlow(AResolver, Result.Files);
  Result.Check := Services.ChangeTypeCheck;
  Result.Namespaces := Services.Base.Namespaces();
end;

function TEditingTypeCommands.ChangeTypePrepare(const AArguments: TJSONArray): TJSONValue;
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

function TEditingTypeCommands.ChangeType(const AArguments: TJSONArray): TJSONValue;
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
  TAtlasTextTables.Add('Editing.Internals.CommandParts.Types', cTexts);

end.
