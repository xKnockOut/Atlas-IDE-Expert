/// <summary>Einrasten am Raster des Designers, ohne VCL und Windows.</summary>
/// <remarks>
/// Einrasten am Raster des Designers, ohne VCL und Windows. Gemeinsam für
/// „Platz einfügen“ und das Ziehen mehrerer Steuerelemente.</remarks>
unit Atlas.IDE.Designer.Forms.GridSnap;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.GridSnap;

type
  TAtlasGridSnap = class(TInterfacedObject, IAtlasGridSnap)
  public
    /// <inheritdoc/>
    function Snap(AValue, AGrid: Integer): Integer;
  end;

implementation

{ TAtlasGridSnap }

function TAtlasGridSnap.Snap(AValue, AGrid: Integer): Integer;
begin
  Result := AValue;
  if AGrid > 1 then
  begin
    Result := Round(AValue / AGrid) * AGrid;
  end;
end;

end.
