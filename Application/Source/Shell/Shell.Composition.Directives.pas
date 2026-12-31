/// <summary>Direktiven je Datei aus dem Projekt ihres Arbeitsbereichs: Symbole, Include-Pfade und Projekt.</summary>
/// <remarks>
/// Internals-Rolle Shell: Direktiven je Datei aus dem Projekt ihres Arbeitsbereichs. Bedingte Symbole für das
/// Abblenden inaktiver Zweige (#615, #845), Include-Pfade (#264), Quelle für Hover und Vervollständigung in
/// Direktiven (#102) und für die Compilerschalter, Plattform und Konfiguration des Builds.</remarks>
unit Shell.Composition.Directives;

interface

uses
  Atlas.Common.Projects.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Architecture.UsesLocator,
  Lsp.Contract.Editor,
  Lsp.Contract.Diagnostics,
  Shell.Composition.Workspaces;

type
  /// <summary>Direktiven der Dateien aus den Projekten der Arbeitsbereiche.</summary>
  TShellDirectives = class
  private
    FWorkspaces: TShellWorkspaceRegistry;
    /// <summary>Bedingte Symbole des Projekts der Datei; ohne Zuordnung die des ersten (aktiven) Projekts.
    /// </summary>
    function DefinesFor(const AUri: string; out ADefines: TArray<string>): Boolean;
    /// <summary>Bedingte Symbole der Datei AFileName; nil ohne Projekt.</summary>
    function DefinesOfFile(const AFileName: string): TArray<string>;
    /// <summary>Include-Pfade des Projekts; ohne Projekt sucht der Resolver im Ordner der Datei.</summary>
    function IncludeResolverFor(const AUri: string): TIncludeResolver;
    /// <summary>Include-Pfade, Projekt und Erfolg des Projekts zur Datei unter der Sperre.</summary>
    function ProjectOf(const AFileName: string; out AIncludePaths: TArray<string>; out AProject: TProjectInfo): Boolean;
    /// <summary>Projekt, Include-Pfade und bedingte Symbole der Datei AUri.</summary>
    function SourceFor(const AUri: string): TLspDirectiveSource;
    /// <summary>Plattform und Konfiguration des Projekts der Datei AUri; False ohne Projekt.</summary>
    function BuildTargetFor(const AUri: string; out APlatform, AConfig: string): Boolean;
  public
    /// <summary>Direktiven aus den Arbeitsbereichen AWorkspaces.</summary>
    constructor Create(AWorkspaces: TShellWorkspaceRegistry);
    /// <summary>Symbole für Abblenden, Code-Aktionen und Baselines.</summary>
    function Defines: TDefinesProvider;
    /// <summary>Symbole je Datei für den Syntaxbaum.</summary>
    function TreeDefines: TTreeDefinesProvider;
    /// <summary>Include-Dateien je Datei für den Syntaxbaum.</summary>
    function TreeIncludes: TTreeIncludeProvider;
    /// <summary>Symbole einer Datei auf der Platte für die uses-Suche.</summary>
    function UsesDefines: TUsesDefinesFunc;
    /// <summary>Auflöser der Include-Dateien für die Datei AUri.</summary>
    function IncludeResolver(const AUri: string): TIncludeResolver;
    /// <summary>Was zu den Direktiven einer Datei bekannt ist, für Hover, Vervollständigung (#102) und
    /// Compilerschalter; die Herkunft der Symbole rechnet das Feature Lsp.</summary>
    function Source: TLspDirectiveSourceFunc;
    /// <summary>Plattform und Konfiguration des Projekts der Datei.</summary>
    function BuildTarget: TBuildTargetProvider;
  end;

implementation

uses
  Atlas.Common.Pascal.IncludeFiles,
  Atlas.Common.Documents.Uris,
  Core.Workspace;

{ TShellDirectives }

constructor TShellDirectives.Create(AWorkspaces: TShellWorkspaceRegistry);
begin
  inherited Create;
  FWorkspaces := AWorkspaces;
end;

function TShellDirectives.DefinesFor(const AUri: string; out ADefines: TArray<string>): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  ADefines := nil;
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.WorkspaceOf(TDocumentUris.ToPath(AUri));
    Result := (mWorkspace <> nil) and mWorkspace.State.Defines(ADefines);
    // Datei keinem Projekt zugeordnet oder dessen Projekt noch nicht geladen (Projektgruppe): wie das
    // aktive Projekt, das die IDE zuerst meldet. Sonst blieben inaktive Zweige dort ungedimmt (#615).
    if not Result and (FWorkspaces.Items.Count > 0) then
    begin
      Result := FWorkspaces.Items[0].State.Defines(ADefines);
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

function TShellDirectives.DefinesOfFile(const AFileName: string): TArray<string>;
begin
  if not DefinesFor(TDocumentUris.FromPath(AFileName), Result) then
  begin
    Result := nil;
  end;
end;

function TShellDirectives.IncludeResolverFor(const AUri: string): TIncludeResolver;
var
  mIncludePaths: TArray<string>;
  mProject: TProjectInfo;
begin
  ProjectOf(TDocumentUris.ToPath(AUri), mIncludePaths, mProject);
  Result := TIncludeFiles.Resolver(mIncludePaths);
end;

function TShellDirectives.ProjectOf(const AFileName: string; out AIncludePaths: TArray<string>;
  out AProject: TProjectInfo): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  AIncludePaths := nil;
  Result := False;
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(AFileName);
    if mWorkspace <> nil then
    begin
      AIncludePaths := mWorkspace.State.IncludePaths;
      Result := mWorkspace.State.Project(AProject);
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
  if not Result then
  begin
    AProject := Default(TProjectInfo);
  end;
end;

function TShellDirectives.SourceFor(const AUri: string): TLspDirectiveSource;
begin
  Result := Default(TLspDirectiveSource);
  Result.HasProject := ProjectOf(TDocumentUris.ToPath(AUri), Result.IncludePaths, Result.Project);
  Result.HasDefines := DefinesFor(AUri, Result.Defines);
end;

function TShellDirectives.BuildTargetFor(const AUri: string; out APlatform, AConfig: string): Boolean;
var
  mIncludePaths: TArray<string>;
  mProject: TProjectInfo;
begin
  Result := ProjectOf(TDocumentUris.ToPath(AUri), mIncludePaths, mProject);
  APlatform := mProject.Platform;
  AConfig := mProject.Config;
end;

function TShellDirectives.Defines: TDefinesProvider;
begin
  Result := DefinesFor;
end;

function TShellDirectives.TreeDefines: TTreeDefinesProvider;
begin
  Result := DefinesFor;
end;

function TShellDirectives.TreeIncludes: TTreeIncludeProvider;
begin
  Result := IncludeResolverFor;
end;

function TShellDirectives.UsesDefines: TUsesDefinesFunc;
begin
  Result := DefinesOfFile;
end;

function TShellDirectives.IncludeResolver(const AUri: string): TIncludeResolver;
begin
  Result := IncludeResolverFor(AUri);
end;

function TShellDirectives.Source: TLspDirectiveSourceFunc;
begin
  Result := SourceFor;
end;

function TShellDirectives.BuildTarget: TBuildTargetProvider;
begin
  Result := BuildTargetFor;
end;

end.
