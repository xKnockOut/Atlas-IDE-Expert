/// <summary>Verbindet Commit-Nachricht (#2587) und „Atlas-Commits aufteilen“ (#2589) mit Server, Arbeitskopie und
/// Editor.</summary>
/// <remarks>
/// Beide fragen den laufenden Server nebenläufig zu anderen Befehlen; die Antwort kommt nur bei offenem Scope des
/// Moduls. Commits und Änderungslisten legt der Verteiler der Arbeitskopie (IAtlasVcsCommitSplit) im Hintergrund an,
/// mit großzügigem Zeitlimit, weil Git dabei die Hooks des Projekts ausführen kann. Nur die Komposition ruft sie. Nur
/// im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Commits;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Teil des Moduls rund um Commits: starten, anhalten, Einstellungen und Thema.</summary>
  TAtlasVcsShellCommits = class
  public
    /// <summary>Startet beide mit dem Dienst AVcs; Antworten des Servers nur, solange AScope offen ist.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Hält beide an und gibt das Fenster frei.</summary>
    class procedure Stop; static;
    /// <summary>Übernimmt geänderte Einstellungen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Session,
  Atlas.IDE.VersionControl.CommitSplit.Providers.Plan,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.Shell.FeatureServices;

const
  /// <summary>Befehl für den Vorschlag der Commit-Nachricht.</summary>
  cMessageCommand = 'atlas.server.commitMessage';
  /// <summary>Befehl für die Aufteilung.</summary>
  cSplitCommand = 'atlas.server.commitSplit';
  /// <summary>Zeitlimit der Befehle; der Server liest alle geänderten Dateien in beiden Fassungen.</summary>
  cServerMs = 60000;
  /// <summary>Zeitlimit je Aufruf von git bzw. svn beim Anlegen, mit den Hooks des Projekts; vcs.timeoutSeconds, wenn
  /// größer.</summary>
  cApplyMs = 300000;

/// <summary>Befehl ACommand nebenläufig an den laufenden Server; False, wenn er nicht läuft.</summary>
function AskServer(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ACommand, AArguments: string;
  const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(AScope, AFeature, ACommand,
    AArguments, cServerMs, ADone);
end;

/// <summary>Anfrage der Commit-Nachricht.</summary>
function MessageAsk(const AScope: IAtlasModuleScope): TAtlasCommitMessageAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := AskServer(mScope, TAtlasFeature.CommitMessage, cMessageCommand, AArguments, ADone);
    end;
end;

/// <summary>Anfrage der Aufteilung.</summary>
function SplitAsk(const AScope: IAtlasModuleScope): TAtlasCommitSplitAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := AskServer(mScope, TAtlasFeature.CommitSplit, cSplitCommand, AArguments, ADone);
    end;
end;

/// <summary>Verteiler der Arbeitskopie zu einem Ordner, für den Hintergrund; nil ohne Git oder SVN.</summary>
function SplitOpener(const AVcs: IAtlasVcsService): TFunc<string, IAtlasVcsCommitSplit>;
var
  mVcs: IAtlasVcsService;
  mTimeoutMs: Cardinal;
begin
  mVcs := AVcs;
  mTimeoutMs := TAtlasIdeVcsCore.AtLeast(cApplyMs);
  Result :=
    function(AFolder: string): IAtlasVcsCommitSplit
    begin
      if not Supports(mVcs.ForFolder(AFolder, mTimeoutMs), IAtlasVcsCommitSplit, Result) then
      begin
        Result := nil;
      end;
    end;
end;

/// <summary>Was „Atlas-Commits aufteilen“ von der IDE bekommt.</summary>
function SplitServices(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService): TAtlasCommitSplitServices;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := AVcs;
  Result := Default(TAtlasCommitSplitServices);
  Result.Plan := TAtlasCommitSplitPlan.Create;
  Result.Ask := SplitAsk(AScope);
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mVcs.Run(AWork, ADone);
    end;
  Result.Open := SplitOpener(AVcs);
  Result.ActiveProject :=
    function: string
    begin
      Result := TAtlasIdeProjectSummaries.ProjectFileOf(TAtlasIdeFiles.ActiveProjectFile);
    end;
  Result.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TAtlasDirtyExport.ModifiedFiles;
    end;
  Result.OpenFile :=
    procedure(AFile: string; ALine: Integer)
    begin
      if FileExists(AFile) then
      begin
        TAtlasIdeNavigation.GoToLocation(AFile, ALine, 0);
      end;
    end;
  Result.Changed := TAtlasVcsFeatureServices.RefreshSummary();
end;

{ TAtlasVcsShellCommits }

class procedure TAtlasVcsShellCommits.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
begin
  TAtlasIdeCommitMessage.Install(TAtlasVcsFeatureServices.CommitMessage(AVcs, MessageAsk(AScope)));
  TAtlasIdeCommitSplit.Install(SplitServices(AScope, AVcs));
end;

class procedure TAtlasVcsShellCommits.Stop;
begin
  TAtlasIdeCommitSplit.Uninstall;
  TAtlasIdeCommitMessage.Uninstall;
end;

class procedure TAtlasVcsShellCommits.ApplySettings;
begin
  TAtlasIdeCommitMessage.ApplySettings;
  TAtlasIdeCommitSplit.ApplySettings;
end;

class procedure TAtlasVcsShellCommits.ThemeChanged;
begin
  TAtlasIdeCommitSplit.ThemeChanged;
end;

end.
