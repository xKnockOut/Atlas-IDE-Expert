/// <summary>Die IDE für den Ablauf von „Weiterarbeiten“: Einstellungen, Uhr, Editor, Zusammenfassungen und
/// Abfragen.</summary>
/// <remarks>
/// Die IDE für den Ablauf von „Weiterarbeiten“ (#755, TAtlasContinueWork):
/// Einstellungen, Uhr, Editor und Projekte (Atlas.IDE.Welcome.Adapters.Continue.Internals.Editor),
/// Projekt-Zusammenfassungen der IDE, Abfragen der Versionsverwaltung im
/// Hintergrund (TAtlasIdeVcs), Texte und Meldungen. Eingehende Commits holt
/// fetch mit eigenem Zeitlimit; Zugangsdaten fragt der Anbieter nie ab.</remarks>
unit Atlas.IDE.Welcome.Adapters.Continue.Host;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Page.Contract.Access;

type
  TAtlasIdeContinueHost = class(TInterfacedObject, IAtlasContinueHost)
  private
    // Regeln, Bereiche und Einstellungen; reicht die Shell herein.
    FPage: TAtlasPageAccess;
    FMessage: TAtlasMessageSink;
  public
    /// <summary>APage: Regeln, Bereiche und Einstellungen; AMessage: Zeile in die Meldungsansicht.</summary>
    constructor Create(const APage: TAtlasPageAccess; const AMessage: TProc<string>);
    /// <inheritdoc/>
    function Settings: TAtlasContinueSettings;
    /// <inheritdoc/>
    function Ticks: UInt64;
    /// <inheritdoc/>
    function NowUtc: TDateTime;
    /// <inheritdoc/>
    function CurrentTarget: string;
    /// <inheritdoc/>
    function TargetOf(const AFileName: string): string;
    /// <inheritdoc/>
    function TakeSnapshot(AChanges: TDictionary<string, TAtlasWorkTab>): TAtlasContinueSnapshot;
    /// <inheritdoc/>
    function RecentProjects: TArray<string>;
    /// <inheritdoc/>
    function LoadSummary(const ATarget: string; out ASummary: TAtlasProjectSummary): Boolean;
    /// <inheritdoc/>
    procedure UpdateSummary(const ATarget: string; const AChange: TAtlasContinueSummaryChange);
    /// <inheritdoc/>
    function QueryHead(const AFolder: string; const ADone: TAtlasContinueHeadDone): Boolean;
    /// <inheritdoc/>
    function QueryIncoming(const ARequest: TAtlasContinueIncomingRequest;
      const ADone: TAtlasContinueIncomingDone): Boolean;
    /// <inheritdoc/>
    function MainBranchOf(const AProject: string): string;
    /// <inheritdoc/>
    function FileExists(const AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure EnsureProject(const AProject: string);
    /// <inheritdoc/>
    procedure OpenTab(const ATab: TAtlasWorkTab);
    /// <inheritdoc/>
    function Text(AText: TAtlasContinueText; const AArgument: string): string;
    /// <inheritdoc/>
    procedure Say(const AText: string);
    /// <inheritdoc/>
    procedure Changed;
  end;

implementation

uses
  Winapi.Windows,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Welcome.Core.Texts,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Welcome.Adapters.Continue.Internals.Editor,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Contract.Work,
  Atlas.IDE.Welcome.Foundation.Settings,
  Atlas.Plugin.Settings.Access;

/// <summary>Im Hintergrund: eingehende Commits abfragen.</summary>
function ProbeIncoming(const ASteps: IAtlasContinueStepRules; const ARequest: TAtlasContinueIncomingRequest;
  out AFound: TAtlasContinueIncoming): Boolean;
var
  mProbe: TAtlasContinueProbe;
  mDir: string;
  mFetch: IAtlasVersionControl;
begin
  mProbe := TAtlasContinueProbe.Create(ARequest.Project, ARequest.MainBranch, ARequest.State, ARequest.Stamp);
  mDir := ExtractFileDir(ARequest.Project);
  mFetch := nil;
  if ARequest.Fetch then
  begin
    mFetch := TAtlasIdeVcs.ForFolder(mDir, cAtlasContinueFetchTimeoutMs);
  end;
  Result := ASteps.ProbeIncoming(TAtlasIdeVcs.ForFolder(mDir, cAtlasContinueCallTimeoutMs),
    mFetch, mProbe, AFound);
end;

{ TAtlasIdeContinueHost }

constructor TAtlasIdeContinueHost.Create(const APage: TAtlasPageAccess; const AMessage: TProc<string>);
begin
  inherited Create;
  FPage := APage;
  FMessage := TAtlasMessageSink.Create(AMessage);
end;

function TAtlasIdeContinueHost.Settings: TAtlasContinueSettings;
var
  mWelcome: TAtlasWelcomeValues;
begin
  mWelcome := FPage.Settings.Current();
  Result := Default(TAtlasContinueSettings);
  Result.WelcomePage := TAtlasSettings.Current.WelcomePage;
  Result.Continue := mWelcome.WelcomePageContinue;
  Result.Incoming := mWelcome.WelcomePageContinueIncoming;
  Result.Fetch := mWelcome.WelcomePageContinueFetch;
  Result.Count := mWelcome.WelcomePageContinueCount;
end;

function TAtlasIdeContinueHost.Ticks: UInt64;
begin
  Result := GetTickCount64;
end;

function TAtlasIdeContinueHost.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function TAtlasIdeContinueHost.CurrentTarget: string;
begin
  Result := TAtlasIdeContinueEditor.CurrentTarget;
end;

function TAtlasIdeContinueHost.TargetOf(const AFileName: string): string;
begin
  Result := TAtlasIdeContinueEditor.TargetOf(AFileName);
end;

function TAtlasIdeContinueHost.TakeSnapshot(AChanges: TDictionary<string, TAtlasWorkTab>): TAtlasContinueSnapshot;
begin
  Result := TAtlasIdeContinueEditor.TakeSnapshot(FPage.Steps, AChanges);
end;

function TAtlasIdeContinueHost.RecentProjects: TArray<string>;
begin
  Result := nil;
  try
    Result := FPage.Projects.Closed();
  except
    // Registry nicht lesbar: leere Liste statt eines Fehlers in der Willkommensseite.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
end;

function TAtlasIdeContinueHost.LoadSummary(const ATarget: string; out ASummary: TAtlasProjectSummary): Boolean;
begin
  Result := TAtlasProjectSummaries.Load(TAtlasIdeProjectSummaries.Folder, ATarget, ASummary);
end;

procedure TAtlasIdeContinueHost.UpdateSummary(const ATarget: string; const AChange: TAtlasContinueSummaryChange);
var
  mChange: TAtlasContinueSummaryChange;
begin
  mChange := AChange;
  TAtlasProjectSummaries.Update(TAtlasIdeProjectSummaries.Folder, ATarget,
    procedure(var ASummary: TAtlasProjectSummary)
    begin
      mChange(ASummary);
    end);
end;

function TAtlasIdeContinueHost.QueryHead(const AFolder: string; const ADone: TAtlasContinueHeadDone): Boolean;
var
  mDir: string;
  mOk: Boolean;
  mHead: TAtlasWorkState;
  mDone: TAtlasContinueHeadDone;
begin
  mDir := AFolder;
  mDone := ADone;
  mOk := False;
  mHead := TAtlasWorkState.Empty;
  Result := TAtlasIdeVcs.Run(
    procedure
    begin
      mOk := FPage.Steps.ProbeHead(TAtlasIdeVcs.ForFolder(mDir, cAtlasContinueCallTimeoutMs),
        mHead);
    end,
    procedure
    begin
      mDone(mOk, mHead);
    end);
end;

function TAtlasIdeContinueHost.QueryIncoming(const ARequest: TAtlasContinueIncomingRequest;
  const ADone: TAtlasContinueIncomingDone): Boolean;
var
  mRequest: TAtlasContinueIncomingRequest;
  mOk: Boolean;
  mFound: TAtlasContinueIncoming;
  mDone: TAtlasContinueIncomingDone;
begin
  mRequest := ARequest;
  mDone := ADone;
  mOk := False;
  mFound := Default(TAtlasContinueIncoming);
  Result := TAtlasIdeVcs.Run(
    procedure
    begin
      mOk := ProbeIncoming(FPage.Steps, mRequest, mFound);
    end,
    procedure
    begin
      mDone(mOk, mFound);
    end);
end;

function TAtlasIdeContinueHost.MainBranchOf(const AProject: string): string;
begin
  // .atlas und Gruppe im Hauptthread.
  if SameText(ExtractFileExt(AProject), '.groupproj') then
  begin
    Result := TAtlasIdeVcs.MainBranchOf(AProject, AProject);
  end
  else
  begin
    Result := TAtlasIdeVcs.MainBranchOf(AProject, TAtlasIdeFiles.GroupOfProject(AProject));
  end;
end;

function TAtlasIdeContinueHost.FileExists(const AFileName: string): Boolean;
begin
  Result := System.SysUtils.FileExists(AFileName);
end;

procedure TAtlasIdeContinueHost.EnsureProject(const AProject: string);
begin
  TAtlasIdeContinueEditor.EnsureProject(AProject);
end;

procedure TAtlasIdeContinueHost.OpenTab(const ATab: TAtlasWorkTab);
begin
  TAtlasIdeContinueEditor.OpenTab(ATab);
end;

function TAtlasIdeContinueHost.Text(AText: TAtlasContinueText; const AArgument: string): string;
begin
  case AText of
    TAtlasContinueText.Disabled:
      Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeContinueDisabled);
    TAtlasContinueText.Nothing:
      Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeContinueNothing);
    TAtlasContinueText.ProjectMissing:
      Result := TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeProjectsMissing, [AArgument]);
  else
    Result := TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeContinueMissing, [AArgument]);
  end;
end;

procedure TAtlasIdeContinueHost.Say(const AText: string);
begin
  FMessage.Say(AText);
end;

procedure TAtlasIdeContinueHost.Changed;
begin
  FPage.Sections.Changed(TAtlasWelcomeIds.cContinue);
end;

end.
