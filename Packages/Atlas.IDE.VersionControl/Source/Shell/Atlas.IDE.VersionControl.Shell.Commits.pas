/// <summary>Verbindet Commit-Nachricht (#2587), „Atlas-Commits aufteilen“ (#2589) und „Änderungen prüfen“ (#2585) mit
/// Server, Arbeitskopie und Editor und startet daneben den lokalen Verlauf (#4005).</summary>
/// <remarks>
/// Die ersten drei fragen den laufenden Server nebenläufig zu anderen Befehlen; die Antwort kommt nur bei offenem
/// Scope des Moduls. Nachricht und Aufteilung laufen dort als Auftrag, den Shell.ServerJob zu Ende führt. Commits und
/// Änderungslisten legt der Verteiler der Arbeitskopie (IAtlasVcsCommitSplit) im Hintergrund an, mit großzügigem
/// Zeitlimit, weil Git dabei die Hooks des Projekts ausführen kann. „Änderungen prüfen“ setzt
/// Shell.ChangesCheck zusammen, den Verlauf Shell.LocalHistory. Nur die Komposition ruft sie. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Commits;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Teil des Moduls rund um Commits und den lokalen Verlauf: starten, anhalten, Einstellungen, Thema und
  /// gespeicherte Dateien.</summary>
  TAtlasVcsShellCommits = class
  public
    /// <summary>Startet alles mit dem Dienst AVcs; Antworten des Servers nur, solange AScope offen ist.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Hält alles an und gibt die Fenster frei.</summary>
    class procedure Stop; static;
    /// <summary>Übernimmt geänderte Einstellungen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf die Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Die IDE hat AFileName gespeichert.</summary>
    class procedure FileSaved(const AFileName: string); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Session,
  Atlas.IDE.VersionControl.CommitSplit.Providers.Plan,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.Shell.ChangesCheck,
  Atlas.IDE.VersionControl.Shell.CommitMessageServices,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.LocalHistory,
  Atlas.IDE.VersionControl.Shell.ServerAsk,
  Atlas.IDE.VersionControl.Shell.ServerJob;

const
  /// <summary>Befehl für den Vorschlag der Commit-Nachricht.</summary>
  cMessageCommand = 'atlas.server.commitMessage';
  /// <summary>Befehl für die Aufteilung.</summary>
  cSplitCommand = 'atlas.server.commitSplit';
  /// <summary>So lange wartet das Plugin höchstens auf eine einzelne Anfrage. Der Server antwortet unter einer Sekunde
  /// mit dem Ergebnis oder dem Stand; mehr braucht er nur, wenn alle seine Arbeitsthreads belegt sind.</summary>
  cServerMs = 60000;

/// <summary>Schickt eine Anfrage mit dem Befehl ACommand für AFeature, solange AScope offen ist.</summary>
function SendOf(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ACommand: string): TAtlasVcsServerSend;
var
  mScope: IAtlasModuleScope;
  mCommand: string;
begin
  mScope := AScope;
  mCommand := ACommand;
  Result :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasVcsServerAsk.Run(mScope, AFeature, mCommand, AArguments, cServerMs, ADone);
    end;
end;

/// <summary>Fortschritt ohne Anzeige, der den Auftrag nur so lange weiterführt, wie AWanted True liefert.</summary>
function WantedOnly(const AWanted: TFunc<Boolean>): TFunc<string, Integer, Integer, Boolean>;
var
  mWanted: TFunc<Boolean>;
begin
  mWanted := AWanted;
  Result :=
    function(AStage: string; ADone, ATotal: Integer): Boolean
    begin
      Result := mWanted();
    end;
end;

/// <summary>Anfrage der Commit-Nachricht über ASend.</summary>
function MessageAsk(const ASend: TAtlasVcsServerSend): TAtlasCommitMessageAsk;
var
  mSend: TAtlasVcsServerSend;
begin
  mSend := ASend;
  Result :=
    function(const AArguments: string; const AWanted: TFunc<Boolean>; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasVcsServerJob.Run(mSend, AArguments, WantedOnly(AWanted), ADone);
    end;
end;

/// <summary>Anfrage der Aufteilung über ASend.</summary>
function SplitAsk(const ASend: TAtlasVcsServerSend): TAtlasCommitSplitAsk;
var
  mSend: TAtlasVcsServerSend;
begin
  mSend := ASend;
  Result :=
    function(const AArguments: string; const AProgress: TAtlasCommitSplitProgress;
      const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasVcsServerJob.Run(mSend, AArguments, AProgress, ADone);
    end;
end;

/// <summary>Verteiler der Arbeitskopie zu einem Ordner, für den Hintergrund; nil ohne Git oder SVN. Das Limit gilt für
/// die Suche der Arbeitskopie; beim Aufteilen selbst nimmt der Verteiler je Aufruf von git bzw. svn
/// TAtlasVcsBranchStep.cLongTimeoutMs, weil die Hooks des Projekts laufen.</summary>
function SplitOpener(const AVcs: IAtlasVcsService): TFunc<string, IAtlasVcsCommitSplit>;
var
  mVcs: IAtlasVcsService;
  mTimeoutMs: Cardinal;
begin
  mVcs := AVcs;
  mTimeoutMs := TAtlasIdeVcsCore.TimeoutMs;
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
  Result.Ask := SplitAsk(SendOf(AScope, TAtlasFeature.CommitSplit, cSplitCommand));
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mVcs.Run(AWork, ADone);
    end;
  Result.Open := SplitOpener(AVcs);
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
  TAtlasIdeCommitMessage.Install(TAtlasCommitMessageParts.Services(AVcs,
    MessageAsk(SendOf(AScope, TAtlasFeature.CommitMessage, cMessageCommand))));
  TAtlasIdeCommitSplit.Install(SplitServices(AScope, AVcs));
  TAtlasVcsShellChangesCheck.Start(AScope, AVcs);
  TAtlasVcsShellLocalHistory.Start(AScope, AVcs);
end;

class procedure TAtlasVcsShellCommits.Stop;
begin
  TAtlasVcsShellLocalHistory.Stop;
  TAtlasVcsShellChangesCheck.Stop;
  TAtlasIdeCommitSplit.Uninstall;
  TAtlasIdeCommitMessage.Uninstall;
end;

class procedure TAtlasVcsShellCommits.ApplySettings;
begin
  TAtlasIdeCommitMessage.ApplySettings;
  TAtlasIdeCommitSplit.ApplySettings;
  TAtlasIdeChangesCheck.ApplySettings;
  TAtlasVcsShellLocalHistory.ApplySettings;
end;

class procedure TAtlasVcsShellCommits.ThemeChanged;
begin
  TAtlasIdeCommitSplit.ThemeChanged;
  TAtlasVcsShellLocalHistory.ThemeChanged;
end;

class procedure TAtlasVcsShellCommits.FileSaved(const AFileName: string);
begin
  TAtlasIdeChangesCheck.FileSaved(AFileName);
end;

end.
