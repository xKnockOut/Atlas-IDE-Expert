/// <summary>Daten der Vervollständigung: Kontext an der Cursorstelle, Einträge, Details und Hinweise.</summary>
/// <remarks>
/// Daten der Vervollständigung (#408): Kontext an der Cursorstelle, Einträge,
/// Details und Hinweise bei unvollständigem Code. Ohne VCL und Open Tools API,
/// damit Matching und Darstellung (Atlas.Plugin.Completion.Matching,
/// .Presentation) und andere Module (Watch-Fenster des Debuggers, Suche) sie
/// ohne die Vervollständigung selbst nutzen. Quellen, Senken und Ansichten
/// stehen im Contract des Features (Atlas.IDE.Editor.Completion.Contract).
/// </remarks>
unit Atlas.Plugin.Completion.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Was an der Cursorstelle vervollständigt wird.</summary>
  TAtlasContextKind = (Unknown, Identifier, MemberAccess, ClassDeclaration, EventAssignment, Directive, XmlDoc);

  /// <summary>Art eines Eintrags (Symbol und Badge im Popup, #421).</summary>
  TAtlasItemKind = (Unknown, Method, Function_, Procedure_, Constructor_, Destructor_, Property_, Field, Event,
    Variable, Parameter, Constant, Type_, Class_, Interface_, Record_, Enum, EnumMember, Unit_, Keyword, Snippet,
    XmlDocTag);

  TAtlasVisibility = (Unknown, StrictPrivate, Private_, StrictProtected, Protected_, Public_, Published_);

  /// <summary>Lernende Gewichtung (#418): zuletzt bzw. häufig gewählt.</summary>
  TAtlasUsageMark = (None, Recent, Frequent);

  /// <summary>Wie sicher die Quelle den Kontext bestimmen konnte (#457): sicher, eingeschränkt (Syntaxfehler vor dem
  /// Cursor in der aktuellen Routine), unbekannt (dazu keine Einträge).</summary>
  TAtlasSyntaxTrust = (Sure, Limited, Unknown);

  /// <summary>Hinweis bei unvollständigem Code (#457): Status und erster Fehler, Zeile und Spalte 0-basiert.
  /// </summary>
  TAtlasSyntaxNotice = record
    Trust: TAtlasSyntaxTrust;
    Line: Integer;
    Character: Integer;
    Message: string;
  end;

  /// <summary>Zustand einer abgerufenen Liste: gekürzt (LSP isIncomplete, #431) und Hinweis bei unvollständigem
  /// Code (#457).</summary>
  TAtlasFetchState = record
    Incomplete: Boolean;
    Syntax: TAtlasSyntaxNotice;
  end;

  /// <summary>Textänderung, 0-basiert in UTF-16-Einheiten wie im LSP.</summary>
  TAtlasTextEdit = record
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
    NewText: string;
  end;

  /// <summary>Besondere Werte von TAtlasContext.Trigger.</summary>
  TAtlasTriggers = record
  public const
    /// <summary>Verlauf der Debug-Dialoge (#538) statt einer Anfrage an den Server.</summary>
    cHistory = 'history';
  end;

  TAtlasContext = record
    FileName: string;
    /// <summary>Editortext beim Auslösen, im Hauptthread gelesen (auch ungespeichert).</summary>
    Text: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
    /// <summary>0-basiert, UTF-16-Einheiten.</summary>
    Character: Integer;
    /// <summary>Schon getippter Anfang des Namens.</summary>
    Prefix: string;
    /// <summary>Erwarteter Typ an der Stelle, '' wenn unbekannt.</summary>
    ExpectedType: string;
    Kind: TAtlasContextKind;
    /// <summary>Automatisch nach diesem Zeichen geöffnet, '' bei Strg+Leer. Nach "[" (#448) bietet der Server nur
    /// Mengenwerte an; ohne die bleibt das Popup zu.</summary>
    Trigger: string;
    /// <summary>Von der IDE oder nach einem Zeichen geöffnet, nicht mit Strg+Leer. Nach Esc im selben Wort
    /// öffnet Atlas dann nicht wieder (#414).</summary>
    Automatic: Boolean;
    /// <summary>Diagnosemodus (#479): Zeitstempel (TAtlasQueryTimings.Stamp) des auslösenden Ereignisses, ab dem
    /// der Kontext ermittelt wurde; 0 = nicht gemessen.</summary>
    Started: Int64;
  end;

  /// <summary>Zeile von „Alle Felder zuweisen“ (#491): Feld, sein Typ und die Zuweisung samt Zeilenumbruch und
  /// Einrückung für die nächste Zeile.</summary>
  TAtlasAssignment = record
    Name: string;
    Detail: string;
    Text: string;
  end;

const
  /// <summary>Werte von TAtlasCompletionItem.Scope (#488); 0 ohne Angabe.</summary>
  cScopeLocal = 1;
  cScopeParameter = 2;
  cScopeSelfMember = 3;
  cScopeOwnUnit = 4;
  cScopeOtherUnit = 5;
  cScopeWithMember = 6;

type

  TAtlasCompletionItem = record
    Name: string;
    Kind: TAtlasItemKind;
    /// <summary>Signatur bzw. Typangabe, z. B. "procedure Add(const S: string)".</summary>
    Signature: string;
    ReturnType: string;
    DeclaringClass: string;
    DeclaringUnit: string;
    Visibility: TAtlasVisibility;
    /// <summary>z. B. virtual, override, deprecated.</summary>
    Directives: TArray<string>;
    /// <summary>XMLDoc bzw. Dokumentation als Klartext.</summary>
    Documentation: string;
    /// <summary>Signaturen der weiteren Überladungen.</summary>
    Overloads: TArray<string>;
    /// <summary>Unit des Symbols ist schon eingebunden (sonst trägt AdditionalEdits sie ein, #180).</summary>
    UnitUsed: Boolean;
    /// <summary>Text beim Übernehmen; '' = Name. "$0" markiert die Cursorposition danach.</summary>
    InsertText: string;
    /// <summary>Text, gegen den gefiltert wird; '' = Name.</summary>
    FilterText: string;
    /// <summary>Rang der Quelle, kleiner = weiter oben.</summary>
    Rank: Integer;
    /// <summary>Weitere Änderungen beim Übernehmen, z. B. der uses-Eintrag.</summary>
    AdditionalEdits: TArray<TAtlasTextEdit>;
    /// <summary>Ersetzt TextEdit statt des getippten Worts, z. B. bei Postfix-Vorlagen wie Liste.for (#188):
    /// vom Anfang des Ausdrucks bis zum Cursor.</summary>
    HasTextEdit: Boolean;
    TextEdit: TAtlasTextEdit;
    /// <summary>Daten der Quelle, um Details nachzufragen (#424); '' ohne.</summary>
    ResolveData: string;
    /// <summary>Vererbungstiefe bei Mitgliedern: 0 = eigener Typ, 1 = direkter Vorfahr (#419).</summary>
    Depth: Integer;
    /// <summary>Mitglied aus einem Class- bzw. Record-Helper (#456).</summary>
    IsHelper: Boolean;
    /// <summary>Bedingung der Deklaration ("WIN64", "platform"); '' = immer (#476).</summary>
    Condition: string;
    /// <summary>Feld im varianten Teil eines Records: Marken seines Zweigs ("0", "1 › 0", #846); '' = keiner.
    /// </summary>
    VariantBranch: string;
    /// <summary>Unter der aktiven Konfiguration nicht deklariert: abgeschwächt und am Ende (#476).</summary>
    Unavailable: Boolean;
    /// <summary>Gültigkeitsbereich (#488): 1 lokal, 2 Parameter, 3 Mitglied von Self, 4 eigene Unit,
    /// 5 andere Unit, 6 Mitglied eines with-Objekts (#481); 0 ohne Angabe.</summary>
    Scope: Integer;
    /// <summary>Verdeckte gleichnamige Deklarationen weiter außen (#488), z. B. "Feld TKunde.Total";
    /// das Detailpanel nennt sie.</summary>
    Hides: TArray<string>;
    /// <summary>Bei Scope 6 (#481): Ausdruck des with-Objekts ("qryOrders") und verdeckte lokale Namen bzw.
    /// Mitglieder von Self ("Self.Name"), als Marken „aus …“ und „verdeckt …“.</summary>
    WithOrigin: string;
    WithShadows: TArray<string>;
    /// <summary>ResolveData der weiteren Überladungen (#425); die erste ist ResolveData.</summary>
    OverloadData: TArray<string>;
    /// <summary>Routine mit Parametern (#430): beim Übernehmen Klammern ergänzen.</summary>
    HasParameters: Boolean;
    /// <summary>Vom Controller gesetzt (#418).</summary>
    Usage: TAtlasUsageMark;
    /// <summary>Angeheftet (#458), vom Controller gesetzt: steht vor allen anderen Gruppen, wenn er zum
    /// getippten Präfix passt, und trägt links einen Stern.</summary>
    Favorite: Boolean;
    /// <summary>Erwarteter Typ an der Stelle (#417, #444); '' ohne. Die Liste gruppiert dann nach Fits.</summary>
    ExpectedType: string;
    /// <summary>Eintrag passt zu ExpectedType.</summary>
    Fits: Boolean;
    /// <summary>Passt nur über Familie oder Vererbung, nicht mit genau ExpectedType: in der passenden Gruppe hinter
    /// den genauen.</summary>
    FitsLoosely: Boolean;
    /// <summary>Passt nicht, enthält ExpectedType aber über dieses Mitglied (Memo1.Lines, #3233); '' ohne. Steht
    /// unter „Enthält …“ zwischen den passenden und den übrigen.</summary>
    ContainsVia: string;
    /// <summary>Passender, aber abstrakter Typ (#3233): hinter den konkreten.</summary>
    AbstractType: Boolean;
    /// <summary>Passender Typ mit .Create, dessen Ziel schon belegt ist (#3233, #3251): am Ende der passenden.
    /// </summary>
    FitsLate: Boolean;
    /// <summary>Wert ist in der Routine freigegeben (Free, FreeAndNil, := nil; #3249): hinter den übrigen
    /// passenden, Marke „freigegeben“.</summary>
    Released: Boolean;
    /// <summary>Rang der letzten Verwendung in der Routine (#3253): 1 = zuletzt verwendet; 0 ohne.</summary>
    RecentUse: Integer;
    /// <summary>Bei Result := die in der Routine mit .Create angelegte lokale Variable (#3250): vorn.</summary>
    CreatedHere: Boolean;
    /// <summary>Owner beim Anlegen einer Komponente (#3252, Self in Formularmethoden): vorn.</summary>
    PreferredOwner: Boolean;
    /// <summary>Getter, Setter oder Feld einer Property, die ebenfalls in der Liste steht: deren Name; '' sonst.
    /// Steht bei gleicher Güte hinter den übrigen Einträgen.</summary>
    AccessorOf: string;
    /// <summary>Geschütztes oder privates Mitglied eines fremden Objekts: bei gleicher Güte hinter den öffentlichen.
    /// </summary>
    Restricted: Boolean;
    /// <summary>Als deprecated markiert: am Ende seiner Gruppe.</summary>
    Deprecated: Boolean;
    /// <summary>Eintrag erzeugt Code („Neue Methode …“, #444): in Akzentfarbe, immer zuletzt.</summary>
    IsAction: Boolean;
    /// <summary>Postfix-Vorlage des Servers (#188): steht hinter allen Mitgliedern, Marke „Postfix“; gefiltert wird
    /// über FilterText (Kürzel).</summary>
    Postfix: Boolean;
    /// <summary>Wert einer Aufzählung (#448): Stelle in der Deklaration ab 1, 0 sonst. Ohne Getipptes stehen die
    /// Werte in dieser Reihenfolge vor den übrigen passenden Einträgen.</summary>
    Ordinal: Integer;
    /// <summary>Mengenmodus (#448): Aufzählungstyp der Menge, '' sonst. Dann zeigt das Popup
    /// Kontrollkästchen.</summary>
    SetOf: string;
    /// <summary>Im Mengenmodus angehakt.</summary>
    Checked: Boolean;
    /// <summary>Im Mengenmodus: was Enter ersetzt, von "[" bis hinter "]" (NewText leer).</summary>
    SetRange: TAtlasTextEdit;
    /// <summary>Steht immer oben und passt zu jedem getippten Wort („Alle Werte einfügen“, #449).</summary>
    Pinned: Boolean;
    /// <summary>Zahl als Tag, etwa die fehlenden Werte (#449); 0 ohne.</summary>
    Count: Integer;
    /// <summary>Deklariert diesen unbekannten Namen (#471): Gruppe „Name ist unbekannt“ am Ende der Liste.</summary>
    Unknown: string;
    /// <summary>Interface implementieren (#466): Liste mit Kontrollkästchen wie im Mengenmodus (SetOf = Interfaces,
    /// SetRange = getipptes Wort); Enter übernimmt die AdditionalEdits aller angehakten Einträge.</summary>
    Batch: Boolean;
    /// <summary>Hinweis „3 Methoden von IExporter fehlen“ (#466): ganz oben, nie vorgewählt.</summary>
    Hint: Boolean;
    /// <summary>Komponente aus dem Formular (#455): Name des Formulars, '' sonst. Gruppe „Formular …“ ganz
    /// oben.</summary>
    Form: string;
    /// <summary>Die Komponente passt nur über ihren Typ ("button" → btnSave): immer sichtbar, hinter den
    /// Namenstreffern.</summary>
    ByType: Boolean;
    /// <summary>Sender mit Typumwandlung (#480): Typ, als der Sender gilt („als TButton“); '' sonst.</summary>
    Sender: string;
    /// <summary>Komponenten, denen der Ereignisbehandler zugewiesen ist: "btnSave, btnLoad".</summary>
    SenderOf: string;
    /// <summary>Mitglied nach einer Typprüfung (#2107): geprüfter Typ („als TJSONObject“); '' sonst. Die Gruppe
    /// steht oben unter „mLocation ist hier TJSONObject (is-Prüfung, Zeile 147)“.</summary>
    Narrowed: string;
    /// <summary>Bei Narrowed: der geprüfte Name und die Zeile der Prüfung (ab 1).</summary>
    NarrowedName: string;
    NarrowedLine: Integer;
    /// <summary>Nach "X is " (#2107): Typ von X, wenn dieser Typ von ihm abstammt; die Gruppe „Nachfahren von …“
    /// steht oben. '' sonst.</summary>
    DescendantOf: string;
    /// <summary>Mitglied, das an der Stelle nur wegen seiner Sichtbarkeit fehlt (#2108): die Sichtbarkeit
    /// ("private", "strict protected" …); '' bei allen übrigen. Klasse und Unit stehen in DeclaringClass und
    /// DeclaringUnit. Die Liste zeigt solche Einträge erst nach einem zweiten Strg+Leertaste, ausgegraut; sie
    /// werden nicht eingesetzt.</summary>
    Inaccessible: string;
    /// <summary>Rangfolge aus der Verwendung im Projekt (#2109): Stellen, an denen der Name in den Units des
    /// Projekts vorkommt; 0 ohne Zählung. Ordnet nach der eigenen Gewichtung, Marke „im Projekt n×“.</summary>
    ProjectUses: Integer;
    /// <summary>Typkonvertierung (#490): Umwandlung in diesen Typ („→ string“), Name ist der Ausdruck
    /// (Count.ToString); ConvertFrom ist der Name des Originals, vor dem der Eintrag steht und nach dem er
    /// filtert. '' bei anderen Einträgen.</summary>
    Conversion: string;
    ConvertFrom: string;
    /// <summary>Gleitkommawert für eine Ganzzahl (#490): sein Typ; das Detailpanel nennt Round und Trunc.</summary>
    Lossy: string;
    /// <summary>„Alle Felder zuweisen“ mit mehr als 15 Feldern (#491): Übernehmen zeigt erst diese Zeilen mit
    /// Kontrollkästchen. Leer bei anderen Einträgen.</summary>
    Assignments: TArray<TAtlasAssignment>;
    /// <summary>Zeile dieser Liste (#491, Batch): Überschrift „Alle Felder zuweisen · Typ“.</summary>
    Assign: Boolean;
    /// <summary>Feld- oder Parametername (#461): Datenmenge, aus der er stammt; '' sonst.</summary>
    DataSet: string;
    /// <summary>Kurzform der SQL-Anweisung für die Fußzeile; '' ohne Anweisung.</summary>
    DataSource: string;
    /// <summary>Freigabe absichern (#489): Angebot nach dem ";" eines Konstruktors. Weitertippen verwirft es.</summary>
    Guard: Boolean;
    /// <summary>Code-Vorlage (#51): Text mit Platzhaltern (${1:Name}, $0); '' sonst. Beim Übernehmen setzt der
    /// Editor ihn mit der Einrückung der Zeile ein und startet den Platzhalter-Modus.</summary>
    Snippet: string;
    /// <summary>Auch die AdditionalEdits tragen Platzhalter im Format von Snippet (#473); gleiche Nummern sind mit
    /// denen des Haupttexts verknüpft (der Name eines resourcestring an Stelle und Deklaration).</summary>
    LinkedEdits: Boolean;
    /// <summary>Befehl des Servers, den der Editor nach dem Übernehmen ausführt (workspace/executeCommand, #473);
    /// '' ohne. CommandArguments: die Argumente als JSON-Array.</summary>
    Command: string;
    CommandArguments: string;
    /// <summary>Typargument nach "TFoo&lt;" (#450): Typparameter ("T"), sein Constraint ("class"), der Code der
    /// Erklärung (classes, values, constructible, implements:X, descends:X) und die ausgeblendeten Arten
    /// ("records,enums"); '' sonst.</summary>
    TypeParam: string;
    Constraint: string;
    ConstraintHint: string;
    HiddenKinds: string;
    /// <summary>Attribut nach "[" (#465): Name ohne Endung Attribute, Badge "at".</summary>
    Attribute: Boolean;
    /// <summary>Gerüst einer anonymen Methode (#468): erwarteter Methodenreferenztyp, als Tag gezeigt; '' sonst.
    /// </summary>
    MethodRef: string;
    /// <summary>Exception-Klassen (#483): Gruppe ("raise" nach raise, "try" bzw. "general" nach "on E: " mit den
    /// Überschriften „Aus dem try-Block“ und „Allgemein“; '' sonst) und die Klasse eines früheren Zweigs, die diese
    /// schon fängt (Marke „nie erreicht“; '' sonst).</summary>
    ExceptionGroup: string;
    Unreachable: string;
    /// <summary>uses-Abschnitt (#469): Gruppe ("project", "rtl", "library"), Abschnitt, in dem die Unit schon steht
    /// ("interface", "implementation"; '' sonst), Kette eines Zirkelbezugs ("uA → uB → Haupt"; '' ohne), die ersten
    /// exportierten Typen samt ihrer Gesamtzahl und die schon eingebundenen Units für die Fußzeile.</summary>
    UsesGroup: string;
    UsesElsewhere: string;
    UsesCycle: string;
    UsesTypes: TArray<string>;
    UsesTypeCount: Integer;
    UsesHidden: TArray<string>;
    /// <summary>Vollständiger inherited-Aufruf (#482): "same", "overload" bzw. "other"; '' sonst. Dazu die
    /// ausgelassenen abstrakten Vorfahrmethoden ("TBasis.Zeichnen") für die Fußzeile.</summary>
    InheritedMatch: string;
    InheritedAbstract: TArray<string>;
    /// <summary>Gleichnamige Bezeichner aus verschiedenen Units (#475): Variante, die der Compiler wählt
    /// (Marke „aktiv“); bei den übrigen die Unit der aktiven und was Enter tut ("prefix", "prefixAdd", "move",
    /// "add"); alle deklarierenden Units (aktive zuerst) und die ausgeblendeten FMX-Varianten ("Unit.Name").
    /// </summary>
    SameNameActive: Boolean;
    SameNameOf: string;
    SameNameInsert: string;
    SameNameUnits: TArray<string>;
    SameNameHidden: TArray<string>;
    /// <summary>Zahl der Überladungen samt dieser (mindestens 1).</summary>
    function OverloadCount: Integer;
  end;

  TAtlasCompletionItems = TArray<TAtlasCompletionItem>;

  /// <summary>Filter-Chips über der Liste (#422): alle Einträge oder nur eine Art.</summary>
  TAtlasChip = (All, Methods, Properties, Events, Types, Snippets);

  TAtlasChipCounts = array[TAtlasChip] of Integer;

  /// <summary>Was mit Präfix außer den Treffern sichtbar bleibt (#497).</summary>
  TAtlasListMode = (Filter, All, Rest);

  /// <summary>Wo der Listenmodus gilt (#497): nur in Mitgliederlisten nach "." oder überall.</summary>
  TAtlasListScope = (Members, Everywhere);

  /// <summary>Ergebnis von TAtlasFavorites.Toggle.</summary>
  TAtlasFavoriteToggle = (
    /// <summary>Angeheftet.</summary>
    Added,
    /// <summary>Gelöst.</summary>
    Removed,
    /// <summary>Schon MaxPerType Favoriten bei diesem Typ; nichts geändert.</summary>
    Full,
    /// <summary>Eintrag lässt sich nicht anheften (Aktion, Hinweis, „Alle Werte einfügen“ …).</summary>
    NotAllowed);

  /// <summary>Taste, die die offene Liste der Vervollständigung bedient.</summary>
  TAtlasNavigationKey = (Up, Down, PageUp, PageDown, First, Last, Accept, Cancel, Toggle);

  /// <summary>Platzhalter einer Vorlage (#51): Nummer ($1, $2 …; 0 = Endposition), Anfang und Länge als
  /// 0-basierte Offsets in UTF-16-Einheiten im ganzen Text.</summary>
  TAtlasPlaceholderField = record
    Number: Integer;
    Start: Integer;
    Length: Integer;
    /// <summary>Index hinter dem Platzhalter (Start + Length).</summary>
    function Stop: Integer;
  end;

  /// <summary>Ersetzt Start bis Stop (Offsets im Text vor der Änderung) durch Text.</summary>
  TAtlasPlaceholderEdit = record
    Start: Integer;
    Stop: Integer;
    Text: string;
  end;

  TAtlasPlaceholderEdits = TArray<TAtlasPlaceholderEdit>;

  TAtlasDocEntry = record
    /// <summary>Parametername bzw. Exception-Klasse.</summary>
    Name: string;
    Text: string;
  end;

  /// <summary>Details zum gewählten Eintrag für das Detailpanel (#424, #426, #427).</summary>
  TAtlasItemDetails = record
    Declaration: string;
    UnitName: string;
    Container: string;
    /// <summary>Mitglied eines Class- bzw. Record-Helpers (#456): Container ist der Helper, das Panel zeigt
    /// „Helper · Unit“.</summary>
    IsHelper: Boolean;
    /// <summary>Unit, die Enter in die uses einträgt (Helper aus nicht eingebundener Unit, #456); '' sonst.
    /// </summary>
    AddsUnit: string;
    /// <summary>public, protected, ... bzw. '' bei Symbolen außerhalb von Klassen.</summary>
    Visibility: string;
    Directives: TArray<string>;
    IsDeprecated: Boolean;
    /// <summary>Text hinter deprecated, '' ohne.</summary>
    DeprecatedText: string;
    Summary: string;
    Returns: string;
    Remarks: string;
    Params: TArray<TAtlasDocEntry>;
    Exceptions: TArray<TAtlasDocEntry>;
    /// <summary>Vollständige XMLDoc (#654); leer bei fremden Servern (dann gelten Summary bis Exceptions).</summary>
    Doc: TAtlasDoc;
    /// <summary>Anzeige laut Server (data.atlas.xmlDoc); Known = False ohne Angabe.</summary>
    Display: TAtlasDocDisplay;
    /// <summary>Vom gewählten Eintrag verdeckte Deklarationen (#488).</summary>
    Hides: TArray<string>;
    /// <summary>with-Objekt, dem der gewählte Eintrag gehört (#481); '' sonst.</summary>
    WithOrigin: string;
    /// <summary>Warum der Eintrag im aktiven Ziel fehlt (#476); '' = verfügbar.</summary>
    Availability: string;
    /// <summary>Gleitkomma für eine Ganzzahl (#490): Typ des Werts und erwarteter Typ; '' sonst.</summary>
    LossyFrom: string;
    LossyTo: string;
    /// <summary>Unit im uses-Abschnitt (#469): Pfad (gekürzt, "$(BDS)\source\…"), die ersten exportierten Typen
    /// und ihre Gesamtzahl, Kette eines Zirkelbezugs ("uA → Haupt") und der Abschnitt, in dem sie schon steht
    /// ("interface", "implementation"); leer sonst.</summary>
    UnitPath: string;
    UnitTypes: TArray<string>;
    UnitTypeCount: Integer;
    UsesCycle: string;
    UsesElsewhere: string;
    /// <summary>Gleichnamige Bezeichner (#475) für „DEKLARIERT IN“: alle Units (die aktive zuerst), die
    /// ausgeblendeten FMX-Varianten ("Unit.Name"), die Unit des gewählten Eintrags und bei einer nicht aktiven
    /// Variante, was Enter tut ("prefix", "prefixAdd", "move", "add"); leer sonst.</summary>
    SameNameUnits: TArray<string>;
    SameNameHidden: TArray<string>;
    SameNameThis: string;
    SameNameInsert: string;
    /// <summary>Sind alle Angaben der Details leer?</summary>
    function IsEmpty: Boolean;
  end;

  // Code-Vorlagen (#51, Atlas.Plugin.Completion.Snippets)
  /// <summary>Herkunft; bei gleichem Kürzel gilt User vor Ide vor BuiltIn.</summary>
  TAtlasSnippetOrigin = (BuiltIn, Ide, User);

  TAtlasSnippet = record
    /// <summary>Anzeigename, z. B. „try…finally mit Create/Free“; '' = Prefix.</summary>
    Name: string;
    /// <summary>Kürzel, nach dem die Liste filtert, z. B. "tryf".</summary>
    Prefix: string;
    Description: string;
    /// <summary>Text mit Platzhaltern, Zeilen mit #10.</summary>
    Body: string;
    Origin: TAtlasSnippetOrigin;
    /// <summary>Datei einer eigenen Vorlage; '' bei mitgelieferten.</summary>
    FileName: string;
    /// <summary>Postfix-Vorlage (#188): Kürzel hinter "Ausdruck."; $expr im Text steht für den Ausdruck.</summary>
    Postfix: Boolean;
    /// <summary>Bedingung einer Postfix-Vorlage: Merkmal oder Typname; '' = jeder Ausdruck.</summary>
    TypeCondition: string;
    /// <summary>Kontext im Erzeugen-Menü (#719): statement, declaration, any oder Orte des Servers, kommagetrennt;
    /// '' = überall.</summary>
    Context: string;
    /// <summary>Dateivorlage (#759): "unit", "form" oder "test"; '' = Code-Vorlage.</summary>
    FileKind: string;
  end;

  TAtlasSnippetList = TArray<TAtlasSnippet>;

  /// <summary>Platzhalter im eingesetzten Text.</summary>
  TAtlasSnippetStop = record
    /// <summary>0 = Endposition.</summary>
    Number: Integer;
    /// <summary>0-basiert, UTF-16-Einheiten ab dem Anfang des eingesetzten Texts.</summary>
    Start: Integer;
    Length: Integer;
  end;

  TAtlasSnippetExpansion = record
    Text: string;
    /// <summary>In Textreihenfolge.</summary>
    Stops: TArray<TAtlasSnippetStop>;
    /// <summary>Gibt es Platzhalter mit Nummer ab 1?</summary>
    function HasPlaceholders: Boolean;
  end;

implementation

{ TAtlasPlaceholderField }

function TAtlasPlaceholderField.Stop: Integer;
begin
  Result := Start + Length;
end;

{ TAtlasCompletionItem }

function TAtlasCompletionItem.OverloadCount: Integer;
begin
  Result := 1 + Length(OverloadData);
end;

{ TAtlasItemDetails }

function TAtlasItemDetails.IsEmpty: Boolean;
begin
  Result := (Declaration = '') and (Summary = '') and (UnitName = '') and (Availability = '') and (LossyFrom = '') and
    (AddsUnit = '') and (UnitPath = '') and (Length(SameNameUnits) = 0);
end;

{ TAtlasSnippetExpansion }

function TAtlasSnippetExpansion.HasPlaceholders: Boolean;
var
  mStop: TAtlasSnippetStop;
begin
  Result := False;
  for mStop in Stops do
  begin
    if mStop.Number > 0 then
    begin
      Exit(True);
    end;
  end;
end;

end.
