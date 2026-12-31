/// <summary>Setzt zusammen, was die Features der Versionsverwaltung von außen bekommen.</summary>
/// <remarks>
/// Modul Versionsverwaltung (#3093): für Branch anlegen, Branch-Übersicht, Arbeitskopien und Änderungsmarken die
/// Entscheidungen (Providers) und die Dienste von Base (Versionsverwaltung, Editor-Elemente, Code-Änderungen aus der
/// Registry, Zusammenfassung der Projekte) sowie den Tracker, solange er angemeldet ist. Den Dienst der
/// Versionsverwaltung hält Shell.Engine; die Commit-Nachricht und „Commits aufteilen“ haben eigene Units
/// (Shell.CommitMessageServices, Shell.Commits). Nur die Shell ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.FeatureServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Flow,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services;

type
  TAtlasVcsFeatureServices = class
  public
    /// <summary>Beitrag zu AIID vom ersten laufenden Modul; nil, solange keines einen hat.</summary>
    class function FirstActive(const AIID: TGUID): IInterface; static;
    /// <summary>Projektdatei des aktiven Projekts in einer Arbeitskopie; '' ohne.</summary>
    class function SummaryProject: string; static;
    /// <summary>Liest die Zusammenfassung eines Projekts neu (Branch, Änderungen).</summary>
    class function RefreshSummary: TProc<string>; static;
    /// <summary>Branch anlegen; ARebuildIndex schickt den Neuaufbau des Index an den Server.</summary>
    class function Branching(const AVcs: IAtlasVcsService;
      const ARebuildIndex: TFunc<Boolean>): TAtlasVcsBranchingServices; static;
    /// <summary>Branch-Übersicht (#2586): Dienst AVcs, aktives Projekt, SVN-Vorgaben und Issues aus dem Tracker.
    /// </summary>
    class function BranchOverview(const AVcs: IAtlasVcsService): TAtlasBranchOverviewServices; static;
    /// <summary>Arbeitskopien: Dienst AVcs und das Zeitlimit aus den Einstellungen (AtLeast).</summary>
    class function WorkingCopies(const AVcs: IAtlasVcsService): TAtlasVcsWorkingCopiesServices; static;
    /// <summary>Textänderungen in Puffer und Dateien (#397) von Base; nil ohne.</summary>
    class function CodeEdits: IAtlasCodeEdits; static;
    /// <summary>Änderungsmarken gegenüber der Vergleichsbasis AComparison, mit der Ablage „Beiseitegelegt“ (#898),
    /// solange sie läuft; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class function LineChanges(const AVcs: IAtlasVcsService; const AComparison: IAtlasLineComparison;
      const AMessage: TProc<string>): TAtlasLineChangesServices; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.VersionControl.Branching.Hosting.Flow,
  Atlas.IDE.VersionControl.Branching.Providers.Plan,
  Atlas.IDE.VersionControl.BranchOverview.Providers.Plan,
  Atlas.IDE.VersionControl.BranchOverview.Providers.RestoreFile,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Providers.Plan,
  Atlas.IDE.VersionControl.LineChanges.Providers.Staging,
  Atlas.IDE.VersionControl.LineChanges.Providers.Watch,
  Atlas.IDE.VersionControl.Shelf.Hosting.Service,
  Atlas.IDE.VersionControl.Shell.Engine,
  Atlas.IDE.VersionControl.Shell.Settings;

function AtLeast: TFunc<Cardinal, Cardinal>;
begin
  Result :=
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := TAtlasVcsShellEngine.Engine.AtLeast(AMinimumMs);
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

/// <summary>Einstellung editor.gitStageHunks.</summary>
function StageHunks: Boolean;
begin
  Result := TAtlasVersionControlShellSettings.Current.GitStageHunks;
end;

/// <summary>Issues zu Branches aus dem ersten aktiven Tracker; nil, solange keiner läuft.</summary>
function BranchIssues: IAtlasBranchIssues;
begin
  if not Supports(TAtlasVcsFeatureServices.FirstActive(IAtlasBranchIssues), IAtlasBranchIssues, Result) then
  begin
    Result := nil;
  end;
end;

{ TAtlasVcsFeatureServices }

class function TAtlasVcsFeatureServices.FirstActive(const AIID: TGUID): IInterface;
var
  mItems: TArray<IInterface>;
begin
  Result := nil;
  mItems := TAtlasModuleContributions.Active(AtlasModuleRegistry, AIID);
  if Length(mItems) > 0 then
  begin
    Result := mItems[0];
  end;
end;

class function TAtlasVcsFeatureServices.SummaryProject: string;
begin
  Result := TAtlasIdeProjectSummaries.ProjectFileOf(TAtlasIdeFiles.ActiveProjectFile);
end;

class function TAtlasVcsFeatureServices.RefreshSummary: TProc<string>;
begin
  Result :=
    procedure(AProject: string)
    begin
      if TAtlasIdeProjectSummaries.Current <> nil then
      begin
        TAtlasIdeProjectSummaries.Current.Refresh(AProject);
      end;
    end;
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
  Result.Restore := TAtlasBranchRestoreFile.Create(TAtlasBranchRestoreFile.DefaultFile);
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
      Result := TAtlasVcsFeatureServices.SummaryProject;
    end;
  Result.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TAtlasDirtyExport.ModifiedFiles;
    end;
  Result.Issues := BranchIssues;
  Result.Changed := RefreshSummary();
end;

class function TAtlasVcsFeatureServices.WorkingCopies(const AVcs: IAtlasVcsService): TAtlasVcsWorkingCopiesServices;
begin
  Result := Default(TAtlasVcsWorkingCopiesServices);
  Result.Vcs := AVcs;
  Result.AtLeast := AtLeast();
end;

class function TAtlasVcsFeatureServices.CodeEdits: IAtlasCodeEdits;
begin
  Result := FirstOf(IAtlasCodeEdits) as IAtlasCodeEdits;
end;

class function TAtlasVcsFeatureServices.LineChanges(const AVcs: IAtlasVcsService;
  const AComparison: IAtlasLineComparison; const AMessage: TProc<string>): TAtlasLineChangesServices;
var
  mWatch: TAtlasLineWatchServices;
begin
  Result := Default(TAtlasLineChangesServices);
  Result.Plan := TAtlasLineChangesPlanProvider.Create;
  mWatch.Plan := Result.Plan;
  mWatch.Vcs := AVcs;
  mWatch.Comparison := AComparison;
  mWatch.Staging := TAtlasLineStagingProvider.Create(StageHunks);
  Result.NewWatch :=
    function(const AHooks: TAtlasLineWatchHooks): IAtlasLineWatch
    begin
      Result := TAtlasLineWatch.Create(mWatch, AHooks);
    end;
  Result.Elements := FirstOf(IAtlasEditorElements) as IAtlasEditorElements;
  Result.CodeEdits := CodeEdits;
  Result.Shelf.Ready := TAtlasIdeShelf.Installed;
  Result.Shelf.Take := TAtlasIdeShelf.Take;
  Result.Message := AMessage;
end;

end.
