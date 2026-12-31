/// <summary>Contract des Features Semantics: gemeinsamer Unit-Index der Namensauflöser, Werte zwischen den Features und
/// Einstellungen der Umbauten.</summary>
/// <remarks>
/// - ITreeUnits hält den Unit-Index eines Syntaxbaums für alle Resolver eines
///   Prüflaufs (#1322). Ohne sie wertete jede Typabfrage (NodeType, Resolve)
///   eines nicht gepinnten Resolvers die ganze Unit neu aus, und Regeln mit
///   vielen Abfragen wurden quadratisch in der Unitgröße.
/// - TUsesUnitInfo, TUsesResolution und ihre Funktionstypen beschreiben die
///   Nutzung der uses-Einträge aus der Namensauflösung (#1925, TUsesUsage),
///   die die uses-Aktionen von Editing auswerten.
/// - TCodeActionSite ist die Stelle einer Anfrage nach Code-Aktionen, die der
///   Sprachserver an die Aktionen aus Editing gibt (#42).
/// - TUnmatchedMethod, TSignatureShape und TSignaturePair beschreiben Methoden ohne
///   Gegenstück und ihre Köpfe (#124, #996) für Atlas.Common.Semantics.ClassCompletion.
/// - TRefactoringSettings und TClassCompletionSettings sind die Einstellungen der Umbauten und der
///   Klassenvervollständigung, die Lsp, Editing und Mcp lesen; TUsesContext nennt die uses-Regeln einer Datei.
/// - INamespaceFeature ist die Protokollseite eines Features, das Namen im Projekt auflöst.</remarks>
unit Atlas.Common.Semantics.Contract;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Protokollseite eines Features, das Namen in den Units des Projekts auflöst.</summary>
  INamespaceFeature = interface(IJsonRpcFeature)
    ['{D8F3B1A6-72C4-4E0D-95AB-36E1C07F5D29}']
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace).</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces; laufende Anfragen behalten ihren gelesenen Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung; threadsicher.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
  end;

  /// <summary>Gemeinsame Einstellungen für Code, den Atlas erzeugt (#50, #188).</summary>
  TRefactoringSettings = record
    /// <summary>Inline-Variablen (var X := …) erzeugen, wenn die Sprachversion sie kennt; sonst Eintrag im
    /// var-Abschnitt.</summary>
    InlineVar: Boolean;
    /// <summary>Code-Aktion „Signatur ändern …“ (#100).</summary>
    ChangeSignature: Boolean;
    /// <summary>Neue Parameter: alte Signatur als Überladung behalten (True) oder alle Aufrufer anpassen.</summary>
    NewParameterOverload: Boolean;
    /// <summary>Die Überladung bei virtuellen Methoden ebenfalls virtual machen.</summary>
    VirtualOverload: Boolean;
    /// <summary>Aktionen, die Deklaration und Implementierung angleichen.</summary>
    SyncSignatures: Boolean;
    /// <summary>Forward-Deklarationen prüfen und ergänzen (#685).</summary>
    ForwardDeclaration: Boolean;
    /// <summary>Code-Aktion „try/finally ergänzen“ nach einer Create-Zuweisung (#42).</summary>
    TryFinally: Boolean;
    /// <summary>Klassen-Aktionen: Getter/Setter/Feld, Interface-Methoden, Überschreiben (#42).</summary>
    ClassActions: Boolean;
    /// <summary>Code-Aktion „Typ ausschreiben“ für var X := … ohne Typangabe (#453).</summary>
    ExplicitType: Boolean;
    /// <summary>Schnellkorrekturen an Compilermeldungen, Teil 2 (#549).</summary>
    CompilerFixes: Boolean;
    /// <summary>Code-Aktionen zu „Unit nicht gefunden“ (F2613, F1026): Suchpfad ergänzen (#550).</summary>
    MissingUnit: Boolean;
    /// <summary>Code-Aktionen „Warnung hier abschalten“ auf Compilermeldungen (#531).</summary>
    DisableWarning: Boolean;
    /// <summary>Beim Abschalten einer Warnung nach einer Begründung fragen (#531).</summary>
    DisableWarningReason: Boolean;
    /// <summary>Code-Aktionen „Methode extrahieren“, „Variable einführen“ und „Konstante extrahieren“ (#50).</summary>
    Extract: Boolean;
    /// <summary>Zu „Methode extrahieren“ eine zweite Aktion, die auch gleiche Stellen der Unit ersetzt (#2054).
    /// </summary>
    ExtractMethodDuplicates: Boolean;
    /// <summary>Code-Aktion „case vervollständigen“ (#50).</summary>
    CompleteCase: Boolean;
    /// <summary>Code-Aktion „with auflösen“ (#50).</summary>
    ResolveWith: Boolean;
    /// <summary>Code-Aktionen „Variable einbetten“ und „Methode einbetten“ (#103, experimentell).</summary>
    InlineCode: Boolean;
    /// <summary>Code-Aktion „Klasse in eigene Unit verschieben“ (#103, experimentell).</summary>
    MoveClass: Boolean;
    /// <summary>Unit aufteilen nach Zusammenhang (#2154): Code-Aktion auf zu langen Units und Fenster im Plugin.
    /// </summary>
    SplitUnit: Boolean;
    /// <summary>Zielgröße beim Aufteilen: Grenze von metric-unit-length (gesetzt von der Shell, nicht gelesen).
    /// </summary>
    SplitUnitMaxLines: Integer;
    /// <summary>Nach dem Umbenennen einer Unit anbieten, uses und qualifizierte Bezeichner nachzuziehen (#512,
    /// experimentell); "ask" = True, "off" = False.</summary>
    UnitRenameFollowUp: Boolean;
    /// <summary>Methode aus Aufruf anlegen (#472).</summary>
    CreateMethod: Boolean;
    /// <summary>Abschnitt der neuen Methode in der eigenen Unit: private, protected oder public (#472).</summary>
    CreateMethodSection: string;
    /// <summary>Nach dem Anlegen steht der Cursor im Rumpf statt an der Aufrufstelle (#472).</summary>
    CreateMethodCaretInBody: Boolean;
    /// <summary>Erzeugte Parameter für Strings, Records und Interfaces mit const (#472).</summary>
    ConstParameters: Boolean;
    /// <summary>Code-Aktionen „Property X anlegen“ und „Fehlende Properties anlegen“ (#682).</summary>
    PropertyFromAccessors: Boolean;
    /// <summary>Präfixe der Zugriffsmethoden (#682).</summary>
    PropertyFromAccessorsPrefixes: TArray<string>;
    /// <summary>Aufrufe umstellen: ask, always oder never (#682).</summary>
    PropertyFromAccessorsReplaceCalls: string;
    /// <summary>Abschnitt der Property: accessor, public oder published (#682).</summary>
    PropertyFromAccessorsSection: string;
    /// <summary>Zugriffsmethoden verbergen: off, private oder protected (#682).</summary>
    PropertyFromAccessorsHideAccessors: string;
    /// <summary>Im Konstruktor erzeugte, nicht freigegebene Felder melden und im Destruktor freigeben (#666).</summary>
    FreeFields: Boolean;
    /// <summary>Form der Freigabe: free (FFeld.Free) oder freeAndNil (#666).</summary>
    FreeFieldsStyle: string;
    /// <summary>Glühbirne „Als Konstante deklarieren“ für Variablen, die genau einmal zugewiesen und nie geändert
    /// werden (#712); nur, wenn die Sprachversion Inline-Konstanten kennt.</summary>
    SuggestConst: Boolean;
    /// <summary>Code-Aktion „Bedeutung umkehren“ für Boolean-Symbole (#715).</summary>
    InvertBoolean: Boolean;
    /// <summary>Eigene Gegensatzpaare als "A=B", vor den eingebauten (#715).</summary>
    InvertBooleanAntonyms: TArray<string>;
    /// <summary>Präfix, wenn kein Gegensatzpaar passt (#715).</summary>
    InvertBooleanFallbackPrefix: string;
    /// <summary>Published Properties auch in den Formularen umkehren (#715).</summary>
    InvertBooleanIncludeDfm: Boolean;
    /// <summary>Code-Aktionen „In case umwandeln“ und „In if-Kette umwandeln“ (#646).</summary>
    IfCase: Boolean;
    /// <summary>Code-Aktionen zum Umformen von Bedingungen (#656).</summary>
    Conditions: Boolean;
    /// <summary>Code-Aktionen zwischen if-Anweisung und Bedingungsausdruck, IfThen ersetzen (#684).</summary>
    ConditionalExpression: Boolean;
    /// <summary>Code-Aktionen zwischen lokaler Routine und Methode bzw. Routine der Unit (#663).</summary>
    NestedRoutine: Boolean;
    /// <summary>Code-Aktionen zwischen lokaler Variable und Feld (#668).</summary>
    PromoteVariable: Boolean;
    /// <summary>Code-Aktionen zwischen anonymer Methode und Methode (#680).</summary>
    AnonymousMethod: Boolean;
    /// <summary>Später laufende anonyme Methode mit erfassten Variablen: forward (Weiterleitung bleibt) oder fields
    /// (Werte als Felder) (#680).</summary>
    AnonymousMethodDeferredCapture: string;
    /// <summary>Erkennung und Code-Aktionen für Methoden ohne Self (#686): class-Methode, freie Routine,
    /// Record-Helper.</summary>
    MethodKind: Boolean;
    /// <summary>Marke „braucht kein Self“ am Kopf solcher Methoden (#686); aus = nur über Strg+.</summary>
    MethodKindMarker: Boolean;
    /// <summary>class-Methoden mit static erzeugen (#686).</summary>
    MethodKindStatic: Boolean;
    /// <summary>Code-Aktionen „out-Parameter zum Rückgabewert machen“ und zurück (#2152).</summary>
    OutToResult: Boolean;
    /// <summary>Code-Aktionen „Typ-Alias einführen“ und „Alias auflösen“ (#681).</summary>
    TypeAlias: Boolean;
    /// <summary>Reichweite der ersten Aktion „Typ-Alias einführen“: here, unit oder project (#681).</summary>
    TypeAliasScope: string;
    /// <summary>Namenstabelle anlegen und Tabellen über Aufzählungen nachziehen (#667).</summary>
    EnumTables: Boolean;
    /// <summary>Texte der Namenstabelle als resourcestring je Element (#667).</summary>
    EnumTablesResourceStrings: Boolean;
    /// <summary>Code-Aktionen „Überladung anlegen“ als Kopie und als Weiterleitung (#674).</summary>
    Overloads: Boolean;
    /// <summary>Code-Aktionen „In Inline-Variable umwandeln“, „In var-Block verschieben“ und „var-Block
    /// aufräumen“ (#644).</summary>
    VarBlock: Boolean;
    /// <summary>Beim Aufräumen gleiche Typen zusammenfassen; False trennt sie (#644).</summary>
    VarBlockMerge: Boolean;
    /// <summary>Reihenfolge beim Aufräumen: usage, alpha oder none (#644).</summary>
    VarBlockSort: string;
    /// <summary>Code-Aktion „Interface aus Klasse herauslösen“ (#664).</summary>
    ExtractInterface: Boolean;
    /// <summary>Code-Aktion „Basisklasse herauslösen“ (#713).</summary>
    ExtractSuperclass: Boolean;
    /// <summary>Vorgabe für das Ziel: sameUnit oder newUnit (#713).</summary>
    ExtractSuperclassTarget: string;
    /// <summary>Endung des vorgeschlagenen Namens; Custom als Präfix TCustom… (#713).</summary>
    ExtractSuperclassNameSuffix: string;
    /// <summary>Vorgabe je Methode: move oder abstract (#713).</summary>
    ExtractSuperclassMethodMode: string;
    /// <summary>Sichtbarkeit gehobener private-Mitglieder: protected oder strictProtected (#713).</summary>
    ExtractSuperclassRaiseVisibility: string;
    /// <summary>Code-Aktion „Klasse herauslösen“ (#2151).</summary>
    ExtractClass: Boolean;
    /// <summary>Code-Aktion „Typ ändern“ über den Datenfluss (#2153).</summary>
    ChangeType: Boolean;
    /// <summary>Code-Aktionen „In Vorfahr/Nachfahren verschieben“ (#675).</summary>
    MoveMember: Boolean;
    /// <summary>Code-Aktion „Zugriffsmethode durch Feld ersetzen“ (#717).</summary>
    InlineAccessor: Boolean;
    /// <summary>Setter mit Gleichheitsprüfung als trivial behandeln (#717).</summary>
    InlineAccessorEqualityCheck: Boolean;
    /// <summary>Sammelaktionen für Unit und Projekt (#717).</summary>
    InlineAccessorBulk: Boolean;
    /// <summary>Hinweis-Diagnose trivial-accessor an trivialen Zugriffsmethoden (#717).</summary>
    InlineAccessorDiagnostic: Boolean;
    /// <summary>Code-Aktion „Sichtbarkeit anheben“ auf der Deklaration eines Mitglieds (#2108).</summary>
    RaiseVisibility: Boolean;
    /// <summary>„Sicher löschen“ (#716).</summary>
    SafeDelete: Boolean;
    /// <summary>Auch ohne Verwendungen erst die Vorschau zeigen (#716).</summary>
    SafeDeletePreviewWhenUnused: Boolean;
    /// <summary>Freigewordenes mitlöschen: ask, always oder never (#716).</summary>
    SafeDeleteCascade: string;
    /// <summary>Überschreibungen einer virtuellen Methode mitlöschen: ask, always oder never (#716).</summary>
    SafeDeleteIncludeOverrides: string;
    /// <summary>Vorgaben aller Refactorings, wie das Schema sie nennt (Schalter und feste Werte).</summary>
    class function Default: TRefactoringSettings; static;
  end;

  /// <summary>Klassenvervollständigung ("classCompletion", #1834).</summary>
  TClassCompletionSettings = record
    /// <summary>Kommentar über dem Klassenabschnitt (#1835): brace, line, summary, region oder off.</summary>
    TypeComment: string;
    /// <summary>Neue Rümpfe vorbefüllen: inherited, Getter und Setter mit Feld (#1837).</summary>
    BodyStubs: Boolean;
    /// <summary>Konstruktoren und Destruktoren beim Ordnen zuerst, auch bei declaration und alphabetical
    /// (#1836).</summary>
    LifecycleFirst: Boolean;
    /// <summary>Leerzeilen um angelegte und geordnete Rümpfe angleichen (#1839).</summary>
    BlankLines: Boolean;
    /// <summary>Vorgaben: Typkommentar in geschweiften Klammern ("brace"), Rümpfe anlegen, Konstruktor und Destruktor
    /// zuerst, Leerzeilen zwischen Methoden.</summary>
    class function Default: TClassCompletionSettings; static;
  end;

  /// <summary>Was der Index über eine Unit weiß.</summary>
  TUsesUnitInfo = record
    Known: Boolean;
    HasInitialization: Boolean;
    /// <summary>Namen der interface-Symbole, auch Mitglieder.</summary>
    Names: TArray<string>;
    /// <summary>Namen der interface-Symbole auf Unit-Ebene samt Enum-Werten (#1925): nur sie braucht ein
    /// Bezeichner, der nicht hinter einem Punkt steht, aus dem uses.</summary>
    TopNames: TArray<string>;
    /// <summary>Namen der Mitglieder von Class- und Record-Helpern im interface (#1925): Hinter einem Punkt
    /// braucht nur ein Helper seine Unit im uses.</summary>
    HelperNames: TArray<string>;
    /// <summary>Die Formulardatei der geprüften Unit verweist auf ein Modul dieser Unit (Connection =
    /// Form1.Connection): Der Eintrag gilt als im implementation-Teil verwendet, die IDE braucht ihn
    /// (dfm-reference-unit-missing).</summary>
    UsedByForm: Boolean;
    /// <summary>Die Formulardatei der geprüften Unit enthält eine Komponente einer Klasse aus dem interface dieser
    /// Unit (object dtp: TJvDateTimePicker): Der Eintrag gilt als im interface verwendet, auch ohne Feld im Code.
    /// Die IDE trägt ihn beim Speichern wieder ein, und das Formular braucht die Klasse beim Laden.</summary>
    HoldsFormClass: Boolean;
  end;

  TUsesUnitInfoFunc = reference to function(const AUnitName: string): TUsesUnitInfo;

  /// <summary>Units, deren interface ein Symbol AName auf Unit-Ebene deklariert.</summary>
  TUnitsDeclaringFunc = reference to function(const AName: string): TArray<string>;

  /// <summary>Nutzung der uses-Einträge aus der Namensauflösung (#1925, TUsesUsage). Bezeichner, deren
  /// Deklaration feststeht, zählen nur für die Unit dieser Deklaration; die übrigen vergleicht TUsesActions mit den
  /// Namen der Units wie zuvor, aber genauer: vor einem Punkt mit TopNames, dahinter mit HelperNames. Ohne Active
  /// gilt der großzügige Namensvergleich mit allen Namen.</summary>
  TUsesResolution = record
  public const
    cInterfacePart = 1;
    cImplementationPart = 2;
  public
    Active: Boolean;
    /// <summary>Offsets der Bezeichner mit bekannter Deklaration, aufsteigend.</summary>
    Settled: TArray<Integer>;
    /// <summary>uses-Einträge, wie sie dastehen, und je Eintrag die Teile (cInterfacePart, cImplementationPart),
    /// in denen ihn ein aufgelöster Bezeichner oder ein Rumpf einer gerufenen inline-Routine braucht.</summary>
    Units: TArray<string>;
    Masks: TArray<Integer>;
    /// <summary>Steht an AOffset ein Bezeichner mit bekannter Deklaration (binäre Suche in Settled)?</summary>
    function IsSettled(AOffset: Integer): Boolean;
    /// <summary>Teile (cInterfacePart, cImplementationPart), in denen der uses-Eintrag AName gebraucht wird; 0, wenn er
    /// nicht in Units steht.</summary>
    function MaskOf(const AName: string): Integer;
  end;

  /// <summary>Nutzung der uses-Einträge von AText (Token in AInactive zählen nicht); nicht Active, wenn sich der
  /// Text nicht auflösen lässt (Syntaxfehler, kein Index).</summary>
  TUsesResolveFunc = reference to function(const AText: string; const AInactive: TArray<TTextRange>): TUsesResolution;

  /// <summary>Wie TUsesResolveFunc für einen schon übersetzten Baum (ohne zweites Parsen, etwa für /sortuses in
  /// großen Units); der Baum bleibt beim Aufrufer und kommt als Handle (TSyntaxTree.HandleOf).</summary>
  TUsesTreeResolveFunc = reference to function(const ATree: IPascalSyntaxTree;
    const AInactive: TArray<TTextRange>): TUsesResolution;

  /// <summary>Unit-Index genau eines Syntaxbaums, einmal ausgewertet und von allen Resolvern eines Laufs
  /// geteilt (#1322). Gilt nur in einem Thread und nur, solange der Baum lebt: Der Besitzer ruft Clear,
  /// bevor er den Baum freigibt. Den Baum erkennt sie an seinem Handle (TSyntaxTree.HandleOf): Jeder Baum hat
  /// genau einen.</summary>
  ITreeUnits = interface
    ['{64C9DAD4-B538-4A12-93ED-55334C477C28}']
    /// <summary>Gehört die Auswertung zu ATree? Nur dann liefern Extracted und Merged dessen Stand.</summary>
    function Holds(const ATree: IPascalSyntaxTree): Boolean;
    /// <summary>Wie TIndexExtractor.Extract(Baum, AFileName), je Dateiname einmal ausgewertet.</summary>
    function Extracted(const AFileName: string): TUnitIndex;
    /// <summary>Extracted samt der Symbole der Include-Dateien aus AIndex und mit Namenstabelle, wie
    /// TNameResolver sie für Prepare braucht; je Dateiname einmal, solange AIndex derselbe bleibt.</summary>
    function Merged(const AIndex: ISymbolIndex; const AFileName: string): TUnitIndex;
    /// <summary>Vergisst Baum und Auswertungen; danach gehört sie zu keinem Baum mehr.</summary>
    procedure Clear;
  end;

  /// <summary>Alles, was die uses-Aktionen für ein Dokument brauchen.</summary>
  TUsesContext = record
    Info: TUsesUnitInfoFunc;
    Declaring: TUnitsDeclaringFunc;
    /// <summary>Wie Declaring, für dort unbekannte Namen auch Units, die nur im Namensindex der Bibliothek stehen
    /// (#4020). Nur für Vorschläge, die der Benutzer auswählt; nil = Declaring.</summary>
    Suggesting: TUnitsDeclaringFunc;
    /// <summary>Einstellung "usesKeep".</summary>
    Keep: TArray<string>;
    /// <summary>Unit-Namespaces des Projekts (System für SysUtils).</summary>
    Namespaces: TArray<string>;
    /// <summary>Inaktive Zweige, deren uses bei der Prüfung nicht zählen (#621); nil = keine.</summary>
    Inactive: TArray<TTextRange>;
    /// <summary>Namensauflösung für die Datei (#1925); nil = nur Namensvergleich.</summary>
    Resolve: TUsesResolveFunc;
    /// <summary>Wie Resolve für einen schon übersetzten Baum; nil = über Resolve mit dem Text.</summary>
    ResolveTree: TUsesTreeResolveFunc;
    /// <summary>Gruppe nach Fundort der Unit (#2794); nil = nur nach Namespace.</summary>
    GroupOf: TUsesGroupFunc;
    /// <summary>Resolve für AText, sonst eine Nutzung ohne Active.</summary>
    function Resolution(const AText: string; const AInactive: TArray<TTextRange>): TUsesResolution;
  end;

  /// <summary>uses-Umfeld der Datei AUri; False ohne Projekt bzw. Index (#284, #621).</summary>
  TUsesContextProvider = reference to function(const AUri: string; out AContext: TUsesContext): Boolean;
  /// <summary>Einstellungen der Refactorings für AUri.</summary>
  TRefactoringSettingsFunc = reference to function(const AUri: string): TRefactoringSettings;

  /// <summary>Stelle einer Anfrage nach Code-Aktionen in einer Unit, gemeinsam für den Sprachserver (ILspSourceActions)
  /// und Editing (IEditingCodeActions); der Baum geht nur als IPascalSyntaxTree über die Grenze.</summary>
  TCodeActionSite = record
    Uri: string;
    Text: string;
    /// <summary>Baum zu Text; der Aufrufer hält ihn am Leben, solange die Anfrage läuft.</summary>
    Tree: IPascalSyntaxTree;
    Range: TTextRange;
    /// <summary>Index aus dem Umfeld der Prüfregeln; nil ohne.</summary>
    Index: ISymbolIndex;
    Style: TFormatStyle;
    Refactoring: TRefactoringSettings;
    /// <summary>Die Prüfregeln bieten in der Zeile von Range schon „Feld im Destruktor freigeben“ an.</summary>
    RuleFreesField: Boolean;
    /// <summary>Der Client fragt Schnellkorrekturen und Umbauten an (quickfix, refactor.*).</summary>
    WantsEditing: Boolean;
    /// <summary>Der Client fragt ausdrücklich source.removeUnusedImports an (#284).</summary>
    WantsRemoveUnused: Boolean;
  end;

  /// <summary>Methode ohne Gegenstück (#124).</summary>
  TUnmatchedMethod = record
    /// <summary>Typ, ggf. mit umgebendem Typ (TAussen.TInnen).</summary>
    TypeName: string;
    Symbol: TIndexSymbol;
    /// <summary>True: deklariert, aber ohne Rumpf; False: Rumpf ohne Deklaration.</summary>
    Declared: Boolean;
    /// <summary>Kopf ohne ";", z. B. "procedure TFoo.Bar(A: Integer)" beim Rumpf.</summary>
    Header: string;
  end;

  /// <summary>Ein Parameter eines Methodenkopfs (#996).</summary>
  TShapeParameter = record
    /// <summary>const, var, out, constref oder '' (Kleinbuchstaben).</summary>
    Modifier: string;
    Name: string;
    /// <summary>Typ wie geschrieben; '' bei untypisierten Parametern.</summary>
    TypeName: string;
  end;

  /// <summary>Zerlegter Kopf einer Methode (#996).</summary>
  TSignatureShape = record
    /// <summary>procedure, function, constructor, destructor oder operator.</summary>
    Kind: string;
    Parameters: TArray<TShapeParameter>;
    /// <summary>Ergebnistyp wie geschrieben; '' ohne.</summary>
    ResultType: string;
    /// <summary>Aufrufkonvention in Kleinbuchstaben (stdcall, cdecl …); '' ohne Angabe.</summary>
    Convention: string;
    ConventionRange: TTextRange;
    /// <summary>Im Kopf steht bedingte Übersetzung ({$IFDEF} …); welche Parameter gelten, ist offen (#1324).
    /// </summary>
    Conditional: Boolean;
  end;

  /// <summary>Deklaration und Rumpf gleichen Namens, deren Köpfe voneinander abweichen (#996).</summary>
  TSignaturePair = record
    Declaration: TUnmatchedMethod;
    Body: TUnmatchedMethod;
    DeclarationShape: TSignatureShape;
    BodyShape: TSignatureShape;
  end;

implementation

uses
  System.StrUtils;

{ TRefactoringSettings }

/// <summary>Vorgaben der Refactorings von InlineVar bis SuggestConst.</summary>
procedure SetRefactoringBasics(var ASettings: TRefactoringSettings);
begin
  ASettings.InlineVar := True;
  ASettings.ChangeSignature := True;
  ASettings.NewParameterOverload := True;
  ASettings.VirtualOverload := False;
  ASettings.SyncSignatures := True;
  ASettings.ForwardDeclaration := True;
  ASettings.TryFinally := True;
  ASettings.ClassActions := True;
  ASettings.ExplicitType := True;
  ASettings.CompilerFixes := True;
  ASettings.MissingUnit := True;
  ASettings.DisableWarning := True;
  ASettings.DisableWarningReason := True;
  ASettings.Extract := True;
  ASettings.ExtractMethodDuplicates := True;
  ASettings.CompleteCase := True;
  ASettings.ResolveWith := True;
  ASettings.InlineCode := False;
  ASettings.MoveClass := False;
  ASettings.SplitUnit := True;
  ASettings.SplitUnitMaxLines := 0;
  ASettings.UnitRenameFollowUp := False;
  ASettings.CreateMethod := True;
  ASettings.CreateMethodSection := 'private';
  ASettings.CreateMethodCaretInBody := False;
  ASettings.ConstParameters := True;
  ASettings.PropertyFromAccessors := True;
  ASettings.PropertyFromAccessorsPrefixes := ['Get', 'Set', 'Is', 'Has'];
  ASettings.PropertyFromAccessorsReplaceCalls := 'ask';
  ASettings.PropertyFromAccessorsSection := 'accessor';
  ASettings.PropertyFromAccessorsHideAccessors := 'off';
  ASettings.FreeFields := True;
  ASettings.FreeFieldsStyle := 'free';
  ASettings.SuggestConst := False;
end;

/// <summary>Vorgaben der Refactorings ab InvertBoolean.</summary>
procedure SetRefactoringExtras(var ASettings: TRefactoringSettings);
begin
  ASettings.InvertBoolean := True;
  ASettings.InvertBooleanAntonyms := nil;
  ASettings.InvertBooleanFallbackPrefix := 'Not';
  ASettings.InvertBooleanIncludeDfm := True;
  ASettings.IfCase := True;
  ASettings.Conditions := True;
  ASettings.ConditionalExpression := True;
  ASettings.NestedRoutine := True;
  ASettings.PromoteVariable := True;
  ASettings.AnonymousMethod := True;
  ASettings.AnonymousMethodDeferredCapture := 'forward';
  ASettings.MethodKind := True;
  ASettings.MethodKindMarker := True;
  ASettings.MethodKindStatic := True;
  ASettings.OutToResult := True;
  ASettings.TypeAlias := True;
  ASettings.TypeAliasScope := 'unit';
  ASettings.EnumTables := True;
  ASettings.EnumTablesResourceStrings := False;
  ASettings.Overloads := True;
  ASettings.VarBlock := True;
  ASettings.VarBlockMerge := True;
  ASettings.VarBlockSort := 'usage';
  ASettings.ExtractInterface := True;
  ASettings.ExtractSuperclass := True;
  ASettings.ExtractSuperclassTarget := 'sameUnit';
  ASettings.ExtractSuperclassNameSuffix := 'Base';
  ASettings.ExtractSuperclassMethodMode := 'move';
  ASettings.ExtractSuperclassRaiseVisibility := 'protected';
  ASettings.ExtractClass := True;
  ASettings.ChangeType := True;
  ASettings.MoveMember := True;
  ASettings.InlineAccessor := True;
  ASettings.InlineAccessorEqualityCheck := True;
  ASettings.InlineAccessorBulk := True;
  ASettings.InlineAccessorDiagnostic := False;
  ASettings.RaiseVisibility := True;
  ASettings.SafeDelete := True;
  ASettings.SafeDeletePreviewWhenUnused := False;
  ASettings.SafeDeleteCascade := 'ask';
  ASettings.SafeDeleteIncludeOverrides := 'ask';
end;

class function TRefactoringSettings.Default: TRefactoringSettings;
begin
  SetRefactoringBasics(Result);
  SetRefactoringExtras(Result);
end;

{ TClassCompletionSettings }

class function TClassCompletionSettings.Default: TClassCompletionSettings;
begin
  Result.TypeComment := 'brace';
  Result.BodyStubs := True;
  Result.LifecycleFirst := True;
  Result.BlankLines := True;
end;

{ TUsesContext }

function TUsesContext.Resolution(const AText: string; const AInactive: TArray<TTextRange>): TUsesResolution;
begin
  if Assigned(Resolve) then
  begin
    Result := Resolve(AText, AInactive);
  end
  else
  begin
    Result := Default(TUsesResolution);
  end;
end;

{ TUsesResolution }

function TUsesResolution.IsSettled(AOffset: Integer): Boolean;
var
  mLow, mHigh, mMiddle: Integer;
begin
  mLow := 0;
  mHigh := High(Settled);
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if Settled[mMiddle] = AOffset then
    begin
      Exit(True);
    end;
    if Settled[mMiddle] < AOffset then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle - 1;
    end;
  end;
  Result := False;
end;

function TUsesResolution.MaskOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  mIndex := IndexText(AName, Units);
  if mIndex < 0 then
  begin
    Exit(0);
  end;
  Result := Masks[mIndex];
end;

end.
