/// <summary>Gemeinsamer Stand des Frames „Atlas-Architektur“ für Aufbau, Füllen und Ereignisse.</summary>
/// <remarks>
/// Gemeinsamer Stand des Frames „Atlas-Architektur“ (#1118, #3096): die
/// Steuerelemente (TAtlasArchParts), die Rückrufe an die IDE-Schicht, die
/// gezeigten Daten und die Ereignisse der Steuerelemente. Die Records gehören
/// TAtlasArchitectureFrame; TAtlasArchFrameData reicht sie an Aufbau
/// (Frame.Build), Füllen (Frame.Fill) und Ereignisse (Frame.Events) weiter.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Frame.Data;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.IDE.Analysis.Architecture.Contract,
  Atlas.IDE.Analysis.Architecture.Hosting.ModelView,
  Atlas.IDE.Analysis.Architecture.Hosting.Map,
  Atlas.IDE.Analysis.Architecture.Hosting.Slider,
  Atlas.Vcl.Controls.BarCustomizer;

const
  cScopeValues: array[0..1] of string = ('projectGroup', 'project');
  /// <summary>Spalten der Tabelle „Zentrale Units“ in Reihenfolge der Anzeige.</summary>
  cCentralColumns: array[0..5] of TAtlasArchColumn = (TAtlasArchColumn.Name, TAtlasArchColumn.Subsystem,
    TAtlasArchColumn.Direct, TAtlasArchColumn.Total, TAtlasArchColumn.Uses_, TAtlasArchColumn.Role);

type
  /// <summary>Sortierung der Tabelle „Zentrale Units“.</summary>
  TAtlasArchSort = record
    Column: TAtlasArchColumn;
    Descending: Boolean;
  end;

  /// <summary>Steuerelemente des Frames (für die IDE-Schicht, Tests und Bildschirmleser).</summary>
  TAtlasArchParts = record
    Top: TFlowPanel;
    Refresh: TButton;
    Save: TButton;
    SaveState: TButton;
    Compare: TButton;
    Scope: TComboBox;
    LibraryUnits: TCheckBox;
    ResolutionCaption: TLabel;
    Resolution: TAtlasResolutionSlider;
    ResolutionInfo: TLabel;
    Filter: TEdit;
    Pages: TPageControl;
    /// <summary>Reiter in Reihenfolge; CreateWnd hängt sie ein (das braucht das Fenster des PageControls).
    /// </summary>
    Sheets: TArray<TTabSheet>;
    MapBar: TPanel;
    Fit: TButton;
    Names: TCheckBox;
    ImplementationUses: TCheckBox;
    MarkCycles: TCheckBox;
    Changes: TCheckBox;
    SubsystemsButton: TButton;
    SubsystemsMenu: TPopupMenu;
    Map: TAtlasArchitectureMap;
    Info: TLabel;
    /// <summary>Zuordnung der gewählten Unit (#1368), links neben der Karte.</summary>
    Assignment: TPaintBox;
    /// <summary>Bereich mit der Erklärung der Zuordnung links neben dem Diagramm (scrollbar).</summary>
    AssignmentBox: TScrollBox;
    AssignmentSplit: TSplitter;
    SubsystemsBar: TPanel;
    ExplainButton: TButton;
    Explanation: TLabel;
    Central: TListView;
    Subsystems: TTreeView;
    Cycles: TTreeView;
    CrossLinks: TListView;
    CompareBar: TPanel;
    CompareInfo: TLabel;
    ClearCompare: TButton;
    Comparison: TTreeView;
    Status: TLabel;
  end;
  PAtlasArchParts = ^TAtlasArchParts;

  /// <summary>Rückrufe an die IDE-Schicht.</summary>
  TAtlasArchHandlers = record
    OnRefresh: TProc;
    OnSave: TProc<string>;
    OnSaveState: TProc<string>;
    OnCompare: TProc<string>;
    OnClearComparison: TProc;
    OnScopeChanged: TProc<string>;
    OnLibraryChanged: TProc<Boolean>;
    OnResolutionChanged: TProc<Double>;
    OnRenameSubsystems: TProc;
    OnOpenUnit: TProc<string>;
    OnOpenLocation: TProc<string, Integer, Integer>;
    OnUnitRelations: TProc<string>;
  end;
  PAtlasArchHandlers = ^TAtlasArchHandlers;

  /// <summary>Gezeigte Daten, Einstellungen und Zeilen der Listen.</summary>
  TAtlasArchState = record
    /// <summary>Leiste anpassen (#3546); gehört dem Frame.</summary>
    Bars: TAtlasBarCustomizer;
    Model: TAtlasArchitectureModel;
    HasModel: Boolean;
    MessageText: string;
    /// <summary>'projectGroup' oder 'project'; gilt auch ohne Fenster.</summary>
    ScopeValue: string;
    IncludeLibrary: Boolean;
    ShowResolution: Boolean;
    Updating: Boolean;
    Sort: TAtlasArchSort;
    /// <summary>Gezeigte Zeilen der Tabelle „Zentrale Units“ (Nummern der Units).</summary>
    CentralRows: TArray<Integer>;
    /// <summary>uses-Einträge der Bäume und der Querverbindungen; Data eines Knotens = Nummer + 1.</summary>
    Links: TArray<TAtlasArchLink>;
    CrossRows: TArray<Integer>;
  end;
  PAtlasArchState = ^TAtlasArchState;

  /// <summary>Ereignisse der Steuerelemente, die der Aufbau einhängt (TAtlasArchFrameEvents.Bind).</summary>
  TAtlasArchEventHandlers = record
    AssignmentPaint: TNotifyEvent;
    CentralColumnClick: TLVColumnClickEvent;
    CentralDblClick: TNotifyEvent;
    ClearCompareClick: TNotifyEvent;
    CompareClick: TNotifyEvent;
    CrossDblClick: TNotifyEvent;
    ExplainClick: TNotifyEvent;
    FilterChange: TNotifyEvent;
    FitClick: TNotifyEvent;
    FlagClick: TNotifyEvent;
    LibraryClick: TNotifyEvent;
    ListKeyDown: TKeyEvent;
    RefreshClick: TNotifyEvent;
    SaveClick: TNotifyEvent;
    SaveStateClick: TNotifyEvent;
    ScopeChange: TNotifyEvent;
    SubsystemsClick: TNotifyEvent;
    TreeDblClick: TNotifyEvent;
    TreeKeyDown: TKeyEvent;
    /// <summary>Unit öffnen (Doppelklick in der Karte).</summary>
    OpenUnit: TProc<Integer>;
  end;

  /// <summary>Zugriff auf Steuerelemente, Rückrufe und Stand des Frames für Aufbau, Füllen und Ereignisse;
  /// gehört dem Frame.</summary>
  TAtlasArchFrameData = class(TComponent)
  private
    FFrame: TFrame;
    FParts: PAtlasArchParts;
    FHandlers: PAtlasArchHandlers;
    FState: PAtlasArchState;
    FEvents: TAtlasArchEventHandlers;
  public
    /// <summary>Merkt sich Frame und die Zeiger auf Steuerelemente, Rückrufe und Zustand; der Frame ist
    /// Besitzer.</summary>
    constructor Create(AFrame: TFrame; AParts: PAtlasArchParts; AHandlers: PAtlasArchHandlers;
      AState: PAtlasArchState); reintroduce;
    /// <summary>Frame, zu dem der Stand gehört.</summary>
    property Frame: TFrame read FFrame;
    /// <summary>Steuerelemente des Frames (Record von TAtlasArchitectureFrame).</summary>
    property Parts: PAtlasArchParts read FParts;
    /// <summary>Rückrufe an die IDE-Schicht (Record von TAtlasArchitectureFrame).</summary>
    property Handlers: PAtlasArchHandlers read FHandlers;
    /// <summary>Gezeigte Daten und Zustand der Ansicht (Record von TAtlasArchitectureFrame).</summary>
    property State: PAtlasArchState read FState;
    /// <summary>Ereignismethoden für die Steuerelemente; TAtlasArchFrameEvents.Bind setzt sie.</summary>
    property Events: TAtlasArchEventHandlers read FEvents write FEvents;
  end;

implementation

constructor TAtlasArchFrameData.Create(AFrame: TFrame; AParts: PAtlasArchParts; AHandlers: PAtlasArchHandlers;
  AState: PAtlasArchState);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FParts := AParts;
  FHandlers := AHandlers;
  FState := AState;
end;

end.
