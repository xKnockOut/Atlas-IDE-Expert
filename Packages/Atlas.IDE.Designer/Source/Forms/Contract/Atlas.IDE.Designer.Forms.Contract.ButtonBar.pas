unit Atlas.IDE.Designer.Forms.Contract.ButtonBar;

// Vertrag zu Atlas.IDE.Designer.Forms.ButtonBar (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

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
    ['{516F1E40-6692-4DB1-88FC-A61E267783E5}']
    function RoleOf(const AName, ACaption: string; AModalResult: Integer; const ATerms: string): TAtlasButtonRole;
    function RoleName(ARole: TAtlasButtonRole): string;
    function PositionOf(const AText: string): TAtlasButtonBarPosition;
    function Order(const ARoles: TArray<TAtlasButtonRole>; const AOrder: string): TArray<Integer>;
    function Layout(ACount: Integer; const ASize: TSize; APosition: TAtlasButtonBarPosition; const AClient: TRect;
      AMargin, AGap: Integer): TArray<TRect>;
    function AnchorsOf(APosition: TAtlasButtonBarPosition): TAtlasButtonAnchors;
    function CommonHeight(const AHeights: TArray<Integer>): Integer;
    function HandlerCloses(const ASource, AMethod: string): Boolean;
  end;

implementation

end.
