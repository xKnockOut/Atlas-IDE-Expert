program Atlas.Plugin.Tests;

// Zweites Testprojekt (#3536): Units des Plugins, die ToolsAPI einbinden. ToolsAPI gibt es nur in designide.dcp; das
// Testprojekt Atlas.Tests läuft ohne Laufzeit-Packages außerhalb der IDE und kann sie deshalb nicht enthalten. Dieses
// Projekt linkt rtl, vcl und designide als Laufzeit-Packages (DCC_UsePackage in Atlas.Plugin.Tests.dproj), läuft aber
// ebenfalls außerhalb der IDE: BorlandIDEServices ist nil, die Tests prüfen die Antworten ohne IDE und benutzen
// Fälschungen der Verträge. Beim Start müssen die BPLs der IDE auf dem Suchpfad liegen ($(BDS)\bin64 für Win64, siehe
// docs/Tests.md); Tools/Build-Test.ps1 und kette\check-all.ps1 setzen den Pfad.
// Keine ToolsAPI-Unit gehört in Atlas.Tests.dpr und keine Test-Unit dieses Projekts dorthin (Check-TestCoverage).

{$IFNDEF TESTINSIGHT}
{$APPTYPE CONSOLE}
{$ENDIF}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  System.IOUtils,
  {$IFDEF TESTINSIGHT}
  TestInsight.DUnitX,
  {$ELSE}
  DUnitX.Loggers.Console,
  DUnitX.Loggers.Xml.NUnit,
  {$ENDIF}
  DUnitX.TestFramework,
  Atlas.IDE.Base.Platform.TeamFile in '..\Packages\Atlas.IDE.Base\Source\Platform\Atlas.IDE.Base.Platform.TeamFile.pas',
  Atlas.IDE.Base.Platform.Diagnostics.BugReport in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.BugReport.pas',
  Atlas.IDE.Base.Platform.Diagnostics.AddressSpace in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.AddressSpace.pas',
  Atlas.IDE.Base.Platform.Diagnostics.GuiHandles in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.GuiHandles.pas',
  Atlas.IDE.Base.Platform.Diagnostics.PackageInput in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.PackageInput.pas',
  Atlas.Plugin.Settings.Choices in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Choices.pas',
  Atlas.Plugin.Diagnostics.Package in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Package.pas',
  Atlas.Plugin.Diagnostics.Export in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Export.pas',
  Atlas.IDE.Base.Platform.Diagnostics.ExportDialog in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.ExportDialog.pas',
  Atlas.IDE.Base.Platform.Diagnostics.Grid in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.Grid.pas',
  Atlas.IDE.Base.Platform.Diagnostics.MainThreadPage in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.MainThreadPage.pas',
  Atlas.IDE.Base.Platform.Diagnostics.ModulePage in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.ModulePage.pas',
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.PluginFrame.pas' {AtlasDiagnosticsFrame: TFrame},
  Atlas.IDE.Base.Platform.Diagnostics.PluginParts in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.PluginParts.pas',
  Atlas.IDE.Base.Platform.Diagnostics.PluginRows in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.PluginRows.pas',
  Atlas.IDE.Base.Platform.Diagnostics.KeyGrid in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.KeyGrid.pas',
  Atlas.IDE.Base.Platform.Diagnostics.StabilityRows in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.StabilityRows.pas',
  Atlas.IDE.Base.Platform.Diagnostics.StabilityBars in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.StabilityBars.pas',
  Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter.pas',
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPanes in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.StabilityPanes.pas',
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPage in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.StabilityPage.pas',
  Atlas.IDE.Base.Platform.Diagnostics.TimingFrame in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.TimingFrame.pas' {AtlasTimingFrame: TFrame},
  Atlas.IDE.Base.Platform.Diagnostics.TimingWindow in '..\Packages\Atlas.IDE.Base\Source\Platform\Diagnostics\Atlas.IDE.Base.Platform.Diagnostics.TimingWindow.pas',
  Atlas.IDE.Base.Platform.Projects.Context in '..\Packages\Atlas.IDE.Base\Source\Platform\Projects\Atlas.IDE.Base.Platform.Projects.Context.pas',
  Atlas.IDE.Base.Platform.Projects.Macros in '..\Packages\Atlas.IDE.Base\Source\Platform\Projects\Atlas.IDE.Base.Platform.Projects.Macros.pas',
  Atlas.IDE.Tracker.Issues.Contract.Notice in '..\Packages\Atlas.IDE.Tracker\Source\Issues\Contract\Atlas.IDE.Tracker.Issues.Contract.Notice.pas',
  Atlas.IDE.Tracker.Issues.Hosting.Notice in '..\Packages\Atlas.IDE.Tracker\Source\Issues\Hosting\Atlas.IDE.Tracker.Issues.Hosting.Notice.pas',
  Atlas.Plugin.ActivityBar.Contract in '..\Packages\Atlas.Plugin\Source\ActivityBar\Atlas.Plugin.ActivityBar.Contract.pas',
  Atlas.Plugin.ActivityBar.Docking in '..\Packages\Atlas.Plugin\Source\ActivityBar\Atlas.Plugin.ActivityBar.Docking.pas',
  Atlas.Plugin.ActivityBar.Layout in '..\Packages\Atlas.Plugin\Source\ActivityBar\Atlas.Plugin.ActivityBar.Layout.pas',
  Atlas.Plugin.Build.Contract in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.Contract.pas',
  Atlas.Plugin.Build.Events in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.Events.pas',
  Atlas.Plugin.Build.GateBranches in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.GateBranches.pas',
  Atlas.Plugin.Build.OpenBuildSettings in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.OpenBuildSettings.pas',
  Atlas.Plugin.Build.PipelineSettings in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.PipelineSettings.pas',
  Atlas.Plugin.Build.Contract.Report in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.Contract.Report.pas',
  Atlas.Plugin.Build.SlowBuild in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.SlowBuild.pas',
  Atlas.Plugin.Build.Steps in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.Steps.pas',
  Atlas.Plugin.Build.LongBuild in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.LongBuild.pas',
  Atlas.Plugin.Build.Verdict in '..\Packages\Atlas.Plugin\Source\Build\Atlas.Plugin.Build.Verdict.pas',
  Atlas.Plugin.Diagnostics.BugReport in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.BugReport.pas',
  Atlas.Plugin.Diagnostics.Contract in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Contract.pas',
  Atlas.Plugin.Diagnostics.Contract.LateCalls in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Contract.LateCalls.pas',
  Atlas.Plugin.Diagnostics.Contract.Faults in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Contract.Faults.pas',
  Atlas.Plugin.Diagnostics.RunningFeature in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.RunningFeature.pas',
  Atlas.Plugin.Diagnostics.Guard in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Guard.pas',
  Atlas.Plugin.Diagnostics.LateCalls in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.LateCalls.pas',
  Atlas.Plugin.Diagnostics.FaultPoints in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.FaultPoints.pas',
  Atlas.Plugin.Diagnostics.GuiHandles in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.GuiHandles.pas',
  Atlas.Plugin.Diagnostics.LogRedaction in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.LogRedaction.pas',
  Atlas.Plugin.Diagnostics.MainThread in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.MainThread.pas',
  Atlas.Plugin.Diagnostics.ModuleLoad in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.ModuleLoad.pas',
  Atlas.Plugin.Diagnostics.ModuleLoadView in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.ModuleLoadView.pas',
  Atlas.Plugin.Diagnostics.ModuleLoadReport in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.ModuleLoadReport.pas',
  Atlas.Plugin.Diagnostics.ModuleTime in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.ModuleTime.pas',
  Atlas.Plugin.Diagnostics.CodeOwner in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.CodeOwner.pas',
  Atlas.Plugin.Diagnostics.PluginReport in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.PluginReport.pas',
  Atlas.Plugin.Diagnostics.GridLayout in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.GridLayout.pas',
  Atlas.Plugin.Diagnostics.StabilityView in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.StabilityView.pas',
  Atlas.Plugin.Diagnostics.StabilityModel in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.StabilityModel.pas',
  Atlas.Plugin.Diagnostics.StabilityLayout in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.StabilityLayout.pas',
  Atlas.Plugin.Diagnostics.PluginTimings in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.PluginTimings.pas',
  Atlas.Plugin.Diagnostics.Shutdown in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Shutdown.pas',
  Atlas.Plugin.Calls.Contract in '..\Packages\Atlas.Plugin\Source\Calls\Atlas.Plugin.Calls.Contract.pas',
  Atlas.Plugin.Calls.Optional in '..\Packages\Atlas.Plugin\Source\Calls\Atlas.Plugin.Calls.Optional.pas',
  Atlas.Plugin.Diagnostics.Strings in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Strings.pas',
  Atlas.Plugin.Diagnostics.Timing in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.Timing.pas',
  Atlas.Plugin.Diagnostics.UnloadSafety in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.UnloadSafety.pas',
  Atlas.Plugin.Diagnostics.WorkerSlot in '..\Packages\Atlas.Plugin\Source\Diagnostics\Atlas.Plugin.Diagnostics.WorkerSlot.pas',
  Atlas.Plugin.Editor.BufferText in '..\Packages\Atlas.Plugin\Source\Editor\Atlas.Plugin.Editor.BufferText.pas',
  Atlas.Plugin.Editor.TextOffsets in '..\Packages\Atlas.Plugin\Source\Editor\Atlas.Plugin.Editor.TextOffsets.pas',
  Atlas.Plugin.Files.Contract in '..\Packages\Atlas.Plugin\Source\Files\Atlas.Plugin.Files.Contract.pas',
  Atlas.Plugin.Files.EncodingDefault in '..\Packages\Atlas.Plugin\Source\Files\Atlas.Plugin.Files.EncodingDefault.pas',
  Atlas.Plugin.Files.TextFile in '..\Packages\Atlas.Plugin\Source\Files\Atlas.Plugin.Files.TextFile.pas',
  Atlas.Plugin.Generate.Contract in '..\Packages\Atlas.Plugin\Source\Generate\Atlas.Plugin.Generate.Contract.pas',
  Atlas.Plugin.Localization.FoundationTexts in '..\Packages\Atlas.Plugin\Source\Localization\Atlas.Plugin.Localization.FoundationTexts.pas',
  Atlas.Plugin.Localization.Language in '..\Packages\Atlas.Plugin\Source\Localization\Atlas.Plugin.Localization.Language.pas',
  Atlas.Plugin.Localization.Strings in '..\Packages\Atlas.Plugin\Source\Localization\Atlas.Plugin.Localization.Strings.pas',
  Atlas.Plugin.Lsp.Crashes in '..\Packages\Atlas.Plugin\Source\Lsp\Atlas.Plugin.Lsp.Crashes.pas',
  Atlas.Plugin.Lsp.Uris in '..\Packages\Atlas.Plugin\Source\Lsp\Atlas.Plugin.Lsp.Uris.pas',
  Atlas.Plugin.Notifications.Contract in '..\Packages\Atlas.Plugin\Source\Notifications\Atlas.Plugin.Notifications.Contract.pas',
  Atlas.Plugin.Notifications.Sources in '..\Packages\Atlas.Plugin\Source\Notifications\Atlas.Plugin.Notifications.Sources.pas',
  Atlas.Plugin.Product.Version in '..\Packages\Atlas.Plugin\Source\Product\Atlas.Plugin.Product.Version.pas',
  Atlas.Plugin.Projects.Contract in '..\Packages\Atlas.Plugin\Source\Projects\Atlas.Plugin.Projects.Contract.pas',
  Atlas.Plugin.Projects.PathCheck.Scan in '..\Packages\Atlas.Plugin\Source\Projects\Atlas.Plugin.Projects.PathCheck.Scan.pas',
  Atlas.Plugin.Projects.PathCheck in '..\Packages\Atlas.Plugin\Source\Projects\Atlas.Plugin.Projects.PathCheck.pas',
  Atlas.Plugin.Projects.Version in '..\Packages\Atlas.Plugin\Source\Projects\Atlas.Plugin.Projects.Version.pas',
  Atlas.Plugin.Registration.Contract in '..\Packages\Atlas.Plugin\Source\Registration\Atlas.Plugin.Registration.Contract.pas',
  Atlas.Plugin.Registration in '..\Packages\Atlas.Plugin\Source\Registration\Atlas.Plugin.Registration.pas',
  Atlas.Plugin.Settings.Access in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Access.pas',
  Atlas.Plugin.Settings.ContextMenuGroups in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.ContextMenuGroups.pas',
  Atlas.Plugin.Settings.Contract in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Contract.pas',
  Atlas.Plugin.Settings.DataBreakClasses in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.DataBreakClasses.pas',
  Atlas.Plugin.Settings.EventBreakNames in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.EventBreakNames.pas',
  Atlas.Plugin.Settings.Exchange in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Exchange.pas',
  Atlas.Plugin.Settings.HiddenPlaces in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.HiddenPlaces.pas',
  Atlas.Plugin.Settings.ItemList in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.ItemList.pas',
  Atlas.Plugin.Settings.JsonText in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.JsonText.pas',
  Atlas.Plugin.Settings.KeyCodes in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.KeyCodes.pas',
  Atlas.Plugin.Settings.Memory in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Memory.pas',
  Atlas.Plugin.Settings.OverviewKinds in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.OverviewKinds.pas',
  Atlas.Plugin.Settings.ProblemsBar in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.ProblemsBar.pas',
  Atlas.Plugin.Settings.ProblemsTypingHold in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.ProblemsTypingHold.pas',
  Atlas.Plugin.Settings.ProblemsUpdate in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.ProblemsUpdate.pas',
  Atlas.Plugin.Settings.Reassigned in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Reassigned.pas',
  Atlas.Plugin.Settings.StatusBarItems in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.StatusBarItems.pas',
  Atlas.Plugin.CiBuild.Contract in '..\Packages\Atlas.Plugin\Source\CiBuild\Atlas.Plugin.CiBuild.Contract.pas',
  Atlas.Plugin.Settings.TeamFile in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.TeamFile.pas',
  Atlas.Plugin.Settings.TeamFile.Reader in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.TeamFile.Reader.pas',
  Atlas.Plugin.Settings.ToolbarItems in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.ToolbarItems.pas',
  Atlas.Plugin.Settings.Values.Assistants in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Assistants.pas',
  Atlas.Plugin.Settings.Values.Bookmarks in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Bookmarks.pas',
  Atlas.Plugin.Settings.Values.Build in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Build.pas',
  Atlas.Plugin.Settings.Values.CodeActions in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.CodeActions.pas',
  Atlas.Plugin.Settings.Values.Completion in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Completion.pas',
  Atlas.Plugin.Settings.Values.Debug in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Debug.pas',
  Atlas.Plugin.Settings.Values.Editor.StickyScroll in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Editor.StickyScroll.pas',
  Atlas.Plugin.Settings.Values.Editor.UnitSearch in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Editor.UnitSearch.pas',
  Atlas.Plugin.Settings.Values.Editor in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Editor.pas',
  Atlas.Plugin.Settings.Values.General in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.General.pas',
  Atlas.Plugin.Settings.Values.Highlighting in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Highlighting.pas',
  Atlas.Plugin.Settings.Values.Issues in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Issues.pas',
  Atlas.Plugin.Settings.Values.Keys in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Keys.pas',
  Atlas.Plugin.Settings.Values.Rules in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Rules.pas',
  Atlas.Plugin.Settings.Values.Snippets in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Snippets.pas',
  Atlas.Plugin.Settings.Values.VersionControl in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.VersionControl.pas',
  Atlas.Plugin.Settings.Values.Welcome in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.Welcome.pas',
  Atlas.Plugin.Settings.Values in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.Values.pas',
  Atlas.Plugin.Settings.VisualizerKinds in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.VisualizerKinds.pas',
  Atlas.Plugin.Settings.WindowBars in '..\Packages\Atlas.Plugin\Source\Settings\Atlas.Plugin.Settings.WindowBars.pas',
  Atlas.Plugin.Settings.Contract.VisualizerKinds in '..\Packages\Atlas.Plugin\Source\Settings\Contract\Atlas.Plugin.Settings.Contract.VisualizerKinds.pas',
  Atlas.Plugin.Style.Color in '..\Packages\Atlas.Plugin\Source\Style\Atlas.Plugin.Style.Color.pas',
  Atlas.Plugin.Style.Listeners in '..\Packages\Atlas.Plugin\Source\Style\Atlas.Plugin.Style.Listeners.pas',
  Atlas.Plugin.Style.Palette in '..\Packages\Atlas.Plugin\Source\Style\Atlas.Plugin.Style.Palette.pas',
  Atlas.Plugin.Style.Scaling in '..\Packages\Atlas.Plugin\Source\Style\Atlas.Plugin.Style.Scaling.pas',
  Atlas.Plugin.Style.Signal in '..\Packages\Atlas.Plugin\Source\Style\Atlas.Plugin.Style.Signal.pas',
  Atlas.Plugin.Style.Symbol in '..\Packages\Atlas.Plugin\Source\Style\Atlas.Plugin.Style.Symbol.pas',
  Atlas.Plugin.UnitProfile.Contract in '..\Packages\Atlas.Plugin\Source\UnitProfile\Atlas.Plugin.UnitProfile.Contract.pas',
  Atlas.Plugin.UnitProfile.Layout in '..\Packages\Atlas.Plugin\Source\UnitProfile\Atlas.Plugin.UnitProfile.Layout.pas',
  Atlas.Plugin.Updates.Check in '..\Packages\Atlas.Plugin\Source\Updates\Atlas.Plugin.Updates.Check.pas',
  Atlas.Plugin.Updates.Contract in '..\Packages\Atlas.Plugin\Source\Updates\Atlas.Plugin.Updates.Contract.pas',
  Atlas.ToolsApi.Editor.Buffer in '..\Packages\Atlas.ToolsApi\Source\Editor\Atlas.ToolsApi.Editor.Buffer.pas',
  Atlas.ToolsApi.Environment.Registry in '..\Packages\Atlas.ToolsApi\Source\Environment\Atlas.ToolsApi.Environment.Registry.pas',
  Atlas.ToolsApi.Files.OpenWatch in '..\Packages\Atlas.ToolsApi\Source\Files\Atlas.ToolsApi.Files.OpenWatch.pas',
  Atlas.ToolsApi.Files.DiffViewer in '..\Packages\Atlas.ToolsApi\Source\Files\Atlas.ToolsApi.Files.DiffViewer.pas',
  Atlas.ToolsApi.Files.Service in '..\Packages\Atlas.ToolsApi\Source\Files\Atlas.ToolsApi.Files.Service.pas',
  Atlas.ToolsApi.Theme.Style in '..\Packages\Atlas.ToolsApi\Source\Theme\Atlas.ToolsApi.Theme.Style.pas',
  Atlas.ToolsApi.Theme.Symbol in '..\Packages\Atlas.ToolsApi\Source\Theme\Atlas.ToolsApi.Theme.Symbol.pas',
  Atlas.ToolsApi.Windows.DockPlan in '..\Packages\Atlas.ToolsApi\Source\Windows\Atlas.ToolsApi.Windows.DockPlan.pas',
  Atlas.ToolsApi.Windows.DockWindow in '..\Packages\Atlas.ToolsApi\Source\Windows\Atlas.ToolsApi.Windows.DockWindow.pas',
  Atlas.ToolsApi.Windows.DockFlow in '..\Packages\Atlas.ToolsApi\Source\Windows\Atlas.ToolsApi.Windows.DockFlow.pas',
  Atlas.ToolsApi.Windows.Contract.DockSession in '..\Packages\Atlas.ToolsApi\Source\Windows\Contract\Atlas.ToolsApi.Windows.Contract.DockSession.pas',
  Atlas.ToolsApi.Windows.DockSession in '..\Packages\Atlas.ToolsApi\Source\Windows\Atlas.ToolsApi.Windows.DockSession.pas',
  Atlas.ToolsApi.Windows.FrameDock in '..\Packages\Atlas.ToolsApi\Source\Windows\Atlas.ToolsApi.Windows.FrameDock.pas',
  Atlas.ToolsApi.Windows.Messages in '..\Packages\Atlas.ToolsApi\Source\Windows\Atlas.ToolsApi.Windows.Messages.pas',
  Atlas.ToolsApi.Windows.SideDock in '..\Packages\Atlas.ToolsApi\Source\Windows\Atlas.ToolsApi.Windows.SideDock.pas',
  Atlas.Vcl.Controls.BarCustomizer in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.BarCustomizer.pas',
  Atlas.Vcl.Controls.Helpers in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.Helpers.pas',
  Atlas.Vcl.Controls.ListBox in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.ListBox.pas',
  Atlas.Vcl.Controls.Menus in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.Menus.pas',
  Atlas.Vcl.Controls.PaintSurface in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.PaintSurface.pas',
  Atlas.Vcl.Controls.SplitPane in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.SplitPane.pas',
  Atlas.Vcl.Controls.EmptyNote in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.EmptyNote.pas',
  Atlas.Vcl.Controls.StatusLine in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.StatusLine.pas',
  Atlas.Vcl.Controls.WndProcHook in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.WndProcHook.pas',
  Atlas.Vcl.Controls.WrapLabel in '..\Packages\Atlas.Vcl\Source\Controls\Atlas.Vcl.Controls.WrapLabel.pas',
  Atlas.Vcl.Forms.Dialog in '..\Packages\Atlas.Vcl\Source\Forms\Atlas.Vcl.Forms.Dialog.pas',
  Atlas.Vcl.Images.Symbol in '..\Packages\Atlas.Vcl\Source\Images\Atlas.Vcl.Images.Symbol.pas',
  Atlas.Vcl.Notifications.Notice in '..\Packages\Atlas.Vcl\Source\Notifications\Atlas.Vcl.Notifications.Notice.pas',
  Atlas.Vcl.Popup.Accessibility in '..\Packages\Atlas.Vcl\Source\Popup\Atlas.Vcl.Popup.Accessibility.pas',
  Atlas.Vcl.Popup.Contract in '..\Packages\Atlas.Vcl\Source\Popup\Atlas.Vcl.Popup.Contract.pas',
  Atlas.Vcl.Popup.Draw in '..\Packages\Atlas.Vcl\Source\Popup\Atlas.Vcl.Popup.Draw.pas',
  Atlas.Vcl.Popup.Window in '..\Packages\Atlas.Vcl\Source\Popup\Atlas.Vcl.Popup.Window.pas',
  Atlas.Vcl.Theme.Scaling in '..\Packages\Atlas.Vcl\Source\Theme\Atlas.Vcl.Theme.Scaling.pas',
  Atlas.Vcl.Theme.Service in '..\Packages\Atlas.Vcl\Source\Theme\Atlas.Vcl.Theme.Service.pas',
  Atlas.Tests.FixedSettings in 'Support\Atlas.Tests.FixedSettings.pas',
  Atlas.Tests.TempFolder in 'Support\Atlas.Tests.TempFolder.pas',
  Atlas.IDE.Base.Platform.Diagnostics.BugReport.Tests in 'Plugin\Atlas.IDE.Base.Platform.Diagnostics.BugReport.Tests.pas',
  Atlas.IDE.Base.Platform.Diagnostics.GuiHandles.Tests in 'Plugin\Atlas.IDE.Base.Platform.Diagnostics.GuiHandles.Tests.pas',
  Atlas.IDE.Base.Platform.Diagnostics.PackageInput.Tests in 'Plugin\Atlas.IDE.Base.Platform.Diagnostics.PackageInput.Tests.pas',
  Atlas.IDE.Base.Platform.Diagnostics.TimingWindow.Tests in 'Plugin\Atlas.IDE.Base.Platform.Diagnostics.TimingWindow.Tests.pas',
  Atlas.IDE.Base.Platform.Projects.Context.Tests in 'Plugin\Atlas.IDE.Base.Platform.Projects.Context.Tests.pas',
  Atlas.IDE.Base.Platform.TeamFile.Tests in 'Plugin\Atlas.IDE.Base.Platform.TeamFile.Tests.pas',
  Atlas.IDE.Tracker.Issues.Hosting.Notice.Tests in 'Plugin\Atlas.IDE.Tracker.Issues.Hosting.Notice.Tests.pas',
  Atlas.ToolsApi.Editor.Buffer.Tests in 'Plugin\Atlas.ToolsApi.Editor.Buffer.Tests.pas',
  Atlas.ToolsApi.Environment.Registry.Tests in 'Plugin\Atlas.ToolsApi.Environment.Registry.Tests.pas',
  Atlas.ToolsApi.Files.OpenWatch.Tests in 'Plugin\Atlas.ToolsApi.Files.OpenWatch.Tests.pas',
  Atlas.ToolsApi.Files.Service.Tests in 'Plugin\Atlas.ToolsApi.Files.Service.Tests.pas',
  Atlas.ToolsApi.Theme.Style.Tests in 'Plugin\Atlas.ToolsApi.Theme.Style.Tests.pas',
  Atlas.ToolsApi.Theme.Symbol.Tests in 'Plugin\Atlas.ToolsApi.Theme.Symbol.Tests.pas',
  Atlas.ToolsApi.Windows.DockWindow.Tests in 'Plugin\Atlas.ToolsApi.Windows.DockWindow.Tests.pas',
  Atlas.ToolsApi.Windows.DockFlow.Tests in 'Plugin\Atlas.ToolsApi.Windows.DockFlow.Tests.pas',
  Atlas.ToolsApi.Windows.FrameDock.Tests in 'Plugin\Atlas.ToolsApi.Windows.FrameDock.Tests.pas',
  Atlas.ToolsApi.Files.DiffViewer.Tests in 'Plugin\Atlas.ToolsApi.Files.DiffViewer.Tests.pas',
  Atlas.ToolsApi.Windows.Messages.Tests in 'Plugin\Atlas.ToolsApi.Windows.Messages.Tests.pas';

// Atlas-Symbol (#751) für die Tests des Symbols.
{$R '..\Packages\Atlas.IDE.Base\Resources\Symbol\Atlas.Symbol.res'}

{$IFNDEF TESTINSIGHT}
var
  Runner: ITestRunner;
  Results: IRunResults;
  Logger: ITestLogger;
  NUnitLogger: ITestLogger;
{$ENDIF}
begin
  // Tests bilden Namen von Arbeitsordnern mit Random; ohne Randomize hätten zwei gleichzeitige Läufe dieselben.
  Randomize;
  // Protokoll der Absturzsicherung in einen eigenen Ordner, nicht in das atlas.log der installierten Atlas-Version.
  TAtlasGuard.RotatingLog.Folder := TPath.Combine(TPath.GetTempPath, 'AtlasPluginTests' + PathDelim + 'Logs');
{$IFDEF TESTINSIGHT}
  TestInsight.DUnitX.RunRegisteredTests;
{$ELSE}
  try
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.UseRTTI := True;
    Runner.FailsOnNoAsserts := False;

    if TDUnitX.Options.ConsoleMode <> TDunitXConsoleMode.Off then
    begin
      Logger := TDUnitXConsoleLogger.Create(TDUnitX.Options.ConsoleMode = TDunitXConsoleMode.Quiet);
      Runner.AddLogger(Logger);
    end;
    NUnitLogger := TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile);
    Runner.AddLogger(NUnitLogger);

    Results := Runner.Execute;
    if not Results.AllPassed then
    begin
      System.ExitCode := EXIT_ERRORS;
    end;

    {$IFNDEF CI}
    if TDUnitX.Options.ExitBehavior = TDUnitXExitBehavior.Pause then
    begin
      System.Write('Fertig. <Enter> zum Beenden drücken.');
      System.Readln;
    end;
    {$ENDIF}
  except
    on E: Exception do
    begin
      System.Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := EXIT_ERRORS;
    end;
  end;
{$ENDIF}
end.
