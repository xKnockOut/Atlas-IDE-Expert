/// <summary>Befehle und Code-Aktionen zu Namenstabellen von Aufzählungen (#667): anlegen und nachziehen, nur mit
/// refactoring.enumTables.</summary>
unit Lsp.Adapters.EnumTableCommands;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Semantics.Contract.DocumentCommands,
  Atlas.Common.Semantics.DocumentCommands,
  Lsp.Contract.Editor;

type
  TLspEnumTableCommands = class(TDocumentCommands, IServerCommandFeature)
  private
    FSettingsFor: TLspRefactoringFunc;
    FProjectFiles: TDocumentNamesFunc;
    /// <summary>Befehl „Namenstabelle anlegen“.</summary>
    function EnumTable(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Namenstabellen nachziehen“.</summary>
    function EnumTablesSync(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Befehle mit den Diensten AServices; ASettingsFor schaltet sie je Datei, AProjectFiles nennt die Dateien
    /// für das Nachziehen.</summary>
    constructor Create(const AServices: TDocumentCommandServices; const ASettingsFor: TLspRefactoringFunc;
      const AProjectFiles: TDocumentNamesFunc);
    /// <summary>Meldet die Befehle an; sie laufen in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Code-Aktionen zu Namenstabellen an der Startposition von ARange; leer, wenn abgeschaltet.</summary>
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.EnumTables,
  System.Generics.Collections,
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  TEnumTableCommandsText = (CreateTable, UpdateTables);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TEnumTableCommandsText] of TAtlasText = (
    (De: 'Namenstabelle anlegen'; En: 'Create name table'),
    (De: 'Tabellen nachziehen'; En: 'Update tables'));

{ TLspEnumTableCommands }

constructor TLspEnumTableCommands.Create(const AServices: TDocumentCommandServices;
  const ASettingsFor: TLspRefactoringFunc; const AProjectFiles: TDocumentNamesFunc);
begin
  inherited Create(AServices);
  FSettingsFor := ASettingsFor;
  FProjectFiles := AProjectFiles;
end;

procedure TLspEnumTableCommands.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(TLspEnumTables.cApplyCommand, EnumTable);
  ARegistrar.Register(TLspEnumTables.cSyncApplyCommand, EnumTablesSync);
end;

function TLspEnumTableCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
begin
  Result := nil;
  if not TryOpen(AUri, FSettingsFor(AUri).EnumTables, ['.pas', '.dpr'], mDocument) then
  begin
    Exit;
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, TDocumentUris.ToPath(AUri));
    try
      Result := TLspEnumTables.Actions(mResolver, Index, mShared.Tree, mDocument.Text, AUri, ARange.StartPos);
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
end;

function TLspEnumTableCommands.EnumTable(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mContext: TEnumTablesContext;
begin
  // Argumente: URI, Position, Name, Stelle.
  Require(AArguments, ['uri', 'position', 'name', 'placement']);
  mUri := AArguments.Items[0].Value;
  mSettings := FSettingsFor(mUri);
  mDocument := Open(mUri, mSettings.EnumTables, Disabled(cTexts[TEnumTableCommandsText.CreateTable].Text,
    'refactoring.enumTables'));
  mContext := Default(TEnumTablesContext);
  mContext.ResourceStrings := mSettings.EnumTablesResourceStrings;
  Result := TLspEnumTables.Execute(TEnumTablesDocument.Create(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
    TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1])),
    AArguments.Items[2].Value, Trim(AArguments.Items[3].Value), mContext);
  Log('Namenstabelle angelegt');
end;

function TLspEnumTableCommands.EnumTablesSync(const AArguments: TJSONArray): TJSONValue;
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
  mDocument := Open(mUri, FSettingsFor(mUri).EnumTables, Disabled(cTexts[TEnumTableCommandsText.UpdateTables].Text,
    'refactoring.enumTables'));
  mContext := Default(TEnumTablesContext);
  mContext.Index := Index;
  mContext.Files := FProjectFiles();
  mContext.ReadText := Reader;
  mResolver := NewResolver;
  try
    mAnswer := TLspEnumTables.Sync(mResolver,
      TEnumTablesDocument.Create(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1])), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Tabellen nachziehen: %d Stellen, %d Dateien, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'files'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.EnumTableCommands', cTexts);

end.
