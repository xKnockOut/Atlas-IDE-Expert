unit Atlas.IDE.Designer.Forms.Contract.SelectionSets;

// Vertrag zu Atlas.IDE.Designer.Forms.SelectionSets (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Classes,
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  /// <summary>Aktionen im Untermenü eines Satzes, in der Reihenfolge des Menüs.</summary>
  TAtlasSetAction = (Restore, Add, Remove, Overwrite, Extend, Rename, Up, Down, Delete);
{$SCOPEDENUMS OFF}

  TAtlasSelectionSet = record
    Name: string;
    Members: TArray<string>;
    class function Create(const AName: string; const AMembers: TArray<string>): TAtlasSelectionSet; static;
  end;

  /// <summary>Konstanten von TAtlasSetMenu, die auch das Hosting braucht.</summary>
  TAtlasSetMenuConsts = record
  public const
    /// <summary>Tag des Eintrags „Auswahl speichern …“.</summary>
    cSaveTag = -1;
  end;

  /// <summary>Logik von TAtlasSetMenu für das Hosting.</summary>
  IAtlasSetMenu = interface
    ['{4D2347B7-B96E-4556-9BA2-2152818F501E}']
    function TagOf(AIndex: Integer; AAction: TAtlasSetAction): Integer;
    function TryDecode(ATag: Integer; out AIndex: Integer; out AAction: TAtlasSetAction): Boolean;
    function ClickAction(AAction: TAtlasSetAction; AShift, ACtrl: Boolean): TAtlasSetAction;
    function Selects(AAction: TAtlasSetAction): Boolean;
    function Enabled(AAction: TAtlasSetAction; AMemberCount: Integer): Boolean;
    function BreakBefore(AAction: TAtlasSetAction): Boolean;
    function ShortcutIndex(AKey: Word; ACtrlShift: Boolean): Integer;
    function Combined(const ACurrent, ASet: TArray<TComponent>; AAction: TAtlasSetAction): TArray<TComponent>;
  end;

  /// <summary>Auswahlsätze je Formular mit Speicherform als JSON.</summary>
  IAtlasSelectionSets = interface
    ['{213B56F5-300A-40B8-AB06-6EDFF7D205A6}']
    function SetsOf(const AForm: string): TArray<TAtlasSelectionSet>;
    function Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
    procedure Replace(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    procedure Extend(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    procedure Rename(const AForm: string; AIndex: Integer; const AName: string);
    procedure Delete(const AForm: string; AIndex: Integer);
    procedure Move(const AForm: string; AIndex, ADelta: Integer);
    procedure ComponentRenamed(const AForm, AOldName, ANewName: string);
    procedure ComponentDeleted(const AForm, AName: string);
    function ToJson: string;
    function LoadJson(const AText: string): Boolean;
    function GetChanged: Boolean;
    procedure SetChanged(const AValue: Boolean);
    property Changed: Boolean read GetChanged write SetChanged;
  end;

  /// <summary>Legt Speicher für Auswahlsätze an und rechnet ohne Zustand.</summary>
  IAtlasSelectionSetStores = interface
    ['{719859E1-D76B-47FC-962B-B90D4897C70D}']
    function New: IAtlasSelectionSets;
    function ShortcutOf(AIndex: Integer): Integer;
    function SuggestName(const AMembers: TArray<string>): string;
    function Missing(const ASet: TAtlasSelectionSet; const AExisting: TArray<string>): TArray<string>;
    function StorePath(const AFormFile: string; AShared: Boolean; const ALocalData, ATemp: string): string;
    function FormKey(const AFormFile: string; AShared: Boolean): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON;


{ TAtlasSelectionSet }

class function TAtlasSelectionSet.Create(const AName: string; const AMembers: TArray<string>): TAtlasSelectionSet;
begin
  Result.Name := AName;
  Result.Members := AMembers;
end;

end.
