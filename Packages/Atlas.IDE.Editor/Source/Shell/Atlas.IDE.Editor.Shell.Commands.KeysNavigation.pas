/// <summary>Tasten der Editorbefehle für Navigation und Fenster.</summary>
/// <remarks>
/// Tasten der Editorbefehle für Navigation und Fenster, Teil von
/// TAtlasIdeEditorKeys.Rebind (Atlas.IDE.Base.Commands.Hosting.Bindings, Beschreibung dort):
/// Schnell öffnen (#503), Navigationsverlauf (#504), Definition und Referenzen
/// einblenden (#505), Erzeugen-Menü (#719), Benachrichtigungen (#601), Sprung zum
/// Gegenstück (#635), Brotkrumenleiste (#590) und nächste/vorherige Änderung
/// (#507). Jede Gruppe nur, solange ihre Einstellung an ist; sonst bleibt die
/// Taste der IDE bzw. frei.</remarks>
unit Atlas.IDE.Editor.Shell.Commands.KeysNavigation;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.EditorKeys;

type
  /// <summary>Tasten der Editorbefehle für Navigation und Fenster, je Gruppe.</summary>
  TAtlasNavigationKeys = record
  public
    /// <summary>Schnell öffnen, Navigationsverlauf, Definition und Referenzen einblenden.</summary>
    class procedure AddJumps(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
    /// <summary>Erzeugen-Menü, Benachrichtigungen, Sprung zum Gegenstück, Brotkrumenleiste, Änderungen.</summary>
    class procedure AddWindows(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Workbench;

function Text(AId: TAtlasTextId): string;
begin
  Result := TAtlasStrings.Text(AId);
end;

/// <summary>Sprung zum Gegenstück (#635), mit ASelect bis dorthin markiert.</summary>
function JumpToMatch(ASelect: Boolean): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasEditorFeatureActions.Navigation.RunJumpToMatch(ASelect);
    end;
end;

/// <summary>Nächste bzw. vorherige Änderung (#507).</summary>
function GoToChange(AForward: Boolean): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasEditorWorkbench.GoToChange(AForward);
    end;
end;

/// <summary>Erzeugen-Menü (#719).</summary>
procedure ShowGenerate;
begin
  TAtlasEditorWorkbench.MenuState.ShowGenerate;
end;

/// <summary>Schnell öffnen (#503).</summary>
procedure ShowQuickOpen;
begin
  TAtlasEditorWorkbench.Windows.ShowQuickOpen;
end;

/// <summary>Im Verlauf zurück (#504).</summary>
procedure GoBack;
begin
  TAtlasEditorWorkbench.Navigation.GoBack;
end;

/// <summary>Im Verlauf vor (#504).</summary>
procedure GoForward;
begin
  TAtlasEditorWorkbench.Navigation.GoForward;
end;

/// <summary>Zur letzten Änderung (#504).</summary>
procedure GoLastEdit;
begin
  TAtlasEditorWorkbench.Navigation.GoLastEdit;
end;

/// <summary>Definition einblenden (#505).</summary>
procedure PeekDefinition;
begin
  TAtlasEditorWorkbench.Windows.PeekDefinition;
end;

/// <summary>Referenzen einblenden (#505).</summary>
procedure PeekReferences;
begin
  TAtlasEditorWorkbench.Windows.PeekReferences;
end;

/// <summary>Gegenstück neben dem Editor (#2564).</summary>
procedure ToggleCounterpart;
begin
  TAtlasEditorWorkbench.Windows.ToggleCounterpart;
end;

/// <summary>Benachrichtigungen (#601).</summary>
procedure ShowNotifications;
begin
  TAtlasEditorWorkbench.Windows.ShowNotifications;
end;

/// <summary>Brotkrumenleiste (#590).</summary>
procedure FocusBreadcrumbs;
begin
  TAtlasEditorWorkbench.Windows.FocusBreadcrumbs;
end;

/// <summary>Neue Zeile am Ende des Abschnitts (#1768).</summary>
procedure AppendSectionLine;
begin
  TAtlasEditorWorkbench.Windows.AppendSectionLine;
end;

{ TAtlasNavigationKeys }

class procedure TAtlasNavigationKeys.AddJumps(const AKeys: IAtlasEditorKeySink;
  const ASettings: TAtlasPluginSettings);
begin
  // Schnell öffnen (#503): aus = Strg+P bleibt der IDE.
  if ASettings.QuickOpen then
  begin
    AKeys.AddKey(TAtlasFeature.Palette, ASettings.QuickOpenKey, Text(TAtlasTextId.QuickOpenTitle),
      ShowQuickOpen);
  end;
  // Navigationsverlauf (#504): aus = Alt+Links/Rechts bleiben Zurück/Vor der IDE.
  if ASettings.NavHistory then
  begin
    AKeys.AddPriorityKey(TAtlasFeature.NavHistory, ASettings.NavBackKey, Text(TAtlasTextId.NavBackCommand),
      GoBack, True);
    AKeys.AddPriorityKey(TAtlasFeature.NavHistory, ASettings.NavForwardKey, Text(TAtlasTextId.NavForwardCommand),
      GoForward, True);
    AKeys.AddKey(TAtlasFeature.NavHistory, ASettings.LastEditKey, Text(TAtlasTextId.NavLastEditCommand),
      GoLastEdit);
  end;
  // Definition und Referenzen einblenden (#505).
  if ASettings.Peek then
  begin
    AKeys.AddKey(TAtlasFeature.Peek, ASettings.PeekDefinitionKey, Text(TAtlasTextId.PeekDefinitionCommand),
      PeekDefinition);
    AKeys.AddKey(TAtlasFeature.Peek, ASettings.PeekReferencesKey, Text(TAtlasTextId.PeekReferencesCommand),
      PeekReferences);
    // Gegenstück neben dem Editor (#2564): ohne Vorgabe, 0 = keine Taste.
    AKeys.AddKey(TAtlasFeature.Peek, ASettings.CounterpartViewKey, Text(TAtlasTextId.CounterpartViewCommand),
      ToggleCounterpart);
  end;
end;

class procedure TAtlasNavigationKeys.AddWindows(const AKeys: IAtlasEditorKeySink;
  const ASettings: TAtlasPluginSettings);
begin
  // Erzeugen-Menü (#719): aus = Alt+Einfg bleibt frei.
  if ASettings.GenerateMenu then
  begin
    AKeys.AddKey(TAtlasFeature.Generate, ASettings.GenerateMenuKey, Text(TAtlasTextId.GenerateMenuCommand),
      ShowGenerate);
  end;
  // Benachrichtigungen (#601): aus = Strg+Umschalt+Alt+N bleibt frei.
  if ASettings.Notifications then
  begin
    AKeys.AddKey(TAtlasFeature.Notifications, ASettings.NotificationsKey, Text(TAtlasTextId.NotificationsCommand),
      ShowNotifications);
  end;
  // Sprung zum Gegenstück (#635): aus = Strg+Ü und Strg+Umschalt+Ü bleiben frei.
  if ASettings.JumpToMatch then
  begin
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.JumpToMatchKey, Text(TAtlasTextId.JumpToMatchCommand),
      JumpToMatch(False));
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.JumpToMatchSelectKey,
      Text(TAtlasTextId.JumpToMatchSelectCommand), JumpToMatch(True));
  end;
  // Brotkrumenleiste (#590): aus = Strg+Umschalt+. bleibt frei.
  if ASettings.Breadcrumbs then
  begin
    AKeys.AddKey(TAtlasFeature.Breadcrumbs, ASettings.BreadcrumbsKey, Text(TAtlasTextId.BreadcrumbsCommand),
      FocusBreadcrumbs);
  end;
  // Neue Zeile am Ende des Abschnitts (#1768): ohne Vorgabe, aus = Taste frei.
  if ASettings.Breadcrumbs and ASettings.BreadcrumbsSectionAppend then
  begin
    AKeys.AddKey(TAtlasFeature.Breadcrumbs, ASettings.SectionAppendKey, Text(TAtlasTextId.SectionAppendCommand),
      AppendSectionLine);
  end;
  // Nächste/vorherige Änderung (#507): aus = beide Tasten bleiben frei.
  if ASettings.GitGutter then
  begin
    AKeys.AddKey(TAtlasFeature.LineChanges, ASettings.NextChangeKey, Text(TAtlasTextId.NextChangeCommand),
      GoToChange(True));
    AKeys.AddKey(TAtlasFeature.LineChanges, ASettings.PreviousChangeKey, Text(TAtlasTextId.PreviousChangeCommand),
      GoToChange(False));
  end;
end;

end.
