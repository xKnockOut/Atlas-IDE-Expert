/// <summary>Komposition des Moduls Versionsverwaltung: verbindet Umsetzungen, Dienst der IDE und Features und meldet
/// das Modul an.</summary>
/// <remarks>
/// Modul Versionsverwaltung (#1891): verbindet über Shell.FeatureServices die
/// Umsetzungen für Git und SVN (Prozessläufer, Auswahl, Anbieter) mit dem Dienst
/// der IDE (TAtlasIdeVcsCore) und den Features. Sie meldet in ihrer Initialisierung das Modul
/// „atlas.vcs“ (Modulschalter vcs) bei der Registry von Base an und stellt über
/// dessen Scope bereit:
/// - den Teil „Vcs“ der Feature-Tabelle: Start setzt IAtlasVcsService und
///   IAtlasVcsDialogs (Atlas.IDE.Base.Foundation.VersionControl) bei
///   TAtlasIdeVcs (Base) ein, Stop nimmt beides zurück und hält den
///   Hintergrundlauf an (Regel 3);
/// - den Abschnitt mit dem Modulschalter vcs.enabled im Optionsdialog.
/// Serverbefehle (Index neu aufbauen nach einem Branch mit geänderten
/// Externals, #1291) laufen über TAtlasIdeHost, die Antwort nur bei offenem Scope.
/// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7). Die Modulklasse
/// (Adapters.Module), den Dienst (Adapters.Service) und die Dialoge (Adapters.Dialogs) erzeugt sie nur.</remarks>
unit Atlas.IDE.VersionControl.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.VersionControl.Shell.Commands,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Markers,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Markers,
  Atlas.IDE.VersionControl.Shell.LineChanges,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Bar,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.Branching.Hosting.Flow,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Flow,
  Atlas.Plugin.Setup.Checklist,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.CommitMessageServices,
  Atlas.IDE.VersionControl.Shell.ConflictServices,
  Atlas.IDE.VersionControl.Shell.SettingsHooks,
  Atlas.IDE.VersionControl.Shell.Service,
  Atlas.IDE.VersionControl.Shell.Dialogs,
  Atlas.IDE.VersionControl.Adapters.Module,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.VersionControl.Shell.Texts;

const
  /// <summary>Zeitlimit des Serverbefehls nach einem Branch.</summary>
  cServerCommandMs = 30000;
  /// <summary>Befehl für den Vorschlag der Commit-Nachricht (#2587) und sein Zeitlimit; er liest alle geänderten
  /// Dateien in beiden Fassungen.</summary>
  cCommitMessageCommand = 'atlas.server.commitMessage';
  cCommitMessageMs = 60000;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;

{ Dienste von Base }

/// <summary>Befehl ohne Argumente an den laufenden Server; die Antwort braucht niemand.</summary>
function ServerCommand(const ACommand: string): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope,
    TAtlasFeature.Palette, ACommand, '', cServerCommandMs, nil);
end;

/// <summary>Index neu aufbauen nach einem Branch mit geänderten Externals (#1291).</summary>
function RebuildIndex: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := ServerCommand(TAtlasSetupChecklist.cRebuildCommand);
    end;
end;

/// <summary>Vorschlag der Commit-Nachricht (#2587) nebenläufig beim Server anfragen.</summary>
function AskCommitMessage: TAtlasCommitMessageAsk;
begin
  Result :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope,
        TAtlasFeature.CommitMessage, cCommitMessageCommand, AArguments, cCommitMessageMs, ADone);
    end;
end;

{ Teil der Feature-Tabelle }

procedure StartVcs;
var
  mVcs: IAtlasVcsService;
begin
  // Aufrufe im Hintergrund; fehlt git bzw. svn, einmal eine Zeile (#571).
  TAtlasIdeVcsCore.Start(TAtlasIdeHost.Messages(), TAtlasVcsFeatureServices.Backend);
  mVcs := TAtlasVcsServiceAdapter.Create;
  TAtlasIdeBranching.Services := TAtlasVcsFeatureServices.Branching(mVcs, RebuildIndex());
  TAtlasIdeWorkingCopies.Services := TAtlasVcsFeatureServices.WorkingCopies(mVcs);
  TAtlasIdeVcs.Bind(mVcs, TAtlasVcsDialogsAdapter.Create);
  // Branch-Übersicht (#2586): Fenster „Atlas-Branches“, auch das aus dem Desktop der IDE.
  TAtlasIdeBranchOverview.Install(TAtlasVcsFeatureServices.BranchOverview(mVcs));
  TAtlasIdeCommitMessage.Install(TAtlasCommitMessageParts.Services(mVcs, AskCommitMessage()));
  // Änderungsmarken und Zeilenhistorie (#507, #1905): mit den Haken, die der Tracker schon abgelegt hat.
  TAtlasIdeLineChanges.Install(TAtlasVcsFeatureServices.LineChanges(mVcs, TAtlasIdeHost.Messages()));
  TAtlasIdeLineChanges.SetBlameHooks(TAtlasLineChangeMarks.BlameHooks);
  TAtlasLineChangeMarks.Bind(TAtlasLineChangesAdapter.Create);
  // Leiste über erzeugten Dateien (#3855).
  TAtlasIdeGeneratedFiles.Install(TAtlasVcsFeatureServices.GeneratedFiles(mVcs));
  // Merge-Konflikte im Editor (#1892).
  TAtlasIdeConflicts.Install(ConflictServices(mVcs, TAtlasIdeHost.Messages()));
  GStarted := True;
end;

procedure StopVcs;
begin
  GStarted := False;
  // Zuerst den Zugang von Base zurücknehmen: Danach erreicht kein Aufruf mehr das Modul (Regel 3).
  TAtlasIdeConflicts.Uninstall;
  TAtlasLineChangeMarks.Bind(nil);
  TAtlasIdeGeneratedFiles.Uninstall;
  TAtlasIdeLineChanges.Uninstall;
  TAtlasIdeCommitMessage.Uninstall;
  TAtlasIdeBranchOverview.Uninstall;
  TAtlasIdeVcs.Unbind;
  TAtlasIdeWorkingCopies.Services := Default(TAtlasVcsWorkingCopiesServices);
  TAtlasIdeBranching.Services := Default(TAtlasVcsBranchingServices);
  TAtlasIdeVcsCore.Stop;
  TAtlasVcsFeatureServices.ReleaseLogins;
end;

function VcsStarted: Boolean;
begin
  Result := GStarted;
end;

{ Anmeldung }

function ModuleHooks: TAtlasVcsModuleHooks;
begin
  Result := Default(TAtlasVcsModuleHooks);
  Result.Started := VcsStarted;
  Result.Reload :=
    procedure
    begin
      TAtlasIdeVcs.Reload;
    end;
  Result.ApplyFeatures :=
    procedure
    begin
      TAtlasIdeLineChanges.ApplySettings;
      TAtlasIdeGeneratedFiles.ApplySettings;
      TAtlasIdeBranchOverview.ApplySettings;
      TAtlasIdeCommitMessage.ApplySettings;
      TAtlasIdeConflicts.ApplySettings;
    end;
  Result.FeaturesThemeChanged :=
    procedure
    begin
      TAtlasIdeLineChanges.ThemeChanged;
      TAtlasIdeGeneratedFiles.ThemeChanged;
      TAtlasIdeBranchOverview.ThemeChanged;
      TAtlasIdeConflicts.ThemeChanged;
    end;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := [TAtlasFeaturePart.AtLevel('Vcs', TAtlasSafeLevel.Safe, VcsStarted, StartVcs, StopVcs)];
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasVcsModule;
  mRef, mCommands: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasVcsModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion, GScope,
    mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasVcsModule.Create(TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.ModuleName), ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  // Vertrag in der Registry (#1903): Beiträge anderer Module zum Optionsdialog (Branches zu Issues des Trackers)
  // finden darüber ihren Gastgeber. Genutzt wird der Dienst weiter über TAtlasIdeVcs, sobald der Teil läuft.
  GScope.Provide(IAtlasVcsService, TAtlasVcsServiceAdapter.Create as IAtlasVcsService);
  // Befehle „Branch anlegen …“, „Arbeitskopien“ (#1905), „Branches anzeigen“ (#2586) und „Commit-Nachricht
  // vorschlagen“ (#2587), die beiden letzten mit Menüeinträgen.
  mCommands := TAtlasVcsCommands.Create as IAtlasCommandSource;
  GScope.Provide(IAtlasCommandSource, mCommands);
  GScope.Provide(IAtlasMenuSource, mCommands);
  // Modulschalter im Optionsdialog ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen lässt.
  GScope.Provide(IAtlasSettingsSectionProvider, TAtlasIdeVcsSettings.Create as IAtlasSettingsSectionProvider);
  // Nach dem Speichern der Optionen (#1905) und beim Wechsel des Themas.
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasVcsModule.cModuleId, HInstance, nil);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
