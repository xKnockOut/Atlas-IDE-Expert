/// <summary>Komposition des Moduls Versionsverwaltung: verbindet Umsetzungen, Dienst der IDE und Features und meldet
/// das Modul an.</summary>
/// <remarks>
/// Modul Versionsverwaltung (#1891): verbindet über Shell.FeatureServices die
/// Umsetzungen für Git und SVN (Prozessläufer, Auswahl, Anbieter) mit dem Dienst
/// der IDE (IAtlasVcsEngine) und den Features. Sie meldet in ihrer Initialisierung das Modul
/// „atlas.vcs“ (Modulschalter vcs) bei der Registry von Base an und stellt über
/// dessen Scope bereit:
/// - den Teil „Vcs“ der Feature-Tabelle: Start setzt IAtlasVcsService und
///   IAtlasVcsDialogs (Atlas.IDE.Base.Foundation.VersionControl) bei
///   TAtlasIdeVcs (Base) ein, Stop nimmt beides zurück und hält den
///   Hintergrundlauf an (Regel 3);
/// - IAtlasMergeRisks (Atlas.IDE.Base.Foundation.MergeRisks, #3637): Der
///   Tracker meldet darüber das Ende eines Issues;
/// - den Teil „VcsStructureView“: Betrachter „Atlas (Struktur)“ im Verlauf der IDE (#3954), abschaltbar mit
///   vcs.structureView;
/// - den Teil „VcsShelf“: Ablage „Beiseitegelegt“ (#898), abschaltbar mit editor.shelveHunks;
/// - den Teil „VcsSessions“: Arbeitssitzung je Branch (#513), abschaltbar mit vcs.sessionPerBranch;
/// - die Befehle und Menüeinträge des Moduls, darunter „Formular vergleichen …“ (#2583) und „Änderungsmarken
///   vergleichen mit …“ (#898);
/// - den Abschnitt mit dem Modulschalter vcs.enabled im Optionsdialog.
/// Serverbefehle (Index neu aufbauen nach einem Branch mit geänderten
/// Externals, #1291) laufen über TAtlasIdeHost, die Antwort nur bei offenem Scope.
/// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7). Die Modulklasse
/// (Adapters.Module), den Dienst (Repository.Adapters.Service) und die Dialoge (Adapters.Dialogs) erzeugt sie
/// nur.</remarks>
unit Atlas.IDE.VersionControl.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.VersionControl.Shell.Commands,
  Atlas.IDE.VersionControl.Shell.EditorFeatures,
  Atlas.IDE.VersionControl.Shell.Sessions,
  Atlas.IDE.VersionControl.Shell.SettingsParts,
  Atlas.IDE.VersionControl.Shell.Shelf,
  Atlas.IDE.VersionControl.Shell.StructureView,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.Branching.Hosting.Dialogs,
  Atlas.IDE.VersionControl.Branching.Hosting.Flow,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Flow,
  Atlas.Plugin.Setup.Checklist,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.Commits,
  Atlas.IDE.VersionControl.Shell.Comparisons,
  Atlas.IDE.VersionControl.Repository.Adapters.Service,
  Atlas.IDE.VersionControl.Shell.MergeRisks,
  Atlas.IDE.VersionControl.Adapters.Dialogs,
  Atlas.IDE.VersionControl.Adapters.Module,
  Atlas.IDE.VersionControl.Shell.Texts;

const
  /// <summary>Zeitlimit des Serverbefehls nach einem Branch.</summary>
  cServerCommandMs = 30000;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;
  /// <summary>Dienste des Moduls bei Base.</summary>
  GVcsHook: IAtlasRegistration;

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

{ Teil der Feature-Tabelle }

/// <summary>Dialoge des Moduls für Base.</summary>
function NewDialogs: IAtlasVcsDialogs;
begin
  Result := TAtlasVcsDialogsAdapter.Create(TAtlasVcsBranchingDialogs.Create as IAtlasVcsBranchingDialogs,
    procedure(const AProject: string; const ADone: TProc)
    begin
      TAtlasIdeWorkingCopies.ShowFor(AProject, ADone);
    end);
end;

procedure StartVcs;
var
  mVcs: IAtlasVcsService;
begin
  // Aufrufe im Hintergrund; fehlt git bzw. svn, einmal eine Zeile (#571).
  TAtlasVcsFeatureServices.Engine.Start(TAtlasIdeHost.Messages(), TAtlasVcsFeatureServices.Backend);
  mVcs := TAtlasVcsServiceAdapter.Create;
  TAtlasIdeBranching.Services := TAtlasVcsFeatureServices.Branching(mVcs, RebuildIndex());
  TAtlasIdeWorkingCopies.Services := TAtlasVcsFeatureServices.WorkingCopies(mVcs);
  TAtlasVcsMergeRisksPart.Start(mVcs);
  GVcsHook := TAtlasIdeVcs.Provide(GScope, mVcs, NewDialogs());
  // Branch-Übersicht (#2586): Fenster „Atlas-Branches“, auch das aus dem Desktop der IDE.
  TAtlasIdeBranchOverview.Install(TAtlasVcsFeatureServices.BranchOverview(mVcs));
  // Commit-Nachricht (#2587), Fenster „Atlas-Commits aufteilen“ (#2589) und „Änderungen prüfen“ (#2585).
  TAtlasVcsShellCommits.Start(GScope, mVcs);
  // Fenster „Atlas-Vergleich“ (#2055) und „Atlas-Formularvergleich“ (#2583).
  TAtlasVcsShellComparisons.Start(GScope, mVcs);
  // Änderungsmarken (#507, #898), Leiste über erzeugten Dateien (#3855) und Merge-Konflikte (#1892) im Editor.
  TAtlasVcsShellEditorFeatures.Start(GScope, mVcs, TAtlasIdeHost.Messages());
  GStarted := True;
end;

procedure StopVcs;
begin
  GStarted := False;
  // Zuerst den Zugang von Base zurücknehmen: Danach erreicht kein Aufruf mehr das Modul (Regel 3).
  TAtlasVcsShellEditorFeatures.Stop;
  TAtlasVcsShellComparisons.Stop;
  TAtlasVcsShellCommits.Stop;
  TAtlasIdeBranchOverview.Uninstall;
  if GVcsHook <> nil then
  begin
    GVcsHook.Revoke;
    GVcsHook := nil;
  end;
  TAtlasVcsMergeRisksPart.Stop;
  TAtlasIdeWorkingCopies.Services := Default(TAtlasVcsWorkingCopiesServices);
  TAtlasIdeBranching.Services := Default(TAtlasVcsBranchingServices);
  TAtlasVcsFeatureServices.Engine.Stop;
  TAtlasVcsFeatureServices.ReleaseLogins;
end;

function VcsStarted: Boolean;
begin
  Result := GStarted;
end;

/// <summary>Betrachter „Atlas (Struktur)“ (#3954) und sein Fenster anmelden.</summary>
procedure StartStructureView;
begin
  TAtlasVcsShellStructureView.Start(GScope, TAtlasVcsServiceAdapter.Create);
end;

/// <summary>Betrachter und Fenster abmelden.</summary>
procedure StopStructureView;
begin
  TAtlasVcsShellStructureView.Stop;
end;

/// <summary>Ablage „Beiseitegelegt“ (#898) anmelden.</summary>
procedure StartShelf;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := TAtlasVcsServiceAdapter.Create;
  TAtlasVcsShellShelf.Start(mVcs, TAtlasIdeHost.Messages());
end;

/// <summary>Ablage abmelden; die Dateien bleiben liegen.</summary>
procedure StopShelf;
begin
  TAtlasVcsShellShelf.Stop;
end;

/// <summary>Arbeitssitzung je Branch (#513) beginnen.</summary>
procedure StartSessions;
begin
  TAtlasVcsShellSessions.Start(TAtlasVcsServiceAdapter.Create, TAtlasIdeHost.Messages());
end;

/// <summary>Letzten Stand speichern und die Beobachtung beenden.</summary>
procedure StopSessions;
begin
  TAtlasVcsShellSessions.Stop;
end;

{ Anmeldung }

/// <summary>Teile des Moduls für die Feature-Tabelle.</summary>
function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := TArray<IAtlasFeaturePart>.Create(
    TAtlasFeaturePart.AtLevel('Vcs', TAtlasSafeLevel.Safe, VcsStarted, StartVcs, StopVcs),
    TAtlasFeaturePart.When('VcsStructureView', TAtlasVcsShellStructureView.Wanted,
      TAtlasVcsShellStructureView.Started, StartStructureView, StopStructureView),
    TAtlasFeaturePart.When('VcsShelf', TAtlasVcsShellShelf.Wanted, TAtlasVcsShellShelf.Started, StartShelf,
      StopShelf),
    TAtlasFeaturePart.When('VcsSessions', TAtlasVcsShellSessions.Wanted, TAtlasVcsShellSessions.Started,
      StartSessions, StopSessions));
end;

/// <summary>Was das Modul nach geänderten Einstellungen, bei einem anderen Thema und einer anderen Ansicht tut.
/// </summary>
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
      // Zuerst anhalten, was jetzt ausgeschaltet ist: Die Änderungsmarken zeichnen danach neu und lassen den Knopf
      // „Beiseitelegen“ nur weg, wenn die Ablage schon abgemeldet ist.
      TAtlasFeaturePart.StopUnwanted(Parts, TAtlasSafeLevel.Normal);
      TAtlasVcsShellSessions.ApplySettings;
      TAtlasVcsMergeRisksPart.ApplySettings;
      TAtlasVcsShellEditorFeatures.ApplySettings;
      TAtlasIdeBranchOverview.ApplySettings;
      TAtlasVcsShellCommits.ApplySettings;
      TAtlasVcsShellComparisons.ApplySettings;
    end;
  Result.FeaturesThemeChanged :=
    procedure
    begin
      TAtlasVcsShellEditorFeatures.ThemeChanged;
      TAtlasVcsShellStructureView.ThemeChanged;
      TAtlasVcsShellShelf.ThemeChanged;
      TAtlasIdeBranchOverview.ThemeChanged;
      TAtlasVcsShellCommits.ThemeChanged;
      TAtlasVcsShellComparisons.ThemeChanged;
      TAtlasVcsMergeRisksPart.RefreshBar;
    end;
  Result.FeaturesViewChanged :=
    procedure
    begin
      TAtlasVcsMergeRisksPart.RefreshBar;
    end;
  Result.FileSaved :=
    procedure(AFileName: string)
    begin
      TAtlasVcsShellCommits.FileSaved(AFileName);
    end;
  Result.Commands :=
    function: TArray<TAtlasModuleCommand>
    begin
      Result := TAtlasVcsCommands.Commands;
    end;
  Result.MenuEntries :=
    function: TArray<TAtlasMenuEntry>
    begin
      Result := TAtlasVcsCommands.MenuEntries;
    end;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasVcsModule;
  mRef: IInterface;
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
  // Merge-Risiken (#3637): Der Tracker meldet das Ende eines Issues.
  TAtlasVcsMergeRisksPart.Provide(GScope);
  // Befehle des Moduls (#1905, #2583, #2585, #2586, #2587, #898, #513, #1892, #3637) mit ihren Menüeinträgen.
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  // Modulschalter im Optionsdialog ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen lässt.
  ProvideSettings(GScope);
  // Nach dem Speichern der Optionen (#1905) und beim Wechsel des Themas.
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  // Leiste der Merge-Risiken (#3637) nach einem anderen Reiter und in neuen Editorfenstern.
  GScope.Provide(IAtlasFollowsEditorView, mRef);
  // Ergebnis von „Änderungen prüfen“ (#2585) nach dem Speichern verwerfen.
  GScope.Provide(IAtlasFollowsSaves, mRef);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasVcsModule.cModuleId, HInstance, nil);
end;

initialization
  TAtlasModuleHost.Load(TAtlasVcsModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasVcsModule.cModuleId, HInstance, UnregisterModule);

end.
