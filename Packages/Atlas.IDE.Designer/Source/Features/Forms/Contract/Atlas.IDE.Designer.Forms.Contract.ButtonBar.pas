/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.ButtonBar: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.ButtonBar (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.ButtonBar;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasButtonRole = (Other, Ok, Cancel, Apply, Help);
  TAtlasButtonBarPosition = (BottomRight, BottomLeft, RightTop, RightBottom);
  TAtlasButtonAnchor = (Left, Top, Right, Bottom);
{$SCOPEDENUMS OFF}

  TAtlasButtonAnchors = set of TAtlasButtonAnchor;

  /// <summary>Logik von TAtlasButtonBar für das Hosting.</summary>
  IAtlasButtonBar = interface
    /// <summary>Rolle nach ModalResult, dann nach ATerms („ok=OK|Speichern; cancel=Abbrechen“, eigene zuerst, dann die
    /// Beschriftungen beider Sprachen) und den eingebauten Komponentennamen.</summary>
    ['{516F1E40-6692-4DB1-88FC-A61E267783E5}']
    function RoleOf(const AName, ACaption: string; AModalResult: Integer; const ATerms: string): TAtlasButtonRole;
    /// <summary>Name der Rolle ARole (ok, cancel, apply, help, other).</summary>
    function RoleName(ARole: TAtlasButtonRole): string;
    /// <summary>Position aus bottomRight, bottomLeft, rightTop, rightBottom; sonst BottomRight.</summary>
    function PositionOf(const AText: string): TAtlasButtonBarPosition;
    /// <summary>Indizes in der neuen Reihenfolge; gleiche Rollen und „other“ behalten ihre bisherige Folge.</summary>
    function Order(const ARoles: TArray<TAtlasButtonRole>; const AOrder: string): TArray<Integer>;
    /// <summary>Lage von ACount Knöpfen der Größe ASize im Rechteck AClient.</summary>
    function Layout(ACount: Integer; const ASize: TSize; APosition: TAtlasButtonBarPosition; const AClient: TRect;
      AMargin, AGap: Integer): TArray<TRect>;
    /// <summary>Anchors der Knöpfe für die Position APosition.</summary>
    function AnchorsOf(APosition: TAtlasButtonBarPosition): TAtlasButtonAnchors;
    /// <summary>Häufigste Höhe; bei Gleichstand die zuerst genannte, ohne Höhen 0.</summary>
    function CommonHeight(const AHeights: TArray<Integer>): Integer;
    /// <summary>Setzt der Handler AMethod in ASource ModalResult selbst oder ruft er Close auf?</summary>
    function HandlerCloses(const ASource, AMethod: string): Boolean;
  end;

implementation

end.
