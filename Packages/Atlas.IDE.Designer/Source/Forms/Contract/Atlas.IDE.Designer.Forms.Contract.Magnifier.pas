unit Atlas.IDE.Designer.Forms.Contract.Magnifier;

// Vertrag zu Atlas.IDE.Designer.Forms.Magnifier (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types;

type
  /// <summary>Name und Wert ($RRGGBB) einer Farbe.</summary>
  TAtlasNamedColor = record
    Name: string;
    Rgb: Cardinal;
    class function Create(const AName: string; ARgb: Cardinal): TAtlasNamedColor; static;
  end;

  /// <summary>Konstanten von TAtlasMagnifier, die auch das Hosting braucht.</summary>
  TAtlasMagnifierConsts = record
  public const
    cDefaultZoom = 4;
    /// <summary>Ab dieser Stufe gibt es ein Pixelraster.</summary>
    cGridZoom = 4;
  end;

  /// <summary>Logik von TAtlasMagnifier für das Hosting.</summary>
  IAtlasMagnifier = interface
    ['{2D3D2818-66BD-443A-9932-0CBDEA046338}']
    function ToDesign(AValue, ACurrentPpi, ADesignPpi: Integer): Integer;
    function NormalizeZoom(AZoom: Integer): Integer;
    function NextZoom(AZoom, ADelta: Integer): Integer;
    function SourceRect(const ACenter: TPoint; const AView: TSize; AZoom: Integer): TRect;
    function ToView(AValue, ASourceOrigin, AZoom: Integer): Integer;
    function HexOf(ARgb: Cardinal): string;
    function StandardName(ARgb: Cardinal): string;
    function NamesOf(ARgb: Cardinal; const AColors: TArray<TAtlasNamedColor>): TArray<string>;
    function RgbOf(ARed, AGreen, ABlue: Byte): Cardinal;
    function RefreshDue(AForce, AMoved: Boolean; ANow, ALast: UInt64): Boolean;
    function Crosses(const ARect, ASource: TRect): Boolean;
    function Zooms: TArray<Integer>;
  end;

implementation

uses
  System.SysUtils,
  System.Math;


{ TAtlasNamedColor }

class function TAtlasNamedColor.Create(const AName: string; ARgb: Cardinal): TAtlasNamedColor;
begin
  Result.Name := AName;
  Result.Rgb := ARgb;
end;

end.
