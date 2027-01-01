/// <summary>Umfeld der Prüfregeln je Datei für Editor, --check und MCP.</summary>
/// <remarks>
/// Host-Rolle Adapters: setzt IRuleContextSource aus Rules.Contract.CheckContext um (#896, #1112). Einstellungen,
/// Baseline und Dienste des Arbeitsbereichs, Anwendungsart und Formulare der Projekte, Index und Projekte der
/// Gruppe (#1102), Formulardatei neben der Unit und Dateien im Ordner.</remarks>
unit Adapters.Rules.CheckContext;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Query.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract.Memo,
  Atlas.Common.Checks.Contract,
  Rules.Contract.CheckContext,
  Core.Workspace,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Rules.Contract.Checks,
  Rules.Contract.Settings,
  Atlas.Common.Checks.Contract.Refactorings;

type
  TRuleContextIndexFunc = reference to function: ISymbolIndex;
  TRuleContextQueriesFunc = reference to function: ICodeQueries;
  /// <summary>Dateien der Projekte AProjects für Regeln über die Gruppe (#1102); AComplete meldet, ob alle Projekte
  /// geladen sind.</summary>
  TRuleContextProjectFilesFunc = reference to function(const AProjects: TArray<TGroupProject>;
    const AComplete: TProjectGroupComplete): IProjectGroupFiles;

  /// <summary>Ist AFileName im Editor geöffnet?</summary>
  TRuleContextOpenFileFunc = reference to function(const AFileName: string): Boolean;

  /// <summary>Anbieter von Rules, aus denen das Umfeld entsteht.</summary>
  TRuleContextRules = record
    Selection: IRuleSelection;
    Settings: IRuleSettings;
    FolderFiles: IRuleFolderFiles;
  end;

  /// <summary>Was das Umfeld der Prüfregeln von der Komposition braucht; Index, Projektdateien und Abfragen
  /// entstehen erst nach dem Umfeld und werden je Prüfung gefragt.</summary>
  TRuleContextServices = record
    Logger: ILogger;
    Workspaces: TCoreWorkspaceRegistry;
    Settings: TCoreWorkspaceSettings;
    Rules: TRuleContextRules;
    /// <summary>Korrekturen aus Refactorings für Dateien ohne Arbeitsbereich.</summary>
    Refactorings: TCheckRefactorings;
    Index: TRuleContextIndexFunc;
    ProjectFiles: TRuleContextProjectFilesFunc;
    Queries: TRuleContextQueriesFunc;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TProjectReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Ist die Datei im Editor geöffnet? Nur nicht geöffnete nutzen den Befund-Cache; nil ohne Editor.
    /// </summary>
    IsOpen: TRuleContextOpenFileFunc;
    /// <summary>Treffer je Datei und Text für Diagnose und Code-Aktionen.</summary>
    Memo: IRuleFindingsMemo;
    /// <summary>Befund-Cache der Projektprüfung für nicht geöffnete Dateien; nil = ohne (#3957).</summary>
    Findings: IFindingsStore;
  end;

  /// <summary>Umfeld der Prüfregeln je Datei.</summary>
  TRuleContextSource = class(TInterfacedObject, IRuleContextSource)
  private
    FServices: TRuleContextServices;
    /// <summary>Zuletzt gesehener Stand von ruleChecks.enabled (#1454): 1 an, 0 aus; nur über TInterlocked.
    /// </summary>
    FRuleChecksState: Integer;
    /// <summary>Treffer der Diagnose für die Code-Aktionen am selben Text (2.0-stable).</summary>
    FMemo: IRuleFindingsMemo;
    /// <summary>Gedächtnis der Regeln über Prüfläufe hinweg (unused-public-member merkt sich, was in den anderen
    /// Dateien steht): Nach einem Tastendruck rechnet die Prüfung nur die geänderte Datei neu.</summary>
    FRuleMemory: ICheckMemory;
    /// <summary>Ergänzt AContext um Einstellungen und Baseline des Arbeitsbereichs von AFileName; Projekte in
    /// AProjects.</summary>
    procedure WorkspaceContext(const AFileName: string; var AContext: TRuleCheckContext;
      out AProjects: TArray<TProjectInfo>; out ALibrary: Boolean);
    /// <summary>Projekt des Arbeitsbereichs und weitere Projekte mit der Datei; Aufrufer hält die Sperre.</summary>
    function ProjectsWithFile(AWorkspace: TCoreWorkspace; const AFileName: string): TArray<TProjectInfo>;
    /// <summary>Ergänzt den Kontext um das Projekt aus AProjects, zu dem AFileName gehört.</summary>
    procedure ApplyProject(const AProjects: TArray<TProjectInfo>; const AFileName: string;
      var AContext: TRuleCheckContext);
    /// <summary>Ergänzt AContext um Index und Nachladen über alle Ordner.</summary>
    procedure IndexServices(var AContext: TRuleCheckContext);
    /// <summary>Liest die Formulardatei neben AFileName in AContext.</summary>
    procedure ReadFormFile(const AFileName: string; var AContext: TRuleCheckContext);
    /// <summary>Schreibt einen Wechsel des Schalters der Prüfregeln einmal ins Log.</summary>
    procedure LogRuleChecksState(AState: Integer);
    /// <summary>Befund-Cache für AContext; nil für geöffnete Dateien, ohne fertigen Index (dann schweigen Regeln) und
    /// ohne check.cache.</summary>
    function StoreFor(const AContext: TRuleCheckContext): IFindingsStore;
  public
    /// <summary>Umfeld der Prüfregeln mit den Diensten AServices.</summary>
    constructor Create(const AServices: TRuleContextServices);
    /// <inheritdoc/>
    function RuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    /// <inheritdoc/>
    function LiveRuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    /// <inheritdoc/>
    procedure Expire;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Common.Documents.Uris,
  Core.Workspace.RuleProjects,
  Atlas.Common.Checks.Memory;

{ TRuleContextSource }

constructor TRuleContextSource.Create(const AServices: TRuleContextServices);
begin
  inherited Create;
  FServices := AServices;
  FRuleChecksState := 1;
  FMemo := AServices.Memo;
  FRuleMemory := TCheckMemory.Create;
end;

procedure TRuleContextSource.WorkspaceContext(const AFileName: string; var AContext: TRuleCheckContext;
  out AProjects: TArray<TProjectInfo>; out ALibrary: Boolean);
var
  mWorkspace: TCoreWorkspace;
begin
  AProjects := nil;
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mWorkspace := FServices.Workspaces.Pick(AFileName);
    AContext.Settings := FServices.Settings.Loose;
    if mWorkspace <> nil then
    begin
      AContext.Settings := mWorkspace.Configuration.Settings;
      AContext.RelativePath := ExtractRelativePath(IncludeTrailingPathDelimiter(mWorkspace.Configuration.ConfigRoot),
        AFileName);
      AContext.Baseline := mWorkspace.Baseline;
      // Index, Namespaces, Unit-Suche, Packages und Namenskonvention auf demselben Weg wie MCP und Linter
      // (#1112).
      AContext.Services := mWorkspace.CheckServices;
      // Gespeicherte Abfragen mit failIfAny als Regeln query:<name> (#1351).
      AContext.Services.Queries := FServices.Queries();
      AProjects := ProjectsWithFile(mWorkspace, AFileName);
    end
    else
    begin
      // Ohne Arbeitsbereich dieselben Korrekturen aus Refactorings wie mit.
      AContext.Services.Refactorings := FServices.Refactorings;
    end;
    // RTL, VCL und Komponenten außerhalb der Projekte (diagnostics.librarySources): Wer mit Strg+Klick in
    // System.Net.HttpClient.pas springt, soll dort keine Befunde zu fremdem Code sehen.
    ALibrary := not AContext.Settings.DiagnosticsLibrarySources and FServices.Workspaces.IsLibrarySource(AFileName);
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
end;

function TRuleContextSource.ProjectsWithFile(AWorkspace: TCoreWorkspace;
  const AFileName: string): TArray<TProjectInfo>;
var
  mOther: TCoreWorkspace;
  mProject: TProjectInfo;
begin
  Result := nil;
  if AWorkspace.State.Project(mProject) then
  begin
    Result := Result + [mProject];
  end;
  // Weitere Projekte mit der Datei (#1112): Eine Unit im Testprogramm und im Package hat keine
  // eindeutige Anwendungsart (MergeRuleProjects).
  for mOther in FServices.Workspaces.Items do
  begin
    if (mOther <> AWorkspace) and mOther.State.ContainsFile(AFileName) and mOther.State.Project(mProject) then
    begin
      Result := Result + [mProject];
    end;
  end;
end;

procedure TRuleContextSource.ApplyProject(const AProjects: TArray<TProjectInfo>; const AFileName: string;
  var AContext: TRuleCheckContext);
var
  mRuleProject: TCheckProject;
begin
  mRuleProject := TCoreRuleProjects.RuleProjectOf(AProjects, AFileName, FServices.ReadText, nil);
  AContext.Application := mRuleProject.Application;
  AContext.ProjectName := mRuleProject.Name;
  AContext.AutoCreateForms := mRuleProject.AutoCreateForms;
  AContext.ProjectMainSource := mRuleProject.ProjectMainSource;
end;

procedure TRuleContextSource.IndexServices(var AContext: TRuleCheckContext);
var
  mPending: string;
  mWorkspaces: TCoreWorkspaceRegistry;
begin
  // Der Server hält alle Ordner: ein Index, Nachladen über alle Ordner (auch für Dateien ohne Ordner) und die
  // Projekte der Gruppe für unused-public-member (#1102); still, solange Projekte laden oder der Index läuft.
  AContext.Services.Index := FServices.Index();
  AContext.Services.EnsureUnit := FServices.EnsureUnit;
  AContext.Services.SourceOf := FServices.SourceOf;
  // Solange Projekte laden oder der Index aufgebaut wird, ohne Index prüfen: Ein halber Index kennt Units noch
  // nicht, Regeln wie unresolved-identifier meldeten dann Bezeichner aus ihnen als nicht deklariert. Ohne Index
  // schweigen diese Regeln (wie mit --no-index); IndexFinished prüft danach alle Dateien neu.
  mWorkspaces := FServices.Workspaces;
  if not mWorkspaces.RuleProjectsComplete(mPending) then
  begin
    AContext.Services.Index := nil;
    AContext.Services.EnsureUnit := nil;
  end;
  AContext.Services.ProjectFiles := FServices.ProjectFiles(mWorkspaces.RuleProjects,
    function(out AReason: string): Boolean
    begin
      Result := mWorkspaces.RuleProjectsComplete(AReason);
    end);
  AContext.Services.Memory := FRuleMemory;
end;

procedure TRuleContextSource.ReadFormFile(const AFileName: string; var AContext: TRuleCheckContext);
var
  mFolder: IRuleFolderFiles;
  mDfm, mFmx: string;
begin
  // Formulardatei neben der Unit für den Abgleich von Feldern und Objekten (#123).
  // Mit Pfad, damit Korrekturen die Formulardatei ändern können (#309).
  // Schreibweise wie auf der Platte (X.DFM neben X.pas), wie unter Windows.
  mFolder := FServices.Rules.FolderFiles;
  mDfm := mFolder.OnDisk(ChangeFileExt(AFileName, '.dfm'));
  mFmx := mFolder.OnDisk(ChangeFileExt(AFileName, '.fmx'));
  if FServices.ReadText(mDfm, AContext.FormText) then
  begin
    AContext.FormFile := mDfm;
  end
  else if FServices.ReadText(mFmx, AContext.FormText) then
  begin
    AContext.FormFile := mFmx;
  end
  else
  begin
    AContext.FormText := '';
  end;
end;

procedure TRuleContextSource.LogRuleChecksState(AState: Integer);
begin
  if TInterlocked.Exchange(FRuleChecksState, AState) = AState then
  begin
    Exit;
  end;
  if AState = 0 then
  begin
    FServices.Logger.Info('Prüfregeln aus (ruleChecks.enabled): Die Prüfung im Editor meldet nur Syntaxfehler und ' +
      'Compilermeldungen; --check und MCP prüfen weiter nach atlas.json.');
  end
  else
  begin
    FServices.Logger.Info('Prüfregeln wieder an (ruleChecks.enabled).');
  end;
end;

function TRuleContextSource.RuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
var
  mFileName: string;
  mProjects: TArray<TProjectInfo>;
  mLibrary: Boolean;
begin
  AContext := Default(TRuleCheckContext);
  mFileName := TDocumentUris.ToPath(AUri);
  AContext.FileName := mFileName;
  AContext.ReadForm := FServices.ReadText;
  WorkspaceContext(mFileName, AContext, mProjects, mLibrary);
  // Anwendungsart, Projektname und Formulare der .dpr (#926, #943, #956, #1055), wie bei MCP und Linter.
  if mProjects <> nil then
  begin
    ApplyProject(mProjects, mFileName, AContext);
  end;
  // Neue Instanzen je Prüfung: Regeln dürfen so Zustand halten, ohne Threads zu teilen. Ohne Regeln bleibt die
  // Datei still (IRuleChecks.Findings).
  AContext.Rules := nil;
  if not mLibrary then
  begin
    AContext.Rules := FServices.Rules.Selection.Builtin;
  end;
  IndexServices(AContext);
  // Editor-Prüfung (#896): Diagnosen, Code-Aktionen, Slash-Befehle und Baseline wie im Editor; uses-cycle folgt
  // dort diagnostics.usesCycleLive.
  AContext.Live := True;
  if SameText(ExtractFileExt(mFileName), '.pas') then
  begin
    ReadFormFile(mFileName, AContext);
  end;
  // Ressourcen neben der Unit, z. B. die .dcr mit den Palettensymbolen (#114), und fehlende Dateien aus {$I} und
  // {$R} (#1379).
  FServices.Rules.FolderFiles.Attach(AContext);
  AContext.Memo := FMemo;
  AContext.Store := StoreFor(AContext);
  Result := True;
end;

function TRuleContextSource.StoreFor(const AContext: TRuleCheckContext): IFindingsStore;
begin
  Result := nil;
  if (AContext.Rules <> nil) and (AContext.Services.Index <> nil) and AContext.Settings.CheckFindingsCache and
    not (Assigned(FServices.IsOpen) and FServices.IsOpen(AContext.FileName)) then
  begin
    Result := FServices.Findings;
  end;
end;

procedure TRuleContextSource.Expire;
begin
  FMemo.Expire;
end;

function TRuleContextSource.LiveRuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
var
  mState: Integer;
begin
  Result := RuleContextFor(AUri, AContext);
  if not Result then
  begin
    Exit;
  end;
  mState := Ord(FServices.Rules.Settings.LiveChecksEnabled(AContext.Settings));
  LogRuleChecksState(mState);
  if mState = 0 then
  begin
    AContext.Rules := nil;
  end;
end;

end.
