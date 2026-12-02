unit Atlas.IDE.Editor.Reassigned.Providers.Marks;

// Stellt die Rechnungen von Atlas.IDE.Editor.Reassigned.Marks als IAtlasReassignedMarks für den Editorteil bereit
// (#712); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Reassigned.Hosting.Painter.

interface

uses
  System.JSON,
  Atlas.Plugin.Settings.Reassigned,
  Atlas.IDE.Editor.Reassigned.Contract;

type
  TAtlasReassignedMarks = class(TInterfacedObject, IAtlasReassignedMarks)
  public
    function ReadSet(AValue: TJSONValue): TAtlasReassignedSet;
    function Around(AFirstVisible, ALastVisible: Integer): TAtlasReassignedRange;
    function Arguments(const AUri: string; ATargets: TAtlasReassignedTargets;
      const ARange: TAtlasReassignedRange): string;
    function Segments(AStyle: TAtlasReassignedStyle; ALeft, ARight, ABaseline,
      AUnit: Integer): TArray<TAtlasUnderlineSegment>;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasReassignedMarks; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Reassigned.Marks;

{ TAtlasReassignedMarks }

class function TAtlasReassignedMarks.New: IAtlasReassignedMarks;
begin
  Result := TAtlasReassignedMarks.Create;
end;

function TAtlasReassignedMarks.ReadSet(AValue: TJSONValue): TAtlasReassignedSet;
begin
  Result := TAtlasReassigned.ReadSet(AValue);
end;

function TAtlasReassignedMarks.Around(AFirstVisible, ALastVisible: Integer): TAtlasReassignedRange;
begin
  Result := TAtlasReassigned.Around(AFirstVisible, ALastVisible);
end;

function TAtlasReassignedMarks.Arguments(const AUri: string; ATargets: TAtlasReassignedTargets;
  const ARange: TAtlasReassignedRange): string;
begin
  Result := TAtlasReassigned.Arguments(AUri, ATargets, ARange);
end;

function TAtlasReassignedMarks.Segments(AStyle: TAtlasReassignedStyle; ALeft, ARight, ABaseline,
  AUnit: Integer): TArray<TAtlasUnderlineSegment>;
begin
  Result := TAtlasReassigned.Segments(AStyle, ALeft, ARight, ABaseline, AUnit);
end;

end.
