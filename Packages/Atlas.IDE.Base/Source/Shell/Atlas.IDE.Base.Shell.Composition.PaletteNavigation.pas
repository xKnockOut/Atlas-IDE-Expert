/// <summary>Befehle der Palette (#502) zum Suchen und Springen.</summary>
/// <remarks>
/// Befehle der Palette (#502) zum Suchen und Springen: Ergebnisfenster (#400), Auswirkungsanalyse (#1120),
/// Schnell öffnen (#503), Navigationsverlauf (#504), Einblenden (#505), Brotkrumen (#590), Hierarchien und
/// Datenfluss (#690, #1122), Änderungsprotokoll (#721) und Fenster „Atlas-Prüfung“ (#909). Gliederung,
/// Atlas-Editorleiste und Editorbefehle melden die Editor-Funktionen selbst an (Composition.EditorPalette).</remarks>
unit Atlas.IDE.Base.Shell.Composition.PaletteNavigation;

interface

uses
  Atlas.IDE.Base.Commands.Hosting.Palette;

/// <summary>Suchen, Verlauf, Einblenden und Brotkrumen an APalette.</summary>
procedure AddNavigationCommands(APalette: TAtlasIdePalette);
/// <summary>Hierarchien, Datenfluss, Ergebnisfenster, Änderungsprotokoll und Fenster „Atlas-Prüfung“.</summary>
procedure AddHierarchyCommands(APalette: TAtlasIdePalette);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.DataFlow,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Core.Session.Paths,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.IDE.Base.Platform.Results.Impact,
  Atlas.IDE.Base.Commands.Hosting.QuickOpen,
  Atlas.IDE.Base.Platform.NavHistory,
  Atlas.IDE.Base.Peek.Hosting.Commands,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBars,
  Atlas.IDE.Base.Outline.Hosting.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.SectionEdit,
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.IDE.Base.Platform.Problems.Service,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Tools;

function ImpactVisible: Boolean;
begin
  Result := TAtlasIdeImpact.Enabled;
end;

function QuickOpenVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.QuickOpen;
end;

function NavHistoryVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.NavHistory;
end;

function PeekVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.Peek;
end;

function BreadcrumbsVisible: Boolean;
begin
  Result := TAtlasIdeBreadcrumbs.Enabled;
end;

function SectionAppendVisible: Boolean;
begin
  Result := TAtlasIdeSectionEdit.AppendEnabled;
end;

function DataFlowVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DataFlow;
end;

/// <summary>Befehl „Aufrufdiagramm“ (#1122) sichtbar?</summary>
function CallDiagramVisible: Boolean;
begin
  Result := TAtlasIdeResults.CallDiagramAllowed;
end;

function ProblemsWindowVisible: Boolean;
begin
  Result := TAtlasIdeProblems.Enabled;
end;

function Hierarchy(ADirection: TAtlasHierarchyDirection): TProc;
var
  mDirection: TAtlasHierarchyDirection;
begin
  mDirection := ADirection;
  Result :=
    procedure
    begin
      TAtlasIdeResults.ShowHierarchy(mDirection);
    end;
end;

function DataFlow(ADirection: TAtlasDataFlowDirection): TProc;
var
  mDirection: TAtlasDataFlowDirection;
begin
  mDirection := ADirection;
  Result :=
    procedure
    begin
      TAtlasIdeResults.ShowDataFlow(mDirection);
    end;
end;

/// <summary>Navigationsverlauf über Dateien (#504), Einblenden (#505) und Gegenstück (#2564).</summary>
procedure AddHistoryCommands(APalette: TAtlasIdePalette);
begin
  AddCommand(APalette, 'Atlas.NavBack', TAtlasTextId.NavBackCommand,
    Guarded(TAtlasFeature.NavHistory, TAtlasIdeNavHistory.GoBack), NavHistoryVisible);
  AddCommand(APalette, 'Atlas.NavForward', TAtlasTextId.NavForwardCommand,
    Guarded(TAtlasFeature.NavHistory, TAtlasIdeNavHistory.GoForward), NavHistoryVisible);
  AddCommand(APalette, 'Atlas.LastEdit', TAtlasTextId.NavLastEditCommand,
    Guarded(TAtlasFeature.NavHistory, TAtlasIdeNavHistory.GoLastEdit), NavHistoryVisible);
  AddCommand(APalette, 'Atlas.NavList', TAtlasTextId.NavListCommand,
    Guarded(TAtlasFeature.NavHistory, TAtlasIdeNavHistory.ShowList), NavHistoryVisible);
  AddCommand(APalette, 'Atlas.PeekDefinition', TAtlasTextId.PeekDefinitionCommand,
    Guarded(TAtlasFeature.Peek, TAtlasIdePeek.PeekDefinition), PeekVisible);
  AddCommand(APalette, 'Atlas.PeekReferences', TAtlasTextId.PeekReferencesCommand,
    Guarded(TAtlasFeature.Peek, TAtlasIdePeek.PeekReferences), PeekVisible);
  // Gegenstück neben dem Editor (#2564).
  AddCommand(APalette, 'Atlas.CounterpartView', TAtlasTextId.CounterpartViewCommand,
    Guarded(TAtlasFeature.Peek, TAtlasIdeCounterpart.Toggle), PeekVisible);
end;

/// <summary>Protokoll öffnen aus der Palette: nur das Diagnoseprotokoll.</summary>
procedure OpenDiagnoseLog;
begin
  OpenInEditor(TAtlasCodeInsightPaths.DiagnoseLog);
end;

procedure AddNavigationCommands(APalette: TAtlasIdePalette);
begin
  AddCommand(APalette, 'Atlas.Log', TAtlasTextId.PaletteLog, OpenDiagnoseLog);
  AddCommand(APalette, 'Atlas.Rename', TAtlasTextId.RenameMenu, RenameSymbol);
  // Ergebnisfenster (#400).
  AddCommand(APalette, 'Atlas.References', TAtlasTextId.MenuReferences, TAtlasIdeResults.FindReferences);
  AddCommand(APalette, 'Atlas.Implementations', TAtlasTextId.MenuImplementations,
    TAtlasIdeResults.FindImplementations);
  AddCommand(APalette, 'Atlas.SymbolSearch', TAtlasTextId.MenuSymbolSearch, TAtlasIdeResults.SearchSymbol);
  // Auswirkungsanalyse (#1120); nur sichtbar, solange navigation.impact an ist.
  AddCommand(APalette, 'Atlas.Impact', TAtlasTextId.ImpactCommand,
    Guarded(TAtlasFeature.Results, TAtlasIdeImpact.ShowAtCursor), ImpactVisible);
  // Schnell öffnen (#503); nur sichtbar, solange quickOpen.enabled an ist.
  AddCommand(APalette, 'Atlas.QuickOpen', TAtlasTextId.QuickOpenTitle,
    Guarded(TAtlasFeature.Palette, TAtlasIdeQuickOpen.Show), QuickOpenVisible);
  AddHistoryCommands(APalette);
  // Brotkrumenleiste (#590): Fokus auf das letzte Glied; nur sichtbar, solange editor.breadcrumbs an ist.
  AddCommand(APalette, 'Atlas.Breadcrumbs', TAtlasTextId.BreadcrumbsCommand,
    Guarded(TAtlasFeature.Breadcrumbs, TAtlasIdeBreadcrumbs.Focus), BreadcrumbsVisible);
  // Neue Zeile am Ende des Abschnitts am Cursor (#1768); nur sichtbar, solange editor.breadcrumbsSectionAppend an
  // ist.
  AddCommand(APalette, 'Atlas.SectionAppend', TAtlasTextId.SectionAppendCommand,
    Guarded(TAtlasFeature.Breadcrumbs, TAtlasIdeSectionEdit.AppendAtCursor), SectionAppendVisible);
end;

procedure AddHierarchyCommands(APalette: TAtlasIdePalette);
begin
  AddCommand(APalette, 'Atlas.Callers', TAtlasTextId.MenuIncoming, Hierarchy(TAtlasHierarchyDirection.Incoming));
  AddCommand(APalette, 'Atlas.Calls', TAtlasTextId.MenuOutgoing, Hierarchy(TAtlasHierarchyDirection.Outgoing));
  // Aufrufdiagramm (#1122); nur sichtbar, solange callHierarchy.diagram an ist.
  AddCommand(APalette, 'Atlas.CallDiagram', TAtlasTextId.CallDiagramCommand,
    Guarded(TAtlasFeature.Results, TAtlasIdeResults.ShowCallDiagram), CallDiagramVisible);
  AddCommand(APalette, 'Atlas.Supertypes', TAtlasTextId.MenuSupertypes,
    Hierarchy(TAtlasHierarchyDirection.Supertypes));
  AddCommand(APalette, 'Atlas.Subtypes', TAtlasTextId.MenuSubtypes, Hierarchy(TAtlasHierarchyDirection.Subtypes));
  // Datenfluss (#690); nur sichtbar, solange navigation.dataFlow an ist.
  AddCommand(APalette, 'Atlas.DataFlowSources', TAtlasTextId.MenuDataFlowSources,
    Guarded(TAtlasFeature.Results, DataFlow(TAtlasDataFlowDirection.Sources)), DataFlowVisible);
  AddCommand(APalette, 'Atlas.DataFlowTargets', TAtlasTextId.MenuDataFlowTargets,
    Guarded(TAtlasFeature.Results, DataFlow(TAtlasDataFlowDirection.Targets)), DataFlowVisible);
  AddCommand(APalette, 'Atlas.ResultsWindow', TAtlasTextId.MenuResultsWindow, TAtlasIdeResults.ShowWindow);
  // Atlas-Änderungen über mehrere Dateien (#721).
  AddCommand(APalette, 'Atlas.UndoChange', TAtlasTextId.UndoMenu, TAtlasIdeUndo.UndoLast);
  AddCommand(APalette, 'Atlas.RedoChange', TAtlasTextId.RedoMenu, TAtlasIdeUndo.RedoLast);
  AddCommand(APalette, 'Atlas.ChangeList', TAtlasTextId.UndoListMenu, TAtlasIdeUndo.ShowList);
  // Befehle der Module (Debugger u. a., #1455) fragt die Palette selbst bei der Registry.
  // Fenster „Atlas-Prüfung“ (#909); nur sichtbar, solange problems.window an ist.
  AddCommand(APalette, 'Atlas.ProblemsWindow', TAtlasTextId.ProblemsWindowCommand,
    Guarded(TAtlasFeature.Problems, TAtlasIdeProblems.ShowWindow), ProblemsWindowVisible);
end;

end.
