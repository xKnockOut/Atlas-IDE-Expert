/// <summary>Setzt zusammen, was die Features der Versionsverwaltung von außen bekommen.</summary>
/// <remarks>
/// Modul Versionsverwaltung (#3093): setzt zusammen, was die Features von außen bekommen. Für den Dienst der IDE
/// (TAtlasIdeVcsCore) den Prozessläufer, die Auswahl der Umsetzung für Git und SVN, den Schalter der Teamdatei und das
/// Beobachten der Anmeldekonsole; für Branch anlegen, Branch-Übersicht, Arbeitskopien, Änderungsmarken, Merge-Risiken
/// und die Leiste über erzeugten Dateien die Entscheidungen (Providers) und die Dienste von Base (Versionsverwaltung,
/// Editor-Elemente, Code-Änderungen und Ergebnisfenster aus der Registry, Zusammenfassung der Projekte) sowie den
/// Tracker, solange er angemeldet ist. Nur die Komposition ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.FeatureServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.Repository.Hosting.LoginWatch,
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Flow,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Data,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Bar;

type
  /// <summary>Dienste je Feature für die Komposition.</summary>
  TAtlasVcsFeatureServices = class
  private class var
    /// <summary>Beobachtete Anmeldekonsolen; nil ohne.</summary>
    FLogins: TAtlasVcsLoginWatch;
  public
    /// <summary>Prozessläufer, Auswahl der Umsetzung, Teamdatei und Anmeldekonsole für TAtlasIdeVcsCore.</summary>
    class function Backend: TAtlasIdeVcsBackend; static;
    /// <summary>Beobachtete Anmeldekonsolen loslassen (beim Anhalten des Moduls).</summary>
    class procedure ReleaseLogins; static;
    /// <summary>Branch anlegen; ARebuildIndex schickt den Neuaufbau des Index an den Server.</summary>
    class function Branching(const AVcs: IAtlasVcsService;
      const ARebuildIndex: TFunc<Boolean>): TAtlasVcsBranchingServices; static;
    /// <summary>Branch-Übersicht (#2586): Dienst AVcs, aktives Projekt, SVN-Vorgaben und Issues aus dem Tracker.
    /// </summary>
    class function BranchOverview(const AVcs: IAtlasVcsService): TAtlasBranchOverviewServices; static;
    /// <summary>Arbeitskopien: Dienst AVcs und das Zeitlimit aus den Einstellungen (AtLeast).</summary>
    class function WorkingCopies(const AVcs: IAtlasVcsService): TAtlasVcsWorkingCopiesServices; static;
    /// <summary>Änderungsmarken; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class function LineChanges(const AVcs: IAtlasVcsService;
      const AMessage: TProc<string>): TAtlasLineChangesServices; static;
    /// <summary>Merge-Risiken (#3637): Prüflauf mit AtlasServer.exe, Leiste, Ergebnisfenster und Auskünfte der
    /// IDE.</summary>
    class function MergeRisks(const AVcs: IAtlasVcsService): TAtlasMergeRisksServices; static;
    /// <summary>Leiste über erzeugten Dateien (#3855).</summary>
    class function GeneratedFiles(const AVcs: IAtlasVcsService): TAtlasGeneratedFilesServices; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.Base.Settings.Hosting.ServerActions,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.VersionControl.Branching.Hosting.Flow,
  Atlas.IDE.VersionControl.Branching.Providers.Plan,
  Atlas.IDE.VersionControl.BranchOverview.Providers.Plan,
  Atlas.IDE.VersionControl.MergeRisks.Providers.Plan,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Bar,
  Atlas.IDE.VersionControl.LineChanges.Providers.Plan;

/// <summary>Zeitlimit aus den Einstellungen, mindestens der übergebene Wert (#765).</summary>
function AtLeast: TFunc<Cardinal, Cardinal>;
begin
  Result :=
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := TAtlasIdeVcsCore.AtLeast(AMinimumMs);
    end;
end;

/// <summary>Erster Beitrag zu AIID in der Registry (Base stellt Elemente und Code-Änderungen ab der
/// Initialisierung bereit); nil ohne.</summary>
function FirstOf(const AIID: TGUID): IInterface;
var
  mItems: TArray<IInterface>;
begin
  Result := nil;
  mItems := AtlasModuleRegistry.FindAll(AIID);
  if Length(mItems) > 0 then
  begin
    Result := mItems[0];
  end;
end;

/// <summary>Issues zu Branches aus dem ersten aktiven Tracker; nil, solange keiner läuft.</summary>
function BranchIssues: IAtlasBranchIssues;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasBranchIssues) do
  begin
    if Result = nil then
    begin
      Result := mItem as IAtlasBranchIssues;
    end;
  end;
end;

/// <summary>Zusammenfassung des Projekts AProject neu lesen (Branch, Änderungen).</summary>
procedure RefreshSummary(AProject: string);
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasIdeProjectSummaries.Current.Refresh(AProject);
  end;
end;

{ TAtlasVcsFeatureServices }

class function TAtlasVcsFeatureServices.Backend: TAtlasIdeVcsBackend;
begin
  Result.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := TAtlasVcsProcessRunner.Create(False, ACancelled);
    end;
  Result.Open :=
    function(const AFolder: string; AProvider: TAtlasVcsProvider; const ARunner: IAtlasVcsRunner;
      ATimeoutMs: Cardinal): IAtlasVersionControl
    begin
      if ATimeoutMs = 0 then
      begin
        Exit(TAtlasVersionControl.Open(AFolder, AProvider, ARunner));
      end;
      Result := TAtlasVersionControl.Open(AFolder, AProvider, ARunner,
        function(AKind: TAtlasVcsKind): string
        begin
          Result := TAtlasVcsTools.Find(AKind);
        end,
        ATimeoutMs);
    end;
  Result.SetToolMissing :=
    procedure(AHandler: TProc<TAtlasVcsKind>)
    begin
      TAtlasVcsNotices.OnToolMissing := AHandler;
    end;
  Result.TeamFileWanted :=
    function: Boolean
    begin
      Result := TAtlasIdeTeamFile.Wanted;
    end;
  Result.WatchLogin :=
    procedure(AProcess: THandle; const AClosed: TProc)
    begin
      if FLogins = nil then
      begin
        FLogins := TAtlasVcsLoginWatch.Create;
      end;
      FLogins.Add(AProcess, AClosed);
    end;
end;

class procedure TAtlasVcsFeatureServices.ReleaseLogins;
begin
  FreeAndNil(FLogins);
end;

class function TAtlasVcsFeatureServices.Branching(const AVcs: IAtlasVcsService;
  const ARebuildIndex: TFunc<Boolean>): TAtlasVcsBranchingServices;
begin
  Result := Default(TAtlasVcsBranchingServices);
  Result.Plan := TAtlasVcsBranchingPlanProvider.Create;
  Result.Vcs := AVcs;
  Result.AtLeast := AtLeast();
  Result.RebuildIndex := ARebuildIndex;
end;

class function TAtlasVcsFeatureServices.BranchOverview(const AVcs: IAtlasVcsService): TAtlasBranchOverviewServices;
begin
  Result := Default(TAtlasBranchOverviewServices);
  Result.Plan := TAtlasBranchOverviewPlanProvider.Create;
  Result.Vcs := AVcs;
  Result.AtLeast := AtLeast();
  Result.SvnOptions :=
    function(AProject: string): TAtlasVcsSvnBranchOptions
    begin
      Result := TAtlasIdeBranching.SvnOptions(AProject);
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := TAtlasIdeProjectSummaries.ProjectFileOf(TAtlasIdeFiles.ActiveProjectFile);
    end;
  Result.Issues := BranchIssues;
  Result.Changed := RefreshSummary;
end;

class function TAtlasVcsFeatureServices.WorkingCopies(const AVcs: IAtlasVcsService): TAtlasVcsWorkingCopiesServices;
begin
  Result := Default(TAtlasVcsWorkingCopiesServices);
  Result.Vcs := AVcs;
  Result.AtLeast := AtLeast();
end;

class function TAtlasVcsFeatureServices.LineChanges(const AVcs: IAtlasVcsService;
  const AMessage: TProc<string>): TAtlasLineChangesServices;
begin
  Result := Default(TAtlasLineChangesServices);
  Result.Plan := TAtlasLineChangesPlanProvider.Create;
  Result.Vcs := AVcs;
  Result.Elements := FirstOf(IAtlasEditorElements) as IAtlasEditorElements;
  Result.CodeEdits := FirstOf(IAtlasCodeEdits) as IAtlasCodeEdits;
  Result.Message := AMessage;
end;

class function TAtlasVcsFeatureServices.GeneratedFiles(const AVcs: IAtlasVcsService): TAtlasGeneratedFilesServices;
begin
  Result.Vcs := AVcs;
  Result.CodeEdits := FirstOf(IAtlasCodeEdits) as IAtlasCodeEdits;
end;

/// <summary>Pfad der AtlasServer.exe nach den Einstellungen; '' ohne die Datei.</summary>
function ServerFile: string;
begin
  Result := '';
  if Assigned(TAtlasIdeServerActions.ServerPath) then
  begin
    Result := TAtlasIdeServerActions.ServerPath();
  end;
  if not FileExists(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Auskünfte der IDE für die Merge-Risiken in AServices eintragen.</summary>
procedure AddIdeAnswers(var AServices: TAtlasMergeRisksServices);
begin
  AServices.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeSettings.Current.VcsMergeRisks;
    end;
  AServices.ServerFile :=
    function: string
    begin
      Result := ServerFile;
    end;
  AServices.GroupOf :=
    function(AProject: string): string
    begin
      Result := TAtlasIdeFiles.GroupOfProject(AProject);
    end;
  AServices.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TAtlasDirtyExport.ModifiedFiles;
    end;
  AServices.Merged :=
    procedure(AProject: string)
    begin
      if TAtlasIdeProjectSummaries.Current <> nil then
      begin
        TAtlasIdeProjectSummaries.Current.Refresh(AProject);
      end;
    end;
end;

class function TAtlasVcsFeatureServices.MergeRisks(const AVcs: IAtlasVcsService): TAtlasMergeRisksServices;
begin
  Result := Default(TAtlasMergeRisksServices);
  Result.Plan := TAtlasMergeRisksPlanProvider.Create;
  Result.Vcs := AVcs;
  Result.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := TAtlasVcsProcessRunner.Create(False,
        function: Boolean
        begin
          Result := TAtlasShutdown.Signalled or ACancelled();
        end);
    end;
  Result.Results := FirstOf(IAtlasResultsItems) as IAtlasResultsItems;
  Result.Bar := TAtlasIdeMergeRisksBar.Create;
  Result.AtLeast := AtLeast();
  AddIdeAnswers(Result);
end;

end.
