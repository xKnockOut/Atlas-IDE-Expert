/// <summary>Kompositions-Unit des Moduls Analyse: meldet das Modul an und setzt seine Teile zusammen.</summary>
/// <remarks>
/// Modul Analyse (#1455): setzt die Fenster
/// „Atlas-Architektur“ (#1118, teuerste Units #554), „Unit-Beziehungen“ (#593,
/// Kosten einer interface-Änderung #554), „Atlas-Hotspots“ (#1354) und den Weg
/// zwischen Symbolen (#1117), den Dialog „Unit aufteilen“ (#2154) und die Code Lens mit Code-Metriken (#66, #1756)
/// zusammen. Sie meldet in ihrer Initialisierung das
/// Modul „atlas.analysis“ (Modulschalter analysis, #1454) bei der Registry von
/// Base an und stellt über dessen Scope bereit:
/// - die Teile Architecture, UnitRelations, Hotspots, SymbolPath, UnitSplit
///   und MetricsLens der Feature-Tabelle,
/// - Befehle (Palette), Einträge im Atlas-Menü, unter Ansicht › Atlas,
///   „Weg von hier nach …“ im Kontextmenü des Editors sowie „Unit-Beziehungen“
///   und „Abhängige Units (n)“ im Kontextmenü der Projektverwaltung (#1817; nur
///   für genau eine Unit, n aus dem gemerkten Stand) und den Assistenten
///   „Unit nach Architekturrolle“ in Datei › Neu › Weitere (#1821,
///   Atlas.IDE.Analysis.RoleUnit.Hosting.Command),
/// - Hörer für Einstellungen und Thema,
/// - die Abschnitte „Kopf“, „Metriken“ und „Abhängigkeiten“ des Reiters „Atlas“ unter dem Editor (#2654,
///   IAtlasUnitProfileSection, Atlas.IDE.Analysis.Shell.UnitProfile).
/// Das Feld „interface-Änderung“ im Atlas-Statusfeld setzt das Modul über
/// TAtlasIdeHost und nimmt es beim Stoppen zurück. Befehle an den Server
/// gehen über TAtlasIdeHost: Antworten erreichen das Modul nur, solange es
/// angemeldet ist (Regel 3). Die Darstellung eines Wegs im Ergebnisfenster
/// (Atlas.Vcl.Results.Internals.PathChain) und das Modell dazu (Atlas.Plugin.SymbolPath.Model)
/// liegen in Framework-Packages. Die Werte der Metrik-Lens holt ebenfalls eines
/// (Atlas.ToolsApi.EditorLines.MetricsSource), weil die Atlas-Statusleiste sie ebenfalls
/// liest. „Graph zeigen“ an einem Unit-Zyklus (#896) ruft
/// das Modul Editor über die Befehls-Id Atlas.UnitDependencies.
/// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
/// Die Modulklasse steht in Atlas.IDE.Analysis.Adapters.Module, Befehle und
/// Menüeinträge in Atlas.IDE.Analysis.Shell.Commands, die Dienste am Editor
/// (Metrik-Lens, Änderungen am Code, Assistent) in
/// Atlas.IDE.Analysis.Shell.EditorServices, der Teil der Unit-Beziehungen in
/// Atlas.IDE.Analysis.Shell.UnitRelations. Die Features sehen Base
/// nur über Foundation und Framework; was sie sonst von Base brauchen
/// (Ergebnisfenster, Statusfeld, Abruf der Metriken, settings.json, neue
/// Units), reicht diese Unit als Dienste herein und löst es beim Abmelden
/// (#3093).</remarks>
unit Atlas.IDE.Analysis.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Analysis.Shell.SettingsSection,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Results.Impact,
  Atlas.Plugin.SymbolPath.Model,
  Atlas.ToolsApi.Results.Window,
  Atlas.Vcl.Results.SymbolPath,
  Atlas.Plugin.Files.GlobalSettings,
  Atlas.IDE.Analysis.Architecture.Contract,
  Atlas.IDE.Analysis.Architecture.Providers.Grouping,
  Atlas.IDE.Analysis.Architecture.Hosting.Service,
  Atlas.IDE.Analysis.Architecture.Providers.Protocol,
  Atlas.IDE.Analysis.Hotspots.Contract,
  Atlas.IDE.Analysis.Hotspots.Hosting.Service,
  Atlas.IDE.Analysis.Hotspots.Providers.Protocol,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Service,
  Atlas.IDE.Analysis.MetricsLens.Hosting.Lens,
  Atlas.IDE.Analysis.Adapters.Module,
  Atlas.IDE.Analysis.Shell.Commands,
  Atlas.IDE.Analysis.Shell.UnitProfile,
  Atlas.IDE.Analysis.Shell.EditorServices,
  Atlas.IDE.Analysis.Shell.Objects,
  Atlas.IDE.Analysis.Shell.UnitRelations;

type
  /// <summary>Setzt das Modul zusammen: legt die Dienste beim Start ihres Teils an und gibt sie beim Stoppen frei.
  /// </summary>
  TAtlasAnalysisShell = class
  private
    FObjects: TAtlasAnalysisObjects;
    FCommands: TAtlasAnalysisCommands;
    FUnitRelations: TAtlasUnitRelationsShell;
    FScope: IAtlasModuleScope;
    /// <summary>Befehl über den einen Hintergrundbefehl von Base; startet den Server bei Bedarf.</summary>
    function RunCommand(AFeature: TAtlasFeature): TAtlasArchitectureRun;
    /// <summary>Strg+Doppelklick in der Architekturkarte (#593).</summary>
    procedure ShowUnitRelationsOf(AFileName: string);
    /// <summary>Nebenläufig zu anderen Befehlen, weil das Fenster nachfragt, solange der Server im Hintergrund
    /// rechnet; startet den Server bei Bedarf.</summary>
    function HotspotsRun(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
      const ADone: TProc<string>): Boolean;
    /// <summary>Suche nach dem Weg über den Hintergrundbefehl.</summary>
    function SymbolPathRun(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
      const ADone: TProc<string>): Boolean;
    /// <summary>„In Architekturkarte zeigen“ im Ergebnisfenster (#1118).</summary>
    procedure ShowRoute(const AUnits: TArray<string>);
    /// <summary>Weg im Ergebnisfenster zeigen; AShowRoute bietet die Architekturkarte an.</summary>
    procedure ShowSymbolPath(const ATitle: string; const AAnswer: TAtlasSymbolPathAnswer; AShowRoute: Boolean);
    /// <summary>Fenster „Atlas-Architektur“ starten.</summary>
    procedure StartArchitecture;
    /// <summary>Fenster „Atlas-Architektur“ stoppen.</summary>
    procedure StopArchitecture;
    /// <summary>Fenster „Atlas-Architektur“: läuft der Teil?</summary>
    function ArchitectureStarted: Boolean;
    /// <summary>Fenster „Atlas-Hotspots“ starten.</summary>
    procedure StartHotspots;
    /// <summary>Fenster „Atlas-Hotspots“ stoppen.</summary>
    procedure StopHotspots;
    /// <summary>Fenster „Atlas-Hotspots“: läuft der Teil?</summary>
    function HotspotsStarted: Boolean;
    /// <summary>Weg zwischen Symbolen starten.</summary>
    procedure StartSymbolPath;
    /// <summary>Weg zwischen Symbolen stoppen.</summary>
    procedure StopSymbolPath;
    /// <summary>Weg zwischen Symbolen: läuft der Teil?</summary>
    function SymbolPathStarted: Boolean;
    /// <summary>Dialog „Unit aufteilen“ starten.</summary>
    procedure StartUnitSplit;
    /// <summary>Dialog „Unit aufteilen“ stoppen.</summary>
    procedure StopUnitSplit;
    /// <summary>Dialog „Unit aufteilen“: läuft der Teil?</summary>
    function UnitSplitStarted: Boolean;
    /// <summary>Code Lens mit Code-Metriken starten.</summary>
    procedure StartMetricsLens;
    /// <summary>Code Lens mit Code-Metriken stoppen.</summary>
    procedure StopMetricsLens;
    /// <summary>Code Lens mit Code-Metriken: läuft der Teil?</summary>
    function MetricsLensStarted: Boolean;
    /// <summary>Teile der Feature-Tabelle; ihre Einstellungen prüfen sie selbst.</summary>
    function Parts: TArray<IAtlasFeaturePart>;
  public
    /// <summary>Noch ohne laufende Dienste.</summary>
    constructor Create;
    /// <summary>Gibt Befehle und Dienste frei.</summary>
    destructor Destroy; override;
    /// <summary>Teile für die Modulklasse.</summary>
    function ModuleParts: TAtlasAnalysisModuleParts;
    /// <summary>Teile und Assistent über AScope bereitstellen.</summary>
    procedure Provide(const AScope: IAtlasModuleScope);
  end;

var
  GScope: IAtlasModuleScope;
  GModule: TAtlasAnalysisModule;
  GShell: TAtlasAnalysisShell;

{ Gemeinsam }

function ActiveSession: TLspSession;
begin
  Result := TAtlasIdeHost.ActiveSession;
end;

/// <summary>Lesen und Schreiben von architecture.grouping (#1366).</summary>
function ArchitectureGrouping: IAtlasArchitectureGrouping;
begin
  Result := TAtlasArchitectureGroupingSettings.Create;
end;

/// <summary>architecture.grouping aus settings.json (#1366).</summary>
procedure ReadArchitectureGrouping(out AResolution: Double; out AShowSlider: Boolean);
begin
  ArchitectureGrouping.Read(TAtlasGlobalSettingsFile.Text, AResolution, AShowSlider);
end;

/// <summary>Feinheit wie der Server in settings.json: Bericht, --architecture und get_architecture nehmen denselben
/// Wert.</summary>
procedure SaveArchitectureResolution(AValue: Double);
begin
  TAtlasGlobalSettingsFile.SaveText(ArchitectureGrouping.WithResolution(TAtlasGlobalSettingsFile.Text, AValue));
end;

procedure ShowImpactAtCursor;
begin
  // „Auswirkungen anzeigen“ (#1120) auf der Methode, auf die das Fenster den Cursor setzt.
  TAtlasIdeImpact.ShowAtCursor;
end;

procedure ShowSymbolPathMessage(ATitle, AText: string);
begin
  TAtlasIdeResultsWindow.ShowSymbolPathMessage(ATitle, AText);
end;

function ArchitectureEnabled: Boolean;
begin
  Result := TAtlasIdeArchitecture.Enabled;
end;

{ TAtlasAnalysisShell }

constructor TAtlasAnalysisShell.Create;
begin
  inherited Create;
  FObjects := TAtlasAnalysisObjects.Create;
  FCommands := TAtlasAnalysisCommands.Create(FObjects);
end;

destructor TAtlasAnalysisShell.Destroy;
begin
  FreeAndNil(FUnitRelations);
  FreeAndNil(FCommands);
  FreeAndNil(FObjects);
  inherited Destroy;
end;

function TAtlasAnalysisShell.ModuleParts: TAtlasAnalysisModuleParts;
begin
  Result := FCommands.Parts;
end;

procedure TAtlasAnalysisShell.Provide(const AScope: IAtlasModuleScope);
var
  mPart: IAtlasFeaturePart;
begin
  FScope := AScope;
  // Vor den Teilen: Die Unit-Beziehungen nehmen den Takt beim Start.
  FUnitRelations := TAtlasUnitRelationsShell.Create(FObjects, AScope);
  for mPart in Parts do
  begin
    AScope.Provide(IAtlasFeaturePart, mPart);
  end;
  // Der Assistent steht in Datei › Neu › Weitere, auch ohne laufende Teile.
  FObjects.RoleUnit := NewRoleUnit;
end;

function TAtlasAnalysisShell.RunCommand(AFeature: TAtlasFeature): TAtlasArchitectureRun;
var
  mScope: IAtlasModuleScope;
begin
  mScope := FScope;
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := (TAtlasIdeHost.ActiveSession <> nil) and
        TAtlasIdeHost.RunCommandAsync(mScope, AFeature, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
end;

{ Architektur (#1118) }

procedure TAtlasAnalysisShell.ShowUnitRelationsOf(AFileName: string);
begin
  if FObjects.UnitRelations <> nil then
  begin
    FObjects.UnitRelations.ShowFor(AFileName);
  end;
end;

procedure TAtlasAnalysisShell.StartArchitecture;
var
  mServices: TAtlasArchitectureServices;
begin
  mServices := Default(TAtlasArchitectureServices);
  mServices.Run := RunCommand(TAtlasFeature.Architecture);
  mServices.Protocol := TAtlasArchitectureProtocol.Create;
  mServices.ReadGrouping := ReadArchitectureGrouping;
  mServices.SaveResolution := SaveArchitectureResolution;
  mServices.OnUnitRelations := ShowUnitRelationsOf;
  FObjects.Architecture := TAtlasIdeArchitecture.Create(mServices);
end;

procedure TAtlasAnalysisShell.StopArchitecture;
begin
  FObjects.Architecture := nil;
end;

function TAtlasAnalysisShell.ArchitectureStarted: Boolean;
begin
  Result := FObjects.Architecture <> nil;
end;

{ Hotspots (#1354) }

function TAtlasAnalysisShell.HotspotsRun(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(FScope,
    TAtlasFeature.Hotspots, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure TAtlasAnalysisShell.StartHotspots;
var
  mProtocol: IAtlasHotspotsProtocol;
begin
  mProtocol := TAtlasHotspotsProtocol.Create;
  FObjects.Hotspots := TAtlasIdeHotspots.Create(HotspotsRun, mProtocol, ShowImpactAtCursor);
end;

procedure TAtlasAnalysisShell.StopHotspots;
begin
  FObjects.Hotspots := nil;
end;

function TAtlasAnalysisShell.HotspotsStarted: Boolean;
begin
  Result := FObjects.Hotspots <> nil;
end;

{ Weg zwischen Symbolen (#1117) }

function TAtlasAnalysisShell.SymbolPathRun(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := RunCommand(TAtlasFeature.SymbolPath)(ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure TAtlasAnalysisShell.ShowRoute(const AUnits: TArray<string>);
begin
  TAtlasGuard.Run(TAtlasFeature.SymbolPath,
    procedure
    begin
      if FObjects.Architecture <> nil then
      begin
        FObjects.Architecture.ShowRoute(AUnits);
      end;
    end);
end;

procedure TAtlasAnalysisShell.ShowSymbolPath(const ATitle: string; const AAnswer: TAtlasSymbolPathAnswer;
  AShowRoute: Boolean);
var
  mShowRoute: TAtlasShowRoute;
begin
  mShowRoute := nil;
  if AShowRoute then
  begin
    mShowRoute := ShowRoute;
  end;
  TAtlasIdeResultsWindow.ShowSymbolPath(ATitle, AAnswer, mShowRoute);
end;

procedure TAtlasAnalysisShell.StartSymbolPath;
var
  mServices: TAtlasSymbolPathServices;
begin
  // Suche über den Hintergrundbefehl, Vorschläge aus der Symbolsuche.
  mServices := Default(TAtlasSymbolPathServices);
  mServices.Run := SymbolPathRun;
  mServices.SessionOf := ActiveSession;
  mServices.ShowMessage := ShowSymbolPathMessage;
  mServices.ShowPath := ShowSymbolPath;
  mServices.ArchitectureEnabled := ArchitectureEnabled;
  FObjects.SymbolPath := TAtlasIdeSymbolPath.Create(mServices);
end;

procedure TAtlasAnalysisShell.StopSymbolPath;
begin
  TAtlasIdeResultsWindow.ReleaseSymbolPath;
  FObjects.SymbolPath := nil;
end;

function TAtlasAnalysisShell.SymbolPathStarted: Boolean;
begin
  Result := FObjects.SymbolPath <> nil;
end;

{ Unit aufteilen (#2154) }

procedure TAtlasAnalysisShell.StartUnitSplit;
begin
  FObjects.UnitSplit := NewUnitSplit(FScope);
end;

procedure TAtlasAnalysisShell.StopUnitSplit;
begin
  FObjects.UnitSplit := nil;
end;

function TAtlasAnalysisShell.UnitSplitStarted: Boolean;
begin
  Result := FObjects.UnitSplit <> nil;
end;

{ Code Lens mit Code-Metriken (#66, #1756) }

procedure TAtlasAnalysisShell.StartMetricsLens;
begin
  FObjects.MetricsLens := TAtlasAnalysisMetricsLens.Create(MetricsLensParts);
end;

procedure TAtlasAnalysisShell.StopMetricsLens;
begin
  FObjects.MetricsLens := nil;
end;

function TAtlasAnalysisShell.MetricsLensStarted: Boolean;
begin
  Result := FObjects.MetricsLens <> nil;
end;

function TAtlasAnalysisShell.Parts: TArray<IAtlasFeaturePart>;
begin
  // Mit den Editorbefehlen ab dem abgesicherten Start; ihre Einstellungen prüfen die Teile selbst.
  Result := [
    TAtlasFeaturePart.AtLevel('Architecture', TAtlasSafeLevel.Safe, ArchitectureStarted, StartArchitecture,
      StopArchitecture),
    TAtlasFeaturePart.AtLevel('UnitRelations', TAtlasSafeLevel.Safe, FUnitRelations.Started,
      FUnitRelations.Start, FUnitRelations.Stop),
    TAtlasFeaturePart.AtLevel('Hotspots', TAtlasSafeLevel.Safe, HotspotsStarted, StartHotspots, StopHotspots),
    TAtlasFeaturePart.AtLevel('SymbolPath', TAtlasSafeLevel.Safe, SymbolPathStarted, StartSymbolPath,
      StopSymbolPath),
    TAtlasFeaturePart.AtLevel('UnitSplit', TAtlasSafeLevel.Safe, UnitSplitStarted, StartUnitSplit,
      StopUnitSplit),
    TAtlasFeaturePart.AtLevel('MetricsLens', TAtlasSafeLevel.Safe, MetricsLensStarted, StartMetricsLens,
      StopMetricsLens)];
end;

{ Anmelden }

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasAnalysisSettingsSection.ProvideIn(GScope);
  TAtlasAnalysisEditorSection.ProvideIn(GScope);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasAnalysisModule;
  mRef: IInterface;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasAnalysisModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  GShell := TAtlasAnalysisShell.Create;
  mModule := TAtlasAnalysisModule.Create(AnalysisModuleName, GShell.ModuleParts);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GShell.Provide(GScope);
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  ProvideSettingsSections;
  ProvideUnitProfileSections(GScope);
  GModule := mModule;
  Result := True;
end;

/// <summary>Nach dem Abmelden erreicht nichts mehr das Modul (Regel 3): Teile der Modulklasse lösen,
/// danach die Dienste freigeben.</summary>
procedure ReleaseModule;
begin
  if GModule <> nil then
  begin
    GModule.ReleaseParts;
    GModule := nil;
  end;
  FreeAndNil(GShell);
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasAnalysisModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  TAtlasModuleHost.Load(TAtlasAnalysisModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasAnalysisModule.cModuleId, HInstance, UnregisterModule);

end.
