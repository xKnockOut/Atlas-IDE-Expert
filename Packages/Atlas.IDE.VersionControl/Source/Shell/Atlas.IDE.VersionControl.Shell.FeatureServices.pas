/// <summary>Setzt zusammen, was die Features der Versionsverwaltung von außen bekommen.</summary>
/// <remarks>
/// Modul Versionsverwaltung (#3093): setzt zusammen, was die Features von außen bekommen. Für den Dienst der IDE
/// (TAtlasIdeVcsCore) den Prozessläufer, die Auswahl der Umsetzung für Git und SVN, den Schalter der Teamdatei und das
/// Beobachten der Anmeldekonsole; für Branch anlegen, Branch-Übersicht, Commit-Nachricht, Arbeitskopien und
/// Änderungsmarken die Entscheidungen (Providers) und die Dienste von Base (Versionsverwaltung, Editor-Elemente,
/// Code-Änderungen aus der Registry, Zusammenfassung der Projekte) sowie den Tracker und die KI-Assistenten, solange
/// sie angemeldet sind. Nur die Komposition ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.FeatureServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.Repository.Hosting.LoginWatch,
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Flow,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Data;

type
  TAtlasVcsFeatureServices = class
  private class var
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
    /// <summary>Liest die Zusammenfassung eines Projekts neu (Branch, Änderungen).</summary>
    class function RefreshSummary: TProc<string>; static;
    /// <summary>Commit-Nachricht (#2587): Issue des Trackers, KI-Anbieter, Commit-Dialog der IDE und Zwischenablage;
    /// AAsk fragt den Server, gemeldet wird über AVcs.</summary>
    class function CommitMessage(const AVcs: IAtlasVcsService;
      const AAsk: TAtlasCommitMessageAsk): TAtlasCommitMessageServices; static;
    /// <summary>Arbeitskopien: Dienst AVcs und das Zeitlimit aus den Einstellungen (AtLeast).</summary>
    class function WorkingCopies(const AVcs: IAtlasVcsService): TAtlasVcsWorkingCopiesServices; static;
    /// <summary>Änderungsmarken; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class function LineChanges(const AVcs: IAtlasVcsService;
      const AMessage: TProc<string>): TAtlasLineChangesServices; static;
  end;

implementation

uses
  Vcl.Clipbrd,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Access,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Windows.CommitDialog,
  Atlas.IDE.VersionControl.Branching.Hosting.Flow,
  Atlas.IDE.VersionControl.Branching.Providers.Plan,
  Atlas.IDE.VersionControl.BranchOverview.Providers.Plan,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.RefineDialog,
  Atlas.IDE.VersionControl.CommitMessage.Providers.Plan,
  Atlas.IDE.VersionControl.CommitMessage.Contract,
  Atlas.IDE.VersionControl.LineChanges.Providers.Plan;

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

/// <summary>Beitrag zu AIID vom ersten laufenden Modul; nil, solange keines einen hat.</summary>
function FirstActive(const AIID: TGUID): IInterface;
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

/// <summary>Issues zu Branches aus dem ersten aktiven Tracker; nil, solange keiner läuft.</summary>
function BranchIssues: IAtlasBranchIssues;
begin
  if not Supports(FirstActive(IAtlasBranchIssues), IAtlasBranchIssues, Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Aktives Issue zum Projekt AProject mit Titel und Präfix; leer ohne Tracker oder ohne Issue.</summary>
function CommitIssue(AProject: string): TAtlasCommitIssue;
var
  mSource: IAtlasCommitIssue;
begin
  if not Supports(FirstActive(IAtlasCommitIssue), IAtlasCommitIssue, mSource) or
    not mSource.CommitIssue(AProject, Result) then
  begin
    Result := Default(TAtlasCommitIssue);
  end;
end;

/// <summary>Eingerichteter KI-Anbieter des Moduls KI-Assistenten; nil ohne.</summary>
function AiText: IAtlasAiText;
begin
  if not Supports(FirstActive(IAtlasAiText), IAtlasAiText, Result) or not Result.Ready then
  begin
    Result := nil;
  end;
end;

/// <summary>Projektdatei des aktiven Projekts in einer Arbeitskopie; '' ohne.</summary>
function SummaryProject: string;
begin
  Result := TAtlasIdeProjectSummaries.ProjectFileOf(TAtlasIdeFiles.ActiveProjectFile);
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
  Result.ActiveProject := SummaryProject;
  Result.Issues := BranchIssues;
  Result.Changed := RefreshSummary();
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

/// <summary>Commit-Dialog der IDE, Zwischenablage und Dialog zum Verfeinern in AServices eintragen.</summary>
procedure AddCommitWindows(var AServices: TAtlasCommitMessageServices);
var
  mPlan: IAtlasCommitMessagePlan;
begin
  mPlan := AServices.Plan;
  AServices.Front :=
    function: TCustomForm
    begin
      Result := Screen.ActiveForm;
    end;
  AServices.Field :=
    function: TCustomMemo
    begin
      Result := TAtlasCommitDialog.OpenMemo;
    end;
  AServices.Refine :=
    function(const AAi: IAtlasAiText; const ARequest: TAtlasAiTextRequest; out AText: string): Boolean
    begin
      Result := TAtlasCommitRefineDialog.Execute(mPlan, AAi, ARequest, AText);
    end;
  AServices.Copy :=
    procedure(AText: string)
    begin
      Clipboard.AsText := AText;
    end;
end;

class function TAtlasVcsFeatureServices.CommitMessage(const AVcs: IAtlasVcsService;
  const AAsk: TAtlasCommitMessageAsk): TAtlasCommitMessageServices;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := AVcs;
  Result := Default(TAtlasCommitMessageServices);
  Result.Plan := TAtlasCommitMessagePlan.Create;
  Result.FillDialog :=
    function: Boolean
    begin
      Result := TAtlasSettings.Current.VcsCommitMessageFillDialog;
    end;
  Result.ActiveProject := SummaryProject;
  Result.Issue := CommitIssue;
  Result.Ask := AAsk;
  Result.Ai := AiText;
  Result.Report :=
    procedure(AText: string)
    begin
      mVcs.Report(AText);
    end;
  AddCommitWindows(Result);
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

end.
