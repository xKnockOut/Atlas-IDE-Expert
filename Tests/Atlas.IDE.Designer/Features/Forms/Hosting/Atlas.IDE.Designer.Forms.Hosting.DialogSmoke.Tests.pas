unit Atlas.IDE.Designer.Forms.Hosting.DialogSmoke.Tests;

// Rauchtest der Dialoge von Atlas.IDE.Designer: Jeder Dialog entsteht mit kleinster Eingabe, bekommt Fenster für
// sich und alle Steuerelemente, durchläuft DoShow wie beim Zeigen und wird freigegeben (TAtlasDialogSmoke).
// Dialoge mit eigenen Tests stehen dort; Tools/Check-DialogTests.ps1 prüft, dass jeder Dialog gebaut wird.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Hosting.FormPreview;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerDialogSmokeTests = class
  private
    function PreviewData: TAtlasFormPreviewData;
  public
    [Test]
    procedure Anchors;
    [Test]
    procedure Duplicate;
    [Test]
    procedure ExtractFrame;
    [Test]
    procedure FontReplace;
    [Test]
    procedure Fonts;
    [Test]
    procedure FormPreview;
    [Test]
    procedure Names;
    [Test]
    procedure PaintProperties;
    [Test]
    procedure PropertySearch;
    [Test]
    procedure ScalePreview;
    [Test]
    procedure Space;
    [Test]
    procedure Texts;
    [Test]
    procedure TextsColumnClickReversesWithArrow;
    /// <summary>#3878: Nach dem Sortieren treffen Häkchen und Ergebnis die Zeile der Daten.</summary>
    [Test]
    procedure AnchorsSortedChecksHitTheRightRow;
    /// <summary>#3878: Nach dem Sortieren ersetzt die Aktion die gewählte Schrift bzw. Farbe der Daten.</summary>
    [Test]
    procedure FontsSortedReplaceHitsTheRightRow;
  end;

implementation

uses
  System.SysUtils, // TStringHelper (StartsWith); ohne die Unit E2018
  System.Types,
  Atlas.Vcl.Controls.ListView,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Designer.Forms.Contract.Layout,
  Atlas.IDE.Designer.Forms.Contract.FontsColors,
  Atlas.IDE.Designer.Forms.Contract.PropertyPainter,
  Atlas.IDE.Designer.Forms.Contract.FormTexts,
  Atlas.IDE.Designer.Forms.Hosting.AnchorDialog,
  Atlas.IDE.Designer.Forms.Hosting.DuplicateDialog,
  Atlas.IDE.Designer.Forms.Hosting.ExtractDialog,
  Atlas.IDE.Designer.Forms.Hosting.FontsDialog,
  Atlas.IDE.Designer.Forms.Hosting.NameDialog,
  Atlas.IDE.Designer.Forms.Hosting.PaintDialog,
  Atlas.IDE.Designer.Forms.Hosting.PropertyDialog,
  Atlas.IDE.Designer.Forms.Hosting.ScalePreviewView,
  Atlas.IDE.Designer.Forms.Hosting.SpaceDialog,
  Atlas.IDE.Designer.Forms.Hosting.TextsDialog,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Designer.Forms.Hosting.TestLogic;

{ TAtlasDesignerDialogSmokeTests }

function TAtlasDesignerDialogSmokeTests.PreviewData: TAtlasFormPreviewData;
begin
  Result := Default(TAtlasFormPreviewData);
  Result.FormName := 'Form1';
  Result.Nodes := TArray<TAtlasLayoutNode>.Create(TAtlasLayoutNode.Create('Button1', 'TButton', -1,
    TRect.Create(TPoint.Create(8, 8), 75, 25)));
  Result.Design := TSize.Create(320, 240);
end;

procedure TAtlasDesignerDialogSmokeTests.Anchors;
var
  mRow: TAtlasAnchorRow;
  mDialog: TAtlasAnchorDialog;
begin
  mRow := Default(TAtlasAnchorRow);
  mRow.Name := 'Button1';
  mRow.Anchors := '[akRight, akBottom]';
  mRow.Offered := True;
  mDialog := TAtlasAnchorDialog.CreateDialog(nil, TArray<TAtlasAnchorRow>.Create(mRow), nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(Length(mDialog.Checked)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.AnchorsSortedChecksHitTheRightRow;
var
  mOffered, mShown: TAtlasAnchorRow;
  mDialog: TAtlasAnchorDialog;
  mList: TAtlasListView;
  mChecked: TArray<Boolean>;
begin
  mOffered := Default(TAtlasAnchorRow);
  mOffered.Name := 'Abbruch';
  mOffered.Anchors := '[akRight, akBottom]';
  mOffered.Offered := True;
  mShown := Default(TAtlasAnchorRow);
  mShown.Name := 'Panel1';
  mShown.Anchors := '[akLeft, akTop]';
  mDialog := TAtlasAnchorDialog.CreateDialog(nil, TArray<TAtlasAnchorRow>.Create(mOffered, mShown), nil);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mList := mDialog.List as TAtlasListView;
    Assert.IsTrue(mList.Sortable);
    mList.SortBy(0, True);
    Assert.AreEqual('Panel1', mList.Items[0].Caption, 'absteigend');
    // Panel1 ist nicht angeboten: der Haken springt zurück.
    mList.Items[0].Checked := True;
    Assert.IsFalse(mList.Items[0].Checked, 'nicht angeboten');
    mChecked := mDialog.Checked;
    Assert.IsTrue(mChecked[0], 'Abbruch bleibt gewählt (Reihenfolge der Daten)');
    Assert.IsFalse(mChecked[1]);
    mList.Items[1].Checked := False;
    mChecked := mDialog.Checked;
    Assert.IsFalse(mChecked[0], 'Haken der unteren Zeile trifft Abbruch');
  finally
    mDialog.Free;
  end;
  mChecked := nil;
end;

procedure TAtlasDesignerDialogSmokeTests.FontsSortedReplaceHitsTheRightRow;
var
  mArial, mTahoma: TAtlasFontRow;
  mBlue, mRed: TAtlasColorRow;
  mDialog: TAtlasFontsDialog;
  mList: TAtlasListView;
begin
  mTahoma := Default(TAtlasFontRow);
  mTahoma.Font := TAtlasFontKey.Create('Tahoma', 8, 0, 'clWindowText');
  mTahoma.Own := TArray<string>.Create('Label1');
  mArial := Default(TAtlasFontRow);
  mArial.Font := TAtlasFontKey.Create('Arial', 9, 0, 'clWindowText');
  mArial.Own := TArray<string>.Create('Label2');
  mRed := Default(TAtlasColorRow);
  mRed.Color := 'clRed';
  mRed.Components := TArray<string>.Create('Panel1');
  mBlue := Default(TAtlasColorRow);
  mBlue.Color := 'clBlue';
  mBlue.Components := TArray<string>.Create('Panel2');
  mDialog := TAtlasFontsDialog.CreateDialog(nil, 'Form1', TArray<TAtlasFontRow>.Create(mTahoma, mArial),
    TArray<TAtlasColorRow>.Create(mRed, mBlue), nil, TestDesignerLogic);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mList := mDialog.Fonts as TAtlasListView;
    mList.SortBy(0, False);
    // TCaption ohne String-Helfer.
    Assert.IsTrue(string(mList.Items[0].Caption).StartsWith('Arial'), mList.Items[0].Caption);
    mList.Items[0].Selected := True;
    Assert.AreEqual(1, mDialog.ChosenRow(False), 'Arial ist Zeile 1 der Daten');
    mList := mDialog.Colors as TAtlasListView;
    mList.SortBy(1, False);
    Assert.AreEqual('clBlue', mList.Items[0].SubItems[0]);
    mList.Items[0].Selected := True;
    Assert.AreEqual(1, mDialog.ChosenRow(True), 'clBlue ist Zeile 1 der Daten');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.Duplicate;
var
  mOptions: TAtlasDuplicateOptions;
  mDialog: TAtlasDuplicateDialog;
begin
  mOptions := Default(TAtlasDuplicateOptions);
  mOptions.Gap := 8;
  mOptions.Count := 2;
  mDialog := TAtlasDuplicateDialog.CreateDialog(nil, mOptions, TestDesignerLogic);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.Options.Count));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.ExtractFrame;
var
  mInput: TAtlasExtractInput;
  mDialog: TAtlasExtractDialog;
begin
  mInput := Default(TAtlasExtractInput);
  mInput.FrameClass := 'TAdresseFrame';
  mInput.FrameUnit := 'AdresseFrame';
  mDialog := TAtlasExtractDialog.CreateDialog(nil, 'Form1', mInput, False, nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.FontReplace;
var
  mDialog: TAtlasFontReplaceDialog;
begin
  mDialog := TAtlasFontReplaceDialog.CreateDialog(nil, 'Schrift ersetzen', True, False,
    TArray<string>.Create('Segoe UI, 9'), TestDesignerLogic);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.Fonts;
var
  mFont: TAtlasFontRow;
  mColor: TAtlasColorRow;
  mDialog: TAtlasFontsDialog;
begin
  mFont := Default(TAtlasFontRow);
  mFont.Font := TAtlasFontKey.Create('Tahoma', 8, 0, 'clWindowText');
  mFont.Own := TArray<string>.Create('Label1');
  mColor := Default(TAtlasColorRow);
  mColor.Color := 'clRed';
  mColor.Components := TArray<string>.Create('Panel1');
  mDialog := TAtlasFontsDialog.CreateDialog(nil, 'Form1', TArray<TAtlasFontRow>.Create(mFont),
    TArray<TAtlasColorRow>.Create(mColor), nil, TestDesignerLogic);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(mDialog.Fonts.Items.Count));
    Assert.AreEqual(1, Integer(mDialog.Colors.Items.Count));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.FormPreview;
var
  mDialog: TAtlasFormPreviewWindow;
begin
  mDialog := TAtlasFormPreviewWindow.CreatePreview(nil, PreviewData, TAtlasColors.Light,
    TestDesignerLogic);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsTrue(mDialog.Probe.cx >= TAtlasFormPreviewWindow.cMinProbe);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.Names;
var
  mRow: TAtlasNameRow;
  mDialog: TAtlasNameDialog;
begin
  mRow := Default(TAtlasNameRow);
  mRow.OldName := 'Button1';
  mRow.ClassName := 'TButton';
  mRow.SourceText := 'Speichern';
  mRow.NewName := 'SaveButton';
  mRow.Checked := True;
  mDialog := TAtlasNameDialog.CreateDialog(nil, 'Form1', TArray<TAtlasNameRow>.Create(mRow), True);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.PaintProperties;
var
  mHeader, mLeaf: TAtlasPaintRow;
  mDialog: TAtlasPaintDialog;
begin
  mHeader := Default(TAtlasPaintRow);
  mHeader.Kind := TAtlasPaintRowKind.Header;
  mHeader.Parent := -1;
  mLeaf := Default(TAtlasPaintRow);
  mLeaf.Kind := TAtlasPaintRowKind.Leaf;
  mLeaf.Path := 'Font.Size';
  mLeaf.Parent := -1;
  mDialog := TAtlasPaintDialog.CreateDialog(nil, 'Button1', TArray<TAtlasPaintRow>.Create(mHeader, mLeaf),
    TArray<Boolean>.Create(False, True));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(Length(mDialog.Checked)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.PropertySearch;
var
  mOptions: TAtlasPropertyOptions;
  mDialog: TAtlasPropertyDialog;
begin
  mOptions := Default(TAtlasPropertyOptions);
  mOptions.Query := 'Font.Size > 10';
  mOptions.History := TArray<string>.Create('Visible = False');
  mOptions.HasForm := True;
  mDialog := TAtlasPropertyDialog.CreateDialog(nil, mOptions, TestDesignerLogic);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.ScalePreview;
var
  mData: TAtlasScalePreviewData;
  mDialog: TAtlasScalePreviewWindow;
begin
  mData := Default(TAtlasScalePreviewData);
  mData.Form := PreviewData;
  mData.DesignPpi := 96;
  mData.Scaled := True;
  mData.Levels := TArray<Integer>.Create(100, 150);
  mDialog := TAtlasScalePreviewWindow.CreateScale(nil, mData, TAtlasColors.Light, TestDesignerLogic);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.Space;
var
  mOptions: TAtlasSpaceOptions;
  mDialog: TAtlasSpaceDialog;
begin
  mOptions := Default(TAtlasSpaceOptions);
  mOptions.Amount := 16;
  mDialog := TAtlasSpaceDialog.CreateDialog(nil, True, mOptions);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(16, mDialog.Options.Amount);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.Texts;
var
  mDialog: TAtlasTextsDialog;
begin
  mDialog := TAtlasTextsDialog.CreateDialog(nil, 'Form1', TArray<TAtlasTextEntry>.Create(
    TAtlasTextEntry.Create('Button1', 'TButton', 'Caption', '&Speichern', 'Panel1')), nil, nil,
    TestDesignerLogic);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDesignerDialogSmokeTests.TextsColumnClickReversesWithArrow;
var
  mDialog: TAtlasTextsDialog;
  mList: TAtlasListView;
begin
  // #3878: zweiter Klick auf dieselbe Spalte kehrt um, der Pfeil im Kopf folgt.
  mDialog := TAtlasTextsDialog.CreateDialog(nil, 'Form1', TArray<TAtlasTextEntry>.Create(
    TAtlasTextEntry.Create('Button1', 'TButton', 'Caption', 'Speichern', 'Panel1'),
    TAtlasTextEntry.Create('Abbruch', 'TButton', 'Caption', 'Abbrechen', 'Panel1')), nil, nil,
    TestDesignerLogic);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mList := mDialog.List as TAtlasListView;
    mDialog.List.OnColumnClick(mDialog.List, mDialog.List.Columns[0]);
    Assert.AreEqual('Abbruch', mList.Items[0].Caption, 'aufsteigend');
    Assert.AreEqual(0, mList.SortColumn);
    Assert.IsFalse(mList.SortDescending);
    mDialog.List.OnColumnClick(mDialog.List, mDialog.List.Columns[0]);
    Assert.AreEqual('Button1', mList.Items[0].Caption, 'absteigend');
    Assert.IsTrue(mList.SortDescending);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerDialogSmokeTests);

end.
