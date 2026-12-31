unit Atlas.IDE.Designer.Forms.Internals.InlineCaption.Tests;

// Tests für die Beschriftung direkt im Designer (#748): Zuordnung Klasse →
// Eigenschaft, Tab-Reihenfolge mit FocusControl, Spalte unter dem Mauszeiger,
// mehrzeilige Captions und doppelte Tastenkürzel.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasInlineCaptionTests = class
  public
    [Test]
    procedure PropertyByClass;
    [Test]
    procedure OwnMapping;
    [Test]
    procedure TextHintToggle;
    [Test]
    procedure TabOrderWithFocusControl;
    [Test]
    procedure LabelsWithoutFocusControl;
    [Test]
    procedure NextWraps;
    [Test]
    procedure GridColumn;
    [Test]
    procedure MultiLine;
    [Test]
    procedure DuplicateAccelerators;
    [Test]
    procedure ColumnPathDetected;
    [Test]
    procedure ColumnLeftSumsWidths;
    [Test]
    procedure EditorBandByHolder;
    [Test]
    procedure FittedGrowsAwayFromAnchor;
    [Test]
    procedure WithinDragDistance;
    [Test]
    procedure HistoryPerFormFile;
    [Test]
    procedure OrphanLabelGoesLast;
    [Test]
    procedure LayoutForHosting;
    [Test]
    procedure CaptionForHosting;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Internals.InlineCaption,
  Atlas.IDE.Designer.Forms.Contract.InlineCaption;

/// <summary>Prüfling als IAtlasInlineCaption.</summary>
function InlineCaptionLogic: IAtlasInlineCaption;
begin
  Result := TAtlasInlineCaption.Create;
end;

/// <summary>Prüfling als IAtlasCaptionLayout.</summary>
function CaptionLayoutLogic: IAtlasCaptionLayout;
begin
  Result := TAtlasCaptionLayout.Create;
end;

function Joined(const ANames: TArray<string>): string;
var
  mName: string;
begin
  Result := '';
  for mName in ANames do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mName;
  end;
end;

{ TAtlasInlineCaptionTests }

procedure TAtlasInlineCaptionTests.PropertyByClass;
begin
  Assert.AreEqual('Caption', InlineCaptionLogic.PropertyFor(['TLabel', 'TCustomLabel', 'TGraphicControl'], True, ''));
  Assert.AreEqual('Caption', InlineCaptionLogic.PropertyFor(['TButton', 'TButtonControl'], True, ''));
  Assert.AreEqual('Text', InlineCaptionLogic.PropertyFor(['TEdit', 'TCustomEdit', 'TWinControl'], False, ''));
  Assert.AreEqual('EditLabel.Caption', InlineCaptionLogic.PropertyFor(['TLabeledEdit', 'TCustomLabeledEdit',
    'TCustomEdit'], False, ''), 'spezieller vor allgemeiner');
  Assert.AreEqual('', InlineCaptionLogic.PropertyFor(['TMemo', 'TCustomMemo', 'TCustomEdit'], False, ''), 'Memo nicht');
  Assert.AreEqual('', InlineCaptionLogic.PropertyFor(['TTimer', 'TComponent'], False, ''), 'ohne Text');
  Assert.AreEqual(TAtlasInlineCaption.cColumnTitle, InlineCaptionLogic.PropertyFor(['TDBGrid', 'TCustomDBGrid'],
    False, ''));
  Assert.AreEqual('Columns[2].Title.Caption', InlineCaptionLogic.ColumnPath(2));
end;

procedure TAtlasInlineCaptionTests.OwnMapping;
begin
  Assert.AreEqual('Title', InlineCaptionLogic.PropertyFor(['TMyHeader', 'TCustomPanel'], True, 'TMyHeader=Title'));
  Assert.AreEqual('', InlineCaptionLogic.PropertyFor(['TMyButton', 'TButton'], True, 'TButton = -; TFoo=Bar'),
    'abschaltbar');
  Assert.AreEqual('Lines', InlineCaptionLogic.PropertyFor(['TMemo', 'TCustomMemo'], False, 'TMemo=Lines'),
    'eigene Zuordnung vor der eingebauten');
end;

procedure TAtlasInlineCaptionTests.TextHintToggle;
begin
  Assert.AreEqual('TextHint', InlineCaptionLogic.Toggled('Text'));
  Assert.AreEqual('Text', InlineCaptionLogic.Toggled('TextHint'));
  Assert.AreEqual('Caption', InlineCaptionLogic.Toggled('Caption'));
end;

procedure TAtlasInlineCaptionTests.TabOrderWithFocusControl;
var
  mOrder: TArray<string>;
begin
  // lblName „Name:“ gehört zu edtName (TabOrder 1), lblOrt zu edtOrt (0); grp ist ein Container mit TabOrder 2.
  mOrder := InlineCaptionLogic.Order([
    TAtlasCaptionStop.Create('lblName', 'Form', nil, 'edtName', 10, 10),
    TAtlasCaptionStop.Create('edtName', 'Form', [1], '', 10, 80),
    TAtlasCaptionStop.Create('lblOrt', 'Form', nil, 'edtOrt', 40, 10),
    TAtlasCaptionStop.Create('edtOrt', 'Form', [0], '', 40, 80),
    TAtlasCaptionStop.Create('chkInGrp', 'grp', [2, 0], '', 5, 5),
    TAtlasCaptionStop.Create('grp', 'Form', [2], '', 80, 10)]);
  Assert.AreEqual('lblOrt,edtOrt,lblName,edtName,grp,chkInGrp', Joined(mOrder));
end;

procedure TAtlasInlineCaptionTests.LabelsWithoutFocusControl;
var
  mOrder: TArray<string>;
begin
  mOrder := InlineCaptionLogic.Order([
    TAtlasCaptionStop.Create('btnOk', 'Form', [0], '', 100, 10),
    TAtlasCaptionStop.Create('lblHinweis', 'Form', nil, '', 50, 10),
    TAtlasCaptionStop.Create('lblFuss', 'Form', nil, '', 200, 10),
    TAtlasCaptionStop.Create('lblInPanel', 'pnl', nil, '', 5, 5),
    TAtlasCaptionStop.Create('pnl', 'Form', [1], '', 150, 10)]);
  Assert.AreEqual('lblHinweis,btnOk,pnl,lblInPanel,lblFuss', Joined(mOrder));
end;

procedure TAtlasInlineCaptionTests.NextWraps;
begin
  Assert.AreEqual('b', InlineCaptionLogic.Next(['a', 'b', 'c'], 'a', False));
  Assert.AreEqual('a', InlineCaptionLogic.Next(['a', 'b', 'c'], 'c', False), 'am Ende wieder vorn');
  Assert.AreEqual('c', InlineCaptionLogic.Next(['a', 'b', 'c'], 'a', True), 'Umschalt+Tab');
  Assert.AreEqual('', InlineCaptionLogic.Next(['a'], 'a', False));
  Assert.AreEqual('', InlineCaptionLogic.Next(['a', 'b'], 'x', False));
end;

procedure TAtlasInlineCaptionTests.GridColumn;
begin
  Assert.AreEqual(-1, InlineCaptionLogic.ColumnAt(5, [64, 100], 11, 1), 'Indikator');
  Assert.AreEqual(0, InlineCaptionLogic.ColumnAt(11, [64, 100], 11, 1));
  Assert.AreEqual(1, InlineCaptionLogic.ColumnAt(76, [64, 100], 11, 1));
  Assert.AreEqual(-1, InlineCaptionLogic.ColumnAt(300, [64, 100], 11, 1));
end;

procedure TAtlasInlineCaptionTests.MultiLine;
begin
  Assert.IsTrue(InlineCaptionLogic.CanBreak(True, 'Text'));
  Assert.IsTrue(InlineCaptionLogic.CanBreak(False, 'Zeile 1' + #13#10 + 'Zeile 2'));
  Assert.IsFalse(InlineCaptionLogic.CanBreak(False, 'Eine Zeile'));
  Assert.AreEqual(120, InlineCaptionLogic.EditorWidth(120, 50, 16), 'mindestens so breit wie die Komponente');
  Assert.AreEqual(216, InlineCaptionLogic.EditorWidth(120, 200, 16), 'wächst mit dem Text');
end;

procedure TAtlasInlineCaptionTests.DuplicateAccelerators;
var
  mDuplicates: TArray<Integer>;
begin
  mDuplicates := InlineCaptionLogic.Duplicates(['&Name:', '&Nummer', 'O&rt', 'Speichern && &nächster'], 0);
  Assert.AreEqual(2, Integer(Length(mDuplicates)));
  Assert.AreEqual(1, mDuplicates[0]);
  Assert.AreEqual(3, mDuplicates[1], '&& ist kein Kürzel');
  Assert.AreEqual(0, Integer(Length(InlineCaptionLogic.Duplicates(['O&rt', '&Name'], 0))));
  Assert.AreEqual(0, Integer(Length(InlineCaptionLogic.Duplicates(['Ohne'], 0))));
end;

procedure TAtlasInlineCaptionTests.ColumnPathDetected;
begin
  Assert.IsTrue(CaptionLayoutLogic.IsColumn(InlineCaptionLogic.ColumnPath(2)));
  Assert.IsFalse(CaptionLayoutLogic.IsColumn('Caption'));
  Assert.IsFalse(CaptionLayoutLogic.IsColumn('EditLabel.Caption'));
end;

procedure TAtlasInlineCaptionTests.ColumnLeftSumsWidths;
begin
  Assert.AreEqual(11, CaptionLayoutLogic.ColumnLeft(TArray<Integer>.Create(50, 60, 70), 11, 1, 0));
  Assert.AreEqual(11 + 51 + 61, CaptionLayoutLogic.ColumnLeft(TArray<Integer>.Create(50, 60, 70), 11, 1, 2));
end;

procedure TAtlasInlineCaptionTests.EditorBandByHolder;
var
  mRect: TRect;
begin
  mRect := CaptionLayoutLogic.EditorBand(Rect(100, 100, 300, 200), TAtlasCaptionHolder.GroupBox, 20, 8);
  Assert.AreEqual(108, mRect.Left);
  Assert.AreEqual(292, mRect.Right);
  Assert.AreEqual(120, mRect.Bottom);
  mRect := CaptionLayoutLogic.EditorBand(Rect(100, 100, 300, 200), TAtlasCaptionHolder.TabSheet, 20, 8);
  Assert.AreEqual(80, mRect.Top);
  Assert.AreEqual(100, mRect.Bottom);
  mRect := CaptionLayoutLogic.EditorBand(Rect(100, 100, 300, 200), TAtlasCaptionHolder.Other, 20, 8);
  Assert.AreEqual(140, mRect.Top);
  Assert.AreEqual(160, mRect.Bottom);
  mRect := CaptionLayoutLogic.EditorBand(Rect(100, 100, 300, 200), TAtlasCaptionHolder.TextControl, 20, 8);
  Assert.AreEqual(100, mRect.Top);
  Assert.AreEqual(200, mRect.Bottom);
  // Niedriger als eine Zeile: bleibt.
  mRect := CaptionLayoutLogic.EditorBand(Rect(100, 100, 300, 110), TAtlasCaptionHolder.Other, 20, 8);
  Assert.AreEqual(110, mRect.Bottom);
end;

procedure TAtlasInlineCaptionTests.FittedGrowsAwayFromAnchor;
var
  mRect: TRect;
begin
  mRect := CaptionLayoutLogic.Fitted(Rect(100, 10, 175, 35), 120, False);
  Assert.AreEqual(100, mRect.Left);
  Assert.AreEqual(220, mRect.Right);
  mRect := CaptionLayoutLogic.Fitted(Rect(100, 10, 175, 35), 120, True);
  Assert.AreEqual(55, mRect.Left);
  Assert.AreEqual(175, mRect.Right);
  Assert.AreEqual(35, mRect.Bottom);
end;

procedure TAtlasInlineCaptionTests.WithinDragDistance;
begin
  Assert.IsTrue(CaptionLayoutLogic.WithinDrag(Point(10, 10), Point(14, 6), 4, 4));
  Assert.IsFalse(CaptionLayoutLogic.WithinDrag(Point(10, 10), Point(15, 10), 4, 4));
  Assert.IsFalse(CaptionLayoutLogic.WithinDrag(Point(10, 10), Point(10, 15), 4, 4));
end;

procedure TAtlasInlineCaptionTests.HistoryPerFormFile;
var
  mHistory: TAtlasCaptionHistory;
  mChange: TAtlasCaptionChange;
begin
  mHistory := Default(TAtlasCaptionHistory);
  mChange := Default(TAtlasCaptionChange);
  mChange.FormFile := 'Unit1.dfm';
  mChange.Component := 'Button1';
  mChange.OldText := 'OK';
  mHistory.Push(mChange);
  mChange.FormFile := 'Unit2.dfm';
  mChange.Component := 'Label1';
  mHistory.Push(mChange);
  Assert.AreEqual('Unit2.dfm', mHistory.LastFile);
  Assert.IsTrue(mHistory.Pop(mChange));
  Assert.AreEqual('Label1', mChange.Component);
  Assert.AreEqual('Unit1.dfm', mHistory.LastFile);
  Assert.IsTrue(mHistory.Pop(mChange));
  Assert.IsFalse(mHistory.Pop(mChange));
  Assert.AreEqual('', mHistory.LastFile);
end;

procedure TAtlasInlineCaptionTests.OrphanLabelGoesLast;
var
  mOrder: TArray<string>;
begin
  // FocusControl zeigt auf eine gelöschte Komponente, der Parent ist nicht in der Liste: ans Ende.
  mOrder := InlineCaptionLogic.Order([
    TAtlasCaptionStop.Create('lblVerwaist', 'pnlWeg', nil, 'edtFehlt', 1, 1),
    TAtlasCaptionStop.Create('btnOk', 'Form', [0], '', 100, 10),
    TAtlasCaptionStop.Create('btnAbbrechen', 'Form', [1], '', 100, 90)]);
  Assert.AreEqual('btnOk,btnAbbrechen,lblVerwaist', Joined(mOrder));
end;

procedure TAtlasInlineCaptionTests.LayoutForHosting;
var
  mLayout: IAtlasCaptionLayout;
  mRect: TRect;
begin
  mLayout := TAtlasCaptionLayout.Create;
  Assert.IsTrue(mLayout.IsColumn('Columns[0].Title.Caption'));
  Assert.IsFalse(mLayout.IsColumn('Text'));
  Assert.AreEqual(11 + 51, mLayout.ColumnLeft(TArray<Integer>.Create(50, 60), 11, 1, 1));
  mRect := mLayout.EditorBand(Rect(100, 100, 300, 200), TAtlasCaptionHolder.TabSheet, 20, 8);
  Assert.AreEqual(80, mRect.Top);
  mRect := mLayout.Fitted(Rect(100, 10, 175, 35), 120, True);
  Assert.AreEqual(55, mRect.Left, 'rechts verankert wächst nach links');
  Assert.IsTrue(mLayout.WithinDrag(Point(10, 10), Point(12, 12), 4, 4));
  Assert.IsFalse(mLayout.WithinDrag(Point(10, 10), Point(10, 20), 4, 4));
end;

procedure TAtlasInlineCaptionTests.CaptionForHosting;
var
  mCaption: IAtlasInlineCaption;
  mOrder: TArray<string>;
begin
  mCaption := TAtlasInlineCaption.Create;
  Assert.AreEqual('Text', mCaption.PropertyFor(['TEdit', 'TCustomEdit'], False, ''));
  Assert.AreEqual('Title', mCaption.PropertyFor(['TMyHeader'], True, 'TMyHeader=Title'));
  Assert.AreEqual('Columns[1].Title.Caption', mCaption.ColumnPath(1));
  Assert.AreEqual('TextHint', mCaption.Toggled('Text'));
  mOrder := mCaption.Order([TAtlasCaptionStop.Create('lblA', 'Form', nil, 'edtA', 10, 10),
    TAtlasCaptionStop.Create('edtA', 'Form', [0], '', 10, 80)]);
  Assert.AreEqual('lblA,edtA', Joined(mOrder));
  Assert.AreEqual('lblA', mCaption.Next(mOrder, 'edtA', False), 'wieder vorn');
  Assert.AreEqual(1, mCaption.ColumnAt(76, [64, 100], 11, 1));
  Assert.IsTrue(mCaption.CanBreak(True, 'x'));
  Assert.AreEqual(1, Integer(Length(mCaption.Duplicates(['&Name', '&Nummer'], 0))));
  Assert.AreEqual(216, mCaption.EditorWidth(120, 200, 16));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInlineCaptionTests);

end.
