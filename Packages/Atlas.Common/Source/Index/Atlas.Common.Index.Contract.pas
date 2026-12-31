/// <summary>Contract des Framework-Features Index: Symbole, Units, ISymbolIndex und der Dateizugriff
/// IIndexFileSystem.</summary>
/// <remarks>
/// Contract des Framework-Features Index: Verzeichnis aller Deklarationen im
/// Projekt und in den referenzierten Bibliotheksquellen.
///
/// - Je Unit ein TUnitIndex mit Symbolen, uses-Listen, Zeitstempel und Hash.
/// - ISymbolIndex ist threadsicher; der Aufbau läuft im Hintergrund, Abfragen
///   (Namensauflösung, Symbolsuche, MCP) lesen jederzeit.
/// - Dateizugriffe laufen über IIndexFileSystem, damit Tests ohne Platte
///   auskommen.</remarks>
unit Atlas.Common.Index.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract;

type
  TIndexSymbolKind = (
    ClassType, ObjectType, RecordType, InterfaceType, HelperType, EnumType, TypeAlias,
    EnumMember, Constant, Variable, Field, Property_, Method, Constructor_, Routine);

  /// <summary>Regel, die bei Lücken im Index schweigt oder nur teilweise prüft (#2993).</summary>
  TIndexDependentRule = record
    Id: string;
    /// <summary>True: prüft nur teilweise (eingeschränkt); False: schweigt ganz.</summary>
    Partial: Boolean;
    /// <summary>Regel AId; APartial: prüft nur teilweise statt gar nicht.</summary>
    class function Make(const AId: string; APartial: Boolean): TIndexDependentRule; static;
  end;

  /// <summary>Sichtbarkeit eines Mitglieds (#263); Public auch für Symbole auf Unit-Ebene.</summary>
  TIndexVisibility = (Public, Published, Protected, StrictProtected, Private, StrictPrivate);

  TIndexSymbol = record
    Name: string;
    /// <summary>Umgebender Typ, z. B. TFoo bei TFoo.Bar; '' auf Unit-Ebene.</summary>
    Container: string;
    Kind: TIndexSymbolKind;
    /// <summary>Gesamte Deklaration.</summary>
    Range: TTextRange;
    /// <summary>Nur der Name.</summary>
    SelectionRange: TTextRange;
    /// <summary>Im interface-Abschnitt (von anderen Units sichtbar).</summary>
    InInterface: Boolean;
    /// <summary>Vorfahr und Interfaces bei Klassen und Interfaces, Zieltyp bei Helfern.</summary>
    Ancestors: TArray<string>;
    /// <summary>Deklarierter Typ bei Variablen, Feldern, Properties, Konstanten und Funktionen (Ergebnis); sonst
    /// ''.</summary>
    TypeName: string;
    /// <summary>Typargumente zu TypeName, z. B. 'TKunde' bei TList&lt;TKunde&gt; (#263); sonst ''.</summary>
    TypeArgs: string;
    /// <summary>Typargumente je Vorfahr in der Reihenfolge von Ancestors, '' bei Vorfahren ohne
    /// (class(TInterfacedObject, IComparer&lt;TKunde&gt;) → ['', 'TKunde']); nil, wenn keiner welche hat.</summary>
    AncestorArgs: TArray<string>;
    /// <summary>Typparameter generischer Typen und Methoden, kommagetrennt (TDictionary&lt;TKey,TValue&gt;).</summary>
    TypeParams: string;
    Visibility: TIndexVisibility;
    /// <summary>Routinen und indizierte Properties: Parameterzahl ohne bzw. mit Standardwerten.</summary>
    MinArgs: Integer;
    MaxArgs: Integer;
    /// <summary>Typen der Parameter in Reihenfolge ('' bei untypisierten).</summary>
    ParamTypes: TArray<string>;
    /// <summary>Default-Property (Liste[i]).</summary>
    IsDefault: Boolean;
    /// <summary>Deklaration einer Methode mit virtual, dynamic, abstract oder override (#125).</summary>
    IsVirtual: Boolean;
    /// <summary>Datei der Deklaration, wenn sie aus einer $I-Datei kommt (#500); '' = Datei der Unit.</summary>
    FileName: string;
    /// <summary>Bedingung, unter der die Deklaration steht ("WIN64", "not MSWINDOWS"), "platform" bei der
    /// gleichnamigen Direktive; '' = immer (#476).</summary>
    Condition: string;
    /// <summary>Steht in einem Zweig, der unter der aktiven Konfiguration nicht gilt (#476).</summary>
    Unavailable: Boolean;
    /// <summary>Feld im varianten Teil eines Records (#846): Marken seines Zweigs ("0", "mkA, mkB"),
    /// verschachtelt mit " › " verbunden ("1 › 0"); '' = kein varianter Zweig.</summary>
    VariantBranch: string;
    /// <summary>Aufzählungstyp und seine Werte unter {$SCOPEDENUMS ON} (#849): Werte gelten nur mit
    /// Typpräfix (TState.Error), nicht unqualifiziert.</summary>
    ScopedEnum: Boolean;
    /// <summary>Kopf der Deklaration als eine Zeile, z. B. "function Foo(A: Integer): string; overload;"
    /// oder "TFoo = class(TBase)" (#492); höchstens TIndexSymbol.cMaxSignature Zeichen.</summary>
    Signature: string;
    /// <summary>Direktiven in Kleinschreibung und Reihenfolge der Deklaration: virtual, override,
    /// overload, static, inline, deprecated, platform … (#492).</summary>
    Directives: TArray<string>;
    /// <summary>Grund hinter deprecated 'Grund' (#38); '' ohne Grund oder ohne deprecated.</summary>
    DeprecatedText: string;
    /// <summary>Nur bei inline-Routinen (#1017): was der Rumpf aus anderen Units braucht, aufgelöst im Bereich
    /// der deklarierenden Unit. "Name" = Bezeichner, der nicht in dieser Unit deklariert ist; ":Typ" = Typ eines
    /// Felds oder einer Variablen, dessen Mitglieder der Rumpf benutzt, mit dem Mitglied hinter cInlineMemberMark
    /// (":TList&lt;TKunde&gt;#Count" bei FListe.Count, "#[]" bei FListe[I]), bzw. ein Typverweis;
    /// "!Name" = Zugriff auf ein strict private-Mitglied der eigenen Klasse. Eine einbettbare inline-Routine ohne
    /// solche Verweise trägt genau den Eintrag InlineWithoutRefs (#1381: sonst sah die Regel inline-not-expanded
    /// sie nicht, H2445, H2456 und H2457 hängen nicht am Rumpf). nil = keine inline-Routine oder nicht einbettbar
    /// (asm, with, verschachtelte Routinen, virtual).</summary>
    InlineRefs: TArray<string>;
    /// <summary>Nur bei Klassen und Records: Methodenzuordnungen im Rumpf als "IFoo.Bar=Baz" in Reihenfolge der
    /// Deklaration. Sie sind keine eigenen Mitglieder (#849), zählen aber als Implementierung der
    /// Interface-Methode (interface-not-implemented, hresult-integer-mix).</summary>
    Resolutions: TArray<string>;
    /// <summary>Nur bei Routinen mit Rumpf: was sie mit einem übergebenen Objekt macht, je Parameter (gibt frei,
    /// übernimmt, leiht, reicht weiter an …), kodiert wie TParamOwnership.Encode
    /// (Atlas.Common.Pascal.ParamOwnership); '' ohne Aussage. Deklaration und Implementierung tragen denselben
    /// Wert.</summary>
    ParamOwnership: string;
    /// <summary>XMLDoc-Kurztext: Klartext von &lt;summary&gt; aus den ///-Zeilen darüber, eine Zeile,
    /// höchstens TIndexSymbol.cMaxSummary Zeichen; '' ohne Doku (#492).</summary>
    Summary: string;
    /// <summary>Begründungen (#1123) über der Deklaration und bei Routinen im Rumpf, je Eintrag
    /// TRationale.Encode (Marke, Zeile, Text); alle möglichen Marken, gefiltert wird bei der Anzeige.</summary>
    Rationale: TArray<string>;
    /// <summary>Container.Name bzw. Name.</summary>
    function QualifiedName: string;
    /// <summary>"AContainer.AName"; ohne Container nur AName. Für Verträge, die Atlas.Text nicht einbinden
    /// (TQueryRow).</summary>
    class function QualifiedOf(const AContainer, AName: string): string; static;
    /// <summary>Trägt die Direktive ADirective (ohne Groß-/Kleinschreibung)?</summary>
    function HasDirective(const ADirective: string): Boolean;
  public const
    cMaxSignature = 300;
    cMaxSummary = 200;
    /// <summary>Einziger Eintrag in InlineRefs einer einbettbaren inline-Routine ohne Verweise (#1381).</summary>
    cInlineWithoutRefs = '';
    /// <summary>Trennt in InlineRefs den Typ vom benutzten Mitglied (":TList&lt;TKunde&gt;#Count").</summary>
    cInlineMemberMark = '#';
  end;

  /// <summary>Art einer Verwendung (#2994): lesen, schreiben (linke Seite einer Zuweisung, Laufvariable,
  /// Inc/Dec/Include/Exclude), aufrufen, Adresse (@X, Übergabe an var/out), Typverweis (Deklaration,
  /// Umwandlung, is/as); Unknown, wenn der Baum es nicht sicher sagt (asm, Übergabe an eine unbekannte
  /// Signatur).</summary>
  TIndexAccess = (Unknown, Read, Write, Call, Address, TypeRef);

  /// <summary>Verwendungen eines Bezeichners in einer Unit (#492, für #470): alle Stellen außer der
  /// Deklaration selbst, nach Position sortiert.</summary>
  TIndexUsage = record
    Name: string;
    Positions: TArray<TTextPosition>;
    /// <summary>Art je Stelle in der Reihenfolge von Positions (#2994); kürzer oder leer heißt Unknown.</summary>
    Accesses: TArray<TIndexAccess>;
    /// <summary>Art der Stelle Positions[AIndex]; Unknown ohne Eintrag.</summary>
    function AccessAt(AIndex: Integer): TIndexAccess;
  end;

  /// <summary>Art einer Deklaration für die Präfix-Konvention des Projekts (#452).</summary>
  TNamingKind = (Field, Parameter, Local);

  /// <summary>Deklarationen einer Art und wie viele davon das übliche Präfix tragen (F, A bzw. L vor einem
  /// Großbuchstaben).</summary>
  TNamingCount = record
    Total: Integer;
    Prefixed: Integer;
  end;

  TNamingCounts = array[TNamingKind] of TNamingCount;

  /// <summary>Folgemuster einer Unit (#1890): Wie oft eine Anweisung mit dem Schlüssel Trigger vorkam und wie oft
  /// darauf die Anweisung nach der Vorlage Follow folgte. Je Trigger gibt es einen Eintrag mit Follow = '' für alle
  /// Stellen ohne erkannte Folge; der Anteil eines Musters ist sein Count durch die Summe aller Count seines
  /// Triggers. Nur Projekt-Units.</summary>
  TIndexFollowPattern = record
    /// <summary>Schlüssel der auslösenden Anweisung wie geschrieben, z. B. "$S := $T.Create", "$S := TFoo.Create",
    /// "$S.BeginUpdate" oder "EnterCriticalSection($A)"; verglichen ohne Groß-/Kleinschreibung.</summary>
    Trigger: string;
    /// <summary>Vorlage der folgenden Anweisung (TIndexFollowPatterns): Zeilen getrennt durch #10, Einrückung als
    /// führende ">", "$|" für den Rumpf, $S und $A für Subjekt und Argument; '' = keine erkannte Folge.</summary>
    Follow: string;
    Count: Integer;
    /// <summary>Zeilen (0-basiert) der ersten Auslöser als Beleg, höchstens drei; nur mit Follow.</summary>
    Lines: TArray<Integer>;
  end;

const
  /// <summary>Übliche Präfixe je Art (#452): F für Felder, A für Parameter, L für lokale Variablen.</summary>
  cNamingPrefixes: array[TNamingKind] of string = ('F', 'A', 'L');

type

  /// <summary>Nachschlagetabelle Name → Positionen in TUnitIndex.Symbols: Ohne sie sucht die
  /// Namensauflösung jeden Bezeichner linear in allen Units der uses-Liste, bei großen Units
  /// (Winapi.Windows, Vcl.Controls) mehrere Sekunden je Datei. Gilt nur für das Symbol-Array, aus dem
  /// sie entstand; wird beim ersten Zugriff aufgebaut und ist threadsicher.</summary>
  IUnitNameTable = interface
    ['{6C1F4E27-93A8-4B5D-8E02-D7A4C9B36F51}']
    /// <summary>Positionen der Symbole mit diesem Namen (ohne Groß-/Kleinschreibung) aufsteigend;
    /// False, wenn ASymbols nicht das Array der Tabelle ist.</summary>
    function Positions(const ASymbols: TArray<TIndexSymbol>; const AName: string;
      out APositions: TArray<Integer>): Boolean;
  end;

  TUnitIndex = record
    UnitName: string;
    FileName: string;
    /// <summary>Zeitstempel der Datei beim Einlesen (Ticks, vom Dateisystem vorgegeben).</summary>
    Stamp: Int64;
    /// <summary>Hash des Inhalts.</summary>
    Hash: string;
    InterfaceUses: TArray<string>;
    ImplementationUses: TArray<string>;
    /// <summary>Units, die nur in einem inaktiven {$IFDEF}-Zweig einer uses-Liste stehen (#2993); der Index folgt
    /// ihnen nicht, get_index_coverage zeigt sie als Lücke mit dem Grund „inaktiver Zweig“.</summary>
    InactiveUses: TArray<string>;
    /// <summary>Zeile (ab 1) des ersten Parserfehlers der Unit; 0 ohne Fehler (#2993).</summary>
    ParseErrorLine: Integer;
    /// <summary>Hinweise im Unit-Kopf (unit X deprecated 'Grund' platform;) in Kleinschreibung: deprecated,
    /// experimental, platform, library (#1018).</summary>
    Directives: TArray<string>;
    /// <summary>Grund hinter deprecated im Unit-Kopf; '' ohne.</summary>
    DeprecatedText: string;
    /// <summary>Begründungen der Unit (#1123): Kopf und interface vor dem ersten type-Abschnitt, ohne die einer
    /// Deklaration; Format wie TIndexSymbol.Rationale.</summary>
    Rationale: TArray<string>;
    Symbols: TArray<TIndexSymbol>;
    /// <summary>Über eine uses-Liste nachgeladen (RTL, VCL, Bibliotheken), nicht aus dem Projekt.</summary>
    Library_: Boolean;
    /// <summary>Nur interface-Symbole behalten, um das Speicherbudget einzuhalten (#185).</summary>
    Compact: Boolean;
    /// <summary>Defines, mit denen die Unit gelesen wurde; steht auch im Cache (#3983): Ein Eintrag mit anderem
    /// Schlüssel taugt nicht (TIndexCacheMiss.Defines). Ein weiteres Projekt
    /// der Gruppe übernimmt eine Unit mit gleichem Stand und gleichem oder ordinal kleinerem Schlüssel nicht noch
    /// einmal; ein kleinerer Schlüssel ersetzt sie (#3983, TIndexBuilder.Supersedes), ebenso jeder, sobald kein
    /// Projekt mit der Unit den ihren mehr benutzt. Eine Fassung als
    /// Projekt-Unit geht jeder Bibliotheksfassung vor, unabhängig vom Schlüssel. '' = unbekannt, dann wird sie
    /// neu übernommen.</summary>
    DefinesKey: string;
    /// <summary>Ungespeicherter Text aus dem Editor (TIndexBuilder.ApplyText) mit dem Zeitstempel der Datei: steht nie
    /// im Cache, und das nächste Einlesen der Datei ersetzt ihn.</summary>
    Unsaved: Boolean;
    /// <summary>Eingebundene Include-Dateien (#264); ändert sich eine davon, wird die Unit neu eingelesen.</summary>
    Includes: TArray<string>;
    /// <summary>Zeitstempel der Include-Dateien beim Einlesen, parallel zu Includes (#617).</summary>
    IncludeStamps: TArray<Int64>;
    /// <summary>Hat einen initialization- oder finalization-Abschnitt (#284); solche Units
    /// entfernt "ungenutzte uses entfernen" nie, weil sie etwas registrieren können.</summary>
    HasInitialization: Boolean;
    /// <summary>Felder, Parameter und lokale Variablen der Unit mit Präfix gezählt (#452); daraus ermittelt
    /// die Vervollständigung die Konvention des Projekts.</summary>
    Naming: TNamingCounts;
    /// <summary>Deklarationen aus Zweigen, die unter der aktiven Konfiguration nicht gelten (#476):
    /// getrennt von Symbols, damit Namensauflösung, Referenzen und Prüfregeln sie nicht sehen;
    /// nur die Vervollständigung zeigt sie abgeschwächt.</summary>
    Unavailable: TArray<TIndexSymbol>;
    /// <summary>Lokale Routinen (im Rumpf einer Routine, auch verschachtelt) nur der Projekt-Units, Container ist
    /// die umgebende Routine („TFoo.Bar“): getrennt von Symbols, damit Namensauflösung, Referenzen und
    /// Prüfregeln sie nicht sehen; nur die Projekt-Symbolsuche (workspace/symbol) findet sie.</summary>
    LocalRoutines: TArray<TIndexSymbol>;
    /// <summary>Verwendungen der Bezeichner (#492), nach Name sortiert; nur Projekt-Units und nur mit
    /// index.usages.</summary>
    Usages: TArray<TIndexUsage>;
    /// <summary>Verwendungen wurden erfasst (auch wenn es keine gibt); ohne sie liest der Builder die
    /// Unit neu, sobald index.usages eingeschaltet ist.</summary>
    UsagesIndexed: Boolean;
    /// <summary>Verwendungen liegen nur im Cache auf der Platte, weil das Speicherbudget überschritten
    /// war (#492); TIndexService.UsagesOf lädt sie bei Bedarf.</summary>
    UsagesOffloaded: Boolean;
    /// <summary>Folgemuster der Unit (#1890); nur Projekt-Units, Bibliotheken bleiben leer.</summary>
    Patterns: TArray<TIndexFollowPattern>;
    /// <summary>Nachschlagetabelle der Namen; nil, solange PrepareNames nicht lief.</summary>
    NameTable: IUnitNameTable;
    /// <summary>Datei, in der ASymbol steht: seine Include-Datei (#500), sonst FileName.</summary>
    function SymbolFile(const ASymbol: TIndexSymbol): string;
    /// <summary>Legt die Nachschlagetabelle für die aktuellen Symbols an (aufgebaut wird sie beim ersten
    /// SymbolsNamed); nach jeder Änderung an Symbols erneut aufrufen.</summary>
    procedure PrepareNames;
    /// <summary>Positionen der Symbole mit dem Namen AName in Symbols, aufsteigend; ohne passende
    /// Tabelle linear gesucht.</summary>
    function SymbolsNamed(const AName: string): TArray<Integer>;
  end;

  TSymbolLocation = record
    UnitName: string;
    FileName: string;
    Symbol: TIndexSymbol;
  end;

  /// <summary>Geschätzter Speicher des Index nach Bereichen in Byte (#1356); die drei ergeben MemoryBytes.</summary>
  TIndexMemoryParts = record
    /// <summary>Symbole und uses der Projekt-Units (ohne Verwendungen).</summary>
    ProjectBytes: Int64;
    /// <summary>Symbole und uses der Bibliotheks-Units (ohne Verwendungen).</summary>
    LibraryBytes: Int64;
    /// <summary>Verwendungen aller Units, soweit nicht ausgelagert.</summary>
    UsageBytes: Int64;
  end;

  /// <summary>Prüffunktion für ISymbolIndex.HasSymbol.</summary>
  TSymbolMatch = reference to function(const ASymbol: TIndexSymbol): Boolean;

  /// <summary>Prüffunktion für ISymbolIndex.AddUnitUnless: Bleibt der Stand AExisting gegen die neue Fassung?</summary>
  TUnitKeep = reference to function(const AExisting: TUnitIndex): Boolean;

  ISymbolIndex = interface
    ['{8E3A51C4-7B29-4D6E-A0F8-2C9D41E7B635}']
    /// <summary>Fügt die Unit hinzu oder ersetzt den Stand derselben Datei.</summary>
    procedure AddUnit(const AUnit: TUnitIndex);
    /// <summary>Wie AddUnit, außer AKeep liefert für den Stand derselben Datei im Index True; dann bleibt er
    /// und das Ergebnis ist False. Prüfen und Ersetzen sind eins (#3983): Parallele Aufbauten mehrerer Projekte
    /// einer Gruppe hängen so nicht davon ab, wer zuletzt einträgt. AKeep läuft unter der Sperre des Index und
    /// darf ihn nicht ändern.</summary>
    function AddUnitUnless(const AUnit: TUnitIndex; const AKeep: TUnitKeep): Boolean;
    /// <summary>Entfernt die Unit der Datei AFileName samt ihren Symbolen und Verwendungen; unbekannte Dateien werden
    /// übergangen.</summary>
    procedure RemoveFile(const AFileName: string);
    /// <summary>Unit mit dem Namen AUnitName; ein Unit-Alias (WinTypes) führt auf seine Unit, wenn keine Unit
    /// so heißt.</summary>
    function FindUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
    /// <summary>Ergänzt Unit-Aliase (Name → Unit, DCC_UnitAlias eines Projekts) vor den bisherigen; die Vorgaben
    /// von Delphi kennt der Index von Anfang an.</summary>
    procedure AddUnitAliases(const AAliases: TArray<TPair<string, string>>);
    /// <summary>Unit der Datei AFileName (ohne Groß-/Kleinschreibung); False ohne.</summary>
    function FindFile(const AFileName: string; out AUnit: TUnitIndex): Boolean;
    /// <summary>Alle Symbole mit diesem Namen (ohne Groß-/Kleinschreibung).</summary>
    function FindSymbols(const AName: string): TArray<TSymbolLocation>;
    /// <summary>Gibt es ein Symbol mit diesem Namen, für das AMatch True liefert? Endet beim ersten Treffer und
    /// legt keine Fundstellen an (#1342). AMatch läuft unter der Sperre des Index und darf ihn nicht ändern.</summary>
    function HasSymbol(const AName: string; const AMatch: TSymbolMatch): Boolean;
    /// <summary>Direkte Nachfahren eines Typs (Klassen, Interfaces, Helfer).</summary>
    function Descendants(const ATypeName: string): TArray<TSymbolLocation>;
    /// <summary>Alle Units. Das Ergebnis ist ein geteilter Schnappschuss: nur lesen, nicht
    /// verändern.</summary>
    function Units: TArray<TUnitIndex>;
    /// <summary>Nur die Units mit Deklarationen aus nicht geltenden Zweigen (#476); meist wenige, für die
    /// Vervollständigung.</summary>
    function UnavailableUnits: TArray<TUnitIndex>;
    /// <summary>Zahl der Units im Index.</summary>
    function UnitCount: Integer;
    /// <summary>Zahl der Symbole aller Units.</summary>
    function SymbolCount: Integer;
    /// <summary>Geschätzter Speicherbedarf der Einträge in Byte.</summary>
    function MemoryBytes: Int64;
    /// <summary>MemoryBytes nach Bereichen: Projekt, Bibliothek, Verwendungen (#1356).</summary>
    function MemoryParts: TIndexMemoryParts;
    /// <summary>Zahl der kompakt gehaltenen Units.</summary>
    function CompactCount: Integer;
    /// <summary>Zahl der Units, deren Verwendungen wegen des Budgets ausgelagert sind (#492).</summary>
    function OffloadedCount: Integer;
    /// <summary>Obergrenze in Byte; 0 = unbegrenzt. Wird sie überschritten, hält der Index
    /// zuerst Bibliotheks-, dann Projekt-Units kompakt.</summary>
    procedure SetBudget(ABytes: Int64);
    /// <summary>Obergrenze aus SetBudget in Byte; 0 = unbegrenzt.</summary>
    function Budget: Int64;
    /// <summary>Zählt jede Änderung am Index hoch; abgeleitete Strukturen (Namensindex, #617)
    /// erkennen daran, dass sie neu aufgebaut werden müssen.</summary>
    function Generation: Int64;
    /// <summary>Stellen mit dem Namen AName in den Verwendungen aller Projekt-Units (#2109); Bibliotheken zählen
    /// nicht. Bleibt, wenn Verwendungen wegen des Budgets ausgelagert werden.</summary>
    function UsageCount(const AName: string): Integer;
    /// <summary>Wortindex: Dateien der Projekt-Units, deren Verwendungen AName enthalten (wie bei UsageCount auch
    /// ausgelagerte). Ohne Include-Dateien; für Dateien, bei denen UsagesCounted False ist, sagt er nichts.
    /// </summary>
    function UsageFiles(const AName: string): TArray<string>;
    /// <summary>Gehen die Verwendungen der Datei AFileName in UsageCount und UsageFiles ein?</summary>
    function UsagesCounted(const AFileName: string): Boolean;
  end;

  /// <summary>Antworten, die nur vom Index und einem Namen abhängen, über alle Units eines Arbeitsbereichs
  /// gemerkt (TIndexNameFacts in Atlas.Common.Index.NameFacts).</summary>
  IIndexNameFacts = interface
    ['{4C2E8B91-7A3D-4F15-9E62-0B8D3C5A1F47}']
    /// <summary>Gemerkte Antwort zu AKey für diese Fassung von AIndex; beim ersten Mal aus ACompute. AKey nennt
    /// Frage und Namen ("propertyAccess:COUNT").</summary>
    function Lookup(const AIndex: ISymbolIndex; const AKey: string; const ACompute: TFunc<Integer>): Integer;
  end;

  IIndexFileSystem = interface
    ['{2F6C8B93-1E4D-4A75-9C02-B7E5D3A86F14}']
    /// <summary>Zeitstempel der Datei; False, wenn sie fehlt.</summary>
    function FileStamp(const AFileName: string; out AStamp: Int64): Boolean;
    /// <summary>Text der Datei mit erkannter Kodierung; False und '', wenn sie fehlt oder nicht lesbar ist.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Schreibt AText als UTF-8 mit BOM, ohne dass ein Leser einen halben Stand sieht; False bei einem
    /// Fehler.</summary>
    function WriteText(const AFileName, AText: string): Boolean;
    /// <summary>Binärer Inhalt (Index-Cache, #617); False, wenn die Datei fehlt.</summary>
    function ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
    /// <summary>Schreibt den binären Inhalt so, dass ein Leser nie einen halben Stand sieht. False mit AError
    /// (Grund ohne Pfad, für das anonyme Log), wenn es nicht ging.</summary>
    function WriteBytes(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
    /// <summary>Ein Schreiber je Datei über alle Prozesse: sperrt AFileName, ohne zu warten; nil,
    /// wenn ein anderer sie hält. Freigeben des Ergebnisses hebt die Sperre auf.</summary>
    function TryLockWrite(const AFileName: string): IInterface;
  end;

  TIndexProgressKind = (Started, Report, Finished);

  TFileChangeKind = (Created, Changed, Deleted);

  /// <summary>Änderung einer Datei außerhalb des Editors.</summary>
  TFileChange = record
    FileName: string;
    Kind: TFileChangeKind;
    /// <summary>Änderung AKind an der Datei AFileName.</summary>
    constructor Create(const AFileName: string; AKind: TFileChangeKind);
  end;

  /// <summary>Fortschritt des Aufbaus; APercent 0..100.</summary>
  TIndexProgressEvent = reference to procedure(AKind: TIndexProgressKind; const AMessage: string;
    APercent: Integer);

  /// <summary>Unit-Name → Datei; '' wenn unbekannt.</summary>
  TUnitFileResolver = reference to function(const AUnitName: string): string;

  /// <summary>Abbruch des Aufbaus abfragen.</summary>
  TIndexCancelled = reference to function: Boolean;

  /// <summary>Lädt AUnitName bei Bedarf in den Index nach (Namensauflösung, #178); True, wenn sie danach
  /// vorliegt. Steht hier statt in Atlas.Common.Semantics.NameResolver, damit Contracts sie ohne fremdes
  /// Root nutzen können.</summary>
  TEnsureUnitFunc = reference to function(const AUnitName: string): Boolean;

  /// <summary>Datei der Unit, die AFromFile mit dem Namen AUnitName meint, wenn mehrere Dateien im Index so heißen;
  /// '', wenn der Index entscheidet.</summary>
  TUnitChoiceFunc = reference to function(const AUnitName, AFromFile: string): string;

  /// <summary>Deklaration auf oberster Ebene im interface-Teil einer Bibliotheks-Unit für den leichten Namensindex
  /// der Bibliothek (#4020): nur Name, Art, Zeile und bei Routinen der Kopf als Text.</summary>
  TLibraryName = record
    Name: string;
    /// <summary>ClassType, RecordType, InterfaceType, HelperType, EnumType, TypeAlias, EnumMember, Constant,
    /// Variable oder Routine.</summary>
    Kind: TIndexSymbolKind;
    /// <summary>Zeile des Namens ab 0.</summary>
    Line: Integer;
    /// <summary>Kopf einer Routine ohne Zeilenumbrüche (function Add(A, B: Integer): Integer;); sonst ''.</summary>
    Signature: string;
  end;

  /// <summary>Class oder Record Helper im interface-Teil einer Bibliotheks-Unit (#4020) mit öffentlichen Mitgliedern.
  /// </summary>
  TLibraryHelper = record
    Name: string;
    /// <summary>Zieltyp wie geschrieben, ohne Typargumente (System.Classes.TStrings).</summary>
    Target: string;
    /// <summary>Methoden, Konstruktoren, Eigenschaften und Konstanten; gleichnamige einmal.</summary>
    Members: TArray<TLibraryName>;
  end;

  /// <summary>Eine Unit des Namensindex der Bibliothek (#4020) mit Stand der Datei beim Lesen.</summary>
  TLibraryNameUnit = record
    UnitName: string;
    FileName: string;
    /// <summary>Änderungszeit und Größe der Datei beim Lesen; der Cache gilt nur, solange beide gleich sind.
    /// </summary>
    Stamp: TDateTime;
    Size: Int64;
    Names: TArray<TLibraryName>;
    /// <summary>Helfer; ihre Namen stehen auch in Names.</summary>
    Helpers: TArray<TLibraryHelper>;
  end;

  /// <summary>Verweis auf einen Namen in TLibraryNames.Units.</summary>
  TLibraryNameEntry = record
    /// <summary>Position in TLibraryNames.Units.</summary>
    UnitPos: Integer;
    /// <summary>Position in Units[UnitPos].Names.</summary>
    NamePos: Integer;
    /// <summary>Zeichenmaske des Namens wie beim Namensindex des Index (#617).</summary>
    Mask: UInt64;
  end;

  /// <summary>Verweis auf einen Helfer in TLibraryNames.Units.</summary>
  TLibraryHelperEntry = record
    /// <summary>Position in TLibraryNames.Units.</summary>
    UnitPos: Integer;
    /// <summary>Position in Units[UnitPos].Helpers.</summary>
    HelperPos: Integer;
  end;

  /// <summary>Unveränderlicher Schnappschuss des Namensindex der Bibliothek (#4020): Units und flache Liste aller
  /// Namen; leer, solange er nicht aufgebaut ist.</summary>
  TLibraryNames = record
    Units: TArray<TLibraryNameUnit>;
    /// <summary>Nach Herkunft: zuerst die Namen aus RTL, VCL und FMX, dann die fremder Komponenten.</summary>
    Entries: TArray<TLibraryNameEntry>;
    /// <summary>Suche nach einem Namen (TLibraryNameIndex.UnitsDeclaring): je Hashwert der erste Eintrag in Entries,
    /// -1 ohne; die Länge ist eine Zweierpotenz.</summary>
    Heads: TArray<Integer>;
    /// <summary>Je Eintrag der nächste mit gleichem Hashwert; -1 am Ende.</summary>
    Next: TArray<Integer>;
    /// <summary>Alle Helfer, nach Herkunft wie Entries.</summary>
    Helpers: TArray<TLibraryHelperEntry>;
  end;

  /// <summary>Namensindex der Bibliothek für eine Anfrage (#4020); erst bei Bedarf abgefragt.</summary>
  TLibraryNamesFunc = reference to function: TLibraryNames;

  /// <summary>Stand des Namensindex der Bibliothek (#4020). Unknown: keine Angabe; Off: index.libraryNames ist aus;
  /// Covered: index.libraryPaths indiziert die Bibliothek ganz; Pending: noch nicht aufgebaut; Ready: aufgebaut.
  /// </summary>
  TLibraryNameState = (Unknown, Off, Covered, Pending, Ready);

  /// <summary>Namensindex der Bibliothek (#4020) als eigene Stufe neben dem Symbolindex: Er kennt nur Namen für
  /// Vorschläge und schließt deshalb keine Lücke.</summary>
  TLibraryNameStage = record
    State: TLibraryNameState;
    /// <summary>Units und Namen; nur bei Ready.</summary>
    Units: Integer;
    Names: Integer;
    /// <summary>Stand AState mit AUnits Units und ANames Namen.</summary>
    class function Make(AState: TLibraryNameState; AUnits, ANames: Integer): TLibraryNameStage; static;
  end;

  /// <summary>Stufen des Aufbaus (#648): Projektdateien samt über uses erreichbarer Units, dann alle Units
  /// der Projekt-Suchpfade, zuletzt alle Units der Bibliotheks- und Suchpfade der Installation.</summary>
  TIndexStage = (Project, SearchPaths, Library_);

  /// <summary>Reihenfolge mehrerer Aufbauten (Projekte einer Gruppe): Enter wartet, bis die Stufe dran ist,
  /// und liefert False bei Abbruch; Leave gibt sie wieder frei.</summary>
  IIndexTurn = interface
    ['{4A7E2C91-5B38-4F06-9D1A-E3C6B8F0A217}']
    /// <summary>Wartet, bis die Stufe AStage dran ist; False, wenn ACancelled vorher True liefert.</summary>
    function Enter(AStage: TIndexStage; const ACancelled: TIndexCancelled): Boolean;
    /// <summary>Gibt die betretene Stufe wieder frei.</summary>
    procedure Leave;
  end;

/// <summary>Schlüsselwort der Sichtbarkeit: "public", "published", "strict protected" …</summary>
function VisibilityKeyword(AVisibility: TIndexVisibility): string;

implementation

{ TIndexDependentRule }

class function TIndexDependentRule.Make(const AId: string; APartial: Boolean): TIndexDependentRule;
begin
  Result.Id := AId;
  Result.Partial := APartial;
end;

{ TLibraryNameStage }

class function TLibraryNameStage.Make(AState: TLibraryNameState; AUnits, ANames: Integer): TLibraryNameStage;
begin
  Result.State := AState;
  Result.Units := AUnits;
  Result.Names := ANames;
end;


function VisibilityKeyword(AVisibility: TIndexVisibility): string;
begin
  case AVisibility of
    TIndexVisibility.Published:
      Result := 'published';
    TIndexVisibility.Protected:
      Result := 'protected';
    TIndexVisibility.StrictProtected:
      Result := 'strict protected';
    TIndexVisibility.Private:
      Result := 'private';
    TIndexVisibility.StrictPrivate:
      Result := 'strict private';
  else
    Result := 'public';
  end;
end;

type
  TUnitNameTable = class(TInterfacedObject, IUnitNameTable)
  private
    FSymbols: TArray<TIndexSymbol>;
    // Name (groß) → erste Stelle; FNext verkettet die weiteren Stellen gleichen Namens
    // aufsteigend (-1 = Ende). Spart je Name ein eigenes Array.
    FFirst: TDictionary<string, Integer>;
    FNext: TArray<Integer>;
    procedure Build;
  public
    constructor Create(const ASymbols: TArray<TIndexSymbol>);
    destructor Destroy; override;
    function Positions(const ASymbols: TArray<TIndexSymbol>; const AName: string;
      out APositions: TArray<Integer>): Boolean;
  end;

{ TUnitNameTable }

constructor TUnitNameTable.Create(const ASymbols: TArray<TIndexSymbol>);
begin
  inherited Create;
  FSymbols := ASymbols;
end;

destructor TUnitNameTable.Destroy;
begin
  FFirst.Free;
  inherited;
end;

procedure TUnitNameTable.Build;
var
  mFirst: TDictionary<string, Integer>;
  mPosition, mHead: Integer;
  mKey: string;
begin
  mFirst := TDictionary<string, Integer>.Create;
  SetLength(FNext, Length(FSymbols));
  // Von hinten verketten, damit die Kette aufsteigend läuft; Zugriff über den Index, damit
  // die Symbol-Records nicht kopiert werden.
  for mPosition := High(FSymbols) downto 0 do
  begin
    mKey := UpperCase(FSymbols[mPosition].Name);
    if not mFirst.TryGetValue(mKey, mHead) then
    begin
      mHead := -1;
    end;
    FNext[mPosition] := mHead;
    mFirst.AddOrSetValue(mKey, mPosition);
  end;
  mFirst.TrimExcess;
  FFirst := mFirst;
end;

function TUnitNameTable.Positions(const ASymbols: TArray<TIndexSymbol>; const AName: string;
  out APositions: TArray<Integer>): Boolean;
var
  mPosition, mCurrent, mCount: Integer;
begin
  APositions := nil;
  if Pointer(ASymbols) <> Pointer(FSymbols) then
  begin
    Exit(False);
  end;
  if FFirst = nil then
  begin
    TMonitor.Enter(Self);
    try
      if FFirst = nil then
      begin
        Build;
      end;
    finally
      TMonitor.Exit(Self);
    end;
  end;
  Result := True;
  if not FFirst.TryGetValue(UpperCase(AName), mPosition) then
  begin
    Exit;
  end;
  mCount := 0;
  mCurrent := mPosition;
  while mCurrent >= 0 do
  begin
    Inc(mCount);
    mCurrent := FNext[mCurrent];
  end;
  SetLength(APositions, mCount);
  mCount := 0;
  mCurrent := mPosition;
  while mCurrent >= 0 do
  begin
    APositions[mCount] := mCurrent;
    Inc(mCount);
    mCurrent := FNext[mCurrent];
  end;
end;

{ TIndexUsage }

function TIndexUsage.AccessAt(AIndex: Integer): TIndexAccess;
begin
  if (AIndex >= 0) and (AIndex < Length(Accesses)) then
  begin
    Result := Accesses[AIndex];
  end
  else
  begin
    Result := TIndexAccess.Unknown;
  end;
end;

{ TIndexSymbol }

function TIndexSymbol.QualifiedName: string;
begin
  Result := QualifiedOf(Container, Name);
end;

class function TIndexSymbol.QualifiedOf(const AContainer, AName: string): string;
begin
  Result := AName;
  if AContainer <> '' then
  begin
    Result := AContainer + '.' + AName;
  end;
end;

function TIndexSymbol.HasDirective(const ADirective: string): Boolean;
var
  mDirective: string;
begin
  for mDirective in Directives do
  begin
    if SameText(mDirective, ADirective) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TUnitIndex }

function TUnitIndex.SymbolFile(const ASymbol: TIndexSymbol): string;
begin
  if ASymbol.FileName <> '' then
  begin
    Result := ASymbol.FileName;
  end
  else
  begin
    Result := FileName;
  end;
end;

procedure TUnitIndex.PrepareNames;
begin
  NameTable := TUnitNameTable.Create(Symbols);
end;

function TUnitIndex.SymbolsNamed(const AName: string): TArray<Integer>;
var
  mPosition, mCount: Integer;
begin
  if (NameTable <> nil) and NameTable.Positions(Symbols, AName, Result) then
  begin
    Exit;
  end;
  // Ohne Tabelle linear; das Ergebnis wächst in Stufen statt je Treffer um eins.
  Result := nil;
  mCount := 0;
  for mPosition := 0 to High(Symbols) do
  begin
    if SameText(Symbols[mPosition].Name, AName) then
    begin
      if mCount = Length(Result) then
      begin
        SetLength(Result, mCount * 2 + 4);
      end;
      Result[mCount] := mPosition;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

{ TFileChange }

constructor TFileChange.Create(const AFileName: string; AKind: TFileChangeKind);
begin
  FileName := AFileName;
  Kind := AKind;
end;

end.
