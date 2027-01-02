/// <summary>Defines-Schlüssel der Projekt-Units für die Auflösungsgüte, auch die in den uses-Hüllen.</summary>
/// <remarks>
/// Host-Rolle Core: Teil von Core.IndexResolutionStatus (#3958). Die Zahlen einer Unit hängen auch an den Defines der
/// Units, die sie sieht; in einer Projektgruppe haben Projekte oft verschiedene. Die Hüllen aller Units zu sammeln
/// dauert in großen Gruppen Sekunden und bricht deshalb beim Beenden des Servers ab.</remarks>
unit Core.IndexResolutionDefines;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  /// <summary>Liest und sammelt Defines-Schlüssel je Datei (TPathKeys).</summary>
  TIndexResolutionDefines = class
  public
    /// <summary>Defines-Schlüssel der Datei AFileName aus ADefines; '' ohne.</summary>
    class function Known(ADefines: TDictionary<string, string>; const AFileName: string): string; static;
    /// <summary>Übernimmt die Defines-Schlüssel der Projekt-Units AUnits nach ADefines; eine Fassung ohne Schlüssel
    /// behält den bekannten.</summary>
    class procedure Learn(const AUnits: TArray<TUnitIndex>; ADefines: TDictionary<string, string>); static;
    /// <summary>Projekt-Unit (TPathKeys) → abweichende Defines in ihrer uses-Hülle; nur Units mit solchen. Gehört dem
    /// Aufrufer. Haben alle Units dieselben Defines (der übliche Fall), entsteht kein Graph. ACancelled (darf nil sein)
    /// wird vor jeder Unit gefragt; nach dem Abbruch fehlen die übrigen.</summary>
    class function OfHulls(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
      ADefines: TDictionary<string, string>; const ACancelled: TFunc<Boolean>): TDictionary<string, string>; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Text.PathKeys,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.Contract;

/// <summary>True, wenn die Projekt-Units AUnits nicht alle denselben Defines-Schlüssel aus ADefines haben (Gruppe mit
/// verschiedenen Defines).</summary>
function HasMixedDefines(const AUnits: TArray<TUnitIndex>; ADefines: TDictionary<string, string>): Boolean;
var
  mUnit: TUnitIndex;
  mFirst: string;
  mFound: Boolean;
begin
  Result := False;
  mFound := False;
  mFirst := '';
  for mUnit in AUnits do
  begin
    if mUnit.Library_ then
    begin
      Continue;
    end;
    if not mFound then
    begin
      mFirst := TIndexResolutionDefines.Known(ADefines, mUnit.FileName);
      mFound := True;
    end
    else if TIndexResolutionDefines.Known(ADefines, mUnit.FileName) <> mFirst then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Defines-Schlüssel in der uses-Hülle des Knotens ANode, die von AOwn abweichen, jeder einmal und sortiert;
/// '' ohne.</summary>
function OtherDefinesOf(AGraph: TUsesGraph; ANode: Integer; const AOwn: string;
  ADefines: TDictionary<string, string>): string;
var
  mKeys: TStringList;
  mOther: Integer;
  mKey: string;
begin
  mKeys := TStringList.Create;
  try
    mKeys.Sorted := True;
    mKeys.Duplicates := dupIgnore;
    for mOther in AGraph.VisibleInterfaces(ANode) do
    begin
      mKey := TIndexResolutionDefines.Known(ADefines, AGraph.Node(mOther).FileName);
      if mKey <> AOwn then
      begin
        mKeys.Add(mKey);
      end;
    end;
    Result := mKeys.Text;
  finally
    mKeys.Free;
  end;
end;

{ TIndexResolutionDefines }

class function TIndexResolutionDefines.Known(ADefines: TDictionary<string, string>; const AFileName: string): string;
begin
  if not ADefines.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Result := '';
  end;
end;

class procedure TIndexResolutionDefines.Learn(const AUnits: TArray<TUnitIndex>;
  ADefines: TDictionary<string, string>);
var
  mUnit: TUnitIndex;
begin
  for mUnit in AUnits do
  begin
    if not mUnit.Library_ and (mUnit.DefinesKey <> '') then
    begin
      ADefines.AddOrSetValue(TPathKeys.KeyOf(mUnit.FileName), mUnit.DefinesKey);
    end;
  end;
end;

class function TIndexResolutionDefines.OfHulls(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
  ADefines: TDictionary<string, string>; const ACancelled: TFunc<Boolean>): TDictionary<string, string>;
var
  mOptions: TUsesGraphOptions;
  mGraph: TUsesGraph;
  mUnit: TUnitIndex;
  mNode: Integer;
  mOther: string;
begin
  Result := TDictionary<string, string>.Create;
  if not HasMixedDefines(AUnits, ADefines) then
  begin
    Exit;
  end;
  mOptions := TUsesGraphOptions.Default;
  mOptions.Namespaces := ANamespaces;
  mGraph := TUsesGraph.Create(AUnits, mOptions);
  try
    for mUnit in AUnits do
    begin
      if Assigned(ACancelled) and ACancelled() then
      begin
        Break;
      end;
      mNode := -1;
      if not mUnit.Library_ then
      begin
        mNode := mGraph.IndexOfFile(mUnit.FileName);
      end;
      if mNode >= 0 then
      begin
        mOther := OtherDefinesOf(mGraph, mNode, TIndexResolutionDefines.Known(ADefines, mUnit.FileName), ADefines);
        if mOther <> '' then
        begin
          Result.AddOrSetValue(TPathKeys.KeyOf(mUnit.FileName), mOther);
        end;
      end;
    end;
  finally
    mGraph.Free;
  end;
end;

end.
