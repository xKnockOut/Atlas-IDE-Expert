/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Wrap: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Wrap (#3093): Datentypen und die Schnittstelle der Logik, über die das
/// Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.
/// </remarks>
unit Atlas.IDE.Designer.Forms.Contract.Wrap;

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
    /// <summary>Lage des neuen Containers im Parent.</summary>
    ['{12C6553B-3232-44E6-8C1D-E6BB7C6078ED}']
    function ContainerBounds(const ABounds: TArray<TRect>; APadding, ACaptionHeight: Integer): TRect;
    /// <summary>Lage im Container: AClientOffset ist der Abstand des Clients zur Außenkante.</summary>
    function IntoContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
    /// <summary>Lage im Parent des Containers (Auflösen).</summary>
    function OutOfContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
    /// <summary>Indizes nach TabOrder.</summary>
    function ByTabOrder(const ATabOrders: TArray<Integer>): TArray<Integer>;
    /// <summary>Neue TabOrder der Kinder beim Auflösen: ab der des Containers, in ihrer Reihenfolge.</summary>
    function UnwrapTabOrders(AContainerTabOrder: Integer;
      const AChildOrders: TArray<Integer>): TArray<Integer>;
    /// <summary>Anchors des Containers: was alle Kinder gemeinsam haben, mindestens links oder rechts und oben oder
    /// unten.</summary>
    function ContainerAnchors(const AChildAnchors: TArray<TAtlasAnchorSet>): TAtlasAnchorSet;
    /// <summary>Zeilen, Spalten und Reihenfolge der Rechtecke ABounds als Raster.</summary>
    function GridCells(const ABounds: TArray<TRect>): TAtlasGridCells;
    /// <summary>Zeilen (ab 1) im Quelltext, die AName als Wort nennen, ohne Deklaration und Kommentar.</summary>
    function References(const ASource, AName: string): TArray<Integer>;
    /// <summary>Namenspräfix für einen Container der Klasse AClassName.</summary>
    function PrefixFor(const AClassName: string): string;
  end;

  /// <summary>Logik von TAtlasWrapOrder für das Hosting.</summary>
  IAtlasWrapOrder = interface
    /// <summary>AName, sonst AName2, AName3, … bis AExists den Namen nicht kennt.</summary>
    ['{35C34029-692C-4A8F-9AF6-F1F502F7300C}']
    function UniqueName(const AName: string; const AExists: TFunc<string, Boolean>): string;
    /// <summary>Vorschlag für die Seite eines neuen PageControls: Präfix der Seite und, was im Namen des Containers
    /// nach dessen Präfix steht (pgcDaten → tshDaten).</summary>
    function SheetName(const AContainerName, AContainerClass: string): string;
    /// <summary>Menü: eingebaute Klassen, dann die aus AExtra (Komma oder Semikolon) ohne Doppelte.</summary>
    function ClassNames(const ABuiltIn: array of string; const AExtra: string): TArray<string>;
    /// <summary>Z-Reihenfolge nach dem Einpacken: der Container an der Stelle des obersten Kinds, die Kinder nicht mehr
    /// im Parent.</summary>
    function WrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
    /// <summary>Z-Reihenfolge nach dem Auflösen: an der Stelle des Containers seine Kinder.</summary>
    function UnwrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
    /// <summary>TabOrder des neuen Containers: die kleinste der Kinder (-1 ohne).</summary>
    function ContainerTabOrder(const AChildTabs: TArray<Integer>): Integer;
    /// <summary>Kinder mit TabOrder (ATabs[i] >= 0): Namen und TabOrder in ihrer Reihenfolge.</summary>
    procedure TabbedChildren(const ANames: TArray<string>; const ATabs: TArray<Integer>;
      out ATabbedNames: TArray<string>; out ATabbedTabs: TArray<Integer>);
    /// <summary>Zeilen ALines (ab 1) aus ASource als „Zeile: Text“, je in einer neuen Zeile, höchstens AMax.</summary>
    function ReferenceText(const ASource: string; const ALines: TArray<Integer>; AMax: Integer): string;
  end;

implementation

end.
