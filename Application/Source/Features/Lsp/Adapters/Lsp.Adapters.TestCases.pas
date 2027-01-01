/// <summary>Befehl atlas.server.testCases (#1879): Fälle ([TestCase]) einer Testmethode als Tabelle für das Plugin und
/// ein Edit, das geänderte Zeilen zurückschreibt.</summary>
/// <remarks>
/// Befehl atlas.server.testCases [uri, zeile, zeilen?] (#1879): Fälle ([TestCase]) der Testmethode an zeile als
/// Tabelle für das Plugin, mit den Zeilen des Plugins dazu ein Edit, das sie zurückschreibt. Logik in
/// Atlas.Common.Testing.TestCaseTable; den Text (offenes Dokument vor der Platte) liefert die Shell.
///
/// Anfrage: zeile 0-basiert, irgendwo von den Attributen bis zur Deklaration der Methode. zeilen (optional):
///   [{from, name, values: [..]}], from = Index der bisherigen Zeile (behält Form, Trennzeichen, Argumente)
///   oder -1 für eine neue.
/// Antwort: null ohne [TestCase]-Methode an der Zeile, sonst
///   { uri, fixture, method, methodLine, firstLine, editable, reason,
///     columns: [{name, type, kind, enumNames}],      kind: integer, float, boolean, text, enum, unknown
///     rows: [{name, values, separator, form, line, problem, cells: [..]}],   form: classic, valuesOnly, named
///     mit zeilen zusätzlich: proposed: [{problem, cells}], edit: WorkspaceEdit {changes: {uri: [TextEdit]}} | null,
///     editReason }
/// problem und cells: Fehlertext der Zeile bzw. je Wert, '' passt.</remarks>
unit Lsp.Adapters.TestCases;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Testing.TestCases,
  Atlas.Common.Testing.TestCaseTable,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspTestCases = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.testCases';
    cKindNames: array[TDUnitXValueKind] of string = ('unknown', 'text', 'integer', 'float', 'boolean', 'enum');
    cFormNames: array[TTestCaseForm] of string = ('classic', 'valuesOnly', 'named');
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FReadText: TDocumentReadText;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Answer(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>AReadText liest geöffnete Dokumente vor der Platte.</summary>
    constructor Create(const AReadText: TDocumentReadText; const ASourceOf: TPascalSourceFunc);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Tabelle als JSON. Der Aufrufer übernimmt das Objekt.</summary>
    class function TableToJson(const AUri: string; const ATable: TTestCaseTable): TJSONObject; static;
    /// <summary>Zeilen aus der Anfrage; neue übernehmen Form und Trennzeichen der letzten Zeile.</summary>
    class function RowsFromJson(const ATable: TTestCaseTable; AArray: TJSONArray): TArray<TTestCaseRow>; static;
    /// <summary>Der Befehl; AReadText liefert den Text des Dokuments AArguments[0].</summary>
    class function Execute(const AArguments: TJSONArray; const AReadText: TDocumentReadText;
      const ASourceOf: TPascalSourceFunc): TJSONValue; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.Lines;

{$SCOPEDENUMS ON}

type
  TLspTestCasesText = (NeedsUriAndLine, NotReadable);

const
  cTexts: array[TLspTestCasesText] of TAtlasText = (
    (De: '%s braucht URI und Zeile'; En: '%s needs a URI and a line'),
    (De: '%s ist nicht lesbar'; En: '%s cannot be read'));

{$SCOPEDENUMS OFF}

/// <summary>Fehler der Zeile und je Wert.</summary>
procedure AddProblems(AObject: TJSONObject; const ATable: TTestCaseTable; const ARow: TTestCaseRow);
var
  mCells: TJSONArray;
  mIndex: Integer;
begin
  AObject.AddPair('problem', TTestCaseTables.RowProblem(ATable, ARow));
  mCells := TJSONArray.Create;
  AObject.AddPair('cells', mCells);
  for mIndex := 0 to High(ARow.Values) do
  begin
    if mIndex <= High(ATable.Columns) then
    begin
      mCells.Add(TTestCaseTables.CellProblem(ATable.Columns[mIndex], ARow.Values[mIndex], ARow.Separator));
    end
    else
    begin
      mCells.Add('');
    end;
  end;
end;

function ColumnToJson(const AColumn: TTestCaseColumn): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AColumn.Name);
  Result.AddPair('type', AColumn.TypeName);
  Result.AddPair('kind', TLspTestCases.cKindNames[AColumn.Kind]);
  Result.AddPair('enumNames', AColumn.EnumNames);
end;

function RowToJson(const ATable: TTestCaseTable; const ARow: TTestCaseRow): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', ARow.Name);
  Result.AddPair('values', TJsonBuild.Strings(ARow.Values));
  Result.AddPair('separator', ARow.Separator);
  Result.AddPair('form', TLspTestCases.cFormNames[ARow.Form]);
  Result.AddPair('line', TJSONNumber.Create(ARow.Line));
  AddProblems(Result, ATable, ARow);
end;

{ TLspTestCases }

constructor TLspTestCases.Create(const AReadText: TDocumentReadText; const ASourceOf: TPascalSourceFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FReadText := AReadText;
end;

function TLspTestCases.Answer(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Execute(AArguments, FReadText, FSourceOf);
end;

procedure TLspTestCases.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Answer);
end;

/// <summary>Werte einer Zeile der Anfrage.</summary>
function ValuesOf(AObject: TJSONObject): TArray<string>;
begin
  Result := TJsonRead.Strings(AObject, 'values');
end;

class function TLspTestCases.TableToJson(const AUri: string; const ATable: TTestCaseTable): TJSONObject;
var
  mColumns, mRows: TJSONArray;
  mColumn: TTestCaseColumn;
  mRow: TTestCaseRow;
begin
  Result := TJSONObject.Create;
  Result.AddPair('uri', AUri);
  Result.AddPair('fixture', ATable.Fixture);
  Result.AddPair('method', ATable.Method);
  Result.AddPair('methodLine', TJSONNumber.Create(ATable.MethodLine));
  Result.AddPair('firstLine', TJSONNumber.Create(ATable.FirstLine));
  Result.AddPair('editable', TJSONBool.Create(ATable.Editable));
  Result.AddPair('reason', ATable.Reason);
  mColumns := TJSONArray.Create;
  Result.AddPair('columns', mColumns);
  for mColumn in ATable.Columns do
  begin
    mColumns.AddElement(ColumnToJson(mColumn));
  end;
  mRows := TJSONArray.Create;
  Result.AddPair('rows', mRows);
  for mRow in ATable.Rows do
  begin
    mRows.AddElement(RowToJson(ATable, mRow));
  end;
end;

/// <summary>Vorschlag der Anfrage: Fehler je Zeile und das Edit bzw. warum es keins gibt.</summary>
procedure AddProposal(AResult: TJSONObject; const AUri: string; const ATable: TTestCaseTable;
  const ARows: TArray<TTestCaseRow>; const AText: string);
var
  mProposed, mEdits: TJSONArray;
  mEntry, mEdit, mChanges, mWorkspaceEdit: TJSONObject;
  mRow: TTestCaseRow;
  mTextEdit: TTextEdit;
  mReason: string;
begin
  mProposed := TJSONArray.Create;
  AResult.AddPair('proposed', mProposed);
  for mRow in ARows do
  begin
    mEntry := TJSONObject.Create;
    mProposed.AddElement(mEntry);
    AddProblems(mEntry, ATable, mRow);
  end;
  if TTestCaseTables.Write(ATable, ARows, TTextLines.LineBreakOf(AText), mTextEdit, mReason) then
  begin
    mEdit := TJSONObject.Create;
    mEdit.AddPair('range', TLspPositions.RangeToJson(mTextEdit.Range));
    mEdit.AddPair('newText', mTextEdit.NewText);
    mEdits := TJSONArray.Create;
    mEdits.AddElement(mEdit);
    mChanges := TJSONObject.Create;
    mChanges.AddPair(AUri, mEdits);
    mWorkspaceEdit := TJSONObject.Create;
    mWorkspaceEdit.AddPair('changes', mChanges);
    AResult.AddPair('edit', mWorkspaceEdit);
  end
  else
  begin
    AResult.AddPair('edit', TJSONNull.Create);
  end;
  AResult.AddPair('editReason', mReason);
end;

class function TLspTestCases.RowsFromJson(const ATable: TTestCaseTable; AArray: TJSONArray): TArray<TTestCaseRow>;
var
  mIndex, mFrom: Integer;
  mObject: TJSONObject;
  mRow: TTestCaseRow;
  mName: string;
begin
  Result := nil;
  for mIndex := 0 to AArray.Count - 1 do
  begin
    if not (AArray.Items[mIndex] is TJSONObject) then
    begin
      Continue;
    end;
    mObject := TJSONObject(AArray.Items[mIndex]);
    if not mObject.TryGetValue<Integer>('from', mFrom) then
    begin
      mFrom := -1;
    end;
    if not mObject.TryGetValue<string>('name', mName) then
    begin
      mName := '';
    end;
    if (mFrom >= 0) and (mFrom <= High(ATable.Rows)) then
    begin
      mRow := ATable.Rows[mFrom];
      mRow.Name := mName;
      mRow.Values := ValuesOf(mObject);
    end
    else
    begin
      mRow := TTestCaseTables.NewRow(ATable, mName, ValuesOf(mObject));
    end;
    Result := Result + [mRow];
  end;
end;

class function TLspTestCases.Execute(const AArguments: TJSONArray; const AReadText: TDocumentReadText;
  const ASourceOf: TPascalSourceFunc): TJSONValue;
var
  mUri, mText: string;
  mLine: Integer;
  mTree: TSyntaxTree;
  mTable: TTestCaseTable;
  mResult: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count < 2) or not (AArguments.Items[0] is TJSONString) or
    not (AArguments.Items[1] is TJSONNumber) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TLspTestCasesText.NeedsUriAndLine].Fmt([cCommand]));
  end;
  mUri := AArguments.Items[0].Value;
  mLine := TJSONNumber(AArguments.Items[1]).AsInt;
  if not AReadText(mUri, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspTestCasesText.NotReadable].Fmt([mUri]));
  end;
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.PathOrSelf(mUri), mText, ASourceOf);
  try
    if not TTestCaseTables.Find(mTree, mText, mLine, mTable) then
    begin
      Exit(TJSONNull.Create);
    end;
    mResult := TableToJson(mUri, mTable);
    try
      if (AArguments.Count > 2) and (AArguments.Items[2] is TJSONArray) then
      begin
        AddProposal(mResult, mUri, mTable, RowsFromJson(mTable, TJSONArray(AArguments.Items[2])), mText);
      end;
    except
      mResult.Free;
      raise;
    end;
    Result := mResult;
  finally
    mTree.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.TestCases', cTexts);

end.
