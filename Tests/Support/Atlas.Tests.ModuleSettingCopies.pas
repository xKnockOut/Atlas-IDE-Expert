unit Atlas.Tests.ModuleSettingCopies;

// Testhilfe des Leckmonitors: Jedes Modul behält seine wirksamen Einstellungen als Kopie in einer Klassenvariable
// (TAtlasModuleSettings<T>.Current), bis die Quelle wechselt und jemand neu liest. Ein Test mit eigener Quelle
// (TTestSettings.Fixed) lässt so seine Zeichenketten bis zum nächsten Lesen stehen; sie sähen wie ein Leck aus.
// ResetIfChanged bringt alle Kopien auf die Vorgaben, damit jeder Test denselben Stand hinterlässt. Frei werden sie
// mit der Finalisierung der Units (TShutdownLeaks prüft das).
// Meldet der Monitor nach einem neuen Modul mit Textwerten solche Reste, fehlt dessen Klasse in ReadAll.

interface

type
  TModuleSettingCopies = class
  private class var
    /// <summary>TAtlasSettings.Generation nach dem letzten Zurücksetzen.</summary>
    FGeneration: Cardinal;
    /// <summary>Schon einmal zurückgesetzt; der erste Aufruf (TFirstUse) legt die Kopien an.</summary>
    FFilled: Boolean;
  private
    /// <summary>Liest die Einstellungen des Moduls Editor einmal aus der gesetzten Quelle.</summary>
    class procedure ReadEditor; static;
    /// <summary>Liest die Einstellungen aller Module einmal aus der gesetzten Quelle.</summary>
    class procedure ReadAll; static;
  public
    /// <summary>Alle Kopien auf die Vorgaben, wenn seit dem letzten Aufruf eine Quelle gesetzt wurde und jetzt keine
    /// mehr gilt; nur im Hauptthread.</summary>
    class procedure ResetIfChanged; static;
  end;

implementation

uses
  Atlas.IDE.Analysis.Architecture.Hosting.Settings,
  Atlas.IDE.Analysis.Hotspots.Hosting.Settings,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Settings,
  Atlas.IDE.Assistants.Access.Internals.Settings,
  Atlas.IDE.Assistants.Ai.Internals.Settings,
  Atlas.IDE.Assistants.Instructions.Internals.Settings,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Bookmarks.Marks.Hosting.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Shell.Settings,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Settings,
  Atlas.IDE.Build.OpenBuild.Hosting.Settings,
  Atlas.IDE.Build.RunningProgram.Internals.Settings,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Tasks.Internals.Settings,
  Atlas.IDE.BuildPipeline.Shell.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Internals.Settings,
  Atlas.IDE.Debugger.Shell.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Internals.Settings,
  Atlas.IDE.Editor.Completion.Hosting.Settings,
  Atlas.IDE.Editor.ExpressionType.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Settings,
  Atlas.IDE.Editor.Gutter.Hosting.Settings,
  Atlas.IDE.Editor.Hover.Hosting.Settings,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Outline.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Signature.Hosting.Settings,
  Atlas.IDE.Editor.Structure.Hosting.Settings,
  Atlas.IDE.Editor.Structure.Internals.Settings,
  Atlas.IDE.Editor.Templates.Hosting.Settings,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Settings,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings,
  Atlas.IDE.Editor.Wheel.Hosting.Settings,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.Topics.Hosting.Settings,
  Atlas.IDE.Rules.BulkFix.Internals.Settings,
  Atlas.IDE.Rules.Ownership.Hosting.Settings,
  Atlas.IDE.Rules.Shell.Settings,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Shell.Settings,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings,
  Atlas.IDE.Tests.Shell.Settings,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Shell.Settings,
  Atlas.IDE.VersionControl.Branching.Hosting.Settings,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Settings,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Settings,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Settings,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Settings,
  Atlas.IDE.VersionControl.Shell.Settings,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Settings,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings;

{ TModuleSettingCopies }

class procedure TModuleSettingCopies.ReadEditor;
begin
  TAtlasCompletionListSettings.Current;
  TAtlasExpressionTypeSettings.Current;
  TAtlasBlockFoldsSettings.Current;
  TAtlasFoldsSettings.Current;
  TAtlasGutterColumnSettings.Current;
  TAtlasHoverSettings.Current;
  TAtlasMultiCursorSettings.Current;
  TAtlasOutlineSettings.Current;
  TAtlasOverviewSettings.Current;
  TAtlasSignatureSettings.Current;
  TAtlasStructureSettings.Current;
  TAtlasStickyLinesSettings.Current;
  TAtlasTemplatesSettings.Current;
  TAtlasTestUnitLensSettings.Current;
  TAtlasEditorToolbarSettings.Current;
  TAtlasTypingSettings.Current;
  TAtlasSuggestionsSettings.Current;
  TAtlasWheelSettings.Current;
end;

class procedure TModuleSettingCopies.ReadAll;
begin
  TAtlasArchitectureWindowSettings.Current;
  TAtlasHotspotsWindowSettings.Current;
  TAtlasUnitRelationsSettings.Current;
  TAtlasAssistantsAccessSettings.Current;
  TAtlasAiSettings.Current;
  TAtlasInstructionsSettings.Current;
  TAtlasAssistantsShellSettings.Current;
  TAtlasMarksViewSettings.Current;
  TAtlasMarksSettings.Current;
  TAtlasBookmarksShellSettings.Current;
  TAtlasCompilerSwitchesSettings.Current;
  TAtlasBuildOnOpenSettings.Current;
  TAtlasRunningProgramSettings.Current;
  TAtlasBuildShellSettings.Current;
  TAtlasTasksSettings.Current;
  TAtlasPipelineShellSettings.Current;
  TAtlasDebuggerSettings.Current;
  TAtlasVisualizerCoreSettings.Current;
  TAtlasDebuggerShellSettings.Current;
  TAtlasDesignerSettings.Current;
  TAtlasDesignerButtonsSettings.Current;
  ReadEditor;
  TAtlasDocBrowserSettings.Current;
  TAtlasHelpSettings.Current;
  TAtlasBulkFixSettings.Current;
  TAtlasOwnershipSettings.Current;
  TAtlasRulesShellSettings.Current;
  TAtlasFindSettings.Current;
  TAtlasSearchShellSettings.Current;
  TAtlasUnitSearchSettings.Current;
  TAtlasTestsShellSettings.Current;
  TAtlasTestingSettings.Current;
  TAtlasIssueLinksSettings.Current;
  TAtlasTrackerIssuesSettings.Current;
  TAtlasTrackerShellSettings.Current;
  TAtlasBranchingSettings.Current;
  TAtlasBranchOverviewSettings.Current;
  TAtlasCommitSplitSettings.Current;
  TAtlasConflictsSettings.Current;
  TAtlasGeneratedFilesSettings.Current;
  TAtlasLineChangesSettings.Current;
  TAtlasVersionControlShellSettings.Current;
  TAtlasUnitCompareSettings.Current;
  TAtlasWelcomeSettings.Current;
end;

class procedure TModuleSettingCopies.ResetIfChanged;
var
  mSource: TAtlasSettingsSource;
begin
  mSource := TAtlasSettings.Source;
  // Mit Quelle ist der Test noch nicht fertig (TearDown folgt).
  if Assigned(mSource.Current) or (FFilled and (TAtlasSettings.Generation = FGeneration)) then
  begin
    Exit;
  end;
  // Nur eine Quelle mit Revision füllt die Kopien.
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  try
    ReadAll;
  finally
    TAtlasSettings.Use(mSource);
    FGeneration := TAtlasSettings.Generation;
    FFilled := True;
  end;
end;

end.
