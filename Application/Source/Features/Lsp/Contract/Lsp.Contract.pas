/// <summary>Vertrag des Features Lsp: Konstanten des Language Server Protocol über JSON-RPC 2.0 hinaus und die
/// Schnittstellen, über die der Host Dienste beisteuert.</summary>
/// <remarks>
/// Contract des Hosted-Features Lsp: Konstanten des Language Server Protocol,
/// die über JSON-RPC 2.0 hinausgehen.</remarks>
unit Lsp.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.JSON,
  Atlas.Common.Diagnostics.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Completion.Contract;

type
  /// <summary>Zusätzliche Fehlercodes des Language Server Protocol.</summary>
  TLspErrorCode = record
  public const
    cServerNotInitialized = -32002;
    cServerCancelled = -32802;
  end;

  /// <summary>Werte für die Capability textDocumentSync.</summary>
  TLspTextDocumentSyncKind = record
  public const
    cIncremental = 2;
  end;

  /// <summary>Befehle des Servers zu Formulardateien, die Code-Aktionen auslösen.</summary>
  TLspFormCommand = record
  public const
    /// <summary>Binäre Formulare in Text umwandeln; Argument die URI, ohne Argument alle im Projekt.</summary>
    cConvertBinary = 'atlas.server.convertBinaryForms';
  end;

  /// <summary>Methodennamen des Lebenszyklus.</summary>
  TLspLifecycleMethod = record
  public const
    cInitializeRequest = 'initialize';
    cInitializedNotification = 'initialized';
    cShutdownRequest = 'shutdown';
    cExitNotification = 'exit';
  end;

  /// <summary>Methodennamen der Dokumentsynchronisation.</summary>
  TLspTextDocumentMethod = record
  public const
    cDidOpen = 'textDocument/didOpen';
    cDidChange = 'textDocument/didChange';
    cDidSave = 'textDocument/didSave';
    cDidClose = 'textDocument/didClose';
    cPublishDiagnostics = 'textDocument/publishDiagnostics';
  end;

  /// <summary>Werte für DiagnosticSeverity.</summary>
  TLspDiagnosticSeverity = record
  public const
    cError = 1;
    cWarning = 2;
    cInformation = 3;
    cHint = 4;
  end;

  /// <summary>Werte für SymbolKind des LSP (Auswahl).</summary>
  TLspSymbolKind = record
  public const
    cModule = 2;
    cNamespace = 3;
    cClass_ = 5;
    cMethod = 6;
    cProperty_ = 7;
    cField = 8;
    cConstructor_ = 9;
    cEnum = 10;
    cInterface_ = 11;
    cFunction_ = 12;
    cVariable = 13;
    cConstant = 14;
    cObject_ = 19;
    cEnumMember = 22;
    cStruct = 23;
    cEvent = 24;
    cTypeParameter = 26;
  end;

  /// <summary>Zustand des Servers im Lebenszyklus.</summary>
  TLspServerState = (
    /// <summary>Wartet auf initialize.</summary>
    Uninitialized,
    /// <summary>initialize beantwortet, bearbeitet Anfragen.</summary>
    Running,
    /// <summary>shutdown beantwortet, wartet auf exit.</summary>
    ShuttingDown,
    /// <summary>exit empfangen.</summary>
    Exited);

  /// <summary>Liefert die Capabilities für die Antwort auf initialize; der Aufrufer übernimmt das Objekt.</summary>
  TLspCapabilitiesFactory = reference to function: TJSONObject;

  /// <summary>Vererbungstiefe der Klassen einer Datei (#980) für Code Lens und atlas.server.metrics; der Host
  /// rechnet sie wie die Regel metric-inheritance-depth.</summary>
  ILspInheritanceDepths = interface
    ['{2E6CB6E2-A65B-416D-BB3B-154AA0138F25}']
    /// <summary>Je Klasse mit eigenen Vorfahren ein Eintrag; AIndex nil = nur die Datei.</summary>
    function Depths(const AFileName, AText: string; const AIndex: ISymbolIndex): TArray<TStructureMetrics>;
  end;

  /// <summary>Angaben des Regelkatalogs zu einer Regel für data eines Befunds (#909, #1024).</summary>
  TLspRuleFacts = record
    Category: string;
    Group: string;
    /// <summary>Compilermeldungen, die die Regel vorwegnimmt; leer ohne.</summary>
    CompilerCodes: TArray<string>;
  end;

  /// <summary>Regelkatalog für Befunde und Vervollständigung des Sprachservers; der Host fragt die Prüfregeln.
  /// </summary>
  ILspRuleCatalog = interface
    ['{8B3E5C17-A9D2-4F60-8E4B-C1D7F2A96B35}']
    /// <summary>Kennungen aller eingebauten Regeln (/ignore, #293).</summary>
    function RuleIds: TArray<string>;
    /// <summary>Angaben zu ARuleId; False, wenn der Katalog die Regel nicht kennt.</summary>
    function TryDescribe(const ARuleId: string; out AFacts: TLspRuleFacts): Boolean;
    /// <summary>Hilfeseite zu ARuleId (codeDescription.href).</summary>
    function HelpUri(const ARuleId: string): string;
    /// <summary>Befund durchgestrichen zeigen (DiagnosticTag.Deprecated, #38, #1018)?</summary>
    function StruckThrough(const AFinding: TRuleFinding): Boolean;
  end;

  /// <summary>Prüfregeln für ein Dokument der Diagnose (textDocument/publishDiagnostics und Pull); der Host baut
  /// das Umfeld der Regeln. Läuft im Hintergrund-Thread.</summary>
  ILspDocumentRules = interface
    ['{F2D4E2D7-65DE-4E71-A07C-012689A3199D}']
    /// <summary>Syntaxfehler im Baum von ADocument unter ADefines (gemeinsamer Zwischenspeicher, #845) als Treffer
    /// der Regel syntax (#1022): Schweregrad und Gruppe aus der Konfiguration, ohne Umfeld Fehler.</summary>
    function SyntaxFindings(const ADocument: ITextDocument; const ADefines: TArray<string>): TArray<TRuleFinding>;
    /// <summary>Sprachmerkmale, die ADelphiVersion noch nicht kennt, als Treffer der Regel language-feature
    /// (#109, #1126); nicht in AInactive.</summary>
    function LanguageFeatureFindings(const ADocument: ITextDocument; const ADefines: TArray<string>;
      const ADelphiVersion: string; const AInactive: TArray<TTextRange>): TArray<TRuleFinding>;
    /// <summary>Treffer der Prüfregeln ohne die bekannten der Baseline (#97), über den gemeinsamen Speicher der
    /// Treffer; leer ohne Regeln. Abbruch zwischen den Regeln mit ERuleCheckCancelled. AInterim (nil = ohne) bekommt
    /// vorher die Treffer der Regeln, die nur diese Datei lesen (zweite Stufe beim Tippen).</summary>
    function RuleFindings(const ADocument: ITextDocument; const ADefines: TArray<string>;
      const AInterim: TRuleInterim): TArray<TRuleFinding>;
    /// <summary>Zeigt der Editor ungenutzte uses (Regel unused-uses, #1135)? Ohne Umfeld ja.</summary>
    function UnusedUsesShown: Boolean;
    /// <summary>Zeigt der Editor „nur in der implementation gebraucht“ (uses-only-in-implementation, #1136)? Ohne
    /// Umfeld ja.</summary>
    function OnlyImplementationShown: Boolean;
    /// <summary>Regelkatalog für die Anzeige der Treffer; nil ohne.</summary>
    function Catalog: ILspRuleCatalog;
  end;

  /// <summary>Prüfregeln der Diagnose je Dokument; ohne Anbieter meldet die Diagnose keine Treffer.</summary>
  ILspRuleDiagnostics = interface
    ['{7B7B6495-22F6-4A8E-BCF0-8164981D7119}']
    /// <summary>Prüfung für AUri; ACancelled (nil = nie) bricht zwischen den Regeln ab. Nie nil.</summary>
    function ForDocument(const AUri: string; const ACancelled: TRuleCancelled): ILspDocumentRules;
  end;

  /// <summary>Prüfregeln für ein Dokument der Code-Aktionen (textDocument/codeAction, #42, #182); der Host baut das
  /// Umfeld der Regeln. Der Baum ist der gemeinsame der Datei.</summary>
  ILspDocumentRuleActions = interface
    ['{E3A9C5D1-7B24-4C8F-A6E0-1F9B3D7C2A58}']
    /// <summary>Syntaxfehler mit ihrer Korrektur (#1022); ohne Umfeld mit den Vorgaben.</summary>
    function SyntaxFindings(const ADocument: ITextDocument): TArray<TRuleFinding>;
    /// <summary>Treffer der Prüfregeln aus dem gemeinsamen Speicher, sonst selbst gerechnet; Ende des Wartens mit
    /// ERuleCheckCancelled.</summary>
    function SharedRuleFindings(const ADocument: ITextDocument): TArray<TRuleFinding>;
    /// <summary>Treffer nur aus dem gemeinsamen Speicher, ohne eigenen Lauf; False ohne.</summary>
    function CachedRuleFindings(const ADocument: ITextDocument; out AFindings: TArray<TRuleFinding>): Boolean;
    /// <summary>Korrekturen und Unterdrückungen in ARange, mit ATryFinally auch try/finally.</summary>
    function Fixes(const AFindings: TArray<TRuleFinding>; const ADocument: ITextDocument; const ARange: TTextRange;
      const AStyle: TFormatStyle; ATryFinally: Boolean): TArray<TCodeAction>;
    /// <summary>Alle sicheren Korrekturen in einer Aktion; False ohne.</summary>
    function FixAll(const AFindings: TArray<TRuleFinding>; out AAction: TCodeAction): Boolean;
    /// <summary>Überblick über die Datei (#2571): wie viele der angezeigten Treffer (ohne die der Baseline) FixAll
    /// korrigiert und wie viele die Baseline abzieht. False, solange die Treffer des Texts nicht vorliegen.
    /// </summary>
    function UnitSummary(const ADocument: ITextDocument; out AFixable, ABaselined: Integer): Boolean;
    /// <summary>Befund als Auftrag für KI-Assistenten (#158, #2570).</summary>
    function Prompt(const AFinding: TRuleFinding; const AFileName, AText: string): string;
    /// <summary>Index des Umfelds; nil ohne.</summary>
    function Index: ISymbolIndex;
  end;

  /// <summary>Code-Aktionen, die nicht aus Prüfregeln kommen (Klasse, Anweisung, uses, Deklarationen, #42); der
  /// Host steuert sie bei. Die Gruppen stehen in der Reihenfolge der Antwort auf textDocument/codeAction.</summary>
  ILspSourceActions = interface
    ['{60AF43CB-300A-4E2C-9BAE-898C0F82BBB1}']
    /// <summary>Klassen-Aktionen (Getter/Setter/Feld, Interface-Methoden, Überschreiben) und Felder im Destruktor
    /// freigeben, je nach ASite.Refactoring.</summary>
    function Structure(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <summary>Fehlende Methodenrümpfe am Anfang von ASite.Range (#1834) als eine Aktion in AAction; False, wenn
    /// keiner fehlt.</summary>
    function MissingBodies(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    /// <summary>Aktionen an Anweisungen: Zuweisung tauschen und Aktionen an String-Literalen (#312).</summary>
    function Statements(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <summary>uses-Aktionen (#284, #621): fehlende Unit ergänzen, Eintrag verschieben oder entfernen.</summary>
    function UsesActions(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <summary>Aktionen an Deklarationen: Dokumentationskommentar anlegen (#88) und Klassenmitglieder ordnen
    /// (#89).</summary>
    function Declarations(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <summary>source.organizeImports (#182) in AAction; False, wenn es nichts aufzuräumen gibt.</summary>
    function OrganizeImports(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    /// <summary>Anlege-Aktionen für einen unbekannten Namen (#3566); sie stehen vor allen anderen.</summary>
    function Unknowns(const ASite: TCodeActionSite): TArray<TCodeAction>;
  end;

  /// <summary>Prüfregeln der Code-Aktionen je Dokument; ohne Anbieter gibt es keine Aktionen zu Treffern.</summary>
  ILspRuleActions = interface
    ['{4D8B2F6A-C1E7-4A39-B05D-9E3C7A1F6B24}']
    /// <summary>Aktionen für AUri; ACancelled (nil = nie) beendet das Warten auf einen fremden Lauf. Nie nil.
    /// </summary>
    function ForDocument(const AUri: string; const ACancelled: TRuleCancelled): ILspDocumentRuleActions;
  end;

  /// <summary>Antwort von atlas.server.ownership (#1877); der Host fragt die Prüfregeln.</summary>
  ILspOwnershipReport = interface
    ['{08AF5196-3412-4413-90D5-C220EA8A7A51}']
    /// <summary>{ uri, sites: [...] } zu AUri; der Aufrufer übernimmt das Objekt.</summary>
    function Report(const AUri: string): TJSONObject;
  end;

  /// <summary>Angewendete Korrekturen einer Regel in einer Datei (atlas.server.fixFindings).</summary>
  TLspBulkFixCount = record
    RuleId: string;
    Count: Integer;
  end;

  /// <summary>Andere Datei, die die Korrekturen einer Datei mit ändern (.dproj zur .dpr).</summary>
  TLspBulkFixOther = record
    FileName: string;
    OldText: string;
    NewText: string;
  end;

  /// <summary>Ergebnis der Sammelkorrektur für eine Datei.</summary>
  TLspBulkFixFile = record
    FileName: string;
    OldText: string;
    NewText: string;
    /// <summary>Text geändert und nicht verworfen.</summary>
    Changed: Boolean;
    /// <summary>Verworfen, weil neue Syntaxfehler entstanden wären.</summary>
    Rejected: Boolean;
    /// <summary>Regeln, deren Korrekturen einander aufheben (#2612); '' ohne Kreis.</summary>
    Cycle: string;
    FixCount: Integer;
    Applied: TArray<TLspBulkFixCount>;
    /// <summary>Vereinigter Diff, danach die anderen Dateien; leer ohne Änderung.</summary>
    Diff: string;
    /// <summary>Geänderte andere Dateien; ihre Änderungen gehören in dasselbe Edit.</summary>
    Others: TArray<TLspBulkFixOther>;
  end;

  TLspBulkFixRun = record
    Files: TArray<TLspBulkFixFile>;
    /// <summary>Zusammenfassung der Vorschau wie auf stderr des Linters.</summary>
    Summary: string;
  end;

  /// <summary>Sammelkorrektur für atlas.server.fixFindings (#1352); der Host fragt die Prüfregeln. Schreibt nichts.
  /// </summary>
  ILspBulkFix = interface
    ['{F55A58A4-D3AF-41C2-8A74-75A9F7344D16}']
    /// <summary>Korrigiert AFileNames mit AFixRules ("all" = alle) ab AMinConfidence ('' = fix.minConfidence der
    /// Datei); False mit Grund in AError. Nicht lesbare Dateien fehlen im Ergebnis. AIgnoreBaseline (#2606): Auch die
    /// Treffer, die die Baseline ausblendet, werden korrigiert.</summary>
    function Run(const AFileNames: TArray<string>; const AFixRules: TArray<string>; const AMinConfidence: string;
      AIgnoreBaseline: Boolean; out ARun: TLspBulkFixRun; out AError: string): Boolean;
  end;

  /// <summary>Stelle eines Treffers im Probelauf einer Regel (atlas.server.rulePreview, #2602).</summary>
  TLspRulePreviewSample = record
    FileName: string;
    Range: TTextRange;
    Message: string;
  end;

  /// <summary>Probelauf einer Regel über eine Datei: Treffer unter den bisherigen und den überlagerten
  /// Einstellungen, die Zähler dazu und die ersten Stellen.</summary>
  TLspRulePreviewFile = record
    /// <summary>Text gelesen und Umfeld vorhanden; sonst alle Zähler 0.</summary>
    Checked: Boolean;
    Before: Integer;
    After: Integer;
    Fixable: Integer;
    InTests: Integer;
    InBaseline: Integer;
    Samples: TArray<TLspRulePreviewSample>;
  end;

  /// <summary>Treffer einer Regel unter überlagerten Einstellungen mit Text und relativem Pfad (atlas.baselineRule).
  /// </summary>
  TLspRuleOverlayFindings = record
    Checked: Boolean;
    RelativePath: string;
    Text: string;
    Findings: TArray<TRuleFinding>;
  end;

  /// <summary>Probelauf einer Regel für atlas.server.rulePreview und atlas.baselineRule (#2602); der Host fragt die
  /// Prüfregeln. Schreibt nichts und ändert die Einstellungen des Servers nicht.</summary>
  ILspRulePreview = interface
    ['{A4D3E2F1-6B57-4C08-9E1A-2D7F0B8C5E64}']
    /// <summary>Probelauf von ARuleId über AFileName mit dem Eintrag AEntryJson (Schweregrad oder Objekt wie unter
    /// "rules"; '' = Eintrag entfernt). False mit Grund in AError bei unbekannter Regel oder unbrauchbarem Eintrag.
    /// </summary>
    function Preview(const AFileName, ARuleId, AEntryJson: string; out AFile: TLspRulePreviewFile;
      out AError: string): Boolean;
    /// <summary>Treffer der Regel in AFileName unter dem Eintrag, für die Baseline einer einzelnen Regel.</summary>
    function Findings(const AFileName, ARuleId, AEntryJson: string; out AResult: TLspRuleOverlayFindings;
      out AError: string): Boolean;
  end;

  /// <summary>Vorschlag für eine Regel aus dem Code an einer Stelle (#2609, atlas.server.ruleExample). Kind: none,
  /// symbol (forbidden-symbol) oder uses (forbidden-uses).</summary>
  TLspRuleExampleSuggestion = record
    Kind: string;
    /// <summary>Symbol: voll qualifizierter Name; uses: Name der Unit.</summary>
    Name: string;
    /// <summary>Name wie im Code geschrieben.</summary>
    Written: string;
    /// <summary>routine, type, constant, field, property, enumValue; '' = jede Art.</summary>
    SymbolKind: string;
    /// <summary>Literal oder nil als erstes Argument des Aufrufs; '' ohne.</summary>
    FirstArgument: string;
    Overloads: Integer;
    DeclaringUnit: string;
  end;

  /// <summary>Vorschlag einer Regel aus dem Code für atlas.server.ruleExample (#2609); der Host fragt die Prüfregeln.
  /// </summary>
  ILspRuleExample = interface
    ['{B7E4A190-5D2C-4F83-A16B-83C0D9E52F71}']
    /// <summary>Vorschlag für Zeile und Zeichen (ab 0) in AFileName; False (Kind none) ohne.</summary>
    function Suggest(const AFileName: string; ALine, ACharacter: Integer;
      out ASuggestion: TLspRuleExampleSuggestion): Boolean;
  end;

  /// <summary>Text von atlas.server.findingsPrompt (#2570); der Host fragt die Prüfregeln.</summary>
  ILspFindingsPrompt = interface
    ['{E37C5400-D146-4F02-A9CD-7215525CC752}']
    /// <summary>Markdown zu AItems, höchstens ALimit Befunde ausführlich.</summary>
    function Markdown(const AItems: TArray<TFindingPromptItem>; ALimit: Integer): string;
    /// <summary>Höchstzahl, wenn die Argumente keine nennen.</summary>
    function DefaultLimit: Integer;
  end;

  /// <summary>Anfrage an atlas.server.minimalCase (#2604): zu einem Befund (RuleId) oder einer Compilermeldung (Code,
  /// #3933).</summary>
  TLspMinimalCaseRequest = record
    FileName: string;
    RuleId: string;
    /// <summary>Nummer der Compilermeldung; gilt nur ohne RuleId.</summary>
    Code: string;
    /// <summary>Quellzeile an Line bei der Meldung; findet die Stelle nach einer Änderung wieder. '' ohne.</summary>
    Snippet: string;
    Line: Integer;
    Character: Integer;
    Neutralize: Boolean;
  end;

  /// <summary>Antwort von atlas.server.minimalCase: der Minimalfall und was mit ihm geschah.</summary>
  TLspMinimalCaseAnswer = record
    Text: string;
    FiresStill: Boolean;
    Reduced: Boolean;
    Applied: TArray<string>;
    Kept: TArray<string>;
    Checks: Integer;
    OriginalLines: Integer;
    Lines: Integer;
    FindingLine: Integer;
    FindingMessage: string;
    Routine: string;
  end;

  /// <summary>Minimalfall zu einem Befund (#2604); der Host fragt die Prüfregeln.</summary>
  ILspMinimalCase = interface
    ['{A5464B7C-2609-4768-BAEF-2FFFBF305E32}']
    /// <summary>Baut den Fall; False mit Grund in AError.</summary>
    function Build(const ARequest: TLspMinimalCaseRequest; out AAnswer: TLspMinimalCaseAnswer;
      out AError: string): Boolean;
  end;

  /// <summary>Anfrage an atlas.server.runtimeFiles (#573).</summary>
  TLspRuntimeFilesRequest = record
    /// <summary>.dproj, .groupproj oder Ordner.</summary>
    Project: string;
    /// <summary>'' = Release.</summary>
    Config: string;
    /// <summary>'' = Win32.</summary>
    Platform: string;
  end;

  /// <summary>Anfrage an atlas.server.exeSize (#559).</summary>
  TLspExeSizeRequest = record
    /// <summary>.dproj, .groupproj oder Ordner.</summary>
    Project: string;
    /// <summary>'' = Release.</summary>
    Config: string;
    /// <summary>'' = Win32.</summary>
    Platform: string;
    /// <summary>Schwelle in Bytes für kleine Units; unter 0 die Vorgabe.</summary>
    Threshold: Int64;
  end;

  /// <summary>Größe der exe nach Units aus der Map-Datei (#559); der Host wertet das Projekt aus.</summary>
  ILspExeSize = interface
    ['{5E0A9C71-3B42-4D68-A1F7-C92D40E8B635}']
    /// <summary>Wertet die Map-Datei aus; AJson ist die Antwort des Befehls. False mit Grund in AError.</summary>
    function Run(const ARequest: TLspExeSizeRequest; out AJson, AError: string): Boolean;
  end;

  /// <summary>Laufzeitdateien eines Projekts mit Fundort auf diesem Rechner (#573); der Host wertet das Projekt aus.
  /// </summary>
  ILspRuntimeFiles = interface
    ['{2997644F-787E-41D5-B182-BF35EEAC39B6}']
    /// <summary>Ermittelt die Dateien; AJson ist die Antwort des Befehls. False mit Grund in AError.</summary>
    function Run(const ARequest: TLspRuntimeFilesRequest; out AJson, AError: string): Boolean;
  end;

  /// <summary>Typen der laufenden IDE (atlas/ideTypes); threadsicher. Ohne Plugin leer.</summary>
  ILspIdeTypes = interface
    ['{9EEBF436-AD07-4D64-B8AB-436A346A4F28}']
    /// <summary>Units, in denen die IDE den Typ ATypeName kennt (ohne Beachtung der Groß-/Kleinschreibung).</summary>
    function UnitsOf(const ATypeName: string): TArray<string>;
    /// <summary>Alle Typen mit Unit, in der Reihenfolge der Meldung.</summary>
    function Entries: TArray<TIdeTypeEntry>;
  end;

  /// <summary>Typen der laufenden IDE mit ihrem Stand: Die Meldung atlas/ideTypes ersetzt ihn, der Host fragt nach
  /// einem Kurztext.</summary>
  ILspIdeTypeCatalog = interface(ILspIdeTypes)
    ['{3C0C7E0B-52F4-4C55-9B3B-7E0F6B1D94A2}']
    /// <summary>Ersetzt den Stand durch die Einträge aus AParams (atlas/ideTypes); Einträge ohne Unit oder Namen,
    /// generische Instanzen (mit &lt;) und Namen mit Punkt entfallen. Ergebnis: Zahl der Typen.</summary>
    function Replace(const AParams: TJSONValue): Integer;
    /// <summary>Hash über alle Typen, unabhängig von der Reihenfolge der Meldung; '' ohne Typen (Laufschlüssel des
    /// Befund-Caches, #3957).</summary>
    function Fingerprint: string;
  end;

  /// <summary>Wartet, bis die Prüfung der offenen Datei fertig ist (begrenzt, mit Abbruch der Anfrage).</summary>
  TLspAwaitBackground = reference to procedure(const ACancellation: IJsonRpcCancellationToken);

  /// <summary>Projekt und Dateien für die Suche; die Shell liest geöffnete Dokumente vor der Platte.</summary>
  ILeakCandidateFiles = interface
    ['{4C1E7B52-8D3A-4F6E-9B21-6A0D5E3C7F14}']
    /// <summary>Hauptquelltext und Quelldateien des Projekts hinter AUri; False mit AReason ohne Projekt.</summary>
    function ProjectOf(const AUri: string; out AMainSource: string; out AFiles: TArray<string>;
      out AReason: string): Boolean;
    /// <summary>Text von AFileName, geöffnete Dokumente im Stand des Editors vor der Platte; False, wenn die Datei
    /// nicht lesbar ist.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
  end;

  /// <summary>Dateien zum Bericht; die Komposition kennt Projekt und Arbeitsbereich.</summary>
  IRuntimeReportFiles = interface
    ['{8B2F6C41-3E7D-4A95-B1C8-5D0E9F27A6C3}']
    /// <summary>EXE des Projekts hinter AUri (ihre Map gilt, wenn der Aufruf weder Map noch EXE nennt); '' ohne
    /// Projekt oder Ausgabeordner.</summary>
    function ExecutableOf(const AUri: string): string;
    /// <summary>Datei im Projekt hinter AUri zu Unit bzw. Dateiname; '' außerhalb.</summary>
    function UnitFileOf(const AUri: string): TReportUnitFileFunc;
  end;

implementation

end.
