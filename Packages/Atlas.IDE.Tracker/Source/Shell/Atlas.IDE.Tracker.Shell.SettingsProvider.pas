/// <summary>Abschnitt „Issue-Tracker“ und Unterpunkt „Versionsverwaltung“ im Optionsdialog mit ihren Haken zur
/// IDE.</summary>
/// <remarks>
/// Abschnitt „Issue-Tracker“ im Optionsdialog, IDE-Teil des Moduls Tracker
/// (#1455). Atlas.IDE.Tracker.Shell.SettingsParts meldet beide über TAtlasSettingsSectionSource
/// (IAtlasSettingsSectionProvider) und den Scope des Moduls an: Für jede Optionsseite legt
/// TAtlasIdeTrackerSettings ein TAtlasTrackerSettingsSection mit den Haken dazu (Hooks) an.
/// TAtlasIdeTrackerBranchSettings legt den Unterpunkt „Versionsverwaltung“
/// (TAtlasTrackerBranchSection, #1903) nur an, solange es sie gibt.
/// - Anbieter, Token und Transport kommen über IAtlasTrackerAccess aus der
///   Registry (stellt die Komposition des Moduls ab der Anmeldung bereit); ohne ihn keine Token und keine
///   Prüfung, die Seite bleibt bedienbar.
/// - „Verbindung prüfen“ (#1260), „Testen“ einer Abfrage (#1263) und „Werte vom
///   Tracker laden“ (#1266) laufen im Hintergrund
///   (IAtlasTrackerSettingsChecks;
///   Prüfung und Test höchstens 5 s, die Werte bis zu sechs Abfragen mit je
///   10 s); das Ergebnis geht nur an einen Abschnitt, der noch offen ist.
///   Das Ergebnis der Prüfung gilt je Server bis zum Entladen; Release
///   wartet auf laufende Prüfungen. Das Protokoll nennt nur Anbieter und Zustand, nie Adresse, Abfrage oder Token.
/// - Verbindung und Projekt aus der .atlas des aktiven Projekts (#486, #1261)
///   über TAtlasIdeTeamFile (Atlas.ToolsApi.Projects.TeamFile).
/// - Arbeitskopien einer Zeile „Prüfen“ (#1926) und „Vorschlagen …“ (#1929,
///   nur mit issues.suggestPaths) über TAtlasIdeTrackerPathSuggestions.</remarks>
unit Atlas.IDE.Tracker.Shell.SettingsProvider;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Tracker.Issues.Contract.SettingsChecks;

type
  TAtlasIdeTrackerSettings = class
  private class var
    /// <summary>Prüfungen aller Seiten; ihre Ergebnisse gelten bis zum Abmelden.</summary>
    FChecks: IAtlasTrackerSettingsChecks;
  public
    /// <summary>Neuer Abschnitt „Issue-Tracker“ mit seinen Haken.</summary>
    class function NewSection: IAtlasSettingsSection; static;
    /// <summary>Beim Abmelden des Moduls: auf laufende Prüfungen warten, Ergebnisse freigeben.</summary>
    class procedure Release; static;
  end;

  /// <summary>Unterpunkt „Versionsverwaltung“ (#1903): ein neuer Abschnitt je Seite, nil ohne
  /// Versionsverwaltung (TAtlasTrackerBranchSection.Available).</summary>
  TAtlasIdeTrackerBranchSettings = class
  public
    /// <summary>Neuer Unterpunkt „Versionsverwaltung“; nil ohne sie.</summary>
    class function NewSection: IAtlasSettingsSection; static;
  end;

implementation

uses
  System.UITypes,
  Vcl.Dialogs,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.Tracker.Shell.MyIssues,
  Atlas.IDE.Tracker.Shell.PathSuggestions,
  Atlas.IDE.Tracker.Shell.QueryAssist,
  Atlas.IDE.Tracker.Shell.Settings,
  Atlas.IDE.Tracker.Shell.SettingsBranches,
  Atlas.IDE.Tracker.Shell.SettingsSection,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Providers.SettingsChecks,
  Atlas.IDE.Tracker.Issues.Providers.SettingsPlan;

type
  /// <summary>Haken eines Abschnitts zur IDE.</summary>
  TAtlasTrackerSettingsWiring = class
  public
    /// <summary>Verbindung und Projekt aus der .atlas; ohne Zugang.</summary>
    class procedure WireTeam(ASection: TAtlasTrackerSettingsSection); static;
    /// <summary>„Prüfen“ und „Vorschlagen …“ der Arbeitskopien; ohne Zugang.</summary>
    class procedure WirePaths(ASection: TAtlasTrackerSettingsSection); static;
    class procedure WireProviders(ASection: TAtlasTrackerSettingsSection; const AAccess: IAtlasTrackerAccess);
      static;
    /// <summary>Zustand, Token hinterlegen und entfernen.</summary>
    class procedure WireTokens(ASection: TAtlasTrackerSettingsSection; const AAccess: IAtlasTrackerAccess;
      const AChecks: IAtlasTrackerSettingsChecks); static;
    /// <summary>Prüfung, Test einer Abfrage, Hilfe beim Tippen und Werte vom Tracker im Hintergrund.</summary>
    class procedure WireChecks(ASection: TAtlasTrackerSettingsSection; const AAccess: IAtlasTrackerAccess;
      const AChecks: IAtlasTrackerSettingsChecks); static;
  end;

/// <summary>Regeln der Prüfungen; ohne eigenen Zustand.</summary>
function Plan: IAtlasTrackerSettingsPlan;
begin
  Result := TAtlasTrackerSettingsPlan.Create;
end;

/// <summary>Tracker aus der .atlas des aktiven Projekts; False ohne Projekt oder ohne Abschnitt tracker.</summary>
function TeamTracker(out AProject: string; out ATarget: TAtlasTrackerTarget): Boolean;
var
  mTeam: TAtlasTeamSettings;
begin
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  AProject := TAtlasIdeFiles.ActiveProjectFile;
  Result := False;
  if AProject <> '' then
  begin
    mTeam := TAtlasIdeTeamFile.Read(AProject);
    Result := mTeam.Tracker.Configured;
    ATarget := TAtlasTrackerTarget.Create(mTeam.Tracker.Provider, mTeam.Tracker.Url, mTeam.Tracker.Project, '');
  end;
end;

/// <summary>Ziel für „Werte vom Tracker laden“: mit dem Projekt aus der .atlas des aktiven Projekts, wenn deren
/// Tracker derselbe Server ist (GitHub braucht owner/repo, YouTrack liest dann die Felder dieses Projekts).</summary>
function TrackerValuesTarget(const AConnection: TAtlasTrackerConnection): TAtlasTrackerTarget;
var
  mProject: string;
  mTeamTarget: TAtlasTrackerTarget;
  mConfigured: Boolean;
begin
  mConfigured := TeamTracker(mProject, mTeamTarget);
  Result := Plan.ValuesTarget(AConnection.Target, mConfigured, mTeamTarget);
end;

/// <summary>Verbindung aus dem Abschnitt tracker der .atlas des aktiven Projekts (#486); leer ohne.</summary>
function TeamTrackerConnections: TArray<TAtlasTrackerConnection>;
var
  mProject: string;
  mTarget: TAtlasTrackerTarget;
begin
  Result := nil;
  if TeamTracker(mProject, mTarget) then
  begin
    Result := TArray<TAtlasTrackerConnection>.Create(
      TAtlasTrackerConnection.FromTeamFile(Plan.TeamName(mProject), mTarget));
  end;
end;

/// <summary>Aktives Projekt, geöffnete .groupproj (wenn es darin ist) und die Zeile aus dessen .atlas (#1261).
/// </summary>
function TrackerProjectContext: TAtlasTrackerProjectContext;
var
  mProject: string;
  mTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerProjectContext.Empty;
  if TeamTracker(mProject, mTarget) then
  begin
    Result.Team := TArray<TAtlasTrackerProjectMapping>.Create(TAtlasTrackerProjectMapping.FromTeamFile(mProject,
      ChangeFileExt(ExtractFileName(mProject), ''), mTarget.Project));
  end;
  Result.ProjectFile := mProject;
  if mProject <> '' then
  begin
    Result.GroupFile := TAtlasIdeFiles.GroupOfProject(mProject);
  end;
end;

/// <summary>Anbieter, Token und Transport aus der Registry; nil ohne Kompositionswurzel.</summary>
function Access: IAtlasTrackerAccess;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasTrackerAccess) do
  begin
    if Supports(mItem, IAtlasTrackerAccess, Result) then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Ergebnis der Prüfung für ASection; hält den Abschnitt (AKeep), bis die Antwort da ist. Eigene Routine:
/// Der Rahmen der Haken hielte sonst den Abschnitt über seine eigenen Haken fest.</summary>
function CheckDone(const AKeep: IAtlasSettingsSection; ASection: TAtlasTrackerSettingsSection;
  const AConnection: TAtlasTrackerConnection): TProc;
begin
  Result :=
    procedure
    begin
      // Nur an den Abschnitt, für den geprüft wurde, solange seine Seite offen ist.
      if (AKeep <> nil) and not ASection.Closed then
      begin
        ASection.TrackerCheckDone(AConnection);
      end;
    end;
end;

/// <summary>Wie CheckDone für „Werte vom Tracker laden“.</summary>
function ValuesDone(const AKeep: IAtlasSettingsSection;
  ASection: TAtlasTrackerSettingsSection): TProc<TAtlasTrackerValueSet, string>;
begin
  Result :=
    procedure(AValues: TAtlasTrackerValueSet; AError: string)
    begin
      if (AKeep <> nil) and not ASection.Closed then
      begin
        ASection.TrackerValuesDone(AValues, AError);
      end;
    end;
end;

{ TAtlasTrackerSettingsWiring }

class procedure TAtlasTrackerSettingsWiring.WireTeam(ASection: TAtlasTrackerSettingsSection);
begin
  ASection.Hooks.OnTeam :=
    function: TArray<TAtlasTrackerConnection>
    begin
      Result := TeamTrackerConnections;
    end;
  ASection.Hooks.OnContext :=
    function: TAtlasTrackerProjectContext
    begin
      Result := TrackerProjectContext;
    end;
end;

class procedure TAtlasTrackerSettingsWiring.WirePaths(ASection: TAtlasTrackerSettingsSection);
begin
  // Das Feld prüft selbst, ob es noch offen ist.
  ASection.Hooks.OnCheckPaths :=
    procedure(const AFolders: TArray<string>; const ADone: TProc<TArray<string>>)
    begin
      TAtlasIdeTrackerPathSuggestions.Check(AFolders, ADone);
    end;
  if not TAtlasTrackerShellSettings.Current.IssuesSuggestPaths then
  begin
    Exit;
  end;
  ASection.Hooks.OnSuggestPaths :=
    function(const AMapping: TAtlasTrackerProjectMapping; out APaths: TArray<string>): Boolean
    begin
      Result := TAtlasIdeTrackerPathSuggestions.Suggest(AMapping, APaths);
    end;
end;

class procedure TAtlasTrackerSettingsWiring.WireProviders(ASection: TAtlasTrackerSettingsSection;
  const AAccess: IAtlasTrackerAccess);
var
  mNames: TArray<string>;
  mCaptions: TArray<string>;
  mProvider: IAtlasTrackerProvider;
begin
  mNames := nil;
  mCaptions := nil;
  for mProvider in AAccess.Providers do
  begin
    mNames := mNames + [mProvider.Name];
    mCaptions := mCaptions + [mProvider.Caption];
  end;
  ASection.SetTrackerProviders(mNames, mCaptions);
end;

class procedure TAtlasTrackerSettingsWiring.WireTokens(ASection: TAtlasTrackerSettingsSection;
  const AAccess: IAtlasTrackerAccess; const AChecks: IAtlasTrackerSettingsChecks);
var
  mAccess: IAtlasTrackerAccess;
  mChecks: IAtlasTrackerSettingsChecks;
begin
  mAccess := AAccess;
  mChecks := AChecks;
  ASection.Hooks.OnState :=
    function(const AConnection: TAtlasTrackerConnection): TAtlasTrackerTokenStatus
    begin
      Result := mChecks.State(mAccess, AConnection);
    end;
  ASection.Hooks.OnToken :=
    procedure(const AConnection: TAtlasTrackerConnection)
    begin
      // Derselbe verdeckte Dialog wie Atlas.TrackerLogin; leer entfernt das Token.
      if (mAccess.Provider(AConnection.Provider) <> nil) and
        mAccess.EnterToken(mAccess.Provider(AConnection.Provider), AConnection.Target) then
      begin
        mChecks.Forget(AConnection);
        TAtlasTrackerShellMyIssues.TokenEntered;
      end;
    end;
  ASection.Hooks.OnRemove :=
    procedure(const AConnection: TAtlasTrackerConnection)
    begin
      if mAccess.HasToken(AConnection.Target) and (MessageDlg(TAtlasOptionsStrings.Fmt(
        TAtlasOptionsTextId.SettingsIssuesConnectionRemoveToken, [AConnection.Target.Server]), mtConfirmation,
        [mbYes, mbNo], 0) = mrYes) then
      begin
        mAccess.RemoveToken(AConnection.Target);
        mChecks.Forget(AConnection);
        TAtlasTrackerShellMyIssues.AccessChanged;
      end;
    end;
end;

class procedure TAtlasTrackerSettingsWiring.WireChecks(ASection: TAtlasTrackerSettingsSection;
  const AAccess: IAtlasTrackerAccess; const AChecks: IAtlasTrackerSettingsChecks);
var
  mAccess: IAtlasTrackerAccess;
  mChecks: IAtlasTrackerSettingsChecks;
  mSection: TAtlasTrackerSettingsSection;
begin
  mAccess := AAccess;
  mChecks := AChecks;
  mSection := ASection;
  ASection.Hooks.OnCheck :=
    procedure(const AConnection: TAtlasTrackerConnection)
    begin
      mChecks.Check(mAccess, AConnection, CheckDone(mSection, mSection, AConnection));
    end;
  ASection.Hooks.OnQueryTest :=
    procedure(const AConnection: TAtlasTrackerConnection; const ATarget: TAtlasTrackerTarget;
      const ADone: TAtlasQueryTestDone)
    begin
      // Der Dialog prüft selbst, ob er noch offen ist.
      mChecks.TestQuery(mAccess, AConnection, ATarget, ADone);
    end;
  ASection.Hooks.OnQueryAssist :=
    function: IAtlasQueryAssist
    begin
      Result := TAtlasTrackerShellQueryAssist.Current;
    end;
  ASection.Hooks.OnValues :=
    procedure(const AConnection: TAtlasTrackerConnection; const AStateField: string)
    begin
      mChecks.LoadValues(mAccess, AConnection.Provider, TrackerValuesTarget(AConnection), AStateField,
        AConnection.GitHubProject, ValuesDone(mSection, mSection));
    end;
end;

{ TAtlasIdeTrackerSettings }

class function TAtlasIdeTrackerSettings.NewSection: IAtlasSettingsSection;
var
  mSection: TAtlasTrackerSettingsSection;
  mAccess: IAtlasTrackerAccess;
begin
  mSection := TAtlasTrackerSettingsSection.Create;
  Result := mSection;
  // Verbindung und Projekt aus der .atlas immer, Token und Prüfung nur mit dem Zugang der Kompositionswurzel.
  TAtlasTrackerSettingsWiring.WireTeam(mSection);
  TAtlasTrackerSettingsWiring.WirePaths(mSection);
  mAccess := Access;
  if mAccess <> nil then
  begin
    if FChecks = nil then
    begin
      FChecks := TAtlasTrackerSettingsChecks.Create(Plan);
    end;
    TAtlasTrackerSettingsWiring.WireProviders(mSection, mAccess);
    TAtlasTrackerSettingsWiring.WireTokens(mSection, mAccess, FChecks);
    TAtlasTrackerSettingsWiring.WireChecks(mSection, mAccess, FChecks);
  end;
end;

class procedure TAtlasIdeTrackerSettings.Release;
begin
  if FChecks <> nil then
  begin
    FChecks.Release;
    FChecks := nil;
  end;
end;

{ TAtlasIdeTrackerBranchSettings }

class function TAtlasIdeTrackerBranchSettings.NewSection: IAtlasSettingsSection;
begin
  Result := nil;
  if TAtlasTrackerBranchSection.IsAvailable then
  begin
    Result := TAtlasTrackerBranchSection.Create;
  end;
end;

end.
