/// <summary>Umwandlungen: Boolean umkehren, Variable, anonyme Methode, Methodenart und out-Parameter
/// umwandeln.</summary>
/// <remarks>
/// Umwandlungen: Boolean umkehren, lokale Variable und Feld umwandeln, anonyme Methode und
/// Methode umwandeln, Methode ohne Self umwandeln, out-Parameter zum Rückgabewert machen und zurück.</remarks>
unit Editing.Internals.CommandParts.Conversions;

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Internals.CommandParts;

type
  TEditingConversionCommands = class(TEditingCommandPart)
  private
    /// <summary>Code-Aktionen „Boolean umkehren“ an APosition der Datei AUri.</summary>
    function InvertBooleanActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Boolean umkehren“.</summary>
    function InvertBoolean(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „lokale Variable bzw. Feld umwandeln“ an APosition der Datei AUri.</summary>
    function PromoteVariableActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „lokale Variable bzw. Feld umwandeln“.</summary>
    function PromoteVariable(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „anonyme Methode umwandeln“ an APosition der Datei AUri.</summary>
    function AnonymousMethodActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „anonyme Methode umwandeln“.</summary>
    function AnonymousMethod(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Methodenart umwandeln“ an APosition der Datei AUri.</summary>
    function MethodKindActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Methodenart umwandeln“.</summary>
    function MethodKind(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „out-Parameter zum Rückgabewert“ an APosition der Datei AUri.</summary>
    function OutToResultActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „out-Parameter zum Rückgabewert“.</summary>
    function OutToResult(const AArguments: TJSONArray): TJSONValue;
  public
    procedure Register(const ACommands: IServerCommandRegistrar); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;


implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.LanguageFeatures,
  Editing.Internals.InvertBoolean.Protocol,
  Editing.Internals.PromoteVariable.Protocol,
  Editing.Internals.AnonymousMethods.Protocol,
  Editing.Internals.MethodWithoutSelf.Protocol,
  Editing.Internals.OutToResult.Protocol,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Contract;

type
{$SCOPEDENUMS ON}
  TConversionRefactoringText = (InvertBoolean, PromoteVariable, AnonymousMethod, MethodKind, OutToResult);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TConversionRefactoringText] of TAtlasText = (
    (De: 'Boolean umkehren'; En: 'Invert Boolean'),
    (De: 'Lokale Variable und Feld umwandeln'; En: 'Convert local variable and field'),
    (De: 'Anonyme Methode und Methode umwandeln'; En: 'Convert anonymous method and method'),
    (De: 'Methode ohne Self umwandeln'; En: 'Convert method without Self'),
    (De: 'out-Parameter zum Rückgabewert machen'; En: 'Make out parameter the result'));

function InvertBooleanContextOf(const ASettings: TRefactoringSettings): TInvertBooleanContext;
begin
  Result := Default(TInvertBooleanContext);
  Result.Antonyms := ASettings.InvertBooleanAntonyms;
  Result.Prefix := ASettings.InvertBooleanFallbackPrefix;
  Result.IncludeDfm := ASettings.InvertBooleanIncludeDfm;
end;

{ TEditingConversionCommands }

procedure TEditingConversionCommands.Register(const ACommands: IServerCommandRegistrar);
begin
  ACommands.Register(TInvertBooleanProtocol.cApplyCommand, InvertBoolean);
  ACommands.Register(TPromoteVariableProtocol.cApplyCommand, PromoteVariable);
  ACommands.Register(TAnonymousMethodsProtocol.cApplyCommand, AnonymousMethod);
  ACommands.Register(TMethodWithoutSelfProtocol.cApplyCommand, MethodKind);
  ACommands.Register(TOutToResultProtocol.cApplyCommand, OutToResult);
end;

function TEditingConversionCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := InvertBooleanActions(AUri, ARange.StartPos);
  Result := Result + PromoteVariableActions(AUri, ARange.StartPos);
  Result := Result + AnonymousMethodActions(AUri, ARange.StartPos);
  Result := Result + MethodKindActions(AUri, ARange.StartPos);
  Result := Result + OutToResultActions(AUri, ARange.StartPos);
end;

function TEditingConversionCommands.InvertBooleanActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mContext: TInvertBooleanContext;
begin
  Result := nil;
  mSettings := Settings(AUri);
  if not TryOpen(AUri, mSettings.InvertBoolean, mDocument) then
  begin
    Exit;
  end;
  mContext := InvertBooleanContextOf(mSettings);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mResolver := NewResolver;
  try
    Result := TInvertBooleanProtocol.Actions(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(AUri), AUri, APosition, mContext);
  finally
    mResolver.Free;
  end;
end;

function TEditingConversionCommands.InvertBoolean(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mContext: TInvertBooleanContext;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, neuer Name.
  Require(AArguments, ['uri', 'position', 'name']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.InvertBoolean, Disabled(cTexts[TConversionRefactoringText.InvertBoolean].Text,
    'refactoring.invertBoolean'));
  mContext := InvertBooleanContextOf(mSettings);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.NewName := Trim(AArguments.Items[2].Value);
  mResolver := NewResolver;
  try
    mAnswer := TInvertBooleanProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Boolean umkehren: %d Stellen in %d Dateien, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'files'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TEditingConversionCommands.PromoteVariableActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mFileName: string;
begin
  Result := nil;
  if not TryOpen(AUri, Settings(AUri).PromoteVariable, mDocument) then
  begin
    Exit;
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
  mFileName := TDocumentUris.ToPath(AUri);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, mFileName);
    try
      Result := TPromoteVariableProtocol.Actions(mShared.Tree, mDocument.Text, AUri, APosition,
        TPromoteVariableProtocol.Lookup(mResolver, mShared.Tree, mFileName, Reader));
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
end;

function TEditingConversionCommands.PromoteVariable(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mFileName: string;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mContext: TPromoteVariableContext;
begin
  // Argumente: URI, Position, Name.
  Require(AArguments, ['uri', 'position', 'name']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).PromoteVariable,
    Disabled(cTexts[TConversionRefactoringText.PromoteVariable].Text, 'refactoring.promoteVariable'));
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
  mFileName := TDocumentUris.ToPath(mUri);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, mFileName);
    try
      mContext.Lookup := TPromoteVariableProtocol.Lookup(mResolver, mShared.Tree, mFileName, Reader);
      mContext.Style := FormatStyle(mUri);
      mContext.NewName := Trim(AArguments.Items[2].Value);
      mAnswer := TPromoteVariableProtocol.Execute(mShared.Tree, mDocument.Text, mUri,
        TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
  Log(Format('Variable/Feld umwandeln: %d Stellen, %d Warnungen', [Number(mAnswer, 'places'),
    Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TEditingConversionCommands.AnonymousMethodActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mSettings: TRefactoringSettings;
  mFileName: string;
  mRequest: TAnonymousMethodRequest;
begin
  Result := nil;
  mSettings := Settings(AUri);
  if not TryOpen(AUri, mSettings.AnonymousMethod, mDocument) then
  begin
    Exit;
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
  mFileName := TDocumentUris.ToPath(AUri);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, mFileName);
    try
      mRequest.Tree := mShared.Tree;
      mRequest.Text := mDocument.Text;
      mRequest.Uri := AUri;
      mRequest.Position := APosition;
      mRequest.Lookup := TAnonymousMethodsProtocol.Lookup(mResolver, mShared.Tree, mFileName, Reader);
      mRequest.Capture := TAnonymousMethodsProtocol.CaptureOf(mSettings.AnonymousMethodDeferredCapture);
      mRequest.Style := FormatStyle(AUri);
      Result := TAnonymousMethodsProtocol.Actions(mRequest);
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
end;

function TEditingConversionCommands.AnonymousMethod(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mFileName: string;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mSettings: TRefactoringSettings;
  mRequest: TAnonymousMethodRequest;
begin
  // Argumente: URI, Position, Name.
  Require(AArguments, ['uri', 'position', 'name']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.AnonymousMethod,
    Disabled(cTexts[TConversionRefactoringText.AnonymousMethod].Text, 'refactoring.anonymousMethod'));
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
  mFileName := TDocumentUris.ToPath(mUri);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, mFileName);
    try
      mRequest.Tree := mShared.Tree;
      mRequest.Text := mDocument.Text;
      mRequest.Uri := mUri;
      mRequest.Position := TLspPositions.ReadPosition(AArguments.Items[1]);
      mRequest.Lookup := TAnonymousMethodsProtocol.Lookup(mResolver, mShared.Tree, mFileName, Reader);
      mRequest.Capture := TAnonymousMethodsProtocol.CaptureOf(mSettings.AnonymousMethodDeferredCapture);
      mRequest.Style := FormatStyle(mUri);
      mAnswer := TAnonymousMethodsProtocol.Execute(mRequest, Trim(AArguments.Items[2].Value));
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
  Log(Format('Anonyme Methode umwandeln: %d Änderungen, %d Warnungen', [Number(mAnswer, 'places'),
    Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TEditingConversionCommands.MethodKindActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mFileName: string;
begin
  Result := nil;
  if not TryOpen(AUri, Settings(AUri).MethodKind, mDocument) then
  begin
    Exit;
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
  mFileName := TDocumentUris.ToPath(AUri);
  mResolver := NewResolver;
  try
    mResolver.PinTree(mShared.Tree, mFileName);
    try
      Result := TMethodWithoutSelfProtocol.Actions(mShared.Tree, mDocument.Text, AUri, APosition,
        TMethodWithoutSelfProtocol.Lookup(mResolver, mShared.Tree, mFileName, Reader));
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
end;

function TEditingConversionCommands.MethodKind(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mSettings: TRefactoringSettings;
  mContext: TMethodKindContext;
begin
  // Argumente: URI, Position, Umwandlung.
  Require(AArguments, ['uri', 'position', 'conversion']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.MethodKind,
    Disabled(cTexts[TConversionRefactoringText.MethodKind].Text, 'refactoring.methodKind'));
  mContext := Default(TMethodKindContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.WithStatic := mSettings.MethodKindStatic;
  mContext.Conversion := Trim(AArguments.Items[2].Value);
  mContext.Style := FormatStyle(mUri);
  mResolver := NewResolver;
  try
    mAnswer := TMethodWithoutSelfProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Methode ohne Self umwandeln: %d Änderungen, %d Aufrufe, %d Warnungen', [Number(mAnswer, 'places'),
    Number(mAnswer, 'calls'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

function TEditingConversionCommands.OutToResultActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).OutToResult, mDocument) then
  begin
    Result := TOutToResultProtocol.Actions(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text, AUri,
      APosition);
  end;
end;

function TEditingConversionCommands.OutToResult(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mSettings: TRefactoringSettings;
  mContext: TOutToResultContext;
begin
  // Argumente: URI, Position.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.OutToResult,
    Disabled(cTexts[TConversionRefactoringText.OutToResult].Text, 'refactoring.outToResult'));
  mContext := Default(TOutToResultContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.InlineVar := mSettings.InlineVar and TLanguageFeatures.IsAvailable(TLanguageFeature.InlineVariable,
    LanguageLevel(mUri));
  mResolver := NewResolver;
  try
    mAnswer := TOutToResultProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Out parameter to result: %d changes, %d calls, %d warnings', [Number(mAnswer, 'places'),
    Number(mAnswer, 'calls'), Count(mAnswer, 'warnings')]));
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.CommandParts.Conversions', cTexts);

end.
