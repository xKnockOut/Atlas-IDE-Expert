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
  System.SysUtils,
  Atlas.IDE.Analysis.Adapters.Module;

/// <summary>Teile der Modulklasse; AApplyLensSettings gibt geänderte Einstellungen an die laufende Metrik-Lens.
/// </summary>
function AnalysisModuleParts(const AApplyLensSettings: TProc): TAtlasAnalysisModuleParts;
/// <summary>Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module,
/// #3569).</summary>
function AnalysisModuleName: string;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Commands.ProjectSelection,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.EditorCommands,
  Atlas.IDE.Analysis.Architecture.Hosting.Service,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Command,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Service,
  Atlas.IDE.Analysis.Hotspots.Hosting.Service,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Service,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Service,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Texts,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Texts,
  Atlas.IDE.Analysis.Shell.Texts;

/// <summary>„Weg von hier nach …“ im Kontextmenü des Editors; ohne Symbol am Cursor trotzdem der Dialog („Von“
/// lässt sich dort eintippen).</summary>
procedure SymbolPathFromHere;
var
  mName: string;
  mCommands: IAtlasEditorCommands;
begin
  if not TAtlasIdeSymbolPath.Enabled then
  begin
    Exit;
  end;
  // Ohne Editor-Funktionen kein Symbol am Cursor; der Dialog kommt trotzdem.
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorCommands, mCommands) or
    not mCommands.QualifiedNameHere(mName) then
  begin
    mName := '';
  end;
  TAtlasIdeSymbolPath.ShowDialogFrom(mName);
end;

/// <summary>Unit-Beziehungen der Unit im Editor (#593), abgesichert.</summary>
procedure ShowCurrentUnit;
begin
  TAtlasGuard.Run(TAtlasFeature.UnitRelations, TAtlasIdeUnitRelations.ShowCurrent);
end;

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
/// <summary>Assistent „Unit nach Architekturrolle“ (#1821).</summary>
procedure NewRoleUnit;
begin
  TAtlasIdeRoleUnit.Execute;
end;
function Described(const ACommand: TAtlasModuleCommand; ADescription: TAtlasAnalysisTextId): TAtlasModuleCommand;
begin
  Result := ACommand;
  Result.Description := TAtlasAnalysisStrings.Text(ADescription);
end;
// Sichtbar nach Schalter und Sicherung, wie bisher im Atlas-Menü.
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
procedure ShowArchitecture;
begin
  TAtlasIdeArchitecture.ShowWindow;
end;
procedure ShowRanking;
begin
  TAtlasIdeArchitecture.ShowRanking;
end;
procedure ShowUnitRelations;
begin
  TAtlasIdeUnitRelations.ShowWindow;
end;
procedure ShowHotspots;
begin
  TAtlasIdeHotspots.ShowWindow;
end;
procedure ShowSymbolPath;
begin
  TAtlasIdeSymbolPath.ShowDialog;
end;
function UnitSplitVisible: Boolean;
begin
  Result := TAtlasIdeUnitSplit.Enabled;
end;
procedure SplitUnit;
begin
  TAtlasIdeUnitSplit.Execute;
end;
/// <summary>„Unit aufteilen …“ (#2154): eigener Text des Features.</summary>
function SplitUnitCommand: TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := 'Atlas.SplitUnit';
  Result.Caption := TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitCommand);
  Result.Run := TAtlasGuard.Wrap(TAtlasFeature.UnitSplit, SplitUnit);
  Result.Visible := UnitSplitVisible;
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
procedure ShowProjectUnitRelations;
var
  mFileName: string;
begin
  if ProjectUnit(mFileName) and (mFileName <> '') then
  begin
    TAtlasIdeUnitRelations.ShowFor(mFileName);
  end;
end;
procedure ShowProjectDependents;
var
  mFileName: string;
begin
  if ProjectUnit(mFileName) and (mFileName <> '') then
  begin
    TAtlasIdeUnitRelations.ShowDependents(mFileName);
  end;
end;
/// <summary>„Abhängige Units (n)“, sobald die Zahl bekannt ist (Auswahl mit Dateinamen, Antwort gemerkt).</summary>
function DependentsCaption: string;
var
  mFileName: string;
  mCount: Integer;
begin
  if ProjectUnit(mFileName) and TAtlasIdeUnitRelations.CachedDependents(mFileName, mCount) then
  begin
    Exit(TAtlasAnalysisStrings.Fmt(TAtlasAnalysisTextId.ProjectDependentsCount, [mCount]));
  end;
  Result := TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.ProjectDependents);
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
function Commands: TArray<TAtlasModuleCommand>;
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
    Command('Atlas.UnitDependencies', TAtlasAnalysisTextId.UnitDependenciesCommand, ShowCurrentUnit,
      UnitRelationsVisible),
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
procedure ApplyWindowSettings;
begin
  // architecture.* (#1118), hotspots.* (#1354), unitRelations; codeLens.metrics (#66) gibt die Composition weiter.
  TAtlasIdeArchitecture.ApplySettings;
  TAtlasIdeHotspots.ApplySettings;
  TAtlasIdeUnitRelations.ApplySettings;
end;

procedure ThemeChanged;
begin
  TAtlasIdeArchitecture.ThemeChanged;
  TAtlasIdeHotspots.ThemeChanged;
  TAtlasIdeUnitRelations.ThemeChanged;
end;

/// <summary>Einstellungen an die Fenster und die Metrik-Lens. Eigene Routine, damit die anonyme Methode nur
/// AApplyLensSettings einfängt.</summary>
function ApplySettingsOf(const AApplyLensSettings: TProc): TProc;
begin
  Result :=
    procedure
    begin
      ApplyWindowSettings;
      if Assigned(AApplyLensSettings) then
      begin
        AApplyLensSettings();
      end;
    end;
end;

function AnalysisModuleName: string;
begin
  Result := TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.ModuleName);
end;

function AnalysisModuleParts(const AApplyLensSettings: TProc): TAtlasAnalysisModuleParts;
begin
  Result := Default(TAtlasAnalysisModuleParts);
  Result.Commands := Commands;
  Result.MenuEntries := MenuEntries;
  Result.ApplySettings := ApplySettingsOf(AApplyLensSettings);
  Result.ThemeChanged := ThemeChanged;
end;

end.
