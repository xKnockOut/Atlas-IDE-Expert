unit Atlas.IDE.Designer.Forms.Contract.Groups;

// Vertrag zu Atlas.IDE.Designer.Forms.Groups (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets;

type
  /// <summary>Lage und Klasse einer Komponente für die Kopie-Erkennung.</summary>
  TAtlasGroupShape = record
    Name: string;
    ClassName: string;
    Bounds: TRect;
    class function Create(const AName, AClassName: string; const ABounds: TRect): TAtlasGroupShape; static;
  end;

  /// <summary>Konstanten von TAtlasDesignerGroups, die auch das Hosting braucht.</summary>
  TAtlasDesignerGroupsConsts = record
  public const
    cMinMembers = 2;
  end;

  /// <summary>Logik von TAtlasGroupRules für das Hosting.</summary>
  IAtlasGroupRules = interface
    ['{E0A8465E-2C6D-40C5-883C-B5ADC81515FA}']
    function FormKey(const AFormFile: string; AShared: Boolean): string;
    function StorePath(const AFormFile: string; AShared: Boolean; const ALocalData, ATemp: string): string;
    function Touches(const AMembers, ASelected: TArray<string>): Boolean;
    function SecondClick(ADoubleClickMode: Boolean; const ANames: TArray<string>; const ASingle: string;
      AElapsedMs, ADoubleClickMs: UInt64): Boolean;
    function Frame(const ABounds: TArray<TRect>; AGap: Integer): TRect;
    function TopLeft(const ABounds: TArray<TRect>): Integer;
  end;

  /// <summary>Gruppen der Komponenten je Formular mit Speicherform als JSON.</summary>
  IAtlasDesignerGroups = interface
    ['{48754280-0E4C-4A8A-AC00-383C62125DCB}']
    function GroupsOf(const AForm: string): TArray<TAtlasSelectionSet>;
    function Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
    function Ungroup(const AForm, AMember: string): Boolean;
    function IndexOf(const AForm, AMember: string): Integer;
    function Expand(const AForm: string; const ASelection: TArray<string>): TArray<string>;
    procedure ComponentRenamed(const AForm, AOldName, ANewName: string);
    procedure ComponentDeleted(const AForm, AName: string);
    procedure Restore(const AForm: string; const AGroups: TArray<TAtlasSelectionSet>);
    function AddCopy(const AForm: string; const AGroupShapes: TArray<TArray<TAtlasGroupShape>>;
      const ANew: TArray<TAtlasGroupShape>): Integer;
    function ToJson: string;
    function LoadJson(const AText: string): Boolean;
    function GetChanged: Boolean;
    procedure SetChanged(const AValue: Boolean);
    property Changed: Boolean read GetChanged write SetChanged;
  end;

  /// <summary>Legt Gruppenspeicher an und prüft Gruppen ohne Zustand.</summary>
  IAtlasGroupStores = interface
    ['{2BC5BA8D-907A-4EEB-B8B2-A3D841BBB573}']
    function New: IAtlasDesignerGroups;
    function SameParent(const AParents: TArray<string>): Boolean;
    function SuggestName(const AMembers: TArray<string>; const AFirstLabel: string): string;
    function IsCopy(const AGroup, ANew: TArray<TAtlasGroupShape>): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math;


{ TAtlasGroupShape }

class function TAtlasGroupShape.Create(const AName, AClassName: string; const ABounds: TRect): TAtlasGroupShape;
begin
  Result.Name := AName;
  Result.ClassName := AClassName;
  Result.Bounds := ABounds;
end;

end.
