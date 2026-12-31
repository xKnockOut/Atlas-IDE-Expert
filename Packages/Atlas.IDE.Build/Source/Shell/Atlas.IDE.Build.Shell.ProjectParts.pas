/// <summary>Teile des Moduls Build-Werkzeuge rund um Projekt und Projektgruppe, für die Feature-Tabelle von Base.
/// </summary>
/// <remarks>
/// Die meisten Teile sind Befehle auf Abruf und melden nur ihre Dienste an, manche dazu einen Teilnehmer an den
/// Compile-Ereignissen; sie laufen ab der Stufe Safe (nicht Minimal), ein Teil mit Schalter in den Einstellungen nur,
/// solange dieser an ist. Der saubere Neubau (#569), „Nur betroffene Projekte bauen“ (#565) und die gemerkten Stände
/// (#555) laufen nur im normalen Start; ihre Bedingung steht in ihrer Shell-Unit, und der Neubau hat als einziger einen
/// Zeitgeber. Welcher Teil welchen Schalter hat, steht am Teil. Atlas.IDE.Build.Shell.Composition fügt die Teile ihren
/// eigenen an; die Befehle dazu reicht die Unit an Atlas.IDE.Build.Shell.Commands durch.</remarks>
unit Atlas.IDE.Build.Shell.ProjectParts;

interface

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellProjectParts = class
  public
    /// <summary>Die Teile; AScope bindet die Antworten des Servers an das Modul.</summary>
    class function Parts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>; static;
    /// <summary>Läuft der Teil Projektoptionen (#525)?</summary>
    class function OptionsStarted: Boolean; static;
    /// <summary>Befehl „Projektoptionen vergleichen“.</summary>
    class procedure ShowOptions; static;
    /// <summary>Läuft der Teil Projektänderungen (#561)?</summary>
    class function ChangesStarted: Boolean; static;
    /// <summary>Befehl „Projektänderungen anzeigen“.</summary>
    class procedure ShowChanges; static;
    /// <summary>Läuft der Teil „Betroffene bauen“ (#565)?</summary>
    class function AffectedStarted: Boolean; static;
    /// <summary>Befehl „Betroffene Projekte der Gruppe bauen“.</summary>
    class procedure RunAffected; static;
    /// <summary>Ist das Merken des Stands angemeldet?</summary>
    class function SnapshotsStarted: Boolean; static;
    /// <summary>Zeigt das Fenster der gemerkten Stände.</summary>
    class procedure RunSnapshots; static;
    /// <summary>Läuft der Teil Optionssuche (#792)?</summary>
    class function SearchStarted: Boolean; static;
    /// <summary>Befehl „Optionen suchen“.</summary>
    class procedure ShowSearch; static;
    /// <summary>Läuft der Teil Bedingte Symbole (#572)?</summary>
    class function ConditionalSymbolsStarted: Boolean; static;
    /// <summary>Befehl „Bedingte Symbole“.</summary>
    class procedure ShowConditionalSymbols; static;
    /// <summary>Ist „Veraltete Versionszweige auflösen“ angemeldet?</summary>
    class function ObsoleteBranchesStarted: Boolean; static;
    /// <summary>Löst die veralteten Versionszweige des aktiven Projekts auf.</summary>
    class procedure ShowObsoleteBranches; static;
    /// <summary>Läuft der Teil Suchpfad-Doktor (#2624)?</summary>
    class function UnitSourcesStarted: Boolean; static;
    /// <summary>Befehl „Fundorte der Units“.</summary>
    class procedure ShowUnitSources; static;
    /// <summary>Läuft der Teil Pfad-Editor (#781)?</summary>
    class function PathEditorStarted: Boolean; static;
    /// <summary>Befehl „Suchpfad bearbeiten“.</summary>
    class procedure ShowPathSearch; static;
    /// <summary>Befehl „Bibliothekspfad bearbeiten“.</summary>
    class procedure ShowPathLibrary; static;
    /// <summary>Palettenquelle „option:“ (#792); nil, solange der Teil nicht läuft.</summary>
    class function SearchPaletteSource: IAtlasPaletteSource; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Build.Shell.ScopedStart,
  Atlas.IDE.Build.Shell.ProjectOptions,
  Atlas.IDE.Build.Shell.ProjectChanges,
  Atlas.IDE.Build.Shell.RuntimeFiles,
  Atlas.IDE.Build.Shell.ExeSize,
  Atlas.IDE.Build.Shell.PackageReload,
  Atlas.IDE.Build.Shell.Components,
  Atlas.IDE.Build.Shell.ProjectOptionSearch,
  Atlas.IDE.Build.Shell.PathEditor,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Shell.UnitSources,
  Atlas.IDE.Build.Shell.ConditionalSymbols,
  Atlas.IDE.Build.Shell.Affected,
  Atlas.IDE.Build.Shell.Snapshots,
  Atlas.IDE.Build.Shell.Rebuild,
  Atlas.IDE.Build.Shell.VersionInfo,
  Atlas.IDE.Build.Shell.ObsoleteBranches;

/// <summary>Teil ab Stufe Safe; AEnabled = nil: immer, sonst solange der Schalter an ist.</summary>
function SafePart(const AName: string; const AEnabled: TFunc<Boolean>; const AStarted: TFunc<Boolean>;
  const AStart, AStop: TProc): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When(AName,
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := (ALevel <> TAtlasSafeLevel.Minimal) and (not Assigned(AEnabled) or AEnabled());
    end, AStarted, AStart, AStop);
end;

/// <summary>Teile ohne Schalter: Befehle auf Abruf, teils mit einem Teilnehmer an den Compile-Ereignissen.</summary>
function PlainParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Projektoptionen vergleichen (#525): Befehl auf Abruf, nur die Dienste; kein Schalter nötig.
    SafePart('ProjectOptions', nil, TAtlasBuildShellProjectOptions.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellProjectOptions.Start, AScope), TAtlasBuildShellProjectOptions.Stop),
    // Projektänderungen (#561): der Teil hält nur beim Öffnen den Stand der Projekte fest.
    SafePart('ProjectChanges', nil, TAtlasBuildShellProjectChanges.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellProjectChanges.Start, AScope), TAtlasBuildShellProjectChanges.Stop),
    // Laufzeitdateien (#573): Befehl auf Abruf; der Teilnehmer an den Compile-Ereignissen prüft die Einstellung
    // build.runtimeFilesAfterRelease bei jedem Build.
    SafePart('RuntimeFiles', nil, TAtlasBuildShellRuntimeFiles.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellRuntimeFiles.Start, AScope), TAtlasBuildShellRuntimeFiles.Stop),
    // Größe der exe nach Units (#559): Befehl auf Abruf; der Teilnehmer an den Compile-Ereignissen prüft die
    // Einstellung build.analyzeExeSize bei jedem Build.
    SafePart('ExeSize', nil, TAtlasBuildShellExeSize.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellExeSize.Start, AScope), TAtlasBuildShellExeSize.Stop),
    // Design-Packages beim Bauen neu laden (#534): der Teilnehmer prüft die Einstellung build.reloadPackages bei
    // jedem Build.
    SafePart('PackageReload', nil, TAtlasBuildShellPackageReload.Started, TAtlasBuildShellPackageReload.Start,
      TAtlasBuildShellPackageReload.Stop)];
end;

/// <summary>Teile, die ein Schalter der Einstellungen an- und ausschaltet.</summary>
function SwitchedParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Fenster „Atlas Components“ (#3618): Stückliste des aktiven Projekts, solange build.componentsWindow an ist.
    SafePart('Components',
      function: Boolean
      begin
        Result := TAtlasBuildShellSettings.Current.BuildComponentsWindow;
      end, TAtlasBuildShellComponents.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellComponents.Start, AScope), TAtlasBuildShellComponents.Stop),
    // Optionssuche (#792): Befehl auf Abruf und Präfix „option:“ der Palette, solange dialogs.projectOptionsSearch an
    // ist; kein Zeitgeber, nur die Dienste.
    SafePart('ProjectOptionSearch',
      function: Boolean
      begin
        Result := TAtlasBuildShellSettings.Current.DialogsProjectOptionsSearch;
      end, TAtlasBuildShellProjectOptionSearch.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellProjectOptionSearch.Start, AScope),
      TAtlasBuildShellProjectOptionSearch.Stop),
    // Pfad-Editor (#781): zwei Befehle auf Abruf, solange dialogs.pathEditor an ist; kein Zeitgeber, nur die Dienste.
    SafePart('PathEditor',
      function: Boolean
      begin
        Result := TAtlasBuildShellSettings.Current.DialogsPathEditor;
      end, TAtlasBuildShellPathEditor.Started, TAtlasBuildShellPathEditor.Start,
      TAtlasBuildShellPathEditor.Stop),
    // Suchpfad-Doktor (#2624): Befehl auf Abruf, solange build.searchPathDoctor an ist; kein Zeitgeber, nur die
    // Dienste.
    SafePart('UnitSources',
      function: Boolean
      begin
        Result := TAtlasBuildShellSettings.Current.BuildSearchPathDoctor;
      end, TAtlasBuildShellUnitSources.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellUnitSources.Start, AScope), TAtlasBuildShellUnitSources.Stop),
    // Bedingte Symbole (#572): Befehl auf Abruf, solange build.conditionalSymbols an ist; kein Zeitgeber, nur die
    // Dienste.
    SafePart('ConditionalSymbols',
      function: Boolean
      begin
        Result := TAtlasBuildShellSettings.Current.BuildConditionalSymbols;
      end, TAtlasBuildShellConditionalSymbols.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellConditionalSymbols.Start, AScope),
      TAtlasBuildShellConditionalSymbols.Stop),
    // Versionsinfo (#790): Befehl auf Abruf und die Buildnummer nach dem Build, solange dialogs.versionInfo an ist.
    SafePart('VersionInfo',
      function: Boolean
      begin
        Result := TAtlasBuildShellSettings.Current.DialogsVersionInfo;
      end, TAtlasBuildShellVersionInfo.Started, TAtlasBuildShellVersionInfo.Start,
      TAtlasBuildShellVersionInfo.Stop),
    // Veraltete Versionszweige (#574): Befehl, solange build.obsoleteBranches an ist.
    SafePart('ObsoleteBranches',
      function: Boolean
      begin
        Result := TAtlasBuildShellSettings.Current.BuildObsoleteBranches;
      end, TAtlasBuildShellObsoleteBranches.Started,
      TAtlasScopedStart.Bind(TAtlasBuildShellObsoleteBranches.Start, AScope), TAtlasBuildShellObsoleteBranches.Stop)];
end;

{ TAtlasBuildShellProjectParts }

class function TAtlasBuildShellProjectParts.Parts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := PlainParts(AScope) + SwitchedParts(AScope);
  Result := Result + [
    // Sauberer Neubau, wenn der Make nicht reicht (#569): Teilnehmer an den Compile-Ereignissen und ein Zeitgeber (alle
    // 5 s eine Frage an den Server), solange build.autoRebuild nicht never ist.
    TAtlasBuildShellRebuild.Part(AScope),
    // Nur betroffene Projekte der Gruppe bauen (#565): ein Befehl auf Abruf.
    TAtlasBuildShellAffected.Part(AScope),
    // Was hat den Build kaputt gemacht? (#555): Schnappschüsse nach erfolgreichen Builds, Befehl auf Abruf.
    TAtlasBuildShellSnapshots.Part(AScope)];
end;

class function TAtlasBuildShellProjectParts.OptionsStarted: Boolean;
begin
  Result := TAtlasBuildShellProjectOptions.Started;
end;

class procedure TAtlasBuildShellProjectParts.ShowOptions;
begin
  TAtlasBuildShellProjectOptions.Show;
end;

class function TAtlasBuildShellProjectParts.ChangesStarted: Boolean;
begin
  Result := TAtlasBuildShellProjectChanges.Started;
end;

class procedure TAtlasBuildShellProjectParts.ShowChanges;
begin
  TAtlasBuildShellProjectChanges.Show;
end;

class function TAtlasBuildShellProjectParts.AffectedStarted: Boolean;
begin
  Result := TAtlasBuildShellAffected.Started;
end;

class procedure TAtlasBuildShellProjectParts.RunAffected;
begin
  TAtlasBuildShellAffected.Run;
end;

class function TAtlasBuildShellProjectParts.SnapshotsStarted: Boolean;
begin
  Result := TAtlasBuildShellSnapshots.Started;
end;

class procedure TAtlasBuildShellProjectParts.RunSnapshots;
begin
  TAtlasBuildShellSnapshots.Show;
end;

class function TAtlasBuildShellProjectParts.SearchStarted: Boolean;
begin
  Result := TAtlasBuildShellProjectOptionSearch.Started;
end;

class procedure TAtlasBuildShellProjectParts.ShowSearch;
begin
  TAtlasBuildShellProjectOptionSearch.Show;
end;

class function TAtlasBuildShellProjectParts.ConditionalSymbolsStarted: Boolean;
begin
  Result := TAtlasBuildShellConditionalSymbols.Started;
end;

class procedure TAtlasBuildShellProjectParts.ShowConditionalSymbols;
begin
  TAtlasBuildShellConditionalSymbols.Show;
end;

class function TAtlasBuildShellProjectParts.UnitSourcesStarted: Boolean;
begin
  Result := TAtlasBuildShellUnitSources.Started;
end;

class procedure TAtlasBuildShellProjectParts.ShowUnitSources;
begin
  TAtlasBuildShellUnitSources.Show;
end;

class function TAtlasBuildShellProjectParts.PathEditorStarted: Boolean;
begin
  Result := TAtlasBuildShellPathEditor.Started;
end;

class procedure TAtlasBuildShellProjectParts.ShowPathSearch;
begin
  TAtlasBuildShellPathEditor.ShowSearch;
end;

class procedure TAtlasBuildShellProjectParts.ShowPathLibrary;
begin
  TAtlasBuildShellPathEditor.ShowLibrary;
end;

class function TAtlasBuildShellProjectParts.SearchPaletteSource: IAtlasPaletteSource;
begin
  Result := TAtlasBuildShellProjectOptionSearch.PaletteSource;
end;

class function TAtlasBuildShellProjectParts.ObsoleteBranchesStarted: Boolean;
begin
  Result := TAtlasBuildShellObsoleteBranches.Started;
end;

class procedure TAtlasBuildShellProjectParts.ShowObsoleteBranches;
begin
  TAtlasBuildShellObsoleteBranches.Show;
end;

end.
