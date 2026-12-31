/// <summary>Modul Tracker: meldet „atlas.tracker“ bei der Registry von Base an und stellt Teile und Zugänge über den
/// Scope bereit.</summary>
/// <remarks>
/// Modul Tracker (#1455): meldet in ihrer Initialisierung das Modul
/// „atlas.tracker“ (Modulschalter issues, #1454) bei der Registry von Base an
/// und stellt über dessen Scope bereit:
/// - die Teile der Feature-Tabelle (MyIssues, Avatars, IssueLinks,
///   IssueMentions, IssueCounts, BlameIssues, TestResults) samt Befehlen,
///   Menüeinträgen, Taste, Einstellungen und Palette
///   (Atlas.IDE.Tracker.Shell.Parts),
/// - den Zugang zum Tracker (IAtlasTrackerAccess) ab der Anmeldung, auch
///   ausgeschaltet für den Abschnitt „Issue-Tracker“ im Optionsdialog
///   (Atlas.IDE.Tracker.Shell.SettingsProvider, damit man es einstellen kann).
/// Rollen (#1455, #1443): Anmeldespeicher (TAtlasCiCredentialStore),
/// HTTP-Transporte (TAtlasCiHttpTransports) und die Anbieter (über
/// TAtlasTrackerProviders YouTrack und GitHub, über TAtlasCiProviders Jenkins,
/// GitHub Actions, GitLab CI, TeamCity) entstehen nur in dieser Unit und gehen als Schnittstellen an
/// TAtlasTrackerAccess (Atlas.IDE.Tracker.Issues.Providers.TrackerAccess) und TAtlasCiAccess
/// (Atlas.IDE.Tracker.Issues.Providers.CiAccess).
/// Ebenso Platte und Shell (#1455 Paket 2d): TAtlasTrackerLocalFiles und
/// TAtlasTrackerShellExecute erzeugt Atlas.IDE.Tracker.Shell.Environment;
/// RegisterModule ruft deren Install vor allen Teilen, ReleaseModule zuletzt Uninstall.
/// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).</remarks>
unit Atlas.IDE.Tracker.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.Plugin.Commands.Contract,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Adapters.CiCredentials,
  Atlas.Plugin.Credentials.Contract,
  Atlas.Plugin.Credentials.Providers.Windows,
  Atlas.IDE.Tracker.Issues.Providers.CiHttp,
  Atlas.IDE.Tracker.Shell.CiProviders,
  Atlas.IDE.Tracker.Shell.SettingsParts,
  Atlas.IDE.Tracker.Shell.TrackerProviders,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Tracker.Issues.Providers.CiAccess,
  Atlas.IDE.Tracker.Shell.Avatars,
  Atlas.IDE.Tracker.Shell.Parts,
  Atlas.IDE.Tracker.Shell.SettingsProvider,
  Atlas.IDE.Tracker.Shell.SettingsBranches,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Providers.TrackerAccess,
  Atlas.IDE.Tracker.Adapters.Module,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Settings,
  Atlas.IDE.Tracker.Issues.Providers.Settings,
  Atlas.IDE.Tracker.Shell.Environment;

var
  GScope: IAtlasModuleScope;

{ Adapter (nur hier) }

/// <summary>CI-Anbieter zum Namen (#763, #1435): Jenkins, GitHub Actions, GitLab CI und TeamCity
/// (TAtlasCiProviders); nil für unbekannte.</summary>
function CiProvider(const AName: string): IAtlasCiProvider;
begin
  Result := TAtlasCiProviders.ByName(AName);
end;

// Ergebnis von „Zugang … hinterlegen“: nur Meldungsansicht und sichtbar, weil es auf eine Aktion folgt.
procedure AccessNotice(AText: string);
begin
  TAtlasIdeHost.Message(AText);
  TAtlasIdeHost.ShowMessages;
end;

/// <summary>Anmeldespeicher von Windows, HTTP-Transporte und Rückfragen für beide Zugänge.</summary>
function AccessParts: TAtlasAccessParts;
var
  mStore: IAtlasCredentialStore;
begin
  Result := Default(TAtlasAccessParts);
  mStore := TAtlasWindowsCredentials.Create;
  Result.Credentials := TAtlasCiCredentialStore.Create(mStore);
  Result.Transports := TAtlasCiHttpTransports.Create;
  Result.Prompts := TAtlasTrackerShellEnvironment.Prompts();
  Result.Notice := AccessNotice;
end;

{ Anmeldung }

/// <summary>AccessParts für den Issue-Tracker: Ein neues Token gilt gleich auch für die Bilder der Personen (#2455).
/// </summary>
function TrackerAccessParts: TAtlasAccessParts;
begin
  Result := AccessParts;
  Result.TokenSaved := TAtlasTrackerShellAvatars.TokenChanged;
end;

/// <summary>Stellt ein Modul den Vertrag der Versionsverwaltung bereit (#1903)?</summary>
function VcsProvided: Boolean;
begin
  Result := Length(AtlasModuleRegistry.FindAll(IAtlasVcsService)) > 0;
end;

{ Beiträge der Teile }

function PartCommands: TArray<TAtlasModuleCommand>;
begin
  Result := TAtlasTrackerParts.Commands;
end;

function PartMenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := TAtlasTrackerParts.MenuEntries;
end;

function PartKeys: TArray<TAtlasModuleKey>;
begin
  Result := TAtlasTrackerParts.Keys;
end;

procedure PartApplySettings;
begin
  TAtlasTrackerParts.ApplySettings;
end;

function PartPaletteSource: IAtlasPaletteSource;
begin
  Result := TAtlasTrackerParts.PaletteSource;
end;

/// <summary>Was die Modulklasse von den Teilen weiterreicht.</summary>
function ModuleSources: TAtlasTrackerModuleSources;
begin
  Result := Default(TAtlasTrackerModuleSources);
  Result.Commands := PartCommands;
  Result.MenuEntries := PartMenuEntries;
  Result.Keys := PartKeys;
  Result.ApplySettings := PartApplySettings;
  Result.PaletteSource := PartPaletteSource;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasTrackerModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
  mAccess: IAtlasTrackerAccess;
  mSettings: IAtlasIssuesSettings;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasTrackerModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasTrackerModule.Create(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ModuleName), ModuleSources);
  mRef := mModule as IAtlasModule;
  // Platte und Shell vor allen Teilen: Sie lesen schon beim Start (Meldungen, Zeiterfassung, Board).
  TAtlasTrackerShellEnvironment.Install;
  GScope := mRegistry.RegisterModule(mModule);
  // Ab der Anmeldung: Der Abschnitt Issue-Tracker braucht den Zugang auch bei ausgeschaltetem Modul.
  mAccess := TAtlasTrackerAccess.Create(TAtlasTrackerProviders.Factory(), TrackerAccessParts);
  GScope.Provide(IAtlasTrackerAccess, mAccess);
  mSettings := TAtlasIssuesSettingsAccess.Create;
  TAtlasTrackerParts.Install(GScope, mAccess, TAtlasCiAccess.Create(CiProvider, AccessParts), mSettings);
  for mPart in TAtlasTrackerParts.Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasPaletteSourceProvider, mRef);
  GScope.Provide(IAtlasActivityItem, TAtlasTrackerParts.ActivityItem);
  ProvideSettings(GScope, mSettings);
  // Unterpunkt „Versionsverwaltung“ (#1903): nur, wenn ein Modul deren Vertrag bereitstellt.
  TAtlasTrackerBranchSection.Available := VcsProvided;
  Result := True;
end;

/// <summary>Modulspezifische Schritte nach dem Abmelden aus der Registry.</summary>
procedure ReleaseModule;
begin
  // Laufende Prüfungen der Optionsseite: Ihre Antwort erreicht das Modul danach nicht mehr (Regel 3).
  TAtlasIdeTrackerSettings.Release;
  TAtlasTrackerBranchSection.Available := nil;
  // Erst jetzt: Die Teile sind gestoppt, kein Hintergrund-Thread liest den Zugang mehr.
  TAtlasTrackerParts.Uninstall;
  // Zuletzt: Danach erreicht nichts mehr Platte oder Shell im Namen des Moduls (Regel 3).
  TAtlasTrackerShellEnvironment.Uninstall;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasTrackerModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  TAtlasModuleHost.Load(TAtlasTrackerModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasTrackerModule.cModuleId, HInstance, UnregisterModule);

end.
