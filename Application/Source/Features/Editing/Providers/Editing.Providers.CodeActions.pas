/// <summary>Umsetzung von IEditingCodeActions über die Code-Aktionen des Features Editing.</summary>
/// <remarks>
/// IEditingCodeActions über TClassActions, TFreeFields, TCodeActions, TDocComments, TMemberOrder und
/// TEditingDeclareCompletion (Anlege-Aktionen, #3566): rechnet die Stelle einer Anfrage in die Eingaben der Erzeuger
/// um und liest die Einstellungen je Datei.</remarks>
unit Editing.Providers.CodeActions;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.CodeActions.Contract,
  Editing.Contract.CodeActions,
  Atlas.Common.Semantics.Contract;

type
  TEditingCodeActionsProvider = class(TInterfacedObject, IEditingCodeActions)
  private
    FSettings: TEditingCodeActionSettings;
    /// <summary>Antwort auf Declared(X) für die Datei AUri aus dem Umfeld der Klassen-Aktionen; nil ohne.</summary>
    function DeclaredFor(const AUri: string): TDeclaredFunc;
  public
    /// <summary>Umsetzung mit den Einstellungen ASettings der Code-Aktionen.</summary>
    constructor Create(const ASettings: TEditingCodeActionSettings);
    /// <inheritdoc/>
    function Structure(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function MissingBodies(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    /// <inheritdoc/>
    function Statements(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function UsesActions(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function Declarations(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function OrganizeImports(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    /// <inheritdoc/>
    function Unknowns(const ASite: TCodeActionSite): TArray<TCodeAction>;
  end;

implementation

uses
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.InactiveRegions,
  Atlas.Common.Pascal.Destructors,
  Atlas.Common.Pascal.DocComments,
  Atlas.Common.Pascal.LanguageFeatures,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Request,
  Editing.Internals.Completion.Declare,
  Editing.Internals.ClassActions,
  Editing.Internals.FreeFields,
  Editing.Internals.CodeActions,
  Editing.Internals.AssignmentSwap,
  Editing.Internals.MemberOrder,
  Atlas.Common.Localization.Texts,
  Editing.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TEditingCodeActionsText = (SortClassMembers);

const
  cTexts: array[TEditingCodeActionsText] of TAtlasText = (
    (De: 'Klassenmitglieder ordnen'; En: 'Sort class members'));

{$SCOPEDENUMS OFF}

{ TEditingCodeActionsProvider }

constructor TEditingCodeActionsProvider.Create(const ASettings: TEditingCodeActionSettings);
begin
  inherited Create;
  FSettings := ASettings;
end;

/// <summary>Umgebung der Klassen-Aktionen an ASite; ohne Einstellung nur mit der Datei.</summary>
function ClassContext(const ASettings: TEditingCodeActionSettings; const ASite: TCodeActionSite): TClassActionContext;
var
  mEnvironment: TEditingClassEnvironment;
begin
  Result := TClassActionContext.Default;
  if Assigned(ASettings.ClassEnvironmentFor) then
  begin
    mEnvironment := ASettings.ClassEnvironmentFor(ASite.Uri);
    Result.Index := mEnvironment.Index;
    Result.Namespaces := mEnvironment.Namespaces;
    Result.DelphiVersion := mEnvironment.DelphiVersion;
    Result.Host := mEnvironment.Host;
    Result.SourceOf := mEnvironment.SourceOf;
  end;
  Result.Uri := ASite.Uri;
  Result.Style := ASite.Style;
end;

/// <summary>Liest Dateien über AHost, also wie sie im Editor stehen; nil ohne Host.</summary>
function ReaderOf(const AHost: ISlashHost): TDocumentReadText;
var
  mHost: ISlashHost;
begin
  Result := nil;
  mHost := AHost;
  if mHost <> nil then
  begin
    Result :=
      function(const AName: string; out AText: string): Boolean
      begin
        Result := mHost.ReadFile(AName, AText);
      end;
  end;
end;

function TEditingCodeActionsProvider.Structure(const ASite: TCodeActionSite): TArray<TCodeAction>;
var
  mTree: TSyntaxTree;
begin
  Result := nil;
  mTree := TSyntaxTree.FromHandle(ASite.Tree);
  // Klassen-Aktionen (#42): Getter/Setter/Feld, Interface-Methoden, Überschreiben.
  if ASite.Refactoring.ClassActions then
  begin
    Result := Result + TClassActions.Actions(ASite.Text, mTree, ASite.Range.StartPos.Line,
      ClassContext(FSettings, ASite));
  end;
  // Felder im Destruktor freigeben (#666). Die Aktion am Feld bringt die Regel mit, wenn sie läuft.
  if ASite.Refactoring.FreeFields then
  begin
    Result := Result + TFreeFields.Actions(mTree, ASite.Text, ASite.Index, ASite.Range.StartPos.Line,
      TPascalDestructors.StyleOf(ASite.Refactoring.FreeFieldsStyle), not ASite.RuleFreesField);
  end;
end;

function TEditingCodeActionsProvider.MissingBodies(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
begin
  // Fehlende Rümpfe mit classCompletion.* (#1834) über den Host der Klassen-Aktionen.
  Result := TClassActions.MissingBodies(ASite.Text, TSyntaxTree.FromHandle(ASite.Tree), ASite.Range,
    ClassContext(FSettings, ASite), AAction);
end;

function TEditingCodeActionsProvider.Statements(const ASite: TCodeActionSite): TArray<TCodeAction>;
var
  mAction: TCodeAction;
  mSettings: TStringLiteralSettings;
  mMultiline: Boolean;
begin
  Result := nil;
  if TCodeActions.SwapAssignments(ASite.Text, ASite.Range,
    TAssignmentSwap.ReadOnlyCheckOf(ASite.Index, TDocumentUris.ToPath(ASite.Uri), ASite.Text,
    ReaderOf(ClassContext(FSettings, ASite).Host)), mAction) then
  begin
    Result := Result + [mAction];
  end;
  mMultiline := False;
  if Assigned(FSettings.StringLiteralFor) then
  begin
    mSettings := FSettings.StringLiteralFor(ASite.Uri, mMultiline);
  end
  else
  begin
    mSettings := TStringLiteralSettings.Default;
  end;
  Result := Result + TCodeActions.StringLiteralActions(ASite.Text, TSyntaxTree.FromHandle(ASite.Tree).Tokens,
    ASite.Range, mSettings, mMultiline);
end;

function TEditingCodeActionsProvider.DeclaredFor(const AUri: string): TDeclaredFunc;
begin
  Result := nil;
  if Assigned(FSettings.ClassEnvironmentFor) then
  begin
    Result := TPascalPreprocessor.SourceFor(FSettings.ClassEnvironmentFor(AUri).SourceOf,
      TDocumentUris.ToPath(AUri)).Declared;
  end;
end;

function TEditingCodeActionsProvider.UsesActions(const ASite: TCodeActionSite): TArray<TCodeAction>;
var
  mUsesContext: TUsesContext;
  mDefines: TArray<string>;
begin
  Result := nil;
  if not ((ASite.WantsEditing or ASite.WantsRemoveUnused) and Assigned(FSettings.UsesContextFor) and
    FSettings.UsesContextFor(ASite.Uri, mUsesContext)) then
  begin
    Exit;
  end;
  mUsesContext.Inactive := nil;
  if ASite.WantsEditing and Assigned(FSettings.DefinesFor) and FSettings.DefinesFor(ASite.Uri, mDefines) then
  begin
    mUsesContext.Inactive := TInactiveRegions.Ranges(ASite.Text, mDefines, DeclaredFor(ASite.Uri));
  end;
  Result := TCodeActions.UsesActions(ASite.Text, TSyntaxTree.FromHandle(ASite.Tree), ASite.Range, mUsesContext,
    ASite.WantsEditing, ASite.WantsRemoveUnused);
end;

function TEditingCodeActionsProvider.Declarations(const ASite: TCodeActionSite): TArray<TCodeAction>;
var
  mTree: TSyntaxTree;
  mSettings: TMemberOrderSettings;
  mEdit: TTextEdit;
  mAction: TCodeAction;
begin
  Result := nil;
  mTree := TSyntaxTree.FromHandle(ASite.Tree);
  // Dokumentationskommentar erzeugen bzw. an die Signatur anpassen (#88); abschaltbar.
  if not Assigned(FSettings.DocCommentsFor) or FSettings.DocCommentsFor(ASite.Uri) then
  begin
    Result := Result + TDocComments.Actions(ASite.Text, mTree, ASite.Range.StartPos.Line);
  end;
  // Klassenmitglieder ordnen (#89).
  if Assigned(FSettings.MemberOrderFor) then
  begin
    mSettings := FSettings.MemberOrderFor(ASite.Uri);
  end
  else
  begin
    mSettings := TMemberOrderSettings.Default;
  end;
  if TMemberOrder.Sort(ASite.Text, mTree, ASite.Range.StartPos.Line, mSettings, mEdit) then
  begin
    mAction := Default(TCodeAction);
    mAction.Title := cTexts[TEditingCodeActionsText.SortClassMembers].Text;
    mAction.Kind := cRewriteKind;
    mAction.Edits := [mEdit];
    Result := Result + [mAction];
  end;
end;

function TEditingCodeActionsProvider.OrganizeImports(const ASite: TCodeActionSite;
  out AAction: TCodeAction): Boolean;
var
  mOrder: TUsesRewrite;
begin
  mOrder := Default(TUsesRewrite);
  if Assigned(FSettings.UsesOrderFor) then
  begin
    mOrder := FSettings.UsesOrderFor(ASite.Uri);
  end;
  mOrder.Dedupe := True;
  Result := TCodeActions.OrganizeImports(ASite.Text, mOrder, AAction);
end;

/// <summary>Ende des Bezeichners, in oder hinter dem APosition steht; False ohne. Die Vervollständigung erwartet den
/// Cursor im Namen, die Glühbirne fragt oft mit dem Anfang des Worts.</summary>
function IdentifierEnd(ATree: TSyntaxTree; const APosition: TTextPosition; out AEnd: TTextPosition): Boolean;
var
  mToken: TPascalToken;
begin
  Result := False;
  AEnd := APosition;
  for mToken in ATree.Tokens do
  begin
    if TTextPosition.Compare(mToken.StartPos, APosition) > 0 then
    begin
      Exit;
    end;
    if (mToken.Kind = TPascalTokenKind.Identifier) and (TTextPosition.Compare(APosition, mToken.EndPos) <= 0) then
    begin
      AEnd := mToken.EndPos;
      Exit(True);
    end;
  end;
end;

function TEditingCodeActionsProvider.Unknowns(const ASite: TCodeActionSite): TArray<TCodeAction>;
var
  mTree: TSyntaxTree;
  mEnvironment: TEditingClassEnvironment;
  mIndex: ISymbolIndex;
  mPosition: TTextPosition;
  mResolver: TNameResolver;
  mRequest: TCompletionRequest;
begin
  Result := nil;
  mTree := TSyntaxTree.FromHandle(ASite.Tree);
  if (mTree = nil) or not IdentifierEnd(mTree, ASite.Range.StartPos, mPosition) then
  begin
    Exit;
  end;
  mEnvironment := Default(TEditingClassEnvironment);
  if Assigned(FSettings.ClassEnvironmentFor) then
  begin
    mEnvironment := FSettings.ClassEnvironmentFor(ASite.Uri);
  end;
  mIndex := ASite.Index;
  if mIndex = nil then
  begin
    mIndex := mEnvironment.Index;
  end;
  if mIndex = nil then
  begin
    Exit;
  end;
  // Dieselbe Quelle wie die Vervollständigung: Einträge und Typ entstehen nur einmal.
  mResolver := TNameResolver.Create(mIndex, mEnvironment.EnsureUnit);
  mRequest := nil;
  try
    mRequest := TCompletionRequest.Create(ASite.Text, TDocumentUris.ToPath(ASite.Uri), mPosition);
    mRequest.Uri := ASite.Uri;
    mRequest.Tree := mTree;
    mRequest.Resolver := mResolver;
    mRequest.Index := mIndex;
    mRequest.SourceOf := mEnvironment.SourceOf;
    mRequest.InlineVar := ASite.Refactoring.InlineVar and
      TLanguageFeatures.IsAvailable(TLanguageFeature.InlineVariable, mEnvironment.DelphiVersion);
    TEditingDeclareCompletion.Actions(mRequest, Result);
  finally
    mRequest.Free;
    mResolver.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Providers.CodeActions', cTexts);

end.
