/// <summary>Kontextmenü des Editors und Ereignisse seiner Ansichten für die Features des Moduls.</summary>
/// <remarks>
/// Untermenü Atlas im Kontextmenü jedes Editorfensters (#399, Einträge in EditorMenu) und der Notifier der
/// Editorfenster: Er reicht „Ansicht gewechselt“ und „Text geändert“ an die Features weiter, jedes mit eigener
/// Sicherung. Die Befehle selbst liegen in den Features (TAtlasEditorFeatureActions).</remarks>
unit Atlas.IDE.Editor.Shell.Commands.Editor;

interface

uses
  ToolsAPI,
  Atlas.IDE.Editor.Shell.Commands.ContextMenu;

type
  /// <summary>Anmeldung von Kontextmenü und Notifier der Editorfenster.</summary>
  TAtlasIdeEditorCommands = class
  private class var
    FNotifier: INTAEditServicesNotifier;
    FNotifierIndex: Integer;
    FContextMenu: TAtlasIdeContextMenu;
  public
    /// <summary>Meldet den Notifier an und hängt das Untermenü Atlas ein.</summary>
    class procedure Install; static;
    /// <summary>Meldet den Notifier ab und gibt das Kontextmenü frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Nach geänderten Einstellungen: abschaltbare Einträge des Kontextmenüs (#1120) ein- bzw. ausblenden.
    /// </summary>
    class procedure ApplySettings; static;
    /// <summary>Untermenü Atlas in die Kontextmenüs der Editorfenster hängen.</summary>
    class procedure EnsureContextMenus; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DockForm,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Commands.EditorMenu;

const
  // Protokollzeile (nicht übersetzt, wie das übrige Protokoll).
  cLogModuleViewFailed = 'Ansichtswechsel im Modul: ';

type
  TEditorNotifier = class(TNotifierObject, INTAEditServicesNotifier)
  public
    procedure WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
    procedure WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
    procedure WindowActivated(const EditWindow: INTAEditWindow);
    procedure WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer; var Handled: Boolean);
    procedure EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
  end;

{ TEditorNotifier }

procedure TEditorNotifier.WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
begin
  if Show then
  begin
    TAtlasGuard.Run(TAtlasFeature.EditorCommands,
      procedure
      begin
        TAtlasIdeEditorCommands.EnsureContextMenus;
      end);
  end;
end;

procedure TEditorNotifier.WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
begin
end;

procedure TEditorNotifier.WindowActivated(const EditWindow: INTAEditWindow);
begin
end;

procedure TEditorNotifier.WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer;
  var Handled: Boolean);
begin
end;

procedure TEditorNotifier.EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  // Je Funktion mit ihrer eigenen Sicherung: Ein Fehler beim Schließen der einen lässt die übrigen nicht aus.
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    begin
      TAtlasIdeEditorCommands.EnsureContextMenus;
    end);
  // Ein Mustervorschlag gilt nur in seiner Ansicht (#671), ebenso Zusatzmarken (#589) und das Mitziehen von
  // Bezeichnern (#658).
  TAtlasGuard.Run(TAtlasFeature.ContinueLines,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.PatternDismiss);
    end);
  // Gelernte Vorschläge (#1890) ebenso.
  TAtlasGuard.Run(TAtlasFeature.LearnedSuggestions,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.GhostDismiss);
    end);
  TAtlasGuard.Run(TAtlasFeature.MultiCursor,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.MultiCursor.Dismiss);
    end);
  TAtlasGuard.Run(TAtlasFeature.LinkedEditing,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.LinkedEditing.Dismiss);
    end);
  // Einfügen mit uses-Ergänzung (#515): Das Fenster gilt nur in seiner Ansicht.
  TAtlasGuard.Run(TAtlasFeature.SmartPaste,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.SmartPasteDismiss);
    end);
  // Umschließung entfernen (#657): Liste und Vorschau ebenso.
  TAtlasGuard.Run(TAtlasFeature.Unwrap,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Unwrap.Dismiss);
    end);
  // Module (#1455), z. B. „Gezielt hineinspringen“: Listen gehören zur bisherigen Ansicht.
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    var
      mFailure: string;
    begin
      for mFailure in TAtlasModuleContributions.EditorViewActivated(AtlasModuleRegistry) do
      begin
        TAtlasGuard.Log(cLogModuleViewFailed + mFailure);
      end;
    end);
  // Typ des Ausdrucks (#689): Der Tooltip gilt nur in seiner Ansicht.
  TAtlasGuard.Run(TAtlasFeature.ExpressionType,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.ExpressionType.Dismiss);
    end);
  // Methodenreihenfolge (#660): Neue Rümpfe zählen gegen den Stand der neuen Ansicht.
  TAtlasGuard.Run(TAtlasFeature.MethodPlacement, TAtlasEditorFeatureActions.MethodPlacementViewActivated);
  // Regionen beim Öffnen (#1814): eine frisch geöffnete Datei bei ihrer ersten Anzeige falten.
  TAtlasGuard.Run(TAtlasFeature.RegionFolds, TAtlasEditorFeatureActions.FoldsViewActivated);
end;

procedure TEditorNotifier.EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
var
  mView: IOTAEditView;
begin
  mView := EditView;
  TAtlasGuard.Run(TAtlasFeature.SlashCommands,
    procedure
    begin
      TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.SlashCommands.EditorModified, mView);
    end);
  // Zeilenumbruch für Kommentar und Muster fortsetzen (#696, #671), unabhängig von den Schrägstrich-Befehlen;
  // ein sichtbarer Mustervorschlag verschwindet mit jeder Änderung.
  TAtlasGuard.Run(TAtlasFeature.ContinueLines,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.PatternModified);
      TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.Typing.EnterModified, mView);
    end);
  // begin beim Tippen zurückrücken (#3322).
  TAtlasGuard.Run(TAtlasFeature.SmartIndent,
    procedure
    begin
      TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.Typing.SmartIndentModified, mView);
    end);
  TAtlasGuard.Run(TAtlasFeature.LearnedSuggestions,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.GhostModified);
    end);
  // Mehrfachmarken (#589): fremde Änderungen an allen Marken nachziehen.
  TAtlasGuard.Run(TAtlasFeature.MultiCursor,
    procedure
    begin
      TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.MultiCursor.Modified, mView);
    end);
  // Bezeichner live mitziehen (#658): Änderungen der IDE am Namen nachziehen, sonst die Antwort verwerfen.
  TAtlasGuard.Run(TAtlasFeature.LinkedEditing,
    procedure
    begin
      TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.LinkedEditing.Modified, mView);
    end);
  // Einfügen mit uses-Ergänzung (#515): nach einem Einfügen sehen, ein offenes Fenster schließen.
  TAtlasGuard.Run(TAtlasFeature.SmartPaste,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.SmartPasteModified);
    end);
  // Umschließung entfernen (#657): Jede Änderung schließt die Liste ohne Änderung.
  TAtlasGuard.Run(TAtlasFeature.Unwrap,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Unwrap.Modified);
    end);
  // Typ des Ausdrucks (#689): Jede Änderung schließt den Tooltip.
  TAtlasGuard.Run(TAtlasFeature.ExpressionType,
    procedure
    begin
      TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.ExpressionType.Modified);
    end);
  // Methodenreihenfolge (#660): nach der Ruhezeit auf neue Rümpfe sehen.
  TAtlasGuard.Run(TAtlasFeature.MethodPlacement, TAtlasEditorFeatureActions.MethodPlacementModified);
end;

procedure TEditorNotifier.DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TEditorNotifier.DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TEditorNotifier.DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

{ TAtlasIdeEditorCommands }

class procedure TAtlasIdeEditorCommands.Install;
var
  mEditors: IOTAEditorServices;
begin
  FNotifierIndex := -1;
  FContextMenu := TAtlasIdeContextMenu.Create;
  TAtlasEditorMenu.Fill(FContextMenu);
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    FNotifier := TEditorNotifier.Create;
    FNotifierIndex := mEditors.AddNotifier(FNotifier);
  end;
  EnsureContextMenus;
end;

class procedure TAtlasIdeEditorCommands.Uninstall;
var
  mEditors: IOTAEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mEditors.RemoveNotifier(FNotifierIndex);
  end;
  FNotifierIndex := -1;
  FNotifier := nil;
  FreeAndNil(FContextMenu);
end;

class procedure TAtlasIdeEditorCommands.ApplySettings;
begin
  if FContextMenu <> nil then
  begin
    FContextMenu.UpdateVisibility;
  end;
end;

class procedure TAtlasIdeEditorCommands.EnsureContextMenus;
begin
  if FContextMenu <> nil then
  begin
    FContextMenu.EnsureAll;
  end;
end;

end.
