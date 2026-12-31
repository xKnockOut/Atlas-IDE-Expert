/// <summary>Refactorings am Text der Routine, Umschließung entfernen, uses nach dem Umbenennen und Einfügen.</summary>
/// <remarks>
/// Refactorings am Text der Routine aus Editing.Internals.Refactorings (herauslösen, case
/// vervollständigen, with auflösen, …), Umschließung entfernen, uses nach dem Umbenennen einer Unit (#512) und nach
/// dem Einfügen (#515), Werte für die Code-Vorlagen der IDE (#2656).</remarks>
unit Editing.Internals.CommandParts.Source;

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Internals.CommandParts;

type
  TEditingSourceCommands = class(TEditingCommandPart)
  private
    /// <summary>uses des interface-Teils der Unit AUnitName; nil, wenn sie nicht im Index steht.</summary>
    function InterfaceUses(const AUnitName: string): TArray<string>;
    /// <summary>Befehl „Umschließung entfernen“.</summary>
    function Unwrap(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl uses nach dem Umbenennen einer Unit nachziehen.</summary>
    function UnitRenamed(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl uses nach dem Einfügen ergänzen.</summary>
    function PasteUses(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Kontext für Vorlagen an der Schreibmarke.</summary>
    function TemplateContext(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Name für atlas.user: git config user.name ab dem Ordner von AUri, sonst der Anmeldename.</summary>
    function UserName(const AUri: string): string;
  public
    procedure Register(const ACommands: IServerCommandRegistrar); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.JsonRpc.Positions,
  Editing.Internals.Refactorings,
  Editing.Internals.Unwrap.Protocol,
  Editing.Internals.UnitRename.Protocol,
  Editing.Internals.SmartPaste.Protocol,
  Editing.Internals.TemplateContext,
  Editing.Internals.TemplateContext.Protocol,
  Editing.Internals.GitUser,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.CodeActions.Json,
  Atlas.Common.Semantics.Contract;

/// <summary>Ist eins der Refactorings aus Editing.Internals.Refactorings eingeschaltet?</summary>
function AnyEnabled(const ASettings: TRefactoringSettings): Boolean;
begin
  Result := ASettings.Extract or ASettings.CompleteCase or ASettings.ResolveWith or ASettings.CreateMethod;
  Result := Result or ASettings.InlineCode or ASettings.IfCase or ASettings.Conditions;
  Result := Result or ASettings.ConditionalExpression or ASettings.NestedRoutine;
end;

{ TEditingSourceCommands }

procedure TEditingSourceCommands.Register(const ACommands: IServerCommandRegistrar);
begin
  ACommands.Register(TUnwrapProtocol.cCommand, Unwrap);
  ACommands.Register(TUnitRenameProtocol.cCommand, UnitRenamed);
  ACommands.Register(TSmartPasteProtocol.cCommand, PasteUses);
  ACommands.Register(TTemplateContextProtocol.cCommand, TemplateContext);
end;

function TEditingSourceCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mContext: TRefactoringContext;
  mAction: TCodeAction;
begin
  Result := nil;
  if not TryOpen(AUri, True, mDocument) then
  begin
    Exit;
  end;
  mContext := RefactoringContext(Services, AUri);
  if not AnyEnabled(mContext.Settings) then
  begin
    Exit;
  end;
  for mAction in TEditingRefactorings.Actions(TSyntaxTreeCache.Get(mDocument, nil).Tree, mDocument.Text, ARange,
    mContext) do
  begin
    Result := Result + [TCodeActionsJson.ActionToJson(AUri, mAction)];
  end;
end;

function TEditingSourceCommands.InterfaceUses(const AUnitName: string): TArray<string>;
var
  mUnit: TUnitIndex;
begin
  Result := nil;
  EnsureUnit(AUnitName);
  if Index.FindUnit(AUnitName, mUnit) then
  begin
    Result := mUnit.InterfaceUses;
  end;
end;

function TEditingSourceCommands.Unwrap(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mIndentWidth: Integer;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, optional die Einrückungsbreite des Editors.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mIndentWidth := 0;
  if (AArguments.Count > 2) and (AArguments.Items[2] is TJSONNumber) then
  begin
    mIndentWidth := TJSONNumber(AArguments.Items[2]).AsInt;
  end;
  mDocument := Open(mUri);
  mResolver := NewResolver;
  try
    mAnswer := TUnwrapProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, nil).Tree, mDocument.Text,
      TLspPositions.ReadPosition(AArguments.Items[1]), RefactoringContext(Services, mUri), mIndentWidth);
  finally
    mResolver.Free;
  end;
  Log(Format('Umschließung entfernen: %d Konstrukte', [Count(mAnswer, 'candidates')]));
  Result := mAnswer;
end;

function TEditingSourceCommands.UserName(const AUri: string): string;
var
  mPart: TEditingSourceCommands;
begin
  mPart := Self;
  Result := TGitUser.NameFor(ExtractFileDir(TDocumentUris.ToPath(AUri)), TGitUser.HomeFolder,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mPart.ReadText(AFileName, AText);
    end);
  if Result = '' then
  begin
    Result := GetEnvironmentVariable('USERNAME');
  end;
  if Result = '' then
  begin
    Result := GetEnvironmentVariable('USER');
  end;
end;

function TEditingSourceCommands.TemplateContext(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mContext: TTemplateContext;
begin
  // Argumente: URI, Position der Schreibmarke (#2656).
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri);
  mContext := TTemplateContexts.At(TSyntaxTreeCache.Get(mDocument, nil).Tree, TDocumentUris.ToPath(mUri),
    mDocument.OffsetAt(TLspPositions.ReadPosition(AArguments.Items[1])));
  Log(Format('atlas.server.templateContext: testedClass=%s', [BoolToStr(mContext.TestedClass <> '', True)]));
  Result := TTemplateContextProtocol.ToJson(mContext, Naming(mUri), UserName(mUri));
end;

function TEditingSourceCommands.UnitRenamed(const AArguments: TJSONArray): TJSONValue;
var
  mFiles: TArray<string>;
  mItem: TJSONValue;
  mAnswer: TJSONObject;
begin
  // Argumente: alte URI, neue URI, URIs der Dateien des Bereichs (#512).
  if (AArguments = nil) or (AArguments.Count < 3) or not (AArguments.Items[2] is TJSONArray) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, TRequestTexts.Missing(['old', 'new', 'files']));
  end;
  if not Settings(AArguments.Items[1].Value).UnitRenameFollowUp then
  begin
    mAnswer := TJSONObject.Create;
    mAnswer.AddPair('enabled', TJSONBool.Create(False));
    Exit(mAnswer);
  end;
  mFiles := nil;
  for mItem in TJSONArray(AArguments.Items[2]) do
  begin
    mFiles := mFiles + [TDocumentUris.ToPath(mItem.Value)];
  end;
  mAnswer := TUnitRenameProtocol.Execute(TDocumentUris.ToPath(AArguments.Items[0].Value),
    TDocumentUris.ToPath(AArguments.Items[1].Value), mFiles, Reader);
  Log(Format('Unit umbenannt: %d von %d Dateien betroffen', [Number(mAnswer, 'count'), Length(mFiles)]));
  Result := mAnswer;
end;

function TEditingSourceCommands.PasteUses(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mContext: TUsesContext;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, eingefügter Bereich, optional die gewählten Units (#515).
  Require(AArguments, ['uri', 'range']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri);
  UsesContext(mUri, mContext);
  try
    mAnswer := TSmartPasteProtocol.Execute(AArguments, mUri, mDocument.Text, TSyntaxTreeCache.Get(mDocument, nil).Tree,
      mContext, InterfaceUses);
  except
    on E: EArgumentException do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
  end;
  if mAnswer.GetValue('units') is TJSONArray then
  begin
    Log(Format('Einfügen: %d Units, %d mehrdeutig', [Count(mAnswer, 'units'), Count(mAnswer, 'choices')]));
  end
  else
  begin
    Log(Format('Einfügen: %d Units eingetragen', [Count(mAnswer, 'added')]));
  end;
  Result := mAnswer;
end;

end.
