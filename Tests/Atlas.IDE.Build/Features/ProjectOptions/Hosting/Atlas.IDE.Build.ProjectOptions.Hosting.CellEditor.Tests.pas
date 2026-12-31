unit Atlas.IDE.Build.ProjectOptions.Hosting.CellEditor.Tests;

// Eingabedialog einer Zelle (#3875): entsteht je Werteart mit Fenster (TAtlasDialogSmoke), zeigt Ja/Nein und
// Aufzählungen als Auswahl, Listen mit einem Eintrag je Zeile und hält bei ungültiger Eingabe offen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionCellEditorTests = class
  public
    [Test]
    procedure YesNoShowsComboWithTwoEntries;
    [Test]
    procedure ChoiceShowsTableValues;
    [Test]
    procedure ListShowsOneEntryPerLine;
    [Test]
    procedure InvalidChoiceKeepsDialogOpen;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.StdCtrls,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Providers.Editing,
  Atlas.IDE.Build.ProjectOptions.Hosting.CellEditor,
  Atlas.Tests.DialogSmoke;

/// <summary>Bearbeiten der Zellen über seinen Vertrag, wie die Shell es hereinreicht.</summary>
function Editing: IAtlasProjectOptionsEditing;
begin
  Result := TAtlasProjectOptionsEditing.Create;
end;

{ TAtlasProjectOptionCellEditorTests }

procedure TAtlasProjectOptionCellEditorTests.YesNoShowsComboWithTwoEntries;
var
  mEditor: TAtlasProjectOptionCellEditor;
begin
  mEditor := TAtlasProjectOptionCellEditor.CreateEditor(nil, Editing, TAtlasOptionValueKind.YesNo,
    'DCC_Optimize', 'TRUE', TArray<string>.Create('true', 'false'));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mEditor) > 1);
    Assert.IsTrue(mEditor.ValueControl is TComboBox);
    Assert.AreEqual(2, (mEditor.ValueControl as TComboBox).Items.Count);
    Assert.AreEqual('true', mEditor.Value, 'TRUE trifft den Eintrag true');
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasProjectOptionCellEditorTests.ChoiceShowsTableValues;
var
  mEditor: TAtlasProjectOptionCellEditor;
begin
  mEditor := TAtlasProjectOptionCellEditor.CreateEditor(nil, Editing, TAtlasOptionValueKind.Choice,
    'DCC_Alignment', '8', Editing.Choices('DCC_Alignment'));
  try
    TAtlasDialogSmoke.Realize(mEditor);
    Assert.AreEqual(5, (mEditor.ValueControl as TComboBox).Items.Count);
    Assert.AreEqual('8', mEditor.Value);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasProjectOptionCellEditorTests.ListShowsOneEntryPerLine;
var
  mEditor: TAtlasProjectOptionCellEditor;
begin
  mEditor := TAtlasProjectOptionCellEditor.CreateEditor(nil, Editing, TAtlasOptionValueKind.List,
    'DCC_Define', 'a;b;c', nil);
  try
    TAtlasDialogSmoke.Realize(mEditor);
    Assert.IsTrue(mEditor.ValueControl is TMemo);
    Assert.AreEqual(3, (mEditor.ValueControl as TMemo).Lines.Count);
    Assert.AreEqual('a', (mEditor.ValueControl as TMemo).Lines[0]);
    Assert.AreEqual('a;b;c', mEditor.Value);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasProjectOptionCellEditorTests.InvalidChoiceKeepsDialogOpen;
var
  mEditor: TAtlasProjectOptionCellEditor;
begin
  mEditor := TAtlasProjectOptionCellEditor.CreateEditor(nil, Editing, TAtlasOptionValueKind.Choice,
    'DCC_Alignment', '8', Editing.Choices('DCC_Alignment'));
  try
    TAtlasDialogSmoke.Realize(mEditor);
    mEditor.Value := '3';
    Assert.IsFalse(mEditor.Accept);
    Assert.AreEqual(Integer(mrNone), Integer(mEditor.ModalResult), 'ungültig bleibt offen');
    mEditor.Value := '16';
    Assert.IsTrue(mEditor.Accept);
    Assert.AreEqual(Integer(mrOk), Integer(mEditor.ModalResult));
  finally
    mEditor.Free;
  end;
end;

end.
