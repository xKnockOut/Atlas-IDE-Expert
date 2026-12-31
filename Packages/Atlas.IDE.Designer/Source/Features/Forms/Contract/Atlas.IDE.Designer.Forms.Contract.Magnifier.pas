/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Magnifier: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Magnifier (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Magnifier;

interface

uses
  System.Types;

type
  /// <summary>Name und Wert ($RRGGBB) einer Farbe.</summary>
  TAtlasNamedColor = record
    Name: string;
    Rgb: Cardinal;
    /// <summary>Farbe ARgb mit dem Namen AName.</summary>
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
    /// <summary>Bildschirmpixel in Pixel der DFM: AValue × ADesignPpi / ACurrentPpi, gerundet.</summary>
    ['{2D3D2818-66BD-443A-9932-0CBDEA046338}']
    function ToDesign(AValue, ACurrentPpi, ADesignPpi: Integer): Integer;
    /// <summary>Stufe 2, 4 oder 8; anderes wird auf die nächste gültige gesetzt.</summary>
    function NormalizeZoom(AZoom: Integer): Integer;
    /// <summary>Nächste Stufe: ADelta positiv größer, negativ kleiner, an den Enden bleibt sie.</summary>
    function NextZoom(AZoom, ADelta: Integer): Integer;
    /// <summary>Bildschirmausschnitt, den eine Ansicht der Größe AView in Stufe AZoom um ACenter zeigt; ACenter liegt
    /// im Pixel in der Mitte der Ansicht.</summary>
    function SourceRect(const ACenter: TPoint; const AView: TSize; AZoom: Integer): TRect;
    /// <summary>Bildschirmkoordinate in die Ansicht (linke bzw. obere Kante des Pixels).</summary>
    function ToView(AValue, ASourceOrigin, AZoom: Integer): Integer;
    /// <summary>Farbe ARgb als „#RRGGBB“.</summary>
    function HexOf(ARgb: Cardinal): string;
    /// <summary>VCL-Name einer festen Farbe (clWhite, clMoneyGreen …); leer ohne.</summary>
    function StandardName(ARgb: Cardinal): string;
    /// <summary>Namen aller Einträge mit diesem Wert, in der Reihenfolge der Liste.</summary>
    function NamesOf(ARgb: Cardinal; const AColors: TArray<TAtlasNamedColor>): TArray<string>;
    /// <summary>$RRGGBB aus den Anteilen.</summary>
    function RgbOf(ARed, AGreen, ABlue: Byte): Cardinal;
    /// <summary>Ausschnitt neu holen? AForce, Maus bewegt oder seit ALast cRefreshMs vergangen.</summary>
    function RefreshDue(AForce, AMoved: Boolean; ANow, ALast: UInt64): Boolean;
    /// <summary>Schneidet der Umriss ARect (Bildschirm) den Ausschnitt ASource? Rechte und untere Kante liegen hinter
    /// dem letzten Pixel.</summary>
    function Crosses(const ARect, ASource: TRect): Boolean;
    /// <summary>Alle Stufen von cMinZoom bis cMaxZoom.</summary>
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
