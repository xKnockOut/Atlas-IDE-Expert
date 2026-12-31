/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.IconAlpha: die Schnittstelle der Logik, über die das Hosting
/// rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasToolLogic (Atlas.IDE.Designer.Forms.Hosting.ToolLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.IconAlpha;

interface

type

  /// <summary>Logik von TAtlasIconAlpha für das Hosting.</summary>
  IAtlasIconAlpha = interface
    ['{53100340-DD9F-4817-8007-982D107FD387}']
    /// <summary>Pixel mit Alpha aus ABlack (auf Schwarz gemalt) und AWhite (auf Weiß gemalt), gleich lang; Farbe nicht
    /// vormultipliziert. Bei ungleicher Länge leer.</summary>
    function Combine(const ABlack, AWhite: TArray<Cardinal>): TArray<Cardinal>;
  end;

implementation

end.
