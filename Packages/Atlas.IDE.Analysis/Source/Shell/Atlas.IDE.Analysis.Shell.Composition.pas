unit Atlas.IDE.Analysis.Shell.Composition;

// Modul Analyse (#1455): einzige Unit, die die Fenster
// „Atlas-Architektur“ (#1118, teuerste Units #554), „Unit-Beziehungen“ (#593,
// Kosten einer interface-Änderung #554), „Atlas-Hotspots“ (#1354) und den Weg
// zwischen Symbolen (#1117) und die Code Lens mit Code-Metriken (#66, #1756)
// einbindet. Sie meldet in ihrer Initialisierung das
// Modul „atlas.analysis“ (Modulschalter analysis, #1454) bei der Registry von
// Base an und stellt über dessen Scope bereit:
// - die Teile Architecture, UnitRelations, Hotspots, SymbolPath und
//   MetricsLens der Feature-Tabelle,
// - Befehle (Palette), Einträge im Atlas-Menü, unter Ansicht › Atlas,
//   „Weg von hier nach …“ im Kontextmenü des Editors sowie „Unit-Beziehungen“
//   und „Abhängige Units (n)“ im Kontextmenü der Projektverwaltung (#1817; nur
//   für genau eine Unit, n aus dem gemerkten Stand) und den Assistenten
//   „Unit nach Architekturrolle“ in Datei › Neu › Weitere (#1821,
//   Atlas.IDE.Analysis.RoleUnit.Hosting.Command),
// - Hörer für Einstellungen und Thema.
// Das Feld „interface-Änderung“ im Atlas-Statusfeld setzt das Modul über
// TAtlasIdeHost und nimmt es beim Stoppen zurück. Befehle an den Server
// gehen über TAtlasIdeHost: Antworten erreichen das Modul nur, solange es
// angemeldet ist (Regel 3). Die Darstellung eines Wegs im Ergebnisfenster
// (Atlas.UI.SymbolPath.Chain) liegt in Base, weil das Ergebnisfenster sie
// zeigt; das Modell dazu in Platform (Atlas.Plugin.SymbolPath.Model). Die Werte der Metrik-Lens holt Base
// (Atlas.IDE.EditorServices.MetricsSource), weil die Atlas-Statusleiste sie ebenfalls
// liest. „Graph zeigen“ an einem Unit-Zyklus (#896) ruft
// Base über die Befehls-Id Atlas.UnitDependencies.
// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
// Die Modulklasse steht in Atlas.IDE.Analysis.Adapters.Module, Befehle und
// Menüeinträge in Atlas.IDE.Analysis.Shell.Commands. Die Features sehen Base
// nur über Foundation und Platform; was sie sonst von Base brauchen
// (Ergebnisfenster, Statusfeld, Abruf der Metriken, settings.json, neue
// Units), reicht diese Unit als Dienste herein und löst es beim Abmelden
// (#3093).

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Analysis.Shell.SettingsSection,
  System.Types,
  System.JSON,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.Results.Impact,
  Atlas.Plugin.SymbolPath.Model,
  Atlas.IDE.Foundation.ResultsWindow,
  Atlas.IDE.Foundation.Settings,
  Atlas.IDE.Analysis.Architecture.Grouping,
  Atlas.IDE.Analysis.Architecture.Hosting.Service,
  Atlas.IDE.Analysis.Architecture.Providers.Protocol,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Service,
  Atlas.IDE.Analysis.UnitRelations.Providers.Rules,
  Atlas.IDE.Analysis.Hotspots.Contract,
  Atlas.IDE.Analysis.Hotspots.Hosting.Service,
  Atlas.IDE.Analysis.Hotspots.Providers.Protocol,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Service,
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.EditorServices.MetricsSource,
  Atlas.IDE.Analysis.MetricsLens.Caption,
  Atlas.IDE.Analysis.MetricsLens.Hosting.Lens,
  Atlas.IDE.Settings.Project,
  Atlas.IDE.Problems.Files,
  Atlas.IDE.Generate.NewFile,
  Atlas.IDE.Analysis.RoleUnit.Contract,
  Atlas.IDE.Analysis.RoleUnit.Providers.Rules,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Command,
  Atlas.IDE.Analysis.Adapters.Module,
  Atlas.IDE.Analysis.Shell.Commands;

const
  /// <summary>Kennung der Metrik-Lens beim Abruf von Base.</summary>
  cMetricsLensClient = 'atlas.analysis.metricsLens';
  /// <summary>Feld im Atlas-Statusfeld für die Kosten einer interface-Änderung (#554).</summary>
  cInterfaceCostField = 'interfaceCost';

var
  GScope: IAtlasModuleScope;
  GModule: TAtlasAnalysisModule;
  GArchitectureStarted: Boolean;
  GUnitRelationsStarted: Boolean;
  GHotspotsStarted: Boolean;
  GSymbolPathStarted: Boolean;
  GMetricsLens: TAtlasAnalysisMetricsLens;

{ Gemeinsam }

function ActiveSession: TLspSession;
begin
  Result := TAtlasIdeHost.ActiveSession;
end;

/// <summary>Befehl über den einen Hintergrundbefehl von Base; startet den Server bei Bedarf.</summary>
function RunCommand(AFeature: TAtlasFeature): TAtlasArchitectureRun;
begin
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := (TAtlasIdeHost.ActiveSession <> nil) and
        TAtlasIdeHost.RunCommandAsync(GScope, AFeature, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
end;

{ Architektur (#1118) }

procedure ShowUnitRelationsOf(AFileName: string);
begin
  TAtlasIdeUnitRelations.ShowFor(AFileName);
end;

/// <summary>architecture.grouping aus settings.json (#1366).</summary>
procedure ReadArchitectureGrouping(out AResolution: Double; out AShowSlider: Boolean);
begin
  TAtlasArchitectureGroupingSettings.Read(TAtlasIdeSettings.GlobalText, AResolution, AShowSlider);
end;

/// <summary>Feinheit wie der Server in settings.json: Bericht, --architecture und get_architecture nehmen denselben
/// Wert.</summary>
procedure SaveArchitectureResolution(AValue: Double);
begin
  TAtlasIdeSettings.SaveGlobalText(TAtlasArchitectureGroupingSettings.WithResolution(TAtlasIdeSettings.GlobalText,
    AValue));
end;

procedure StartArchitecture;
var
  mServices: TAtlasArchitectureServices;
begin
  mServices := Default(TAtlasArchitectureServices);
  mServices.Run := RunCommand(TAtlasFeature.Architecture);
  mServices.Protocol := TAtlasArchitectureProtocol.Create;
  mServices.ReadGrouping := ReadArchitectureGrouping;
  mServices.SaveResolution := SaveArchitectureResolution;
  TAtlasIdeArchitecture.Install(mServices);
  // Strg+Doppelklick in der Architekturkarte zeigt die Unit dort.
  TAtlasIdeArchitecture.OnUnitRelations := ShowUnitRelationsOf;
  GArchitectureStarted := True;
end;

procedure StopArchitecture;
begin
  GArchitectureStarted := False;
  TAtlasIdeArchitecture.OnUnitRelations := nil;
  TAtlasIdeArchitecture.Uninstall;
end;

function ArchitectureStarted: Boolean;
begin
  Result := GArchitectureStarted;
end;

{ Unit-Beziehungen (#593) }

/// <summary>Antwort als JSON-Wert an ADone (nil ohne Antwort); der Wert wird danach freigegeben. Eigene Routine,
/// damit die anonyme Methode nur ADone einfängt.</summary>
function JsonAnswer(const ADone: TProc<TJSONValue>): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    var
      mValue: TJSONValue;
    begin
      mValue := nil;
      if AText <> '' then
      begin
        mValue := TJSONValue.ParseJSONValue(AText);
      end;
      try
        ADone(mValue);
      finally
        mValue.Free;
      end;
    end;
end;

/// <summary>Fragt regelmäßig nach, daher nebenläufig zum einen Hintergrundbefehl (der bliebe sonst für Architektur
/// und Co. belegt); startet keinen Server.</summary>
function UnitRelationsRun(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<TJSONValue>): Boolean;
begin
  Result := TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.UnitRelations, ACommand, AArgumentsJson,
    ATimeoutMs, JsonAnswer(ADone));
end;

procedure ShowCurrentUnit;
begin
  TAtlasGuard.Run(TAtlasFeature.UnitRelations, TAtlasIdeUnitRelations.ShowCurrent);
end;

procedure ShowCostClicked(APoint: TPoint);
begin
  ShowCurrentUnit;
end;

/// <summary>Kosten einer interface-Änderung (#554) im Atlas-Statusfeld; Klick zeigt die Abhängigkeiten.</summary>
procedure ShowInterfaceCost(const AText, AHint: string);
begin
  if AText = '' then
  begin
    TAtlasIdeHost.SetStatusField(cInterfaceCostField, '', '', nil);
  end
  else
  begin
    TAtlasIdeHost.SetStatusField(cInterfaceCostField, AText, AHint, ShowCostClicked);
  end;
end;

procedure ShowResultEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
begin
  TAtlasIdeResultsWindow.ShowEntries(ATitle, AEntries);
end;

/// <summary>Änderungen am Code von Base (IAtlasCodeEdits); nil, wenn Base sie nicht anbietet.</summary>
function CodeEdits: IAtlasCodeEdits;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasCodeEdits) do
  begin
    Result := mItem as IAtlasCodeEdits;
  end;
end;

procedure StartUnitRelations;
var
  mServices: TAtlasUnitRelationsServices;
begin
  mServices := Default(TAtlasUnitRelationsServices);
  mServices.Run := UnitRelationsRun;
  mServices.Rules := TAtlasUnitRelationsRules.Create;
  mServices.CodeEdits := CodeEdits;
  mServices.ShowEntries := ShowResultEntries;
  TAtlasIdeUnitRelations.Install(mServices);
  TAtlasIdeUnitRelations.SetCostHandler(ShowInterfaceCost);
  GUnitRelationsStarted := True;
end;

procedure StopUnitRelations;
begin
  GUnitRelationsStarted := False;
  // Base hält danach keinen Klick des Moduls mehr (Regel 3).
  TAtlasIdeHost.SetStatusField(cInterfaceCostField, '', '', nil);
  TAtlasIdeUnitRelations.Uninstall;
end;

function UnitRelationsStarted: Boolean;
begin
  Result := GUnitRelationsStarted;
end;

{ Hotspots (#1354) }

/// <summary>Nebenläufig zu anderen Befehlen, weil das Fenster nachfragt, solange der Server im Hintergrund rechnet;
/// startet den Server bei Bedarf.</summary>
function HotspotsRun(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope,
    TAtlasFeature.Hotspots, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure ShowImpactAtCursor;
begin
  // „Auswirkungen anzeigen“ (#1120) auf der Methode, auf die das Fenster den Cursor setzt.
  TAtlasIdeImpact.ShowAtCursor;
end;

procedure StartHotspots;
var
  mProtocol: IAtlasHotspotsProtocol;
begin
  mProtocol := TAtlasHotspotsProtocol.Create;
  TAtlasIdeHotspots.Install(HotspotsRun, mProtocol);
  TAtlasIdeHotspots.OnImpact := ShowImpactAtCursor;
  GHotspotsStarted := True;
end;

procedure StopHotspots;
begin
  GHotspotsStarted := False;
  TAtlasIdeHotspots.OnImpact := nil;
  TAtlasIdeHotspots.Uninstall;
end;

function HotspotsStarted: Boolean;
begin
  Result := GHotspotsStarted;
end;

{ Weg zwischen Symbolen (#1117) }

function SymbolPathRun(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := RunCommand(TAtlasFeature.SymbolPath)(ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure ShowSymbolPathMessage(ATitle, AText: string);
begin
  TAtlasIdeResultsWindow.ShowSymbolPathMessage(ATitle, AText);
end;

procedure ShowSymbolPath(const ATitle: string; const AAnswer: TAtlasSymbolPathAnswer; AShowRoute: Boolean);
begin
  TAtlasIdeResultsWindow.ShowSymbolPath(ATitle, AAnswer, AShowRoute);
end;

function ArchitectureEnabled: Boolean;
begin
  Result := TAtlasIdeArchitecture.Enabled;
end;

/// <summary>„In Architekturkarte zeigen“ im Ergebnisfenster (#1118).</summary>
procedure ShowRoute(const AUnits: TArray<string>);
begin
  TAtlasGuard.Run(TAtlasFeature.SymbolPath,
    procedure
    begin
      TAtlasIdeArchitecture.ShowRoute(AUnits);
    end);
end;

procedure StartSymbolPath;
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
  TAtlasIdeSymbolPath.Install(mServices);
  TAtlasIdeResultsWindow.OnShowRoute := ShowRoute;
  GSymbolPathStarted := True;
end;

procedure StopSymbolPath;
begin
  GSymbolPathStarted := False;
  TAtlasIdeResultsWindow.OnShowRoute := nil;
  TAtlasIdeSymbolPath.Uninstall;
end;

function SymbolPathStarted: Boolean;
begin
  Result := GSymbolPathStarted;
end;

{ Code Lens mit Code-Metriken (#66, #1756) }

procedure WantMetrics(AShow: Boolean);
begin
  if AShow then
  begin
    TAtlasEditorMetricsSource.Want(cMetricsLensClient, TAtlasMetricsDemand.Paint);
  end
  else
  begin
    TAtlasEditorMetricsSource.Want(cMetricsLensClient, TAtlasMetricsDemand.None);
  end;
end;

function MetricsVersion: Cardinal;
begin
  Result := TAtlasEditorMetricsSource.Version;
end;

function FetchedMetrics(out AFileName: string; out AMetrics: TAtlasFileMetrics): Boolean;
begin
  Result := TAtlasEditorMetricsSource.Fetched(AFileName, AMetrics);
end;

function MetricsLensAt(const AMetrics: TAtlasFileMetrics; ALine: Integer; out AName, AText: string;
  out AOver: Boolean): Boolean;
begin
  Result := TAtlasMetricsLens.LensAt(AMetrics, ALine, AName, AText, AOver);
end;

function MetricsLineMatches(ALine, AName: string): Boolean;
begin
  Result := TAtlasMetricsLens.LineMatches(ALine, AName);
end;

/// <summary>Gezeichnete Elemente von Base (#628); nil, wenn Base sie nicht anbietet.</summary>
function EditorElements: IAtlasEditorElements;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasEditorElements) do
  begin
    Result := mItem as IAtlasEditorElements;
  end;
end;

function MetricsLensParts: TAtlasMetricsLensParts;
begin
  Result := Default(TAtlasMetricsLensParts);
  Result.Want := WantMetrics;
  Result.Version := MetricsVersion;
  Result.Fetched := FetchedMetrics;
  Result.LensAt := MetricsLensAt;
  Result.LineMatches := MetricsLineMatches;
  Result.Elements := EditorElements;
end;

procedure StartMetricsLens;
begin
  GMetricsLens := TAtlasAnalysisMetricsLens.Create(MetricsLensParts);
end;

procedure StopMetricsLens;
begin
  FreeAndNil(GMetricsLens);
end;

function MetricsLensStarted: Boolean;
begin
  Result := GMetricsLens <> nil;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  // Wie bisher mit den Editorbefehlen ab dem abgesicherten Start; ihre Einstellungen prüfen die Teile selbst.
  Result := [
    TAtlasFeaturePart.AtLevel('Architecture', TAtlasSafeLevel.Safe, ArchitectureStarted, StartArchitecture,
      StopArchitecture),
    TAtlasFeaturePart.AtLevel('UnitRelations', TAtlasSafeLevel.Safe, UnitRelationsStarted, StartUnitRelations,
      StopUnitRelations),
    TAtlasFeaturePart.AtLevel('Hotspots', TAtlasSafeLevel.Safe, HotspotsStarted, StartHotspots, StopHotspots),
    TAtlasFeaturePart.AtLevel('SymbolPath', TAtlasSafeLevel.Safe, SymbolPathStarted, StartSymbolPath,
      StopSymbolPath),
    TAtlasFeaturePart.AtLevel('MetricsLens', TAtlasSafeLevel.Safe, MetricsLensStarted, StartMetricsLens,
      StopMetricsLens)];
end;

{ Unit nach Architekturrolle (#1821) }

/// <summary>JSON-Text von "rules" aus atlas.json des aktiven Projekts; '' ohne.</summary>
function ProjectRules: string;
var
  mRoot: TJSONObject;
  mRules: TJSONValue;
begin
  Result := '';
  mRoot := TAtlasProjectSettings.ReadProject;
  try
    if mRoot <> nil then
    begin
      mRules := mRoot.GetValue('rules');
      if mRules <> nil then
      begin
        Result := mRules.ToJSON;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

function GroupFiles: TArray<string>;
var
  mKey: string;
begin
  Result := TAtlasIdeProblemFiles.GroupFiles(mKey);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function CreateUnit(const AFileName, AText: string; out AError: string): Boolean;
begin
  Result := TAtlasIdeNewFile.CreateUnit(AFileName, AText, AError);
end;

/// <summary>Regeln und Dienste des Assistenten ab der Anmeldung: Er steht in Datei › Neu › Weitere, auch ohne
/// laufende Teile.</summary>
procedure UseRoleUnit;
var
  mRules: IAtlasRoleUnitRules;
  mServices: TAtlasRoleUnitServices;
begin
  mRules := TAtlasRoleUnitRules.Create;
  mServices := Default(TAtlasRoleUnitServices);
  mServices.ProjectRules := ProjectRules;
  mServices.GroupFiles := GroupFiles;
  mServices.Message := HostMessage;
  mServices.CreateUnit := CreateUnit;
  TAtlasIdeRoleUnit.Use(mRules, mServices);
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasAnalysisSettingsSection.ProvideIn(GScope);
  TAtlasAnalysisEditorSection.ProvideIn(GScope);
end;

/// <summary>codeLens.metrics (#66) an die laufende Metrik-Lens.</summary>
procedure ApplyLensSettings;
begin
  if GMetricsLens <> nil then
  begin
    GMetricsLens.ApplySettings;
  end;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasAnalysisModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasAnalysisModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasAnalysisModule.Create(AnalysisModuleParts(ApplyLensSettings));
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  ProvideSettingsSections;
  UseRoleUnit;
  GModule := mModule;
  Result := True;
end;

/// <summary>Nach dem Abmelden erreicht nichts mehr das Modul (Regel 3): Dienste des Assistenten und Teile der
/// Modulklasse lösen.</summary>
procedure ReleaseModule;
begin
  TAtlasIdeRoleUnit.Use(nil, Default(TAtlasRoleUnitServices));
  if GModule <> nil then
  begin
    GModule.ReleaseParts;
    GModule := nil;
  end;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasAnalysisModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
