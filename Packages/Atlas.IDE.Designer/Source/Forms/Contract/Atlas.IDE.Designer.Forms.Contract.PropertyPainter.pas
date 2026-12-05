unit Atlas.IDE.Designer.Forms.Contract.PropertyPainter;

// Vertrag zu Atlas.IDE.Designer.Forms.PropertyPainter (#3093): Datentypen und die Schnittstelle der Logik, über die
// das Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  TAtlasPaintGroup = (Font, Colors, Size, Position, Layout, Text, Behavior, Events, Other);
  TAtlasPaintRowKind = (Header, Node, Leaf);
{$SCOPEDENUMS OFF}

  TAtlasPaintGroups = set of TAtlasPaintGroup;

  TAtlasPaintProperty = record
    /// <summary>Pfad mit Punkten für verschachtelte Eigenschaften (Font.Style).</summary>
    Path: string;
    TypeName: string;
    IsEvent: Boolean;
    class function Create(const APath, ATypeName: string; AIsEvent: Boolean): TAtlasPaintProperty; static;
  end;

  TAtlasPaintRow = record
    Kind: TAtlasPaintRowKind;
    Group: TAtlasPaintGroup;
    /// <summary>Pfad der Eigenschaft bzw. des Knotens; leer bei Überschriften.</summary>
    Path: string;
    /// <summary>Index des Knotens, unter dem die Zeile steht; -1 ohne.</summary>
    Parent: Integer;
  end;

  /// <summary>Logik von TAtlasPropertyPainter für das Hosting.</summary>
  IAtlasPropertyPainter = interface
    ['{4301E064-836F-4FF3-80F7-5869CA1FAAA9}']
    function ParseGroups(const AText: string): TAtlasPaintGroups;
    function Rows(const AProperties: TArray<TAtlasPaintProperty>): TArray<TAtlasPaintRow>;
    function Preselect(const ARows: TArray<TAtlasPaintRow>; AGroups: TAtlasPaintGroups;
      const ARemembered: TArray<string>; AHasRemembered: Boolean): TArray<Boolean>;
    function Chosen(const ARows: TArray<TAtlasPaintRow>; const AChecked: TArray<Boolean>): TArray<string>;
    function Match(const ASource: TArray<TAtlasPaintProperty>; const AChosen: TArray<string>;
      const ATarget: TArray<TAtlasPaintProperty>; out ASkipped: TArray<string>): TArray<string>;
  end;

  /// <summary>Zuletzt übertragene Eigenschaften je Klasse mit Speicherform als JSON.</summary>
  IAtlasPaintMemory = interface
    ['{D14E87F3-C550-43FC-A0C1-561F2A3A16A2}']
    function TryGet(const AClass: string; out APaths: TArray<string>): Boolean;
    procedure Put(const AClass: string; const APaths: TArray<string>);
    function ToJson: string;
    function LoadJson(const AText: string): Boolean;
  end;

  /// <summary>Legt Gedächtnisse des Eigenschaftspinsels an.</summary>
  IAtlasPaintMemories = interface
    ['{7C222EB6-A7DE-4D1E-B4B2-2B45234E15DA}']
    function New: IAtlasPaintMemory;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.StrUtils;


{ TAtlasPaintProperty }

class function TAtlasPaintProperty.Create(const APath, ATypeName: string; AIsEvent: Boolean): TAtlasPaintProperty;
begin
  Result.Path := APath;
  Result.TypeName := ATypeName;
  Result.IsEvent := AIsEvent;
end;

end.
