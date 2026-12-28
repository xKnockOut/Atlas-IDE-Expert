/// <summary>Abschnitt „Editor“ des Moduls Editor im Optionsdialog: Mausrad und Rückgängig.</summary>
/// <remarks>
/// Abschnitt „Editor“ des Moduls Editor im Optionsdialog: Mausrad und Rückgängig (#3412) mit Umschalt+Mausrad
/// waagerecht (editor.shiftWheelHScroll), Markierung wächst beim Mausrad (editor.selectWhileWheel) und Strg+Z nur für
/// Textänderungen (editor.undoSingleStep); Rahmen der Mehrfachmarken (#2290) mit Schalter, kurzen Zeilen und Tasten;
/// Typ des Ausdrucks: Ganzzahlen auch hexadezimal und binär (hints.expressionType.radix, #2561); Parameter-Hint:
/// erlaubte Werte (completion.parameterValues, #2584);
/// Code-Vorlagen mit Atlas-Platzhaltern (#2656); Reiter „Atlas“ unter dem Editor (#2654, editor.unitTab) mit je einem
/// Kästchen für die Abschnitte in editor.unitTab.sections.</remarks>
unit Atlas.IDE.Editor.Shell.SettingsSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasEditorSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.editor';
    cAreaId = 'Editor';
    cUnitTabSectionsKey = 'editor.unitTab.sections';
  private
    /// <summary>Kästchen der Abschnitte in der Reihenfolge von cUnitTabSections.</summary>
    FUnitTabSections: TArray<TCheckBox>;
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.UnitProfile.Layout,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Shell.Texts;

const
  /// <summary>Kennungen in editor.unitTab.sections mit ihrer Beschriftung.</summary>
  cUnitTabSections: array[0..4] of string = (TAtlasUnitProfileLayout.cFindings, TAtlasUnitProfileLayout.cMetrics,
    TAtlasUnitProfileLayout.cTests, TAtlasUnitProfileLayout.cDependencies, TAtlasUnitProfileLayout.cDocs);
  cUnitTabTexts: array[0..4] of TAtlasEditorTextId = (TAtlasEditorTextId.UnitTabFindings,
    TAtlasEditorTextId.UnitTabMetrics, TAtlasEditorTextId.UnitTabTests, TAtlasEditorTextId.UnitTabDependencies,
    TAtlasEditorTextId.UnitTabDocs);

{ TAtlasEditorSettingsSection }

procedure TAtlasEditorSettingsSection.BuildRows;
var
  mIndex: Integer;
begin
  Switch('editor.shiftWheelHScroll', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsShiftWheelHScroll));
  Switch('editor.selectWhileWheel', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsSelectWhileWheel));
  Switch('editor.undoSingleStep', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsUndoSingleStep));
  Switch('editor.multiCursor.box', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsMultiCursorBox));
  Choice('editor.multiCursor.boxShortLines', TAtlasEditorStrings.Text(
    TAtlasEditorTextId.SettingsMultiCursorBoxShortLines),
    TArray<string>.Create(TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsBoxShortLinesEnd),
    TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsBoxShortLinesSkip)),
    TArray<string>.Create(TAtlasMultiCursorSettings.cMultiCursorBoxShortLinesEnd,
    TAtlasMultiCursorSettings.cMultiCursorBoxShortLinesSkip));
  Key('keys.multiCursor.boxUp', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxUpCommand));
  Key('keys.multiCursor.boxDown', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxDownCommand));
  Key('keys.multiCursor.boxLeft', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxLeftCommand));
  Key('keys.multiCursor.boxRight', TAtlasStrings.Text(TAtlasTextId.MultiCursorBoxRightCommand));
  Key('keys.multiCursor.sequence', TAtlasStrings.Text(TAtlasTextId.MultiCursorSequenceCommand));
  Switch('hints.expressionType.radix', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsExpressionTypeRadix));
  Switch('completion.parameterValues', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsParameterValues));
  Switch('editor.templateScripts', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsTemplateScripts));
  Switch('editor.templateScripts.builtins', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsTemplateBuiltins));
  Switch('editor.unitTab', TAtlasEditorStrings.Text(TAtlasEditorTextId.SettingsUnitTab));
  FUnitTabSections := nil;
  SetLength(FUnitTabSections, Length(cUnitTabSections));
  for mIndex := 0 to High(cUnitTabSections) do
  begin
    FUnitTabSections[mIndex] := OwnCheck(TAtlasEditorStrings.Text(cUnitTabTexts[mIndex]),
      TArray<string>.Create(cUnitTabSectionsKey));
  end;
end;

procedure TAtlasEditorSettingsSection.Load(const AValues: IAtlasSettingsValues);
var
  mSetting: string;
  mIndex: Integer;
begin
  inherited Load(AValues);
  if Closed then
  begin
    Exit;
  end;
  mSetting := AValues.ReadString(cUnitTabSectionsKey);
  for mIndex := 0 to High(FUnitTabSections) do
  begin
    FUnitTabSections[mIndex].Checked := TAtlasUnitProfileLayout.Shows(cUnitTabSections[mIndex], mSetting);
  end;
end;

procedure TAtlasEditorSettingsSection.Save(const AValues: IAtlasSettingsValues);
var
  mChosen: TArray<string>;
  mIndex, mCount: Integer;
begin
  inherited Save(AValues);
  if Closed or (FUnitTabSections = nil) then
  begin
    Exit;
  end;
  mChosen := nil;
  SetLength(mChosen, Length(FUnitTabSections));
  mCount := 0;
  for mIndex := 0 to High(FUnitTabSections) do
  begin
    if FUnitTabSections[mIndex].Checked then
    begin
      mChosen[mCount] := cUnitTabSections[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(mChosen, mCount);
  AValues.WriteString(cUnitTabSectionsKey, string.Join(',', mChosen));
end;

procedure TAtlasEditorSettingsSection.Close;
begin
  FUnitTabSections := nil;
  inherited Close;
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
