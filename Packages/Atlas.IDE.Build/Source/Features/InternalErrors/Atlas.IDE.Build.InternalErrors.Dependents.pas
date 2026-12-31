/// <summary>Abhängige Units einer Unit über alle Ebenen: Argumente und Antwort von atlas.unitRelations, ohne VCL und
/// Open Tools API.</summary>
/// <remarks>
/// Abhängige Units einer Unit (#566): Argumente und Antwort des Serverbefehls atlas.unitRelations (alle Ebenen). Die
/// Antwort enthält in "usedBy" die Units, die die Unit verwenden, mit ihren Verwendern in "children"; gesucht sind die
/// Namen aller Ebenen, denn jede muss nach dem Löschen der .dcu neu übersetzt werden. Ohne VCL und Open Tools API.
/// </remarks>
unit Atlas.IDE.Build.InternalErrors.Dependents;

interface

uses
  System.SysUtils;

type
  TAtlasInternalDependentsReader = class
  public
    /// <summary>[uri, {"depth": 0}] für atlas.unitRelations (alle Ebenen).</summary>
    class function Arguments(const AUri: string): string; static;
    /// <summary>Namen der Units, die die Unit verwenden, alle Ebenen, je Name einmal in der Reihenfolge des Fundes;
    /// False bei leerer oder unlesbarer Antwort oder wenn der Server die Unit nicht kennt.</summary>
    class function Read(const AJson: string; out ANames: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json;

procedure Collect(AValue: TJSONValue; var ANames: TArray<string>);
var
  mItem: TJSONValue;
  mName, mKnown: string;
  mSeen: Boolean;
begin
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AValue) do
  begin
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mName := TJsonRead.Text(TJSONObject(mItem), 'name');
    mSeen := mName = '';
    for mKnown in ANames do
    begin
      mSeen := mSeen or SameText(mKnown, mName);
    end;
    if not mSeen then
    begin
      ANames := ANames + [mName];
    end;
    Collect(TJSONObject(mItem).GetValue('children'), ANames);
  end;
end;

{ TAtlasInternalDependentsReader }

class function TAtlasInternalDependentsReader.Arguments(const AUri: string): string;
var
  mItems: TJSONArray;
  mOption: TJSONObject;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AUri);
    mOption := TJSONObject.Create;
    mOption.AddPair('depth', TJSONNumber.Create(0));
    mItems.AddElement(mOption);
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasInternalDependentsReader.Read(const AJson: string; out ANames: TArray<string>): Boolean;
var
  mValue: TJSONValue;
begin
  ANames := nil;
  Result := False;
  if Trim(AJson) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONObject) or not (TJSONObject(mValue).GetValue('usedBy') is TJSONArray) then
    begin
      Exit;
    end;
    Result := TJsonRead.Flag(TJSONObject(mValue), 'found');
    Collect(TJSONObject(mValue).GetValue('usedBy'), ANames);
  finally
    mValue.Free;
  end;
end;

end.
