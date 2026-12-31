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
  Atlas.IDE.Base.Commands.Hosting.QuickOpen,
  Atlas.IDE.Base.Commands.Hosting.MenuContext,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.IDE.Base.Commands.Hosting.Usage,
  Atlas.IDE.Base.Peek.Hosting.Commands,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBars,
  Atlas.IDE.Base.Outline.Hosting.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.SectionEdit;

/// <summary>Fenster und Leisten der Navigation aus Commands, Peek und Outline.</summary>
function NavigationHooks: TAtlasNavigationWindowsHooks;
begin
  Result.ShowQuickOpen := TAtlasIdeQuickOpen.Show;
  Result.PeekDefinition := TAtlasIdePeek.PeekDefinition;
  Result.PeekReferences := TAtlasIdePeek.PeekReferences;
  Result.FocusBreadcrumbs := TAtlasIdeBreadcrumbs.Focus;
  Result.AppendSectionLine := TAtlasIdeSectionEdit.AppendAtCursor;
  Result.ToggleCounterpart := TAtlasIdeCounterpart.Toggle;
end;

/// <summary>Menülage und Tastenkürzel-Tipps aus Commands.</summary>
function MenuStateHooks: TAtlasEditorMenuStateHooks;
begin
  Result.Refresh := TAtlasIdeMenuContext.Refresh;
  Result.Applies := TAtlasIdeMenuContext.Applies;
  Result.GroupShown := TAtlasIdeMenuContext.GroupShown;
  Result.ProblemCount := TAtlasIdeMenuContext.ProblemCount;
  Result.CommandInvoked := TAtlasIdeShortcutTips.Invoked;
end;

/// <summary>Zählung der Sitzung aus Commands; vor dem Laden und im Minimalmodus gibt es keine.</summary>
function UsageHooks: TAtlasCommandUsageHooks;
begin
  Result.Usage :=
    function: TAtlasCommandUsage
    begin
      Result := nil;
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        Result := TAtlasIdeCommandUsage.Instance.Usage;
      end;
    end;
  Result.SaveNow :=
    procedure
    begin
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        TAtlasIdeCommandUsage.Instance.SaveNow;
      end;
    end;
  Result.SaveLater :=
    procedure
    begin
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        TAtlasIdeCommandUsage.Instance.Changed;
      end;
    end;
  Result.ResetCounts := TAtlasIdeCommandUsage.ResetCounts;
  Result.KeyOnlyText := TAtlasIdeShortcutTips.KeyOnlyText;
  Result.TipsFolder :=
    function: string
    begin
      Result := '';
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        Result := TAtlasIdeCommandUsage.Instance.Folder;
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
    AtlasModuleRegistry.Provide(IAtlasRecentFiles, TAtlasIdeRecentFiles.Create(TAtlasIdeQuickOpen.RecentFiles,
      TAtlasIdeQuickOpen.ForgetRecent) as IAtlasRecentFiles),
    AtlasModuleRegistry.Provide(IAtlasCommandUsage,
      TAtlasIdeCommandUsageAccess.Create(UsageHooks) as IAtlasCommandUsage)];
end;

end.
