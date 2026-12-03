unit Atlas.IDE.Editor.Shell.SettingsSection;

// Abschnitt „Editor“ des Moduls Editor im Optionsdialog: Mausrad und Rückgängig (#3412) mit Umschalt+Mausrad
// waagerecht (editor.shiftWheelHScroll), Markierung wächst beim Mausrad (editor.selectWhileWheel) und Strg+Z nur für
// Textänderungen (editor.undoSingleStep); Typ des Ausdrucks: Ganzzahlen auch hexadezimal und binär
// (hints.expressionType.radix, #2561); Parameter-Hint: erlaubte Werte (completion.parameterValues, #2584).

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
  Atlas.IDE.Editor.Shell.Texts;

{ TAtlasEditorSettingsSection }

procedure TAtlasEditorSettingsSection.BuildRows;
begin
  Switch('editor.shiftWheelHScroll', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsShiftWheelHScroll));
  Switch('editor.selectWhileWheel', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsSelectWhileWheel));
  Switch('editor.undoSingleStep', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsUndoSingleStep));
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
