/// <summary>Eigentümer der Objekte, die die Composition des Debuggers anlegt.</summary>
/// <remarks>
/// Gibt sie rückwärts frei: Wer ein anderes Objekt im Konstruktor bekommen hat, geht vor ihm.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Owner;

interface

uses
  System.Generics.Collections;

type
  /// <summary>Liste der Objekte in der Reihenfolge ihres Anlegens.</summary>
  TAtlasDebugOwner = class
  private
    FObjects: TList<TObject>;
  public
    /// <summary>Legt eine leere Liste an; die Objekte gehören danach ihr.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Übernimmt AObjects; früher Genanntes bleibt länger bestehen.</summary>
    procedure Own(const AObjects: array of TObject);
  end;

implementation

{ TAtlasDebugOwner }

constructor TAtlasDebugOwner.Create;
begin
  inherited Create;
  FObjects := TList<TObject>.Create;
end;

destructor TAtlasDebugOwner.Destroy;
var
  mIndex: Integer;
begin
  for mIndex := FObjects.Count - 1 downto 0 do
  begin
    FObjects[mIndex].Free;
  end;
  FObjects.Free;
  inherited Destroy;
end;

procedure TAtlasDebugOwner.Own(const AObjects: array of TObject);
var
  mObject: TObject;
begin
  for mObject in AObjects do
  begin
    FObjects.Add(mObject);
  end;
end;

end.
