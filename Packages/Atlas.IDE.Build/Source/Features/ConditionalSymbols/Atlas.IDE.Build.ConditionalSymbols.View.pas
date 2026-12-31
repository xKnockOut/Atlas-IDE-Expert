/// <summary>Kern der bedingten Symbole ohne VCL und Open Tools API: liest die Antwort des Servers und baut die
/// Argumente.</summary>
/// <remarks>
/// Bedingte Symbole (#572), Kern ohne VCL und Open Tools API: TAtlasConditionalReader liest die Antwort von
/// atlas.server.conditionalSymbols in den Bericht und baut die Argumente des Befehls.</remarks>
unit Atlas.IDE.Build.ConditionalSymbols.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.ConditionalSymbols.Contract;

type
  TAtlasConditionalReader = record
  public
    /// <summary>Antwort von atlas.server.conditionalSymbols; False bei null oder unlesbarer Antwort.</summary>
    class function FromJson(const AValue: TJSONValue; out AReport: TAtlasConditionalReport): Boolean; static;
    /// <summary>Wie FromJson, aus dem Text der Antwort.</summary>
    class function FromText(const AText: string; out AReport: TAtlasConditionalReport): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array: das Projekt, immer mit allen Symbolen.</summary>
    class function Arguments(const AProject: string): string; static;
    /// <summary>Kern für die IDE-Seite: FromText und Arguments.</summary>
    class function Logic: TAtlasConditionalLogic; static;
  end;

implementation

uses
  Atlas.Text.Json;

const
  cStatusNames: array[TAtlasConditionalStatus] of string = ('ok', 'unknown', 'unused');

function StatusOf(const AName: string): TAtlasConditionalStatus;
var
  mStatus: TAtlasConditionalStatus;
begin
  Result := TAtlasConditionalStatus.Ok;
  for mStatus := Low(TAtlasConditionalStatus) to High(TAtlasConditionalStatus) do
  begin
    if SameText(cStatusNames[mStatus], AName) then
    begin
      Result := mStatus;
    end;
  end;
end;

function PlacesFrom(const AObject: TJSONObject; const AName: string): TArray<TAtlasConditionalPlace>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AObject, AName);
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].FileName := TJsonRead.Text(mItems[mIndex], 'file');
    Result[mIndex].Line := TJsonRead.Int(mItems[mIndex], 'line');
    Result[mIndex].Column := TJsonRead.Int(mItems[mIndex], 'column');
  end;
end;

function SymbolFrom(const AObject: TJSONObject): TAtlasConditionalSymbol;
begin
  Result := Default(TAtlasConditionalSymbol);
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.Status := StatusOf(TJsonRead.Text(AObject, 'status'));
  Result.Queries := TJsonRead.Int(AObject, 'queries');
  Result.UnknownQueries := TJsonRead.Int(AObject, 'unknownQueries');
  Result.Definitions := TJsonRead.Int(AObject, 'definitions');
  Result.Compiler := TJsonRead.Flag(AObject, 'compiler');
  Result.External := TJsonRead.Flag(AObject, 'external');
  Result.ProjectColumns := TJsonRead.Strings(AObject, 'projectColumns');
  Result.QueryPlaces := PlacesFrom(AObject, 'queryPlaces');
  Result.DefinitionPlaces := PlacesFrom(AObject, 'definitionPlaces');
end;

{ TAtlasConditionalReader }

class function TAtlasConditionalReader.FromJson(const AValue: TJSONValue; out AReport: TAtlasConditionalReport):
  Boolean;
var
  mObject: TJSONObject;
  mSymbols: TArray<TJSONObject>;
  mIndex: Integer;
begin
  AReport := Default(TAtlasConditionalReport);
  mObject := TJsonRead.AsObject(AValue);
  Result := (mObject <> nil) and (TJsonRead.Value(mObject, 'symbols') <> nil);
  if not Result then
  begin
    Exit;
  end;
  AReport.Project := TJsonRead.Text(mObject, 'project');
  AReport.Columns := TJsonRead.Strings(mObject, 'columns');
  AReport.Files := TJsonRead.Int(mObject, 'files');
  AReport.IssueCount := TJsonRead.Int(mObject, 'issueCount');
  AReport.Uncertain := TJsonRead.Flag(mObject, 'uncertain');
  mSymbols := TJsonRead.Objects(mObject, 'symbols');
  SetLength(AReport.Symbols, Length(mSymbols));
  for mIndex := 0 to High(mSymbols) do
  begin
    AReport.Symbols[mIndex] := SymbolFrom(mSymbols[mIndex]);
  end;
end;

class function TAtlasConditionalReader.FromText(const AText: string; out AReport: TAtlasConditionalReport): Boolean;
var
  mValue: TJSONValue;
begin
  AReport := Default(TAtlasConditionalReport);
  mValue := TJsonRead.Parse(AText);
  try
    Result := (mValue <> nil) and FromJson(mValue, AReport);
  finally
    mValue.Free;
  end;
end;

class function TAtlasConditionalReader.Arguments(const AProject: string): string;
begin
  Result := '[{"project":' + TJsonText.Quote(AProject) + ',"all":true}]';
end;

class function TAtlasConditionalReader.Logic: TAtlasConditionalLogic;
begin
  Result := Default(TAtlasConditionalLogic);
  Result.Read :=
    function(const AText: string; out AReport: TAtlasConditionalReport): Boolean
    begin
      Result := FromText(AText, AReport);
    end;
  Result.Arguments :=
    function(const AProject: string): string
    begin
      Result := Arguments(AProject);
    end;
end;

end.
