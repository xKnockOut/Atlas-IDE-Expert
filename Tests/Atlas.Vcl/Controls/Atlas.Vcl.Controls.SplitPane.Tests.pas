unit Atlas.Vcl.Controls.SplitPane.Tests;

// Ziehleiste: Lage neben dem Nachbarn je Ausrichtung, und angelegt landet sie zwischen Nachbar und Rest, auch bei
// alBottom über einem zweiten unten ausgerichteten Teil (Falle aus dem Testexplorer).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSplitPaneTests = class
  public
    [Test]
    procedure PositionBesideNeighbor;
    [Test]
    procedure PlaceBetweenDetailsAndRest;
    [Test]
    procedure PlaceScalesSizes;
    /// <summary>Auch waagerecht hat der Teiler die verlangte Dicke.</summary>
    [Test]
    procedure PlaceKeepsTheHeight;
    /// <summary>Der Nebenbereich gibt zuerst nach, der Hauptinhalt behält seine Mindestgröße.</summary>
    [Test]
    procedure SideSizeYieldsFirst;
  end;

implementation

uses
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Vcl.Controls.SplitPane;

{ TAtlasSplitPaneTests }

procedure TAtlasSplitPaneTests.PositionBesideNeighbor;
var
  mNeighbor: TRect;
begin
  mNeighbor := TRect.Create(10, 20, 110, 220);
  Assert.AreEqual(111, TAtlasSplitPane.Position(alLeft, mNeighbor, 3).X);
  Assert.AreEqual(6, TAtlasSplitPane.Position(alRight, mNeighbor, 3).X);
  Assert.AreEqual(221, TAtlasSplitPane.Position(alTop, mNeighbor, 3).Y);
  Assert.AreEqual(16, TAtlasSplitPane.Position(alBottom, mNeighbor, 3).Y);
end;

procedure TAtlasSplitPaneTests.PlaceBetweenDetailsAndRest;
var
  mForm: TForm;
  mHint, mDetails, mRest: TPanel;
  mSplitter: TSplitter;
begin
  mForm := TForm.CreateNew(nil);
  try
    mForm.HandleNeeded;
    mForm.ClientHeight := 400;
    // Ganz unten ein Hinweis, darüber die Einzelheiten, der Rest füllt.
    mHint := TPanel.Create(mForm);
    mHint.Height := 20;
    mHint.Top := 1000;
    mHint.Align := alBottom;
    mHint.Parent := mForm;
    mDetails := TPanel.Create(mForm);
    mDetails.Height := 100;
    mDetails.Top := mHint.Top - 101;
    mDetails.Align := alBottom;
    mDetails.Parent := mForm;
    mRest := TPanel.Create(mForm);
    mRest.Align := alClient;
    mRest.Parent := mForm;
    mSplitter := TAtlasSplitPane.Place(mForm, mForm, mDetails, alBottom, 50);
    Assert.IsTrue(mSplitter.Parent = mForm);
    Assert.AreEqual(mDetails.Top, mSplitter.Top + mSplitter.Height, 'Teiler direkt über den Einzelheiten');
    Assert.AreEqual(mDetails.Top + mDetails.Height, mHint.Top, 'Hinweis bleibt ganz unten');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasSplitPaneTests.PlaceScalesSizes;
var
  mForm: TForm;
  mTree: TPanel;
  mSplitter: TSplitter;
begin
  mForm := TForm.CreateNew(nil);
  try
    mTree := TPanel.Create(mForm);
    mTree.Width := 120;
    mTree.Align := alLeft;
    mTree.Parent := mForm;
    mSplitter := TAtlasSplitPane.Place(mForm, mForm, mTree, alLeft, 80, 5);
    Assert.AreEqual(mForm.ScaleValue(5), mSplitter.Width);
    Assert.AreEqual(mForm.ScaleValue(80), Integer(mSplitter.MinSize));
    Assert.IsTrue(mSplitter.Align = alLeft);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasSplitPaneTests.PlaceKeepsTheHeight;
var
  mForm: TForm;
  mDetails: TPanel;
begin
  mForm := TForm.CreateNew(nil);
  try
    mDetails := TPanel.Create(mForm);
    mDetails.Height := 120;
    mDetails.Align := alBottom;
    mDetails.Parent := mForm;
    Assert.AreEqual(mForm.ScaleValue(7), TAtlasSplitPane.Place(mForm, mForm, mDetails, alBottom, 80, 7).Height);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasSplitPaneTests.SideSizeYieldsFirst;
begin
  Assert.AreEqual(120, TAtlasSplitPane.SideSize(500, 120, 100, 60));
  Assert.AreEqual(80, TAtlasSplitPane.SideSize(180, 120, 100, 60));
  Assert.AreEqual(60, TAtlasSplitPane.SideSize(500, 10, 100, 60), 'nie unter dem Mindestmaß, solange Platz ist');
  Assert.AreEqual(30, TAtlasSplitPane.SideSize(80, 120, 100, 60), 'zu wenig für beide: im Verhältnis');
  Assert.AreEqual(0, TAtlasSplitPane.SideSize(0, 120, 100, 60));
  Assert.AreEqual(0, TAtlasSplitPane.SideSize(-5, 120, 100, 60));
end;

end.
