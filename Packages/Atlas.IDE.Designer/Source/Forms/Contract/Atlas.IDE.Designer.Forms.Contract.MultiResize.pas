unit Atlas.IDE.Designer.Forms.Contract.MultiResize;

// Vertrag zu Atlas.IDE.Designer.Forms.MultiResize (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasResizeEdge = (Right, Bottom, Corner, Left, Top);
  TAtlasResizeMode = (Delta, Align);
{$SCOPEDENUMS OFF}

  TAtlasResizeItem = record
    Bounds: TRect;
    MinWidth: Integer;
    MinHeight: Integer;
    /// <summary>AutoSize oder Align mit fester Größe: bleibt, gestrichelt umrandet.</summary>
    Fixed: Boolean;
    /// <summary>Elternelement; Nachbarn nur in derselben Gruppe.</summary>
    Group: Integer;
    class function Create(const ABounds: TRect; AMinWidth, AMinHeight: Integer; AFixed: Boolean;
      AGroup: Integer): TAtlasResizeItem; static;
  end;

  TAtlasResizeNeighbour = record
    Bounds: TRect;
    Group: Integer;
    class function Create(const ABounds: TRect; AGroup: Integer): TAtlasResizeNeighbour; static;
  end;

  /// <summary>Zug an einer Kante: AItems[Dragged] wird an Edge um Delta gezogen (Bildschirmpixel = Pixel im
  /// Formular); Grid 0 = ohne Raster; Follow lässt die Nachbarn mitrücken.</summary>
  TAtlasResizeDrag = record
    Dragged: Integer;
    Edge: TAtlasResizeEdge;
    Delta: TPoint;
    Mode: TAtlasResizeMode;
    Grid: Integer;
    Follow: Boolean;
  end;

  TAtlasResizeResult = record
    Items: TArray<TRect>;
    Neighbours: TArray<TRect>;
    /// <summary>Zahl der Steuerelemente, deren Größe sich geändert hat.</summary>
    Changed: Integer;
  end;

  /// <summary>Logik von TAtlasMultiResize für das Hosting.</summary>
  IAtlasMultiResize = interface
    ['{4880DE17-A151-443F-8A58-5D9BAE9DE62E}']
    function Apply(const AItems: TArray<TAtlasResizeItem>; const ANeighbours: TArray<TAtlasResizeNeighbour>;
      const ADrag: TAtlasResizeDrag): TAtlasResizeResult;
    function Horizontal(AEdge: TAtlasResizeEdge): Boolean;
    function Vertical(AEdge: TAtlasResizeEdge): Boolean;
    function Opposite(AEdge: TAtlasResizeEdge): TAtlasResizeEdge;
    function ModeOf(const AText: string): TAtlasResizeMode;
  end;

implementation

uses
  System.SysUtils,
  System.Math;


{ TAtlasResizeItem }

class function TAtlasResizeItem.Create(const ABounds: TRect; AMinWidth, AMinHeight: Integer; AFixed: Boolean;
  AGroup: Integer): TAtlasResizeItem;
begin
  Result.Bounds := ABounds;
  Result.MinWidth := AMinWidth;
  Result.MinHeight := AMinHeight;
  Result.Fixed := AFixed;
  Result.Group := AGroup;
end;

{ TAtlasResizeNeighbour }

class function TAtlasResizeNeighbour.Create(const ABounds: TRect; AGroup: Integer): TAtlasResizeNeighbour;
begin
  Result.Bounds := ABounds;
  Result.Group := AGroup;
end;

end.
