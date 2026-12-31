/// <summary>„Interface aus Klasse herauslösen“ über das Protokoll: Code-Aktion mit wählbaren Methoden und Befehle
/// dazu.</summary>
/// <remarks>
/// „Interface aus Klasse herauslösen“ über das Protokoll (#664):
///   - Code-Aktion „Interface aus TFoo herauslösen …“ auf der Kopfzeile einer
///     Klasse mit wählbaren Mitgliedern, nur mit refactoring.extractInterface.
///     Sie trägt den Client-Befehl atlas.extractInterface mit [uri, position];
///     das Plugin holt die Kandidaten, zeigt den Dialog und dann die Vorschau.
///   - atlas.server.extractInterface.prepare [uri, position]: Klasse,
///     vorgeschlagener Name, Kandidaten (id, name, kind, display, visibility,
///     checked, enabled, reason), Hinweise und die Units des Projekts als Ziele.
///   - atlas.server.extractInterface [uri, position, {name, unit, members}]:
///     WorkspaceEdit mit Änderungsanmerkung für die Vorschau. unit leer oder
///     der eigene Name: dieselbe Unit. Eine Unit des Projekts bzw. des Index
///     erhält das Interface vor ihrer implementation und die Units der Typen
///     in den Signaturen in ihr uses; sonst entsteht eine neue Unit neben der
///     Klasse (und kommt ins Projekt). Die Unit der Klasse erhält die Ziel-Unit
///     in ihr uses. Braucht das Interface einen Typ aus der Unit der Klasse,
///     die es selbst im interface einbindet, bricht Atlas ab (Kreisverweis).
/// Die Logik liegt in Editing.Internals.ExtractInterface.</remarks>
unit Editing.Internals.ExtractInterface.Protocol;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.ExtractInterface,
  Atlas.Common.Semantics.References;

type
  /// <summary>Gibt es die Datei (auf der Platte oder als offenes Dokument)?</summary>
  TExtractExists = reference to function(const AFileName: string): Boolean;

  TExtractInterfaceContext = record
    Index: ISymbolIndex;
    HasProject: Boolean;
    Project: TProjectInfo;
    ReadText: TReferenceReadText;
    Exists: TExtractExists;
    /// <summary>GUID für das Interface; leer = neue GUID.</summary>
    Guid: string;
    /// <summary>Auflöser für Execute; gehört dem Aufrufer. Prepare braucht ihn nicht.</summary>
    Resolver: TNameResolver;
  end;

  TExtractInterfaceProtocol = class
  public const
    cClientCommand = 'atlas.extractInterface';
    cPrepareCommand = 'atlas.server.extractInterface.prepare';
    cApplyCommand = 'atlas.server.extractInterface';
    cAnnotationId = 'extractInterface';
  public
    /// <summary>Die Code-Aktion an APosition, wenn eingeschaltet und die Klasse dort wählbare Mitglieder hat;
    /// sonst nil. Der Aufrufer übernimmt die Objekte.</summary>
    class function Actions(AEnabled: Boolean; ATree: TSyntaxTree; const AText, AUri: string;
      const APosition: TTextPosition): TArray<TJSONObject>; static;
    /// <summary>Vorfahren über Baum und Index (für TExtractInterface.Supports).</summary>
    class function AncestorsLookup(ATree: TSyntaxTree; const AIndex: ISymbolIndex): TClassAncestorsLookup; static;
    /// <summary>Antwort auf prepare; EJsonRpcError ohne Klasse oder Kandidaten. Der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function Prepare(ATree: TSyntaxTree; const AText: string; const APosition: TTextPosition;
      const AContext: TExtractInterfaceContext): TJSONObject; static;
    /// <summary>{"edit": WorkspaceEdit, "warnings": [...], "file": URI der Ziel-Unit, "name": Interface};
    /// EJsonRpcError bei ungültiger Anfrage. Der Aufrufer übernimmt das Objekt.</summary>
    class function Execute(ATree: TSyntaxTree; const AFileName, AText: string; const APosition: TTextPosition;
      ARequest: TJSONValue; const AContext: TExtractInterfaceContext): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.ClassLayout.Edits,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Documents.TextChanges,
  Editing.Internals.MoveClass,
  Atlas.Common.JsonRpc.Positions,
  Editing.Internals.MoveClass.Protocol,
  Editing.Internals.WorkspaceChanges,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.TypeKinds;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TExtractInterfaceProtocolText = (ExtractInterface, ExtractInterfaceFrom, RequestWithNameUnitAnd, AfterTheChangeNoLonger,
    IsNotAValidUnit, ComesFromWhichWouldHave, CannotBeRead, TheNameIsAlreadyTaken, HasNoInterfacePart,
    AlreadyExistsButDoesNot, WithMethodsFiles, ExtractInterface2);

const
  cTexts: array[TExtractInterfaceProtocolText] of TAtlasText = (
    (De: 'Interface herauslösen: '; En: 'Extract interface: '),
    (De: 'Interface aus %s herauslösen …'; En: 'Extract interface from %s …'),
    (De: 'Anfrage mit name, unit und members fehlt'; En: 'Request with name, unit and members missing'),
    (De: 'Nach der Änderung parst %s nicht mehr fehlerfrei (Zeile %d: %s).';
     En: 'After the change %s no longer parses without errors (line %d: %s).'),
    (De: '"%s" ist kein gültiger Unit-Name.'; En: '"%s" is not a valid unit name.'),
    (De: '%s stammt aus %s, die %s im interface einbinden müsste (Kreisverweis). Das Interface bitte in derselben ' +
      'Unit anlegen.';
     En: '%s comes from %s, which would have to use %s in the interface (circular reference). Please create the ' +
      'interface in the same unit.'),
    (De: '%s lässt sich nicht lesen.'; En: '%s cannot be read.'),
    (De: 'Der Name %s ist in %s schon vergeben.'; En: 'The name %s is already taken in %s.'),
    (De: '%s hat keinen interface-Teil.'; En: '%s has no interface part.'),
    (De: '%s gibt es schon, gehört aber nicht zum Projekt.';
     En: '%s already exists but does not belong to the project.'),
    (De: '%s mit %d Methoden, %d Dateien'; En: '%s with %d methods, %d files'),
    (De: 'Interface herauslösen'; En: 'Extract interface'));

{$SCOPEDENUMS OFF}

function Failed(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TExtractInterfaceProtocolText.ExtractInterface].Text +
    AMessage);
end;

function VisibilityText(AVisibility: TClassVisibility): string;
begin
  Result := TClassEdits.VisibilityName(AVisibility);
end;

function MethodPointer(const AIndex: ISymbolIndex): TIsMethodPointer;
begin
  Result :=
    function(const ATypeName: string): Boolean
    begin
      Result := TResolvedTypeKinds.IsProceduralName(ATypeName, AIndex);
    end;
end;

/// <summary>Vorfahren aus dem Kopf der Klassendeklaration ADecl (TypeReference vor dem ersten Mitglied).</summary>
function TreeAncestors(ADecl: TSyntaxNode): TArray<string>;
var
  mBody: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mBody := ADecl.FindChild(TSyntaxKind.ClassType);
  mIndex := 0;
  while (mIndex < mBody.ChildCount) and (mBody[mIndex].Kind = TSyntaxKind.TypeReference) do
  begin
    Result := Result + [mBody[mIndex].Name];
    Inc(mIndex);
  end;
end;

/// <summary>Vorfahren der Klasse AClassName laut Index; False ohne Index oder Klasse.</summary>
function IndexAncestors(const AIndex: ISymbolIndex; const AClassName: string;
  out AAncestors: TArray<string>): Boolean;
var
  mLocation: TSymbolLocation;
begin
  AAncestors := nil;
  Result := False;
  if AIndex = nil then
  begin
    Exit;
  end;
  for mLocation in AIndex.FindSymbols(AClassName) do
  begin
    if (mLocation.Symbol.Kind = TIndexSymbolKind.ClassType) and (mLocation.Symbol.Container = '') then
    begin
      AAncestors := mLocation.Symbol.Ancestors;
      Exit(True);
    end;
  end;
end;

{ TExtractInterfaceProtocol }

class function TExtractInterfaceProtocol.Actions(AEnabled: Boolean; ATree: TSyntaxTree; const AText, AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mInfo: TExtractInterfaceInfo;
  mReason, mTitle: string;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  if not AEnabled or (ATree = nil) or (TExtractInterface.ClassAt(ATree, APosition.Line) = nil) then
  begin
    Exit;
  end;
  if not TExtractInterface.Prepare(TClassSource.Create(ATree, AText, APosition.Line),
    TExtractInterfaceLookups.Create(nil, nil, nil), mInfo, mReason) then
  begin
    Exit;
  end;
  mTitle := cTexts[TExtractInterfaceProtocolText.ExtractInterfaceFrom].Fmt([mInfo.ClassName]);
  mArguments := TJSONArray.Create;
  mArguments.Add(AUri);
  mArguments.AddElement(TLspPositions.PositionToJson(APosition));
  mCommand := TJSONObject.Create;
  mCommand.AddPair('title', mTitle);
  mCommand.AddPair('command', cClientCommand);
  mCommand.AddPair('arguments', mArguments);
  mAction := TJSONObject.Create;
  mAction.AddPair('title', mTitle);
  mAction.AddPair('kind', TExtractInterface.cKind);
  mAction.AddPair('command', mCommand);
  Result := [mAction];
end;

class function TExtractInterfaceProtocol.AncestorsLookup(ATree: TSyntaxTree;
  const AIndex: ISymbolIndex): TClassAncestorsLookup;
begin
  Result :=
    function(const AClassName: string; out AAncestors: TArray<string>): Boolean
    var
      mDecl: TSyntaxNode;
    begin
      mDecl := TClassLayout.DeclNamed(ATree, AClassName);
      if mDecl <> nil then
      begin
        AAncestors := TreeAncestors(mDecl);
        Exit(True);
      end;
      Result := IndexAncestors(AIndex, AClassName, AAncestors);
    end;
end;

class function TExtractInterfaceProtocol.Prepare(ATree: TSyntaxTree; const AText: string;
  const APosition: TTextPosition; const AContext: TExtractInterfaceContext): TJSONObject;
var
  mInfo: TExtractInterfaceInfo;
  mReason, mNote: string;
  mItem: TExtractCandidate;
  mList, mNotes, mUnits: TJSONArray;
  mEntry: TJSONObject;
  mProjectUnit: TProjectUnit;
begin
  if not TExtractInterface.Prepare(TClassSource.Create(ATree, AText, APosition.Line),
    TExtractInterfaceLookups.Create(AncestorsLookup(ATree, AContext.Index), nil, MethodPointer(AContext.Index)), mInfo,
    mReason) then
  begin
    raise Failed(mReason);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('className', mInfo.ClassName);
  Result.AddPair('name', mInfo.SuggestedName);
  Result.AddPair('ownUnit', TPascalUses.OwnName(ATree.Tokens));
  mList := TJSONArray.Create;
  for mItem in mInfo.Candidates do
  begin
    mEntry := TJSONObject.Create;
    mEntry.AddPair('id', TJSONNumber.Create(mItem.Id));
    mEntry.AddPair('name', mItem.Name);
    if mItem.Kind = TExtractCandidateKind.Property_ then
    begin
      mEntry.AddPair('kind', 'property');
    end
    else
    begin
      mEntry.AddPair('kind', 'method');
    end;
    mEntry.AddPair('display', mItem.Display);
    mEntry.AddPair('visibility', VisibilityText(mItem.Visibility));
    mEntry.AddPair('checked', TJSONBool.Create(mItem.Checked));
    mEntry.AddPair('enabled', TJSONBool.Create(mItem.Enabled));
    mEntry.AddPair('reason', mItem.Reason);
    mList.AddElement(mEntry);
  end;
  Result.AddPair('candidates', mList);
  mNotes := TJSONArray.Create;
  for mNote in mInfo.Notes do
  begin
    mNotes.Add(mNote);
  end;
  Result.AddPair('notes', mNotes);
  mUnits := TJSONArray.Create;
  if AContext.HasProject then
  begin
    for mProjectUnit in AContext.Project.Units do
    begin
      mUnits.Add(mProjectUnit.Name);
    end;
  end;
  Result.AddPair('units', mUnits);
end;

function ReadRequestJson(ARequest: TJSONValue; out AName, AUnit: string): TArray<Integer>;
var
  mItem: TJSONValue;
  mMembers: TJSONValue;
begin
  if not (ARequest is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TExtractInterfaceProtocolText.RequestWithNameUnitAnd].Text);
  end;
  AName := '';
  AUnit := '';
  if TJSONObject(ARequest).GetValue('name') <> nil then
  begin
    AName := Trim(TJSONObject(ARequest).GetValue('name').Value);
  end;
  if TJSONObject(ARequest).GetValue('unit') <> nil then
  begin
    AUnit := Trim(TJSONObject(ARequest).GetValue('unit').Value);
  end;
  Result := nil;
  mMembers := TJSONObject(ARequest).GetValue('members');
  if mMembers is TJSONArray then
  begin
    for mItem in TJSONArray(mMembers) do
    begin
      if mItem is TJSONNumber then
      begin
        Result := Result + [TJSONNumber(mItem).AsInt];
      end;
    end;
  end;
end;

/// <summary>Datei der Unit AUnitName aus Projekt oder Index; '' ohne.</summary>
function UnitFile(const AContext: TExtractInterfaceContext; const AUnitName: string): string;
var
  mProjectUnit: TProjectUnit;
  mUnitIndex: TUnitIndex;
begin
  if AContext.HasProject then
  begin
    for mProjectUnit in AContext.Project.Units do
    begin
      if SameText(mProjectUnit.Name, AUnitName) and (mProjectUnit.FileName <> '') then
      begin
        Exit(mProjectUnit.FileName);
      end;
    end;
  end;
  if (AContext.Index <> nil) and AContext.Index.FindUnit(AUnitName, mUnitIndex) and (mUnitIndex.FileName <> '') then
  begin
    Exit(mUnitIndex.FileName);
  end;
  Result := '';
end;

/// <summary>Höchstens so viele Syntaxfehler wie ABefore (beide Texte aus allen Zweigen, #3136); sonst EJsonRpcError
/// mit der ersten Meldung.</summary>
procedure CheckParses(const AFileName, ABefore, ANewText: string);
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  if TSyntaxTreeCache.MoreErrors(ABefore, ANewText, mDiagnostic) then
  begin
    raise Failed(cTexts[TExtractInterfaceProtocolText.AfterTheChangeNoLonger].Fmt([ExtractFileName(AFileName),
      mDiagnostic.StartPos.Line + 1, mDiagnostic.Message]));
  end;
end;

/// <summary>Units aus AUnits, die ATree noch nicht einbindet.</summary>
function MissingUses(ATree: TSyntaxTree; const AUnits: TArray<string>): TArray<string>;
var
  mUnit: string;
begin
  Result := nil;
  for mUnit in AUnits do
  begin
    if not TPascalUses.IsUsed(TPascalUses.UsedUnits(ATree.Tokens), mUnit, nil) then
    begin
      Result := Result + [mUnit];
    end;
  end;
end;

type
  /// <summary>Ein Lauf von atlas.server.extractInterface: Plan, Units der Signaturen, Änderungen je Datei.</summary>
  TInterfaceExtraction = class
  private
    FTree: TSyntaxTree;
    FFileName: string;
    FText: string;
    FPosition: TTextPosition;
    FContext: TExtractInterfaceContext;
    FRequest: TExtractInterfaceRequest;
    FUnitName: string;
    FOwnUnit: string;
    FLineBreak: string;
    FPlan: TExtractInterfacePlan;
    FNeeded: TArray<string>;
    FChanges: TWorkspaceChanges;
    FClassEdits: TArray<TTextEdit>;
    FTargetFile: string;
    FIsNew: Boolean;
    function Resolves(const AName: string): Boolean;
    procedure MakePlan;
    procedure AddNeeded(const ATypeName: string; const AMeaning: TMoveClassMeaning; var ANeedsOwn: Boolean);
    procedure CollectNeeded;
    procedure InsertIntoTarget;
    procedure PlaceInterface;
    function Answer: TJSONObject;
  public
    constructor Create(ATree: TSyntaxTree; const AFileName, AText: string; const APosition: TTextPosition;
      const AContext: TExtractInterfaceContext);
    destructor Destroy; override;
    procedure ReadRequest(ARequest: TJSONValue);
    function Run: TJSONObject;
  end;

{ TInterfaceExtraction }

constructor TInterfaceExtraction.Create(ATree: TSyntaxTree; const AFileName, AText: string;
  const APosition: TTextPosition; const AContext: TExtractInterfaceContext);
begin
  inherited Create;
  FTree := ATree;
  FFileName := AFileName;
  FText := AText;
  FPosition := APosition;
  FContext := AContext;
  FOwnUnit := TPascalUses.OwnName(ATree.Tokens);
  FLineBreak := TTextLines.LineBreakOf(AText);
  FChanges := TWorkspaceChanges.Create;
end;

destructor TInterfaceExtraction.Destroy;
begin
  FChanges.Free;
  inherited;
end;

function TInterfaceExtraction.Resolves(const AName: string): Boolean;
var
  mResolved: TResolvedSymbol;
begin
  mResolved := FContext.Resolver.ResolveChain(FTree, FFileName, [AName],
    TExtractInterface.ClassAt(FTree, FPosition.Line).StartOffset);
  Result := mResolved.Kind in [TResolvedKind.Symbol, TResolvedKind.UnitName];
end;

procedure TInterfaceExtraction.MakePlan;
var
  mSelf: TInterfaceExtraction;
  mReason: string;
begin
  mSelf := Self;
  if not TExtractInterface.Plan(TClassSource.Create(FTree, FText, FPosition.Line), FRequest,
    TExtractInterfaceLookups.Create(TExtractInterfaceProtocol.AncestorsLookup(FTree, FContext.Index),
    function(const AName: string): Boolean
    begin
      Result := mSelf.Resolves(AName);
    end, MethodPointer(FContext.Index)), FPlan, mReason) then
  begin
    raise Failed(mReason);
  end;
end;

procedure TInterfaceExtraction.AddNeeded(const ATypeName: string; const AMeaning: TMoveClassMeaning;
  var ANeedsOwn: Boolean);
begin
  if not AMeaning.Found or AMeaning.IsLocal or (AMeaning.UnitName = '') or SameText(AMeaning.UnitName, 'System') or
    SameText(AMeaning.UnitName, FUnitName) then
  begin
    Exit;
  end;
  if not SameText(AMeaning.UnitName, FOwnUnit) then
  begin
    if IndexText(AMeaning.UnitName, FNeeded) < 0 then
    begin
      FNeeded := FNeeded + [AMeaning.UnitName];
    end;
    Exit;
  end;
  if FPlan.InInterface then
  begin
    raise Failed(cTexts[TExtractInterfaceProtocolText.ComesFromWhichWouldHave].Fmt([ATypeName, FOwnUnit, FUnitName]));
  end;
  ANeedsOwn := True;
end;

procedure TInterfaceExtraction.CollectNeeded;
var
  mLookup: TMoveClassLookup;
  mTypeName: string;
  mNeedsOwn: Boolean;
begin
  // Units der Typen in den Signaturen (nur für eine andere Ziel-Unit).
  FNeeded := nil;
  if FRequest.SameUnit then
  begin
    Exit;
  end;
  mNeedsOwn := False;
  mLookup := TMoveClassProtocol.Lookup(FContext.Resolver);
  for mTypeName in FPlan.TypeNames do
  begin
    AddNeeded(mTypeName, mLookup(FTree, FFileName, [mTypeName], FPlan.ClassOffset), mNeedsOwn);
  end;
  if mNeedsOwn then
  begin
    FNeeded := FNeeded + [FOwnUnit];
  end;
end;

procedure TInterfaceExtraction.InsertIntoTarget;
var
  mTargetText, mNewText: string;
  mTargetTree: TSyntaxTree;
  mEdit: TTextEdit;
  mEdits: TArray<TTextEdit>;
  mTargetUses: TArray<string>;
begin
  if not (Assigned(FContext.ReadText) and FContext.ReadText(FTargetFile, mTargetText)) then
  begin
    raise Failed(cTexts[TExtractInterfaceProtocolText.CannotBeRead].Fmt([ExtractFileName(FTargetFile)]));
  end;
  mTargetTree := TSyntaxTreeCache.Parse(mTargetText);
  try
    if TClassLayout.DeclNamed(mTargetTree, FRequest.Name) <> nil then
    begin
      raise Failed(cTexts[TExtractInterfaceProtocolText.TheNameIsAlreadyTaken].Fmt([FRequest.Name, FUnitName]));
    end;
    if not TExtractInterface.InsertIntoUnit(mTargetTree, mTargetText, FPlan.Declaration, mEdit) then
    begin
      raise Failed(cTexts[TExtractInterfaceProtocolText.HasNoInterfacePart].Fmt([FUnitName]));
    end;
    // Fehlende uses der Ziel-Unit in einem Schritt (eine Einfügung), dann das Interface.
    mTargetUses := MissingUses(mTargetTree, FNeeded);
    mEdits := [mEdit];
    if (mTargetUses <> nil) and TPascalUsesEdits.AddUnit(mTargetTree.Tokens, 0, string.Join(', ', mTargetUses),
      TTextLines.LineBreakOf(mTargetText), mEdit) then
    begin
      mEdits := mEdits + [mEdit];
    end;
    mNewText := TTextChanges.Apply(mTargetText, mEdits);
    CheckParses(FTargetFile, mTargetText, mNewText);
    FChanges.Add(FTargetFile, TTextChanges.Diff(mTargetText, mNewText));
  finally
    mTargetTree.Free;
  end;
end;

procedure TInterfaceExtraction.PlaceInterface;
var
  mEdit: TTextEdit;
begin
  FClassEdits := FPlan.Edits;
  FTargetFile := FFileName;
  FIsNew := False;
  if FRequest.SameUnit then
  begin
    Exit;
  end;
  // Die Unit der Klasse bindet die Ziel-Unit ein (im Abschnitt der Klasse).
  if not TPascalUses.IsUsed(TPascalUses.UsedUnits(FTree.Tokens), FUnitName, nil) and
    TPascalUsesEdits.AddUnit(FTree.Tokens, FPlan.ClassOffset, FUnitName, FLineBreak, mEdit) then
  begin
    FClassEdits := FClassEdits + [mEdit];
  end;
  FTargetFile := UnitFile(FContext, FUnitName);
  FIsNew := FTargetFile = '';
  if not FIsNew then
  begin
    InsertIntoTarget;
    Exit;
  end;
  FTargetFile := TProjectPaths.Combine(TProjectPaths.DirectoryOf(FFileName), FUnitName + '.pas');
  if Assigned(FContext.Exists) and FContext.Exists(FTargetFile) then
  begin
    raise Failed(cTexts[TExtractInterfaceProtocolText.AlreadyExistsButDoesNot].Fmt([ExtractFileName(FTargetFile)]));
  end;
  FChanges.CreateFile(FTargetFile, TExtractInterface.NewUnitText(FUnitName, FPlan.Declaration, FNeeded, FLineBreak));
end;

function TInterfaceExtraction.Answer: TJSONObject;
var
  mCount: Integer;
  mDescription: string;
begin
  mCount := Length(FPlan.Methods);
  mDescription := cTexts[TExtractInterfaceProtocolText.WithMethodsFiles].Fmt([FRequest.Name, mCount, FChanges.FileCount]);
  Result := TJSONObject.Create;
  Result.AddPair('edit', FChanges.ToJson(TExtractInterfaceProtocol.cAnnotationId,
    cTexts[TExtractInterfaceProtocolText.ExtractInterface2].Text, mDescription));
  Result.AddPair('warnings', FChanges.WarningsJson);
  Result.AddPair('file', TDocumentUris.FromPath(FTargetFile));
  Result.AddPair('name', FRequest.Name);
  Result.AddPair('methods', TJSONNumber.Create(mCount));
end;

procedure TInterfaceExtraction.ReadRequest(ARequest: TJSONValue);
var
  mName: string;
begin
  FRequest := Default(TExtractInterfaceRequest);
  FRequest.Members := ReadRequestJson(ARequest, mName, FUnitName);
  FRequest.Name := mName;
  FRequest.Guid := FContext.Guid;
  if FRequest.Guid = '' then
  begin
    FRequest.Guid := TGUID.NewGuid.ToString;
  end;
  FRequest.SameUnit := (FUnitName = '') or SameText(FUnitName, FOwnUnit);
  if not FRequest.SameUnit and not IsIdentifier(StringReplace(FUnitName, '.', '_', [rfReplaceAll])) then
  begin
    raise Failed(cTexts[TExtractInterfaceProtocolText.IsNotAValidUnit].Fmt([FUnitName]));
  end;
end;

function TInterfaceExtraction.Run: TJSONObject;
var
  mWarning: string;
begin
  FContext.Resolver.PinTree(FTree, FFileName);
  try
    MakePlan;
    CollectNeeded;
  finally
    FContext.Resolver.UnpinTree;
  end;
  for mWarning in FPlan.Warnings do
  begin
    FChanges.Warn(mWarning);
  end;
  PlaceInterface;
  // Die Unit der Klasse muss weiter fehlerfrei parsen.
  CheckParses(FFileName, FText, TTextChanges.Apply(FText, FClassEdits));
  FChanges.Add(FFileName, FClassEdits);
  if FIsNew then
  begin
    FChanges.RegisterUnit(FContext.HasProject, FContext.Project, FContext.ReadText, FTargetFile, FUnitName);
  end;
  Result := Answer;
end;

class function TExtractInterfaceProtocol.Execute(ATree: TSyntaxTree; const AFileName, AText: string;
  const APosition: TTextPosition; ARequest: TJSONValue; const AContext: TExtractInterfaceContext): TJSONObject;
var
  mExtraction: TInterfaceExtraction;
begin
  mExtraction := TInterfaceExtraction.Create(ATree, AFileName, AText, APosition, AContext);
  try
    mExtraction.ReadRequest(ARequest);
    Result := mExtraction.Run;
  finally
    mExtraction.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.ExtractInterface.Protocol', cTexts);

end.
