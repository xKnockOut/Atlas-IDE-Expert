/// <summary>Kern des Fensters „Unit-Beziehungen“ ohne VCL und OTA: Antwort lesen, Argumente bauen, Antworten
/// merken.</summary>
/// <remarks>
/// Fenster „Unit-Beziehungen“ (#593), Kern ohne VCL und OTA:
/// - Parse liest die Antwort von atlas.unitRelations (Server:
///   TUnitRelationsBuilder.ToJson samt "generation" und "depth") in
///   Datensätze. Zeilen und Spalten bleiben 0-basiert wie im LSP, -1 = keine
///   Fundstelle.
/// Die Daten stehen in Atlas.IDE.Analysis.UnitRelations.Contract, Filter und
/// Aufteilen der Listen in Atlas.IDE.Analysis.UnitRelations.Hosting.Lists.
/// - TAtlasUnitRelationsCommands baut die Argumente von atlas.unitRelations,
///   atlas.server.moveUses und atlas.server.removeUses.
/// - TAtlasUnitRelationsCache merkt sich die letzten Antworten je Datei und
///   Tiefe, damit ein Wechsel zurück sofort etwas zeigt; die Antwort des
///   Servers folgt im Hintergrund.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Internals.Model;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  TAtlasUnitRelationsModel = class
  public
    /// <summary>Antwort von atlas.unitRelations; False bei leerer oder unlesbarer Antwort.</summary>
    class function Parse(const AJson: string; out ARelations: TAtlasUnitRelations): Boolean; static;
  end;

  TAtlasUnitRelationsCommands = class
  public const
    cCommand = cAtlasUnitRelationsCommand;
    cMoveCommand = cAtlasUnitRelationsMoveCommand;
    cRemoveCommand = cAtlasUnitRelationsRemoveCommand;
  public
    /// <summary>[uri, {"depth": 1 | 0}] für atlas.unitRelations.</summary>
    class function Arguments(const AUri: string; AAllLevels: Boolean): string; static;
    /// <summary>[uri, Unit, "interface" | "implementation"] für atlas.server.moveUses.</summary>
    class function MoveArguments(const AUri, AUnit: string; AToInterface: Boolean): string; static;
    /// <summary>[uri, Unit] für atlas.server.removeUses.</summary>
    class function RemoveArguments(const AUri, AUnit: string): string; static;
  end;

  /// <summary>Letzte Antworten je Datei und Tiefe, die jüngste zuletzt; höchstens Capacity Einträge.</summary>
  TAtlasUnitRelationsCache = class
  public const
    cCapacity = 32;
  private
    FKeys: TList<string>;
    FAnswers: TDictionary<string, string>;
    /// <summary>Schlüssel aus Dateiname (klein geschrieben) und Tiefe.</summary>
    class function KeyOf(const AFileName: string; AAllLevels: Boolean): string; static;
  public
    /// <summary>Legt den leeren Speicher an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Merkt die Antwort AJson zu Datei und Tiefe; über cCapacity fällt die älteste weg. Leere Angaben zählen
    /// nicht.</summary>
    procedure Put(const AFileName: string; AAllLevels: Boolean; const AJson: string);
    /// <summary>Gemerkte Antwort zu Datei und Tiefe; False ohne.</summary>
    function TryGet(const AFileName: string; AAllLevels: Boolean; out AJson: string): Boolean;
    /// <summary>Vergisst alle Antworten.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Antworten.</summary>
    function Count: Integer;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

function RelationsOf(AValue: TJSONValue): TAtlasUnitRelationList; forward;

function RelationOf(AObject: TJSONObject): TAtlasUnitRelation;
var
  mLocation: TJSONValue;
begin
  Result := Default(TAtlasUnitRelation);
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.FileName := TJsonRead.Text(AObject, 'file');
  Result.InInterface := SameText(TJsonRead.Text(AObject, 'section'), 'interface');
  Result.Library_ := TJsonRead.Flag(AObject, 'library');
  Result.Cycle := TJsonRead.Flag(AObject, 'cycle');
  Result.CyclePath := TJsonRead.Text(AObject, 'cyclePath');
  Result.Unused := TJsonRead.Flag(AObject, 'unused');
  Result.OnlyImplementation := TJsonRead.Flag(AObject, 'onlyImplementation');
  Result.Repeated := TJsonRead.Flag(AObject, 'repeated');
  Result.Line := -1;
  Result.Character := -1;
  mLocation := AObject.GetValue('location');
  if mLocation is TJSONObject then
  begin
    Result.LocationFile := TJsonRead.Text(TJSONObject(mLocation), 'file');
    Result.Line := TJsonRead.IntOr(TJSONObject(mLocation), 'line', -1);
    Result.Character := TJsonRead.IntOr(TJSONObject(mLocation), 'character', -1);
  end;
  Result.Children := RelationsOf(AObject.GetValue('children'));
end;

function RelationsOf(AValue: TJSONValue): TAtlasUnitRelationList;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AValue) do
  begin
    if mItem is TJSONObject then
    begin
      Result := Result + [RelationOf(TJSONObject(mItem))];
    end;
  end;
end;

{ TAtlasUnitRelationsModel }

class function TAtlasUnitRelationsModel.Parse(const AJson: string; out ARelations: TAtlasUnitRelations): Boolean;
var
  mValue, mGeneration: TJSONValue;
  mRoot: TJSONObject;
begin
  ARelations := Default(TAtlasUnitRelations);
  ARelations.Depth := 1;
  Result := False;
  if Trim(AJson) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    if not (mRoot.GetValue('uses') is TJSONArray) then
    begin
      Exit;
    end;
    ARelations.Found := TJsonRead.Flag(mRoot, 'found');
    ARelations.UnitName := TJsonRead.Text(mRoot, 'unit');
    ARelations.FileName := TJsonRead.Text(mRoot, 'file');
    ARelations.RecompileCount := TJsonRead.IntOr(mRoot, 'recompileCount', 0);
    ARelations.DependencyCount := TJsonRead.IntOr(mRoot, 'dependencies', 0);
    ARelations.DependentCount := TJsonRead.IntOr(mRoot, 'dependents', 0);
    ARelations.InCycle := TJsonRead.Flag(mRoot, 'inCycle');
    ARelations.CyclePath := TJsonRead.Text(mRoot, 'cyclePath');
    ARelations.Uses_ := RelationsOf(mRoot.GetValue('uses'));
    ARelations.UsedBy := RelationsOf(mRoot.GetValue('usedBy'));
    ARelations.Depth := TJsonRead.IntOr(mRoot, 'depth', 1);
    mGeneration := mRoot.GetValue('generation');
    if mGeneration is TJSONNumber then
    begin
      ARelations.Generation := TJSONNumber(mGeneration).AsInt64;
    end;
    Result := True;
  finally
    mValue.Free;
  end;
end;

{ TAtlasUnitRelationsCommands }

class function TAtlasUnitRelationsCommands.Arguments(const AUri: string; AAllLevels: Boolean): string;
var
  mItems: TJSONArray;
  mOption: TJSONObject;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AUri);
    mOption := TJSONObject.Create;
    if AAllLevels then
    begin
      mOption.AddPair('depth', TJSONNumber.Create(0));
    end
    else
    begin
      mOption.AddPair('depth', TJSONNumber.Create(1));
    end;
    mItems.AddElement(mOption);
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasUnitRelationsCommands.MoveArguments(const AUri, AUnit: string; AToInterface: Boolean): string;
var
  mItems: TJSONArray;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AUri);
    mItems.Add(AUnit);
    if AToInterface then
    begin
      mItems.Add('interface');
    end
    else
    begin
      mItems.Add('implementation');
    end;
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasUnitRelationsCommands.RemoveArguments(const AUri, AUnit: string): string;
var
  mItems: TJSONArray;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AUri);
    mItems.Add(AUnit);
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

{ TAtlasUnitRelationsCache }

constructor TAtlasUnitRelationsCache.Create;
begin
  inherited Create;
  FKeys := TList<string>.Create;
  FAnswers := TDictionary<string, string>.Create;
end;

destructor TAtlasUnitRelationsCache.Destroy;
begin
  FAnswers.Free;
  FKeys.Free;
  inherited Destroy;
end;

class function TAtlasUnitRelationsCache.KeyOf(const AFileName: string; AAllLevels: Boolean): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + BoolToStr(AAllLevels, True);
end;

procedure TAtlasUnitRelationsCache.Put(const AFileName: string; AAllLevels: Boolean; const AJson: string);
var
  mKey: string;
begin
  if (AFileName = '') or (AJson = '') then
  begin
    Exit;
  end;
  mKey := KeyOf(AFileName, AAllLevels);
  FKeys.Remove(mKey);
  FKeys.Add(mKey);
  FAnswers.AddOrSetValue(mKey, AJson);
  while FKeys.Count > cCapacity do
  begin
    FAnswers.Remove(FKeys[0]);
    FKeys.Delete(0);
  end;
end;

function TAtlasUnitRelationsCache.TryGet(const AFileName: string; AAllLevels: Boolean; out AJson: string): Boolean;
begin
  Result := FAnswers.TryGetValue(KeyOf(AFileName, AAllLevels), AJson);
end;

procedure TAtlasUnitRelationsCache.Clear;
begin
  FKeys.Clear;
  FAnswers.Clear;
end;

function TAtlasUnitRelationsCache.Count: Integer;
begin
  Result := FKeys.Count;
end;

end.
