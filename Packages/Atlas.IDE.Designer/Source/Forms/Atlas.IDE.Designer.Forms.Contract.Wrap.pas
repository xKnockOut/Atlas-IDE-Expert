unit Atlas.IDE.Designer.Forms.Contract.Wrap;

// Vertrag zu Atlas.IDE.Designer.Forms.Wrap (#3093): Datentypen und die Schnittstelle der Logik, über die das Hosting
// des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge TAtlasLayoutLogic,
// TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Anchors;

type
  TAtlasGridCells = record
    Columns: Integer;
    Rows: Integer;
    /// <summary>Indizes der Controls in Zellenreihenfolge (zeilenweise).</summary>
    Order: TArray<Integer>;
  end;

  /// <summary>Logik von TAtlasContainerWrap für das Hosting.</summary>
  IAtlasContainerWrap = interface
    ['{12C6553B-3232-44E6-8C1D-E6BB7C6078ED}']
    function ContainerBounds(const ABounds: TArray<TRect>; APadding, ACaptionHeight: Integer): TRect;
    function IntoContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
    function OutOfContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
    function ByTabOrder(const ATabOrders: TArray<Integer>): TArray<Integer>;
    function UnwrapTabOrders(AContainerTabOrder: Integer;
      const AChildOrders: TArray<Integer>): TArray<Integer>;
    function ContainerAnchors(const AChildAnchors: TArray<TAtlasAnchorSet>): TAtlasAnchorSet;
    function GridCells(const ABounds: TArray<TRect>): TAtlasGridCells;
    function References(const ASource, AName: string): TArray<Integer>;
    function PrefixFor(const AClassName: string): string;
  end;

  /// <summary>Logik von TAtlasWrapOrder für das Hosting.</summary>
  IAtlasWrapOrder = interface
    ['{35C34029-692C-4A8F-9AF6-F1F502F7300C}']
    function UniqueName(const AName: string; const AExists: TFunc<string, Boolean>): string;
    function SheetName(const AContainerName, AContainerClass: string): string;
    function ClassNames(const ABuiltIn: array of string; const AExtra: string): TArray<string>;
    function WrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
    function UnwrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
    function ContainerTabOrder(const AChildTabs: TArray<Integer>): Integer;
    procedure TabbedChildren(const ANames: TArray<string>; const ATabs: TArray<Integer>;
      out ATabbedNames: TArray<string>; out ATabbedTabs: TArray<Integer>);
    function ReferenceText(const ASource: string; const ALines: TArray<Integer>; AMax: Integer): string;
  end;

implementation

end.
