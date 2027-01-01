/// <summary>Teil der Kompositionswurzel, der die Verträge von Navigation, Kontextmenü, Verlauf und
/// Befehlsnutzung anmeldet.</summary>
/// <remarks>
/// Fenster und Leisten der Navigation (IAtlasNavigationWindows), das Kontextmenü (IAtlasEditorMenuState), der
/// Verlauf von „Schnell öffnen“ (IAtlasRecentFiles, #2288) und die Zählung der Befehle (IAtlasCommandUsage, #757). Die
/// Umsetzungen liegen in den Adapters von Base; ihre
/// Aufrufe aus Commands, Peek und Outline setzt diese Unit ein.
/// Atlas.IDE.Base.Shell.Composition.BaseContracts ruft ProvideNavigationContracts und nimmt die Anmeldungen
/// zurück.</remarks>
unit Atlas.IDE.Base.Shell.Composition.NavigationContracts;

interface

uses
  Atlas.Plugin.Registration.Contract;

/// <summary>Die Verträge in der Registry anmelden; der Aufrufer löst die Anmeldungen rückwärts.</summary>
function ProvideNavigationContracts: TArray<IAtlasRegistration>;

implementation

uses
  Atlas.Plugin.Commands.Usage,
  Atlas.IDE.Base.Foundation.CommandUsage,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Base.Foundation.RecentFiles,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Adapters.CommandUsage,
  Atlas.IDE.Base.Adapters.NavigationWindows,
  Atlas.IDE.Base.Adapters.EditorMenuState,
  Atlas.IDE.Base.Adapters.RecentFiles,
  Atlas.IDE.Base.Commands.Hosting.MenuContext,
  Atlas.IDE.Base.Commands.Hosting.Services,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.IDE.Base.Commands.Hosting.Usage,
  Atlas.IDE.Base.Outline.Hosting.SectionEdit,
  Atlas.IDE.Base.Shell.Composition.EditorBars,
  Atlas.IDE.Base.Shell.Composition.Tools;

/// <summary>Fenster und Leisten der Navigation aus Commands, Peek und Outline.</summary>
function NavigationHooks: TAtlasNavigationWindowsHooks;
begin
  Result.ShowQuickOpen := ShowQuickOpen;
  Result.PeekDefinition := PeekDefinition;
  Result.PeekReferences := PeekReferences;
  Result.FocusBreadcrumbs := FocusBreadcrumbs;
  Result.AppendSectionLine := TAtlasIdeSectionEdit.AppendAtCursor;
  Result.ToggleCounterpart := ToggleCounterpart;
end;

/// <summary>Menülage und Tastenkürzel-Tipps aus Commands.</summary>
function MenuStateHooks: TAtlasEditorMenuStateHooks;
begin
  Result.Refresh := TAtlasIdeMenuContext.Refresh;
  Result.Applies := TAtlasIdeMenuContext.Applies;
  Result.GroupShown := TAtlasIdeMenuContext.GroupShown;
  Result.ProblemCount := TAtlasIdeMenuContext.ProblemCount;
  Result.CommandInvoked := TAtlasCommandsServices.CommandInvoked;
end;

/// <summary>Zählung der Sitzung aus Commands; vor dem Laden und im Minimalmodus gibt es keine.</summary>
function UsageHooks: TAtlasCommandUsageHooks;
begin
  Result.Usage :=
    function: TAtlasCommandUsage
    begin
      Result := nil;
      if CommandUsage <> nil then
      begin
        Result := CommandUsage.Usage;
      end;
    end;
  Result.SaveNow :=
    procedure
    begin
      if CommandUsage <> nil then
      begin
        CommandUsage.SaveNow;
      end;
    end;
  Result.SaveLater :=
    procedure
    begin
      if CommandUsage <> nil then
      begin
        CommandUsage.Changed;
      end;
    end;
  Result.ResetCounts :=
    procedure
    begin
      if CommandUsage <> nil then
      begin
        CommandUsage.ResetCounts;
      end
      else
      begin
        TAtlasIdeCommandUsage.ResetFiles;
      end;
    end;
  Result.KeyOnlyText := TAtlasIdeShortcutTips.KeyOnlyText;
  Result.TipsFolder :=
    function: string
    begin
      Result := '';
      if CommandUsage <> nil then
      begin
        Result := CommandUsage.Folder;
      end;
    end;
  Result.TipsFile := TAtlasIdeCommandUsage.TipsFile;
  Result.UsageFile := TAtlasIdeCommandUsage.UsageFile;
end;

function ProvideNavigationContracts: TArray<IAtlasRegistration>;
begin
  Result := [
    AtlasModuleRegistry.Provide(IAtlasNavigationWindows,
      TAtlasIdeNavigationWindows.Create(NavigationHooks) as IAtlasNavigationWindows),
    AtlasModuleRegistry.Provide(IAtlasEditorMenuState,
      TAtlasIdeEditorMenuState.Create(MenuStateHooks) as IAtlasEditorMenuState),
    AtlasModuleRegistry.Provide(IAtlasRecentFiles, TAtlasIdeRecentFiles.Create(RecentFiles,
      ForgetRecentFile) as IAtlasRecentFiles),
    AtlasModuleRegistry.Provide(IAtlasCommandUsage,
      TAtlasIdeCommandUsageAccess.Create(UsageHooks) as IAtlasCommandUsage)];
end;

end.
