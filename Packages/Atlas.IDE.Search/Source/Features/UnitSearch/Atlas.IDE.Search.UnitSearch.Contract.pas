/// <summary>Vertrag von „Units suchen“: Daten, Logik für Fenster und Befehle und gemerkter Zustand.</summary>
/// <remarks>
/// Vertrag des Features „Units suchen“ (#777, #786): Einträge, Anfrage, Zeilen, Vorschau, Abschnitte und „Unit
/// verwenden“ als reine Daten; die Logik, die Fenster und Befehle (Hosting) brauchen, als IAtlasUnitSearchLogic, der
/// gemerkte Zustand des Fensters als IAtlasUnitSearchState. Zuletzt benutzte Units (#2288) kommen aus dem Verlauf von
/// „Schnell öffnen“ (IAtlasRecentFiles in Base). Die Umsetzung (Atlas.IDE.Search.UnitSearch.Providers.Logic) erzeugt
/// die Shell und reicht sie im Konstruktor von TAtlasIdeUnitSearch hinein.</remarks>
unit Atlas.IDE.Search.UnitSearch.Contract;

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
  /// <summary>Name der Ablage des Zustands im Protokoll (TAtlasDataFile); hier, damit Hosting ihn ohne
  /// Internals.State kennt (Rollenmatrix).</summary>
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
    /// <summary>Linker Rand des Fensters.</summary>
    function GetLeft: Integer;
    /// <summary>Setzt den linken Rand des Fensters.</summary>
    procedure SetLeft(AValue: Integer);
    /// <summary>Oberer Rand des Fensters.</summary>
    function GetTop: Integer;
    /// <summary>Setzt den oberen Rand des Fensters.</summary>
    procedure SetTop(AValue: Integer);
    /// <summary>Breite des Fensters.</summary>
    function GetWidth: Integer;
    /// <summary>Setzt die Breite des Fensters.</summary>
    procedure SetWidth(AValue: Integer);
    /// <summary>Höhe des Fensters.</summary>
    function GetHeight: Integer;
    /// <summary>Setzt die Höhe des Fensters.</summary>
    procedure SetHeight(AValue: Integer);
    /// <summary>Breite der Vorschau.</summary>
    function GetPreviewWidth: Integer;
    /// <summary>Setzt die Breite der Vorschau.</summary>
    procedure SetPreviewWidth(AValue: Integer);
    /// <summary>Ist die Vorschau sichtbar?</summary>
    function GetPreviewVisible: Boolean;
    /// <summary>Blendet die Vorschau ein oder aus.</summary>
    procedure SetPreviewVisible(AValue: Boolean);
    /// <summary>Von Hand gewählter Zustand aller Abschnitte der Vorschau.</summary>
    function GetSections: TAtlasSectionChoices;
    /// <summary>Von Hand gewählter Zustand des Abschnitts ASection.</summary>
    function GetSection(ASection: TAtlasPreviewSection): TAtlasSectionChoice;
    /// <summary>Setzt den Zustand des Abschnitts ASection auf AChoice (nur für die Sitzung).</summary>
    procedure SetSection(ASection: TAtlasPreviewSection; AChoice: TAtlasSectionChoice);
    /// <summary>Eingeklappte Gruppen der Projektgruppe AGroupFile bei AGrouping.</summary>
    function Collapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping): TArray<string>;
    /// <summary>Merkt sich die eingeklappten Gruppen AKeys der Projektgruppe AGroupFile bei AGrouping.</summary>
    procedure SetCollapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping; const AKeys: TArray<string>);
    /// <summary>Gemerkte Filter der Projektgruppe; False ohne.</summary>
    function Filters(const AGroupFile: string; out AOrigins: TAtlasUnitOrigins; out AKinds: TAtlasUnitKinds): Boolean;
    /// <summary>Merkt sich Herkunft AOrigins und Art AKinds der Filter der Projektgruppe AGroupFile.</summary>
    procedure SetFilters(const AGroupFile: string; AOrigins: TAtlasUnitOrigins; AKinds: TAtlasUnitKinds);
    /// <summary>Zustand aus AFileName laden (fehlt die Datei, bleiben die Vorgaben).</summary>
    procedure Load(const AFileName: string);
    /// <summary>Zustand nach AFileName schreiben; False bei Fehler.</summary>
    function Save(const AFileName: string): Boolean;
    /// <summary>Linker Rand des Fensters.</summary>
    property Left: Integer read GetLeft write SetLeft;
    /// <summary>Oberer Rand des Fensters.</summary>
    property Top: Integer read GetTop write SetTop;
    /// <summary>Breite des Fensters.</summary>
    property Width: Integer read GetWidth write SetWidth;
    /// <summary>Höhe des Fensters.</summary>
    property Height: Integer read GetHeight write SetHeight;
    /// <summary>Breite der Vorschau.</summary>
    property PreviewWidth: Integer read GetPreviewWidth write SetPreviewWidth;
    /// <summary>Ist die Vorschau sichtbar?</summary>
    property PreviewVisible: Boolean read GetPreviewVisible write SetPreviewVisible;
    /// <summary>Von Hand gewählter Zustand aller Abschnitte der Vorschau.</summary>
    property Sections: TAtlasSectionChoices read GetSections;
    /// <summary>Von Hand gewählter Zustand je Abschnitt der Vorschau.</summary>
    property Section[ASection: TAtlasPreviewSection]: TAtlasSectionChoice read GetSection write SetSection;
  end;

  /// <summary>Logik von „Unit verwenden“ (TAtlasUseUnit) für Fenster und Befehle.</summary>
  IAtlasUseUnitLogic = interface
    ['{7834CA87-16D3-4E20-9E07-6D1EB6B04FF4}']
    /// <summary>[uri] für atlas.useUnitInfo.</summary>
    function UseUnitArguments(const AUri: string): string;
    /// <summary>Liest die Antwort von atlas.useUnitInfo; False bei leerer oder unlesbarer Antwort.</summary>
    function ParseUseUnit(const AJson: string; out AInfo: TAtlasUseUnitInfo): Boolean;
    /// <summary>Je Eintrag von AEntries: schon in uses und Kreis.</summary>
    function UseUnitMarks(const AInfo: TAtlasUseUnitInfo; const AEntries: TAtlasUnitEntries): TArray<TAtlasUseUnitMark>;
    /// <summary>Warnung, Hinweis oder nichts für die Aufnahme in ASection.</summary>
    function CycleState(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): TAtlasUseUnitCycleState;
    /// <summary>Der Kreis, den die Aufnahme in ASection schlösse.</summary>
    function CyclePath(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
    /// <summary>Die Unit, über die der Kreis zur aktiven Unit zurückführt.</summary>
    function CycleVia(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
    /// <summary>AEntries ohne Units, die schon in uses stehen, ohne die aktive Unit und ohne Include-Dateien.</summary>
    function Addable(const AInfo: TAtlasUseUnitInfo; const AEntries: TArray<TAtlasUnitEntry>): TArray<TAtlasUnitEntry>;
    /// <summary>[uri, [Namen], {"section"}] für atlas.server.addUses.</summary>
    function UseUnitAddUsesArguments(const AUri: string; const ANames: TArray<string>;
      ASection: TAtlasUseUnitSection): string;
    /// <summary>Text des Abschnitts: interface oder implementation.</summary>
    function SectionText(ASection: TAtlasUseUnitSection): string;
  end;

  /// <summary>Logik von „Units suchen“ für Fenster und Befehle.</summary>
  IAtlasUnitSearchLogic = interface
    ['{398F9572-40D9-4CB9-96D2-ECDA932C9834}']
    // Einträge und Anfrage (TAtlasUnitSearch, TAtlasUnitQuery)
    /// <summary>Einträge aus der Antwort von atlas.server.units; AActiveProject ist der Name des aktiven
    /// Projekts.</summary>
    function EntriesFromJson(const AValue: TJSONValue; const AActiveProject: string;
      const AUriToPath: TFunc<string, string>): TAtlasUnitEntries;
    /// <summary>Argumente für atlas.server.units; mit ACaptions auch die Captions der Formulare.</summary>
    function UnitsArguments(ACaptions: Boolean): string;
    /// <summary>Gruppierung zum Text der Einstellung (project, folder, none); sonst Projekt.</summary>
    function GroupingFromText(const AText: string): TAtlasUnitGrouping;
    /// <summary>Pfadstil zum Text der Einstellung (relative, compact, absolute); sonst relativ.</summary>
    function PathStyleFromText(const AText: string): TAtlasUnitPathStyle;
    /// <summary>Herkünfte zur Einstellung unitSearch.defaultScope.</summary>
    function OriginsForScope(const AScope: string): TAtlasUnitOrigins;
    /// <summary>Ordnet die Einträge nach Name und Datei.</summary>
    procedure SortByName(var AEntries: TAtlasUnitEntries);
    /// <summary>Passende Einträge, beste zuerst; mit ACandidatesOnly nur unter ACandidates.</summary>
    function Order(const AEntries: TAtlasUnitEntries; const AQuery: TAtlasUnitQuery; AOrigins: TAtlasUnitOrigins;
      AKinds: TAtlasUnitKinds; const ACandidates: TArray<Integer>; ACandidatesOnly: Boolean): TArray<Integer>;
    /// <summary>Zeilen aus der Reihenfolge AOrder, gruppiert nach ALayout.</summary>
    function Rows(const AEntries: TAtlasUnitEntries; const AOrder: TArray<Integer>;
      const ALayout: TAtlasUnitLayout): TAtlasUnitRows;
    /// <summary>Aufbau der Liste aus Gruppierung, Wurzel, aktivem Projekt und eingeklappten Gruppen.</summary>
    function Layout(AGrouping: TAtlasUnitGrouping; const ARoot, AActiveProject: string;
      const ACollapsed: TArray<string>; ASearching: Boolean): TAtlasUnitLayout;
    /// <summary>Text mit höchstens AMax Zeichen; zu lang wird er in der Mitte durch „…“ ersetzt.</summary>
    function MiddleEllipsis(const AText: string; AMax: Integer): string;
    /// <summary>Pfad für die zweite Zeile: relativ zu ARoot, gekürzt oder absolut.</summary>
    function DisplayPath(const AFileName, ARoot: string; AStyle: TAtlasUnitPathStyle; AMax: Integer): string;
    /// <summary>Zerlegt AInput in Filter und Suchwörter; ohne ASyntax ist alles Suchtext.</summary>
    function ParseQuery(const AInput: string; ASyntax: Boolean): TAtlasUnitQuery;
    /// <summary>Ist AToken ein vollständiger Filter (p:x, -t:test …)?</summary>
    function IsFilter(const AToken: string): Boolean;
    /// <summary>Hat die Anfrage Suchwörter?</summary>
    function QueryHasWords(const AQuery: TAtlasUnitQuery): Boolean;
    /// <summary>Engt AQuery die Anfrage APrevious nur ein?</summary>
    function QueryNarrows(const AQuery, APrevious: TAtlasUnitQuery): Boolean;
    /// <summary>Vorschau aus der Antwort von atlas.server.unitPreview.</summary>
    function PreviewFromJson(const AValue: TJSONValue; const AUriToPath: TFunc<string, string>): TAtlasUnitPreview;
    // Vorschau-Abschnitte (TAtlasPreviewSections)
    /// <summary>Zustand je Abschnitt der Vorschau für AAvailable Pixel Höhe.</summary>
    function ArrangeSections(const AInputs: TAtlasSectionInputs; const AChoices: TAtlasSectionChoices;
      AAvailable: Integer; AAutoCollapse: Boolean): TAtlasSectionStates;
    /// <summary>Wahl nach einem Klick auf die Überschrift: offen wird zu, zu wird offen.</summary>
    function SectionToggled(AState: TAtlasSectionState): TAtlasSectionChoice;
    /// <summary>Wird der Abschnitt offen gezeichnet?</summary>
    function SectionIsOpen(AState: TAtlasSectionState): Boolean;
    /// <summary>Logik von „Unit verwenden“.</summary>
    function UseUnit: IAtlasUseUnitLogic;
    /// <summary>Formulare, Frames und Datenmodule.</summary>
    function FormKinds: TAtlasUnitKinds;
    // Abläufe der Befehle (TAtlasUnitSearchPlan)
    /// <summary>Name der IDE-Aktion des Modus.</summary>
    function IdeActionName(AMode: TAtlasUnitSearchMode): string;
    /// <summary>Standardtaste der IDE-Aktion des Modus, als Ersatz, wenn der Name fehlt.</summary>
    function IdeActionKey(AMode: TAtlasUnitSearchMode): string;
    /// <summary>Übernimmt Atlas die Aktion des Modus? Je Modus die passende Einstellung.</summary>
    function Replaces(AMode: TAtlasUnitSearchMode; ASearch, AUseUnit, AForms: Boolean): Boolean;
    /// <summary>Geht der Tastendruck an Atlas? Eingeschaltet, übernommen, ohne Umschalttaste, nicht
    /// abgeschaltet.</summary>
    function TakesAction(AEnabled, AReplaces, AShift, ADisabled: Boolean): Boolean;
    /// <summary>Bleibt das offene Fenster? Gleicher Modus und bei „Unit verwenden“ dieselbe Unit.</summary>
    function KeepsWindow(ACurrentMode, AMode: TAtlasUnitSearchMode; const ACurrentTarget, ATarget: string): Boolean;
    /// <summary>Gruppe, Name des aktiven Projekts und Wurzel aus Projektgruppe bzw. Projekt.</summary>
    procedure GroupInfo(const AGroupFile, AProjectFile: string; out AGroup, AActiveProject, ARoot: string);
    /// <summary>Zielunit für „Unit verwenden“: Name von ATargetFile; leer in anderen Modi.</summary>
    function TargetUnit(AMode: TAtlasUnitSearchMode; const ATargetFile: string): string;
    /// <summary>Kann AFileName uses aufnehmen (.pas, .dpr, .dpk)?</summary>
    function UsesTarget(const AFileName: string): Boolean;
    /// <summary>Namen der Einträge ohne Include-Dateien.</summary>
    function UsesNames(const AEntries: TArray<TAtlasUnitEntry>): TArray<string>;
    /// <summary>Namen der Einträge, mit Komma getrennt.</summary>
    function UnitList(const AEntries: TArray<TAtlasUnitEntry>): string;
    /// <summary>Markiert die Einträge, deren Datei unter AOpenFiles steht.</summary>
    procedure MarkOpen(var AEntries: TAtlasUnitEntries; const AOpenFiles: TArray<string>);
    /// <summary>Platz im Verlauf und Zeitpunkt aus AFiles (neueste zuerst) setzen; Formulardateien zählen für ihre
    /// Unit (#2288).</summary>
    procedure MarkRecent(var AEntries: TAtlasUnitEntries; const AFiles: TArray<TAtlasRecentFile>);
    /// <summary>Alter von AOpened bei ANow für die Gruppe „Zuletzt“; AValue sind Minuten, Stunden bzw. Tage.
    /// </summary>
    function RecentAge(AOpened, ANow: TDateTime; out AValue: Integer): TAtlasUnitAge;
    /// <summary>Argumente von atlas.server.unitPreview: Uri und die gewünschten Teile.</summary>
    function PreviewArguments(const AUri: string; AForm, AUsedBy: Boolean): string;
    /// <summary>Argumente von atlas.server.addUses ohne Abschnitt: Uri und Namen.</summary>
    function AddUsesArguments(const AUri: string; const ANames: TArray<string>): string;
    /// <summary>Neuer, leerer Zustand des Fensters.</summary>
    function NewState: IAtlasUnitSearchState;
  end;

implementation

end.
