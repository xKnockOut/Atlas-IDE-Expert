unit Atlas.IDE.Tracker.Issues.Hosting.FieldsPlace.Tests;

// Lage der Feldleiste im Reiter „Details“ (#2434): breit rechts daneben, schmal unter dem Kopf, auch nach dem
// Neuaufbau des Inhalts (TAtlasIssueLayout.Clear). Die Leiste selbst prüft
// Atlas.IDE.Tracker.Issues.Hosting.FieldsView.Tests.

interface

uses
  DUnitX.TestFramework,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Hosting.FieldsPlace,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Layout;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsPlaceTests = class
  private
    FHost: TForm;
    /// <summary>Steht für das Reiterblatt.</summary>
    FSheet: TPanel;
    FScroll: TScrollBox;
    FLayout: TAtlasIssueLayout;
    FPlace: TAtlasIssueFieldsPlace;
    /// <summary>Teile wie im Fenster: der Kopf, danach der Text.</summary>
    FHead: TPanel;
    FText: TPanel;
    /// <summary>Vom Kopf zum Text ohne Leiste dazwischen.</summary>
    FStep: Integer;
    /// <summary>Inhalt neu aufbauen und den Kopf nennen.</summary>
    procedure Rebuild;
    /// <summary>Breite des Reiterblatts ändern wie das Fenster; die Leiste hört selbst darauf.</summary>
    procedure ResizeTo(AWidth: Integer);
    /// <summary>ACount Felder zeigen.</summary>
    procedure ShowFields(ACount: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WideFromThreshold;
    [Test]
    procedure WideStandsBeside;
    [Test]
    procedure NarrowStandsUnderHead;
    /// <summary>Beim Vergrößern und Verkleinern wechselt dieselbe Leiste den Platz.</summary>
    [Test]
    procedure ChangesPlaceWithWidth;
    /// <summary>Ohne Felder und Hinweis, oder abgeschaltet, gehört der ganze Platz dem Inhalt.</summary>
    [Test]
    procedure NothingToShowTakesNoRoom;
    /// <summary>Der Inhalt entsteht nach jeder Antwort des Trackers neu; die Leiste bleibt und steht wieder unter dem
    /// neuen Kopf.</summary>
    [Test]
    procedure SurvivesRebuild;
    /// <summary>Ein freigegebener Kopf ist vergessen; ohne Kopf steht die Leiste oben.</summary>
    [Test]
    procedure WithoutHeadOnTop;
    [Test]
    procedure FillFollowsPlace;
    /// <summary>Das Mausrad über der Leiste blättert sie, wenn sie nicht ganz passt, sonst den Inhalt.</summary>
    [Test]
    procedure WheelScrollsWhatIsLong;
    /// <summary>OnChanged kommt, wenn die Leiste mit neuem Inhalt an ihrem Platz liegt, nicht bei neuer
    /// Größe.</summary>
    [Test]
    procedure ReportsNewContentWhenPlaced;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView;

type
  /// <summary>Zugriff auf Color jedes Steuerelements.</summary>
  TControlAccess = class(TControl);

const
  cWide = 800;
  cNarrow = 400;
  cHeight = 300;
  cPartHeight = 50;

{ TAtlasIssueFieldsPlaceTests }

procedure TAtlasIssueFieldsPlaceTests.Setup;
begin
  FHost := TForm.CreateNew(nil);
  FHost.SetBounds(0, 0, cWide, cHeight);
  FSheet := TPanel.Create(FHost);
  // Der Rand der VCL-Vorgabe nähme den Teilen darin Breite.
  FSheet.BevelOuter := bvNone;
  FSheet.SetBounds(0, 0, cWide, cHeight);
  FSheet.Parent := FHost;
  FScroll := TScrollBox.Create(FHost);
  FScroll.Parent := FSheet;
  FScroll.Align := alClient;
  FLayout := TAtlasIssueLayout.Create(FHost, FScroll, nil);
  FPlace := TAtlasIssueFieldsPlace.Create(FSheet, FScroll, FLayout.Stack);
  // Erst ein gezeigtes Fenster gibt allen Teilen eines: Ohne legt die VCL nichts ab und meldet keine neue Größe.
  FHost.Show;
  Rebuild;
  FStep := FText.Top - FHead.Top;
end;

procedure TAtlasIssueFieldsPlaceTests.TearDown;
begin
  FLayout.Free;
  FHost.Free;
end;

procedure TAtlasIssueFieldsPlaceTests.Rebuild;
begin
  FLayout.Clear;
  FHead := TPanel.Create(FHost);
  FHead.Height := cPartHeight;
  FLayout.Place(FHead);
  FText := TPanel.Create(FHost);
  FText.Height := cPartHeight;
  FLayout.Place(FText);
  FPlace.Head := FHead;
end;

procedure TAtlasIssueFieldsPlaceTests.ResizeTo(AWidth: Integer);
begin
  FSheet.Width := AWidth;
end;

procedure TAtlasIssueFieldsPlaceTests.ShowFields(ACount: Integer);
var
  mRows: TArray<TAtlasIssueFieldRow>;
  mIndex: Integer;
begin
  SetLength(mRows, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mRows[mIndex] := Default(TAtlasIssueFieldRow);
    mRows[mIndex].Id := IntToStr(mIndex);
    mRows[mIndex].Caption := 'Feld ' + IntToStr(mIndex);
    mRows[mIndex].Text := 'Wert';
  end;
  FPlace.Bar.ShowRows(mRows);
end;

procedure TAtlasIssueFieldsPlaceTests.WideFromThreshold;
begin
  Assert.IsFalse(TAtlasIssueFieldsPlace.IsWide(559, 560));
  Assert.IsTrue(TAtlasIssueFieldsPlace.IsWide(560, 560));
end;

procedure TAtlasIssueFieldsPlaceTests.WideStandsBeside;
begin
  ShowFields(3);
  Assert.IsTrue(FPlace.Shown);
  Assert.IsTrue(FPlace.Beside);
  Assert.AreSame(FPlace.Side, FPlace.Bar.Parent);
  Assert.AreEqual(TAtlasIssueFieldsPlace.cSideWidth, FPlace.Side.Width);
  Assert.AreEqual(cWide - TAtlasIssueFieldsPlace.cSideWidth, FPlace.Side.Left, 'ganz rechts');
  Assert.AreEqual(cWide - TAtlasIssueFieldsPlace.cSideWidth, FScroll.Width, 'der Inhalt bekommt den Rest');
  Assert.IsTrue(FPlace.Bar.Cells[1].Top > FPlace.Bar.Cells[0].Top, 'einspaltig');
  Assert.AreEqual(FStep, FText.Top - FHead.Top, 'im Inhalt keine Lücke');
end;

procedure TAtlasIssueFieldsPlaceTests.NarrowStandsUnderHead;
begin
  ResizeTo(cNarrow);
  ShowFields(3);
  Assert.IsTrue(FPlace.Shown);
  Assert.IsFalse(FPlace.Beside);
  Assert.IsFalse(FPlace.Side.Visible);
  Assert.AreEqual(cNarrow, FScroll.Width);
  Assert.IsTrue(FPlace.Bar.Top >= FHead.Top + FHead.Height, 'unter dem Kopf');
  Assert.IsTrue(FText.Top >= FPlace.Bar.Top + FPlace.Bar.Height, 'über dem Text');
  Assert.AreEqual(FPlace.Bar.Cells[0].Top, FPlace.Bar.Cells[1].Top, 'zweispaltig');
end;

procedure TAtlasIssueFieldsPlaceTests.ChangesPlaceWithWidth;
begin
  ShowFields(3);
  Assert.IsTrue(FPlace.Beside);
  ResizeTo(cNarrow);
  Assert.IsFalse(FPlace.Beside);
  Assert.AreSame(FLayout.Stack, FPlace.Bar.Parent);
  Assert.IsTrue(FText.Top >= FPlace.Bar.Top + FPlace.Bar.Height);
  ResizeTo(cWide);
  Assert.IsTrue(FPlace.Beside);
  Assert.AreSame(FPlace.Side, FPlace.Bar.Parent);
  Assert.AreEqual(FStep, FText.Top - FHead.Top, 'die Lücke schließt sich');
  Assert.AreEqual(Integer(3), Integer(Length(FPlace.Bar.Cells)), 'die Felder bleiben');
end;

procedure TAtlasIssueFieldsPlaceTests.NothingToShowTakesNoRoom;
begin
  Assert.IsFalse(FPlace.Shown);
  Assert.AreEqual(cWide, FScroll.Width);
  ShowFields(2);
  FPlace.Bar.ShowNote('');
  Assert.IsFalse(FPlace.Shown, 'geleert');
  Assert.AreEqual(cWide, FScroll.Width);
  FPlace.Bar.ShowNote('Felder werden geladen …');
  Assert.IsTrue(FPlace.Shown, 'auch ein Hinweis braucht Platz');
  FPlace.Enabled := False;
  Assert.IsFalse(FPlace.Shown);
  Assert.AreEqual(cWide, FScroll.Width);
  ResizeTo(cNarrow);
  Assert.IsFalse(FPlace.Shown);
  Assert.AreEqual(FStep, FText.Top - FHead.Top);
  FPlace.Enabled := True;
  Assert.IsTrue(FPlace.Shown);
end;

procedure TAtlasIssueFieldsPlaceTests.SurvivesRebuild;
begin
  ResizeTo(cNarrow);
  ShowFields(3);
  Rebuild;
  Assert.AreEqual(Integer(3), Integer(Length(FPlace.Bar.Cells)));
  Assert.AreSame(FLayout.Stack, FPlace.Bar.Parent);
  Assert.IsTrue(FPlace.Bar.Top >= FHead.Top + FHead.Height, 'unter dem neuen Kopf');
  Assert.IsTrue(FText.Top >= FPlace.Bar.Top + FPlace.Bar.Height, 'über dem neuen Text');
  ResizeTo(cWide);
  Rebuild;
  Assert.AreSame(FPlace.Side, FPlace.Bar.Parent, 'daneben ändert der Neuaufbau nichts');
end;

procedure TAtlasIssueFieldsPlaceTests.WithoutHeadOnTop;
begin
  ResizeTo(cNarrow);
  ShowFields(1);
  FLayout.Clear;
  Assert.IsNull(FPlace.Head);
  FPlace.Fit;
  Assert.IsTrue(FPlace.Shown);
  FText := TPanel.Create(FHost);
  FLayout.Place(FText);
  FPlace.Head := nil;
  Assert.IsTrue(FText.Top >= FPlace.Bar.Top + FPlace.Bar.Height);
end;

procedure TAtlasIssueFieldsPlaceTests.FillFollowsPlace;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.Dark;
  FPlace.ApplyColors(mColors);
  ShowFields(1);
  Assert.AreEqual(Integer(mColors.Gutter), Integer(TControlAccess(FPlace.Bar).Color), 'abgesetzte Fläche');
  Assert.AreEqual(Integer(mColors.Gutter), Integer(FPlace.Side.Color));
  ResizeTo(cNarrow);
  Assert.AreEqual(Integer(mColors.Surface), Integer(TControlAccess(FPlace.Bar).Color), 'im Inhalt');
end;

procedure TAtlasIssueFieldsPlaceTests.WheelScrollsWhatIsLong;
var
  mHandled: Boolean;
begin
  ShowFields(1);
  FText.Height := 2 * cHeight;
  FScroll.VertScrollBar.Position := 0;
  mHandled := False;
  FPlace.Side.OnMouseWheel(FPlace.Side, [], -120, TPoint.Create(0, 0), mHandled);
  Assert.IsTrue(mHandled);
  Assert.IsTrue(FScroll.VertScrollBar.Position > 0, 'die Leiste passt: der Inhalt');
  FScroll.VertScrollBar.Position := 0;
  ShowFields(40);
  FPlace.Side.OnMouseWheel(FPlace.Side, [], -120, TPoint.Create(0, 0), mHandled);
  Assert.AreEqual(0, FScroll.VertScrollBar.Position);
  Assert.IsTrue(FPlace.Side.VertScrollBar.Position > 0, 'die Leiste ist länger als das Fenster');
end;

procedure TAtlasIssueFieldsPlaceTests.ReportsNewContentWhenPlaced;
var
  mCalls, mTop: Integer;
begin
  mCalls := 0;
  mTop := 0;
  ResizeTo(cNarrow);
  FPlace.OnChanged :=
    procedure
    begin
      Inc(mCalls);
      mTop := FText.Top;
    end;
  ShowFields(3);
  Assert.AreEqual(1, mCalls);
  Assert.IsTrue(mTop >= FPlace.Bar.Top + FPlace.Bar.Height, 'der Text ist schon verschoben');
  FPlace.Bar.ShowNote('Felder werden geladen …');
  Assert.AreEqual(2, mCalls);
  ResizeTo(cWide);
  Rebuild;
  Assert.AreEqual(2, mCalls);
  FPlace.OnChanged := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsPlaceTests);

end.
