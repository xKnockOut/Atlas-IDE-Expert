/// <summary>Vertrag der Regeln, die die Ansichten der Willkommensseite entscheiden oder formatieren lassen.</summary>
/// <remarks>
/// Regeln der Willkommensseite als Vertrag: Was die Ansichten (Atlas.IDE.Welcome.Page.Hosting.*) entscheiden oder
/// formatieren lassen, ohne die Logik des Features selbst einzubinden. Umgesetzt in
/// Atlas.IDE.Welcome.Page.Providers.Rules; die Shell reicht die Umsetzung beim Anmelden an
/// Atlas.IDE.Welcome.Page.Hosting.Rules und nimmt sie beim Abmelden zurück.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.Rules;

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
    /// <summary>Layout mit der Breite AWidth (1 oder 2) für den Bereich AId.</summary>
    function WithWidth(const ALayout: TAtlasWelcomeLayout; const AId: string; AWidth: Integer): TAtlasWelcomeLayout;
    /// <summary>Breite des Bereichs AId; 1 für unbekannte Bereiche.</summary>
    function WidthOf(const ALayout: TAtlasWelcomeLayout; const AId: string): Integer;
    /// <summary>Layout mit AColumns Spalten (1 bis 3); Plätze rechts davon behalten ihre Spalte.</summary>
    function WithColumns(const ALayout: TAtlasWelcomeLayout; AColumns: Integer): TAtlasWelcomeLayout;
    /// <summary>Gleiche Anordnung in beiden Layouts?</summary>
    function Same(const ALeft, ARight: TAtlasWelcomeLayout): Boolean;
  end;

  /// <summary>Bereich „Weiterarbeiten“: Zeitstufen und gemerkte Stellen.</summary>
  IAtlasWelcomeContinueRules = interface
    /// <summary>Zeitstufe für AAtLocal gegenüber ANowLocal (beide Ortszeit); AValue: Minuten bzw. Stunden.</summary>
    ['{03B76939-216D-4D8C-BB94-39E31F50F447}']
    function Age(AAtLocal, ANowLocal: TDateTime; out AValue: Integer): TAtlasContinueAge;
    /// <summary>„Kunde.pas:42“; beim Favoriten die Unit.</summary>
    function Place(const AItem: TAtlasSavedItem): string;
    /// <summary>Einträge, die jedes Wort von APattern enthalten (Groß/klein egal); leeres Muster: alle.</summary>
    function Filter(const AItems: TAtlasSavedItems; const APattern: string): TAtlasSavedItems;
  end;

  /// <summary>Kopfzeile, Hilfe und Tipps.</summary>
  IAtlasWelcomeHeaderRules = interface
    /// <summary>Tageszeit zur Stunde AHour für den Gruß.</summary>
    ['{192F32BB-1E0B-4583-A890-9D25357120B4}']
    function DayTimeOf(AHour: Integer): TAtlasDayTime;
    /// <summary>Geht der Hilfe-Knopf AButton? Tastenkürzel nur, wenn die Übersicht verfügbar ist.</summary>
    function HelpEnabled(AButton: TAtlasHelpButton; AKeysAvailable: Boolean): Boolean;
    /// <summary>Bilddatei eines Tipps für die Anzeigebreite (@2x, wenn es sie gibt).</summary>
    function TipImage(const AFileName: string; AShownWidth: Integer): string;
    /// <summary>Breite der Tipp-Bilder in der Datei (1x).</summary>
    function TipImageWidth: Integer;
    /// <summary>Höhe der Tipp-Bilder in der Datei (1x).</summary>
    function TipImageHeight: Integer;
  end;

  /// <summary>Bereich „Projekte“: Marken und Pfade.</summary>
  IAtlasWelcomeProjectRules = interface
    /// <summary>Marken eines Projekts in der Reihenfolge Build, Prüfung, Änderungen, Upstream, Regeltreffer.</summary>
    ['{C662AB76-0127-4736-BFA5-AB1A54735B80}']
    function Pills(const AEntry: TAtlasProjectEntry): TArray<TAtlasProjectPill>;
    /// <summary>Schlimmste Stufe der Marken; Neutral ohne Marken.</summary>
    function Level(const APills: TArray<TAtlasProjectPill>): TAtlasProjectPillLevel;
    /// <summary>Pfad gekürzt auf höchstens AMaxLength Zeichen: Anfang, „…“ und so viele Ordner vom Ende wie
    /// passen.</summary>
    function ShortPath(const APath: string; AMaxLength: Integer): string;
  end;

  /// <summary>Schnellaktionen: Tasten, Reihenfolge, Konsolentext.</summary>
  IAtlasWelcomeQuickActionRules = interface
    /// <summary>Aktion zur Taste AShortCut (Bauen- bzw. Test-Taste), nur wenn der Knopf in AItems eingestellt
    /// ist.</summary>
    ['{C6F96FEE-60B4-40A1-94CE-2E63544746EC}']
    function ActionForKey(AShortCut, ABuildKey, ATestKey: Integer; AItems: TAtlasQuickActions;
      out AAction: TAtlasQuickAction): Boolean;
    /// <summary>Stelle der Aktion AAction in AButtons; -1 ohne.</summary>
    function IndexOf(const AButtons: TAtlasQuickActionButtons; AAction: TAtlasQuickAction): Integer;
    /// <summary>Knopf nach Pfeil links/rechts: nächster nutzbarer in ADelta-Richtung; ohne einen bleibt
    /// ACurrent.</summary>
    function MoveButton(const AButtons: TAtlasQuickActionButtons; ACurrent, ADelta: Integer): Integer;
    /// <summary>Zeile nach Pfeil auf/ab: begrenzt auf 0 bis ACount-1; -1 ohne Zeilen.</summary>
    function MoveRow(ARow, ADelta, ACount: Integer): Integer;
    /// <summary>Programm für „Konsole“: getrimmt; leer ergibt die Vorgabe.</summary>
    function NormalizedConsole(const AText: string): string;
  end;

  /// <summary>Suchfeld: Treffer und Zeilen der Ergebnisliste.</summary>
  IAtlasWelcomeSearchRules = interface
    /// <summary>Alle Treffer in Anzeigereihenfolge (für Pfeiltasten und Enter).</summary>
    ['{98BF2F4C-EA86-44CA-91C2-46FB5FD6FD22}']
    function Flatten(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeHit>;
    /// <summary>Zeilen der Ergebnisliste: Gruppenköpfe und Treffer.</summary>
    function Rows(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeSearchRow>;
  end;

  /// <summary>Karte „Projekt einrichten“.</summary>
  IAtlasWelcomeSetupRules = interface
    /// <summary>Ganze Sekunden seit AStarted (Millisekunden-Zähler); 0 bei Zählerüberlauf.</summary>
    ['{DBCE7B9F-AF13-4BF1-A71C-78B3805D84CC}']
    function Elapsed(AStarted, ANow: UInt64): Integer;
    /// <summary>Funde der letzten Prüfung, höchstens AMax; AMore: übrige Funde.</summary>
    function Lines(const ASetup: TAtlasProjectSetup; AMax: Integer; out AMore: Integer): TArray<TAtlasSetupLine>;
    /// <summary>Makros als Liste „$(A), $(B), …“ für die Karte.</summary>
    function MacroList(const AMacros: TArray<string>): string;
    /// <summary>Ist der Schritt AStep der Karte erledigt?</summary>
    function StepDone(const ACard: TAtlasSetupCard; AStep: TAtlasSetupStep): Boolean;
  end;

  /// <summary>Bereiche „Zustand“, „Trends“, „Ungesichert“ und „Neu in Atlas“.</summary>
  IAtlasWelcomeStatusRules = interface
    /// <summary>Knöpfe der Zeilen im Bereich „Zustand“.</summary>
    ['{03B40435-ABFD-4069-81CF-B3734E5A5ADA}']
    function StateButtons(const ARows: TAtlasStateRows): TArray<TAtlasStateButton>;
    /// <summary>Nächster Punkt der Trendlinie zur X-Lage AX; -1 ohne Punkte.</summary>
    function NearestPoint(AX, ACount, ALeft, AWidth: Integer): Integer;
    /// <summary>X-Lage von Punkt AIndex bei ACount Punkten in der Breite AWidth ab ALeft.</summary>
    function PointX(AIndex, ACount, ALeft, AWidth: Integer): Integer;
    /// <summary>Y-Lage von AValue in der Höhe AHeight ab ATop (oben = AHigh).</summary>
    function PointY(AValue, ALow, AHigh, ATop, AHeight: Integer): Integer;
    /// <summary>Kurzform eines Commits: Git-Hashes auf 7 Zeichen gekürzt, sonst unverändert.</summary>
    function ShortCommit(const ARevision: string): string;
    /// <summary>Wert als Text: ganze Zahl bzw. mit einer Nachkommastelle (ADecimal als Trennzeichen).</summary>
    function ValueText(ASeries: TAtlasTrendSeries; ATenths: Integer; ADecimal: Char): string;
    /// <summary>Alter ungesicherter Änderungen seit ASince als Wert AValue in der Einheit AUnit.</summary>
    procedure UnsavedAge(ASince, ANowUtc: TDateTime; out AValue: Integer; out AUnit: TAtlasUnsavedAgeUnit);
    /// <summary>Orte der Änderungen als Text (Wurzel = AName); leer ohne Anteile.</summary>
    function PlacesText(const AItem: TAtlasUnsavedItem; const AName: string): string;
    /// <summary>Neuigkeiten mit den übrigen Einträgen zuerst und den experimentellen danach.</summary>
    function NewsOrdered(const AItems: TArray<TAtlasWhatsNewItem>): TArray<TAtlasWhatsNewItem>;
    /// <summary>Titel einer Neuigkeit in der Sprache der Oberfläche.</summary>
    function NewsTitle(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
    /// <summary>Text einer Neuigkeit in der Sprache der Oberfläche.</summary>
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
