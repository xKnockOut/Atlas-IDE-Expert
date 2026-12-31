/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.IconAlpha: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.IconAlpha (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.IconAlpha;

interface

type

  /// <summary>Logik von TAtlasIconAlpha für das Hosting.</summary>
  IAtlasIconAlpha = interface
    /// <summary>Pixel mit Alpha aus ABlack (auf Schwarz gemalt) und AWhite (auf Weiß gemalt), gleich lang; Farbe nicht
    /// vormultipliziert. Bei ungleicher Länge leer.</summary>
    ['{53100340-DD9F-4817-8007-982D107FD387}']
    function Combine(const ABlack, AWhite: TArray<Cardinal>): TArray<Cardinal>;
  end;

implementation

end.
