/// <summary>Tasten der Editorbefehle zum Bearbeiten und Springen im Quelltext.</summary>
/// <remarks>
/// Tasten der Editorbefehle zum Bearbeiten und Springen im Quelltext, Teil
/// von TAtlasIdeEditorKeys.Rebind (Atlas.IDE.Base.Commands.Hosting.Bindings, Beschreibung dort):
/// Code-Aktionen, Auswahl, Implementierung, Typdefinition, Deklaration ⇄
/// Implementierung (#775), Ausblenden (#628), Befunde (#509, #909, #1744), Testunit
/// (#189), Abschnittssprünge (#1101), Formatieren (#43), Blockkommentar (#703),
/// neue Zeile (#700), Umschließung entfernen (#657), F3/Umschalt+F3 (#698),
/// Typ des Ausdrucks (#689), Sicher löschen (#716), Zeilen verschieben (#634),
/// Anweisung vervollständigen (#697), Mehrfachmarken (#589) und
/// Atlas-Änderungen (#721), Strg+Z nach der Einrückung beim Tippen (#3325). Die Reihenfolge der Gruppen bestimmt
/// Rebind.</remarks>
unit Atlas.IDE.Editor.Shell.Commands.KeysEditing;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.EditorKeys;

type
  /// <summary>Tasten der Editorbefehle zum Bearbeiten, je Gruppe.</summary>
  TAtlasEditingKeys = record
  public
    /// <summary>Code-Aktionen, Auswahl, Implementierung, Typdefinition, Testunit und Abschnittssprünge.</summary>
    class procedure AddBasics(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
    /// <summary>Deklaration ⇄ Implementierung, Ausblenden am Element und die Befunde.</summary>
    class procedure AddChecks(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
    /// <summary>Formatieren, Blockkommentar, neue Zeile ober- oder unterhalb, Umschließung entfernen.</summary>
    class procedure AddTextEdits(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
    /// <summary>F3/Umschalt+F3 (Austrittspunkte, Markierung suchen), Typ des Ausdrucks, Sicher löschen. Nach den
    /// Tasten der Module: Belegt die Suche (#878) F3, gilt deren Versuch.</summary>
    class procedure AddSearch(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
    /// <summary>Zeilen verschieben und duplizieren, Anweisung vervollständigen.</summary>
    class procedure AddLineEdits(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
    /// <summary>Mehrfachmarken und Atlas-Änderungen zurücknehmen bzw. wiederherstellen.</summary>
    class procedure AddCursorAndUndo(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings); static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Shell.Texts,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.Plugin.Editor.LineMove,
  Atlas.IDE.Editor.LineMove.Contract,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.Typing.Contract.NewLine;

function Text(AId: TAtlasTextId): string;
begin
  Result := TAtlasStrings.Text(AId);
end;

// Die Tasten lesen die Befehle der Features erst beim Drücken aus TAtlasEditorFeatureActions: Rebind kann vor dem
// Start der Features laufen, und ein gestopptes Feature lässt seine Taste leer.

/// <summary>Zeilen verschieben bzw. duplizieren (#634).</summary>
function LineMove(AKind: TAtlasLineMoveKind): TProc;
begin
  Result :=
    procedure
    var
      mActions: TAtlasLineMoveActions;
    begin
      mActions := TAtlasEditorFeatureActions.LineMove;
      case AKind of
        TAtlasLineMoveKind.MoveUp:
          TAtlasEditorFeatureActions.Run(mActions.MoveUp);
        TAtlasLineMoveKind.MoveDown:
          TAtlasEditorFeatureActions.Run(mActions.MoveDown);
        TAtlasLineMoveKind.DuplicateUp:
          TAtlasEditorFeatureActions.Run(mActions.DuplicateUp);
        TAtlasLineMoveKind.DuplicateDown:
          TAtlasEditorFeatureActions.Run(mActions.DuplicateDown);
      end;
    end;
end;

/// <summary>Neue Zeile ober- oder unterhalb (#700).</summary>
function NewLine(ADirection: TAtlasNewLineDirection): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasEditorFeatureActions.Typing.RunNewLine(ADirection);
    end;
end;

/// <summary>Einfügemarke über bzw. unter der Zeile (#589); False gibt die Taste an die IDE.</summary>
function Vertical(AUp: Boolean): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := TAtlasEditorFeatureActions.MultiCursor.RunVertical(AUp);
    end;
end;

/// <summary>Rahmen der Einfügemarken um AMove ändern (#2290); False gibt die Taste an die IDE.</summary>
function Box(AMove: TAtlasCaretMove): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := TAtlasEditorFeatureActions.MultiCursor.RunBox(AMove);
    end;
end;

/// <summary>Nächste Fundstelle als weitere Einfügemarke (#589); False gibt die Taste an die IDE.</summary>
function MultiCursorNext: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.MultiCursor.TryNext);
end;

/// <summary>Strg+Z direkt nach der Einrückung beim Tippen nimmt nur sie zurück (#3325); False gibt die Taste weiter.
/// </summary>
function IndentUndo: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.Typing.TryUndoIndent);
end;

/// <summary>Strg+Z nur für Textänderungen (#3412), vorher die Einrückung (#3325); False gibt die Taste an die IDE.
/// </summary>
function TextUndo: Boolean;
begin
  Result := IndentUndo or TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.TextUndo.TryUndo);
end;

/// <summary>Umschalt+Strg+Z entsprechend (#3412).</summary>
function TextRedo: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.TextUndo.TryRedo);
end;

/// <summary>Einfügemarken an den Zeilenenden der Markierung (#589); False gibt die Taste an die IDE.</summary>
function MultiCursorLineEnds: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.MultiCursor.TryLineEnds);
end;

/// <summary>Leiste „Fortlaufende Werte“ an allen Marken (#2559); False gibt die Taste an die IDE.</summary>
function MultiCursorSequence: Boolean;
begin
  Result := TAtlasEditorFeatureActions.MultiCursor.RunSequence;
end;

/// <summary>Blockkommentar umschalten (#703).</summary>
procedure RunBlockComment;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.ToggleBlockComment);
end;

/// <summary>Anweisung vervollständigen (#697).</summary>
procedure RunCompleteStatement;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.CompleteStatement);
end;

/// <summary>Einfügen als Delphi-Typen (#2558).</summary>
procedure RunPasteAs;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.PasteAs);
end;

/// <summary>Umschließung entfernen (#657).</summary>
procedure RunUnwrap;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Unwrap.Command);
end;

/// <summary>Typ des markierten Ausdrucks (#689).</summary>
procedure RunExpressionType;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.ExpressionType.Command);
end;

/// <summary>Austrittspunkte (#698), sonst Markierung suchen; False gibt die Taste an „Erneut suchen“ der IDE.
/// </summary>
function FindNext(ABackward: Boolean): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := TAtlasEditorWorkbench.Navigation.TryExitPointJump(ABackward) or
        TAtlasEditorFeatureActions.Selection.RunTryFind(ABackward);
    end;
end;

/// <summary>Auswahl um einen Schritt erweitern (#399).</summary>
procedure ExpandSelection;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Expand);
end;

/// <summary>Auswahl um einen Schritt verkleinern.</summary>
procedure ShrinkSelection;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Shrink);
end;

/// <summary>Gehe zu Typdefinition (#399).</summary>
procedure GoToTypeDefinition;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Navigation.TypeDefinition);
end;

/// <summary>Deklaration ⇄ Implementierung (#775); False gibt die Taste an die IDE.</summary>
function TryToggleMethod: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.Navigation.TryToggleMethod);
end;

/// <summary>Nächster bzw. vorheriger Befund (#509).</summary>
function StepProblem(AForward: Boolean): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasEditorFeatureActions.Navigation.RunStepProblem(AForward);
    end;
end;

/// <summary>Ausblenden am Element (#628); ohne Element behält die IDE die Taste.</summary>
function HideAtCaret: Boolean;
begin
  Result := False;
  try
    Result := TAtlasEditorFeatureActions.Hide.RunForCaret;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hide, E);
  end;
end;

/// <summary>Zwischen Unit und Testunit wechseln (#189).</summary>
procedure SwitchTestUnit;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.TestUnits.Switch);
end;

/// <summary>Obere Datei formatieren (#43).</summary>
procedure FormatCode;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Formatting.FormatCode);
end;

/// <summary>Code-Aktionen an der Auswahl (#399).</summary>
procedure ShowCodeActions;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.CodeActions.Show);
end;

/// <summary>„Sicher löschen“ am Cursor (#716).</summary>
procedure RunSafeDelete;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Refactoring.SafeDelete);
end;

/// <summary>Implementierungen im Ergebnisfenster (#400).</summary>
procedure FindImplementations;
begin
  TAtlasEditorWorkbench.Results.FindImplementations;
end;

/// <summary>Fenster „Atlas-Prüfung“ (#909).</summary>
procedure ShowProblemsWindow;
begin
  TAtlasEditorWorkbench.ProblemsWindow.ShowWindow;
end;

/// <summary>Datei jetzt prüfen (#1744).</summary>
procedure CheckFileNow;
begin
  TAtlasEditorWorkbench.ProblemsWindow.CheckFileNow;
end;

/// <summary>Letzte Änderung von Atlas rückgängig (#721).</summary>
procedure UndoLastChange;
begin
  TAtlasEditorWorkbench.Undo.UndoLast;
end;

/// <summary>Zuletzt rückgängig gemachte Änderung wiederholen (#721).</summary>
procedure RedoLastChange;
begin
  TAtlasEditorWorkbench.Undo.RedoLast;
end;

{ TAtlasEditingKeys }

class procedure TAtlasEditingKeys.AddBasics(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings);
begin
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.ActionsKey, Text(TAtlasTextId.EditorActions),
    ShowCodeActions);
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.ExpandKey, Text(TAtlasTextId.EditorExpand),
    ExpandSelection);
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.ShrinkKey, Text(TAtlasTextId.EditorShrink),
    ShrinkSelection);
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.ImplementationKey, Text(TAtlasTextId.MenuImplementations),
    FindImplementations);
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.TypeDefinitionKey, Text(TAtlasTextId.EditorTypeDefinition),
    GoToTypeDefinition);
end;

class procedure TAtlasEditingKeys.AddChecks(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings);
begin
  // Deklaration ⇄ Implementierung (#775): aus = Taste bleibt bei der Klassennavigation der IDE.
  if ASettings.MethodToggle then
  begin
    AKeys.AddAttemptKey(TAtlasFeature.EditorCommands, ASettings.MethodToggleUpKey,
      Text(TAtlasTextId.EditorMethodToggle), TryToggleMethod);
    AKeys.AddAttemptKey(TAtlasFeature.EditorCommands, ASettings.MethodToggleDownKey,
      Text(TAtlasTextId.EditorMethodToggle), TryToggleMethod);
  end;
  // Ausblenden am Element (#628): mit Rückfall, ohne Element behält die IDE die Taste (Strg+. = IDE Insight).
  if ASettings.HideElementKey <> 0 then
  begin
    AKeys.AddAttemptKey(TAtlasFeature.Hide, ASettings.HideElementKey, Text(TAtlasTextId.HideElementCommand),
      HideAtCaret, False);
  end;
  // Nächster/vorheriger Befund (#509): nur mit Problemen im Editor.
  if ASettings.Problems then
  begin
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.NextProblemKey, Text(TAtlasTextId.ProblemNextCommand),
      StepProblem(True));
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.PreviousProblemKey,
      Text(TAtlasTextId.ProblemPreviousCommand), StepProblem(False));
  end;
  // Fenster „Atlas-Prüfung“ (#909): aus = das Kürzel gehört der IDE.
  if ASettings.Problems and ASettings.ProblemsWindow then
  begin
    AKeys.AddKey(TAtlasFeature.Problems, ASettings.ProblemsWindowKey, Text(TAtlasTextId.ProblemsWindowCommand),
      ShowProblemsWindow);
  end;
  // Datei jetzt prüfen (#1744): in jedem Modus von problems.update, im Live-Modus ohne die Wartezeit.
  if ASettings.Problems then
  begin
    AKeys.AddKey(TAtlasFeature.Problems, ASettings.CheckFileKey, Text(TAtlasTextId.ProblemsCheckFileCommand),
      CheckFileNow);
  end;
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.TestUnitKey, Text(TAtlasTextId.EditorTestUnit),
    SwitchTestUnit);
  // Abschnittssprünge der Editorleiste (#1101); Vorgabe ohne Taste, auch ohne die Leiste.
  AKeys.AddKey(TAtlasFeature.EditorToolbar, ASettings.GotoInterfaceKey, Text(TAtlasTextId.GotoInterfaceCommand),
    TAtlasEditorFeatureActions.ToolbarGotoInterface);
  AKeys.AddKey(TAtlasFeature.EditorToolbar, ASettings.GotoImplementationKey,
    Text(TAtlasTextId.GotoImplementationCommand), TAtlasEditorFeatureActions.ToolbarGotoImplementation);
end;

class procedure TAtlasEditingKeys.AddTextEdits(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings);
begin
  // Formatieren (#43): aus = keine Taste.
  if ASettings.FormatCode then
  begin
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.FormatCodeKey, Text(TAtlasTextId.FormatCodeCommand),
      FormatCode);
  end;
  // Blockkommentar umschalten (#703): aus = Kürzel frei.
  if ASettings.ToggleBlockComment then
  begin
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.ToggleBlockCommentKey,
      Text(TAtlasTextId.ToggleBlockCommentCommand), RunBlockComment);
  end;
  // Neue Zeile ober- oder unterhalb (#700): aus = die Tasten gehören der IDE.
  if ASettings.NewLineAround then
  begin
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.NewLineBelowKey, Text(TAtlasTextId.NewLineBelowCommand),
      NewLine(TAtlasNewLineDirection.Below));
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.NewLineAboveKey, Text(TAtlasTextId.NewLineAboveCommand),
      NewLine(TAtlasNewLineDirection.Above));
  end;
  // Umschließung entfernen (#657): aus = das Kürzel gehört der IDE.
  if ASettings.Unwrap then
  begin
    AKeys.AddKey(TAtlasFeature.Unwrap, ASettings.UnwrapKey, Text(TAtlasTextId.UnwrapCommand), RunUnwrap);
  end;
end;

class procedure TAtlasEditingKeys.AddSearch(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings);
begin
  // Austrittspunkte (#698): F3 bzw. Umschalt+F3 springt reihum, solange die Hervorhebung steht und der Cursor auf
  // einer ihrer Stellen liegt (dann gibt es keine Markierung). Markierung suchen: mit einzeiliger Markierung; sonst
  // „Erneut suchen“ der IDE.
  AKeys.AddAttemptKey(TAtlasFeature.EditorCommands, ShortCut(VK_F3, []), 'F3', FindNext(False), False);
  AKeys.AddAttemptKey(TAtlasFeature.EditorCommands, ShortCut(VK_F3, [ssShift]), 'Umschalt+F3', FindNext(True),
    False);
  // Typ des markierten Ausdrucks (#689): Strg+Umschalt+T ist in der IDE „To-Do-Eintrag hinzufügen“; mit Vorrang
  // übernommen. Aus = das Kürzel gehört der IDE.
  if ASettings.ExpressionType then
  begin
    AKeys.AddPriorityKey(TAtlasFeature.ExpressionType, ASettings.ExpressionTypeKey,
      Text(TAtlasTextId.ExpressionTypeCommand), RunExpressionType, True);
  end;
  // Sicher löschen (#716): aus = das Kürzel gehört der IDE.
  if ASettings.SafeDelete then
  begin
    AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.SafeDeleteKey, Text(TAtlasTextId.SafeDeleteCommand),
      RunSafeDelete);
  end;
end;

class procedure TAtlasEditingKeys.AddLineEdits(const AKeys: IAtlasEditorKeySink; const ASettings: TAtlasPluginSettings);
begin
  // Zeilen verschieben und duplizieren (#634): Die Tasten gehören in der IDE dem Code-Browsing und der
  // Spaltenmarkierung; bewusst übernommen, darum mit Vorrang. Aus = die IDE behält sie.
  if ASettings.MoveLines then
  begin
    AKeys.AddPriorityKey(TAtlasFeature.EditorCommands, ASettings.MoveLinesUpKey,
      Text(TAtlasTextId.MoveLinesUpCommand), LineMove(TAtlasLineMoveKind.MoveUp), True);
    AKeys.AddPriorityKey(TAtlasFeature.EditorCommands, ASettings.MoveLinesDownKey,
      Text(TAtlasTextId.MoveLinesDownCommand), LineMove(TAtlasLineMoveKind.MoveDown), True);
    AKeys.AddPriorityKey(TAtlasFeature.EditorCommands, ASettings.DuplicateLinesUpKey,
      Text(TAtlasTextId.DuplicateLinesUpCommand), LineMove(TAtlasLineMoveKind.DuplicateUp), True);
    AKeys.AddPriorityKey(TAtlasFeature.EditorCommands, ASettings.DuplicateLinesDownKey,
      Text(TAtlasTextId.DuplicateLinesDownCommand), LineMove(TAtlasLineMoveKind.DuplicateDown), True);
  end;
  // Anweisung vervollständigen (#697): Strg+Umschalt+Enter sucht in der IDE Referenzen; mit Vorrang übernommen.
  if ASettings.CompleteStatement then
  begin
    AKeys.AddPriorityKey(TAtlasFeature.EditorCommands, ASettings.CompleteStatementKey,
      Text(TAtlasTextId.CompleteStatementCommand), RunCompleteStatement, True);
  end;
  // Einfügen als Delphi-Typen (#2558): Befehl auf Abruf, 0 = keine Taste.
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.PasteAsKey, Text(TAtlasTextId.PasteAsCommand), RunPasteAs);
end;

class procedure TAtlasEditingKeys.AddCursorAndUndo(const AKeys: IAtlasEditorKeySink;
  const ASettings: TAtlasPluginSettings);
begin
  // Mehrere Einfügemarken (#589, experimentell): mit Rückfall, ohne Treffer behält die IDE die Taste (Strg+D =
  // Quelltext formatieren). Bewusst eingeschaltet, darum ohne Konfliktprüfung.
  if ASettings.MultiCursor then
  begin
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorNextKey,
      Text(TAtlasTextId.MultiCursorNextCommand), MultiCursorNext, False);
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorLineEndsKey,
      Text(TAtlasTextId.MultiCursorLineEndsCommand), MultiCursorLineEnds, False);
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorAboveKey,
      Text(TAtlasTextId.MultiCursorAboveCommand), Vertical(True), False);
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorBelowKey,
      Text(TAtlasTextId.MultiCursorBelowCommand), Vertical(False), False);
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorSequenceKey,
      Text(TAtlasTextId.MultiCursorSequenceCommand), MultiCursorSequence, False);
  end;
  // Rahmen mit der Tastatur (#2290): mit Rückfall, abgeschaltet behält die IDE die Taste.
  if ASettings.MultiCursor and ASettings.MultiCursorBox then
  begin
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorBoxUpKey,
      Text(TAtlasTextId.MultiCursorBoxUpCommand), Box(TAtlasCaretMove.Up), False);
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorBoxDownKey,
      Text(TAtlasTextId.MultiCursorBoxDownCommand), Box(TAtlasCaretMove.Down), False);
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorBoxLeftKey,
      Text(TAtlasTextId.MultiCursorBoxLeftCommand), Box(TAtlasCaretMove.Left), False);
    AKeys.AddAttemptKey(TAtlasFeature.MultiCursor, ASettings.MultiCursorBoxRightKey,
      Text(TAtlasTextId.MultiCursorBoxRightCommand), Box(TAtlasCaretMove.Right), False);
  end;
  // Strg+Z nur für Textänderungen (#3412): nur eingeschaltet belegt, mit Rückfall an die IDE und ohne
  // Konfliktprüfung, weil Strg+Z und Umschalt+Strg+Z der IDE gehören und genau die gemeint sind.
  if ASettings.UndoSingleStep then
  begin
    AKeys.AddAttemptKey(TAtlasFeature.TextUndo, TAtlasKeyConflicts.cTextUndoKey,
      Text(TAtlasTextId.TextUndoCommand), TextUndo, False);
    AKeys.AddAttemptKey(TAtlasFeature.TextUndo, TAtlasKeyConflicts.cTextRedoKey,
      Text(TAtlasTextId.TextRedoCommand), TextRedo, False);
  end
  else
  begin
    // Einrückung beim Tippen (#3325): Strg+Z gehört Atlas nur direkt nach einer Einrückung, sonst der IDE.
    AKeys.AddAttemptKey(TAtlasFeature.SmartIndent, TAtlasKeyConflicts.cTextUndoKey,
      TAtlasEditorStrings.Text(TAtlasEditorTextId.IndentUndoCommand), IndentUndo, False);
  end;
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.UndoKey, Text(TAtlasTextId.UndoMenu),
    UndoLastChange);
  AKeys.AddKey(TAtlasFeature.EditorCommands, ASettings.RedoKey, Text(TAtlasTextId.RedoMenu),
    RedoLastChange);
end;

end.
