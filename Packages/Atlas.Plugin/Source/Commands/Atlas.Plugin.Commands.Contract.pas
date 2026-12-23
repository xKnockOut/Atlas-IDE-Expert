/// <summary>Vertrag des Features Commands: Befehle, Zusatzquellen der Befehlspalette, Funktionen mit
/// Tastenkürzel.</summary>
/// <remarks>
/// Contract des Plugin-Features Commands (#1443): Befehle und Zusatzquellen der Befehlspalette
/// (#502, #1270), Funktionen mit Tastenkürzel (#520) und die Schnittstellen, über die Module
/// Befehle anmelden, Paletten-Quellen und übernommene Aktionen bereitstellen und auf die
/// Zählung der Befehle hören (#1455). Die Root-Units des Features führen die Typen als Alias
/// weiter.
/// </remarks>
unit Atlas.Plugin.Commands.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils;

type
  TAtlasCommand = record
    /// <summary>Eindeutig, z. B. Name der Aktion oder "Atlas.Options".</summary>
    Id: string;
    Caption: string;
    /// <summary>Menüpfad bzw. Kategorie, gedimmt angezeigt ("Projekt › Erzeugen").</summary>
    Path: string;
    ShortCut: string;
    Description: string;
    IsAtlas: Boolean;
    /// <summary>Abzeichen rechts in der Zeile (Zustand eines Issues, #1270); '' ohne.</summary>
    Badge: string;
    /// <summary>Nur in einer Zusatzgruppe: Suchtext, den der Eintrag in die Palette setzt, statt etwas auszuführen;
    /// sie sucht damit neu und bleibt offen (Vorschläge zu einer Abfrage, #2438). '' ohne.</summary>
    Rewrite: string;
  end;

  /// <summary>Wie ein Eintrag einer Zusatzgruppe ausgeführt wird: Enter (Open), Strg+Enter (Start),
  /// Umschalt+Enter (Browse), Strg+C (Copy, die Palette bleibt offen), Alt+Enter (Toggle: Schnellschalter einer
  /// Einstellung umschalten, #1884).</summary>
  TAtlasPaletteAction = (Open, Start, Browse, Copy, Toggle);

  /// <summary>Gruppe einer Zusatzquelle unter den Befehlen (#1270).</summary>
  TAtlasPaletteGroup = record
    /// <summary>Überschrift ("Issues"); '' = keine Gruppe.</summary>
    Title: string;
    /// <summary>Zeile unter der Überschrift ("Suche im Tracker …", Fehler, Tastenhinweis); '' ohne.</summary>
    Status: string;
    /// <summary>Text, dessen Zeichen in den Einträgen hervorgehoben werden.</summary>
    Highlight: string;
    Items: TArray<TAtlasCommand>;
    /// <summary>Keine Zusatzgruppe.</summary>
    class function None: TAtlasPaletteGroup; static;
    /// <summary>Gruppe mit Überschrift ATitle, Statuszeile AStatus, hervorgehobenem Text AHighlight und Einträgen
    /// AItems.</summary>
    class function Create(const ATitle, AStatus, AHighlight: string;
      const AItems: TArray<TAtlasCommand>): TAtlasPaletteGroup; static;
    /// <summary>Hat die Gruppe eine Überschrift und wird damit gezeigt?</summary>
    function Visible: Boolean;
  end;

  /// <summary>Zusatzquelle der Palette (#1270), z. B. Issues im Tracker. Alle Aufrufe im Hauptthread.</summary>
  IAtlasPaletteSource = interface
    ['{D1D5D951-0AD7-4D3E-80D8-5021BD5F0C41}']
    /// <summary>Palette geöffnet; AShow zeigt bzw. ersetzt die Gruppe, auch später (nach Closed wirkungslos).
    /// </summary>
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    /// <summary>Eingabe geändert (auch auf leer).</summary>
    procedure Changed(const APattern: string);
    /// <summary>Eintrag der Gruppe ausgeführt; außer bei Copy ist die Palette danach geschlossen.</summary>
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    /// <summary>Palette geschlossen: laufende Anfragen abbrechen, AShow nicht mehr rufen.</summary>
    procedure Closed;
  end;

  /// <summary>Zusatzquelle, die nur mit einem Präfix gilt (#2294, „?“ für die Suche nach Bedeutung): Beginnt die
  /// Eingabe damit, bekommt nur sie die Eingabe und zeigt ihre Gruppe; sonst gilt die Quelle ohne Präfix. Eine
  /// Quelle eines Moduls bietet es zusätzlich zu IAtlasPaletteSource an. Hauptthread.</summary>
  IAtlasPalettePrefix = interface
    ['{AD9829B3-66F8-4AAF-AF87-2B8B7D0145AD}']
    /// <summary>Zeichen am Anfang der Eingabe, etwa „?“.</summary>
    function Prefix: string;
  end;

  /// <summary>Liefert beim Öffnen der Palette eine Zusatzquelle (#1270, #1455); ein Modul stellt es über seinen
  /// Scope bereit (etwa „Meine Issues“). nil = gerade keine Quelle. Hauptthread.</summary>
  IAtlasPaletteSourceProvider = interface
    ['{C737B249-C8ED-44D7-A33E-BEB867FED4B5}']
    /// <summary>Zusatzquelle für diese Palette; nil = gerade keine.</summary>
    function PaletteSource: IAtlasPaletteSource;
  end;

  /// <summary>Atlas-Befehle anmelden (Palette, #520); ohne VCL und Open Tools API. Features melden ihre Befehle
  /// darüber an, statt die Palette der IDE-Schicht zu importieren. Ohne Referenzzählung: Die Palette
  /// gehört der Composition; Empfänger speichern die Schnittstelle nicht.</summary>
  IAtlasCommandRegistry = interface
    ['{57AA1265-60F8-4655-BC7B-1AE31AC48481}']
    /// <summary>Atlas-Befehl für die Palette (Beschriftung mit „Atlas: “ davor).</summary>
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc); overload;
    /// <summary>Wie oben; der Befehl erscheint nur, solange AVisible True liefert (#520).</summary>
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc;
      const AVisible: TFunc<Boolean>); overload;
  end;

  /// <summary>Die ersten sechs stehen auf der Seite „Tastenkonflikte“ (FromSettings); die übrigen nur in der
  /// Übersicht (#520, AllFromSettings): Editorbefehle mit gemeinsamem Vorrang EditorKeysPriority, das Suchfeld
  /// der Willkommensseite, Deklaration ⇄ Implementierung mit zwei Tasten (#775), Unit ⇄ Testunit (#189), die
  /// eigene Taste für „Units suchen“, die Übernahme von Strg+F12 durch „Units suchen“ (#777) und „Lesezeichen
  /// setzen…“ (#622), das Erzeugen-Menü (#719), die Benachrichtigungen (#601) und die Schnellaktionen der
  /// Willkommensseite „Öffnen und bauen“ und „Tests“ (#764), „Element ausblenden …“ (#628), nächster und voriger
  /// Befund (#509), „Schnell öffnen“ (#503), Zurück, Vor und letzte Bearbeitungsstelle (#504) sowie Definition und
  /// Referenzen einblenden (#505), das Fenster „Atlas-Prüfung“ (#909) und die Abschnittssprünge zum interface- und
  /// implementation-Teil (#1101). Schnelle Lesezeichen (#1104): QuickBookmark (Strg+Umschalt+K), QuickBookmarkSet
  /// und QuickBookmarkJump (je eine Zeile für die Tasten 1–9, Key ist die Taste für 1) stehen mit eigener Wahl auch
  /// auf der Seite „Tastenkonflikte“; NextBookmark und PreviousBookmark nur in der Übersicht. Gezielt
  /// hineinspringen (#836) nur in der Übersicht. „Datei jetzt prüfen“ (#1744). Neue Funktionen
  /// nur hinten anhängen: Die Ordnungszahl steckt in Kennungen der Übersicht. Sicher löschen (#716). Neue Zeile am Ende
  /// des Abschnitts (#1768).</summary>
  TAtlasKeyFunction = (Palette, Check, Completion, Signature, QuickToggle, DiagnosticMode, CodeActions,
    ExpandSelection, ShrinkSelection, GoToImplementation, TypeDefinition, UndoChange, RedoChange, WelcomeSearch,
    MethodToggleUp, MethodToggleDown, TestUnit, UnitSearch, UnitSearchIde, Bookmark, GenerateMenu,
    Notifications, WelcomeQuickBuild, WelcomeQuickTests, HideElement, NextProblem, PreviousProblem, QuickOpen,
    NavBack, NavForward, LastEdit, PeekDefinition, PeekReferences, Breadcrumbs, JumpToMatch,
    JumpToMatchSelect, NextChange, PreviousChange, MoveLinesUp, MoveLinesDown, DuplicateLinesUp,
    DuplicateLinesDown, CompleteStatement, MultiCursorNext, MultiCursorSkip, MultiCursorLineEnds,
    MultiCursorAbove, MultiCursorBelow, Search, SearchNext, SearchPrevious,
    SearchMethod, FormatCode, ToggleBlockComment, NewLineBelow, NewLineAbove, Unwrap, ProblemsWindow,
    SectionInterface, SectionImplementation, QuickBookmark, QuickBookmarkSet, QuickBookmarkJump, NextBookmark,
    PreviousBookmark, SearchReplace, StepIntoTarget, ExpressionType, SafeDelete, CreateIssue,
    DesignerSearch, CheckFile, SectionAppend, DesignerSelectionSetsSave, DesignerShowComponent,
    DesignerInlineCaption, DesignerSelectionBar, DesignerMagnifier, DesignerUsages, TestsListRun, DebugReattach,
    // Auswahl an den Assistenten (Modul KI-Assistenten): fehlte in der Übersicht der Tasten.
    AssistantsMention,
    // Strg+Z und Umschalt+Strg+Z nur für Textänderungen (#3412, Modul Editor): feste Tasten.
    TextUndo, TextRedo,
    // Trefferliste der Atlas-Suche festhalten (#2292, Modul Suche): wirkt nur in der Suchleiste.
    SearchKeepResults,
    // Alle Treffer der Atlas-Suche als Mehrfachmarken (#2284, Modul Suche): wirkt nur in der Suchleiste.
    SearchSelectAll,
    // Rahmen der Mehrfachmarken mit der Tastatur (#2290, Modul Editor): Editorbefehle mit Rückfall an die IDE.
    MultiCursorBoxUp, MultiCursorBoxDown, MultiCursorBoxLeft, MultiCursorBoxRight,
    MultiCursorSequence,
    // Nächstes offenes Lesezeichen einer Gruppe (#2557, Modul Lesezeichen).
    BookmarkNextOpen,
    // Einfügen als Delphi-Typen (#2558, Modul Editor).
    PasteAs,
    // Ortsstapel (#2563, Modul Lesezeichen): Stelle merken, zur gemerkten Stelle zurück.
    PlaceStackPush, PlaceStackPop,
    // Gegenstück neben dem Editor ein- und ausschalten (#2564, Base über das Modul Editor).
    CounterpartView);

  /// <summary>Aktion der IDE, die ein Modul übernommen hat, etwa Strg+F12 „Units“ für „Units suchen“ (#777).
  /// </summary>
  TAtlasTakenAction = record
    /// <summary>Atlas-Funktion, die an Stelle der Aktion läuft.</summary>
    Func: TAtlasKeyFunction;
    /// <summary>Name der Aktion in der Aktionsliste der IDE.</summary>
    ActionName: string;
  end;

  /// <summary>Übernommene Aktionen eines Moduls für die Tastenkürzel-Übersicht (#520, #1455); Hauptthread.
  /// </summary>
  IAtlasTakenActions = interface
    ['{CA511338-4188-48A9-B7C7-E5B6CC0FFD28}']
    /// <summary>Vom Modul übernommene Aktionen der IDE.</summary>
    function TakenActions: TArray<TAtlasTakenAction>;
  end;

  /// <summary>Hörer der Zählung (#757, #1455), etwa die Karte „Atlas entdecken“ eines Moduls; ein Modul stellt ihn
  /// über seinen Scope bereit. Hauptthread.</summary>
  IAtlasCommandUsageListener = interface
    ['{F66EA46F-1AE5-4CD7-94C5-3BACEC4433D8}']
    /// <summary>„Zählung zurücksetzen“ (Einstellungen): Zähler sind leer.</summary>
    procedure UsageReset;
  end;

implementation

{ TAtlasPaletteGroup }

class function TAtlasPaletteGroup.None: TAtlasPaletteGroup;
begin
  Result.Title := '';
  Result.Status := '';
  Result.Highlight := '';
  Result.Items := nil;
end;

class function TAtlasPaletteGroup.Create(const ATitle, AStatus, AHighlight: string;
  const AItems: TArray<TAtlasCommand>): TAtlasPaletteGroup;
begin
  Result.Title := ATitle;
  Result.Status := AStatus;
  Result.Highlight := AHighlight;
  Result.Items := AItems;
end;

function TAtlasPaletteGroup.Visible: Boolean;
begin
  Result := Title <> '';
end;

end.
