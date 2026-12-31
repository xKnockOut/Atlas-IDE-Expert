/// <summary>Zeilen der Ordnung „Aufrufe“ in der Liste der Gliederung.</summary>
/// <remarks>
/// Die Ordnung selbst liefert IAtlasOutlineCallPlan (#2580); Build überträgt sie auf die Zeilen, die dabei ihre übrigen
/// Angaben (Treffer der Suche) behalten.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.CallRows;

interface

uses
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Calls;

type
  /// <summary>Baut die Zeilen der Ordnung „Aufrufe“.</summary>
  TAtlasOutlineCallRows = class
  public
    /// <summary>ARows (Quelltextreihenfolge, gefiltert) in der Ordnung „Aufrufe“ aus APlan.</summary>
    class function Build(const APlan: IAtlasOutlineCallPlan; const ANodes: TAtlasOutlineNodes;
      const ARows: TArray<TAtlasOutlineRow>; const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineRow>; static;
  end;

implementation

/// <summary>Knoten und Tiefe der Zeilen ARows für den Plan.</summary>
function SourceOf(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineCallSource>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    Result[mIndex].Node := ARows[mIndex].Node;
    Result[mIndex].Depth := ARows[mIndex].Depth;
  end;
end;

/// <summary>Zeile zur Stelle AEntry der Ordnung.</summary>
function RowOf(const AEntry: TAtlasOutlineCallEntry; const ARows: TArray<TAtlasOutlineRow>): TAtlasOutlineRow;
begin
  Result := Default(TAtlasOutlineRow);
  if AEntry.Kind = TAtlasOutlineCallKind.Data then
  begin
    Result.Kind := TAtlasOutlineRowKind.Data;
  end
  else
  begin
    Result := ARows[AEntry.Source];
  end;
  if AEntry.Kind = TAtlasOutlineCallKind.Reference then
  begin
    Result.Kind := TAtlasOutlineRowKind.Reference;
  end;
  Result.Node := AEntry.Node;
  Result.Depth := AEntry.Depth;
end;

{ TAtlasOutlineCallRows }

class function TAtlasOutlineCallRows.Build(const APlan: IAtlasOutlineCallPlan; const ANodes: TAtlasOutlineNodes;
  const ARows: TArray<TAtlasOutlineRow>; const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineRow>;
var
  mOrder: TArray<TAtlasOutlineCallEntry>;
  mIndex: Integer;
begin
  mOrder := APlan.Order(ANodes, SourceOf(ARows), ACalls);
  Result := nil;
  SetLength(Result, Length(mOrder));
  for mIndex := 0 to High(mOrder) do
  begin
    Result[mIndex] := RowOf(mOrder[mIndex], ARows);
  end;
end;

end.
