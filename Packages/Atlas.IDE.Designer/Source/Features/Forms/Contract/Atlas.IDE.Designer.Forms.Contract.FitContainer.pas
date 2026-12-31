/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.FitContainer: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.FitContainer (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.FitContainer;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasFitAlign = (None, Top, Bottom, Left, Right, Client);
  TAtlasFitAnchor = (Left, Top, Right, Bottom);
  TAtlasFitMode = (Both, Width, Height);
{$SCOPEDENUMS OFF}

  TAtlasFitAnchors = set of TAtlasFitAnchor;

  TAtlasFitChild = record
    Bounds: TRect;
    Align: TAtlasFitAlign;
    Anchors: TAtlasFitAnchors;
    /// <summary>Kind mit Lage ABounds, Align AAlign und Anchors AAnchors.</summary>
    class function Create(const ABounds: TRect; AAlign: TAtlasFitAlign; AAnchors: TAtlasFitAnchors): TAtlasFitChild;
      static;
  end;

  TAtlasFitBox = record
    /// <summary>Außengröße (beim Formular gleich Client).</summary>
    Outer: TSize;
    Client: TSize;
    /// <summary>Abstand der Fläche für ausgerichtete Kinder vom Client (Padding, Beschriftung).</summary>
    Inset: TRect;
    /// <summary>Darf sich die Breite bzw. Höhe ändern (Align des Containers)?</summary>
    FreeWidth: Boolean;
    FreeHeight: Boolean;
    /// <summary>Constraints der Außengröße; 0 = keine.</summary>
    MinSize: TSize;
    MaxSize: TSize;
  end;

  TAtlasFitOptions = record
    Mode: TAtlasFitMode;
    Margin: Integer;
    AlignTopLeft: Boolean;
    /// <summary>Außenbreite vorgeben („alle auf dieselbe Breite“); 0 = rechnen.</summary>
    ForceOuterWidth: Integer;
    /// <summary>Optionen: Modus AMode, Rand AMargin; mit AAlignTopLeft rücken die Kinder zuerst nach links
    /// oben.</summary>
    class function Create(AMode: TAtlasFitMode; AMargin: Integer; AAlignTopLeft: Boolean): TAtlasFitOptions; static;
  end;

  TAtlasFitResult = record
    Outer: TSize;
    Client: TSize;
    /// <summary>Neue Lage je Kind (ausgerichtete unverändert).</summary>
    Children: TArray<TRect>;
    /// <summary>Nur alClient-Kinder: nichts zu rechnen.</summary>
    OnlyClient: Boolean;
  end;

  /// <summary>Logik von TAtlasFitContainer für das Hosting.</summary>
  IAtlasFitContainer = interface
    /// <summary>Neue Lage des Containers ABox und seiner Kinder AChildren nach den Optionen.</summary>
    ['{898BF429-B514-478E-BD90-9833918C0A37}']
    function Fit(const ABox: TAtlasFitBox; const AChildren: TArray<TAtlasFitChild>;
      const AOptions: TAtlasFitOptions): TAtlasFitResult;
    /// <summary>Größte Außenbreite der Ergebnisse.</summary>
    function MaxOuterWidth(const AResults: TArray<TAtlasFitResult>): Integer;
  end;

implementation

uses
  System.Math;


{ TAtlasFitChild }

class function TAtlasFitChild.Create(const ABounds: TRect; AAlign: TAtlasFitAlign;
  AAnchors: TAtlasFitAnchors): TAtlasFitChild;
begin
  Result.Bounds := ABounds;
  Result.Align := AAlign;
  Result.Anchors := AAnchors;
end;

{ TAtlasFitOptions }

class function TAtlasFitOptions.Create(AMode: TAtlasFitMode; AMargin: Integer;
  AAlignTopLeft: Boolean): TAtlasFitOptions;
begin
  Result.Mode := AMode;
  Result.Margin := AMargin;
  Result.AlignTopLeft := AAlignTopLeft;
  Result.ForceOuterWidth := 0;
end;

end.
