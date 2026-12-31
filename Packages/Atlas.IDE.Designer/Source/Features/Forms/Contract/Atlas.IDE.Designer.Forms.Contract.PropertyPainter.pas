/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.PropertyPainter: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.PropertyPainter (#3093): Datentypen und die Schnittstelle der Logik,
/// über die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die
/// Zugänge TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic
/// (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.PropertyPainter;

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
    /// <summary>Eigenschaft APath mit dem Typ ATypeName; AIsEvent: Ereignis.</summary>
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
    /// <summary>Gruppen aus „font, colors, …“; unbekannte Namen fallen weg.</summary>
    ['{4301E064-836F-4FF3-80F7-5869CA1FAAA9}']
    function ParseGroups(const AText: string): TAtlasPaintGroups;
    /// <summary>Zeilen für den Dialog in Gruppenreihenfolge.</summary>
    function Rows(const AProperties: TArray<TAtlasPaintProperty>): TArray<TAtlasPaintRow>;
    /// <summary>Häkchen je Zeile: gemerkte Pfade (AHasRemembered) oder die Gruppen AGroups.</summary>
    function Preselect(const ARows: TArray<TAtlasPaintRow>; AGroups: TAtlasPaintGroups;
      const ARemembered: TArray<string>; AHasRemembered: Boolean): TArray<Boolean>;
    /// <summary>Gewählte Eigenschaften: Blätter mit Häkchen oder unter einem Knoten mit Häkchen.</summary>
    function Chosen(const ARows: TArray<TAtlasPaintRow>; const AChecked: TArray<Boolean>): TArray<string>;
    /// <summary>Pfade aus AChosen, die AQuelle und das Ziel mit gleichem Typ haben; ASkipped: die übrigen.</summary>
    function Match(const ASource: TArray<TAtlasPaintProperty>; const AChosen: TArray<string>;
      const ATarget: TArray<TAtlasPaintProperty>; out ASkipped: TArray<string>): TArray<string>;
  end;

  /// <summary>Zuletzt übertragene Eigenschaften je Klasse mit Speicherform als JSON.</summary>
  IAtlasPaintMemory = interface
    /// <summary>Gemerkte Pfade für AClass; False ohne Eintrag.</summary>
    ['{D14E87F3-C550-43FC-A0C1-561F2A3A16A2}']
    function TryGet(const AClass: string; out APaths: TArray<string>): Boolean;
    /// <summary>Merkt die gewählten Pfade APaths für die Klasse AClass.</summary>
    procedure Put(const AClass: string; const APaths: TArray<string>);
    /// <summary>Gemerkte Pfade als JSON.</summary>
    function ToJson: string;
    /// <summary>Ersetzt den Inhalt; False bei unbrauchbarem Text (Inhalt dann leer).</summary>
    function LoadJson(const AText: string): Boolean;
  end;

  /// <summary>Legt Gedächtnisse des Eigenschaftspinsels an.</summary>
  IAtlasPaintMemories = interface
    /// <summary>Neuer, leerer Speicher der gewählten Eigenschaften.</summary>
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
