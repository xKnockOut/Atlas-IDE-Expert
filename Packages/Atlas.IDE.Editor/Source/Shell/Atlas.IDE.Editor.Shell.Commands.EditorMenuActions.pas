/// <summary>Was die Editorbefehle im Hauptmenü „Atlas“ ausführen (#399, #2935).</summary>
/// <remarks>
/// Code-Aktionen, Auswahl, Typdefinition, qualifizierter Name, Methodenwechsel, Testunit, Erzeugen (#719), Formatieren
/// (#43), Methodenreihenfolge (#660), Regionen (#1814) und Blöcke (#2795) falten, die Abschnittssprünge der
/// Editorleiste (#1101) und das Gliederungsfenster (#537). Jeder Befehl meldet sich vorher bei den Tastenkürzel-Tipps
/// (#600) als Aufruf per Menü. Das Menü baut Base; es erreicht die Befehle über IAtlasEditorMenu
/// (Atlas.IDE.Editor.Adapters.EditorMenu).</remarks>
unit Atlas.IDE.Editor.Shell.Commands.EditorMenuActions;

interface

uses
  Atlas.IDE.Base.Foundation.EditorMenu;

type
  /// <summary>Editorbefehle des Hauptmenüs.</summary>
  TAtlasEditorMenuActions = record
  public
    /// <summary>Befehl ACommand unter der Sicherung seiner Funktion (#493).</summary>
    class procedure Run(ACommand: TAtlasEditorMenuCommand); static;
    /// <summary>Eigener Text der Einträge zum Falten; '' für die übrigen.</summary>
    class function Caption(ACommand: TAtlasEditorMenuCommand): string; static;
    /// <summary>Methodenreihenfolge, Falten und Gliederung nach ihren Einstellungen; die übrigen immer.</summary>
    class function Shown(ACommand: TAtlasEditorMenuCommand): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Folds.Hosting.Texts,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.Plugin.Editor.Settings;

const
  // Kennungen der Befehlspalette für die Tastenkürzel-Tipps (#600), je Befehl.
  cCommandIds: array[TAtlasEditorMenuCommand] of string = ('Atlas.CodeActions', 'Atlas.ExpandSelection',
    'Atlas.ShrinkSelection', 'Atlas.TypeDefinition', 'Atlas.CopyQualifiedName', 'Atlas.CopyQualifiedNameParams',
    'Atlas.ToggleMethod', 'Atlas.SwitchTestUnit', 'Atlas.GenerateMenu', 'Atlas.FormatCode', 'Atlas.MethodOrder',
    'Atlas.CollapseRegions', 'Atlas.ExpandRegions', 'Atlas.FoldBlock', 'Atlas.FoldLargeBlocks', 'Atlas.UnfoldBlocks',
    'Atlas.GotoInterface', 'Atlas.GotoImplementation', 'Atlas.GotoUses', 'Atlas.GotoInitialization',
    'Atlas.ReturnFromSection', 'Atlas.FindMethod', 'Atlas.Outline');

/// <summary>Regionen und Blöcke ein- und aufklappen (#1814, #2795).</summary>
procedure FoldCommand(ACommand: TAtlasEditorMenuCommand);
begin
  case ACommand of
    TAtlasEditorMenuCommand.CollapseRegions:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Folds.CollapseAll);
    TAtlasEditorMenuCommand.ExpandRegions:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Folds.ExpandAll);
    TAtlasEditorMenuCommand.FoldBlock:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.FoldAtCursor);
    TAtlasEditorMenuCommand.FoldLargeBlocks:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.FoldLarge);
  else
    TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.UnfoldAll);
  end;
end;

/// <summary>Editorbefehl ACommand; im Schutz von TAtlasFeature.EditorCommands.</summary>
procedure EditorCommand(ACommand: TAtlasEditorMenuCommand);
begin
  case ACommand of
    TAtlasEditorMenuCommand.CodeActions:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.CodeActions.Show);
    TAtlasEditorMenuCommand.ExpandSelection:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Expand);
    TAtlasEditorMenuCommand.ShrinkSelection:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Shrink);
    TAtlasEditorMenuCommand.TypeDefinition:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Navigation.TypeDefinition);
    TAtlasEditorMenuCommand.CopyQualified:
      TAtlasEditorFeatureActions.Navigation.RunCopyQualifiedName(False);
    TAtlasEditorMenuCommand.MethodToggle:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Navigation.ToggleMethod);
    TAtlasEditorMenuCommand.TestUnit:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.TestUnits.Switch);
    TAtlasEditorMenuCommand.Generate: TAtlasEditorWorkbench.MenuState.ShowGenerate;
    TAtlasEditorMenuCommand.Format:
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Formatting.FormatCode);
    TAtlasEditorMenuCommand.MethodOrder:
      TAtlasGuard.Run(TAtlasFeature.MethodPlacement, TAtlasEditorFeatureActions.ArrangeMethods);
    TAtlasEditorMenuCommand.CollapseRegions .. TAtlasEditorMenuCommand.UnfoldBlocks:
      TAtlasGuard.Run(TAtlasFeature.RegionFolds,
        procedure
        begin
          FoldCommand(ACommand);
        end);
  else
    TAtlasEditorFeatureActions.Navigation.RunCopyQualifiedName(True);
  end;
end;

/// <summary>Abschnittssprung ACommand; im Schutz von TAtlasFeature.EditorToolbar.</summary>
procedure SectionCommand(ACommand: TAtlasEditorMenuCommand);
begin
  case ACommand of
    TAtlasEditorMenuCommand.GotoInterface: TAtlasEditorFeatureActions.ToolbarGotoInterface;
    TAtlasEditorMenuCommand.GotoImplementation: TAtlasEditorFeatureActions.ToolbarGotoImplementation;
    TAtlasEditorMenuCommand.GotoUses: TAtlasEditorFeatureActions.ToolbarGotoUses;
    TAtlasEditorMenuCommand.GotoInitialization: TAtlasEditorFeatureActions.ToolbarGotoInitialization;
    TAtlasEditorMenuCommand.ReturnFromSection: TAtlasEditorFeatureActions.ToolbarReturnFromSection;
  else
    TAtlasEditorFeatureActions.ToolbarFindMethod;
  end;
end;

{ TAtlasEditorMenuActions }

class procedure TAtlasEditorMenuActions.Run(ACommand: TAtlasEditorMenuCommand);
begin
  TAtlasEditorWorkbench.MenuState.CommandInvoked(cCommandIds[ACommand]);
  if ACommand = TAtlasEditorMenuCommand.Outline then
  begin
    TAtlasGuard.Run(TAtlasFeature.Outline,
      procedure
      begin
        TAtlasEditorFeatureActions.Outline.RunShowWindow;
      end);
  end
  else if ACommand >= TAtlasEditorMenuCommand.GotoInterface then
  begin
    TAtlasGuard.Run(TAtlasFeature.EditorToolbar,
      procedure
      begin
        SectionCommand(ACommand);
      end);
  end
  else
  begin
    TAtlasGuard.Run(TAtlasFeature.EditorCommands,
      procedure
      begin
        EditorCommand(ACommand);
      end);
  end;
end;

class function TAtlasEditorMenuActions.Caption(ACommand: TAtlasEditorMenuCommand): string;
begin
  case ACommand of
    TAtlasEditorMenuCommand.CollapseRegions:
      Result := TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.CollapseCommand);
    TAtlasEditorMenuCommand.ExpandRegions: Result := TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.ExpandCommand);
    TAtlasEditorMenuCommand.FoldBlock: Result := TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.FoldBlockCommand);
    TAtlasEditorMenuCommand.FoldLargeBlocks:
      Result := TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.FoldLargeBlocksCommand);
    TAtlasEditorMenuCommand.UnfoldBlocks:
      Result := TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.UnfoldBlocksCommand);
  else
    Result := '';
  end;
end;

class function TAtlasEditorMenuActions.Shown(ACommand: TAtlasEditorMenuCommand): Boolean;
begin
  case ACommand of
    TAtlasEditorMenuCommand.MethodOrder: Result := TAtlasEditorFeatureActions.MethodPlacementEnabled;
    TAtlasEditorMenuCommand.CollapseRegions, TAtlasEditorMenuCommand.ExpandRegions:
      Result := TAtlasEditorFeatureActions.Folds.IsEnabled;
    TAtlasEditorMenuCommand.FoldBlock .. TAtlasEditorMenuCommand.UnfoldBlocks:
      Result := TAtlasEditorFeatureActions.BlockFolds.IsEnabled;
    TAtlasEditorMenuCommand.Outline: Result := TAtlasEditorSettings.Current.Outline;
  else
    Result := True;
  end;
end;

end.
