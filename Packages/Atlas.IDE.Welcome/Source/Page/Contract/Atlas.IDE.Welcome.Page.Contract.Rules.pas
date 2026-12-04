unit Atlas.IDE.Welcome.Page.Contract.Rules;

// Regeln der Willkommensseite als Vertrag: Was die Ansichten (Atlas.IDE.Welcome.Page.Hosting.*) entscheiden oder
// formatieren lassen, ohne die Logik des Features selbst einzubinden. Umgesetzt in
// Atlas.IDE.Welcome.Page.Providers.Rules; die Shell reicht die Umsetzung beim Anmelden an
// Atlas.IDE.Welcome.Page.Hosting.Rules und nimmt sie beim Abmelden zurück.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views;

type
  /// <summary>Anordnung der Bereiche (Spalten, Breiten, Verschieben).</summary>
  IAtlasWelcomeBoardRules = interface
    ['{2C9DA6DD-9419-4D2E-8FD0-BA0FDBEE2D71}']
    /// <summary>Standardanordnung.</summary>
    function Atlas: TAtlasWelcomeLayout;
    /// <summary>Kennungen und Breiten je Spalte (AColumns Spalten) für die sichtbaren ASections.</summary>
    function Cells(const ALayout: TAtlasWelcomeLayout; const ASections: TArray<TAtlasWelcomeSection>;
      AColumns: Integer): TAtlasWelcomeCells;
    /// <summary>AId in Spalte AColumn vor ABeforeId; '' = ans Ende der Spalte.</summary>
    function MovedTo(const ALayout: TAtlasWelcomeLayout; const AId: string; AColumn: Integer;
      const ABeforeId: string): TAtlasWelcomeLayout;
    /// <summary>AId um einen Schritt verschieben; False am Rand oder für einen unsichtbaren Bereich.</summary>
    function MovedBy(const ALayout: TAtlasWelcomeLayout; const AId: string; ADirection: TAtlasWelcomeMove;
      const ASections: TArray<TAtlasWelcomeSection>; out AMoved: TAtlasWelcomeLayout): Boolean;
    function WithWidth(const ALayout: TAtlasWelcomeLayout; const AId: string; AWidth: Integer): TAtlasWelcomeLayout;
    function WidthOf(const ALayout: TAtlasWelcomeLayout; const AId: string): Integer;
    function WithColumns(const ALayout: TAtlasWelcomeLayout; AColumns: Integer): TAtlasWelcomeLayout;
    function Same(const ALeft, ARight: TAtlasWelcomeLayout): Boolean;
  end;

  /// <summary>Bereich „Weiterarbeiten“: Zeitstufen und gemerkte Stellen.</summary>
  IAtlasWelcomeContinueRules = interface
    ['{03B76939-216D-4D8C-BB94-39E31F50F447}']
    function Age(AAtLocal, ANowLocal: TDateTime; out AValue: Integer): TAtlasContinueAge;
    /// <summary>„Kunde.pas:42“; beim Favoriten die Unit.</summary>
    function Place(const AItem: TAtlasSavedItem): string;
    function Filter(const AItems: TAtlasSavedItems; const APattern: string): TAtlasSavedItems;
  end;

  /// <summary>Kopfzeile, Hilfe und Tipps.</summary>
  IAtlasWelcomeHeaderRules = interface
    ['{192F32BB-1E0B-4583-A890-9D25357120B4}']
    function DayTimeOf(AHour: Integer): TAtlasDayTime;
    function HelpEnabled(AButton: TAtlasHelpButton; AKeysAvailable: Boolean): Boolean;
    /// <summary>Bilddatei eines Tipps für die Anzeigebreite (@2x, wenn es sie gibt).</summary>
    function TipImage(const AFileName: string; AShownWidth: Integer): string;
    function TipImageWidth: Integer;
    function TipImageHeight: Integer;
  end;

  /// <summary>Bereich „Projekte“: Marken und Pfade.</summary>
  IAtlasWelcomeProjectRules = interface
    ['{C662AB76-0127-4736-BFA5-AB1A54735B80}']
    function Pills(const AEntry: TAtlasProjectEntry): TArray<TAtlasProjectPill>;
    function Level(const APills: TArray<TAtlasProjectPill>): TAtlasProjectPillLevel;
    function ShortPath(const APath: string; AMaxLength: Integer): string;
  end;

  /// <summary>Schnellaktionen: Tasten, Reihenfolge, Konsolentext.</summary>
  IAtlasWelcomeQuickActionRules = interface
    ['{C6F96FEE-60B4-40A1-94CE-2E63544746EC}']
    function ActionForKey(AShortCut, ABuildKey, ATestKey: Integer; AItems: TAtlasQuickActions;
      out AAction: TAtlasQuickAction): Boolean;
    function IndexOf(const AButtons: TAtlasQuickActionButtons; AAction: TAtlasQuickAction): Integer;
    function MoveButton(const AButtons: TAtlasQuickActionButtons; ACurrent, ADelta: Integer): Integer;
    function MoveRow(ARow, ADelta, ACount: Integer): Integer;
    function NormalizedConsole(const AText: string): string;
  end;

  /// <summary>Suchfeld: Treffer und Zeilen der Ergebnisliste.</summary>
  IAtlasWelcomeSearchRules = interface
    ['{98BF2F4C-EA86-44CA-91C2-46FB5FD6FD22}']
    function Flatten(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeHit>;
    function Rows(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeSearchRow>;
  end;

  /// <summary>Karte „Projekt einrichten“.</summary>
  IAtlasWelcomeSetupRules = interface
    ['{DBCE7B9F-AF13-4BF1-A71C-78B3805D84CC}']
    function Elapsed(AStarted, ANow: UInt64): Integer;
    function Lines(const ASetup: TAtlasProjectSetup; AMax: Integer; out AMore: Integer): TArray<TAtlasSetupLine>;
    function MacroList(const AMacros: TArray<string>): string;
    function StepDone(const ACard: TAtlasSetupCard; AStep: TAtlasSetupStep): Boolean;
  end;

  /// <summary>Bereiche „Zustand“, „Trends“, „Ungesichert“ und „Neu in Atlas“.</summary>
  IAtlasWelcomeStatusRules = interface
    ['{03B40435-ABFD-4069-81CF-B3734E5A5ADA}']
    function StateButtons(const ARows: TAtlasStateRows): TArray<TAtlasStateButton>;
    function NearestPoint(AX, ACount, ALeft, AWidth: Integer): Integer;
    function PointX(AIndex, ACount, ALeft, AWidth: Integer): Integer;
    function PointY(AValue, ALow, AHigh, ATop, AHeight: Integer): Integer;
    function ShortCommit(const ARevision: string): string;
    function ValueText(ASeries: TAtlasTrendSeries; ATenths: Integer; ADecimal: Char): string;
    procedure UnsavedAge(ASince, ANowUtc: TDateTime; out AValue: Integer; out AUnit: TAtlasUnsavedAgeUnit);
    function PlacesText(const AItem: TAtlasUnsavedItem; const AName: string): string;
    function NewsOrdered(const AItems: TArray<TAtlasWhatsNewItem>): TArray<TAtlasWhatsNewItem>;
    function NewsTitle(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
    function NewsText(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
  end;

  /// <summary>Alle Regeln zusammen, wie die Shell sie an die Ansichten reicht.</summary>
  TAtlasWelcomeRuleSet = record
    Board: IAtlasWelcomeBoardRules;
    Work: IAtlasWelcomeContinueRules;
    Header: IAtlasWelcomeHeaderRules;
    Projects: IAtlasWelcomeProjectRules;
    QuickActions: IAtlasWelcomeQuickActionRules;
    Search: IAtlasWelcomeSearchRules;
    Setup: IAtlasWelcomeSetupRules;
    Status: IAtlasWelcomeStatusRules;
  end;

implementation

end.
