/// <summary>Anordnung im Fenster „Atlas-Vergleich“ (#2055): nebeneinander, untereinander, nur Zeilen.</summary>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Arrange.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Arrange;

type
  /// <summary>TAtlasUnitCompareArrange mit einer Fläche in einem Formular, das nicht gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitCompareArrangeTests = class
  private
    FForm: TForm;
    FBody: TPanel;
    FTree: TTreeView;
    FSide: TPanel;
    FArrange: TAtlasUnitCompareArrange;
    /// <summary>Fläche auf AWidth × AHeight setzen und anpassen.</summary>
    procedure Fit(AWidth, AHeight: Integer; ALinesOnly: Boolean);
  public
    /// <summary>Fläche mit Baum und Zeilenvergleich.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ab 560 Pixeln bei 96 dpi nebeneinander, nur Zeilen geht vor.</summary>
    [Test]
    procedure LayoutByWidth;
    /// <summary>Breit: Baum links mit 40 %, der Zeilenvergleich nimmt den Rest.</summary>
    [Test]
    procedure BesideSharesWidth;
    /// <summary>Schmal: Zeilenvergleich unter dem Baum; wird es niedrig, gibt er zuerst ab.</summary>
    [Test]
    procedure BelowSharesHeight;
    /// <summary>Gilt nur der Zeilenvergleich, sind Baum und Teiler weg, und danach wieder da.</summary>
    [Test]
    procedure LinesOnlyTakesAll;
    /// <summary>Gezogene Größen gelten weiter, auch nach einem Wechsel der Anordnung.</summary>
    [Test]
    procedure DraggedSizeStays;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls;

{ TAtlasUnitCompareArrangeTests }

procedure TAtlasUnitCompareArrangeTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 900;
  FForm.Height := 700;
  FBody := TPanel.Create(FForm);
  FBody.BevelOuter := bvNone;
  FBody.Parent := FForm;
  FTree := TTreeView.Create(FForm);
  FTree.Parent := FBody;
  FSide := TPanel.Create(FForm);
  FSide.Parent := FBody;
  // Die VCL ordnet nur Flächen mit Fenster an.
  FBody.HandleNeeded;
  FArrange := TAtlasUnitCompareArrange.Create(FBody, FTree, FSide);
end;

procedure TAtlasUnitCompareArrangeTests.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TAtlasUnitCompareArrangeTests.Fit(AWidth, AHeight: Integer; ALinesOnly: Boolean);
begin
  FBody.SetBounds(0, 0, AWidth, AHeight);
  FArrange.Fit(ALinesOnly);
end;

procedure TAtlasUnitCompareArrangeTests.LayoutByWidth;
begin
  Assert.AreEqual<TAtlasCompareLayout>(TAtlasCompareLayout.Below, TAtlasUnitCompareArrange.LayoutFor(559, False));
  Assert.AreEqual<TAtlasCompareLayout>(TAtlasCompareLayout.Beside, TAtlasUnitCompareArrange.LayoutFor(560, False));
  Assert.AreEqual<TAtlasCompareLayout>(TAtlasCompareLayout.LinesOnly, TAtlasUnitCompareArrange.LayoutFor(560, True));
end;

procedure TAtlasUnitCompareArrangeTests.BesideSharesWidth;
begin
  Fit(800, 400, False);
  Assert.AreEqual(320, FTree.Width);
  Assert.AreEqual(400, FTree.Height);
  Assert.AreEqual(320, FArrange.Splitter.Left);
  Assert.AreEqual(324, FSide.Left);
  Assert.AreEqual(476, FSide.Width);
end;

procedure TAtlasUnitCompareArrangeTests.BelowSharesHeight;
begin
  Fit(400, 500, False);
  Assert.AreEqual(400, FTree.Width);
  Assert.AreEqual(150, FSide.Height);
  Assert.AreEqual(350, FSide.Top);
  Assert.AreEqual(346, FArrange.Splitter.Top);
  Assert.AreEqual(346, FTree.Height);
  Fit(400, 200, False);
  Assert.AreEqual(100, FTree.Height);
  Assert.AreEqual(96, FSide.Height);
  Fit(400, 150, False);
  Assert.AreEqual(55, FSide.Height, 'reicht es für beide nicht, teilen sie im Verhältnis');
end;

procedure TAtlasUnitCompareArrangeTests.LinesOnlyTakesAll;
begin
  Fit(800, 400, False);
  Fit(800, 400, True);
  Assert.IsFalse(FTree.Visible);
  Assert.IsFalse(FArrange.Splitter.Visible);
  Assert.AreEqual(0, FSide.Left);
  Assert.AreEqual(800, FSide.Width);
  Fit(800, 400, False);
  Assert.IsTrue(FTree.Visible);
  Assert.AreEqual(320, FTree.Width);
  Assert.AreEqual(324, FSide.Left);
end;

procedure TAtlasUnitCompareArrangeTests.DraggedSizeStays;
begin
  Fit(800, 400, False);
  FTree.Width := 250;
  FArrange.Splitter.OnMoved(FArrange.Splitter);
  Fit(400, 500, False);
  FSide.Height := 200;
  FArrange.Splitter.OnMoved(FArrange.Splitter);
  Fit(900, 400, False);
  Assert.AreEqual(250, FTree.Width);
  Fit(400, 600, False);
  Assert.AreEqual(200, FSide.Height);
  FArrange.Scale(3, 2);
  Fit(400, 600, False);
  Assert.AreEqual(300, FSide.Height);
end;

end.
