unit Atlas.Plugin.Settings.ModuleRules.TestSupport;

// Die Prüfungen aller Module für Tests, die gespeicherte Einstellungen lesen: Im Plugin meldet jedes Modul seine
// Grenzen selbst an.

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Meldet die Prüfungen aller Module an und löst sie beim Freigeben.</summary>
  TAllModuleRules = class
  private
    FRegistrations: TList<IAtlasRegistration>;
  public
    constructor Create;
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.IDE.Assistants.Ai.Internals.Settings,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Build.OpenBuild.Hosting.Settings,
  Atlas.IDE.Build.RunningProgram.Internals.Settings,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Tasks.Internals.Settings,
  Atlas.IDE.BuildPipeline.Shell.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Internals.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Editor.Completion.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Settings,
  Atlas.IDE.Editor.Hover.Hosting.Settings,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings,
  Atlas.IDE.Editor.Structure.Hosting.Settings,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.Topics.Hosting.Settings,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.VersionControl.Branching.Hosting.Settings,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings,
  Atlas.IDE.VersionControl.Shell.Settings,
  Atlas.IDE.Welcome.Shell.Settings;

{ TAllModuleRules }

constructor TAllModuleRules.Create;
begin
  inherited Create;
  FRegistrations := TList<IAtlasRegistration>.Create;
  FRegistrations.Add(TAtlasAiSettings.AddRule);
  FRegistrations.Add(TAtlasAssistantsShellSettings.AddRule);
  FRegistrations.Add(TAtlasMarksSettings.AddRule);
  FRegistrations.Add(TAtlasBuildOnOpenSettings.AddRule);
  FRegistrations.Add(TAtlasRunningProgramSettings.AddRule);
  FRegistrations.Add(TAtlasBuildShellSettings.AddRule);
  FRegistrations.Add(TAtlasTasksSettings.AddRule);
  FRegistrations.Add(TAtlasPipelineShellSettings.AddRule);
  FRegistrations.Add(TAtlasDebuggerSettings.AddRule);
  FRegistrations.Add(TAtlasVisualizerCoreSettings.AddRule);
  FRegistrations.Add(TAtlasDesignerSettings.AddRule);
  FRegistrations.Add(TAtlasCompletionListSettings.AddRule);
  FRegistrations.Add(TAtlasFoldsSettings.AddRule);
  FRegistrations.Add(TAtlasHoverSettings.AddRule);
  FRegistrations.Add(TAtlasMultiCursorSettings.AddRule);
  FRegistrations.Add(TAtlasOverviewSettings.AddRule);
  FRegistrations.Add(TAtlasBlockFoldsSettings.AddRule);
  FRegistrations.Add(TAtlasStructureSettings.AddRule);
  FRegistrations.Add(TAtlasEditorToolbarSettings.AddRule);
  FRegistrations.Add(TAtlasTypingSettings.AddRule);
  FRegistrations.Add(TAtlasSuggestionsSettings.AddRule);
  FRegistrations.Add(TAtlasDocBrowserSettings.AddRule);
  FRegistrations.Add(TAtlasHelpSettings.AddRule);
  FRegistrations.Add(TAtlasFindSettings.AddRule);
  FRegistrations.Add(TAtlasUnitSearchSettings.AddRule);
  FRegistrations.Add(TAtlasTestingSettings.AddRule);
  FRegistrations.Add(TAtlasIssueLinksSettings.AddRule);
  FRegistrations.Add(TAtlasTrackerIssuesSettings.AddRule);
  FRegistrations.Add(TAtlasBranchingSettings.AddRule);
  FRegistrations.Add(TAtlasConflictsSettings.AddRule);
  FRegistrations.Add(TAtlasVersionControlShellSettings.AddRule);
  FRegistrations.Add(TAtlasWelcomeSettings.AddRule);
end;

destructor TAllModuleRules.Destroy;
var
  mRegistration: IAtlasRegistration;
begin
  for mRegistration in FRegistrations do
  begin
    mRegistration.Revoke;
  end;
  FRegistrations.Free;
  inherited;
end;

end.
