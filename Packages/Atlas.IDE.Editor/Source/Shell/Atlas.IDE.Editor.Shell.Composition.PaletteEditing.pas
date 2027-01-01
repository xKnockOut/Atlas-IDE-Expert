/// <summary>Befehle der Palette (#502) zum Bearbeiten im Editor.</summary>
/// <remarks>
/// Sprung zum Gegenstück (#635), Änderungen (#507), Zeilen verschieben (#634), Anweisung vervollständigen (#697),
/// Formatieren (#43), Blockkommentar (#703), neue Zeile (#700), Umschließung entfernen (#657), Ausdruckstyp (#689),
/// Methodenreihenfolge (#660), sicher löschen (#716) und mehrere Einfügemarken (#589), Regionen zu-/aufklappen (#1814)
/// und „Atlas-Vorlage einfügen …“ (#2656). Jeder nur sichtbar, solange seine Einstellung an ist.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.PaletteEditing;

interface

uses
  Atlas.IDE.Editor.Shell.Composition.CommandList;

/// <summary>Bearbeitungsbefehle in Startreihenfolge an AList.</summary>
procedure AddEditingCommands(var AList: TAtlasEditorCommandList);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Folds.Hosting.Texts,
  Atlas.IDE.Editor.Shell.Texts.Typing,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Editor.Typing.Contract.NewLine,
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.IDE.Editor.LineMove.Hosting.Editor,
  Atlas.IDE.Editor.Typing.Hosting.StatementCompletion,
  Atlas.IDE.Editor.Typing.Hosting.BlockComment,
  Atlas.IDE.Editor.Typing.Hosting.NewLine,
  Atlas.IDE.Editor.Unwrap.Hosting.Command,
  Atlas.IDE.Editor.ExpressionType.Hosting.Command,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor,
  Atlas.IDE.Editor.MultiCursor.Hosting.Box,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Texts,
  Atlas.IDE.Editor.Templates.Composition,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions;

function JumpToMatchVisible: Boolean;
begin
  Result := TAtlasEditorSettings.Current.JumpToMatch;
end;

procedure JumpToMatch;
begin
  TAtlasEditorFeatureActions.Navigation.RunJumpToMatch(False);
end;

procedure SelectToMatch;
begin
  TAtlasEditorFeatureActions.Navigation.RunJumpToMatch(True);
end;

function ChangesVisible: Boolean;
begin
  Result := TAtlasEditorWorkbench.LineChangesEnabled;
end;

procedure NextChange;
begin
  TAtlasEditorWorkbench.GoToChange(True);
end;

procedure PreviousChange;
begin
  TAtlasEditorWorkbench.GoToChange(False);
end;

function MoveLinesVisible: Boolean;
begin
  Result := TAtlasIdeLineMove.Enabled;
end;

procedure MoveLinesUp;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.LineMove.MoveUp);
end;

procedure MoveLinesDown;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.LineMove.MoveDown);
end;

procedure DuplicateLinesUp;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.LineMove.DuplicateUp);
end;

procedure DuplicateLinesDown;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.LineMove.DuplicateDown);
end;

function CompleteStatementVisible: Boolean;
begin
  // Ohne Anmeldung des Features fehlt der Befehl.
  Result := Assigned(TAtlasEditorFeatureActions.Typing.CompleteStatement) and TAtlasIdeStatementCompletion.Enabled;
end;

procedure CompleteStatement;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.CompleteStatement);
end;

function PasteAsVisible: Boolean;
begin
  Result := Assigned(TAtlasEditorFeatureActions.Typing.PasteAs);
end;

procedure PasteAs;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.PasteAs);
end;

function FormatCodeVisible: Boolean;
begin
  Result := TAtlasEditorSettings.Current.FormatCode;
end;

procedure FormatCode;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Formatting.FormatCode);
end;

function ToggleBlockCommentVisible: Boolean;
begin
  Result := TAtlasIdeBlockComment.Enabled;
end;

procedure ToggleBlockComment;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.ToggleBlockComment);
end;

function NewLineAroundVisible: Boolean;
begin
  Result := TAtlasIdeNewLine.Enabled;
end;

procedure NewLineBelow;
begin
  TAtlasEditorFeatureActions.Typing.RunNewLine(TAtlasNewLineDirection.Below);
end;

procedure NewLineAbove;
begin
  TAtlasEditorFeatureActions.Typing.RunNewLine(TAtlasNewLineDirection.Above);
end;

function InsertTemplateVisible: Boolean;
begin
  Result := TAtlasTemplatesComposition.Visible;
end;

procedure InsertTemplate;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Templates.Insert);
end;

function UnwrapVisible: Boolean;
begin
  Result := TAtlasIdeUnwrap.Enabled;
end;

procedure Unwrap;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Unwrap.Command);
end;

function ExpressionTypeVisible: Boolean;
begin
  Result := TAtlasIdeExpressionType.Enabled;
end;

procedure ShowExpressionType;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.ExpressionType.Command);
end;

function MethodOrderVisible: Boolean;
begin
  Result := TAtlasEditorFeatureActions.MethodPlacementEnabled;
end;

procedure ArrangeMethods;
begin
  TAtlasEditorFeatureActions.ArrangeMethods;
end;

function SafeDeleteVisible: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := mSettings.Enabled and mSettings.SafeDelete;
end;

procedure SafeDelete;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Refactoring.SafeDelete);
end;

function MultiCursorVisible: Boolean;
begin
  Result := TAtlasIdeMultiCursor.Enabled;
end;

function MultiCursorBoxVisible: Boolean;
begin
  Result := TAtlasIdeCaretBox.Enabled;
end;

procedure MultiCursorNext;
begin
  TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.MultiCursor.TryNext);
end;

procedure MultiCursorLineEnds;
begin
  TAtlasEditorFeatureActions.Attempt(TAtlasEditorFeatureActions.MultiCursor.TryLineEnds);
end;

procedure MultiCursorAbove;
begin
  TAtlasEditorFeatureActions.MultiCursor.RunVertical(True);
end;

procedure MultiCursorSequence;
begin
  TAtlasEditorFeatureActions.MultiCursor.RunSequence;
end;

procedure MultiCursorBelow;
begin
  TAtlasEditorFeatureActions.MultiCursor.RunVertical(False);
end;

/// <summary>Befehl der Palette für den Rahmen der Einfügemarken (#2290).</summary>
function BoxCommand(AMove: TAtlasCaretMove): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasEditorFeatureActions.MultiCursor.RunBox(AMove);
    end;
end;

/// <summary>Sprung zum Gegenstück (#635), Änderungen (#507) und Zeilen verschieben und duplizieren (#634).</summary>
procedure AddLineCommands(var AList: TAtlasEditorCommandList);
begin
  AList.Add('Atlas.JumpToMatch', TAtlasTextId.JumpToMatchCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, JumpToMatch), JumpToMatchVisible);
  AList.Add('Atlas.JumpToMatchSelect', TAtlasTextId.JumpToMatchSelectCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, SelectToMatch), JumpToMatchVisible);
  AList.Add('Atlas.NextChange', TAtlasTextId.NextChangeCommand,
    TAtlasGuard.Wrap(TAtlasFeature.LineChanges, NextChange), ChangesVisible);
  AList.Add('Atlas.PreviousChange', TAtlasTextId.PreviousChangeCommand,
    TAtlasGuard.Wrap(TAtlasFeature.LineChanges, PreviousChange), ChangesVisible);
  AList.Add('Atlas.MoveLinesUp', TAtlasTextId.MoveLinesUpCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, MoveLinesUp), MoveLinesVisible);
  AList.Add('Atlas.MoveLinesDown', TAtlasTextId.MoveLinesDownCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, MoveLinesDown), MoveLinesVisible);
  AList.Add('Atlas.DuplicateLinesUp', TAtlasTextId.DuplicateLinesUpCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, DuplicateLinesUp), MoveLinesVisible);
  AList.Add('Atlas.DuplicateLinesDown', TAtlasTextId.DuplicateLinesDownCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, DuplicateLinesDown), MoveLinesVisible);
end;

/// <summary>Anweisung vervollständigen (#697), Formatieren (#43), Einfügen als Delphi-Typen (#2558), Blockkommentar
/// (#703), neue Zeile (#700), Umschließung entfernen (#657), Ausdruckstyp (#689), Methodenreihenfolge (#660) und
/// sicher löschen (#716).
/// </summary>
procedure AddCodeCommands(var AList: TAtlasEditorCommandList);
begin
  AList.Add('Atlas.CompleteStatement', TAtlasTextId.CompleteStatementCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, CompleteStatement), CompleteStatementVisible);
  AList.Add('Atlas.FormatCode', TAtlasTextId.FormatCodeCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, FormatCode), FormatCodeVisible);
  AList.Add('Atlas.PasteAs', TAtlasTextId.PasteAsCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, PasteAs), PasteAsVisible);
  AList.Add('Atlas.ToggleBlockComment', TAtlasTextId.ToggleBlockCommentCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, ToggleBlockComment), ToggleBlockCommentVisible);
  AList.Add('Atlas.NewLineBelow', TAtlasTextId.NewLineBelowCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, NewLineBelow), NewLineAroundVisible);
  AList.Add('Atlas.NewLineAbove', TAtlasTextId.NewLineAboveCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, NewLineAbove), NewLineAroundVisible);
  AList.Add('Atlas.Unwrap', TAtlasTextId.UnwrapCommand, TAtlasGuard.Wrap(TAtlasFeature.Unwrap, Unwrap),
    UnwrapVisible);
  AList.Add('Atlas.ExpressionType', TAtlasTextId.ExpressionTypeCommand,
    TAtlasGuard.Wrap(TAtlasFeature.ExpressionType, ShowExpressionType), ExpressionTypeVisible);
  AList.Add('Atlas.MethodOrder', TAtlasTextId.MethodOrderCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MethodPlacement, ArrangeMethods), MethodOrderVisible);
  AList.Add('Atlas.SafeDelete', TAtlasTextId.SafeDeleteCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorCommands, SafeDelete), SafeDeleteVisible);
  AList.AddText('Atlas.InsertTemplate', TAtlasEditorStrings.Text(TAtlasEditorTextId.TemplateInsertCommand),
    TAtlasGuard.Wrap(TAtlasFeature.CodeTemplates, InsertTemplate), InsertTemplateVisible);
end;

/// <summary>Mehrere Einfügemarken (#589).</summary>
procedure AddMultiCursorCommands(var AList: TAtlasEditorCommandList);
begin
  AList.Add('Atlas.MultiCursorNext', TAtlasTextId.MultiCursorNextCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, MultiCursorNext), MultiCursorVisible);
  AList.Add('Atlas.MultiCursorLineEnds', TAtlasTextId.MultiCursorLineEndsCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, MultiCursorLineEnds), MultiCursorVisible);
  AList.Add('Atlas.MultiCursorAbove', TAtlasTextId.MultiCursorAboveCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, MultiCursorAbove), MultiCursorVisible);
  AList.Add('Atlas.MultiCursorBelow', TAtlasTextId.MultiCursorBelowCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, MultiCursorBelow), MultiCursorVisible);
  AList.Add('Atlas.MultiCursorBoxUp', TAtlasTextId.MultiCursorBoxUpCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, BoxCommand(TAtlasCaretMove.Up)), MultiCursorBoxVisible);
  AList.Add('Atlas.MultiCursorBoxDown', TAtlasTextId.MultiCursorBoxDownCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, BoxCommand(TAtlasCaretMove.Down)), MultiCursorBoxVisible);
  AList.Add('Atlas.MultiCursorBoxLeft', TAtlasTextId.MultiCursorBoxLeftCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, BoxCommand(TAtlasCaretMove.Left)), MultiCursorBoxVisible);
  AList.Add('Atlas.MultiCursorBoxRight', TAtlasTextId.MultiCursorBoxRightCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, BoxCommand(TAtlasCaretMove.Right)), MultiCursorBoxVisible);
  AList.Add('Atlas.MultiCursorSequence', TAtlasTextId.MultiCursorSequenceCommand,
    TAtlasGuard.Wrap(TAtlasFeature.MultiCursor, MultiCursorSequence), MultiCursorVisible);
end;

function RegionFoldsVisible: Boolean;
begin
  Result := TAtlasEditorFeatureActions.Folds.IsEnabled;
end;

procedure CollapseRegions;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Folds.CollapseAll);
end;

procedure ExpandRegions;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Folds.ExpandAll);
end;

/// <summary>Alle Regionen zu- bzw. aufklappen (#1814).</summary>
procedure AddRegionCommands(var AList: TAtlasEditorCommandList);
begin
  AList.AddText('Atlas.CollapseRegions',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.CollapseCommand),
    TAtlasGuard.Wrap(TAtlasFeature.RegionFolds, CollapseRegions), RegionFoldsVisible);
  AList.AddText('Atlas.ExpandRegions',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.ExpandCommand),
    TAtlasGuard.Wrap(TAtlasFeature.RegionFolds, ExpandRegions), RegionFoldsVisible);
end;

function BlockFoldsVisible: Boolean;
begin
  Result := TAtlasEditorFeatureActions.BlockFolds.IsEnabled;
end;

procedure FoldBlock;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.FoldAtCursor);
end;

procedure FoldLargeBlocks;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.FoldLarge);
end;

procedure UnfoldBlocks;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.BlockFolds.UnfoldAll);
end;

/// <summary>Große Anweisungsblöcke ein- und aufklappen (#2795).</summary>
procedure AddBlockFoldCommands(var AList: TAtlasEditorCommandList);
begin
  AList.AddText('Atlas.FoldBlock',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.FoldBlockCommand),
    TAtlasGuard.Wrap(TAtlasFeature.RegionFolds, FoldBlock), BlockFoldsVisible);
  AList.AddText('Atlas.FoldLargeBlocks',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.FoldLargeBlocksCommand),
    TAtlasGuard.Wrap(TAtlasFeature.RegionFolds, FoldLargeBlocks), BlockFoldsVisible);
  AList.AddText('Atlas.UnfoldBlocks',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.UnfoldBlocksCommand),
    TAtlasGuard.Wrap(TAtlasFeature.RegionFolds, UnfoldBlocks), BlockFoldsVisible);
end;

function LearnedSuggestionsVisible: Boolean;
begin
  Result := TAtlasIdeLearnedSuggestions.Enabled;
end;

procedure ShowLearnedSuggestions;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Typing.ShowLearned);
end;

procedure AddEditingCommands(var AList: TAtlasEditorCommandList);
begin
  // Gelernte Vorschläge (#1890): Liste mit Schaltern und „Vergessen“.
  AList.AddText('Atlas.LearnedSuggestions', TAtlasTypingTexts.Text(TAtlasTypingText.LearnedCommand),
    TAtlasGuard.Wrap(TAtlasFeature.LearnedSuggestions, ShowLearnedSuggestions), LearnedSuggestionsVisible);
  AddLineCommands(AList);
  AddCodeCommands(AList);
  AddMultiCursorCommands(AList);
  AddRegionCommands(AList);
  AddBlockFoldCommands(AList);
end;

end.
