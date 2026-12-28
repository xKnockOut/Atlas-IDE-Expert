/// <summary>Modell des Fensters „Atlas-Prüfung“ ohne VCL und Open Tools API: Befunde, Filter, Zähler und Spalten
/// (#909).</summary>
/// <remarks>
/// Die Befunde kommen aus demselben Speicher wie Wellenlinien und Hover (TAtlasProblemStore, #398); es gibt keine
/// zweite Prüfung.
/// - TAtlasFindings: Befunde aus dem Speicher (ohne inaktive Zweige, uses-
///   Hinweise und Testmeldungen), Art aus dem Schweregrad (error → Error,
///   warning → Warnung, information/hint → Info), Kategorie aus dem Katalog
///   bzw. „Compiler“ für dcc, Zeilentext ohne Einrückung, Spalten-Layout als
///   Text für problems.window.columns. Spalte „Compiler“ (#1024): Code der
///   Compilermeldung bzw. die Codes, denen die Regel entspricht, mit
///   „Atlas + dcc“, wenn der letzte Build den Befund bestätigt.
/// - TAtlasFindingsCache (Atlas.Plugin.Problems.FindingsCache) baut darauf auf.
/// - TAtlasFindingsLayout und TAtlasFindingsWindow: Aufbau des Fensters in den Einstellungen (problems.window.*),
///   gezeigte Dateien je Bereich, Schlüssel für den Neuaufbau, Takt des Projektfortschritts.
/// - TAtlasFindingsView (Atlas.Plugin.Problems.FindingsView): Filter (Bereich, Arten, Kategorie, Text, Compiler),
///   Gruppierung (keine, Datei, Regel, Kategorie), Sortierung (Vorgabe Art,
///   Datei, Zeile; Klick auf eine Spalte sortiert nach ihr, zweiter Klick
///   kehrt um), Zeilen mit aufklappbaren Gruppen, Zähler je Art. Neue Befunde
///   werden kurz markiert (IsNew). Auswahl und Aufklappzustand hängen an
///   Schlüsseln, die nicht von der Zeile abhängen: Sie bleiben erhalten, wenn
///   die Zeilen beim Tippen mitwandern oder neue Ergebnisse kommen.
/// - Offene Units zuerst (#1108, problems.window.openFirst): Die Stufe (aktive
///   Unit, geöffnete Units, nicht geöffnete Units) ist der erste
///   Sortierschlüssel, die Spaltensortierung gilt innerhalb der Stufe. Bei
///   Gruppierung nach Datei steht die Gruppe der aktiven Unit angepinnt oben,
///   darunter Trennzeilen „Geöffnet“ und „Nicht geöffnet“ mit den Gruppen
///   alphabetisch; ohne Gruppierung dieselben drei Abschnitte als Trennzeilen;
///   bei Regel oder Kategorie nur die Reihenfolge innerhalb jeder Gruppe.
///   Nicht geöffnete Units ausgegraut, normal oder ausgeblendet
///   (problems.window.closedUnits); die aktive Unit auf Wunsch auch ohne
///   Befunde (problems.window.showCleanActive). Trennzeilen sind weder Gruppen
///   noch Befunde: nicht klappbar, nicht wählbar, nicht in Visible, Step,
///   SelectAt und beim Kopieren. .pas und .dfm/.fmx einer Unit zählen als eine.
/// - Fehler der IDE (#1819, problems.ideErrors): Die Befunde kommen aus
///   WithIde des Speichers, abgeglichen mit Error Insight. Spalte „Quelle“
///   (Atlas, Atlas + IDE, IDE) und Filter Origin (alle, nur Atlas, nur IDE).
/// - Nur neuer Code (#2374): Filter NewCode lässt nur Befunde in geänderten Zeilen durch
///   (Atlas.Plugin.Problems.NewCode); die Zähler je Art folgen ihm, AllAges zählt ohne ihn („12 neu · 1 846 gesamt“).
/// - IAtlasBulkFixer (Atlas.Plugin.Problems.Contract): Vertrag der Sammelkorrektur
///   (#1352) für das Modul Prüfregeln (#1455).</remarks>
unit Atlas.Plugin.Problems.Findings;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Problems.NewCode,
  Atlas.Plugin.Settings.Values;

type
  {$SCOPEDENUMS ON}
  TAtlasFindingKind = Atlas.Plugin.Problems.Contract.TAtlasFindingKind;
  TAtlasFindingCategory = Atlas.Plugin.Problems.Contract.TAtlasFindingCategory;
  TAtlasFindingColumn = (Icon, Kind, Category, Message, Line, Location, Rule, Compiler, Source);
  /// <summary>Filter „Quelle“ (#1819): Atlas und IDE (alle), nur Atlas, nur IDE.</summary>
  TAtlasFindingOrigin = (All, AtlasOnly, IdeOnly);
  TAtlasFindingScope = (CurrentFile, Project, Group);
  TAtlasFindingGrouping = (None, ByFile, ByRule, ByCategory);
  /// <summary>Befund ohne Regel-ID in Spalte und Gruppe „Regel“: Fehler der IDE (Error Insight), Compilermeldung
  /// ohne Nummer, sonst ohne Regel; None = der Befund hat eine Regel.</summary>
  TAtlasFindingRuleless = (None, Ide, Compiler, Other);
  TAtlasFindingTier = Atlas.Plugin.Problems.Contract.TAtlasFindingTier;
  /// <summary>Darstellung nicht geöffneter Units (problems.window.closedUnits).</summary>
  TAtlasClosedUnits = (Dimmed, Normal, Hidden);
  {$SCOPEDENUMS OFF}
  TAtlasFindingKinds = set of TAtlasFindingKind;

  TAtlasFinding = Atlas.Plugin.Problems.Contract.TAtlasFinding;

  TAtlasFindingColumnState = record
    Column: TAtlasFindingColumn;
    /// <summary>Breite in Pixeln bei 96 dpi; 0 = Vorgabe.</summary>
    Width: Integer;
    Visible: Boolean;
    /// <summary>Spalte AColumn mit der Breite AWidth (0 = Vorgabe), sichtbar nach AVisible.</summary>
    class function Create(AColumn: TAtlasFindingColumn; AWidth: Integer; AVisible: Boolean):
      TAtlasFindingColumnState; static;
  end;

  TAtlasFindingCounts = record
    Errors: Integer;
    Warnings: Integer;
    Infos: Integer;
    /// <summary>Dateien mit sichtbaren Befunden.</summary>
    Files: Integer;
    /// <summary>Offene Units zuerst (#1108): Units der aktiven und geöffneten Stufe mit sichtbaren Befunden und
    /// deren Befunde; sonst 0.</summary>
    OpenUnits: Integer;
    OpenFindings: Integer;
    /// <summary>Nicht geöffnete Units mit sichtbaren Befunden und deren Befunde; sonst 0.</summary>
    ClosedUnits: Integer;
    ClosedFindings: Integer;
    /// <summary>Nicht geöffnete Units, deren Befunde problems.window.closedUnits = hidden ausblendet.</summary>
    HiddenUnits: Integer;
    /// <summary>Sichtbare Befunde ohne den Filter „Nur neu“ (#2374): „gesamt“ neben „n neu“; ohne den Filter so viele
    /// wie die sichtbaren Arten.</summary>
    AllAges: Integer;
    /// <summary>Alle Befunde: Fehler, Warnungen und Infos.</summary>
    function Total: Integer;
    /// <summary>Zahl der Befunde der Art AKind.</summary>
    function OfKind(AKind: TAtlasFindingKind): Integer;
  end;

  /// <summary>Dateinamen zum Nachschlagen ohne Groß-/Kleinschreibung (Bereich des Filters).</summary>
  IAtlasFindingFileSet = interface
    ['{DF4D5C88-52EF-4473-9666-5B93D9C05F11}']
    /// <summary>Ist AFileName in der Menge (ohne Groß-/Kleinschreibung)?</summary>
    function Contains(const AFileName: string): Boolean;
  end;

  TAtlasFindingFilter = record
  private
    FFiles: TArray<string>;
    // Zu FFiles: Je Befund linear durch alle Dateien des Bereichs zu suchen kostete Befunde × Dateien bei jedem
    // Neuaufbau im Hauptthread.
    FFileSet: IAtlasFindingFileSet;
    /// <summary>Setzt die Dateien des Bereichs und baut die Menge zum Nachschlagen neu; nil = alle Dateien.</summary>
    procedure SetFiles(const AFiles: TArray<string>);
  public
    Scope: TAtlasFindingScope;
    Kinds: TAtlasFindingKinds;
    /// <summary>False = alle Kategorien.</summary>
    OneCategory: Boolean;
    Category: TAtlasFindingCategory;
    /// <summary>Teiltext in Meldung, Regel oder Datei (Groß-/Kleinschreibung egal); '' = alle.</summary>
    Text: string;
    /// <summary>Compilermeldungen zeigen (problems.window.compiler).</summary>
    Compiler: Boolean;
    /// <summary>Filter „Quelle“ (#1819); nur Atlas bzw. nur IDE ohne Compiler, Tests und Aufgaben.</summary>
    Origin: TAtlasFindingOrigin;
    /// <summary>Bereich „aktuelle Datei“.</summary>
    CurrentFile: string;
    /// <summary>Nur neuer Code (#2374): nur Befunde, die geänderte Zeilen berühren; nil = alle.</summary>
    NewCode: IAtlasNewCodeLines;
    /// <summary>Bereich „Projekt“ bzw. „Projektgruppe“: Dateien des Bereichs; nil = alle Dateien des
    /// Speichers.</summary>
    property Files: TArray<string> read FFiles write SetFiles;
    /// <summary>Alle Arten und Kategorien, Bereich Projektgruppe, ohne Compiler.</summary>
    class function Create: TAtlasFindingFilter; static;
    /// <summary>Alles außer den Arten und „Nur neu“: für den Zähler „gesamt“ (#2374).</summary>
    function MatchesAnyAge(const AFinding: TAtlasFinding): Boolean;
    /// <summary>Alles außer den Arten: für die Zähler auf den Umschaltern.</summary>
    function MatchesExceptKind(const AFinding: TAtlasFinding): Boolean;
    /// <summary>Passt AFinding zum Filter: Art und alles Übrige?</summary>
    function Matches(const AFinding: TAtlasFinding): Boolean;
  end;

  TAtlasFindingRow = record
    IsGroup: Boolean;
    /// <summary>Gruppe der Zeile bzw. des Befunds; '' ohne Gruppierung.</summary>
    GroupKey: string;
    /// <summary>Gruppenzeile: Datei (ohne Pfad), Regel oder Kategorie (Name der Kategorie); sonst ''.</summary>
    Caption: string;
    /// <summary>Gruppenzeile: Befunde der Gruppe.</summary>
    Count: Integer;
    /// <summary>Gruppenzeile: Kategorie bei Gruppierung nach Kategorie.</summary>
    Category: TAtlasFindingCategory;
    /// <summary>Gruppenzeile nach Regel: Art der Befunde ohne Regel-ID (Caption ''); None bei einer Regel.</summary>
    Ruleless: TAtlasFindingRuleless;
    Expanded: Boolean;
    /// <summary>Befundzeile: Index in TAtlasFindingsView.Findings; -1 bei Gruppenzeilen.</summary>
    Finding: Integer;
    /// <summary>Befund kam mit der letzten Aktualisierung neu dazu.</summary>
    IsNew: Boolean;
    /// <summary>Trennzeile (#1108): „Geöffnet“, „Nicht geöffnet“, ohne Gruppierung auch die aktive Unit; weder
    /// Gruppe noch Befund. Caption = Datei der aktiven Unit, Count = Befunde, Units = Units des Abschnitts.</summary>
    IsSection: Boolean;
    Units: Integer;
    /// <summary>Stufe der Zeile; nur mit Offene-zuerst aussagekräftig.</summary>
    Tier: TAtlasFindingTier;
    /// <summary>Zeile der aktiven Unit: hinterlegt, Gruppe mit Nadel.</summary>
    Pinned: Boolean;
    /// <summary>Zeile einer nicht geöffneten Unit: ausgegraut (problems.window.closedUnits = dimmed).</summary>
    Dimmed: Boolean;
    /// <summary>Aktive Unit ohne Befunde (problems.window.showCleanActive): Trennzeile „Keine Befunde“ bzw. „wird
    /// geprüft …“ (Checking), solange der Server die Datei noch nicht geliefert hat.</summary>
    IsCleanActive: Boolean;
    Checking: Boolean;
    /// <summary>Befundzeile (#2569): Anzahl weiterer Stellen des Befunds (Problem.Related), z. B. jede Freigabe bei
    /// use-after-free; 0 = keine, die Zeile hat keinen Aufklapppfeil.</summary>
    RelatedCount: Integer;
    /// <summary>Befundzeile mit weiteren Stellen: ihre Unterzeilen sind aufgeklappt.</summary>
    RelatedOpen: Boolean;
    /// <summary>Unterzeile (#2569): eine weitere Stelle des Befunds Finding, Index RelatedIndex in
    /// Problem.Related. Keine Gruppe, kein Befund: zählt nicht, wird nicht gefiltert, sortiert oder gruppiert und
    /// beim Kopieren durch ihren Befund ersetzt.</summary>
    IsRelated: Boolean;
    RelatedIndex: Integer;
  end;

  TAtlasFindings = class
  public const
    /// <summary>Zeilentext in der Spalte „Zeile“; länger mit „…“, der Tooltip zeigt die ganze Zeile.</summary>
    cLineMax = 80;
    cColumnNames: array[TAtlasFindingColumn] of string = ('icon', 'kind', 'category', 'message', 'line',
      'location', 'rule', 'compiler', 'source');
    /// <summary>Marke eines vom Compiler bestätigten Befunds (#1024).</summary>
    cConfirmedMark = TAtlasProblem.cConfirmedSource;
    cScopeNames: array[TAtlasFindingScope] of string = ('file', 'project', 'group');
    cGroupingNames: array[TAtlasFindingGrouping] of string = ('none', 'file', 'rule', 'category');
    cClosedUnitsNames: array[TAtlasClosedUnits] of string = ('dimmed', 'normal', 'hidden');
  public
    /// <summary>Vergleichsschlüssel einer Datei (#1108): Kleinbuchstaben, Formular (.dfm/.fmx) als seine .pas.
    /// </summary>
    class function UnitKey(const AFileName: string): string; static;
    /// <summary>Wert von problems.window.closedUnits zum Text AText; False (und Dimmed) bei unbekanntem Text.</summary>
    class function TryParseClosedUnits(const AText: string; out AValue: TAtlasClosedUnits): Boolean; static;
    /// <summary>Art des Befunds zum Schweregrad: Fehler, Warnung, sonst Info.</summary>
    class function KindOf(ASeverity: TAtlasProblemSeverity): TAtlasFindingKind; static;
    /// <summary>dcc = Compiler; sonst nach data.category ("bug", "vulnerability", "code-smell",
    /// "security-hotspot"), ohne Kategorie Other.</summary>
    class function CategoryOf(const AProblem: TAtlasProblem): TAtlasFindingCategory; static;
    /// <summary>Art eines Befunds ohne Regel-ID: IDE (Error Insight), Compiler (dcc ohne Nummer), sonst Other;
    /// None mit Regel-ID.</summary>
    class function RulelessOf(const AProblem: TAtlasProblem): TAtlasFindingRuleless; static;
    /// <summary>Gehört der Eintrag in das Fenster? Ohne inaktive Zweige, uses-Hinweise (#621) und Tests (#69).
    /// </summary>
    class function IsFinding(const AProblem: TAtlasProblem): Boolean; static;
    /// <summary>Befunde der Dateien AFiles (nil = alle Dateien des Speichers). Zeilentext aus dem bekannten Text
    /// des Speichers, sonst aus den Zeilen von AReadLines (je Datei höchstens ein Aufruf; nil = ohne).</summary>
    class function FromStore(AStore: TAtlasProblemStore; const AFiles: TArray<string>;
      const AReadLines: TFunc<string, TArray<string>>): TArray<TAtlasFinding>; static;
    /// <summary>Befunde einer Datei des Speichers, Zeilentext wie bei FromStore.</summary>
    class function FromStoreFile(AStore: TAtlasProblemStore; const AFileName: string;
      const AReadLines: TFunc<string, TArray<string>>): TArray<TAtlasFinding>; static;
    /// <summary>Hängt die Listen aneinander, mit einer einzigen Belegung.</summary>
    class function Concat(const AParts: TArray<TArray<TAtlasFinding>>): TArray<TAtlasFinding>; static;
    /// <summary>Aus einer Liste je Datei; vergibt die Schlüssel.</summary>
    class function FromProblems(const AFileName: string; const AProblems: TArray<TAtlasProblem>;
      const ALines: TArray<string>): TArray<TAtlasFinding>; overload; static;
    /// <summary>Wie FromProblems; mit AListHints stehen auch die abgeblendeten uses-Hinweise (ungenutzt,
    /// verschiebbar) in der Liste, übrige Hinweise (inaktive Zweige) nie.</summary>
    class function FromProblems(const AFileName: string; const AProblems: TArray<TAtlasProblem>;
      const ALines: TArray<string>; AListHints: Boolean): TArray<TAtlasFinding>; overload; static;
    /// <summary>uses-Hinweis, den ListedHints des Speichers liefert (ungenutzt oder verschiebbar)?</summary>
    class function IsListedHint(const AProblem: TAtlasProblem): Boolean; static;
    /// <summary>Ohne führenden und folgenden Leerraum, gekürzt auf AMax Zeichen mit „…“.</summary>
    class function Shorten(const AText: string; AMax: Integer): string; static;
    /// <summary>Wie viele von AProjectFiles hat der Server schon geliefert (Statuszeile „214 von 214 Units
    /// geprüft“)?</summary>
    class function CheckedCount(AStore: TAtlasProblemStore; const AProjectFiles: TArray<string>): Integer; static;
    /// <summary>Spalten aus problems.window.columns: "kind:70,category,-rule,…" (Name, optional Breite, "-" =
    /// ausgeblendet). Unbekannte Namen fallen weg, fehlende Spalten kommen hinten dazu; Pflichtspalten sind immer
    /// sichtbar. '' = alle in der Vorgabe-Reihenfolge.</summary>
    class function ParseColumns(const AText: string): TArray<TAtlasFindingColumnState>; static;
    /// <summary>Text für problems.window.columns zu AColumns, Gegenstück zu ParseColumns.</summary>
    class function FormatColumns(const AColumns: TArray<TAtlasFindingColumnState>): string; static;
    /// <summary>Icon, Art, Kategorie, Zeile und Stelle lassen sich nicht ausblenden.</summary>
    class function IsMandatory(AColumn: TAtlasFindingColumn): Boolean; static;
    /// <summary>Bereich zum Namen AText (file, project, group); False bei unbekanntem Namen.</summary>
    class function TryParseScope(const AText: string; out AScope: TAtlasFindingScope): Boolean; static;
    /// <summary>Gruppierung zum Namen AText (none, file, rule, category); False bei unbekanntem Namen.</summary>
    class function TryParseGrouping(const AText: string; out AGrouping: TAtlasFindingGrouping): Boolean; static;
    /// <summary>„Kopieren“: je Befund eine Zeile im Format des Compilers, "Unit.pas:12:5: warning [regel]
    /// Meldung", dahinter eingerückt der Zeilentext; Zeilenende CRLF.</summary>
    class function AsText(const AFindings: TArray<TAtlasFinding>): string; static;
    /// <summary>Name der Kategorie wie im Katalog (bug, code-smell …); '' bei Other.</summary>
    class function CategoryName(ACategory: TAtlasFindingCategory): string; static;
  end;

  /// <summary>Aufbau des Fensters „Atlas-Prüfung“, wie er in den Einstellungen steht (problems.window.*).</summary>
  TAtlasFindingsLayout = record
    Scope: string;
    ScopeProject: string;
    GroupBy: string;
    Columns: string;
    OpenFirst: Boolean;
    /// <summary>Ausgeblendete Elemente der Leiste (problems.window.hiddenControls, #3541).</summary>
    HiddenControls: string;
    /// <summary>Aufbau aus den Einstellungen problems.window.* von ASettings.</summary>
    class function FromSettings(const ASettings: TAtlasPluginSettings): TAtlasFindingsLayout; static;
    /// <summary>Aufbau des Fensters: Bereich AScope, Einzelprojekt AScopeProject, Gruppierung, Spalten, offene
    /// zuerst. Das Einzelprojekt (#1843) bleibt wie in ABefore, solange ein anderer Bereich als Projekt gilt.
    /// </summary>
    class function Create(const ABefore: TAtlasFindingsLayout; AScope: TAtlasFindingScope;
      const AScopeProject: string; AGrouping: TAtlasFindingGrouping; const AColumns: string;
      AOpenFirst: Boolean): TAtlasFindingsLayout; static;
    /// <summary>Gleicher Aufbau wie AOther in allen Feldern?</summary>
    function Same(const AOther: TAtlasFindingsLayout): Boolean;
    /// <summary>In ASettings übernehmen.</summary>
    procedure ApplyTo(var ASettings: TAtlasPluginSettings);
  end;

  /// <summary>Entscheidungen des Fensters „Atlas-Prüfung“ (#909) beim Takt.</summary>
  TAtlasFindingsWindow = record
  public
    /// <summary>Dateien, die das Fenster zeigt: im Bereich „aktuelle Datei“ nur ACurrent, sonst AFiles.</summary>
    class function ShownFiles(AScope: TAtlasFindingScope; const ACurrent: string;
      const AFiles: TArray<string>): TArray<string>; static;
    /// <summary>Schlüssel der Eingaben eines Neuaufbaus: Ändert er sich, baut das Fenster neu auf.</summary>
    class function InputsKey(AScope: TAtlasFindingScope; const ACurrent, AFilesKey: string;
      const AOpened: TArray<string>; AChecked: Boolean): string; static;
    /// <summary>True, wenn die Dateiliste des Projektfortschritts neu zu holen ist: noch nie (AAt = 0) oder vor
    /// mindestens ARefreshMs (ANow in ms).</summary>
    class function ProgressDue(AAt, ANow: UInt64; ARefreshMs: Cardinal): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Problems.IdeErrors;

const
  cCategoryNames: array[TAtlasFindingCategory] of string = ('bug', 'vulnerability', 'code-smell',
    'security-hotspot', 'compiler', '');

{ TAtlasFindingColumnState }

class function TAtlasFindingColumnState.Create(AColumn: TAtlasFindingColumn; AWidth: Integer;
  AVisible: Boolean): TAtlasFindingColumnState;
begin
  Result.Column := AColumn;
  Result.Width := AWidth;
  Result.Visible := AVisible;
end;

{ TAtlasFindingCounts }

function TAtlasFindingCounts.Total: Integer;
begin
  Result := Errors + Warnings + Infos;
end;

function TAtlasFindingCounts.OfKind(AKind: TAtlasFindingKind): Integer;
begin
  case AKind of
    TAtlasFindingKind.Error:
      Result := Errors;
    TAtlasFindingKind.Warning:
      Result := Warnings;
  else
    Result := Infos;
  end;
end;

{ TAtlasFindingFilter }

class function TAtlasFindingFilter.Create: TAtlasFindingFilter;
begin
  Result := Default(TAtlasFindingFilter);
  Result.Scope := TAtlasFindingScope.Group;
  Result.Kinds := [TAtlasFindingKind.Error, TAtlasFindingKind.Warning, TAtlasFindingKind.Info];
end;

type
  TAtlasFindingFileSet = class(TInterfacedObject, IAtlasFindingFileSet)
  private
    FNames: TDictionary<string, Boolean>;
  public
    constructor Create(const AFiles: TArray<string>);
    destructor Destroy; override;
    function Contains(const AFileName: string): Boolean;
  end;

constructor TAtlasFindingFileSet.Create(const AFiles: TArray<string>);
var
  mName: string;
begin
  inherited Create;
  FNames := TDictionary<string, Boolean>.Create(Length(AFiles));
  for mName in AFiles do
  begin
    FNames.AddOrSetValue(TPathKeys.KeyOf(mName), True);
  end;
end;

destructor TAtlasFindingFileSet.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

function TAtlasFindingFileSet.Contains(const AFileName: string): Boolean;
begin
  Result := FNames.ContainsKey(TPathKeys.KeyOf(AFileName));
end;

procedure TAtlasFindingFilter.SetFiles(const AFiles: TArray<string>);
begin
  FFiles := AFiles;
  FFileSet := nil;
  if AFiles <> nil then
  begin
    FFileSet := TAtlasFindingFileSet.Create(AFiles);
  end;
end;

/// <summary>Meldung, Code oder Dateiname enthalten ANeedle (klein geschrieben).</summary>
function ContainsNeedle(const AFinding: TAtlasFinding; const ANeedle: string): Boolean;
begin
  Result := AFinding.Problem.Message.ToLower.Contains(ANeedle) or AFinding.Problem.Code.ToLower.Contains(ANeedle) or
    ExtractFileName(AFinding.FileName).ToLower.Contains(ANeedle);
end;

function TAtlasFindingFilter.MatchesAnyAge(const AFinding: TAtlasFinding): Boolean;
begin
  Result := Compiler or (AFinding.Category <> TAtlasFindingCategory.Compiler);
  Result := Result and (not OneCategory or (AFinding.Category = Category));
  if Scope = TAtlasFindingScope.CurrentFile then
  begin
    Result := Result and TPathKeys.Same(AFinding.FileName, CurrentFile);
  end
  else
  begin
    Result := Result and ((FFileSet = nil) or FFileSet.Contains(AFinding.FileName));
  end;
  Result := Result and ((Text = '') or ContainsNeedle(AFinding, Text.ToLower));
  // Quelle (#1819): „Atlas und IDE“ lässt alle durch.
  if Origin = TAtlasFindingOrigin.AtlasOnly then
  begin
    Result := Result and (TAtlasIdeErrors.OriginOf(AFinding.Problem) = TAtlasProblemOrigin.Atlas);
  end
  else if Origin = TAtlasFindingOrigin.IdeOnly then
  begin
    Result := Result and (TAtlasIdeErrors.OriginOf(AFinding.Problem) = TAtlasProblemOrigin.Ide);
  end;
end;

function TAtlasFindingFilter.MatchesExceptKind(const AFinding: TAtlasFinding): Boolean;
begin
  Result := MatchesAnyAge(AFinding) and ((NewCode = nil) or
    NewCode.Touches(AFinding.FileName, AFinding.Problem.StartLine, AFinding.Problem.EndLine));
end;

function TAtlasFindingFilter.Matches(const AFinding: TAtlasFinding): Boolean;
begin
  Result := (AFinding.Kind in Kinds) and MatchesExceptKind(AFinding);
end;

{ TAtlasFindings }

class function TAtlasFindings.UnitKey(const AFileName: string): string;
var
  mExtension: string;
begin
  Result := TPathKeys.KeyOf(AFileName);
  mExtension := ExtractFileExt(Result);
  if SameText(mExtension, '.dfm') or SameText(mExtension, '.fmx') then
  begin
    Result := TPathKeys.KeyOf(ChangeFileExt(Result, '.pas'));
  end;
end;

class function TAtlasFindings.TryParseClosedUnits(const AText: string; out AValue: TAtlasClosedUnits): Boolean;
var
  mValue: TAtlasClosedUnits;
begin
  for mValue := Low(TAtlasClosedUnits) to High(TAtlasClosedUnits) do
  begin
    if SameText(AText, cClosedUnitsNames[mValue]) then
    begin
      AValue := mValue;
      Exit(True);
    end;
  end;
  AValue := TAtlasClosedUnits.Dimmed;
  Result := False;
end;

class function TAtlasFindings.KindOf(ASeverity: TAtlasProblemSeverity): TAtlasFindingKind;
begin
  case ASeverity of
    TAtlasProblemSeverity.Error:
      Result := TAtlasFindingKind.Error;
    TAtlasProblemSeverity.Warning:
      Result := TAtlasFindingKind.Warning;
  else
    Result := TAtlasFindingKind.Info;
  end;
end;

class function TAtlasFindings.CategoryOf(const AProblem: TAtlasProblem): TAtlasFindingCategory;
var
  mCategory: TAtlasFindingCategory;
begin
  if AProblem.IsCompiler then
  begin
    Exit(TAtlasFindingCategory.Compiler);
  end;
  for mCategory := Low(TAtlasFindingCategory) to Pred(TAtlasFindingCategory.Compiler) do
  begin
    if SameText(AProblem.Category, cCategoryNames[mCategory]) then
    begin
      Exit(mCategory);
    end;
  end;
  Result := TAtlasFindingCategory.Other;
end;

type
  /// <summary>Zeilen einer Datei von der Platte, höchstens einmal gelesen (Hänger mit vielen Befunden).</summary>
  TDiskLines = record
    FileName: string;
    ReadLines: TFunc<string, TArray<string>>;
    Lines: TArray<string>;
    Read: Boolean;
    function Line(AIndex: Integer): string;
  end;

{ TDiskLines }

function TDiskLines.Line(AIndex: Integer): string;
begin
  Result := '';
  if not Assigned(ReadLines) then
  begin
    Exit;
  end;
  if not Read then
  begin
    Lines := ReadLines(FileName);
    Read := True;
  end;
  if AIndex < Length(Lines) then
  begin
    Result := Lines[AIndex];
  end;
end;

function LastStartLine(const AProblems: TArray<TAtlasProblem>): Integer;
var
  mProblem: TAtlasProblem;
begin
  Result := -1;
  for mProblem in AProblems do
  begin
    Result := Max(Result, mProblem.StartLine);
  end;
end;

class function TAtlasFindings.IsFinding(const AProblem: TAtlasProblem): Boolean;
begin
  Result := not AProblem.Unnecessary and not AProblem.IsUses and
    not SameText(AProblem.Source, TAtlasProblemStore.cTestSource);
end;

class function TAtlasFindings.FromStore(AStore: TAtlasProblemStore; const AFiles: TArray<string>;
  const AReadLines: TFunc<string, TArray<string>>): TArray<TAtlasFinding>;
var
  mFiles: TArray<string>;
  mParts: TArray<TArray<TAtlasFinding>>;
  mIndex: Integer;
begin
  mFiles := AFiles;
  if mFiles = nil then
  begin
    mFiles := AStore.Files;
  end;
  SetLength(mParts, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    mParts[mIndex] := FromStoreFile(AStore, mFiles[mIndex], AReadLines);
  end;
  Result := Concat(mParts);
end;

class function TAtlasFindings.FromStoreFile(AStore: TAtlasProblemStore; const AFileName: string;
  const AReadLines: TFunc<string, TArray<string>>): TArray<TAtlasFinding>;
var
  mText: string;
  mProblems: TArray<TAtlasProblem>;
  mLines: TArray<string>;
  mProblem: TAtlasProblem;
  mDisk: TDiskLines;
begin
  mProblems := AStore.WithIde(AFileName);
  if AStore.ListHints then
  begin
    mProblems := mProblems + AStore.UnusedUses(AFileName) + AStore.MovableUses(AFileName);
  end;
  Result := nil;
  if mProblems = nil then
  begin
    Exit;
  end;
  SetLength(mLines, LastStartLine(mProblems) + 1);
  // Die Platte höchstens einmal je Datei, nicht je Zeile.
  mDisk := Default(TDiskLines);
  mDisk.FileName := AFileName;
  mDisk.ReadLines := AReadLines;
  for mProblem in mProblems do
  begin
    if (mProblem.StartLine < 0) or (mLines[mProblem.StartLine] <> '') then
    begin
      Continue;
    end;
    if AStore.LineText(AFileName, mProblem.StartLine, mText) then
    begin
      mLines[mProblem.StartLine] := mText;
    end
    else
    begin
      mLines[mProblem.StartLine] := mDisk.Line(mProblem.StartLine);
    end;
  end;
  Result := FromProblems(AFileName, mProblems, mLines, AStore.ListHints);
end;

class function TAtlasFindings.Concat(const AParts: TArray<TArray<TAtlasFinding>>): TArray<TAtlasFinding>;
var
  mPart: TArray<TAtlasFinding>;
  mCount, mIndex: Integer;
begin
  mCount := 0;
  for mPart in AParts do
  begin
    Inc(mCount, Length(mPart));
  end;
  SetLength(Result, mCount);
  mCount := 0;
  for mPart in AParts do
  begin
    for mIndex := 0 to High(mPart) do
    begin
      Result[mCount] := mPart[mIndex];
      Inc(mCount);
    end;
  end;
end;

class function TAtlasFindings.IsListedHint(const AProblem: TAtlasProblem): Boolean;
begin
  Result := (AProblem.UsesState = TAtlasProblem.cUsesUnused) or
    (AProblem.UsesState = TAtlasProblem.cUsesImplementation);
end;

class function TAtlasFindings.FromProblems(const AFileName: string; const AProblems: TArray<TAtlasProblem>;
  const ALines: TArray<string>): TArray<TAtlasFinding>;
begin
  Result := FromProblems(AFileName, AProblems, ALines, False);
end;

class function TAtlasFindings.FromProblems(const AFileName: string; const AProblems: TArray<TAtlasProblem>;
  const ALines: TArray<string>; AListHints: Boolean): TArray<TAtlasFinding>;
var
  mProblem: TAtlasProblem;
  mFinding: TAtlasFinding;
  mSeen: TDictionary<string, Integer>;
  mBase: string;
  mNumber, mCount: Integer;
begin
  SetLength(Result, Length(AProblems));
  mCount := 0;
  mSeen := TDictionary<string, Integer>.Create;
  try
    for mProblem in AProblems do
    begin
      if not IsFinding(mProblem) and not (AListHints and IsListedHint(mProblem)) then
      begin
        Continue;
      end;
      mFinding := Default(TAtlasFinding);
      mFinding.FileName := AFileName;
      mFinding.Problem := mProblem;
      mFinding.Kind := KindOf(mProblem.Severity);
      mFinding.Category := CategoryOf(mProblem);
      if (mProblem.StartLine >= 0) and (mProblem.StartLine < Length(ALines)) then
      begin
        mFinding.LineText := ALines[mProblem.StartLine].Trim;
      end;
      mBase := TPathKeys.KeyOf(AFileName) + '|' + mProblem.Source + '|' + mProblem.Code + '|' + mProblem.Message;
      if not mSeen.TryGetValue(mBase, mNumber) then
      begin
        mNumber := 0;
      end;
      Inc(mNumber);
      mSeen.AddOrSetValue(mBase, mNumber);
      mFinding.Key := mBase + '|' + IntToStr(mNumber);
      Result[mCount] := mFinding;
      Inc(mCount);
    end;
  finally
    mSeen.Free;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasFindings.Shorten(const AText: string; AMax: Integer): string;
begin
  Result := TAtlasFinding.Shorten(AText, AMax);
end;

/// <summary>Teil einer Spaltenliste („-rule:120“): Name, Breite (0 ohne) und ob ausgeblendet.</summary>
procedure SplitColumnPart(const APart: string; out AName: string; out AWidth: Integer; out AHidden: Boolean);
var
  mColon: Integer;
begin
  AName := APart.Trim;
  AHidden := AName.StartsWith('-');
  if AHidden then
  begin
    AName := AName.Substring(1).Trim;
  end;
  AWidth := 0;
  mColon := AName.IndexOf(':');
  if mColon >= 0 then
  begin
    AWidth := Max(0, StrToIntDef(AName.Substring(mColon + 1).Trim, 0));
    AName := AName.Substring(0, mColon).Trim;
  end;
end;

/// <summary>Spalte zum Namen; False bei unbekanntem Namen.</summary>
function ColumnByName(const AName: string; out AColumn: TAtlasFindingColumn): Boolean;
var
  mCandidate: TAtlasFindingColumn;
begin
  AColumn := TAtlasFindingColumn.Icon;
  for mCandidate := Low(TAtlasFindingColumn) to High(TAtlasFindingColumn) do
  begin
    if SameText(AName, TAtlasFindings.cColumnNames[mCandidate]) then
    begin
      AColumn := mCandidate;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasFindings.CheckedCount(AStore: TAtlasProblemStore; const AProjectFiles: TArray<string>): Integer;
var
  mFileName: string;
begin
  Result := 0;
  for mFileName in AProjectFiles do
  begin
    if AStore.Contains(mFileName) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasFindings.ParseColumns(const AText: string): TArray<TAtlasFindingColumnState>;
var
  mPart, mName: string;
  mColumn: TAtlasFindingColumn;
  mHidden: Boolean;
  mWidth: Integer;
  mTaken: set of TAtlasFindingColumn;
begin
  Result := nil;
  mTaken := [];
  for mPart in AText.Split([',']) do
  begin
    SplitColumnPart(mPart, mName, mWidth, mHidden);
    if ColumnByName(mName, mColumn) and not (mColumn in mTaken) then
    begin
      Include(mTaken, mColumn);
      Result := Result + [TAtlasFindingColumnState.Create(mColumn, mWidth, not mHidden or IsMandatory(mColumn))];
    end;
  end;
  for mColumn := Low(TAtlasFindingColumn) to High(TAtlasFindingColumn) do
  begin
    if not (mColumn in mTaken) then
    begin
      Result := Result + [TAtlasFindingColumnState.Create(mColumn, 0, True)];
    end;
  end;
end;

class function TAtlasFindings.FormatColumns(const AColumns: TArray<TAtlasFindingColumnState>): string;
var
  mState: TAtlasFindingColumnState;
  mPart: string;
begin
  Result := '';
  for mState in AColumns do
  begin
    mPart := cColumnNames[mState.Column];
    if not mState.Visible and not IsMandatory(mState.Column) then
    begin
      mPart := '-' + mPart;
    end;
    if mState.Width > 0 then
    begin
      mPart := mPart + ':' + IntToStr(mState.Width);
    end;
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mPart;
  end;
end;

class function TAtlasFindings.IsMandatory(AColumn: TAtlasFindingColumn): Boolean;
begin
  Result := not (AColumn in [TAtlasFindingColumn.Message, TAtlasFindingColumn.Rule, TAtlasFindingColumn.Compiler,
    TAtlasFindingColumn.Source]);
end;

class function TAtlasFindings.TryParseScope(const AText: string; out AScope: TAtlasFindingScope): Boolean;
var
  mScope: TAtlasFindingScope;
begin
  for mScope := Low(TAtlasFindingScope) to High(TAtlasFindingScope) do
  begin
    if SameText(AText, cScopeNames[mScope]) then
    begin
      AScope := mScope;
      Exit(True);
    end;
  end;
  AScope := TAtlasFindingScope.Group;
  Result := False;
end;

class function TAtlasFindings.TryParseGrouping(const AText: string; out AGrouping: TAtlasFindingGrouping): Boolean;
var
  mGrouping: TAtlasFindingGrouping;
begin
  for mGrouping := Low(TAtlasFindingGrouping) to High(TAtlasFindingGrouping) do
  begin
    if SameText(AText, cGroupingNames[mGrouping]) then
    begin
      AGrouping := mGrouping;
      Exit(True);
    end;
  end;
  AGrouping := TAtlasFindingGrouping.ByFile;
  Result := False;
end;

class function TAtlasFindings.AsText(const AFindings: TArray<TAtlasFinding>): string;
const
  cKindWords: array[TAtlasFindingKind] of string = ('error', 'warning', 'info');
var
  mItem: TAtlasFinding;
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mItem in AFindings do
    begin
      mBuilder.Append(mItem.Location).Append(': ').Append(cKindWords[mItem.Kind]);
      if mItem.Rule <> '' then
      begin
        mBuilder.Append(' [').Append(mItem.Rule).Append(']');
      end;
      mBuilder.Append(' ').Append(mItem.Problem.Message).Append(#13#10);
      if mItem.LineText <> '' then
      begin
        mBuilder.Append('    ').Append(mItem.LineText).Append(#13#10);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasFindings.CategoryName(ACategory: TAtlasFindingCategory): string;
begin
  Result := cCategoryNames[ACategory];
end;

class function TAtlasFindings.RulelessOf(const AProblem: TAtlasProblem): TAtlasFindingRuleless;
begin
  if AProblem.Code <> '' then
  begin
    Result := TAtlasFindingRuleless.None;
  end
  else if AProblem.IsIde then
  begin
    Result := TAtlasFindingRuleless.Ide;
  end
  else if AProblem.IsCompiler then
  begin
    Result := TAtlasFindingRuleless.Compiler;
  end
  else
  begin
    Result := TAtlasFindingRuleless.Other;
  end;
end;

{ TAtlasFindingsLayout }

class function TAtlasFindingsLayout.FromSettings(const ASettings: TAtlasPluginSettings): TAtlasFindingsLayout;
begin
  Result.Scope := ASettings.ProblemsWindowScope;
  Result.ScopeProject := ASettings.ProblemsWindowScopeProject;
  Result.GroupBy := ASettings.ProblemsWindowGroupBy;
  Result.Columns := ASettings.ProblemsWindowColumns;
  Result.OpenFirst := ASettings.ProblemsWindowOpenFirst;
  Result.HiddenControls := ASettings.ProblemsWindowHiddenControls;
end;

class function TAtlasFindingsLayout.Create(const ABefore: TAtlasFindingsLayout; AScope: TAtlasFindingScope;
  const AScopeProject: string; AGrouping: TAtlasFindingGrouping; const AColumns: string;
  AOpenFirst: Boolean): TAtlasFindingsLayout;
begin
  Result := ABefore;
  Result.Scope := TAtlasFindings.cScopeNames[AScope];
  if AScope = TAtlasFindingScope.Project then
  begin
    Result.ScopeProject := AScopeProject;
  end;
  Result.GroupBy := TAtlasFindings.cGroupingNames[AGrouping];
  Result.Columns := AColumns;
  Result.OpenFirst := AOpenFirst;
end;

function TAtlasFindingsLayout.Same(const AOther: TAtlasFindingsLayout): Boolean;
begin
  Result := (Scope = AOther.Scope) and (ScopeProject = AOther.ScopeProject) and (GroupBy = AOther.GroupBy) and
    (Columns = AOther.Columns) and (OpenFirst = AOther.OpenFirst) and (HiddenControls = AOther.HiddenControls);
end;

procedure TAtlasFindingsLayout.ApplyTo(var ASettings: TAtlasPluginSettings);
begin
  ASettings.ProblemsWindowScope := Scope;
  ASettings.ProblemsWindowScopeProject := ScopeProject;
  ASettings.ProblemsWindowGroupBy := GroupBy;
  ASettings.ProblemsWindowColumns := Columns;
  ASettings.ProblemsWindowOpenFirst := OpenFirst;
  ASettings.ProblemsWindowHiddenControls := HiddenControls;
end;

{ TAtlasFindingsWindow }

class function TAtlasFindingsWindow.ShownFiles(AScope: TAtlasFindingScope; const ACurrent: string;
  const AFiles: TArray<string>): TArray<string>;
begin
  if AScope = TAtlasFindingScope.CurrentFile then
  begin
    Result := TArray<string>.Create(ACurrent);
    Exit;
  end;
  Result := AFiles;
end;

class function TAtlasFindingsWindow.InputsKey(AScope: TAtlasFindingScope; const ACurrent, AFilesKey: string;
  const AOpened: TArray<string>; AChecked: Boolean): string;
begin
  Result := Ord(AScope).ToString + '|' + ACurrent + '|' + AFilesKey + '|' + string.Join(';', AOpened) + '|' +
    BoolToStr(AChecked, True);
end;

class function TAtlasFindingsWindow.ProgressDue(AAt, ANow: UInt64; ARefreshMs: Cardinal): Boolean;
begin
  Result := (AAt = 0) or (ANow < AAt) or (ANow - AAt >= ARefreshMs);
end;

end.
