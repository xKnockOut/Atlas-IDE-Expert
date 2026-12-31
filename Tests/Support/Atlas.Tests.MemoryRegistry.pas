/// <summary>Registry im Arbeitsspeicher für Tests der Sicherung und des Rasters der Willkommensseite.</summary>
unit Atlas.Tests.MemoryRegistry;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Welcome.Foundation.Registry;

type
  /// <summary>Registry im Arbeitsspeicher: Pfad → Schlüssel.</summary>
  TAtlasMemoryRegistry = class(TInterfacedObject, IAtlasRegistryAccess)
  private
    FKeys: TDictionary<string, TAtlasRegNodes>;
  public
    /// <summary>Leere Registry im Speicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Kopie der Schlüssel unter APath (Groß/klein egal); nil, wenn es den Pfad nicht gibt.</summary>
    function Read(const APath: string): TAtlasRegNodes;
    /// <summary>Ersetzt die Schlüssel unter APath durch eine Kopie von ANodes; leeres ANodes entfernt den
    /// Pfad.</summary>
    procedure Replace(const APath: string; const ANodes: TAtlasRegNodes);
  end;

implementation

uses
  System.SysUtils;

/// <summary>Eigene Kopie von ANodes; Records mit dynamischen Arrays teilen sonst ihre Arrays.</summary>
function CopyNodes(const ANodes: TAtlasRegNodes): TAtlasRegNodes;
var
  mIndex: Integer;
begin
  Result := Copy(ANodes);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Values := Copy(Result[mIndex].Values);
  end;
end;

{ TAtlasMemoryRegistry }

constructor TAtlasMemoryRegistry.Create;
begin
  inherited Create;
  FKeys := TDictionary<string, TAtlasRegNodes>.Create;
end;

destructor TAtlasMemoryRegistry.Destroy;
begin
  FKeys.Free;
  inherited;
end;

function TAtlasMemoryRegistry.Read(const APath: string): TAtlasRegNodes;
var
  mNodes: TAtlasRegNodes;
begin
  Result := nil;
  if FKeys.TryGetValue(LowerCase(APath), mNodes) then
  begin
    Result := CopyNodes(mNodes);
  end;
end;

procedure TAtlasMemoryRegistry.Replace(const APath: string; const ANodes: TAtlasRegNodes);
begin
  FKeys.Remove(LowerCase(APath));
  if Length(ANodes) > 0 then
  begin
    FKeys.Add(LowerCase(APath), CopyNodes(ANodes));
  end;
end;

end.
