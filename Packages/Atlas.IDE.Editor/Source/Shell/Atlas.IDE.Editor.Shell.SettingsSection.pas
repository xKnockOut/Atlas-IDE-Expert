unit Atlas.IDE.Editor.Shell.SettingsSection;

// Abschnitt „Editor“ des Moduls Editor im Optionsdialog: Mausrad und Rückgängig (#3412) mit Umschalt+Mausrad
// waagerecht (editor.shiftWheelHScroll), Markierung wächst beim Mausrad (editor.selectWhileWheel) und Strg+Z nur für
// Textänderungen (editor.undoSingleStep); Rahmen der Mehrfachmarken (#2290) mit Schalter, kurzen Zeilen und Tasten;
// Typ des Ausdrucks: Ganzzahlen auch hexadezimal und binär (hints.expressionType.radix, #2561); Parameter-Hint:
// erlaubte Werte (completion.parameterValues, #2584).

interface

uses
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasEditorSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.editor';
    cAreaId = 'Editor';
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Editor.Shell.Texts;

{ TAtlasEditorSettingsSection }

procedure TAtlasEditorSettingsSection.BuildRows;
begin
  Switch('editor.shiftWheelHScroll', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsShiftWheelHScroll));
  Switch('editor.selectWhileWheel', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsSelectWhileWheel));
  Switch('editor.undoSingleStep', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsUndoSingleStep));
  Switch('editor.multiCursor.box', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsMultiCursorBox));
  Choice('editor.multiCursor.boxShortLines', TAtlasEditorStrings.Text(
    TAtlasEditorTextId.SettingsMultiCursorBoxShortLines),
    TArray<string>.Create(TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsBoxShortLinesEnd),
    TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsBoxShortLinesSkip)),
    TArray<string>.Create(TAtlasPluginSettings.cMultiCursorBoxShortLinesEnd,
    TAtlasPluginSettings.cMultiCursorBoxShortLinesSkip));
  Key('keys.multiCursor.boxUp', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxUpCommand));
  Key('keys.multiCursor.boxDown', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxDownCommand));
  Key('keys.multiCursor.boxLeft', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxLeftCommand));
  Key('keys.multiCursor.boxRight', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxRightCommand));
  Key('keys.multiCursor.sequence', TAtlasStrings.Text(TAtlasTextId.MultiCursorSequenceCommand));
  Switch('hints.expressionType.radix', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsExpressionTypeRadix));
  Switch('completion.parameterValues', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsParameterValues));
  Switch('editor.templateScripts', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsTemplateScripts));
  Switch('editor.templateScripts.builtins', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsTemplateBuiltins));
end;

function TAtlasEditorSettingsSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasEditorSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
