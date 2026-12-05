unit Atlas.IDE.Search.Find.Contract;

// Atlas-Suche (#877, #878, Ersetzen #893, Dateimasken #2287): Datentypen, die
// Fenster und Logik teilen, und die Schnittstellen der Logik. Die Logik selbst
// (Treffer, Bereiche, Dateien, Ersetzen, Trefferliste) erzeugt die Komposition
// (TAtlasFindLogic) und reicht sie an die Teile des Fensters weiter.
// Zeilen und Zeichen sind 0-basiert; ein #13 am Zeilenende zählt nicht.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MultiCarets;

type
  {$SCOPEDENUMS ON}
  /// <summary>Suchbereich: ganze Unit (Vorgabe, auch für Default()), Routine am Cursor (mit lokalen
  /// Deklarationen), Auswahl; über Dateien (#893): offene Dateien, aktives Projekt, Projektgruppe. Die
  /// Reihenfolge ist die der Bereichsliste in der Suchleiste.</summary>
  TAtlasSearchScope = (UnitFile, Method, Selection, OpenFiles, Project, ProjectGroup);
  {$SCOPEDENUMS OFF}

  TAtlasSearchOptions = record
    CaseSensitive: Boolean;
    WholeWord: Boolean;
    /// <summary>Nur Bezeichner, keine Kommentare und Strings (Groß-/Kleinschreibung egal wie in Pascal).</summary>
    Identifier: Boolean;
    /// <summary>Suchtext ist ein regulärer Ausdruck (#893, search.regex).</summary>
    Regex: Boolean;
    /// <summary>Ersatz übernimmt die Schreibweise des Treffers (#2285, Schalter „AB“); wirkt nur ohne
    /// CaseSensitive. Gehört nicht zum Schlüssel der Suche (FilesKey): Gefunden wird dasselbe.</summary>
    PreserveCase: Boolean;
    /// <summary>Suchtext ist ein Wert (#2607, Schalter „Wert“, search.value): Zahlen, Zeichen und Farben in allen
    /// Schreibweisen; die übrigen Optionen gelten dann nicht.</summary>
    Value: Boolean;
    class function Create(ACaseSensitive, AWholeWord, AIdentifier: Boolean): TAtlasSearchOptions; overload; static;
    class function Create(ACaseSensitive, AWholeWord, AIdentifier, ARegex: Boolean): TAtlasSearchOptions; overload;
      static;
    /// <summary>Übernimmt der Ersatz die Schreibweise des Treffers? PreserveCase und keine Rücksicht auf die
    /// Schreibweise beim Suchen (Bezeichner ohne Regex ignoriert sie immer).</summary>
    function KeepsCase: Boolean;
  end;

  /// <summary>Position im Text, 0-basiert.</summary>
  TAtlasSearchPos = record
    Line: Integer;
    Character: Integer;
    class function Create(ALine, ACharacter: Integer): TAtlasSearchPos; static;
    /// <summary>-1, 0 oder 1 wie CompareValue.</summary>
    class function Compare(const A, B: TAtlasSearchPos): Integer; static;
  end;

  /// <summary>Bereich von Start (einschließlich) bis Stop (ausschließlich).</summary>
  TAtlasSearchArea = record
    Start: TAtlasSearchPos;
    Stop: TAtlasSearchPos;
    class function Create(AStartLine, AStartCharacter, AStopLine, AStopCharacter: Integer): TAtlasSearchArea; static;
    /// <summary>Ganzer Text der Zeilen.</summary>
    class function Whole(const ALines: TArray<string>): TAtlasSearchArea; static;
    function IsEmpty: Boolean;
    /// <summary>Liegt der Abschnitt [AFrom, ATo) ganz im Bereich?</summary>
    function Covers(const AFrom, ATo: TAtlasSearchPos): Boolean;
    function Contains(const APos: TAtlasSearchPos): Boolean;
  end;

  TAtlasSearchHit = record
    Line: Integer;
    Character: Integer;
    Length: Integer;
    /// <summary>Zusatz für die Trefferliste, etwa die Schreibweise eines Werts („hex“, „constant cPanel“, #2607);
    /// '' ohne.</summary>
    Note: string;
    class function Create(ALine, ACharacter, ALength: Integer): TAtlasSearchHit; static;
    function StartPos: TAtlasSearchPos;
    function StopPos: TAtlasSearchPos;
  end;

  /// <summary>Die zuletzt benutzte Suche (F3/Umschalt+F3 machen damit weiter).</summary>
  TAtlasSearchQuery = record
    Text: string;
    Options: TAtlasSearchOptions;
    Scope: TAtlasSearchScope;
    /// <summary>Stufe der Routine bei Scope Method: 0 = innerste.</summary>
    Level: Integer;
    /// <summary>Bereich beim Suchen; bei Scope Selection maßgeblich (die Auswahl wandert mit den Treffern).</summary>
    Area: TAtlasSearchArea;
    FileName: string;
    /// <summary>Dateimasken der Suche über Dateien (#2287) als Rohtext; leer = alle Quelltexte. Ungültiger Text
    /// gilt beim Suchen als leer; gemeldet wird er von der Suchleiste.</summary>
    FileMasks: string;
    function IsEmpty: Boolean;
    /// <summary>Schlüssel der Suche über Dateien: Text, Optionen, Bereich und Dateimasken.</summary>
    function FilesKey: string;
  end;

  {$SCOPEDENUMS ON}
  TAtlasFileMaskError = (None, EmptyExclude, InvalidChar, InvalidPattern);
  /// <summary>Eingabe im Modus „Wert“ (#2607): ein Wert, kein Wert (Grund vom Server) oder keine Antwort des
  /// Servers.</summary>
  TAtlasValueCheck = (Valid, Invalid, NoServer);
  {$SCOPEDENUMS OFF}

  TAtlasFileMasks = record
    /// <summary>Einschlussmasken, normalisiert: "\" statt "/", klein.</summary>
    Includes: TArray<string>;
    /// <summary>Ausschlussmasken ohne "!", normalisiert wie Includes.</summary>
    Excludes: TArray<string>;
    function IsEmpty: Boolean;
    function HasIncludes: Boolean;
  end;

  TAtlasSearchSource = record
    FileName: string;
    /// <summary>Text aus dem Puffer der IDE; ohne HasText lädt Run die Datei.</summary>
    Text: string;
    HasText: Boolean;
    class function FromDisk(const AFileName: string): TAtlasSearchSource; static;
    class function FromBuffer(const AFileName, AText: string): TAtlasSearchSource; static;
  end;

  TAtlasFileHits = record
    FileName: string;
    /// <summary>Durchsuchter Text; vor dem Ersetzen wird geprüft, ob die Datei noch so aussieht.</summary>
    Text: string;
    Lines: TArray<string>;
    Hits: TArray<TAtlasSearchHit>;
  end;

  /// <summary>Fundstelle von NextLocation: Datei in den Ergebnissen, Treffer darin; Wrapped nach einem Umlauf.
  /// </summary>
  TAtlasFileLocation = record
    FileIndex: Integer;
    HitIndex: Integer;
    Wrapped: Boolean;
  end;

  TAtlasSearchLoader = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Treffer der Suche AQuery im ganzen Text AText der Datei AFileName.</summary>
  TAtlasSearchFileText = reference to function(const AFileName, AText: string; const AQuery: TAtlasSearchQuery):
    TAtlasFileHits;

  TAtlasFileSearchSummary = record
    Files: Integer;
    FilesWithHits: Integer;
    Hits: Integer;
    Skipped: Integer;
    /// <summary>Dateien, die die Dateimasken abgelehnt haben (von Sources, nicht von Run gezählt).</summary>
    MaskSkipped: Integer;
    Cancelled: Boolean;
  end;

  TAtlasReplacePreview = record
    /// <summary>Text des Treffers.</summary>
    Before: string;
    /// <summary>Text nach dem Ersetzen.</summary>
    After: string;
    /// <summary>„vorher → nachher“.</summary>
    function Caption: string;
  end;

  {$SCOPEDENUMS ON}
  TAtlasReplaceRowKind = (FileRow, HitRow);
  {$SCOPEDENUMS OFF}

  TAtlasReplaceRow = record
    Kind: TAtlasReplaceRowKind;
    FileIndex: Integer;
    /// <summary>-1 bei der Kopfzeile einer Datei.</summary>
    HitIndex: Integer;
    Checked: Boolean;
    FileName: string;
    /// <summary>Zeile des Treffers, 1-basiert (Kopfzeile: 0).</summary>
    Line: Integer;
    /// <summary>Kopfzeile: Dateiname; Treffer: Zeilentext.</summary>
    Text: string;
    /// <summary>„vorher → nachher“; ohne Regex ist „nachher“ der Ersatz selbst.</summary>
    Preview: string;
  end;

  /// <summary>Ist die Datei schreibgeschützt?</summary>
  TAtlasReplaceFileCheck = reference to function(const AFileName: string): Boolean;

  /// <summary>Aktueller Text der Datei (Puffer der IDE vor der Platte).</summary>
  TAtlasReplaceFileText = reference to function(const AFileName: string): string;

  /// <summary>Ergebnis der Planung beim Ersetzen über Dateien: Zahl der Ersetzungen und Dateien,
  /// schreibgeschützte und seit der Suche geänderte Dateien (fallen heraus).</summary>
  TAtlasReplaceSummary = record
    Replacements: Integer;
    Files: Integer;
    ReadOnly: TArray<string>;
    Changed: TArray<string>;
  end;

  TAtlasSearchEntry = record
    /// <summary>Zeile, 1-basiert.</summary>
    Line: Integer;
    /// <summary>Editorspalte, 1-basiert, Tabs aufgelöst.</summary>
    Column: Integer;
    Text: string;
  end;

  TAtlasSearchRoutine = record
    Area: TAtlasSearchArea;
    /// <summary>Kopfzeile ab dem Schlüsselwort, ohne Leerraum am Rand (für die Anzeige).</summary>
    Caption: string;
  end;

  TAtlasSearchRoutineGroup = record
    /// <summary>„TFoo.Bar“, „TFoo.Bar › Inner“; '' = Unit-Ebene.</summary>
    Caption: string;
    /// <summary>Position des Routinenkopfs wie bei den Treffern: Zeile 1-basiert, Spalte als Editorspalte (Tabs
    /// aufgelöst); Unit-Ebene: erster Treffer.</summary>
    HeadLine, HeadColumn: Integer;
    Entries: TArray<TAtlasSearchEntry>;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Zeile einer Trefferliste im Meldungsfenster (#2292): Titel ohne Ort oder Treffer mit Ort.</summary>
  TAtlasSearchListLineKind = (Title, Hit);
  {$SCOPEDENUMS OFF}

  /// <summary>Zeile, wie sie in den Reiter „Atlas-Suche“ geschrieben wurde (#2292).</summary>
  TAtlasSearchListLine = record
    Kind: TAtlasSearchListLineKind;
    FileName: string;
    Text: string;
    /// <summary>Zeile und Editorspalte, 1-basiert (Titel: 0).</summary>
    Line: Integer;
    Column: Integer;
    /// <summary>Index der Kopfzeile, unter der der Treffer steht (Gruppierung nach Routine); -1 ohne.</summary>
    Parent: Integer;
    class function Title(const AText: string): TAtlasSearchListLine; static;
    class function Hit(const AFileName, AText: string; ALine, AColumn, AParent: Integer): TAtlasSearchListLine;
      static;
  end;

  /// <summary>Inhalt einer Trefferliste samt der Suche, die sie erzeugt hat (#2292).</summary>
  TAtlasSearchList = record
    /// <summary>Name der Meldungsgruppe; '' für den Reiter der aktuellen Suche.</summary>
    Name: string;
    Query: TAtlasSearchQuery;
    Lines: TArray<TAtlasSearchListLine>;
  end;

  /// <summary>Festgehaltene Trefferlisten der Atlas-Suche (#2292): die aktuelle Liste wird mitgeschrieben;
  /// „Festhalten“ legt sie als eigene Liste ab, höchstens AMax, die älteste fällt weg. Gilt bis zum Entladen.
  /// </summary>
  IAtlasSearchKeptLists = interface
    ['{4B7E2C19-8F3A-4D61-9C05-A2E7B3D18F64}']
    /// <summary>Neue aktuelle Liste für die Suche AQuery beginnen (die alte fällt weg).</summary>
    procedure BeginCurrent(const AQuery: TAtlasSearchQuery);
    /// <summary>Zeile an die aktuelle Liste anhängen; Ergebnis ihr Index (für Parent).</summary>
    function AddCurrent(const ALine: TAtlasSearchListLine): Integer;
    function Current: TAtlasSearchList;
    /// <summary>Aktuelle Liste unter einem freien Namen ab ABaseName festhalten; False ohne Liste oder mit
    /// AMax &lt;= 0. ADropped: Namen der Listen, die wegen AMax wegfielen (älteste zuerst).</summary>
    function Keep(const ABaseName: string; AMax: Integer; out AKept: TAtlasSearchList;
      out ADropped: TArray<string>): Boolean;
    /// <summary>Auf höchstens AMax Listen kürzen (Einstellung verkleinert); Namen der weggefallenen.</summary>
    function Trim(AMax: Integer): TArray<string>;
    /// <summary>Festgehaltene Listen, älteste zuerst (ohne Zeilen).</summary>
    function Lists: TArray<TAtlasSearchList>;
    function Find(const AName: string; out AList: TAtlasSearchList): Boolean;
    /// <summary>Liste entfernen; False, wenn es sie nicht gibt.</summary>
    function Remove(const AName: string): Boolean;
    /// <summary>Alle festgehaltenen Listen entfernen; Ergebnis ihre Namen.</summary>
    function Clear: TArray<string>;
  end;

  /// <summary>Treffer der Suche über Dateien mit Häkchen je Datei und Treffer, für das Fenster „Ersetzen“ (#893).
  /// </summary>
  IAtlasReplaceList = interface
    ['{DFD84F7B-C493-4C69-AD75-2B195AC6BD3C}']
    function GetResults: TArray<TAtlasFileHits>;
    function GetQuery: TAtlasSearchQuery;
    function GetReplace: string;
    procedure SetReplace(const AValue: string);
    /// <summary>Treffer einer Datei anhängen, alle angehakt.</summary>
    procedure Add(const AFile: TAtlasFileHits);
    procedure SetFileChecked(AFile: Integer; AValue: Boolean);
    procedure SetHitChecked(AFile, AHit: Integer; AValue: Boolean);
    function FileChecked(AFile: Integer): Boolean;
    function HitChecked(AFile, AHit: Integer): Boolean;
    function CheckedCount: Integer;
    function HitCount: Integer;
    /// <summary>Zeilen der Liste: je Datei eine Kopfzeile und ihre Treffer mit Vorschau.</summary>
    function Rows: TArray<TAtlasReplaceRow>;
    /// <summary>Änderungen der angehakten Treffer planen; schreibgeschützte und geänderte Dateien bleiben
    /// draußen.</summary>
    function Plan(const AIsReadOnly: TAtlasReplaceFileCheck; const ACurrentText: TAtlasReplaceFileText):
      TAtlasReplaceSummary;
    /// <summary>Die zuletzt geplanten Änderungen als ein Schritt AAction anwenden; '' oder der Fehler.</summary>
    function Apply(const AAction: string): string;
    property Results: TArray<TAtlasFileHits> read GetResults;
    property Query: TAtlasSearchQuery read GetQuery;
    property Replace: string read GetReplace write SetReplace;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Gruppe eines Regex-Bausteins (#2293): Menü am Suchfeld (Allgemein, Delphi, Eigene) bzw. am
  /// Ersetzen-Feld (Replace).</summary>
  TAtlasRegexSnippetGroup = (General, Delphi, Own, Replace);
  /// <summary>Eingebaute Bausteine; Own = eigener aus search.regexSnippets (Name im Baustein).</summary>
  TAtlasRegexSnippetId = (Own, WordBoundary, AnyLazy, Group, LineStart, LineEnd, Digits, StringLiteral, Identifier,
    TypeCast, Directive, MethodHead, HexNumber, LineComment, BraceComment, ParenComment, ReplaceWhole, ReplaceGroup,
    ReplaceNamed, ReplaceDollar);
  {$SCOPEDENUMS OFF}

  TAtlasRegexSnippet = record
    Id: TAtlasRegexSnippetId;
    Group: TAtlasRegexSnippetGroup;
    /// <summary>Name eines eigenen Bausteins; eingebaute benennt die Leiste nach Id (beide Sprachen).</summary>
    Name: string;
    Pattern: string;
    /// <summary>Beispiel, das der Ausdruck trifft (Hinweis im Menü); '' ohne.</summary>
    Example: string;
    /// <summary>Sucht Kommentare oder Strings: im Modus „Bezeichner“ ohne Sinn, dort ausgegraut.</summary>
    NeedsComments: Boolean;
    /// <summary>Umschließt die Markierung im Feld (Gruppe „(…)“) statt sie zu ersetzen.</summary>
    Wraps: Boolean;
  end;

  /// <summary>Ungültiger eigener Baustein: Name (oder Nummer) und Fehlertext der Regex-Engine bzw. '' bei fehlenden
  /// Angaben.</summary>
  TAtlasRegexSnippetError = record
    Name: string;
    Detail: string;
  end;

  /// <summary>Feldtext nach dem Einfügen eines Bausteins und Schreibmarke (0-basiert).</summary>
  TAtlasRegexSnippetInsert = record
    Text: string;
    Caret: Integer;
  end;

  /// <summary>Regex-Bausteine für die Menüs an „.*“ und am Ersetzen-Feld (#2293).</summary>
  IAtlasRegexSnippets = interface
    ['{51FFEC7A-9D03-41AB-A552-CA3C1CBA9ADA}']
    /// <summary>Eingebaute Bausteine für das Suchfeld: erst Allgemein, dann Delphi.</summary>
    function Search: TArray<TAtlasRegexSnippet>;
    /// <summary>Bausteine für das Ersetzen-Feld ($0, $1, ${name}, $$).</summary>
    function Replace: TArray<TAtlasRegexSnippet>;
    /// <summary>Eigene Bausteine aus AJson (search.regexSnippets: Liste aus name und pattern); ungültige fallen
    /// heraus und stehen in AErrors.</summary>
    function Own(const AJson: string; out AErrors: TArray<TAtlasRegexSnippetError>): TArray<TAtlasRegexSnippet>;
    /// <summary>ASnippet in AText an der Markierung (ASelStart, ASelLength; 0-basiert) einfügen.</summary>
    function Insert(const AText: string; ASelStart, ASelLength: Integer; const ASnippet: TAtlasRegexSnippet):
      TAtlasRegexSnippetInsert;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Alle Treffer markieren (#2284): Marken stehen bereit, keine Treffer, mehr Treffer als die Grenze.
  /// </summary>
  TAtlasSelectAllCheck = (Ready, NoHits, TooMany);
  {$SCOPEDENUMS OFF}

const
  /// <summary>Höchstzahl der Marken bei „Alle markieren“ (#2284); darüber ein Hinweis statt Marken.</summary>
  cAtlasSearchSelectAllLimit = 500;

type
  /// <summary>Suche nach Werten (#2607, TAtlasValueHits): Treffer eines Werts in allen Schreibweisen über den
  /// Server. Threadsicher.</summary>
  IAtlasValueSearch = interface
    ['{B29AA7AC-36BC-40B3-A05D-EC67B8CEE143}']
    /// <summary>Treffer von AValue in ALines, die ganz im Bereich AArea liegen, in Textreihenfolge.</summary>
    function FindAll(const ALines: TArray<string>; const AValue: string; const AArea: TAtlasSearchArea):
      TArray<TAtlasSearchHit>;
    /// <summary>Ist AValue ein Wert? Invalid mit dem Grund des Servers, NoServer ohne Antwort. Leer ist gültig.
    /// </summary>
    function Check(const AValue: string; out AError: string): TAtlasValueCheck;
    /// <summary>„15790320 ($F0F0F0)“ für den Titel der Trefferliste; '' ohne Wert.</summary>
    function Display(const AValue: string): string;
    /// <summary>Gemerkte Antworten vergessen (Einstellung „auch Systemfarben“ geändert).</summary>
    procedure Clear;
  end;

  /// <summary>Platz einer Gruppe der Suchzeile beim Umbruch (#3552): Zeile (-1 = unsichtbar), linker Rand in der
  /// Zeile und ob sie mit einem Trennstrich beginnt (nicht am Zeilenanfang; der Strich gehört zur Breite der
  /// Gruppe).</summary>
  TAtlasSearchBarPlace = record
    Line: Integer;
    Left: Integer;
    Separator: Boolean;
  end;

  /// <summary>Logik der Atlas-Suche für die Teile des Fensters.</summary>
  IAtlasFindLogic = interface
    ['{8E638E57-B7D6-4CDC-8456-9F92E53404CD}']
    // Treffer im Text (TAtlasTextSearch, TAtlasSearchRegex)
    function FindAll(const ALines: TArray<string>; const ANeedle: string; const AOptions: TAtlasSearchOptions;
      const AArea: TAtlasSearchArea): TArray<TAtlasSearchHit>;
    function NextHit(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos; ABackward: Boolean;
      out AWrapped: Boolean): Integer;
    function RegexValid(const APattern: string; out AError: string): Boolean;
    // Dateimasken (TAtlasFileMasks)
    function ParseMasks(const AText: string; out AMasks: TAtlasFileMasks; out AError: TAtlasFileMaskError;
      out ADetail: string): Boolean;
    function MasksOrEmpty(const AText: string): TAtlasFileMasks;
    function BaseDirFrom(const AGroupFile, AProjectFile: string): string;
    // Suche über Dateien (TAtlasFileSearch)
    function IsSearchable(const AFileName: string): Boolean;
    function DiskLoader: TAtlasSearchLoader;
    function MaskedSources(const AFiles: TArray<string>; const ABuffers: TArray<TAtlasSearchSource>;
      const AFirst: string; const AMasks: TAtlasFileMasks; const ABase: string; out AMaskSkipped: Integer):
      TArray<TAtlasSearchSource>;
    function TakesFile(const AFileName: string; const AMasks: TAtlasFileMasks; const ABase: string): Boolean;
    function SearchText(const AFileName, AText: string; const AQuery: TAtlasSearchQuery): TAtlasFileHits;
    function RunFiles(const ASources: TArray<TAtlasSearchSource>; const AQuery: TAtlasSearchQuery;
      const ALoad: TAtlasSearchLoader; const ACancelled: TFunc<Boolean>;
      const AFound: TProc<TAtlasFileHits>): TAtlasFileSearchSummary;
    function IndexOfFile(const AResults: TArray<TAtlasFileHits>; const AFileName: string): Integer;
    function NextLocation(const AResults: TArray<TAtlasFileHits>; const AFileName: string;
      const AFrom: TAtlasSearchPos; ABackward: Boolean; out ALocation: TAtlasFileLocation): Boolean;
    // Ersetzen (TAtlasSearchReplace, TAtlasReplaceList)
    function ReplacePreview(const ALines: TArray<string>; const AHit: TAtlasSearchHit;
      const AQuery: TAtlasSearchQuery; const AReplace: string): TAtlasReplacePreview;
    /// <summary>Text, der den Treffer AHit ersetzt.</summary>
    function ReplacementText(const ALines: TArray<string>; const AHit: TAtlasSearchHit;
      const AQuery: TAtlasSearchQuery; const AReplace: string): string;
    /// <summary>Treffer AHits in AFileName als ein Schritt AAction ersetzen; '' oder der Fehler.</summary>
    function ReplaceInFile(const AFileName: string; const ALines: TArray<string>;
      const AHits: TArray<TAtlasSearchHit>; const AQuery: TAtlasSearchQuery; const AReplace, AAction: string): string;
    function NewReplaceList(const AQuery: TAtlasSearchQuery; const AReplace: string): IAtlasReplaceList;
    // Trefferliste (TAtlasSearchResults, TAtlasSearchRoutineGroups)
    function IndexAt(const AHits: TArray<TAtlasSearchHit>; const APos: TAtlasSearchPos): Integer;
    function TypingTarget(const AHits: TArray<TAtlasSearchHit>; const AOrigin: TAtlasSearchPos;
      AFromFirstHit: Boolean): Integer;
    function Entries(const ALines: TArray<string>; const AHits: TArray<TAtlasSearchHit>;
      ATabWidth: Integer): TArray<TAtlasSearchEntry>;
    function RoutineName(const ACaption: string): string;
    function FollowSelection(const ALast: TAtlasSearchQuery; const ASelected: string;
      out AChanged: Boolean): TAtlasSearchQuery;
    function StartQuery(const ALast: TAtlasSearchQuery; const AProposal: string;
      AMultiLineSelection, AInMethod: Boolean): TAtlasSearchQuery;
    function GroupRoutines(const AText: string; const AEntries: TArray<TAtlasSearchEntry>;
      ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>;
    function GroupRoutineLines(const ALines: TArray<string>; const AEntries: TArray<TAtlasSearchEntry>;
      ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>;
    function RoutineCount(const AGroups: TArray<TAtlasSearchRoutineGroup>): Integer;
    // Bereiche (TAtlasSearchScopes)
    function SpansFiles(AScope: TAtlasSearchScope): Boolean;
    function RoutinesAt(const AText: string; const APos: TAtlasSearchPos): TArray<TAtlasSearchRoutine>;
    function AreaFor(const AText: string; AScope: TAtlasSearchScope; const ACursor: TAtlasSearchPos;
      const ASelection: TAtlasSearchArea; ALevel: Integer; out AArea: TAtlasSearchArea): Boolean;
    // Suchleiste (TAtlasSearchBarPlan)
    function BarProposal(const ASelected: string; const ALines: TArray<string>; const ACursor: TAtlasSearchPos;
      const ALast: string): string;
    function BarLevels(const AText: string; const ACursor: TAtlasSearchPos): TArray<string>;
    function BarAsSelection(AHasSelection: Boolean; const ASelection: TAtlasSearchArea): Boolean;
    function BarOrigin(const ACursor: TAtlasSearchPos; AHasSelection: Boolean;
      const ASelection: TAtlasSearchArea): TAtlasSearchPos;
    function WithinFocusGrace(AEnteredAt, ANowMs: UInt64): Boolean;
    /// <summary>Umbruch der Suchzeile (#3552): Plätze der Gruppen mit den Breiten AWidths (0 = unsichtbar) bei der
    /// Breite AAvailable; ASeparator ist die Breite eines Trennstrichs samt Abstand.</summary>
    function BarPlaces(const AWidths: TArray<Integer>; AAvailable, ASeparator: Integer):
      TArray<TAtlasSearchBarPlace>;
    // Alle Treffer markieren (TAtlasSearchSelectAll, #2284)
    function SelectAllSpans(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos; AMax: Integer;
      out ASpans: TArray<TAtlasCaretSpan>): TAtlasSelectAllCheck;
  end;

implementation

{ TAtlasSearchOptions }

class function TAtlasSearchOptions.Create(ACaseSensitive, AWholeWord, AIdentifier: Boolean): TAtlasSearchOptions;
begin
  Result.CaseSensitive := ACaseSensitive;
  Result.WholeWord := AWholeWord;
  Result.Identifier := AIdentifier;
  Result.Regex := False;
  Result.PreserveCase := False;
  Result.Value := False;
end;

class function TAtlasSearchOptions.Create(ACaseSensitive, AWholeWord, AIdentifier,
  ARegex: Boolean): TAtlasSearchOptions;
begin
  Result := Create(ACaseSensitive, AWholeWord, AIdentifier);
  Result.Regex := ARegex;
end;

function TAtlasSearchOptions.KeepsCase: Boolean;
begin
  Result := PreserveCase and (not CaseSensitive or (Identifier and not Regex));
end;

{ TAtlasSearchPos }

class function TAtlasSearchPos.Create(ALine, ACharacter: Integer): TAtlasSearchPos;
begin
  Result.Line := ALine;
  Result.Character := ACharacter;
end;

class function TAtlasSearchPos.Compare(const A, B: TAtlasSearchPos): Integer;
begin
  if A.Line < B.Line then
  begin
    Result := -1;
  end
  else if A.Line > B.Line then
  begin
    Result := 1;
  end
  else if A.Character < B.Character then
  begin
    Result := -1;
  end
  else if A.Character > B.Character then
  begin
    Result := 1;
  end
  else
  begin
    Result := 0;
  end;
end;

{ TAtlasSearchArea }

class function TAtlasSearchArea.Create(AStartLine, AStartCharacter, AStopLine,
  AStopCharacter: Integer): TAtlasSearchArea;
begin
  Result.Start := TAtlasSearchPos.Create(AStartLine, AStartCharacter);
  Result.Stop := TAtlasSearchPos.Create(AStopLine, AStopCharacter);
end;

class function TAtlasSearchArea.Whole(const ALines: TArray<string>): TAtlasSearchArea;
begin
  if Length(ALines) = 0 then
  begin
    Result := Create(0, 0, 0, 0);
  end
  else
  begin
    Result := Create(0, 0, High(ALines), Length(ALines[High(ALines)]));
  end;
end;

function TAtlasSearchArea.IsEmpty: Boolean;
begin
  Result := TAtlasSearchPos.Compare(Start, Stop) >= 0;
end;

function TAtlasSearchArea.Covers(const AFrom, ATo: TAtlasSearchPos): Boolean;
begin
  Result := (TAtlasSearchPos.Compare(Start, AFrom) <= 0) and (TAtlasSearchPos.Compare(ATo, Stop) <= 0);
end;

function TAtlasSearchArea.Contains(const APos: TAtlasSearchPos): Boolean;
begin
  Result := (TAtlasSearchPos.Compare(Start, APos) <= 0) and (TAtlasSearchPos.Compare(APos, Stop) <= 0);
end;

{ TAtlasSearchHit }

class function TAtlasSearchHit.Create(ALine, ACharacter, ALength: Integer): TAtlasSearchHit;
begin
  Result.Line := ALine;
  Result.Character := ACharacter;
  Result.Length := ALength;
  Result.Note := '';
end;

function TAtlasSearchHit.StartPos: TAtlasSearchPos;
begin
  Result := TAtlasSearchPos.Create(Line, Character);
end;

function TAtlasSearchHit.StopPos: TAtlasSearchPos;
begin
  Result := TAtlasSearchPos.Create(Line, Character + Length);
end;

{ TAtlasSearchQuery }

function TAtlasSearchQuery.IsEmpty: Boolean;
begin
  Result := Text = '';
end;

function TAtlasSearchQuery.FilesKey: string;
begin
  Result := Text + #0 + BoolToStr(Options.CaseSensitive) + BoolToStr(Options.WholeWord) +
    BoolToStr(Options.Identifier) + BoolToStr(Options.Regex) + BoolToStr(Options.Value) + #0 +
    IntToStr(Ord(Scope)) + #0 + FileMasks;
end;

{ TAtlasFileMasks }

function TAtlasFileMasks.IsEmpty: Boolean;
begin
  Result := (Length(Includes) = 0) and (Length(Excludes) = 0);
end;

function TAtlasFileMasks.HasIncludes: Boolean;
begin
  Result := Length(Includes) > 0;
end;

{ TAtlasSearchSource }

class function TAtlasSearchSource.FromDisk(const AFileName: string): TAtlasSearchSource;
begin
  Result.FileName := AFileName;
  Result.Text := '';
  Result.HasText := False;
end;

class function TAtlasSearchSource.FromBuffer(const AFileName, AText: string): TAtlasSearchSource;
begin
  Result.FileName := AFileName;
  Result.Text := AText;
  Result.HasText := True;
end;

{ TAtlasSearchListLine }

class function TAtlasSearchListLine.Title(const AText: string): TAtlasSearchListLine;
begin
  Result := Default(TAtlasSearchListLine);
  Result.Kind := TAtlasSearchListLineKind.Title;
  Result.Text := AText;
  Result.Parent := -1;
end;

class function TAtlasSearchListLine.Hit(const AFileName, AText: string; ALine, AColumn,
  AParent: Integer): TAtlasSearchListLine;
begin
  Result := Default(TAtlasSearchListLine);
  Result.Kind := TAtlasSearchListLineKind.Hit;
  Result.FileName := AFileName;
  Result.Text := AText;
  Result.Line := ALine;
  Result.Column := AColumn;
  Result.Parent := AParent;
end;

{ TAtlasReplacePreview }

function TAtlasReplacePreview.Caption: string;
begin
  Result := Before + ' → ' + After;
end;

end.
