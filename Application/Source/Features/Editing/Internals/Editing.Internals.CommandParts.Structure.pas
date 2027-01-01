/// <summary>Refactorings am Aufbau von Klassen: Signatur, Verschieben, Properties, Löschen und Herauslösen.</summary>
/// <remarks>
/// Refactorings am Aufbau von Klassen: Signatur ändern, Klasse in eigene Unit verschieben,
/// Property aus Getter und Setter (#583), Zugriffsmethode durch Feld ersetzen, Sicher löschen, Interface und
/// Basisklasse herauslösen, Klasse herauslösen, Mitglied verschieben. Die Befehle mit Rückfrage haben je einen
/// Befehl zum Vorbereiten und einen zum Ausführen.</remarks>
unit Editing.Internals.CommandParts.Structure;

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Internals.ExtractInterface.Protocol,
  Editing.Internals.ExtractSuperclass.Protocol,
  Editing.Internals.ExtractClass.Protocol,
  Editing.Internals.MoveMember.Protocol,
  Editing.Internals.CommandParts;

type
  TEditingStructureCommands = class(TEditingCommandPart)
  private
    /// <summary>True, wenn AFileName existiert und schreibgeschützt ist.</summary>
    function IsReadOnly(const AFileName: string): Boolean;
    /// <summary>Die Datei liegt auf der Platte oder ist im Editor geöffnet.</summary>
    function Exists(const AFileName: string): Boolean;
    /// <summary>Code-Aktionen „Signatur ändern“ an APosition der Datei AUri.</summary>
    function ChangeSignatureActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Signatur ändern“ vorbereiten.</summary>
    function ChangeSignaturePrepare(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Signatur ändern“.</summary>
    function ChangeSignature(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Klasse in eigene Unit verschieben“ an APosition.</summary>
    function MoveClassActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Klasse in eigene Unit verschieben“.</summary>
    function MoveClass(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Property aus Getter und Setter“ an APosition.</summary>
    function PropertyFromAccessorsActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Property aus Getter und Setter“.</summary>
    function PropertyFromAccessors(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Zugriffsmethode durch Feld ersetzen“ an APosition.</summary>
    function InlineAccessorActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Zugriffsmethode durch Feld ersetzen“.</summary>
    function InlineAccessor(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Sicher löschen“ an APosition.</summary>
    function SafeDeleteActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Befehl „Sicher löschen“ vorbereiten.</summary>
    function SafeDeletePrepare(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Sicher löschen“.</summary>
    function SafeDelete(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Schnittstelle herauslösen“ an APosition.</summary>
    function ExtractInterfaceActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Kontext für „Schnittstelle herauslösen“ in der Datei AUri.</summary>
    function ExtractInterfaceContextOf(const AUri: string): TExtractInterfaceContext;
    /// <summary>Befehl „Schnittstelle herauslösen“ vorbereiten.</summary>
    function ExtractInterfacePrepare(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Schnittstelle herauslösen“.</summary>
    function ExtractInterface(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Oberklasse herauslösen“ an APosition.</summary>
    function ExtractSuperclassActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Kontext für „Oberklasse herauslösen“ in der Datei AUri.</summary>
    function ExtractSuperclassContextOf(const AUri: string): TExtractSuperclassContext;
    /// <summary>Befehl „Oberklasse herauslösen“ vorbereiten.</summary>
    function ExtractSuperclassPrepare(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Oberklasse herauslösen“.</summary>
    function ExtractSuperclass(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Klasse herauslösen“ an APosition.</summary>
    function ExtractClassActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Kontext für „Klasse herauslösen“ in der Datei AUri.</summary>
    function ExtractClassContextOf(const AUri: string): TExtractClassContext;
    /// <summary>Befehl „Klasse herauslösen“ vorbereiten.</summary>
    function ExtractClassPrepare(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Klasse herauslösen“.</summary>
    function ExtractClass(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Code-Aktionen „Mitglied verschieben“ an APosition.</summary>
    function MoveMemberActions(const AUri: string; const APosition: TTextPosition): TArray<TJSONObject>;
    /// <summary>Kontext für „Mitglied verschieben“ aus AArguments, mit dem Dokument in ADocument.</summary>
    function MoveMemberContextOf(const AArguments: TJSONArray; out ADocument: ITextDocument): TMoveMemberContext;
    /// <summary>Befehl „Mitglied verschieben“ vorbereiten.</summary>
    function MoveMemberPrepare(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl „Mitglied verschieben“.</summary>
    function MoveMember(const AArguments: TJSONArray): TJSONValue;
  public
    procedure Register(const ACommands: IServerCommandRegistrar); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.JsonRpc.Positions,
  Editing.Internals.ChangeSignature.Protocol,
  Editing.Internals.PropertyFromAccessors,
  Atlas.Common.Semantics.InlineAccessor,
  Editing.Internals.MoveClass.Protocol,
  Editing.Internals.PropertyFromAccessors.Protocol,
  Editing.Internals.InlineAccessor.Protocol,
  Editing.Internals.SafeDelete.Plan,
  Editing.Internals.SafeDelete.Protocol,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract;

type
{$SCOPEDENUMS ON}
  TStructureRefactoringText = (ChangeSignature, ExtractInterface, ExtractSuperclass, ExtractMissing, SignatureMissing,
    BulkOff, DirectionMissing, MembersMissing, MoveClass, PropertyFromAccessors, InlineAccessor, SafeDelete,
    MoveMember, ExtractClass);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TStructureRefactoringText] of TAtlasText = (
    (De: 'Signatur ändern'; En: 'Change signature'),
    (De: 'Interface herauslösen'; En: 'Extract interface'),
    (De: 'Basisklasse herauslösen'; En: 'Extract superclass'),
    (De: 'Argument mit Name, Ziel und Mitgliedern fehlt'; En: 'Argument with name, target and members is missing'),
    (De: 'Argument mit der neuen Signatur fehlt'; En: 'Argument with the new signature is missing'),
    (De: 'Die Sammelaktion ist abgeschaltet (refactoring.inlineAccessorBulk).';
    En: 'The bulk action is turned off (refactoring.inlineAccessorBulk).'),
    (De: 'Argumente "uri", "position" und Richtung fehlen';
    En: 'Arguments "uri", "position" and direction are missing'),
    (De: 'Argument mit Mitgliedern und Zielen fehlt'; En: 'Argument with members and targets is missing'),
    (De: 'Klasse verschieben'; En: 'Move class'),
    (De: 'Property aus Getter und Setter'; En: 'Property from getter and setter'),
    (De: 'Zugriffsmethode durch Feld ersetzen'; En: 'Replace accessor with field'),
    (De: 'Sicher löschen'; En: 'Safe delete'),
    (De: 'Mitglied verschieben'; En: 'Move member'),
    (De: 'Klasse herauslösen'; En: 'Extract class'));

/// <summary>Ansatz für „Signatur ändern“: Dokument und Position aus den Argumenten (URI, Position).</summary>
function SignatureSource(AResolver: TNameResolver; const AIndex: ISymbolIndex; const ADocument: ITextDocument;
  const ASourceOf: TPascalSourceFunc; const AArguments: TJSONArray; const AFiles: TArray<string>;
  const AReadText: TReferenceReadText): TChangeSignatureSource;
begin
  Result := Default(TChangeSignatureSource);
  Result.Resolver := AResolver;
  Result.Index := AIndex;
  Result.Tree := TSyntaxTreeCache.Get(ADocument, ASourceOf, nil).Tree;
  Result.FileName := TDocumentUris.ToPath(AArguments.Items[0].Value);
  Result.Position := TLspPositions.ReadPosition(AArguments.Items[1]);
  Result.Files := AFiles;
  Result.ReadText := AReadText;
end;

function ParameterModeOf(const ASettings: TRefactoringSettings): TNewParameterMode;
begin
  Result := TNewParameterMode.UpdateCallers;
  if ASettings.NewParameterOverload then
  begin
    Result := TNewParameterMode.Overload;
  end;
end;

function PropertyOptionsOf(const ASettings: TRefactoringSettings): TPropertyFromAccessorsOptions;
begin
  Result := TPropertyFromAccessorsOptions.FromNames(ASettings.PropertyFromAccessorsPrefixes,
    ASettings.PropertyFromAccessorsSection, ASettings.PropertyFromAccessorsHideAccessors);
end;

function ReplaceCallsOf(const ASettings: TRefactoringSettings): TReplaceCalls;
begin
  Result := TReplaceCalls.Ask;
  if ASettings.PropertyFromAccessorsReplaceCalls = 'always' then
  begin
    Result := TReplaceCalls.Always;
  end
  else if ASettings.PropertyFromAccessorsReplaceCalls = 'never' then
  begin
    Result := TReplaceCalls.Never;
  end;
end;

function InlineAccessorOptionsOf(const ASettings: TRefactoringSettings): TInlineAccessorOptions;
begin
  Result := TInlineAccessorOptions.Default;
  Result.EqualityCheck := ASettings.InlineAccessorEqualityCheck;
end;

/// <summary>uses-Umfeld je Datei für „Sicher löschen“ über die Code-Aktionen.</summary>
function UsesForFunc(const AProvider: TUsesContextProvider): TSafeDeleteUsesFunc;
begin
  Result :=
    function(const AFileName: string): TUsesContext
    begin
      if not AProvider(TDocumentUris.FromPath(AFileName), Result) then
      begin
        Result := Default(TUsesContext);
      end;
    end;
end;

{ TEditingStructureCommands }

procedure TEditingStructureCommands.Register(const ACommands: IServerCommandRegistrar);
begin
  ACommands.Register(TChangeSignatureProtocol.cPrepareCommand, ChangeSignaturePrepare);
  ACommands.Register(TChangeSignatureProtocol.cApplyCommand, ChangeSignature);
  ACommands.Register(TMoveClassProtocol.cApplyCommand, MoveClass);
  ACommands.Register(TPropertyFromAccessorsProtocol.cApplyCommand, PropertyFromAccessors);
  ACommands.Register(TInlineAccessorProtocol.cApplyCommand, InlineAccessor);
  ACommands.Register(TSafeDeleteProtocol.cPrepareCommand, SafeDeletePrepare);
  ACommands.Register(TSafeDeleteProtocol.cApplyCommand, SafeDelete);
  ACommands.Register(TExtractInterfaceProtocol.cPrepareCommand, ExtractInterfacePrepare);
  ACommands.Register(TExtractInterfaceProtocol.cApplyCommand, ExtractInterface);
  ACommands.Register(TExtractSuperclassProtocol.cPrepareCommand, ExtractSuperclassPrepare);
  ACommands.Register(TExtractSuperclassProtocol.cApplyCommand, ExtractSuperclass);
  ACommands.Register(TExtractClassProtocol.cPrepareCommand, ExtractClassPrepare);
  ACommands.Register(TExtractClassProtocol.cApplyCommand, ExtractClass);
  ACommands.Register(TMoveMemberProtocol.cPrepareCommand, MoveMemberPrepare);
  ACommands.Register(TMoveMemberProtocol.cApplyCommand, MoveMember);
end;

function TEditingStructureCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := ChangeSignatureActions(AUri, ARange.StartPos);
  Result := Result + MoveClassActions(AUri, ARange.StartPos);
  Result := Result + PropertyFromAccessorsActions(AUri, ARange.StartPos);
  Result := Result + InlineAccessorActions(AUri, ARange.StartPos);
  Result := Result + SafeDeleteActions(AUri, ARange.StartPos);
  Result := Result + ExtractInterfaceActions(AUri, ARange.StartPos);
  Result := Result + ExtractSuperclassActions(AUri, ARange.StartPos);
  Result := Result + ExtractClassActions(AUri, ARange.StartPos);
  Result := Result + MoveMemberActions(AUri, ARange.StartPos);
end;

function TEditingStructureCommands.IsReadOnly(const AFileName: string): Boolean;
begin
  Result := FileExists(AFileName) and FileIsReadOnly(AFileName);
end;

function TEditingStructureCommands.Exists(const AFileName: string): Boolean;
begin
  Result := SourceExists(AFileName);
end;

function TEditingStructureCommands.ChangeSignatureActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mResolver: TNameResolver;
begin
  Result := nil;
  if not TryOpen(AUri, Settings(AUri).ChangeSignature, mDocument) then
  begin
    Exit;
  end;
  mResolver := NewResolver;
  try
    Result := TChangeSignatureProtocol.Actions(True, mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(AUri), AUri, APosition);
  finally
    mResolver.Free;
  end;
end;

function TEditingStructureCommands.ChangeSignaturePrepare(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mSettings: TRefactoringSettings;
begin
  // Argumente: URI, Position.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.ChangeSignature, Disabled(cTexts[TStructureRefactoringText.ChangeSignature].Text,
    'refactoring.changeSignature'));
  mResolver := NewResolver;
  try
    Result := TChangeSignatureProtocol.InfoToJson(TChangeSignatureProtocol.Prepare(SignatureSource(mResolver, Index,
      mDocument, SourceOf, AArguments, ProjectFiles, Reader)), ParameterModeOf(mSettings), mSettings.VirtualOverload);
  finally
    mResolver.Free;
  end;
end;

function TEditingStructureCommands.ChangeSignature(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mSettings: TRefactoringSettings;
  mRequest: TChangeSignatureRequest;
  mOutcome: TChangeSignatureOutcome;
begin
  // Argumente: URI, Position, die neue Signatur (TChangeSignatureProtocol.ReadRequest).
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.ChangeSignature, Disabled(cTexts[TStructureRefactoringText.ChangeSignature].Text,
    'refactoring.changeSignature'));
  Require(AArguments, 3, cTexts[TStructureRefactoringText.SignatureMissing].Text);
  mRequest := TChangeSignatureProtocol.ReadRequest(AArguments.Items[2], ParameterModeOf(mSettings),
    mSettings.VirtualOverload);
  mResolver := NewResolver;
  try
    mOutcome := TChangeSignatureProtocol.Execute(SignatureSource(mResolver, Index, mDocument, SourceOf, AArguments,
      ProjectFiles, Reader), mRequest, IsReadOnly);
  finally
    mResolver.Free;
  end;
  Log(Format('Signatur ändern: %d Änderungen, %d Warnungen', [Length(mOutcome.Edits), Length(mOutcome.Warnings)]));
  Result := TChangeSignatureProtocol.OutcomeToJson(mOutcome);
end;

function TEditingStructureCommands.MoveClassActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
  mResolver: TNameResolver;
begin
  Result := nil;
  if not TryOpen(AUri, Settings(AUri).MoveClass, mDocument) then
  begin
    Exit;
  end;
  mResolver := NewResolver;
  try
    Result := TMoveClassProtocol.Actions(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(AUri), mDocument.Text, AUri, APosition);
  finally
    mResolver.Free;
  end;
end;

function TEditingStructureCommands.MoveClass(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mFileName: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mContext: TMoveClassContext;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, Name der neuen Unit.
  Require(AArguments, ['uri', 'position', 'name']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).MoveClass, Disabled(cTexts[TStructureRefactoringText.MoveClass].Text,
    'refactoring.moveClass'));
  mFileName := TDocumentUris.ToPath(mUri);
  mContext := Default(TMoveClassContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.Exists := Exists;
  mContext.HasProject := Project(mFileName, mContext.Project);
  mContext.UnitName := AArguments.Items[2].Value;
  mContext.TypeComments := TypeComments(mUri);
  mResolver := NewResolver;
  try
    mAnswer := TMoveClassProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mFileName,
      mDocument.Text,
      TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Klasse verschieben: %d Dateiänderungen',
    [mAnswer.GetValue<TJSONObject>('edit').GetValue<TJSONArray>('documentChanges').Count]));
  Result := mAnswer;
end;

function TEditingStructureCommands.PropertyFromAccessorsActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
begin
  Result := nil;
  mSettings := Settings(AUri);
  if TryOpen(AUri, mSettings.PropertyFromAccessors, mDocument) then
  begin
    Result := TPropertyFromAccessorsProtocol.Actions(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      mDocument.Text,
      AUri, APosition, PropertyOptionsOf(mSettings), ReplaceCallsOf(mSettings));
  end;
end;

function TEditingStructureCommands.PropertyFromAccessors(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mContext: TPropertyFromAccessorsContext;
  mAnswer: TJSONObject;
  mReplaceCalls: Boolean;
begin
  // Argumente: URI, Position, Aufrufe umstellen (true/false).
  Require(AArguments, ['uri', 'position', 'calls']);
  mUri := AArguments.Items[0].Value;
  mReplaceCalls := (AArguments.Items[2] is TJSONBool) and TJSONBool(AArguments.Items[2]).AsBoolean;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.PropertyFromAccessors,
    Disabled(cTexts[TStructureRefactoringText.PropertyFromAccessors].Text, 'refactoring.propertyFromAccessors'));
  mContext := Default(TPropertyFromAccessorsContext);
  mContext.Index := Index;
  mContext.Options := PropertyOptionsOf(mSettings);
  mContext.ReplaceCalls := mReplaceCalls;
  if mReplaceCalls or (mContext.Options.Hiding <> TAccessorHiding.Off) then
  begin
    mContext.Files := ProjectFiles;
    mContext.ReadText := Reader;
  end;
  mResolver := NewResolver;
  try
    mAnswer := TPropertyFromAccessorsProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Property aus Getter und Setter: %d Properties, %d Aufrufe', [Number(mAnswer, 'properties'),
    Number(mAnswer, 'calls')]));
  Result := mAnswer;
end;

function TEditingStructureCommands.InlineAccessorActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mOffer: TInlineAccessorOffer;
begin
  Result := nil;
  mSettings := Settings(AUri);
  if TryOpen(AUri, mSettings.InlineAccessor, mDocument) then
  begin
    mOffer := Default(TInlineAccessorOffer);
    mOffer.Enabled := True;
    mOffer.Bulk := mSettings.InlineAccessorBulk;
    mOffer.Options := InlineAccessorOptionsOf(mSettings);
    mOffer.Index := Index;
    Result := TInlineAccessorProtocol.Actions(mOffer, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      mDocument.Text, AUri,
      APosition);
  end;
end;

function TEditingStructureCommands.InlineAccessor(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mScope: string;
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mContext: TInlineAccessorContext;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, Bereich (here, unit, project).
  Require(AArguments, ['uri', 'position', 'scope']);
  mUri := AArguments.Items[0].Value;
  mScope := AArguments.Items[2].Value;
  mSettings := Settings(mUri);
  Allow(mSettings.InlineAccessor,
    Disabled(cTexts[TStructureRefactoringText.InlineAccessor].Text, 'refactoring.inlineAccessor'));
  Allow((mScope = TInlineAccessorProtocol.cScopeHere) or mSettings.InlineAccessorBulk,
    cTexts[TStructureRefactoringText.BulkOff].Text);
  mDocument := Open(mUri);
  mContext := Default(TInlineAccessorContext);
  mContext.Index := Index;
  mContext.Options := InlineAccessorOptionsOf(mSettings);
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.Scope := mScope;
  mResolver := NewResolver;
  try
    mAnswer := TInlineAccessorProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Zugriffsmethode durch Feld ersetzen: %d Methoden, %d Dateien', [Number(mAnswer, 'accessors'),
    Number(mAnswer, 'files')]));
  Result := mAnswer;
end;

function TEditingStructureCommands.SafeDeleteActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).SafeDelete, mDocument) then
  begin
    Result := TSafeDeleteProtocol.Actions(True, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text,
      AUri,
      APosition);
  end;
end;

function TEditingStructureCommands.SafeDeletePrepare(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mContext: TSafeDeleteContext;
begin
  // Argumente: URI, Position oder Liste von Positionen (#2578).
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mSettings := Settings(mUri);
  mDocument := Open(mUri, mSettings.SafeDelete, Disabled(cTexts[TStructureRefactoringText.SafeDelete].Text,
    'refactoring.safeDelete'));
  mContext := Default(TSafeDeleteContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.UsesFor := UsesForFunc(UsesProvider);
  mResolver := NewResolver;
  try
    mAnswer := TSafeDeleteProtocol.Prepare(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TSafeDeleteProtocol.ReadPositions(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  // Die Einstellungen entscheiden im Plugin über Rückfragen und Vorschau.
  mAnswer.AddPair('previewWhenUnused', TJSONBool.Create(mSettings.SafeDeletePreviewWhenUnused));
  mAnswer.AddPair('cascadeMode', mSettings.SafeDeleteCascade);
  mAnswer.AddPair('overridesMode', mSettings.SafeDeleteIncludeOverrides);
  Log(Format('Sicher löschen geprüft: %d Verwendungen, %d Überschreibungen', [Count(mAnswer, 'usages'),
    Count(mAnswer, 'overrides')]));
  Result := mAnswer;
end;

function TEditingStructureCommands.SafeDelete(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mChoices: TSafeDeleteChoices;
  mContext: TSafeDeleteContext;
begin
  // Argumente: URI, Position (oder Liste, #2578), die Antworten auf die Rückfragen.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mChoices := Default(TSafeDeleteChoices);
  if AArguments.Count > 2 then
  begin
    mChoices := TSafeDeleteChoices.FromJson(AArguments.Items[2]);
  end;
  mDocument := Open(mUri, Settings(mUri).SafeDelete, Disabled(cTexts[TStructureRefactoringText.SafeDelete].Text,
    'refactoring.safeDelete'));
  mContext := Default(TSafeDeleteContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.ReadText := Reader;
  mContext.UsesFor := UsesForFunc(UsesProvider);
  mContext.Choices := mChoices;
  mResolver := NewResolver;
  try
    mAnswer := TSafeDeleteProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri), mDocument.Text, TSafeDeleteProtocol.ReadPositions(AArguments.Items[1]), mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Sicher löschen: %d Symbole, %d Dateien', [Number(mAnswer, 'deleted'), Number(mAnswer, 'files')]));
  Result := mAnswer;
end;

function TEditingStructureCommands.ExtractInterfaceActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).ExtractInterface, mDocument) then
  begin
    Result := TExtractInterfaceProtocol.Actions(True, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      mDocument.Text, AUri,
      APosition);
  end;
end;

function TEditingStructureCommands.ExtractInterfaceContextOf(const AUri: string): TExtractInterfaceContext;
begin
  Result := Default(TExtractInterfaceContext);
  Result.Index := Index;
  Result.ReadText := Reader;
  Result.Exists := Exists;
  Result.HasProject := Project(TDocumentUris.ToPath(AUri), Result.Project);
end;

function TEditingStructureCommands.ExtractInterfacePrepare(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
begin
  // Argumente: URI, Position.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).ExtractInterface,
    Disabled(cTexts[TStructureRefactoringText.ExtractInterface].Text, 'refactoring.extractInterface'));
  Result := TExtractInterfaceProtocol.Prepare(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text,
    TLspPositions.ReadPosition(AArguments.Items[1]), ExtractInterfaceContextOf(mUri));
end;

function TEditingStructureCommands.ExtractInterface(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mContext: TExtractInterfaceContext;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, {name, unit, members}.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).ExtractInterface,
    Disabled(cTexts[TStructureRefactoringText.ExtractInterface].Text, 'refactoring.extractInterface'));
  Require(AArguments, 3, cTexts[TStructureRefactoringText.ExtractMissing].Text);
  mContext := ExtractInterfaceContextOf(mUri);
  mContext.Resolver := NewResolver;
  try
    mAnswer := TExtractInterfaceProtocol.Execute(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri),
      mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), AArguments.Items[2], mContext);
  finally
    mContext.Resolver.Free;
  end;
  Log(Format('Interface herauslösen: %d Methoden', [Number(mAnswer, 'methods')]));
  Result := mAnswer;
end;

function TEditingStructureCommands.ExtractSuperclassActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).ExtractSuperclass, mDocument) then
  begin
    Result := TExtractSuperclassProtocol.Actions(True, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      mDocument.Text, AUri,
      APosition);
  end;
end;

function TEditingStructureCommands.ExtractSuperclassContextOf(const AUri: string): TExtractSuperclassContext;
var
  mSettings: TRefactoringSettings;
begin
  mSettings := Settings(AUri);
  Result := Default(TExtractSuperclassContext);
  Result.Index := Index;
  Result.ReadText := Reader;
  Result.Exists := Exists;
  Result.HasProject := Project(TDocumentUris.ToPath(AUri), Result.Project);
  Result.Target := mSettings.ExtractSuperclassTarget;
  Result.NameSuffix := mSettings.ExtractSuperclassNameSuffix;
  Result.MethodMode := mSettings.ExtractSuperclassMethodMode;
  Result.RaiseVisibility := mSettings.ExtractSuperclassRaiseVisibility;
end;

function TEditingStructureCommands.ExtractSuperclassPrepare(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
begin
  // Argumente: URI, Position.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).ExtractSuperclass,
    Disabled(cTexts[TStructureRefactoringText.ExtractSuperclass].Text, 'refactoring.extractSuperclass'));
  Result := TExtractSuperclassProtocol.Prepare(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text,
    TLspPositions.ReadPosition(AArguments.Items[1]), ExtractSuperclassContextOf(mUri));
end;

function TEditingStructureCommands.ExtractSuperclass(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mContext: TExtractSuperclassContext;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, {name, unit, members, abstract}.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).ExtractSuperclass,
    Disabled(cTexts[TStructureRefactoringText.ExtractSuperclass].Text, 'refactoring.extractSuperclass'));
  Require(AArguments, 3, cTexts[TStructureRefactoringText.ExtractMissing].Text);
  mContext := ExtractSuperclassContextOf(mUri);
  mContext.Resolver := NewResolver;
  try
    mAnswer := TExtractSuperclassProtocol.Execute(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri),
      mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), AArguments.Items[2], mContext);
  finally
    mContext.Resolver.Free;
  end;
  Log(Format('Basisklasse herauslösen: %d Mitglieder', [Number(mAnswer, 'moved')]));
  Result := mAnswer;
end;

function TEditingStructureCommands.ExtractClassActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).ExtractClass, mDocument) then
  begin
    Result := TExtractClassProtocol.Actions(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text, AUri,
      APosition);
  end;
end;

function TEditingStructureCommands.ExtractClassContextOf(const AUri: string): TExtractClassContext;
begin
  Result := Default(TExtractClassContext);
  Result.Index := Index;
  Result.ReadText := Reader;
  Result.SourceOf := SourceOf;
  Result.Files := ProjectFiles;
  Result.Exists := Exists;
  Result.HasProject := Project(TDocumentUris.ToPath(AUri), Result.Project);
  Result.FreeStyle := Settings(AUri).FreeFieldsStyle;
end;

function TEditingStructureCommands.ExtractClassPrepare(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
begin
  // Argumente: URI, Position.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).ExtractClass,
    Disabled(cTexts[TStructureRefactoringText.ExtractClass].Text, 'refactoring.extractClass'));
  Result := TExtractClassProtocol.Prepare(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text,
    TLspPositions.ReadPosition(AArguments.Items[1]), ExtractClassContextOf(mUri));
end;

function TEditingStructureCommands.ExtractClass(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mContext: TExtractClassContext;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Position, {name, field, unit, members, rewriteCallers, accessor}.
  Require(AArguments, ['uri', 'position']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).ExtractClass,
    Disabled(cTexts[TStructureRefactoringText.ExtractClass].Text, 'refactoring.extractClass'));
  Require(AArguments, 3, cTexts[TStructureRefactoringText.ExtractMissing].Text);
  mContext := ExtractClassContextOf(mUri);
  mContext.Resolver := NewResolver;
  try
    mAnswer := TExtractClassProtocol.Execute(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(mUri),
      mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]), AArguments.Items[2], mContext);
  finally
    mContext.Resolver.Free;
  end;
  Log(Format('Extract class: %d members, %d forwards', [Number(mAnswer, 'moved'), Number(mAnswer, 'forwarded')]));
  Result := mAnswer;
end;

function TEditingStructureCommands.MoveMemberActions(const AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).MoveMember, mDocument) then
  begin
    Result := TMoveMemberProtocol.Actions(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text,
      TDocumentUris.ToPath(AUri), AUri, APosition, Index);
  end;
end;

function TEditingStructureCommands.MoveMemberContextOf(const AArguments: TJSONArray;
  out ADocument: ITextDocument): TMoveMemberContext;
var
  mUri: string;
begin
  // Argumente: URI, Position, Richtung, beim Ausführen {members, abstract, targets, option}.
  Require(AArguments, 3, cTexts[TStructureRefactoringText.DirectionMissing].Text);
  mUri := AArguments.Items[0].Value;
  ADocument := Open(mUri, Settings(mUri).MoveMember,
    Disabled(cTexts[TStructureRefactoringText.MoveMember].Text, 'refactoring.moveMember'));
  Result := Default(TMoveMemberContext);
  Result.Index := Index;
  Result.ReadText := Reader;
  Result.Direction := AArguments.Items[2].Value;
end;

function TEditingStructureCommands.MoveMemberPrepare(const AArguments: TJSONArray): TJSONValue;
var
  mDocument: ITextDocument;
  mContext: TMoveMemberContext;
begin
  mContext := MoveMemberContextOf(AArguments, mDocument);
  Result := TMoveMemberProtocol.Prepare(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text,
    TDocumentUris.ToPath(AArguments.Items[0].Value), TLspPositions.ReadPosition(AArguments.Items[1]), mContext);
end;

function TEditingStructureCommands.MoveMember(const AArguments: TJSONArray): TJSONValue;
var
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mContext: TMoveMemberContext;
  mAnswer: TJSONObject;
begin
  mContext := MoveMemberContextOf(AArguments, mDocument);
  Require(AArguments, 4, cTexts[TStructureRefactoringText.MembersMissing].Text);
  mContext.Files := ProjectFiles;
  mContext.Request := AArguments.Items[3];
  mResolver := NewResolver;
  try
    mAnswer := TMoveMemberProtocol.Execute(mResolver, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      TDocumentUris.ToPath(AArguments.Items[0].Value), mDocument.Text, TLspPositions.ReadPosition(AArguments.Items[1]),
      mContext);
  finally
    mResolver.Free;
  end;
  Log(Format('Mitglied verschieben: %d Mitglieder', [Number(mAnswer, 'moved')]));
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.CommandParts.Structure', cTexts);

end.
