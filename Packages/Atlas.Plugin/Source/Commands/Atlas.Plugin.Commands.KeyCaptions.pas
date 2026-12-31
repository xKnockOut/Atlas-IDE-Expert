/// <summary>Namen der Atlas-Funktionen mit Taste, wie Menü und Einstellungen sie zeigen.</summary>
/// <remarks>
/// Name einer Atlas-Funktion mit Taste (TAtlasKeyFunction) wie in Menü und Einstellungen, ohne „:“ und „…“ am Ende
/// (#520). Framework, damit das Fenster „Tastenkürzel“, die Tastenkürzel-Tipps und die Optionsseite „Tasten“
/// dieselben Namen zeigen, ohne einander einzubinden.
/// </remarks>
unit Atlas.Plugin.Commands.KeyCaptions;

interface

uses
  Atlas.Plugin.Commands.Contract;

type
  TAtlasKeyCaptions = record
  public
    /// <summary>Name einer Atlas-Funktion wie in Menü und Einstellungen, ohne „:“ und „…“.</summary>
    class function FunctionCaption(AFunc: TAtlasKeyFunction): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

/// <summary>Text ohne „:“ und „…“ am Ende.</summary>
function Plain(const AText: string): string;
begin
  Result := Trim(AText);
  while (Result <> '') and ((Result[Length(Result)] = ':') or (Result[Length(Result)] = '…') or
    (Result[Length(Result)] = '.')) do
  begin
    Result := TrimRight(Copy(Result, 1, Length(Result) - 1));
  end;
end;

const
  /// <summary>Text je Atlas-Funktion (Name wie in Menü und Einstellungen). Bei Deklaration ⇄ Implementierung trägt
  /// die erste Taste den Namen des Befehls (Tipps #600), die zweite den Zusatz „Taste 2“.</summary>
  cFunctionTexts: array[TAtlasKeyFunction] of TAtlasTextId = (
    TAtlasTextId.SettingsPaletteKey, // Palette
    TAtlasTextId.SettingsCheckKey, // Check
    TAtlasTextId.SettingsCompletionKey, // Completion
    TAtlasTextId.SettingsSignatureKey, // Signature
    TAtlasTextId.SettingsQuickToggleKey, // QuickToggle
    TAtlasTextId.SettingsDiagnosticModeKey, // DiagnosticMode
    TAtlasTextId.EditorActions, // CodeActions
    TAtlasTextId.EditorExpand, // ExpandSelection
    TAtlasTextId.EditorShrink, // ShrinkSelection
    TAtlasTextId.MenuImplementations, // GoToImplementation
    TAtlasTextId.EditorTypeDefinition, // TypeDefinition
    TAtlasTextId.UndoMenu, // UndoChange
    TAtlasTextId.RedoMenu, // RedoChange
    TAtlasTextId.SettingsWelcomeSearchKey, // WelcomeSearch
    TAtlasTextId.EditorMethodToggle, // MethodToggleUp
    TAtlasTextId.SettingsMethodToggleDown, // MethodToggleDown
    TAtlasTextId.EditorTestUnit, // TestUnit
    TAtlasTextId.UnitSearchTitle, // UnitSearch
    TAtlasTextId.KeyMapUnitSearchIde, // UnitSearchIde
    TAtlasTextId.BookmarksMenuAdd, // Bookmark
    TAtlasTextId.GenerateMenuCommand, // GenerateMenu
    TAtlasTextId.NotificationsCommand, // Notifications
    TAtlasTextId.SettingsWelcomeQuickActionsBuildKey, // WelcomeQuickBuild
    TAtlasTextId.SettingsWelcomeQuickActionsTestKey, // WelcomeQuickTests
    TAtlasTextId.HideElementCommand, // HideElement
    TAtlasTextId.ProblemNextCommand, // NextProblem
    TAtlasTextId.ProblemPreviousCommand, // PreviousProblem
    TAtlasTextId.QuickOpenTitle, // QuickOpen
    TAtlasTextId.NavBackCommand, // NavBack
    TAtlasTextId.NavForwardCommand, // NavForward
    TAtlasTextId.NavLastEditCommand, // LastEdit
    TAtlasTextId.PeekDefinitionCommand, // PeekDefinition
    TAtlasTextId.PeekReferencesCommand, // PeekReferences
    TAtlasTextId.BreadcrumbsCommand, // Breadcrumbs
    TAtlasTextId.JumpToMatchCommand, // JumpToMatch
    TAtlasTextId.JumpToMatchSelectCommand, // JumpToMatchSelect
    TAtlasTextId.NextChangeCommand, // NextChange
    TAtlasTextId.PreviousChangeCommand, // PreviousChange
    TAtlasTextId.MoveLinesUpCommand, // MoveLinesUp
    TAtlasTextId.MoveLinesDownCommand, // MoveLinesDown
    TAtlasTextId.DuplicateLinesUpCommand, // DuplicateLinesUp
    TAtlasTextId.DuplicateLinesDownCommand, // DuplicateLinesDown
    TAtlasTextId.CompleteStatementCommand, // CompleteStatement
    TAtlasTextId.MultiCursorNextCommand, // MultiCursorNext
    TAtlasTextId.MultiCursorSkipCommand, // MultiCursorSkip
    TAtlasTextId.MultiCursorLineEndsCommand, // MultiCursorLineEnds
    TAtlasTextId.MultiCursorAboveCommand, // MultiCursorAbove
    TAtlasTextId.MultiCursorBelowCommand, // MultiCursorBelow
    TAtlasTextId.SearchCommand, // Search
    TAtlasTextId.SearchNextCommand, // SearchNext
    TAtlasTextId.SearchPreviousCommand, // SearchPrevious
    TAtlasTextId.SearchInMethodCommand, // SearchMethod
    TAtlasTextId.FormatCodeCommand, // FormatCode
    TAtlasTextId.ToggleBlockCommentCommand, // ToggleBlockComment
    TAtlasTextId.NewLineBelowCommand, // NewLineBelow
    TAtlasTextId.NewLineAboveCommand, // NewLineAbove
    TAtlasTextId.UnwrapCommand, // Unwrap
    TAtlasTextId.ProblemsWindowCommand, // ProblemsWindow
    TAtlasTextId.GotoInterfaceCommand, // SectionInterface
    TAtlasTextId.GotoImplementationCommand, // SectionImplementation
    TAtlasTextId.QuickBookmarkToggleCommand, // QuickBookmark
    TAtlasTextId.QuickBookmarkSetCommand, // QuickBookmarkSet
    TAtlasTextId.QuickBookmarkJumpCommand, // QuickBookmarkJump
    TAtlasTextId.NextBookmarkCommand, // NextBookmark
    TAtlasTextId.PreviousBookmarkCommand, // PreviousBookmark
    TAtlasTextId.SearchReplaceCommand, // SearchReplace
    TAtlasTextId.StepIntoTargetCommand, // StepIntoTarget
    TAtlasTextId.ExpressionTypeCommand, // ExpressionType
    TAtlasTextId.SafeDeleteCommand, // SafeDelete
    TAtlasTextId.CreateIssueCommand, // CreateIssue
    TAtlasTextId.DesignerBarSearchHint, // DesignerSearch
    TAtlasTextId.ProblemsCheckFileCommand, // CheckFile
    TAtlasTextId.SectionAppendCommand, // SectionAppend
    TAtlasTextId.DesignerSelectionSetsSaveCommand, // DesignerSelectionSetsSave
    TAtlasTextId.DesignerShowComponentCommand, // DesignerShowComponent
    TAtlasTextId.DesignerInlineCaptionCommand, // DesignerInlineCaption
    TAtlasTextId.DesignerSelectionBarCommand, // DesignerSelectionBar
    TAtlasTextId.DesignerMagnifierCommand, // DesignerMagnifier
    TAtlasTextId.DesignerUsagesCommand, // DesignerUsages
    TAtlasTextId.TestsListsRunCommand, // TestsListRun
    TAtlasTextId.DebugReattachCommand, // DebugReattach
    TAtlasTextId.AssistantsMentionCommand, // AssistantsMention
    TAtlasTextId.TextUndoCommand, // TextUndo
    TAtlasTextId.TextRedoCommand, // TextRedo
    TAtlasTextId.SearchKeepResultsCommand, // SearchKeepResults
    TAtlasTextId.SearchSelectAllCommand, // SearchSelectAll
    TAtlasTextId.MultiCursorBoxUpCommand, // MultiCursorBoxUp
    TAtlasTextId.MultiCursorBoxDownCommand, // MultiCursorBoxDown
    TAtlasTextId.MultiCursorBoxLeftCommand, // MultiCursorBoxLeft
    TAtlasTextId.MultiCursorBoxRightCommand, // MultiCursorBoxRight
    TAtlasTextId.MultiCursorSequenceCommand, // MultiCursorSequence
    TAtlasTextId.BookmarkNextOpenCommand, // BookmarkNextOpen
    TAtlasTextId.PasteAsCommand, // PasteAs
    TAtlasTextId.PlaceStackPushCommand, // PlaceStackPush
    TAtlasTextId.PlaceStackPopCommand, // PlaceStackPop
    TAtlasTextId.CounterpartViewCommand); // CounterpartView

{ TAtlasKeyCaptions }

class function TAtlasKeyCaptions.FunctionCaption(AFunc: TAtlasKeyFunction): string;
begin
  Result := Plain(TAtlasStrings.Text(cFunctionTexts[AFunc]));
end;

end.
