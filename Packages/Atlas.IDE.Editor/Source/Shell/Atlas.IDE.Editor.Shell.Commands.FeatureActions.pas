/// <summary>Befehle der Features des Moduls für Menü, Tasten und Befehlspalette, über die Records ihrer
/// Contracts.</summary>
/// <remarks>
/// Befehle der Features des Moduls für Menü, Tasten und Befehlspalette (#3093): Die Befehle erreichen das Hosting
/// eines Features nie direkt, sondern über den Record seines Contracts. Die Composition des Moduls setzt ihn beim
/// Start aus der Composition des Features und leert ihn beim Stop; ohne laufendes Feature sind alle Einträge leer.
/// </remarks>
unit Atlas.IDE.Editor.Shell.Commands.FeatureActions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.CodeActions.Contract,
  Atlas.IDE.Editor.Folds.Contract,
  Atlas.IDE.Editor.Formatting.Contract,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Outline.Contract,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.IDE.Editor.LineMove.Contract,
  Atlas.IDE.Editor.LinkedEditing.Contract,
  Atlas.IDE.Editor.Navigation.Contract,
  Atlas.IDE.Editor.Refactoring.Contract.Commands,
  Atlas.IDE.Editor.Selection.Contract,
  Atlas.IDE.Editor.SlashCommands.Contract,
  Atlas.IDE.Editor.TestUnitLens.Contract,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.Typing.Contract.Actions,
  Atlas.IDE.Editor.TextUndo.Contract,
  Atlas.IDE.Editor.Templates.Contract,
  Atlas.IDE.Editor.Unwrap.Contract,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasEditorFeatureActions = record
  private class var
    FCodeActions: TAtlasCodeActionCommands;
    FRefactoring: TAtlasRefactoringActions;
    FFolds: TAtlasRegionFoldActions;
    FBlockFolds: TAtlasBlockFoldActions;
    FHide: TAtlasHideActions;
    FOutline: TAtlasOutlineActions;
    FNavigation: TAtlasNavigationActions;
    FSelection: TAtlasSelectionActions;
    FFormatting: TAtlasFormattingActions;
    FSlashCommands: TAtlasSlashCommandActions;
    FTestUnits: TAtlasTestUnitActions;
    FExpressionType: TAtlasExpressionTypeActions;
    FLineMove: TAtlasLineMoveActions;
    FLinkedEditing: TAtlasLinkedEditingActions;
    FMultiCursor: TAtlasMultiCursorActions;
    FTyping: TAtlasTypingActions;
    FTextUndo: TAtlasTextUndoActions;
    FTemplates: TAtlasTemplateActions;
    FUnwrap: TAtlasUnwrapActions;
    FToolbar: TAtlasToolbarActions;
    FMethodPlacement: IAtlasMethodPlacement;
  public
    /// <summary>Ruft AAction (einen Eintrag der Befehls-Records), wenn gesetzt.</summary>
    class procedure Run(const AAction: TProc); static;
    /// <summary>Befehle der Bearbeitungshilfen leeren (Typ des Ausdrucks, Faltungen, Zeilen verschieben, Mitziehen,
    /// mehrere Einfügemarken, Tipphilfen, Strg+Z für Text, Code-Vorlagen, Umschließung entfernen); beim Abmelden.
    /// </summary>
    class procedure ClearEditing; static;
    /// <summary>Code-Aktionen (#399).</summary>
    class property CodeActions: TAtlasCodeActionCommands read FCodeActions write FCodeActions;
    /// <summary>„Sicher löschen“ am Cursor (#716).</summary>
    class property Refactoring: TAtlasRefactoringActions read FRefactoring write FRefactoring;
    /// <summary>Regionen zu- und aufklappen (#1814).</summary>
    class property Folds: TAtlasRegionFoldActions read FFolds write FFolds;
    /// <summary>Große Blöcke ein- und aufklappen (#2795).</summary>
    class property BlockFolds: TAtlasBlockFoldActions read FBlockFolds write FBlockFolds;
    /// <summary>Ausblenden am Element (#628).</summary>
    class property Hide: TAtlasHideActions read FHide write FHide;
    /// <summary>Gliederungsfenster (#537).</summary>
    class property Outline: TAtlasOutlineActions read FOutline write FOutline;
    /// <summary>Sprünge: Typdefinition, Deklaration ⇄ Implementierung, Gegenstück, nächster Befund; dazu der
    /// qualifizierte Name (#128).</summary>
    class property Navigation: TAtlasNavigationActions read FNavigation write FNavigation;
    /// <summary>Auswahl erweitern und verkleinern (#399), F3 mit Markierung.</summary>
    class property Selection: TAtlasSelectionActions read FSelection write FSelection;
    /// <summary>Formatieren (#43).</summary>
    class property Formatting: TAtlasFormattingActions read FFormatting write FFormatting;
    /// <summary>Schnellbefehle mit „/“ und ///-Gerüste (#293, #88).</summary>
    class property SlashCommands: TAtlasSlashCommandActions read FSlashCommands write FSlashCommands;
    /// <summary>Wechsel zwischen Unit und Testunit (#189).</summary>
    class property TestUnits: TAtlasTestUnitActions read FTestUnits write FTestUnits;
    /// <summary>Typ des Ausdrucks (#689).</summary>
    class property ExpressionType: TAtlasExpressionTypeActions read FExpressionType write FExpressionType;
    /// <summary>Zeilen verschieben und duplizieren (#634).</summary>
    class property LineMove: TAtlasLineMoveActions read FLineMove write FLineMove;
    /// <summary>Bezeichner mitziehen (#658).</summary>
    class property LinkedEditing: TAtlasLinkedEditingActions read FLinkedEditing write FLinkedEditing;
    /// <summary>Mehrere Einfügemarken (#589).</summary>
    class property MultiCursor: TAtlasMultiCursorActions read FMultiCursor write FMultiCursor;
    /// <summary>Tipphilfen: Muster, Schattentext, Einrücken, Einfügen, Blockkommentar, neue Zeile, Anweisung.
    /// </summary>
    class property Typing: TAtlasTypingActions read FTyping write FTyping;
    /// <summary>Strg+Z nur für Textänderungen (#3412).</summary>
    class property TextUndo: TAtlasTextUndoActions read FTextUndo write FTextUndo;
    /// <summary>Code-Vorlagen mit Atlas-Platzhaltern (#2656).</summary>
    class property Templates: TAtlasTemplateActions read FTemplates write FTemplates;
    /// <summary>Umschließung entfernen (#657).</summary>
    class property Unwrap: TAtlasUnwrapActions read FUnwrap write FUnwrap;
    /// <summary>Methodenrümpfe in Deklarationsreihenfolge (#660); nil, solange das Feature nicht läuft.</summary>
    class property MethodPlacement: IAtlasMethodPlacement read FMethodPlacement write FMethodPlacement;
    /// <summary>Läuft MethodPlacement und ist es eingeschaltet?</summary>
    class function MethodPlacementEnabled: Boolean; static;
    /// <summary>MethodPlacement.Run, wenn gesetzt.</summary>
    class procedure ArrangeMethods; static;
    /// <summary>MethodPlacement.Dismiss, wenn gesetzt (aus EditorViewActivated).</summary>
    class procedure MethodPlacementViewActivated; static;
    /// <summary>MethodPlacement.EditorModified, wenn gesetzt (aus EditorViewModified).</summary>
    class procedure MethodPlacementModified; static;
    /// <summary>Folds.ViewActivated, wenn gesetzt (aus EditorViewActivated).</summary>
    class procedure FoldsViewActivated; static;
    /// <summary>Ruft AEvent mit der Ansicht AView (IOTAEditView als IInterface), wenn gesetzt.</summary>
    class procedure RunView(const AEvent: TProc<IInterface>; const AView: IInterface); static;
    /// <summary>Ruft AAction, wenn gesetzt; sonst False (die Taste bleibt bei der IDE).</summary>
    class function Attempt(const AAction: TFunc<Boolean>): Boolean; static;
    /// <summary>Editorleiste (#1101).</summary>
    class property Toolbar: TAtlasToolbarActions read FToolbar write FToolbar;
    /// <summary>Befehle der Editorleiste, wenn gesetzt; für Menü, Tasten und Palette, die eine Prozedur
    /// brauchen.</summary>
    class procedure ToolbarGotoInterface; static;
    /// <summary>Zur implementation springen.</summary>
    class procedure ToolbarGotoImplementation; static;
    /// <summary>Zur uses-Klausel springen.</summary>
    class procedure ToolbarGotoUses; static;
    /// <summary>Zur initialization springen.</summary>
    class procedure ToolbarGotoInitialization; static;
    /// <summary>Zurück zum Ausgangspunkt des letzten Abschnittssprungs.</summary>
    class procedure ToolbarReturnFromSection; static;
    /// <summary>Methode suchen.</summary>
    class procedure ToolbarFindMethod; static;
    /// <summary>Leiste anpassen.</summary>
    class procedure ToolbarCustomize; static;
  end;

implementation

{ TAtlasEditorFeatureActions }

class procedure TAtlasEditorFeatureActions.Run(const AAction: TProc);
begin
  if Assigned(AAction) then
  begin
    AAction();
  end;
end;

class procedure TAtlasEditorFeatureActions.ClearEditing;
begin
  FUnwrap := Default(TAtlasUnwrapActions);
  FTyping := Default(TAtlasTypingActions);
  FTextUndo := Default(TAtlasTextUndoActions);
  FTemplates := Default(TAtlasTemplateActions);
  FMultiCursor := Default(TAtlasMultiCursorActions);
  FLinkedEditing := Default(TAtlasLinkedEditingActions);
  FLineMove := Default(TAtlasLineMoveActions);
  FExpressionType := Default(TAtlasExpressionTypeActions);
  FFolds := Default(TAtlasRegionFoldActions);
  FBlockFolds := Default(TAtlasBlockFoldActions);
end;

class function TAtlasEditorFeatureActions.MethodPlacementEnabled: Boolean;
begin
  Result := (FMethodPlacement <> nil) and FMethodPlacement.Enabled;
end;

class procedure TAtlasEditorFeatureActions.ArrangeMethods;
begin
  if FMethodPlacement <> nil then
  begin
    FMethodPlacement.Run;
  end;
end;

class procedure TAtlasEditorFeatureActions.MethodPlacementViewActivated;
begin
  if FMethodPlacement <> nil then
  begin
    FMethodPlacement.Dismiss;
  end;
end;

class procedure TAtlasEditorFeatureActions.MethodPlacementModified;
begin
  if FMethodPlacement <> nil then
  begin
    FMethodPlacement.EditorModified;
  end;
end;

class procedure TAtlasEditorFeatureActions.FoldsViewActivated;
begin
  Run(FFolds.ViewActivated);
end;

class procedure TAtlasEditorFeatureActions.RunView(const AEvent: TProc<IInterface>; const AView: IInterface);
begin
  if Assigned(AEvent) then
  begin
    AEvent(AView);
  end;
end;

class function TAtlasEditorFeatureActions.Attempt(const AAction: TFunc<Boolean>): Boolean;
begin
  Result := Assigned(AAction) and AAction();
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoInterface;
begin
  Run(FToolbar.GotoInterface);
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoImplementation;
begin
  Run(FToolbar.GotoImplementation);
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoUses;
begin
  Run(FToolbar.GotoUses);
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoInitialization;
begin
  Run(FToolbar.GotoInitialization);
end;

class procedure TAtlasEditorFeatureActions.ToolbarReturnFromSection;
begin
  Run(FToolbar.ReturnFromSection);
end;

class procedure TAtlasEditorFeatureActions.ToolbarFindMethod;
begin
  Run(FToolbar.FindMethod);
end;

class procedure TAtlasEditorFeatureActions.ToolbarCustomize;
begin
  Run(FToolbar.Customize);
end;

end.
