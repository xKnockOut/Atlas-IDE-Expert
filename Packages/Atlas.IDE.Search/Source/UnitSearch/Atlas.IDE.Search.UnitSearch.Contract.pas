unit Atlas.IDE.Search.UnitSearch.Contract;

// Vertrag des Features „Units suchen“ (#777, #786): Einträge, Anfrage, Zeilen, Vorschau, Abschnitte und „Unit
// verwenden“ als reine Daten; die Logik, die Fenster und Befehle (Hosting) brauchen, als IAtlasUnitSearchLogic, der
// gemerkte Zustand des Fensters als IAtlasUnitSearchState. Zuletzt benutzte Units (#2288) kommen aus dem Verlauf von
// „Schnell öffnen“ (IAtlasRecentFiles in Base). Die Umsetzung (Atlas.IDE.Search.UnitSearch.Logic) erzeugt
// die Shell und reicht sie über TAtlasIdeUnitSearch.Install hinein.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Base.Foundation.RecentFiles;

const
  /// <summary>Befehl des Servers für „Unit verwenden“.</summary>
  cAtlasUseUnitCommand = 'atlas.useUnitInfo';
  /// <summary>Filter für „Formulare“.</summary>
  cAtlasUnitFormsFilter = 't:form|frame|dm';
  /// <summary>Schlüssel der Gruppe „Zuletzt“ (#2288); kein Projekt- oder Ordnername sieht so aus.</summary>
  cAtlasUnitRecentGroup = '<recent>';
  /// <summary>Name der Ablage des Zustands im Protokoll (TAtlasDataFile); hier, damit Hosting ihn ohne die
  /// Root-Unit State kennt (Rollenmatrix).</summary>
  cUnitSearchStateKind = 'Zustand von Units suchen';

type
{$SCOPEDENUMS ON}
  TAtlasUnitKind = (Unit_, Form, Frame, DataModule, Test, Include);
  TAtlasUnitOrigin = (Active, Group, SearchPath, Library_);
  TAtlasUnitGrouping = (None, Project, Folder);
  TAtlasUnitPathStyle = (Relative, Compact, Absolute);
  /// <summary>Alter eines Eintrags in „Zuletzt“ (#2288): unbekannt, gerade eben, Minuten, Stunden, gestern, Tage.
  /// </summary>
  TAtlasUnitAge = (Unknown, JustNow, Minutes, Hours, Yesterday, Days);
{$SCOPEDENUMS OFF}
  TAtlasUnitKinds = set of TAtlasUnitKind;
  TAtlasUnitOrigins = set of TAtlasUnitOrigin;

  TAtlasUnitEntry = record
    Name: string;
    FileName: string;
    /// <summary>Projekt für Gruppe und Kennzeichen: das aktive, wenn die Unit dazugehört, sonst das erste.</summary>
    Project: string;
    Projects: TArray<string>;
    Origin: TAtlasUnitOrigin;
    Kind: TAtlasUnitKind;
    /// <summary>Im Editor geöffnet (setzt die IDE-Schicht).</summary>
    IsOpen: Boolean;
    /// <summary>Name in Großschrift für die Suche (setzt SortByName; sonst bestimmt Order ihn je Aufruf).</summary>
    UpperName: string;
    /// <summary>Caption des Formulars (#1310); '' ohne oder wenn die Suche sie nicht abfragt.</summary>
    Caption: string;
    /// <summary>Caption in Großschrift (setzt SortByName wie UpperName).</summary>
    UpperCaption: string;
    /// <summary>Platz im Verlauf von „Schnell öffnen“ (#2288): 1 = zuletzt geöffnet, 0 = nicht im Verlauf (setzt
    /// MarkRecent).</summary>
    Recent: Integer;
    /// <summary>Zuletzt geöffnet; 0, wenn unbekannt.</summary>
    Opened: TDateTime;
  end;
  TAtlasUnitEntries = TArray<TAtlasUnitEntry>;

  TAtlasUnitQuery = record
    /// <summary>Suchwörter ohne Filter; jedes muss passen.</summary>
    Words: TArray<string>;
    Projects: TArray<string>;
    NotProjects: TArray<string>;
    Kinds: TAtlasUnitKinds;
    NotKinds: TAtlasUnitKinds;
  end;

  /// <summary>Zeile der Liste: Gruppenkopf oder Eintrag.</summary>
  TAtlasUnitRow = record
    IsGroup: Boolean;
    /// <summary>Schlüssel der Gruppe (Projektname bzw. relativer Ordner; '' = ohne).</summary>
    Group: string;
    /// <summary>Treffer der Gruppe (nur beim Kopf).</summary>
    Count: Integer;
    Collapsed: Boolean;
    /// <summary>Index in die Einträge; -1 beim Kopf.</summary>
    Entry: Integer;
    /// <summary>Kopf oder Eintrag der Gruppe „Zuletzt“ (#2288); Group ist dann cAtlasUnitRecentGroup.</summary>
    Recent: Boolean;
  end;
  TAtlasUnitRows = TArray<TAtlasUnitRow>;

  /// <summary>Gruppierung der Zeilen für TAtlasUnitSearch.Rows.</summary>
  TAtlasUnitLayout = record
    Grouping: TAtlasUnitGrouping;
    /// <summary>Wurzel für Ordnergruppen (Projektgruppe).</summary>
    Root: string;
    ActiveProject: string;
    /// <summary>Eingeklappte Gruppen (Schlüssel in Kleinschrift).</summary>
    Collapsed: TArray<string>;
    /// <summary>Gruppen nach dem besten Treffer statt alphabetisch (aktives Projekt zuerst).</summary>
    Searching: Boolean;
    /// <summary>Höchstens so viele Einträge in der Gruppe „Zuletzt“ oben, nur ohne Suchwörter (#2288); 0 = keine.
    /// </summary>
    Recent: Integer;
  end;

  TAtlasUnitSketchItem = record
    Name: string;
    TypeName: string;
    Caption: string;
    Left, Top, Width, Height, Depth: Integer;
  end;

  TAtlasUnitType = record
    Name: string;
    /// <summary>class, record, interface, enum, helper, object, type.</summary>
    Kind: string;
  end;

  TAtlasUnitPreview = record
    FileName: string;
    Header: string;
    Lines: Integer;
    /// <summary>0 wenn unbekannt.</summary>
    Modified: TDateTime;
    /// <summary>clean, modified, added, deleted, renamed, untracked, conflict; '' ohne Git.</summary>
    Git: string;
    Types: TArray<TAtlasUnitType>;
    /// <summary>Alle Typen im interface; Types kann gekürzt sein (#876).</summary>
    TypeCount: Integer;
    /// <summary>uses beider Abschnitte (#876).</summary>
    Uses_: TArray<string>;
    /// <summary>-1 wenn nicht abgefragt.</summary>
    UsedBy: Integer;
    UsedByUnits: TArray<string>;
    HasForm: Boolean;
    FormClass: string;
    FormCaption: string;
    FormWidth, FormHeight: Integer;
    FormItems: TArray<TAtlasUnitSketchItem>;
  end;

  TAtlasPreviewSection = (Path, Header, Form, Types, Uses_, UsedBy);

  /// <summary>Wahl von Hand; Auto = Atlas entscheidet.</summary>
  TAtlasSectionChoice = (Auto, HandOpen, HandClosed);

  TAtlasSectionState = (Hidden, Open, Collapsed, AutoCollapsed);

  TAtlasSectionChoices = array[TAtlasPreviewSection] of TAtlasSectionChoice;
  TAtlasSectionStates = array[TAtlasPreviewSection] of TAtlasSectionState;

  TAtlasSectionInput = record
    /// <summary>False: Abschnitt hat keinen Inhalt und wird nicht gezeigt.</summary>
    Present: Boolean;
    /// <summary>Höhe mit Überschrift und Inhalt.</summary>
    OpenHeight: Integer;
    /// <summary>Höhe nur der Überschrift.</summary>
    ClosedHeight: Integer;
  end;

  TAtlasSectionInputs = array[TAtlasPreviewSection] of TAtlasSectionInput;

{$SCOPEDENUMS ON}
  TAtlasUnitSearchMode = (Search, UseUnit, Forms);
  TAtlasUseUnitSection = (Interface_, Implementation_);
  TAtlasUseUnitCycleState = (None, Hint, Warning);
{$SCOPEDENUMS OFF}

  TAtlasUseUnitCycle = record
    Name: string;
    FileName: string;
    /// <summary>Kreis nur über interface-uses ("A → B → A"); '' ohne.</summary>
    InterfacePath: string;
    /// <summary>Kürzester Kreis über alle uses.</summary>
    Path: string;
  end;

  TAtlasUseUnitInfo = record
    Found: Boolean;
    UnitName: string;
    FileName: string;
    /// <summary>Einträge beider uses-Listen der aktiven Unit, wie geschrieben.</summary>
    InUses: TArray<string>;
    Cycles: TArray<TAtlasUseUnitCycle>;
    Generation: Int64;
  end;

  /// <summary>Zustand einer Zeile im Modus „Unit verwenden“.</summary>
  TAtlasUseUnitMark = record
    /// <summary>Steht schon in uses oder ist die aktive Unit selbst.</summary>
    InUses: Boolean;
    /// <summary>Index in TAtlasUseUnitInfo.Cycles; -1 ohne Kreis.</summary>
    Cycle: Integer;
  end;

  /// <summary>Gemerkter Zustand des Fensters (Lage, Vorschau, je Gruppe Filter und eingeklappte Gruppen).
  /// </summary>
  IAtlasUnitSearchState = interface
    ['{0FDB124B-6B40-4CE4-B90C-00ADFFFFA847}']
    function GetLeft: Integer;
    procedure SetLeft(AValue: Integer);
    function GetTop: Integer;
    procedure SetTop(AValue: Integer);
    function GetWidth: Integer;
    procedure SetWidth(AValue: Integer);
    function GetHeight: Integer;
    procedure SetHeight(AValue: Integer);
    function GetPreviewWidth: Integer;
    procedure SetPreviewWidth(AValue: Integer);
    function GetPreviewVisible: Boolean;
    procedure SetPreviewVisible(AValue: Boolean);
    function GetSections: TAtlasSectionChoices;
    function GetSection(ASection: TAtlasPreviewSection): TAtlasSectionChoice;
    procedure SetSection(ASection: TAtlasPreviewSection; AChoice: TAtlasSectionChoice);
    /// <summary>Eingeklappte Gruppen der Projektgruppe AGroupFile bei AGrouping.</summary>
    function Collapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping): TArray<string>;
    procedure SetCollapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping; const AKeys: TArray<string>);
    /// <summary>Gemerkte Filter der Projektgruppe; False ohne.</summary>
    function Filters(const AGroupFile: string; out AOrigins: TAtlasUnitOrigins; out AKinds: TAtlasUnitKinds): Boolean;
    procedure SetFilters(const AGroupFile: string; AOrigins: TAtlasUnitOrigins; AKinds: TAtlasUnitKinds);
    /// <summary>Zustand aus AFileName laden (fehlt die Datei, bleiben die Vorgaben).</summary>
    procedure Load(const AFileName: string);
    /// <summary>Zustand nach AFileName schreiben; False bei Fehler.</summary>
    function Save(const AFileName: string): Boolean;
    property Left: Integer read GetLeft write SetLeft;
    property Top: Integer read GetTop write SetTop;
    property Width: Integer read GetWidth write SetWidth;
    property Height: Integer read GetHeight write SetHeight;
    property PreviewWidth: Integer read GetPreviewWidth write SetPreviewWidth;
    property PreviewVisible: Boolean read GetPreviewVisible write SetPreviewVisible;
    property Sections: TAtlasSectionChoices read GetSections;
    property Section[ASection: TAtlasPreviewSection]: TAtlasSectionChoice read GetSection write SetSection;
  end;

  /// <summary>Logik von „Unit verwenden“ (TAtlasUseUnit) für Fenster und Befehle.</summary>
  IAtlasUseUnitLogic = interface
    ['{7834CA87-16D3-4E20-9E07-6D1EB6B04FF4}']
    function UseUnitArguments(const AUri: string): string;
    function ParseUseUnit(const AJson: string; out AInfo: TAtlasUseUnitInfo): Boolean;
    function UseUnitMarks(const AInfo: TAtlasUseUnitInfo; const AEntries: TAtlasUnitEntries): TArray<TAtlasUseUnitMark>;
    function CycleState(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): TAtlasUseUnitCycleState;
    function CyclePath(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
    function CycleVia(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
    function Addable(const AInfo: TAtlasUseUnitInfo; const AEntries: TArray<TAtlasUnitEntry>): TArray<TAtlasUnitEntry>;
    function UseUnitAddUsesArguments(const AUri: string; const ANames: TArray<string>;
      ASection: TAtlasUseUnitSection): string;
    function SectionText(ASection: TAtlasUseUnitSection): string;
  end;

  /// <summary>Logik von „Units suchen“ für Fenster und Befehle.</summary>
  IAtlasUnitSearchLogic = interface
    ['{398F9572-40D9-4CB9-96D2-ECDA932C9834}']
    // Einträge und Anfrage (TAtlasUnitSearch, TAtlasUnitQuery)
    function EntriesFromJson(const AValue: TJSONValue; const AActiveProject: string;
      const AUriToPath: TFunc<string, string>): TAtlasUnitEntries;
    function UnitsArguments(ACaptions: Boolean): string;
    function GroupingFromText(const AText: string): TAtlasUnitGrouping;
    function PathStyleFromText(const AText: string): TAtlasUnitPathStyle;
    function OriginsForScope(const AScope: string): TAtlasUnitOrigins;
    procedure SortByName(var AEntries: TAtlasUnitEntries);
    function Order(const AEntries: TAtlasUnitEntries; const AQuery: TAtlasUnitQuery; AOrigins: TAtlasUnitOrigins;
      AKinds: TAtlasUnitKinds; const ACandidates: TArray<Integer>; ACandidatesOnly: Boolean): TArray<Integer>;
    function Rows(const AEntries: TAtlasUnitEntries; const AOrder: TArray<Integer>;
      const ALayout: TAtlasUnitLayout): TAtlasUnitRows;
    function Layout(AGrouping: TAtlasUnitGrouping; const ARoot, AActiveProject: string;
      const ACollapsed: TArray<string>; ASearching: Boolean): TAtlasUnitLayout;
    function MiddleEllipsis(const AText: string; AMax: Integer): string;
    function DisplayPath(const AFileName, ARoot: string; AStyle: TAtlasUnitPathStyle; AMax: Integer): string;
    function ParseQuery(const AInput: string; ASyntax: Boolean): TAtlasUnitQuery;
    function IsFilter(const AToken: string): Boolean;
    function QueryHasWords(const AQuery: TAtlasUnitQuery): Boolean;
    function QueryNarrows(const AQuery, APrevious: TAtlasUnitQuery): Boolean;
    function PreviewFromJson(const AValue: TJSONValue; const AUriToPath: TFunc<string, string>): TAtlasUnitPreview;
    // Vorschau-Abschnitte (TAtlasPreviewSections)
    function ArrangeSections(const AInputs: TAtlasSectionInputs; const AChoices: TAtlasSectionChoices;
      AAvailable: Integer; AAutoCollapse: Boolean): TAtlasSectionStates;
    function SectionToggled(AState: TAtlasSectionState): TAtlasSectionChoice;
    function SectionIsOpen(AState: TAtlasSectionState): Boolean;
    /// <summary>Logik von „Unit verwenden“.</summary>
    function UseUnit: IAtlasUseUnitLogic;
    function FormKinds: TAtlasUnitKinds;
    // Abläufe der Befehle (TAtlasUnitSearchPlan)
    function IdeActionName(AMode: TAtlasUnitSearchMode): string;
    function IdeActionKey(AMode: TAtlasUnitSearchMode): string;
    function Replaces(AMode: TAtlasUnitSearchMode; ASearch, AUseUnit, AForms: Boolean): Boolean;
    function TakesAction(AEnabled, AReplaces, AShift, ADisabled: Boolean): Boolean;
    function KeepsWindow(ACurrentMode, AMode: TAtlasUnitSearchMode; const ACurrentTarget, ATarget: string): Boolean;
    procedure GroupInfo(const AGroupFile, AProjectFile: string; out AGroup, AActiveProject, ARoot: string);
    function TargetUnit(AMode: TAtlasUnitSearchMode; const ATargetFile: string): string;
    function UsesTarget(const AFileName: string): Boolean;
    function UsesNames(const AEntries: TArray<TAtlasUnitEntry>): TArray<string>;
    function UnitList(const AEntries: TArray<TAtlasUnitEntry>): string;
    procedure MarkOpen(var AEntries: TAtlasUnitEntries; const AOpenFiles: TArray<string>);
    /// <summary>Platz im Verlauf und Zeitpunkt aus AFiles (neueste zuerst) setzen; Formulardateien zählen für ihre
    /// Unit (#2288).</summary>
    procedure MarkRecent(var AEntries: TAtlasUnitEntries; const AFiles: TArray<TAtlasRecentFile>);
    /// <summary>Alter von AOpened bei ANow für die Gruppe „Zuletzt“; AValue sind Minuten, Stunden bzw. Tage.
    /// </summary>
    function RecentAge(AOpened, ANow: TDateTime; out AValue: Integer): TAtlasUnitAge;
    function PreviewArguments(const AUri: string; AForm, AUsedBy: Boolean): string;
    function AddUsesArguments(const AUri: string; const ANames: TArray<string>): string;
    /// <summary>Neuer, leerer Zustand des Fensters.</summary>
    function NewState: IAtlasUnitSearchState;
  end;

implementation

end.
