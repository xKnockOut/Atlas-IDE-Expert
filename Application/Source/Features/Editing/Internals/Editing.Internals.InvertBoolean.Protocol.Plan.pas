/// <summary>„Boolean umkehren“ über das Protokoll: der ganze Plan – Properties samt Formularen und die Änderungen aller
/// Dateien.</summary>
/// <remarks>
/// „Boolean umkehren“ über das Protokoll (#715): der ganze Plan – Properties samt Formularen, Apply
/// und die documentChanges aller Dateien (#3096: aus Editing.Internals.InvertBoolean.Protocol gelöst).</remarks>
unit Editing.Internals.InvertBoolean.Protocol.Plan;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.InvertBoolean.Protocol.Shared,
  Editing.Internals.InvertBoolean.Protocol.Places;

type
  /// <summary>Token hinter read, write und default einer Property; -1 ohne.</summary>
  TPropertyClauses = record
    Reader: Integer;
    Writer: Integer;
    Default_: Integer;
  end;

  /// <summary>Sammelt die Stellen je Datei.</summary>
  TInvertPlan = class(TInvertPlanPlaces)
  public
    /// <summary>Nimmt die Property mit Verweisen, Lese- und Schreibzugriff und Formularen auf.</summary>
    procedure AddProperty(const ASymbol: TResolvedSymbol; const ANewName: string);
    /// <summary>Nimmt den Lesezugriff AReader der Property auf, wenn er ein Mitglied von AContainer ist.</summary>
    procedure AddReader(AUnit: TSourceFile; const AContainer: string; AReader: Integer);
    /// <summary>Nimmt den Schreibzugriff der Property aus AClauses auf, wenn er ein Mitglied von AContainer
    /// ist.</summary>
    procedure AddWriter(AUnit: TSourceFile; const AContainer: string; const AClauses: TPropertyClauses);
    /// <summary>Benennt die published-Property in den Formularen um, wenn der Kontext es erlaubt; sonst eine
    /// Warnung.</summary>
    procedure AddPublished(const ASymbol: TResolvedSymbol; const ANewName: string);
    /// <summary>Sucht in allen Formularen des Projekts nach Komponenten der Klasse AClassName und ihren
    /// Nachfahren.</summary>
    procedure AddForms(const AClassName, AOld, ANew: string);
    /// <summary>Ändert AOld in ANew im Formular AForm für Komponenten der Klassen AClasses; jedes Formular nur
    /// einmal.</summary>
    procedure AddForm(const AForm: string; const AClasses: TArray<string>; const AOld, ANew: string);
    /// <summary>Stellen für ASymbol unter dem neuen Namen ANewName sammeln.</summary>
    procedure Apply(const ASymbol: TResolvedSymbol; const ANewName: string);
    /// <summary>Änderungen und Rückbau-Prüfung der Unit AFileName.</summary>
    function UnitEdits(const AFileName: string): TArray<TTextEdit>;
    /// <summary>documentChanges aller Dateien. Der Aufrufer übernimmt das Objekt.</summary>
    function DocumentChanges(out APlaces, AFiles: Integer): TJSONArray;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  System.StrUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.TextChanges,
  Editing.Internals.InvertBoolean,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.TokenCursor;

function EditsJson(const AUri: string; const AEdits: TArray<TTextEdit>): TJSONObject;
var
  mDocument, mItem: TJSONObject;
  mItems: TJSONArray;
  mEdit: TTextEdit;
begin
  mDocument := TJSONObject.Create;
  mDocument.AddPair('uri', AUri);
  mDocument.AddPair('version', TJSONNull.Create);
  mItems := TJSONArray.Create;
  for mEdit in AEdits do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('range', TLspPositions.RangeToJson(mEdit.Range));
    mItem.AddPair('newText', mEdit.NewText);
    mItem.AddPair('annotationId', cInvertBooleanAnnotationId);
    mItems.AddElement(mItem);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('textDocument', mDocument);
  Result.AddPair('edits', mItems);
end;

/// <summary>Klauseln der Property ADecl ab dem Namen ANameToken.</summary>
function PropertyClauses(const ATokens: TArray<TPascalToken>; ADecl: TSyntaxNode; ANameToken: Integer):
  TPropertyClauses;
var
  mIndex, mNext: Integer;
begin
  Result.Reader := -1;
  Result.Writer := -1;
  Result.Default_ := -1;
  mIndex := ANameToken + 1;
  while (mIndex <= High(ATokens)) and (ATokens[mIndex].Offset < ADecl.EndOffset) do
  begin
    mNext := FollowingCode(ATokens, mIndex);
    if (mNext >= 0) and (ATokens[mIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) then
    begin
      case IndexText(ATokens[mIndex].Text, ['read', 'write', 'default']) of
        0:
          Result.Reader := mNext;
        1:
          Result.Writer := mNext;
        2:
          Result.Default_ := mNext;
      end;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Literal hinter default umdrehen.</summary>
procedure InvertPropertyDefault(AUnit: TSourceFile; ADefault: Integer);
var
  mTokens: TArray<TPascalToken>;
begin
  mTokens := AUnit.Tree.Tokens;
  if (ADefault >= 0) and (TInvertBoolean.NegateLiteral(mTokens[ADefault].Text) <> '') then
  begin
    AUnit.Extra := AUnit.Extra + [TTextEdit.Create(TTextRange.Create(mTokens[ADefault].StartPos,
      mTokens[ADefault].EndPos), TInvertBoolean.NegateLiteral(mTokens[ADefault].Text))];
  end;
end;

procedure TInvertPlan.AddProperty(const ASymbol: TResolvedSymbol; const ANewName: string);
var
  mUnit: TSourceFile;
  mDecl: TSyntaxNode;
  mToken: Integer;
  mClauses: TPropertyClauses;
begin
  AddReferences(ASymbol.FileName, ASymbol.SelectionRange.StartPos, ANewName, True, False);
  mUnit := Source(ASymbol.FileName);
  mDecl := PropertyDecl(mUnit, ASymbol, mToken);
  mClauses := PropertyClauses(mUnit.Tree.Tokens, mDecl, mToken);
  InvertPropertyDefault(mUnit, mClauses.Default_);
  // Die Klauseln "read FX" und "write SetX" findet die Referenzsuche nicht; sie werden hier umbenannt.
  AddReader(mUnit, ASymbol.Container, mClauses.Reader);
  AddWriter(mUnit, ASymbol.Container, mClauses);
  if ASymbol.Visibility = TIndexVisibility.Published then
  begin
    AddPublished(ASymbol, ANewName);
  end;
end;

procedure TInvertPlan.AddReader(AUnit: TSourceFile; const AContainer: string; AReader: Integer);
var
  mAccessor: TResolvedSymbol;
  mTokens: TArray<TPascalToken>;
begin
  mTokens := AUnit.Tree.Tokens;
  if (AReader < 0) or not Member(AUnit.FileName, AContainer, mTokens[AReader].Text, mAccessor) then
  begin
    Exit;
  end;
  if mAccessor.SymbolKind = TIndexSymbolKind.Field then
  begin
    AddVariable(mAccessor, Suggest(mAccessor.Name), False);
  end
  else
  begin
    AddFunction(mAccessor.FileName, mAccessor.SelectionRange.StartPos, Suggest(mAccessor.Name), False);
  end;
  AUnit.Targets.AddName(mTokens[AReader].Offset, Suggest(mAccessor.Name), True);
end;

/// <summary>Die Klasse und alle Nachfahren: Formulare speichern Objekte unter ihrem eigenen Typ.</summary>
function ClassFamily(const AIndex: ISymbolIndex; const AClassName: string): TArray<string>;
var
  mQueue: TArray<string>;
  mCurrent: string;
  mLocation: TSymbolLocation;
begin
  Result := [AClassName];
  mQueue := [AClassName];
  while (mQueue <> nil) and (AIndex <> nil) do
  begin
    mCurrent := mQueue[0];
    Delete(mQueue, 0, 1);
    for mLocation in AIndex.Descendants(mCurrent) do
    begin
      if IndexText(mLocation.Symbol.Name, Result) < 0 then
      begin
        Result := Result + [mLocation.Symbol.Name];
        mQueue := mQueue + [mLocation.Symbol.Name];
      end;
    end;
  end;
end;

procedure TInvertPlan.AddForms(const AClassName, AOld, ANew: string);
var
  mClasses: TArray<string>;
  mFileName, mExtension: string;
begin
  mClasses := ClassFamily(FContext.Index, AClassName);
  for mFileName in FContext.Files do
  begin
    for mExtension in cFormExtensions do
    begin
      AddForm(ChangeFileExt(mFileName, mExtension), mClasses, AOld, ANew);
    end;
  end;
end;

procedure TInvertPlan.AddWriter(AUnit: TSourceFile; const AContainer: string; const AClauses: TPropertyClauses);
var
  mAccessor: TResolvedSymbol;
  mTokens: TArray<TPascalToken>;
begin
  mTokens := AUnit.Tree.Tokens;
  if (AClauses.Writer < 0) or not Member(AUnit.FileName, AContainer, mTokens[AClauses.Writer].Text, mAccessor) then
  begin
    Exit;
  end;
  if mAccessor.SymbolKind = TIndexSymbolKind.Method then
  begin
    AddSetter(mAccessor.FileName, mAccessor.SelectionRange.StartPos, Suggest(mAccessor.Name));
  end
  else if (AClauses.Reader < 0) or not SameText(mTokens[AClauses.Writer].Text, mTokens[AClauses.Reader].Text) then
  begin
    AddVariable(mAccessor, Suggest(mAccessor.Name), False);
  end;
  AUnit.Targets.AddName(mTokens[AClauses.Writer].Offset, Suggest(mAccessor.Name),
    mAccessor.SymbolKind <> TIndexSymbolKind.Method);
end;

procedure TInvertPlan.AddPublished(const ASymbol: TResolvedSymbol; const ANewName: string);
begin
  if FContext.IncludeDfm then
  begin
    AddForms(ASymbol.Container, ASymbol.Name, ANewName);
  end
  else
  begin
    Warn(cTexts[TInvertBooleanProtocolText.IsPublishedFormsStillStore].Fmt([ASymbol.Name, ASymbol.Name]));
  end;
  Warn(cTexts[TInvertBooleanProtocolText.IsPublishedFormsOutsideThe].Fmt([ASymbol.Name]));
end;

procedure TInvertPlan.AddForm(const AForm: string; const AClasses: TArray<string>; const AOld, ANew: string);
var
  mText: string;
  mEdits: TArray<TTextEdit>;
  mFound: TArray<TInvertWarning>;
  mWarning: TInvertWarning;
begin
  if FForms.ContainsKey(TPathKeys.KeyOf(AForm)) or not Assigned(FContext.ReadText) or
    not FContext.ReadText(AForm, mText) or not ContainsText(mText, AOld) then
  begin
    Exit;
  end;
  if TFileEncoding.IsBinaryFormFile(AForm) then
  begin
    Warn(cTexts[TInvertBooleanProtocolText.IsStoredAsBinaryAnd].Fmt([ExtractFileName(AForm)]));
    Exit;
  end;
  mEdits := TInvertBoolean.DfmEdits(mText, AClasses, AOld, ANew, mFound);
  for mWarning in mFound do
  begin
    Warn(cTexts[TInvertBooleanProtocolText.Line2].Fmt([ExtractFileName(AForm), mWarning.Position.Line + 1, mWarning.Text]));
  end;
  if mEdits <> nil then
  begin
    FForms.Add(TPathKeys.KeyOf(AForm), mEdits);
    FormOrder.Add(AForm);
  end;
end;

procedure TInvertPlan.Apply(const ASymbol: TResolvedSymbol; const ANewName: string);
begin
  if ASymbol.IsParameter then
  begin
    AddParameter(ASymbol, ANewName);
  end
  else
    case ASymbol.SymbolKind of
      TIndexSymbolKind.Property_:
        AddProperty(ASymbol, ANewName);
      TIndexSymbolKind.Method, TIndexSymbolKind.Routine:
        AddFunction(ASymbol.FileName, ASymbol.SelectionRange.StartPos, ANewName, True);
    else
      AddVariable(ASymbol, ANewName, True);
    end;
  if ASymbol.Kind <> TResolvedKind.Local then
  begin
    CheckStrings(ASymbol.Name);
  end;
end;

/// <summary>Fail, wenn AText mehr Syntaxfehler hat als AUnit vorher (beide aus allen Zweigen, #3136).</summary>
procedure CheckParses(AUnit: TSourceFile; const AText: string);
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  if TSyntaxTreeCache.MoreErrors(AUnit.Text, AText, mDiagnostic) then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.AfterTheChangeNoLonger].Fmt([ExtractFileName(AUnit.FileName),
      mDiagnostic.StartPos.Line + 1, mDiagnostic.Message]));
  end;
end;

function TInvertPlan.UnitEdits(const AFileName: string): TArray<TTextEdit>;
var
  mUnit: TSourceFile;
  mFound: TArray<TInvertWarning>;
  mItem: TInvertWarning;
begin
  mUnit := Source(AFileName);
  Result := mUnit.Extra;
  if not mUnit.Targets.IsEmpty then
  begin
    Result := Result + TInvertBoolean.Rewrite(mUnit.Tree, mUnit.Text, mUnit.Targets, mFound);
    for mItem in mFound do
    begin
      Warn(Format('%s: %s', [Where(AFileName, mItem.Position), mItem.Text]));
    end;
  end;
  if Result <> nil then
  begin
    CheckParses(mUnit, TTextChanges.Apply(mUnit.Text, Result));
  end;
end;

function TInvertPlan.DocumentChanges(out APlaces, AFiles: Integer): TJSONArray;
var
  mName: string;
  mEdits: TArray<TTextEdit>;
begin
  APlaces := 0;
  AFiles := 0;
  Result := TJSONArray.Create;
  try
    for mName in Order do
    begin
      mEdits := UnitEdits(mName);
      if mEdits <> nil then
      begin
        Result.AddElement(EditsJson(TDocumentUris.FromPath(mName), mEdits));
        Inc(APlaces, Length(mEdits));
        Inc(AFiles);
      end;
    end;
    for mName in FormOrder do
    begin
      mEdits := FormEdits(mName);
      Result.AddElement(EditsJson(TDocumentUris.FromPath(mName), mEdits));
      Inc(APlaces, Length(mEdits));
      Inc(AFiles);
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
