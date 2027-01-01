/// <summary>„Klasse herauslösen“ über das Protokoll: Code-Aktion mit wählbaren Mitgliedern und Befehle zum Vorbereiten
/// und Ausführen.</summary>
/// <remarks>
/// „Klasse herauslösen“ über das Protokoll (#2151):
///   - Code-Aktion „Klasse aus TFoo herauslösen …“ auf dem Kopf und jedem
///     Mitglied einer Klasse mit wählbaren Mitgliedern, nur mit
///     refactoring.extractClass. Sie trägt den Client-Befehl atlas.extractClass
///     mit [uri, position].
///   - atlas.server.extractClass.prepare [uri, position]: Klasse, eigene Unit,
///     vorgeschlagene Namen von Klasse und Feld, Kandidaten (id, name, kind,
///     display, visibility, checked, enabled, reason, note, needs) und die
///     vorgeschlagene neue Unit (units); unit '' = dieselbe Unit.
///   - atlas.server.extractClass [uri, position, {name, field, unit, members}]:
///     WorkspaceEdit mit Änderungsanmerkung. unit leer oder der eigene Name:
///     Die neue Klasse steht über der Klasse. Sonst entsteht sie zuerst dort und
///     wandert mit „Klasse verschieben“ (#103) in die neue Unit (uses, Eintrag ins
///     Projekt). Freigabe nach refactoring.freeFieldsStyle.
///     Mit rewriteCallers (und optional accessor) schreibt der Befehl die
///     Aufrufer der von außen sichtbaren Mitglieder über die Referenzsuche auf
///     Objekt.Accessor.Name um, statt Weiterleitungen anzulegen. Hat ein
///     Mitglied eine erschlossene Stelle (#1119) oder einen Verweis außerhalb
///     von Pascal-Quelltext, bleibt es Weiterleitung, und eine Warnung nennt die
///     Stelle.
/// Die Logik liegt in Editing.Internals.ExtractClass.</remarks>
unit Editing.Internals.ExtractClass.Protocol;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References;

type
  /// <summary>Gibt es die Datei (auf der Platte oder als offenes Dokument)?</summary>
  TExtractClassExists = reference to function(const AFileName: string): Boolean;

  TExtractClassContext = record
    Index: ISymbolIndex;
    HasProject: Boolean;
    Project: TProjectInfo;
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Dateien, in denen Aufrufer umgeschrieben werden (rewriteCallers); nil = nur die eigene Unit.
    /// </summary>
    Files: TArray<string>;
    Exists: TExtractClassExists;
    /// <summary>refactoring.freeFieldsStyle.</summary>
    FreeStyle: string;
    /// <summary>Auflöser für Execute in eine neue Unit; gehört dem Aufrufer. Prepare braucht ihn nicht.</summary>
    Resolver: TNameResolver;
  end;

  TExtractClassProtocol = class
  public const
    cClientCommand = 'atlas.extractClass';
    cPrepareCommand = 'atlas.server.extractClass.prepare';
    cApplyCommand = 'atlas.server.extractClass';
    cAnnotationId = 'extractClass';
  public
    /// <summary>Die Code-Aktion an APosition, wenn die Klasse dort wählbare Mitglieder hat; sonst nil. Der
    /// Aufrufer übernimmt die Objekte.</summary>
    class function Actions(ATree: TSyntaxTree; const AText, AUri: string;
      const APosition: TTextPosition): TArray<TJSONObject>; static;
    /// <summary>Antwort auf prepare; EJsonRpcError ohne Klasse oder Kandidaten. Der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function Prepare(ATree: TSyntaxTree; const AText: string; const APosition: TTextPosition;
      const AContext: TExtractClassContext): TJSONObject; static;
    /// <summary>{"edit": WorkspaceEdit, "warnings": [...], "file": URI der Unit mit der neuen Klasse, "line":
    /// Zeile dort (0-basiert), "name", "moved", "forwarded"}; EJsonRpcError bei ungültiger Anfrage. Der Aufrufer
    /// übernimmt das Objekt.</summary>
    class function Execute(ATree: TSyntaxTree; const AFileName, AText: string; const APosition: TTextPosition;
      ARequest: TJSONValue; const AContext: TExtractClassContext): TJSONObject; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.ClassLayout.Edits,
  Atlas.Common.Pascal.Destructors,
  Editing.Internals.MemberTransfer,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Editing.Internals.ExtractClass,
  Editing.Internals.ExtractSuperclass.Protocol,
  Editing.Internals.MoveClass,
  Editing.Internals.MoveClass.Protocol,
  Editing.Internals.WorkspaceChanges,
  Atlas.Common.Semantics.References.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TExtractClassProtocolText = (Prefix, ActionTitle, NoLongerParses, RequestMissing, BadUnit, CannotMove, Unresolved,
    Description, Label_, FileExists, InProject, KeptForward);

const
  cTexts: array[TExtractClassProtocolText] of TAtlasText = (
    (De: 'Klasse herauslösen: '; En: 'Extract class: '),
    (De: 'Klasse aus %s herauslösen …'; En: 'Extract class from %s …'),
    (De: 'Nach der Änderung parst %s nicht mehr fehlerfrei (Zeile %d: %s).';
     En: 'After the change %s no longer parses without errors (line %d: %s).'),
    (De: 'Anfrage mit name, field, unit und members fehlt'; En: 'Request with name, field, unit and members missing'),
    (De: '"%s" ist kein gültiger Unit-Name.'; En: '"%s" is not a valid unit name.'),
    (De: 'Die neue Klasse lässt sich nicht in eine eigene Unit verschieben: %s';
     En: 'The new class cannot be moved into a unit of its own: %s'),
    (De: 'Unbekannte Herkunft von %s: Die neue Unit übernimmt dafür die uses der alten.';
     En: 'Unknown origin of %s: the new unit takes over the uses of the old one for it.'),
    (De: '%s mit %d Mitgliedern, %d Weiterleitungen, %d Dateien'; En: '%s with %d members, %d forwards, %d files'),
    (De: 'Klasse herauslösen'; En: 'Extract class'),
    (De: '%s gibt es schon.'; En: '%s already exists.'),
    (De: '%s steht schon im Projekt.'; En: '%s is already in the project.'),
    (De: '%s bleibt als Weiterleitung: Die Stelle %s lässt sich nicht sicher umschreiben.';
     En: '%s stays as a forward: the place %s cannot be rewritten safely.'));

{$SCOPEDENUMS OFF}

function Failed(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
    cTexts[TExtractClassProtocolText.Prefix].Text + AMessage);
end;

{ TExtractClassProtocol }

class function TExtractClassProtocol.Actions(ATree: TSyntaxTree; const AText, AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mInfo: TExtractClassInfo;
  mReason, mTitle: string;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  if (ATree = nil) or (TExtractClass.ClassAt(ATree, APosition.Line) = nil) or
    not TExtractClass.Prepare(TClassSource.Create(ATree, AText, APosition.Line), nil, mInfo, mReason) then
  begin
    Exit;
  end;
  mTitle := cTexts[TExtractClassProtocolText.ActionTitle].Fmt([mInfo.ClassName]);
  mArguments := TJSONArray.Create;
  mArguments.Add(AUri);
  mArguments.AddElement(TLspPositions.PositionToJson(APosition));
  mCommand := TJSONObject.Create;
  mCommand.AddPair('title', mTitle);
  mCommand.AddPair('command', cClientCommand);
  mCommand.AddPair('arguments', mArguments);
  mAction := TJSONObject.Create;
  mAction.AddPair('title', mTitle);
  mAction.AddPair('kind', TExtractClass.cKind);
  mAction.AddPair('command', mCommand);
  Result := [mAction];
end;

function CandidateJson(const AItem: TExtractClassCandidate): TJSONObject;
var
  mNeeds: TJSONArray;
  mNeed: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', TJSONNumber.Create(AItem.Item.Id));
  Result.AddPair('name', AItem.Item.Name);
  Result.AddPair('kind', TMemberTransfer.KindKey(AItem.Item.Kind));
  Result.AddPair('display', AItem.Item.Display);
  Result.AddPair('visibility', TClassEdits.VisibilityName(AItem.Item.Visibility));
  Result.AddPair('checked', TJSONBool.Create(AItem.Checked));
  Result.AddPair('enabled', TJSONBool.Create(AItem.Item.Enabled));
  Result.AddPair('reason', AItem.Item.Reason);
  Result.AddPair('note', AItem.Note);
  mNeeds := TJSONArray.Create;
  for mNeed in AItem.Item.Needs do
  begin
    mNeeds.AddElement(TJSONNumber.Create(mNeed));
  end;
  Result.AddPair('needs', mNeeds);
end;

class function TExtractClassProtocol.Prepare(ATree: TSyntaxTree; const AText: string;
  const APosition: TTextPosition; const AContext: TExtractClassContext): TJSONObject;
var
  mInfo: TExtractClassInfo;
  mReason: string;
  mItem: TExtractClassCandidate;
  mList, mUnits: TJSONArray;
begin
  if not TExtractClass.Prepare(TClassSource.Create(ATree, AText, APosition.Line),
    TExtractSuperclassProtocol.TypeNameInUse(ATree, AContext.Index), mInfo, mReason) then
  begin
    raise Failed(mReason);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('className', mInfo.ClassName);
  Result.AddPair('ownUnit', TPascalUses.OwnName(ATree.Tokens));
  Result.AddPair('name', mInfo.SuggestedName);
  Result.AddPair('field', mInfo.SuggestedField);
  mList := TJSONArray.Create;
  for mItem in mInfo.Candidates do
  begin
    mList.AddElement(CandidateJson(mItem));
  end;
  Result.AddPair('candidates', mList);
  mUnits := TJSONArray.Create;
  mUnits.Add(TMoveClass.DefaultUnitName(mInfo.SuggestedName));
  Result.AddPair('units', mUnits);
  Result.AddPair('unit', '');
end;

type
  /// <summary>Ein Lauf von atlas.server.extractClass: Plan, Verschieben in eine neue Unit, Antwort.</summary>
  TClassExtraction = class
  private
    FTree: TSyntaxTree;
    FFileName: string;
    FText: string;
    FPosition: TTextPosition;
    FContext: TExtractClassContext;
    FRequest: TExtractClassRequest;
    FUnitName: string;
    FPlan: TExtractClassPlan;
    FChanges: TWorkspaceChanges;
    FTargetFile: string;
    FFinalText: string;
    /// <summary>Baum und Text der eigenen Unit nach dem Umschreiben der Aufrufer; sonst FTree und FText.</summary>
    FRewrittenTree: TSyntaxTree;
    FRewrittenText: string;
    /// <summary>Einfügungen „Accessor.“ je Datei (Schlüssel klein geschrieben).</summary>
    FCallerEdits: TDictionary<string, TArray<TTextEdit>>;
    FCallerNames: TDictionary<string, string>;
    /// <summary>Token je Datei für das Umschreiben; gehört dem Lauf.</summary>
    FTokens: TDictionary<string, TArray<TPascalToken>>;
    procedure ReadRequest(ARequest: TJSONValue);
    function SearchFiles: TArray<string>;
    function TokensOf(const AFileName: string; out ATokens: TArray<TPascalToken>): Boolean;
    function NamePosition(const AMember: TClassMember; out APosition: TTextPosition): Boolean;
    function CallerEdit(ALayout: TClassLayout; const ALocation: TReferenceLocation; out ASkip: Boolean;
      out AEdit: TTextEdit): Boolean;
    procedure CollectCallers(ALayout: TClassLayout; AId: Integer);
    procedure RewriteCallers;
    procedure RefuseExisting;
    procedure MoveOut;
    procedure CheckResult;
    function Answer: TJSONObject;
  public
    constructor Create(ATree: TSyntaxTree; const AFileName, AText: string; const APosition: TTextPosition;
      const AContext: TExtractClassContext);
    destructor Destroy; override;
    function Run(ARequest: TJSONValue): TJSONObject;
  end;

constructor TClassExtraction.Create(ATree: TSyntaxTree; const AFileName, AText: string;
  const APosition: TTextPosition; const AContext: TExtractClassContext);
begin
  inherited Create;
  FTree := ATree;
  FFileName := AFileName;
  FText := AText;
  FPosition := APosition;
  FContext := AContext;
  FTargetFile := AFileName;
  FChanges := TWorkspaceChanges.Create;
  FCallerEdits := TDictionary<string, TArray<TTextEdit>>.Create;
  FCallerNames := TDictionary<string, string>.Create;
  FTokens := TDictionary<string, TArray<TPascalToken>>.Create;
end;

destructor TClassExtraction.Destroy;
begin
  FRewrittenTree.Free;
  FTokens.Free;
  FCallerNames.Free;
  FCallerEdits.Free;
  FChanges.Free;
  inherited;
end;

procedure TClassExtraction.ReadRequest(ARequest: TJSONValue);
var
  mBody: TJSONObject;
begin
  if not (ARequest is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TExtractClassProtocolText.RequestMissing].Text);
  end;
  mBody := TJSONObject(ARequest);
  FRequest := Default(TExtractClassRequest);
  FRequest.Name := TJsonRead.TrimmedText(mBody, 'name');
  FRequest.Field := TJsonRead.TrimmedText(mBody, 'field');
  FRequest.Members := TJsonRead.Ints(mBody, 'members');
  FRequest.FreeStyle := TPascalDestructors.StyleOf(FContext.FreeStyle);
  FRequest.RewriteCallers := TJsonRead.Flag(mBody, 'rewriteCallers');
  FRequest.Accessor := TJsonRead.TrimmedText(mBody, 'accessor');
  FUnitName := TJsonRead.TrimmedText(mBody, 'unit');
  FRequest.SameUnit := (FUnitName = '') or SameText(FUnitName, TPascalUses.OwnName(FTree.Tokens));
  if not FRequest.SameUnit and not IsIdentifier(StringReplace(FUnitName, '.', '_', [rfReplaceAll])) then
  begin
    raise Failed(cTexts[TExtractClassProtocolText.BadUnit].Fmt([FUnitName]));
  end;
end;

function TClassExtraction.SearchFiles: TArray<string>;
begin
  Result := FContext.Files;
  if Result = nil then
  begin
    Result := TArray<string>.Create(FFileName);
  end;
end;

function TClassExtraction.TokensOf(const AFileName: string; out ATokens: TArray<TPascalToken>): Boolean;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  if TPathKeys.Same(AFileName, FFileName) then
  begin
    ATokens := FTree.Tokens;
    Exit(True);
  end;
  if FTokens.TryGetValue(TPathKeys.KeyOf(AFileName), ATokens) then
  begin
    Exit(True);
  end;
  Result := MatchText(ExtractFileExt(AFileName), ['.pas', '.dpr', '.dpk', '.inc']) and Assigned(FContext.ReadText) and
    FContext.ReadText(AFileName, mText);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    ATokens := mTree.Tokens;
  finally
    mTree.Free;
  end;
  FTokens.Add(TPathKeys.KeyOf(AFileName), ATokens);
end;

/// <summary>Beginnt AToken in der Deklaration von AMember (ab ihrem Knoten bis zur letzten Zeile)?</summary>
function InDeclaration(const AToken: TPascalToken; const AMember: TClassMember): Boolean;
begin
  if AToken.StartPos.Line = AMember.Node.StartPos.Line then
  begin
    Result := AToken.StartPos.Character >= AMember.Node.StartPos.Character;
  end
  else
  begin
    Result := (AToken.StartPos.Line > AMember.Node.StartPos.Line) and (AToken.StartPos.Line <= AMember.LastLine);
  end;
end;

function TClassExtraction.NamePosition(const AMember: TClassMember; out APosition: TTextPosition): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in FTree.Tokens do
  begin
    if InDeclaration(mToken, AMember) and (mToken.Kind = TPascalTokenKind.Identifier) and
      SameText(mToken.Text, AMember.Name) then
    begin
      APosition := mToken.StartPos;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtraction.CallerEdit(ALayout: TClassLayout; const ALocation: TReferenceLocation; out ASkip: Boolean;
  out AEdit: TTextEdit): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mCursor: TTokenCursor;
  mIndex, mQualifier: Integer;
  mDotted: Boolean;
  mQualifierText: string;
begin
  ASkip := False;
  AEdit := TTextEdit.Create(TTextRange.Create(ALocation.Range.StartPos, ALocation.Range.StartPos),
    FRequest.Accessor + '.');
  mIndex := -1;
  if TokensOf(ALocation.FileName, mTokens) then
  begin
    mIndex := IdentifierAt(mTokens, ALocation.Range.StartPos);
  end;
  if mIndex < 0 then
  begin
    Exit(False);
  end;
  mCursor := TTokenCursor.Create(mTokens);
  mDotted := mCursor.Is_(mCursor.PreviousCode(mIndex), '.');
  mQualifier := QualifierAt(mTokens, ALocation.Range.StartPos);
  mQualifierText := '';
  if mQualifier >= 0 then
  begin
    mQualifierText := mTokens[mQualifier].Text;
  end;
  // Kopf des Rumpfs (TKunde.Name) und Zugriffe der Klasse auf sich selbst schreibt der Plan um.
  ASkip := SameText(mQualifierText, ALayout.Name) or (TPathKeys.Same(ALocation.FileName, FFileName) and
    TMemberTransfer.InsideClass(ALayout, ALocation.Range.StartPos.Line) and
    (not mDotted or SameText(mQualifierText, 'Self')));
  Result := ALocation.Confidence.IsSure;
end;

procedure TClassExtraction.CollectCallers(ALayout: TClassLayout; AId: Integer);
var
  mPosition: TTextPosition;
  mSettings: TReferenceSettings;
  mLocation: TReferenceLocation;
  mEdit: TTextEdit;
  mSkip: Boolean;
  mFound: TArray<TReferenceLocation>;
  mEdits: TArray<TTextEdit>;
  mKey: string;
begin
  if not NamePosition(ALayout.Members[AId], mPosition) then
  begin
    Exit;
  end;
  mSettings := TReferenceSettings.Default;
  mSettings.Inferred := True;
  mFound := TReferences.Find(FContext.Resolver, FContext.Index, FTree, TReferenceSearch.Create(FFileName, mPosition,
    False, SearchFiles, FContext.ReadText, FContext.SourceOf), mSettings, nil);
  // Erst prüfen, dann übernehmen: Eine unsichere Stelle lässt das ganze Mitglied als Weiterleitung.
  for mLocation in mFound do
  begin
    if not CallerEdit(ALayout, mLocation, mSkip, mEdit) and not mSkip then
    begin
      FRequest.Keep := FRequest.Keep + [ALayout.Members[AId].Name];
      FChanges.Warn(cTexts[TExtractClassProtocolText.KeptForward].Fmt([ALayout.Members[AId].Name,
        Format('%s:%d', [ExtractFileName(mLocation.FileName), mLocation.Range.StartPos.Line + 1])]));
      Exit;
    end;
  end;
  for mLocation in mFound do
  begin
    if CallerEdit(ALayout, mLocation, mSkip, mEdit) and not mSkip then
    begin
      mKey := TPathKeys.KeyOf(mLocation.FileName);
      if not FCallerEdits.TryGetValue(mKey, mEdits) then
      begin
        mEdits := nil;
      end;
      FCallerEdits.AddOrSetValue(mKey, mEdits + [mEdit]);
      FCallerNames.AddOrSetValue(mKey, mLocation.FileName);
    end;
  end;
end;

procedure TClassExtraction.RewriteCallers;
var
  mClass: TSyntaxNode;
  mLayout: TClassLayout;
  mId: Integer;
  mKey: string;
  mEdits: TArray<TTextEdit>;
begin
  FRewrittenText := FText;
  mClass := TExtractClass.ClassAt(FTree, FPosition.Line);
  if (mClass = nil) or (FContext.Resolver = nil) then
  begin
    Exit;
  end;
  if FRequest.Accessor = '' then
  begin
    FRequest.Accessor := TExtractClass.AccessorOf(FRequest.Field);
  end;
  mLayout := TClassLayout.Read(FTree, FText, mClass);
  try
    for mId in TExtractClass.SeenOutside(mLayout, FRequest.Members) do
    begin
      CollectCallers(mLayout, mId);
    end;
  finally
    mLayout.Free;
  end;
  for mKey in FCallerEdits.Keys do
  begin
    mEdits := FCallerEdits[mKey];
    if TPathKeys.Same(FCallerNames[mKey], FFileName) then
    begin
      FRewrittenText := TTextChanges.Apply(FText, mEdits);
    end
    else
    begin
      FChanges.Add(FCallerNames[mKey], mEdits);
    end;
  end;
  if FRewrittenText <> FText then
  begin
    FRewrittenTree := TSyntaxTreeCache.Parse(FRewrittenText);
  end;
end;

procedure TClassExtraction.RefuseExisting;
var
  mUnit: TProjectUnit;
begin
  if Assigned(FContext.Exists) and FContext.Exists(FTargetFile) then
  begin
    raise Failed(cTexts[TExtractClassProtocolText.FileExists].Fmt([ExtractFileName(FTargetFile)]));
  end;
  if FContext.HasProject then
  begin
    for mUnit in FContext.Project.Units do
    begin
      if SameText(mUnit.Name, FUnitName) then
      begin
        raise Failed(cTexts[TExtractClassProtocolText.InProject].Fmt([FUnitName]));
      end;
    end;
  end;
end;

procedure TClassExtraction.MoveOut;
var
  mTree: TSyntaxTree;
  mMove: TMoveClassPlan;
  mReason: string;
  mPlanned: Boolean;
begin
  // Die neue Klasse steht jetzt über der Klasse; „Klasse verschieben“ bringt sie in die neue Unit.
  FTargetFile := TProjectPaths.Combine(TProjectPaths.DirectoryOf(FFileName), FUnitName + '.pas');
  RefuseExisting;
  mTree := TSyntaxTreeCache.Parse(FPlan.Text);
  try
    FContext.Resolver.PinTree(mTree, FFileName);
    try
      mPlanned := TMoveClass.Plan(TMoveClassSource.Create(FFileName, FPlan.Text, mTree),
        TTextPosition.Create(FPlan.NewLine, 0), FUnitName, TMoveClassProtocol.Lookup(FContext.Resolver), mMove,
        mReason);
    finally
      FContext.Resolver.UnpinTree;
    end;
  finally
    mTree.Free;
  end;
  if not mPlanned then
  begin
    raise Failed(cTexts[TExtractClassProtocolText.CannotMove].Fmt([mReason]));
  end;
  FFinalText := TTextChanges.Apply(FPlan.Text, mMove.OriginEdits);
  FChanges.CreateFile(FTargetFile, mMove.Text);
  if mMove.Unresolved <> nil then
  begin
    FChanges.Warn(cTexts[TExtractClassProtocolText.Unresolved].Fmt([string.Join(', ', mMove.Unresolved)]));
  end;
end;

procedure TClassExtraction.CheckResult;
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  // Vorher und nachher aus allen Zweigen (#3136): FTree ist bei geöffneten Dateien der aktive Baum.
  if TSyntaxTreeCache.MoreErrors(FText, FFinalText, mDiagnostic) then
  begin
    raise Failed(cTexts[TExtractClassProtocolText.NoLongerParses].Fmt([ExtractFileName(FFileName),
      mDiagnostic.StartPos.Line + 1, mDiagnostic.Message]));
  end;
end;

function TClassExtraction.Answer: TJSONObject;
var
  mLine: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('edit', FChanges.ToJson(TExtractClassProtocol.cAnnotationId,
    cTexts[TExtractClassProtocolText.Label_].Text, cTexts[TExtractClassProtocolText.Description].Fmt([FPlan.NewName,
    Length(FPlan.Moved), Length(FPlan.Forwarded), FChanges.FileCount])));
  Result.AddPair('warnings', FChanges.WarningsJson);
  Result.AddPair('file', TDocumentUris.FromPath(FTargetFile));
  // Zeile der neuen Klasse in derselben Unit; in der neuen Unit vom Anfang an.
  mLine := 0;
  if FRequest.SameUnit then
  begin
    mLine := FPlan.NewLine;
  end;
  Result.AddPair('line', TJSONNumber.Create(mLine));
  Result.AddPair('name', FPlan.NewName);
  Result.AddPair('moved', TJSONNumber.Create(Length(FPlan.Moved)));
  Result.AddPair('forwarded', TJSONNumber.Create(Length(FPlan.Forwarded)));
  Result.AddPair('accessor', FPlan.Accessor);
end;

function TClassExtraction.Run(ARequest: TJSONValue): TJSONObject;
var
  mReason, mWarning: string;
  mTree: TSyntaxTree;
begin
  ReadRequest(ARequest);
  FRewrittenText := FText;
  mTree := FTree;
  if FRequest.RewriteCallers then
  begin
    RewriteCallers;
    if FRewrittenTree <> nil then
    begin
      mTree := FRewrittenTree;
    end;
  end;
  if not TExtractClass.Plan(TClassSource.Create(mTree, FRewrittenText, FPosition.Line), FRequest,
    TExtractSuperclassProtocol.TypeNameInUse(mTree, FContext.Index), FPlan, mReason) then
  begin
    raise Failed(mReason);
  end;
  for mWarning in FPlan.Warnings do
  begin
    FChanges.Warn(mWarning);
  end;
  FFinalText := FPlan.Text;
  if not FRequest.SameUnit then
  begin
    MoveOut;
  end;
  CheckResult;
  FChanges.Add(FFileName, TTextChanges.Diff(FText, FFinalText));
  if not FRequest.SameUnit then
  begin
    FChanges.RegisterUnit(FContext.HasProject, FContext.Project, FContext.ReadText, FTargetFile, FUnitName);
  end;
  Result := Answer;
end;

class function TExtractClassProtocol.Execute(ATree: TSyntaxTree; const AFileName, AText: string;
  const APosition: TTextPosition; ARequest: TJSONValue; const AContext: TExtractClassContext): TJSONObject;
var
  mRun: TClassExtraction;
begin
  mRun := TClassExtraction.Create(ATree, AFileName, AText, APosition, AContext);
  try
    Result := mRun.Run(ARequest);
  finally
    mRun.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.ExtractClass.Protocol', cTexts);

end.
