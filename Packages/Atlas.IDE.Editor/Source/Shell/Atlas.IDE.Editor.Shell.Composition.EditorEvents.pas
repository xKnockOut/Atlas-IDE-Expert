/// <summary>Empfänger für „Ansicht gewechselt“ und „Text geändert“ in den Editorfenstern.</summary>
/// <remarks>Reihenfolge und Sicherung je Funktion stehen in den Tabellen am Ende der Unit. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Shell.Composition.EditorEvents;

interface

uses
  Atlas.ToolsApi.Editor.ViewEvents;

/// <summary>Empfänger aller Features für eine andere Ansicht oben.</summary>
function ViewActivatedHandlers: TArray<TAtlasEditorViewHandler>;
/// <summary>Empfänger aller Features für geänderten Text.</summary>
function ViewModifiedHandlers: TArray<TAtlasEditorViewHandler>;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions;

const
  // Protokollzeile (nicht übersetzt, wie das übrige Protokoll).
  cLogModuleViewFailed = 'Ansichtswechsel im Modul: ';

/// <summary>Ein Mustervorschlag gilt nur in seiner Ansicht (#671).</summary>
procedure DismissPattern;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.PatternDismiss);
end;

/// <summary>Ein gelernter Vorschlag (#1890) gilt nur in seiner Ansicht.</summary>
procedure DismissGhost;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.GhostDismiss);
end;

/// <summary>Zusatzmarken (#589) gelten nur in ihrer Ansicht.</summary>
procedure DismissMultiCursor;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.MultiCursor.Dismiss);
end;

/// <summary>Mitziehen von Bezeichnern (#658) endet mit seiner Ansicht.</summary>
procedure DismissLinkedEditing;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.LinkedEditing.Dismiss);
end;

/// <summary>Einfügen mit uses-Ergänzung (#515): Das Fenster gilt nur in seiner Ansicht.</summary>
procedure DismissSmartPaste;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.SmartPasteDismiss);
end;

/// <summary>Umschließung entfernen (#657): Liste und Vorschau gelten nur in ihrer Ansicht.</summary>
procedure DismissUnwrap;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Unwrap.Dismiss);
end;

/// <summary>Module (#1455), z. B. „Gezielt hineinspringen“: Listen gehören zur bisherigen Ansicht.</summary>
procedure NotifyModules;
var
  mFailure: string;
begin
  for mFailure in TAtlasModuleContributions.EditorViewActivated(AtlasModuleRegistry) do
  begin
    TAtlasGuard.Log(cLogModuleViewFailed + mFailure);
  end;
end;

/// <summary>Typ des Ausdrucks (#689): Der Tooltip gilt nur in seiner Ansicht.</summary>
procedure DismissExpressionType;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.ExpressionType.Dismiss);
end;

/// <summary>Methodenreihenfolge (#660): Neue Rümpfe zählen gegen den Stand der neuen Ansicht.</summary>
procedure PlacementViewActivated;
begin
  TAtlasEditorFeatureActions.MethodPlacementViewActivated;
end;

/// <summary>Regionen beim Öffnen (#1814): eine frisch geöffnete Datei bei ihrer ersten Anzeige falten.</summary>
procedure FoldOnOpen;
begin
  TAtlasEditorFeatureActions.FoldsViewActivated;
end;

/// <summary>Schnellbefehle mit „/“ (#293).</summary>
procedure SlashModified(AView: IOTAEditView);
begin
  TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.SlashCommands.EditorModified, AView);
end;

/// <summary>Zeilenumbruch für Kommentar und Muster fortsetzen (#696, #671), unabhängig von den Schrägstrich-Befehlen;
/// ein sichtbarer Mustervorschlag verschwindet mit jeder Änderung.</summary>
procedure EnterModified(AView: IOTAEditView);
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.PatternModified);
  TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.Typing.EnterModified, AView);
end;

/// <summary>begin beim Tippen zurückrücken (#3322).</summary>
procedure IndentModified(AView: IOTAEditView);
begin
  TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.Typing.SmartIndentModified, AView);
end;

/// <summary>Gelernte Vorschläge (#1890).</summary>
procedure GhostModified;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.GhostModified);
end;

/// <summary>Mehrfachmarken (#589): fremde Änderungen an allen Marken nachziehen.</summary>
procedure MultiCursorModified(AView: IOTAEditView);
begin
  TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.MultiCursor.Modified, AView);
end;

/// <summary>Bezeichner live mitziehen (#658): Änderungen der IDE am Namen nachziehen, sonst die Antwort verwerfen.
/// </summary>
procedure LinkedEditingModified(AView: IOTAEditView);
begin
  TAtlasEditorFeatureActions.RunView(TAtlasEditorFeatureActions.LinkedEditing.Modified, AView);
end;

/// <summary>Einfügen mit uses-Ergänzung (#515): nach einem Einfügen sehen, ein offenes Fenster schließen.</summary>
procedure SmartPasteModified;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.SmartPasteModified);
end;

/// <summary>Umschließung entfernen (#657): Jede Änderung schließt die Liste ohne Änderung.</summary>
procedure UnwrapModified;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Unwrap.Modified);
end;

/// <summary>Typ des Ausdrucks (#689): Jede Änderung schließt den Tooltip.</summary>
procedure ExpressionTypeModified;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.ExpressionType.Modified);
end;

/// <summary>Methodenreihenfolge (#660): nach der Ruhezeit auf neue Rümpfe sehen.</summary>
procedure PlacementModified;
begin
  TAtlasEditorFeatureActions.MethodPlacementModified;
end;

/// <summary>Bindet ARun an die Ansicht des Ereignisses; die Prozedur entsteht hier, damit die Diagnose sie diesem
/// Package zuordnet.</summary>
function WithView(const ARun: TProc<IOTAEditView>): TFunc<IOTAEditView, TProc>;
begin
  Result :=
    function(AView: IOTAEditView): TProc
    begin
      Result :=
        procedure
        begin
          ARun(AView);
        end;
    end;
end;

function ViewActivatedHandlers: TArray<TAtlasEditorViewHandler>;
begin
  Result := TArray<TAtlasEditorViewHandler>.Create(
    TAtlasEditorViewHandler.Plain(TAtlasFeature.ContinueLines, DismissPattern),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.LearnedSuggestions, DismissGhost),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.MultiCursor, DismissMultiCursor),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.LinkedEditing, DismissLinkedEditing),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.SmartPaste, DismissSmartPaste),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.Unwrap, DismissUnwrap),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.EditorCommands, NotifyModules),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.ExpressionType, DismissExpressionType),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.MethodPlacement, PlacementViewActivated),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.RegionFolds, FoldOnOpen));
end;

function ViewModifiedHandlers: TArray<TAtlasEditorViewHandler>;
begin
  Result := TArray<TAtlasEditorViewHandler>.Create(
    TAtlasEditorViewHandler.ForView(TAtlasFeature.SlashCommands, WithView(SlashModified)),
    TAtlasEditorViewHandler.ForView(TAtlasFeature.ContinueLines, WithView(EnterModified)),
    TAtlasEditorViewHandler.ForView(TAtlasFeature.SmartIndent, WithView(IndentModified)),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.LearnedSuggestions, GhostModified),
    TAtlasEditorViewHandler.ForView(TAtlasFeature.MultiCursor, WithView(MultiCursorModified)),
    TAtlasEditorViewHandler.ForView(TAtlasFeature.LinkedEditing, WithView(LinkedEditingModified)),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.SmartPaste, SmartPasteModified),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.Unwrap, UnwrapModified),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.ExpressionType, ExpressionTypeModified),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.MethodPlacement, PlacementModified));
end;

end.
