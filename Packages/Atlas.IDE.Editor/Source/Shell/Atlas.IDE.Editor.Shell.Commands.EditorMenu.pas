/// <summary>Einträge des Untermenüs Atlas im Kontextmenü des Editors für TAtlasIdeEditorCommands.Install.</summary>
/// <remarks>
/// Einträge des Untermenüs Atlas im Kontextmenü des Editors (#399) für
/// TAtlasIdeEditorCommands.Install (Atlas.IDE.Editor.Shell.Commands.Editor, Beschreibung dort),
/// in der Reihenfolge des Menüs. Oben die häufigsten Befehle
/// (Code-Aktionen, Erzeugen), danach Untermenüs Navigation, Bearbeiten, Suchen
/// und analysieren, Befunde (mit der Zahl der Befunde der Datei), dann die
/// Einträge der Module (eigene Untermenüs nach Section) und „Element
/// ausblenden“. Alles in einer Ebene war höher als der Bildschirm. Regionen
/// zu-/aufklappen nur in Units mit Regionen (IAtlasEditorMenuState).</remarks>
unit Atlas.IDE.Editor.Shell.Commands.EditorMenu;

interface

uses
  Atlas.IDE.Editor.Shell.Commands.ContextMenu;

type
  /// <summary>Einträge des Kontextmenüs der Editorbefehle.</summary>
  TAtlasEditorMenu = record
  private
    /// <summary>Code-Aktionen und Erzeugen-Menü.</summary>
    class procedure AddActions(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Untermenü Navigation: Implementierungen, Typdefinition, Methodenwechsel, Abschnitte, Testunit.
    /// </summary>
    class procedure AddNavigation(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Alle Regionen zu- bzw. aufklappen (#1814, in Navigation).</summary>
    class procedure AddRegions(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Abschnittssprünge und Testunit (in Navigation).</summary>
    class procedure AddSections(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Untermenü Bearbeiten: Auswahl, Formatieren, Methodenreihenfolge.</summary>
    class procedure AddEditing(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Qualifizierten Namen kopieren und Atlas-Änderungen (in Bearbeiten).</summary>
    class procedure AddTools(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Untermenü Suchen und analysieren: Referenzen, Aufrufdiagramm, Auswirkungen.</summary>
    class procedure AddLookups(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Untermenü Befunde.</summary>
    class procedure AddProblems(AMenu: TAtlasIdeContextMenu); static;
    /// <summary>Einträge der Module und Ausblenden.</summary>
    class procedure AddModules(AMenu: TAtlasIdeContextMenu); static;
  public
    /// <summary>Alle Einträge in AMenu aufnehmen.</summary>
    class procedure Fill(AMenu: TAtlasIdeContextMenu); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Adapters.Workbench,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Folds.Hosting.Texts,
  Atlas.IDE.Editor.Shell.Texts.Typing,
  Atlas.IDE.Editor.Shell.Commands.EditorActions,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Settings.ContextMenuGroups,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Namen der Untermenüs (#1458).</summary>
  TEditorMenuText = (Edit, Analysis, Findings);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TEditorMenuText] of TAtlasUiText = (
    (De: 'Bearbeiten'; En: 'Edit'),
    (De: 'Suchen und analysieren'; En: 'Search and analyze'),
    (De: 'Befunde'; En: 'Findings'));

/// <summary>Hat die Unit Regionen?</summary>
function UnitHasRegions(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.HasRegions;
end;

/// <summary>Regionen zu-/aufklappen (#1814) sichtbar, solange editor.regionFolds nicht off ist und die Unit
/// Regionen hat.</summary>
function RegionFoldsVisible: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Folds.IsEnabled and TAtlasEditorMenuState.Applies(UnitHasRegions);
end;

/// <summary>Große Blöcke ein-/aufklappen (#2795) sichtbar, solange editor.blockFolds an ist.</summary>
function BlockFoldsVisible: Boolean;
begin
  Result := TAtlasEditorFeatureActions.BlockFolds.IsEnabled;
end;

/// <summary>Kennung eines Untermenüs für commands.editorContextMenu.groups.</summary>
function GroupKey(AGroup: TAtlasContextMenuGroup): string;
begin
  Result := TAtlasContextMenuGroupNames.Name(AGroup);
end;

/// <summary>„Gelernte Vorschläge anzeigen …“ (#1890) sichtbar mit suggestions.learned.</summary>
function LearnedSuggestionsVisible: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Typing.IsLearnedEnabled;
end;

const
  // Plätze im Kontextmenü für Einträge der Module (#1455). Untermenüs nach Section: Debuggen 19, Tests 13,
  // Notizen und Lesezeichen 8; direkt: Logpunkt, Analyse, Tracker, Designer, Assistenten. Die Plätze der
  // Untermenüs liegen in der nicht registrierten Liste (FSubActions) und kosten die IDE nichts; ihr Vorrat hält
  // deshalb reichlich Reserve. Zu wenige meldet das Log (dann fehlen Einträge im Menü).
  cModuleTopSlots = 8;
  cModuleGroups = 4;
  cModuleGroupSlots = 32;

{ TAtlasEditorMenu }

class procedure TAtlasEditorMenu.AddActions(AMenu: TAtlasIdeContextMenu);
begin
  AMenu.Add('Atlas.CodeActions', TAtlasStrings.Text(TAtlasTextId.EditorActions),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.ActionsKey;
    end,
    procedure
    begin
      TAtlasEditorActionCommands.CodeActions;
    end);
  // Erzeugen-Menü (#719); aus = ohne Kürzel, der Aufruf meldet, dass es abgeschaltet ist.
  AMenu.AddGuarded(TAtlasFeature.Generate, 'Atlas.GenerateMenu',
    TAtlasStrings.Text(TAtlasTextId.GenerateMenuCommand),
    function: Integer
    begin
      Result := 0;
      if TAtlasEditorSettings.Current.GenerateMenu then
      begin
        Result := TAtlasEditorSettings.Current.GenerateMenuKey;
      end;
    end,
    procedure
    begin
      TAtlasEditorMenuState.ShowGenerate;
    end);
  AMenu.Add('-', nil, nil);
end;

class procedure TAtlasEditorMenu.AddNavigation(AMenu: TAtlasIdeContextMenu);
begin
  AMenu.BeginGroup(TAtlasStrings.Text(TAtlasTextId.MenuGroupNavigation), GroupKey(TAtlasContextMenuGroup.Navigation),
    nil);
  AMenu.Add('Atlas.Implementations', TAtlasStrings.Text(TAtlasTextId.MenuImplementations),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.ImplementationKey;
    end,
    procedure
    begin
      // Über das Ergebnisfenster (#400): eine einzige Implementierung springt direkt.
      TAtlasResultsCommands.FindImplementations;
    end);
  AMenu.Add('Atlas.TypeDefinition', TAtlasStrings.Text(TAtlasTextId.EditorTypeDefinition),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.TypeDefinitionKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Navigation.TypeDefinition);
    end);
  AMenu.Add('Atlas.ToggleMethod', TAtlasStrings.Text(TAtlasTextId.EditorMethodToggle),
    function: Integer
    begin
      Result := 0;
      if TAtlasEditorSettings.Current.MethodToggle then
      begin
        Result := TAtlasEditorSettings.Current.MethodToggleUpKey;
      end;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Navigation.ToggleMethod);
    end);
  AddRegions(AMenu);
  AddSections(AMenu);
  AMenu.EndGroup;
end;

class procedure TAtlasEditorMenu.AddRegions(AMenu: TAtlasIdeContextMenu);
begin
  AMenu.AddWhen(TAtlasFeature.RegionFolds, 'Atlas.CollapseRegions',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.CollapseCommand), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Folds.CollapseAll);
    end, RegionFoldsVisible);
  AMenu.AddWhen(TAtlasFeature.RegionFolds, 'Atlas.ExpandRegions',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.ExpandCommand), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Folds.ExpandAll);
    end, RegionFoldsVisible);
  AMenu.AddWhen(TAtlasFeature.RegionFolds, 'Atlas.FoldBlock',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.FoldBlockCommand), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.FoldAtCursor);
    end, BlockFoldsVisible);
  AMenu.AddWhen(TAtlasFeature.RegionFolds, 'Atlas.FoldLargeBlocks',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.FoldLargeBlocksCommand), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.FoldLarge);
    end, BlockFoldsVisible);
  AMenu.AddWhen(TAtlasFeature.RegionFolds, 'Atlas.UnfoldBlocks',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.UnfoldBlocksCommand), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.UnfoldAll);
    end, BlockFoldsVisible);
  AMenu.AddWhen(TAtlasFeature.LearnedSuggestions, 'Atlas.LearnedSuggestions',
    TAtlasTypingTexts.Text(TAtlasTypingText.LearnedCommand), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.ShowLearned);
    end, LearnedSuggestionsVisible);
end;

class procedure TAtlasEditorMenu.AddSections(AMenu: TAtlasIdeContextMenu);
begin
  AMenu.Add('-', nil, nil);
  // Abschnittssprünge der Editorleiste (#1101), auch ohne die Leiste.
  AMenu.Add('Atlas.GotoInterface', TAtlasStrings.Text(TAtlasTextId.GotoInterfaceCommand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.GotoInterfaceKey;
    end,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarGotoInterface);
    end);
  AMenu.Add('Atlas.GotoImplementation', TAtlasStrings.Text(TAtlasTextId.GotoImplementationCommand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.GotoImplementationKey;
    end,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarGotoImplementation);
    end);
  AMenu.Add('-', nil, nil);
  AMenu.Add('Atlas.SwitchTestUnit', TAtlasStrings.Text(TAtlasTextId.EditorTestUnit),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.TestUnitKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.TestUnits.Switch);
    end);
end;

class procedure TAtlasEditorMenu.AddEditing(AMenu: TAtlasIdeContextMenu);
begin
  AMenu.BeginGroup(cTexts[TEditorMenuText.Edit].Text, GroupKey(TAtlasContextMenuGroup.Edit), nil);
  AMenu.Add('Atlas.ExpandSelection', TAtlasStrings.Text(TAtlasTextId.EditorExpand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.ExpandKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Expand);
    end);
  AMenu.Add('Atlas.ShrinkSelection', TAtlasStrings.Text(TAtlasTextId.EditorShrink),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.ShrinkKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Shrink);
    end);
  AMenu.Add('-', nil, nil);
  // Formatieren (#43); aus = ohne Kürzel, der Aufruf meldet, dass es abgeschaltet ist.
  AMenu.Add('Atlas.FormatCode', TAtlasStrings.Text(TAtlasTextId.FormatCodeCommand),
    function: Integer
    begin
      Result := 0;
      if TAtlasEditorSettings.Current.FormatCode then
      begin
        Result := TAtlasEditorSettings.Current.FormatCodeKey;
      end;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Formatting.FormatCode);
    end);
  // Einfügen als Delphi-Typen (#2558): JSON oder Tabelle aus der Zwischenablage.
  AMenu.AddGuarded(TAtlasFeature.EditorCommands, 'Atlas.PasteAs', TAtlasStrings.Text(TAtlasTextId.PasteAsCommand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.PasteAsKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.PasteAs);
    end);
  // Methodenrümpfe wie die Klasse ordnen (#660); abgeschaltet meldet der Aufruf das.
  AMenu.AddGuarded(TAtlasFeature.MethodPlacement, 'Atlas.MethodOrder',
    TAtlasStrings.Text(TAtlasTextId.MethodOrderCommand), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.ArrangeMethods;
    end);
  AddTools(AMenu);
  AMenu.EndGroup;
end;

class procedure TAtlasEditorMenu.AddTools(AMenu: TAtlasIdeContextMenu);
begin
  AMenu.Add('-', nil, nil);
  AMenu.Add('Atlas.CopyQualifiedName', TAtlasStrings.Text(TAtlasTextId.EditorCopyQualified), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Navigation.RunCopyQualifiedName(False);
    end);
  AMenu.Add('Atlas.CopyQualifiedNameParams', TAtlasStrings.Text(TAtlasTextId.EditorCopyQualifiedParams), nil,
    procedure
    begin
      TAtlasEditorFeatureActions.Navigation.RunCopyQualifiedName(True);
    end);
  // Atlas-Änderungen über mehrere Dateien (#721).
  AMenu.Add('-', nil, nil);
  AMenu.Add('Atlas.UndoChange', TAtlasStrings.Text(TAtlasTextId.UndoMenu),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.UndoKey;
    end,
    procedure
    begin
      TAtlasUndoCommands.UndoLast;
    end);
  AMenu.Add('Atlas.RedoChange', TAtlasStrings.Text(TAtlasTextId.RedoMenu),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.RedoKey;
    end,
    procedure
    begin
      TAtlasUndoCommands.RedoLast;
    end);
end;

class procedure TAtlasEditorMenu.AddLookups(AMenu: TAtlasIdeContextMenu);
begin
  AMenu.BeginGroup(cTexts[TEditorMenuText.Analysis].Text, GroupKey(TAtlasContextMenuGroup.Analysis), nil);
  AMenu.Add('Atlas.References', TAtlasStrings.Text(TAtlasTextId.MenuReferences), nil,
    procedure
    begin
      TAtlasResultsCommands.FindReferences;
    end);
  // Aufrufdiagramm (#1122): Das Kontextmenü entsteht einmal, deshalb gilt callHierarchy.diagram hier ab dem
  // nächsten Start; Palette und Menü Atlas folgen sofort.
  if TAtlasResultsCommands.CallDiagramAllowed then
  begin
    AMenu.AddGuarded(TAtlasFeature.Results, 'Atlas.CallDiagram',
      TAtlasStrings.Text(TAtlasTextId.CallDiagramCommand), nil,
      procedure
      begin
        TAtlasResultsCommands.ShowCallDiagram;
      end);
  end;
  // Auswirkungen anzeigen (#1120), nur mit navigation.impact.
  AMenu.AddWhen(TAtlasFeature.Results, 'Atlas.Impact', TAtlasStrings.Text(TAtlasTextId.ImpactCommand), nil,
    procedure
    begin
      TAtlasResultsCommands.ShowImpact;
    end,
    function: Boolean
    begin
      Result := TAtlasResultsCommands.ImpactAllowed;
    end);
  AMenu.EndGroup;
end;

class procedure TAtlasEditorMenu.AddProblems(AMenu: TAtlasIdeContextMenu);
begin
  // Nächster/vorheriger Befund (#509).
  // Mit der Zahl der Befunde der Datei, etwa „Befunde (3)“.
  AMenu.BeginGroup(cTexts[TEditorMenuText.Findings].Text, GroupKey(TAtlasContextMenuGroup.Findings),
    function: Integer
    begin
      Result := TAtlasEditorMenuState.ProblemCount;
    end);
  AMenu.Add('Atlas.NextProblem', TAtlasStrings.Text(TAtlasTextId.ProblemNextCommand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.NextProblemKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Navigation.RunStepProblem(True);
    end);
  AMenu.Add('Atlas.PreviousProblem', TAtlasStrings.Text(TAtlasTextId.ProblemPreviousCommand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.PreviousProblemKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Navigation.RunStepProblem(False);
    end);
  // Datei jetzt prüfen (#1744): nur mit Prüfregeln.
  AMenu.AddWhen(TAtlasFeature.Problems, 'Atlas.CheckFile',
    TAtlasStrings.Text(TAtlasTextId.ProblemsCheckFileCommand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.CheckFileKey;
    end,
    procedure
    begin
      TAtlasProblemsCommands.CheckFileNow;
    end,
    function: Boolean
    begin
      Result := TAtlasEditorSettings.Current.Problems;
    end);
  AMenu.EndGroup;
end;

class procedure TAtlasEditorMenu.AddModules(AMenu: TAtlasIdeContextMenu);
begin
  // Einträge der Module (#1455), z. B. „Gezielt hineinspringen“ und die Befehle des Schrittfilters des Debuggers.
  AMenu.Add('-', nil, nil);
  AMenu.AddModuleSlots(cModuleTopSlots, cModuleGroups, cModuleGroupSlots);
  // Ausblenden am Element (#628): nach einem Rechtsklick auf ein Element im Text oder in der Rinne für dieses.
  AMenu.Add('-', nil, nil);
  AMenu.AddGuarded(TAtlasFeature.Hide, 'Atlas.HideElement', TAtlasStrings.Text(TAtlasTextId.HideElementCommand),
    function: Integer
    begin
      Result := TAtlasEditorSettings.Current.HideElementKey;
    end,
    procedure
    begin
      TAtlasEditorFeatureActions.Hide.RunForCommand;
    end);
end;

class procedure TAtlasEditorMenu.Fill(AMenu: TAtlasIdeContextMenu);
begin
  AddActions(AMenu);
  AddNavigation(AMenu);
  AddEditing(AMenu);
  AddLookups(AMenu);
  AddProblems(AMenu);
  AddModules(AMenu);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Shell.Commands.EditorMenu', cTexts);

end.
