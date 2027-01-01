/// <summary>Was der MCP-Dienst vom Host braucht: Arbeitsbereich, Adapter der Werkzeuge und Rückrufe.</summary>
/// <remarks>
/// Die Shell füllt TMcpHost und gibt es beim Anlegen des Dienstes mit (Mcp.Providers.Service). Mcp kennt weder den
/// Kern des Servers noch andere Features.</remarks>
unit Mcp.Contract.Host;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Outgoing,
  Mcp.Contract.AffectedTests,
  Mcp.Contract.BoundaryCases,
  Mcp.Contract.BreakingChange,
  Mcp.Contract.BreakingCommit,
  Mcp.Contract.BulkFix,
  Mcp.Contract.CheckCi,
  Mcp.Contract.CommitMessage,
  Mcp.Contract.CompilerFixes,
  Mcp.Contract.Conventions,
  Mcp.Contract.Corpus,
  Mcp.Contract.CoverageMeasure,
  Mcp.Contract.DeadCode,
  Mcp.Contract.Extract,
  Mcp.Contract.Formatting,
  Mcp.Contract.MergeRisks,
  Mcp.Contract.Process,
  Mcp.Contract.Refactor,
  Mcp.Contract.RuleDocs,
  Mcp.Contract.Sbom,
  Mcp.Contract.TestStates,
  Mcp.Contract.TextChecks,
  Mcp.Contract.UnitDependencies,
  Mcp.Contract.Vcs,
  Mcp.Contract.Workspace;

type
  /// <summary>Was die Werkzeuge an Adaptern brauchen; die Shell erzeugt sie.</summary>
  TMcpHostAdapters = record
    /// <summary>Neuer Prozess für Testläufe (run_tests).</summary>
    NewProcess: TFunc<ICompilerProcess>;
    /// <summary>Prozesse und Ordnersignale des Servers (laufende IDEs, Antworten des Plugins, get_server_status).
    /// </summary>
    Process: IMcpProcessHost;
    /// <summary>Änderungen, Hotspots und Verlauf aus Git oder SVN.</summary>
    Vcs: IMcpVcs;
    /// <summary>Betroffene Tests (get_affected_tests); nil, wenn die Adapter ohne Arbeitsbereich entstanden sind.
    /// </summary>
    AffectedTests: IMcpAffectedTests;
    /// <summary>Abhängigkeiten einer Unit im Uses-Graphen der Gruppe (get_unit_dependencies, #64); nil wie
    /// AffectedTests.</summary>
    UnitDependencies: IMcpUnitDependencies;
    /// <summary>Vorschlag einer Commit-Nachricht (suggest_commit_message, #2587); nil, wenn die Adapter ohne
    /// Arbeitsbereich entstanden sind.</summary>
    CommitMessage: IMcpCommitMessage;
    /// <summary>Stückliste (get_sbom, #3613); nil, wenn die Adapter ohne Arbeitsbereich entstanden sind.</summary>
    Sbom: IMcpSbom;
    /// <summary>CI-Prüfungen der Plugin-Packages lokal (check_ci, #3854).</summary>
    CheckCi: IMcpCheckCi;
    /// <summary>Regelqualität an fremden Projekten im Hintergrund messen (run_corpus, #3857).</summary>
    Corpus: IMcpCorpus;
    /// <summary>Verursachenden Commit eines roten Tests suchen (find_breaking_commit, #3932).</summary>
    BreakingCommits: IMcpBreakingCommits;
    /// <summary>Suche unter den lokalen Änderungen (#4003).</summary>
    BreakingChanges: IMcpBreakingChanges;
    /// <summary>Bau mit dem Kommandozeilen-Compiler für die Stände von find_breaking_commit (#3932); nil, wenn die
    /// Adapter ohne Gruppe entstanden sind.</summary>
    CommandLineBuilds: IMcpCommandLineBuilds;
    /// <summary>Fehler erst nach dem Zusammenführen zweier Branches (get_merge_risks, #3637).</summary>
    MergeRisks: IMcpMergeRisks;
    /// <summary>Teilmessung der Testabdeckung im Hintergrund (measure_test_coverage, #4052).</summary>
    CoverageMeasure: IMcpCoverageMeasure;
    /// <summary>Git-Verzeichnis des Ordners ('' ohne Git).</summary>
    GitDir: TFunc<string, string>;
    /// <summary>Sichere Korrekturen zu Compilermeldungen (explain_compiler_message).</summary>
    CompilerFixes: IMcpCompilerFixes;
    /// <summary>Projektkonventionen (atlas://conventions).</summary>
    Conventions: IMcpConventions;
    /// <summary>Auftrag zu einem Befund (explain_finding).</summary>
    FindingPrompts: IMcpFindingPrompts;
    /// <summary>Prüfung von Texten mit den eingebauten Regeln, dem Projekt und den Symbolen der Gruppe
    /// (get_diagnostics, hook_check, check_code, apply_code_action, explain_finding, Änderungen); nil, wenn die
    /// Adapter ohne Gruppe entstanden sind.</summary>
    TextChecks: IMcpTextChecks;
    /// <summary>Neuer Lauf von find_unused_code mit Index, Projekten und Namensräumen der Gruppe; nil, wenn die
    /// Adapter ohne Gruppe entstanden sind.</summary>
    DeadCode: TMcpDeadCodeFunc;
    /// <summary>Regelkatalog zum Nachschlagen (search_atlas_docs, explain_compiler_message).</summary>
    RuleDocs: IMcpRuleDocs;
    /// <summary>Grenzfälle einer Routine (suggest_test_cases).</summary>
    BoundaryCases: IMcpBoundaryCases;
    /// <summary>Regeln, die bei fehlenden uses-Units schweigen oder nur teilweise prüfen (#2993,
    /// get_index_coverage); nil = ohne Angabe der Folgen.</summary>
    IndexRules: TFunc<TArray<TIndexDependentRule>>;
    /// <summary>„Methode extrahieren“ (extract_method, #2054); nil, wenn die Adapter ohne Gruppe entstanden sind.
    /// </summary>
    Extract: IMcpExtract;
    /// <summary>Formatierer (format_code, #1358); nil wie Extract.</summary>
    Formatting: IMcpFormatting;
    /// <summary>Sammelkorrektur (fix_findings, #1352); nil wie Extract.</summary>
    BulkFix: IMcpBulkFix;
    /// <summary>Umbauten des Servers (refactor, #2150; split_unit); nil = die Werkzeuge melden, dass sie fehlen.
    /// </summary>
    Refactor: IMcpRefactorHost;
  end;

  /// <summary>Läuft vor jedem Aufruf des Werkzeugs AName ('' = Prompt oder Ressource), etwa um auf das Laden zu warten;
  /// AWantsProgress: Der Client will Fortschritt hören und rechnet mit einem langen Aufruf. Ablehnen mit EMcpToolError.
  /// </summary>
  TMcpBeforeToolCall = reference to procedure(const AName: string; AWantsProgress: Boolean);

  /// <summary>Umgebung des MCP-Dienstes; nicht gesetzte Rückrufe entfallen.</summary>
  TMcpHost = record
    /// <summary>Name des Servers für initialize.</summary>
    Name: string;
    /// <summary>Version des Servers für initialize.</summary>
    Version: string;
    /// <summary>Arbeitsordner, wie ihn der Aufrufer nennt.</summary>
    Root: string;
    /// <summary>Arbeitsbereich des Servers über alle Projekte der Gruppe.</summary>
    Workspace: IMcpWorkspace;
    Adapters: TMcpHostAdapters;
    /// <summary>Löst Verknüpfungen in einem Pfad auf (Pfadregeln, #99); nil = Pfade gelten wie genannt.</summary>
    Canonicalize: TFunc<string, string>;
    /// <summary>Eingeschränkter Modus (#186): nur lesende Werkzeuge.</summary>
    Restricted: Boolean;
    /// <summary>Protokoll der schreibenden Aufrufe (#99).</summary>
    Audit: TProc<string>;
    BeforeToolCall: TMcpBeforeToolCall;
    /// <summary>Ist alles bereit, was das Werkzeug braucht? '' = ja, sonst der Grund als Fehler des Aufrufs.</summary>
    ToolReady: TFunc<string, string>;
    /// <summary>Abgeschaltete Werkzeuge, bei jedem Aufruf neu gelesen.</summary>
    DisabledTools: TFunc<TArray<string>>;
    /// <summary>Eigene Anfragen an den Client (elicitation/create, #2620); nil = keine.</summary>
    Outgoing: IJsonRpcOutgoing;
    /// <summary>Name des Clients aus initialize (clientInfo.name, #1883).</summary>
    ClientInfo: TProc<string>;
  end;

implementation

end.
