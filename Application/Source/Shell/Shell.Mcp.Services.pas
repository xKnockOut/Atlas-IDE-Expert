/// <summary>MCP-Modus: Dienste hinter den Werkzeugen.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48), was der MCP-Dienst vom Server braucht: Projektgruppe mit Symbolindex,
/// Arbeitsbereich und Adapter der Werkzeuge. Jeder Baustein in eigener Routine, damit die anonymen Methoden nur ihre
/// Parameter einfangen; die Werkzeuge selbst legt Mcp an (Mcp.Providers.Service).</remarks>
unit Shell.Mcp.Services;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Core.Workspace,
  Core.WorkspaceGroup,
  Mcp.Contract.Workspace,
  Mcp.Contract.Host,
  Atlas.Common.Semantics.Impact;

type
  /// <summary>Alle Dienste eines MCP-Laufs; Free gibt sie in umgekehrter Reihenfolge frei.</summary>
  TMcpServices = record
    Root: string;
    Index: ISymbolIndex;
    Store: IDocumentStore;
    /// <summary>Hauptprojekt und übrige Projekte der Gruppe in einem Index (Plugin-Units hinter dem Testprojekt).
    /// </summary>
    Group: TCoreWorkspaceGroup;
    /// <summary>Group für die MCP-Werkzeuge (Adapters.Mcp.Workspace).</summary>
    McpWorkspace: IMcpWorkspace;
    /// <summary>Legt Index, Gruppe und Dienste für den Ordner ARoot an; noch ohne Laden.</summary>
    class function Create(const ARoot: string; const ALogger: ILogger): TMcpServices; static;
    /// <summary>Gibt die Werkzeuge und Dienste frei.</summary>
    procedure Free;
    /// <summary>Arbeitsbereich des Hauptprojekts.</summary>
    function Workspace: TCoreWorkspace;
    /// <summary>Alle Dateien der Gruppe (für Werkzeuge, die erst beim Aufruf lesen).</summary>
    function AllFiles: TFunc<TArray<string>>;
    /// <summary>Optionen der Auswirkungsanalyse (#1120) je Datei nach den Einstellungen des Hauptprojekts.</summary>
    function ImpactOptions: TImpactOptionsProvider;
    /// <summary>Umgebung des MCP-Dienstes mit allen Adaptern, ohne Rückrufe und refactor (Shell.Mcp.ServerSetup).
    /// </summary>
    function Host: TMcpHost;
    /// <summary>Adapter der Werkzeuge: Prozesse, Versionsverwaltung, Git-Verzeichnis; ohne Prüfung von Texten.
    /// Dateien liest er mit AEncodings (nil = UTF-8).</summary>
    class function HostAdapters(const AEncodings: IFileEncodings): TMcpHostAdapters; static;
    /// <summary>Wie ImpactOptions für einen Lauf ohne die übrigen Dienste (--merge-risks, #3637): AGroup mit dem
    /// Ordner ARoot.</summary>
    class function ImpactOptionsFor(AGroup: TCoreWorkspaceGroup; const ARoot: string): TImpactOptionsProvider; static;
    /// <summary>Wie HostAdapters mit der Prüfung von Texten und find_unused_code über Projekt, Symbole und Index
    /// aus AGroup.</summary>
    class function GroupAdapters(AGroup: TCoreWorkspaceGroup): TMcpHostAdapters; static;
  end;

implementation

uses
  Shell.Composition.Mcp,
  Shell.Composition.ProjectFindings,
  Adapters.Checks.ProjectFindings,
  Mcp.Contract.DeadCode,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Processes,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Configuration.Contract,
  Framework.Server,
  Atlas.Common.Compiler.Contract,
  Atlas.VersionControl.Repository.Providers.Git,
  Core.VersionControlChanges,
  Shell.Composition.Platform,
  Shell.Composition.CheckRefactorings,
  Adapters.Mcp.Workspace,
  Adapters.Mcp.Process,
  Adapters.Mcp.Vcs,
  Adapters.Mcp.AffectedTests,
  Adapters.Mcp.CommitMessage,
  Adapters.Mcp.Sbom,
  Adapters.Mcp.CheckCi,
  Adapters.Mcp.BreakingChange,
  Adapters.Mcp.Corpus,
  Adapters.Mcp.BreakingCommit,
  Adapters.Mcp.CommandLineBuild,
  Adapters.Mcp.MergeRisks,
  Adapters.Mcp.CoverageMeasure,
  Core.Compiler,
  Core.ProjectBuild,
  Core.MergeRisks,
  Core.CoverageMeasure,
  Core.CheckCi,
  Core.GitCall,
  Core.Linter.CorpusJob,
  Core.TemporaryWorktree,
  Shell.Linter,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Semantics.Navigation.Settings,
  Atlas.Common.Testing.TestUnits.Settings,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Product.Version,
  Atlas.Common.Testing.TestProjects,
  Core.Bootstrap,
  Core.ProjectFindings.Sources;

function NewProcess: ICompilerProcess;
begin
  Result := TProcessRunner.Create;
end;

/// <summary>Zugang für Korpusläufe (run_corpus): der eigene Server in einem neuen Prozess je Lauf.</summary>
function CorpusHost: TCorpusJobHost;
begin
  Result.NewProcess := NewProcess;
  Result.Server := ParamStr(0);
end;

/// <summary>Zugriff auf git bzw. svn, der Dateien mit AEncodings liest.</summary>
function VcsAccessOf(const AEncodings: IFileEncodings): TFunc<TCoreVcsAccess>;
begin
  Result :=
    function: TCoreVcsAccess
    begin
      Result := TShellPlatformAdapters.VcsAccess(AEncodings);
    end;
end;

function GitDirOf(AFolder: string): string;
begin
  Result := TAtlasGitVersionControl.GitDir(AFolder);
end;

function IndexRulesOf: TArray<TIndexDependentRule>;
begin
  Result := TMcpComposition.IndexRules;
end;

function NewStore: IDocumentStore;
begin
  Result := TDocumentStore.Create(
    function(const APath: string): string
    begin
      Result := TServerPlatform.CanonicalizePath(APath);
    end);
end;

function AllFilesOf(AGroup: TCoreWorkspaceGroup): TFunc<TArray<string>>;
begin
  Result :=
    function: TArray<string>
    begin
      Result := AGroup.AllFiles;
    end;
end;

/// <summary>Auswirkungsanalyse (#1120): Tiefe aus navigation, Testunits aus testUnits und dem Testprogramm.
/// </summary>
function ImpactOptionsOf(AGroup: TCoreWorkspaceGroup; const ARoot: string): TImpactOptionsProvider;
var
  mRoot: string;
  mWorkspace: TCoreWorkspace;
  mEncodings: IFileEncodings;
begin
  mRoot := ARoot;
  mWorkspace := AGroup.Main;
  mEncodings := AGroup.Encodings;
  Result :=
    function(const AUri: string): TImpactOptions
    var
      mSettings: TServerSettings;
    begin
      mSettings := mWorkspace.Configuration.Settings;
      Result := TImpactOptions.Default;
      Result.Depth := TNavigationSettings.From(mSettings).ImpactDepth;
      Result.References := TReferenceSettings.From(mSettings);
      // Kein Watchdog wie im LSP: großzügig, die Antwort meldet das erreichte Limit.
      Result.TimeoutMs := 60000;
      Result.Tests :=
        TImpactTestScope.FromProgram(TTestUnitSettings.From(mSettings).Pattern,
        TTestProjects.ProgramText(TTestUnitSettings.From(mSettings).Project, mRoot, mEncodings));
    end;
end;

/// <summary>Protokoll der schreibenden Werkzeuge (#99).</summary>
function AuditOf(const ALogger: ILogger): TProc<string>;
var
  mLogger: ILogger;
begin
  mLogger := ALogger;
  Result :=
    procedure(AText: string)
    begin
      mLogger.Info(AText);
    end;
end;

function Canonicalized(APath: string): string;
begin
  Result := TServerPlatform.CanonicalizePath(APath);
end;

/// <summary>Symbole und Include-Dateien je Datei (#860) aus dem Projekt in AGroup, zu dem sie gehört.</summary>
function SourceOf(AGroup: TCoreWorkspaceGroup): TPascalSourceFunc;
begin
  Result := TMcpWorkspaceAdapter.SourceOf(TMcpWorkspaceAdapter.ForGroup(AGroup));
end;

/// <summary>AGroup.RuleProject als Methodenreferenz (#1112): Die Prüfregeln bekommen Symbolindex und
/// Projektdienste wie im Server. In eigener Routine, aus denselben Gründen wie SourceOf.</summary>
function CheckProjectOf(AGroup: TCoreWorkspaceGroup): TCheckProjectFunc;
begin
  Result :=
    function(const AFileName: string): TCheckProject
    begin
      Result := AGroup.RuleProject(AFileName);
    end;
end;

/// <summary>Befund-Cache für get_diagnostics ohne Datei (#3957) über die Projekte von AGroup; in eigener Routine wie
/// CheckProjectOf.</summary>
function FindingsOf(AGroup: TCoreWorkspaceGroup): IProjectFindingsCache;
var
  mServices: TCoreProjectFindingsServices;
begin
  mServices := Default(TCoreProjectFindingsServices);
  mServices.Logger := AGroup.Logger;
  mServices.Source := TCoreProjectFindingsSource.OfGroup(AGroup);
  mServices.Index :=
    function: ISymbolIndex
    begin
      Result := AGroup.Index;
    end;
  mServices.ReadText := TCoreBootstrap.SourceReader(AGroup.Encodings);
  Result := TShellProjectFindings.NewStore(mServices);
end;

/// <summary>Neuer Lauf von find_unused_code mit Index, Projekten und Namensräumen von AGroup beim Aufruf; in
/// eigener Routine, damit die anonyme Methode nur AGroup einfängt.</summary>
function DeadCodeOf(AGroup: TCoreWorkspaceGroup): TMcpDeadCodeFunc;
begin
  Result :=
    function: IMcpDeadCode
    begin
      Result := TMcpComposition.DeadCode(AGroup.Index, AGroup.RuleProjectFiles, AGroup.Main.State.Namespaces);
    end;
end;

/// <summary>Bau mit dem Kommandozeilen-Compiler nach den Einstellungen des aktiven Arbeitsbereichs von AGroup beim Bau
/// (#3932), mit dem Protokoll von AGroup.</summary>
function ProjectBuildHostOf(AGroup: TCoreWorkspaceGroup): TProjectBuildHost;
var
  mWorkspace: TCoreWorkspace;
  mGit: TGitCall;
begin
  mWorkspace := AGroup.Main;
  mGit := TLinterShell.GitCall(TCheckCi.cGitTimeoutMs);
  Result := Default(TProjectBuildHost);
  Result.NewProcess := NewProcess;
  Result.Factories := TShellPlatformAdapters.WorkspaceFactories(AGroup.Encodings);
  Result.Settings :=
    function: TServerSettings
    begin
      Result := mWorkspace.Configuration.Settings;
    end;
  Result.Lacking :=
    function(const ARoot, APath: string): Boolean
    begin
      Result := TTemporaryWorktree.Lacks(mGit, ARoot, APath);
    end;
  Result.Logger := AGroup.Logger;
  Result.EditionsFile := TCoreCompilerEditions.DefaultFile;
  Result.LockFile := TProjectBuilds.DefaultLockFile;
end;

{ TMcpServices }

class function TMcpServices.Create(const ARoot: string; const ALogger: ILogger): TMcpServices;
var
  mIdentity: TIndexProcessInfo;
  mEncodings: IFolderEncodings;
begin
  mEncodings := TFileEncodingDefaults.Create;
  Result := Default(TMcpServices);
  Result.Root := ARoot;
  Result.Index := TSymbolIndex.Create;
  Result.Store := NewStore;
  Result.Group := TCoreWorkspaceGroup.Create(ARoot, Result.Store, ALogger, Result.Index, 'atlas-mcp-index',
    TShellPlatformAdapters.WorkspaceFactories(mEncodings), TCoreBootstrap.SourceReader(mEncodings));
  // Anmeldung am Index-Cache für „Prozesse am Projekt“ (#62); den Namen des MCP-Clients trägt initialize nach (#1883).
  mIdentity := Default(TIndexProcessInfo);
  mIdentity.Pid := TServerPlatform.CurrentProcessId;
  mIdentity.Kind := TIndexProcessInfo.cKindMcp;
  mIdentity.Client := 'MCP-Client';
  // Sitzung (#2616): unterscheidet zwei MCP-Prozesse desselben Clients in den Aufträgen an die IDE.
  mIdentity.Started := Now;
  mIdentity.Session := TIndexProcessInfo.SessionOf(mIdentity.Pid, mIdentity.Started);
  Result.Group.ProcessIdentity := mIdentity;
  Result.Group.Refactorings := TShellCheckRefactorings.Create;
  Result.McpWorkspace := TMcpWorkspaceAdapter.ForGroup(Result.Group);
end;

procedure TMcpServices.Free;
begin
  McpWorkspace := nil;
  Group.Free;
end;

function TMcpServices.Workspace: TCoreWorkspace;
begin
  Result := Group.Main;
end;

function TMcpServices.AllFiles: TFunc<TArray<string>>;
begin
  Result := AllFilesOf(Group);
end;

function TMcpServices.ImpactOptions: TImpactOptionsProvider;
begin
  Result := ImpactOptionsFor(Group, Root);
end;

/// <summary>GroupAdapters mit den Werkzeugen, die Arbeitsbereich und Auswirkungsanalyse brauchen.</summary>
function WorkspaceAdapters(const AServices: TMcpServices): TMcpHostAdapters;
var
  mGit: TGitCall;
  mImpact: TImpactOptionsProvider;
  mWorkspace: IMcpWorkspace;
  mVcsAccess: TFunc<TCoreVcsAccess>;
begin
  mVcsAccess := VcsAccessOf(AServices.Group.Encodings);
  mWorkspace := AServices.McpWorkspace;
  mImpact := AServices.ImpactOptions();
  mGit := TLinterShell.GitCall(TCheckCi.cGitTimeoutMs);
  Result := TMcpServices.GroupAdapters(AServices.Group);
  Result.AffectedTests := TMcpAffectedTestsAdapter.New(mWorkspace, mVcsAccess, mImpact, AServices.Group.UsesGraph);
  Result.BreakingCommits := TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.WorkspaceHost(mGit, mWorkspace,
    mImpact));
  Result.BreakingChanges := TMcpBreakingChangeAdapter.New(TMcpBreakingChangeAdapter.WorkspaceHost(mGit, mWorkspace,
    mImpact));
  Result.CommitMessage := TMcpCommitMessageAdapter.New(mWorkspace, mVcsAccess, AServices.Group.Logger);
  Result.Sbom := TMcpSbomAdapter.New(mWorkspace, TShellPlatformAdapters.SbomSession(AServices.Group.Encodings));
end;

function TMcpServices.Host: TMcpHost;
begin
  Result := Default(TMcpHost);
  Result.Name := TProductVersion.cName;
  Result.Version := TProductVersion.cVersion;
  Result.Root := Root;
  Result.Workspace := McpWorkspace;
  Result.Adapters := WorkspaceAdapters(Self);
  Result.Canonicalize := Canonicalized;
  Result.Audit := AuditOf(Group.Logger);
end;

class function TMcpServices.HostAdapters(const AEncodings: IFileEncodings): TMcpHostAdapters;
var
  mCoverage: TCoverageMeasureHost;
  mCheckCi: TCheckCiHost;
begin
  Result := Default(TMcpHostAdapters);
  Result.NewProcess := NewProcess;
  Result.Process := TMcpProcessAdapter.New;
  Result.Vcs := TMcpVcsAdapter.New(VcsAccessOf(AEncodings));
  Result.GitDir := GitDirOf;
  Result.CompilerFixes := TMcpComposition.CompilerFixes;
  Result.Conventions := TMcpComposition.Conventions;
  Result.FindingPrompts := TMcpComposition.FindingPrompts;
  Result.RuleDocs := TMcpComposition.RuleDocs;
  Result.BoundaryCases := TMcpComposition.BoundaryCases;
  Result.IndexRules := IndexRulesOf;
  mCheckCi := TLinterShell.CheckCiHost('');
  Result.CheckCi := TMcpCheckCiAdapter.New(mCheckCi);
  Result.Corpus := TMcpCorpusAdapter.New(CorpusHost);
  Result.BreakingCommits := TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.GitHost(mCheckCi.Git));
  Result.BreakingChanges := TMcpBreakingChangeAdapter.New(TMcpBreakingChangeAdapter.GitHost(mCheckCi.Git));
  Result.MergeRisks := TMcpMergeRiskAdapter.New(TLinterShell.GitCall(TMergeRisks.cGitTimeoutMs));
  mCoverage := TCoverageMeasure.ProcessHost(NewProcess);
  mCoverage.Encodings := AEncodings;
  Result.CoverageMeasure := TMcpCoverageMeasureAdapter.New(mCoverage);
end;

class function TMcpServices.ImpactOptionsFor(AGroup: TCoreWorkspaceGroup; const ARoot: string):
  TImpactOptionsProvider;
begin
  Result := ImpactOptionsOf(AGroup, ARoot);
end;

class function TMcpServices.GroupAdapters(AGroup: TCoreWorkspaceGroup): TMcpHostAdapters;
begin
  Result := HostAdapters(AGroup.Encodings);
  Result.TextChecks := TMcpComposition.TextChecks(CheckProjectOf(AGroup), SourceOf(AGroup), FindingsOf(AGroup));
  Result.DeadCode := DeadCodeOf(AGroup);
  Result.CommandLineBuilds := TMcpCommandLineBuildAdapter.New(ProjectBuildHostOf(AGroup));
  Result.Extract := TMcpComposition.Extract;
  Result.Formatting := TMcpComposition.Formatting;
  Result.BulkFix := TMcpComposition.BulkFix(CheckProjectOf(AGroup), SourceOf(AGroup));
end;

end.
