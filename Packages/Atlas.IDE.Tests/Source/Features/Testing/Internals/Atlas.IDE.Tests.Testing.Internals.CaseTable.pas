/// <summary>Daten der TestCase-Tabelle ohne IDE und VCL: Antwort lesen, Zeilen bearbeiten und die Anfrage
/// bauen.</summary>
/// <remarks>
/// Daten der TestCase-Tabelle (#1879) ohne IDE und VCL: Antwort des Befehls atlas.server.testCases lesen, Zeilen
/// der Tabelle bearbeiten (Zelle setzen, Zeile anfügen, löschen, verschieben) und die Anfrage mit den Zeilen
/// bauen, auf die der Server mit Fehlern je Zelle und dem Edit antwortet.
///   Spalten der Tabelle: 0 = Name, 1..n = je Parameter ein Wert ("A: Integer"), danach „Letzter Lauf“.
///   From einer Zeile nennt die Zeile des Servers, aus der sie stammt (Form, Trennzeichen, Argumente bleiben);
///   -1 = neue Zeile.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.CaseTable;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.CaseTable;

type
  TAtlasTestCaseTables = class
  public const
    cCommand = 'atlas.server.testCases';
  public
    /// <summary>Argumente der Abfrage: [uri, zeile].</summary>
    class function RequestJson(const AUri: string; ALine: Integer): string; static;
    /// <summary>Argumente mit Zeilen: [uri, zeile, [{from, name, values}]].</summary>
    class function ProposalJson(const AUri: string; ALine: Integer;
      const ARows: TArray<TAtlasTestCaseRow>): string; static;
    /// <summary>Tabelle aus der Antwort; False bei null oder unlesbar.</summary>
    class function Parse(const AJson: string; out ATable: TAtlasTestCaseTable): Boolean; static;
    /// <summary>Fehler und Edit aus der Antwort auf ProposalJson; False bei unlesbar.</summary>
    class function ParseProposal(const AJson: string; out AProposal: TAtlasTestCaseProposal): Boolean; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json;

{ TAtlasTestCaseColumn }

{ TAtlasTestCaseRow }

{ TAtlasTestCaseTable }

{ Lesen }

function ColumnOf(AObject: TJSONObject): TAtlasTestCaseColumn;
begin
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.TypeName := TJsonRead.Text(AObject, 'type');
  Result.Kind := TJsonRead.Text(AObject, 'kind');
  Result.EnumNames := TJsonRead.Text(AObject, 'enumNames');
end;

function RowOf(AObject: TJSONObject; AIndex: Integer): TAtlasTestCaseRow;
begin
  Result.From := AIndex;
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.Values := TJsonRead.Strings(AObject, 'values');
  Result.Line := TJsonRead.IntOr(AObject, 'line', -1);
  Result.Problem := TJsonRead.Text(AObject, 'problem');
  Result.Cells := TJsonRead.Strings(AObject, 'cells');
end;

{ TAtlasTestCaseTables }

class function TAtlasTestCaseTables.RequestJson(const AUri: string; ALine: Integer): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AUri);
    mArguments.Add(ALine);
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasTestCaseTables.Parse(const AJson: string; out ATable: TAtlasTestCaseTable): Boolean;
var
  mValue: TJSONValue;
  mObject, mItem: TJSONObject;
begin
  ATable := Default(TAtlasTestCaseTable);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mObject := TJSONObject(mValue);
    ATable.Uri := TJsonRead.Text(mObject, 'uri');
    ATable.Fixture := TJsonRead.Text(mObject, 'fixture');
    ATable.Method := TJsonRead.Text(mObject, 'method');
    ATable.MethodLine := TJsonRead.IntOr(mObject, 'methodLine', -1);
    ATable.Editable := TJsonRead.FlagOr(mObject, 'editable', False);
    ATable.Reason := TJsonRead.Text(mObject, 'reason');
    for mItem in TJsonRead.Objects(mObject, 'columns') do
    begin
      ATable.Columns := ATable.Columns + [ColumnOf(mItem)];
    end;
    for mItem in TJsonRead.Objects(mObject, 'rows') do
    begin
      ATable.Rows := ATable.Rows + [RowOf(mItem, Length(ATable.Rows))];
    end;
  finally
    mValue.Free;
  end;
end;

{ Anfragen }

class function TAtlasTestCaseTables.ParseProposal(const AJson: string; out AProposal: TAtlasTestCaseProposal): Boolean;
var
  mValue, mEdit: TJSONValue;
  mObject, mItem: TJSONObject;
begin
  AProposal := Default(TAtlasTestCaseProposal);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mObject := TJSONObject(mValue);
    for mItem in TJsonRead.Objects(mObject, 'proposed') do
    begin
      AProposal.Problems := AProposal.Problems + [TJsonRead.Text(mItem, 'problem')];
      AProposal.Cells := AProposal.Cells + [TJsonRead.Strings(mItem, 'cells')];
    end;
    mEdit := mObject.GetValue('edit');
    if mEdit is TJSONObject then
    begin
      AProposal.EditJson := mEdit.ToJSON;
    end;
    AProposal.Reason := TJsonRead.Text(mObject, 'editReason');
  finally
    mValue.Free;
  end;
end;

function RowToJson(const ARow: TAtlasTestCaseRow): TJSONObject;
var
  mValues: TJSONArray;
  mValue: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('from', TJSONNumber.Create(ARow.From));
  Result.AddPair('name', ARow.Name);
  mValues := TJSONArray.Create;
  Result.AddPair('values', mValues);
  for mValue in ARow.Values do
  begin
    mValues.Add(mValue);
  end;
end;

class function TAtlasTestCaseTables.ProposalJson(const AUri: string; ALine: Integer;
  const ARows: TArray<TAtlasTestCaseRow>): string;
var
  mArguments, mRows: TJSONArray;
  mRow: TAtlasTestCaseRow;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AUri);
    mArguments.Add(ALine);
    mRows := TJSONArray.Create;
    mArguments.AddElement(mRows);
    for mRow in ARows do
    begin
      mRows.AddElement(RowToJson(mRow));
    end;
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

end.
