/// <summary>Begonnenes Issue für KI-Assistenten in der IDE: atlas-current-issue.json im Git-Ordner
/// nachführen.</summary>
/// <remarks>
/// Begonnenes Issue für KI-Assistenten (#2051, issues.shareWithAssistants) in
/// der IDE: TAtlasIdeIssuesStatus ruft Sync bei jeder Aktualisierung der
/// Statuszeile (nach „Beginnen“, „Beenden“, Projektwechsel und alle paar
/// Sekunden). Sync liest den Stand der Issue-Vorschau aus dem Zwischenspeicher
/// (ohne Netz), stößt höchstens alle paar Minuten eine Auffrischung im
/// Hintergrund an und schreibt &lt;gitdir&gt;/atlas-current-issue.json nur bei
/// geändertem Inhalt (TAtlasCurrentIssuePlan). So kommt ein im Tracker
/// abgehakter Punkt mit der nächsten Auffrischung in die Datei. Clear löscht
/// sie, wenn der Bereich abgeschaltet wird; beim Entladen bleibt sie wie das
/// Präfix für den Git-Hook. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CurrentIssue;

interface

uses
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  TAtlasIdeCurrentIssue = class
  private
    FContext: TAtlasIdeIssuesContext;
    FServices: TAtlasIdeIssuesServices;
    // Zuletzt bedientes Projekt und sein Git-Ordner.
    FProject: string;
    FGitDir: string;
    /// <summary>Git-Ordner des Projekts AProject (gemerkt für dasselbe Projekt); '' ohne Git.</summary>
    function GitDirFor(const AProject: string): string;
  public
    /// <summary>Über Kontext und Dienste der Sitzung.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
    /// <summary>Datei des Projekts AProject auf das aktive Issue AActive bringen.</summary>
    procedure Sync(const AProject: string; const AActive: TAtlasActiveIssue);
    /// <summary>Datei des zuletzt bedienten Projekts löschen.</summary>
    procedure Clear;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.VersionControl.GitDir.CurrentIssue,
  Atlas.IDE.Tracker.Issues.Internals.CurrentIssuePlan,
  Atlas.IDE.Tracker.Issues.Internals.Settings;

const
  cLogNotWritten = 'Meine Issues: Datei für KI-Assistenten nicht geschrieben'; // german-ok: Diagnoseprotokoll, nicht in der Oberfläche

{ TAtlasIdeCurrentIssue }

constructor TAtlasIdeCurrentIssue.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
end;

function TAtlasIdeCurrentIssue.GitDirFor(const AProject: string): string;
var
  mFolder: string;
begin
  if SameText(AProject, FProject) and (FGitDir <> '') then
  begin
    Exit(FGitDir);
  end;
  // „Gilt für“ kann ein Ordner sein, sonst eine .dproj bzw. .groupproj.
  mFolder := AProject;
  if not FContext.Environment.Files.FolderExists(mFolder) then
  begin
    mFolder := ExtractFileDir(AProject);
  end;
  Result := TAtlasCurrentIssuePlan.GitDirOf(FContext.Environment.Files, mFolder);
  if Result = '' then
  begin
    // Beim Beginnen ermittelt (Worktree), falls der Ordner selbst keinen nennt.
    Result := FContext.StateOf(AProject).GitDir;
  end;
end;

/// <summary>Fehlschlag ins Protokoll (anonym, ohne Kennung und Pfad).</summary>
procedure LogFailure(AResult: TAtlasCurrentIssueSync);
begin
  if AResult = TAtlasCurrentIssueSync.Failed then
  begin
    TAtlasGuard.Log(cLogNotWritten);
  end;
end;

procedure TAtlasIdeCurrentIssue.Sync(const AProject: string; const AActive: TAtlasActiveIssue);
var
  mSource: TAtlasCurrentIssueSource;
  mGitDir: string;
  mShare: Boolean;
begin
  if AProject = '' then
  begin
    Exit;
  end;
  mGitDir := GitDirFor(AProject);
  // Projektwechsel: Die Datei des bisherigen Projekts bleibt, sie gehört zu dessen Arbeitskopie.
  FProject := AProject;
  FGitDir := mGitDir;
  if mGitDir = '' then
  begin
    Exit;
  end;
  mShare := TAtlasTrackerIssuesSettings.Current.IssuesShareWithAssistants;
  mSource := Default(TAtlasCurrentIssueSource);
  if mShare and AActive.Active then
  begin
    mSource.Key := AActive.Key;
    mSource.Title := AActive.Title;
    mSource.Branch := AActive.Branch;
    mSource.Started := AActive.StartedUtc;
    mSource.Target := FContext.TargetOf(AProject);
    if FServices.Preview <> nil then
    begin
      // Fehlt der Stand oder ist er alt, frischt ihn Prefetch im Hintergrund auf (höchstens alle paar Minuten).
      FServices.Preview.Parts.Checklists.Prefetch(mSource.Target, AActive.Key);
      mSource.HasDetails := FServices.Preview.Parts.Lookups.Peek(mSource.Target, AActive.Key, mSource.Details);
    end;
  end;
  LogFailure(TAtlasCurrentIssuePlan.Sync(FContext.Environment.Files, mGitDir, mShare, AActive.Active,
    TAtlasCurrentIssuePlan.Build(mSource)));
end;

procedure TAtlasIdeCurrentIssue.Clear;
begin
  if FGitDir <> '' then
  begin
    LogFailure(TAtlasCurrentIssuePlan.Sync(FContext.Environment.Files, FGitDir, False, False,
      TAtlasCurrentIssue.Empty));
  end;
  FProject := '';
  FGitDir := '';
end;

end.
