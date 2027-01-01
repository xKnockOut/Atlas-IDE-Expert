/// <summary>Beiträge des Moduls Analyse für die Modulklasse: Befehle, Menüeinträge, Assistent, Einstellungen und
/// Thema.</summary>
/// <remarks>
/// Beiträge des Moduls Analyse (#1455) für die Modulklasse (Atlas.IDE.Analysis.Adapters.Module, #3093): Befehle
/// (Palette), Einträge im Atlas-Menü, unter Ansicht › Atlas, „Weg von hier nach …“ und „Unit aufteilen …“ (#2154) im
/// Kontextmenü des Editors sowie „Unit-Beziehungen“ und „Abhängige Units (n)“ im Kontextmenü der Projektverwaltung
/// (#1817), den Assistenten „Unit nach Architekturrolle“ (#1821) und Einstellungen und Thema an die Fenster. Die Shell
/// kennt die Fenster der Features; die Modulklasse bekommt nur die Methoden.</remarks>
unit Atlas.IDE.Analysis.Shell.Commands;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Analysis.Adapters.Module,
  Atlas.IDE.Analysis.Shell.Objects;

type
  /// <summary>Befehle und Beiträge des Moduls; ruft nur Dienste, die gerade laufen.</summary>
  TAtlasAnalysisCommands = class
  private
    FObjects: TAtlasAnalysisObjects;
    /// <summary>„Weg von hier nach …“ im Kontextmenü des Editors; ohne Symbol am Cursor trotzdem der Dialog („Von“
    /// lässt sich dort eintippen).</summary>
    procedure SymbolPathFromHere;
    /// <summary>Assistent „Unit nach Architekturrolle“ (#1821).</summary>
    procedure NewRoleUnit;
    /// <summary>Fenster „Atlas-Architektur“ zeigen.</summary>
    procedure ShowArchitecture;
    /// <summary>Teuerste Units in der Architekturübersicht (#554).</summary>
    procedure ShowRanking;
    /// <summary>Fenster „Unit-Beziehungen“ zeigen.</summary>
    procedure ShowUnitRelations;
    /// <summary>Fenster „Atlas-Hotspots“ zeigen.</summary>
    procedure ShowHotspots;
    /// <summary>Dialog „Weg zwischen Symbolen“ zeigen.</summary>
    procedure ShowSymbolPath;
    /// <summary>Dialog „Unit aufteilen“ zur Unit im Editor.</summary>
    procedure SplitUnit;
    /// <summary>„Unit aufteilen …“ (#2154): eigener Text des Features.</summary>
    function SplitUnitCommand: TAtlasModuleCommand;
    /// <summary>Unit-Beziehungen der Unit in der Projektverwaltung (#1817).</summary>
    procedure ShowProjectUnitRelations;
    /// <summary>Verwender der Unit in der Projektverwaltung (#1817).</summary>
    procedure ShowProjectDependents;
    /// <summary>„Abhängige Units (n)“, sobald die Zahl bekannt ist (Auswahl mit Dateinamen, Antwort gemerkt).</summary>
    function DependentsCaption: string;
    /// <summary>Befehle des Moduls.</summary>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <summary>Einstellungen an die Fenster und die Metrik-Lens.</summary>
    procedure ApplySettings;
    /// <summary>Thema der IDE an die Fenster.</summary>
    procedure ThemeChanged;
  public
    /// <summary>AObjects gehört der Komposition und lebt länger als dieses Objekt.</summary>
    constructor Create(AObjects: TAtlasAnalysisObjects);
    /// <summary>Teile der Modulklasse; gelten bis zu ihrem ReleaseParts.</summary>
    function Parts: TAtlasAnalysisModuleParts;
  end;

/// <summary>Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module,
/// #3569).</summary>
function AnalysisModuleName: string;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Commands.ProjectSelection,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.EditorCommands,
  Atlas.IDE.Analysis.Architecture.Hosting.Service,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Service,
  Atlas.IDE.Analysis.Hotspots.Hosting.Service,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Service,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Service,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Texts,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Texts,
  Atlas.IDE.Analysis.Shell.Texts;

{ Befehle }

function Command(const AId: string; ACaption: TAtlasAnalysisTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand; overload;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasAnalysisStrings.Text(ACaption);
  Result.Run := ARun;
  Result.Visible := AVisible;
end;
/// <summary>Befehl mit Beschriftung aus den Texten des Assistenten „Unit nach Architekturrolle“.</summary>
function Command(const AId: string; ACaption: TAtlasRoleUnitTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand; overload;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasRoleUnitStrings.Text(ACaption);
  Result.Run := ARun;
  Result.Visible := AVisible;
end;
function Described(const ACommand: TAtlasModuleCommand; ADescription: TAtlasAnalysisTextId): TAtlasModuleCommand;
begin
  Result := ACommand;
  Result.Description := TAtlasAnalysisStrings.Text(ADescription);
end;
// Sichtbar nach Schalter und Sicherung.
function ArchitectureVisible: Boolean;
begin
  Result := TAtlasIdeArchitecture.Enabled;
end;
function UnitRelationsVisible: Boolean;
begin
  Result := TAtlasIdeUnitRelations.Enabled;
end;
function HotspotsVisible: Boolean;
begin
  Result := TAtlasIdeHotspots.Enabled;
end;
function SymbolPathVisible: Boolean;
begin
  Result := TAtlasIdeSymbolPath.Enabled;
end;
function UnitSplitVisible: Boolean;
begin
  Result := TAtlasIdeUnitSplit.Enabled;
end;
{ Projektverwaltung (#1817) }

/// <summary>Im Kontextmenü der Projektverwaltung mit genau einer Unit; AFileName erst beim Ausführen gesetzt.
/// </summary>
function ProjectUnit(out AFileName: string): Boolean;
begin
  Result := TAtlasProjectMenuContext.Active and UnitRelationsVisible and
    TAtlasProjectMenuContext.Current.SingleUnit(AFileName);
end;
function ProjectUnitVisible: Boolean;
var
  mFileName: string;
begin
  Result := ProjectUnit(mFileName);
end;
function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;
/// <summary>Eintrag im eigenen Untermenü des Atlas-Menüs („-“ = Trennlinie).</summary>
function AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.MenuGroupAnalysis);
end;
/// <summary>Eintrag unter Ansicht › Atlas mit eigenem Text.</summary>
function ViewEntry(const ACommandId: string; ACaption: TAtlasAnalysisTextId): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.ViewMenu);
  Result.Caption := TAtlasAnalysisStrings.Text(ACaption);
end;
function MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := [
    AtlasEntry('Atlas.Architecture'),
    AtlasEntry('Atlas.Hotspots'),
    AtlasEntry('Atlas.UnitRelations'),
    AtlasEntry('Atlas.SymbolPath'),
    ViewEntry('Atlas.Architecture', TAtlasAnalysisTextId.ArchitectureViewMenu),
    ViewEntry('Atlas.Hotspots', TAtlasAnalysisTextId.HotspotsViewMenu),
    ViewEntry('Atlas.UnitRelations', TAtlasAnalysisTextId.UnitRelationsViewMenu),
    MenuEntry('Atlas.SymbolPathFromHere', TAtlasMenuPlace.EditorContext),
    MenuEntry('Atlas.SplitUnit', TAtlasMenuPlace.EditorContext),
    MenuEntry('-', TAtlasMenuPlace.ProjectContext),
    MenuEntry('Atlas.ProjectUnitRelations', TAtlasMenuPlace.ProjectContext),
    MenuEntry('Atlas.ProjectDependents', TAtlasMenuPlace.ProjectContext),
    MenuEntry('Atlas.NewRoleUnit', TAtlasMenuPlace.Gallery)];
end;
function AnalysisModuleName: string;
begin
  Result := TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.ModuleName);
end;

{ TAtlasAnalysisCommands }

constructor TAtlasAnalysisCommands.Create(AObjects: TAtlasAnalysisObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

procedure TAtlasAnalysisCommands.SymbolPathFromHere;
var
  mName: string;
  mCommands: IAtlasEditorCommands;
begin
  if (FObjects.SymbolPath = nil) or not TAtlasIdeSymbolPath.Enabled then
  begin
    Exit;
  end;
  // Ohne Editor-Funktionen kein Symbol am Cursor; der Dialog kommt trotzdem.
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorCommands, mCommands) or
    not mCommands.QualifiedNameHere(mName) then
  begin
    mName := '';
  end;
  FObjects.SymbolPath.ShowDialogFrom(mName);
end;

procedure TAtlasAnalysisCommands.NewRoleUnit;
begin
  if FObjects.RoleUnit <> nil then
  begin
    FObjects.RoleUnit.Execute;
  end;
end;

procedure TAtlasAnalysisCommands.ShowArchitecture;
begin
  if FObjects.Architecture <> nil then
  begin
    FObjects.Architecture.ShowWindow;
  end;
end;

procedure TAtlasAnalysisCommands.ShowRanking;
begin
  if FObjects.Architecture <> nil then
  begin
    FObjects.Architecture.ShowRanking;
  end;
end;

procedure TAtlasAnalysisCommands.ShowUnitRelations;
begin
  if FObjects.UnitRelations <> nil then
  begin
    FObjects.UnitRelations.ShowWindow;
  end;
end;

procedure TAtlasAnalysisCommands.ShowHotspots;
begin
  if FObjects.Hotspots <> nil then
  begin
    FObjects.Hotspots.ShowWindow;
  end;
end;

procedure TAtlasAnalysisCommands.ShowSymbolPath;
begin
  if FObjects.SymbolPath <> nil then
  begin
    FObjects.SymbolPath.ShowDialog;
  end;
end;

procedure TAtlasAnalysisCommands.SplitUnit;
begin
  if FObjects.UnitSplit <> nil then
  begin
    FObjects.UnitSplit.Execute;
  end;
end;

function TAtlasAnalysisCommands.SplitUnitCommand: TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := 'Atlas.SplitUnit';
  Result.Caption := TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitCommand);
  Result.Run := TAtlasGuard.Wrap(TAtlasFeature.UnitSplit, SplitUnit);
  Result.Visible := UnitSplitVisible;
end;

procedure TAtlasAnalysisCommands.ShowProjectUnitRelations;
var
  mFileName: string;
begin
  if (FObjects.UnitRelations <> nil) and ProjectUnit(mFileName) and (mFileName <> '') then
  begin
    FObjects.UnitRelations.ShowFor(mFileName);
  end;
end;

procedure TAtlasAnalysisCommands.ShowProjectDependents;
var
  mFileName: string;
begin
  if (FObjects.UnitRelations <> nil) and ProjectUnit(mFileName) and (mFileName <> '') then
  begin
    FObjects.UnitRelations.ShowDependents(mFileName);
  end;
end;

function TAtlasAnalysisCommands.DependentsCaption: string;
var
  mFileName: string;
  mCount: Integer;
begin
  if (FObjects.UnitRelations <> nil) and ProjectUnit(mFileName) and
    FObjects.UnitRelations.CachedDependents(mFileName, mCount) then
  begin
    Exit(TAtlasAnalysisStrings.Fmt(TAtlasAnalysisTextId.ProjectDependentsCount, [mCount]));
  end;
  Result := TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.ProjectDependents);
end;

function TAtlasAnalysisCommands.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Architekturübersicht (#1118); nur sichtbar, solange architecture.enabled an ist.
    Command('Atlas.Architecture', TAtlasAnalysisTextId.ArchitectureCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Architecture, ShowArchitecture), ArchitectureVisible),
    // Hotspots (#1354); nur sichtbar, solange hotspots.enabled an ist.
    Command('Atlas.Hotspots', TAtlasAnalysisTextId.HotspotsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Hotspots, ShowHotspots), HotspotsVisible),
    // Unit-Beziehungen (#593); am selben Schalter wie die Architektur (derselbe Uses-Graph).
    Command('Atlas.UnitRelations', TAtlasAnalysisTextId.UnitRelationsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.UnitRelations, ShowUnitRelations), UnitRelationsVisible),
    // Kosten einer interface-Änderung (#554): Verwender nach Abschnitt und verschiebbare uses der Unit im Editor,
    // dazu die teuersten Units in der Architekturübersicht.
    Command('Atlas.UnitDependencies', TAtlasAnalysisTextId.UnitDependenciesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.UnitRelations, FObjects.ShowCurrentUnit), UnitRelationsVisible),
    Command('Atlas.InterfaceCostRanking', TAtlasAnalysisTextId.InterfaceCostRankingCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Architecture, ShowRanking), ArchitectureVisible),
    // Weg zwischen Symbolen (#1117); nur sichtbar, solange navigation.symbolPath an ist.
    Command('Atlas.SymbolPath', TAtlasAnalysisTextId.SymbolPathCommand,
      TAtlasGuard.Wrap(TAtlasFeature.SymbolPath, ShowSymbolPath),
      SymbolPathVisible),
    Command('Atlas.SymbolPathFromHere', TAtlasAnalysisTextId.SymbolPathFromHere,
      TAtlasGuard.Wrap(TAtlasFeature.SymbolPath, SymbolPathFromHere), SymbolPathVisible),
    // Unit aufteilen (#2154): Dialog zur Unit im Editor; auch über die Code-Aktion des Servers.
    SplitUnitCommand,
    // Assistent in Datei › Neu › Weitere (#1821); auch in der Palette.
    Described(Command('Atlas.NewRoleUnit', TAtlasRoleUnitTextId.RoleUnitCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Generate, NewRoleUnit), nil), TAtlasAnalysisTextId.RoleUnitHint),
    // Kontextmenü der Projektverwaltung (#1817); außerhalb unsichtbar.
    Command('Atlas.ProjectUnitRelations', TAtlasAnalysisTextId.ProjectUnitRelations,
      TAtlasGuard.Wrap(TAtlasFeature.UnitRelations, ShowProjectUnitRelations), ProjectUnitVisible),
    Command('Atlas.ProjectDependents', TAtlasAnalysisTextId.ProjectDependents,
      TAtlasGuard.Wrap(TAtlasFeature.UnitRelations, ShowProjectDependents), ProjectUnitVisible)];
  // Text mit der Zahl der Verwender, sobald sie bekannt ist.
  Result[High(Result)].Caption := DependentsCaption;
end;

procedure TAtlasAnalysisCommands.ApplySettings;
begin
  // architecture.* (#1118), hotspots.* (#1354), unitRelations, codeLens.metrics (#66).
  if FObjects.Architecture <> nil then
  begin
    FObjects.Architecture.ApplySettings;
  end;
  if FObjects.Hotspots <> nil then
  begin
    FObjects.Hotspots.ApplySettings;
  end;
  if FObjects.UnitRelations <> nil then
  begin
    FObjects.UnitRelations.ApplySettings;
  end;
  if FObjects.MetricsLens <> nil then
  begin
    FObjects.MetricsLens.ApplySettings;
  end;
end;

procedure TAtlasAnalysisCommands.ThemeChanged;
begin
  if FObjects.Architecture <> nil then
  begin
    FObjects.Architecture.ThemeChanged;
  end;
  if FObjects.Hotspots <> nil then
  begin
    FObjects.Hotspots.ThemeChanged;
  end;
  if FObjects.UnitRelations <> nil then
  begin
    FObjects.UnitRelations.ThemeChanged;
  end;
end;

function TAtlasAnalysisCommands.Parts: TAtlasAnalysisModuleParts;
begin
  Result := Default(TAtlasAnalysisModuleParts);
  Result.Commands := Commands;
  Result.MenuEntries := MenuEntries;
  Result.ApplySettings := ApplySettings;
  Result.ThemeChanged := ThemeChanged;
end;

end.
