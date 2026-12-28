/// <summary>Aufbau des Reiters „Stabilität“ (#4016): Reihenfolge der Zeilen, auch wenn die Meldungszeile kommt und
/// geht, Leertext statt Balken und Tabellen, Höhen bei knappem und reichlichem Platz, gezogene Höhe, Rollen unter der
/// Mindestgröße.</summary>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityPanes.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPanes;

type
  [TestFixture]
  TAtlasStabilityPanesTests = class
  private
    FForm: TForm;
    FPanes: TAtlasStabilityPanes;
    FLowest: Integer;
    /// <summary>Zeigt den Reiter in einem Fenster mit dieser Innengröße (96 dpi).</summary>
    procedure Resize(AWidth, AHeight: Integer);
    /// <summary>Meldungszeile mit AText.</summary>
    procedure Note(const AText: string);
    /// <summary>Merkt sich die kleinste Höhe des Inhalts.</summary>
    procedure BodyResize(Sender: TObject);
    /// <summary>Prüft, dass jede sichtbare Zeile unter der vorigen beginnt.</summary>
    procedure CheckOrder(const AWhat: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RowsKeepTheirOrderWhenTheNoteAppears;
    [Test]
    procedure EmptyTextReplacesBarsAndTables;
    [Test]
    procedure LowWindowKeepsTheMinimumHeights;
    [Test]
    procedure SmallestTabWithNoteKeepsTheMinimumHeights;
    [Test]
    procedure ArrangingAgainKeepsTheScrollPosition;
    [Test]
    procedure WiderWindowGivesTheHeightBack;
    [Test]
    procedure DraggedHeightReturnsWithTheSpace;
    [Test]
    procedure TooSmallAWindowScrolls;
    [Test]
    procedure TabGoesFromTheButtonsToTheEvents;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.Plugin.Style.Signal,
  Atlas.Plugin.Diagnostics.StabilityLayout,
  Atlas.Plugin.Diagnostics.StabilityModel,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter;

{ TAtlasStabilityPanesTests }

procedure TAtlasStabilityPanesTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FPanes := TAtlasStabilityPanes.Create(FForm);
  FPanes.Parent := FForm;
  FPanes.Align := alClient;
  FPanes.ShowEmpty(False, '');
  FForm.Show;
end;

procedure TAtlasStabilityPanesTests.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TAtlasStabilityPanesTests.Resize(AWidth, AHeight: Integer);
begin
  FForm.ClientWidth := FForm.ScaleValue(AWidth);
  FForm.ClientHeight := FForm.ScaleValue(AHeight);
  Application.ProcessMessages;
end;

procedure TAtlasStabilityPanesTests.Note(const AText: string);
var
  mNote: TAtlasStabilityNote;
begin
  mNote.Text := AText;
  mNote.Kind := TAtlasSignalKind.Info;
  FPanes.ShowNote(mNote);
end;

procedure TAtlasStabilityPanesTests.BodyResize(Sender: TObject);
begin
  if FPanes.Body.Height < FLowest then
  begin
    FLowest := FPanes.Body.Height;
  end;
end;

procedure TAtlasStabilityPanesTests.CheckOrder(const AWhat: string);
var
  mBottom: Integer;
  mParts: TAtlasStabilityParts;
  mRow: TControl;
begin
  mBottom := 0;
  mParts := FPanes.Parts;
  for mRow in TArray<TControl>.Create(mParts.Commands, mParts.Filter, mParts.Note, mParts.Bars, mParts.VersionsTitle,
    mParts.Versions, mParts.Status, mParts.Keys) do
  begin
    if mRow.Visible then
    begin
      Assert.IsTrue(mRow.Top >= mBottom, AWhat + ': ' + mRow.ClassName);
      mBottom := mRow.Top + mRow.Height;
    end;
  end;
end;

procedure TAtlasStabilityPanesTests.RowsKeepTheirOrderWhenTheNoteAppears;
begin
  Resize(600, 600);
  CheckOrder('ohne Meldung');
  Note('Die Aufzeichnung ist aus.');
  Assert.IsTrue(FPanes.Parts.Note.Visible);
  CheckOrder('mit Meldung');
  Note('');
  Resize(320, 600);
  Note('kopiert');
  CheckOrder('schmal, Meldung wieder da');
end;

procedure TAtlasStabilityPanesTests.EmptyTextReplacesBarsAndTables;
begin
  Resize(600, 600);
  FPanes.ShowEmpty(True, 'Noch keine Ereignisse.');
  Assert.IsTrue(FPanes.Parts.Empty.Visible);
  Assert.AreEqual('Noch keine Ereignisse.', FPanes.Parts.Empty.Caption);
  Assert.IsFalse(FPanes.Parts.Bars.Visible or FPanes.Parts.Versions.Visible or FPanes.Lower.Visible);
  Assert.IsTrue(FPanes.Parts.Commands.Visible and FPanes.Parts.Filter.Visible, 'Befehle und Filter bleiben');
  FPanes.ShowEmpty(False, '');
  Assert.IsFalse(FPanes.Parts.Empty.Visible);
  Assert.IsTrue(FPanes.Parts.Bars.Visible and FPanes.Parts.Versions.Visible and FPanes.Lower.Visible);
  CheckOrder('wieder gefüllt');
  Assert.IsTrue(FPanes.Parts.Splitter.Top + FPanes.Parts.Splitter.Height <= FPanes.Lower.Top, 'Teiler darüber');
end;

procedure TAtlasStabilityPanesTests.LowWindowKeepsTheMinimumHeights;
begin
  Resize(600, 900);
  Assert.AreEqual(FPanes.ScaleValue(TAtlasStabilityLayout.cBars), FPanes.Parts.Bars.Height, 'viel Platz');
  Resize(600, TAtlasStabilityLayout.cMinHeight);
  Assert.IsTrue(FPanes.Parts.Bars.Height >= FPanes.ScaleValue(TAtlasStabilityLayout.cMinBars));
  Assert.IsTrue(FPanes.Lower.Height >= FPanes.ScaleValue(TAtlasStabilityLayout.cMinEvents));
  Assert.IsTrue(FPanes.Parts.Versions.Height > 0, 'die Tabelle je Version bleibt zu sehen');
end;

procedure TAtlasStabilityPanesTests.SmallestTabWithNoteKeepsTheMinimumHeights;
begin
  // Befehle, Filter und Tastenzeile sind umgebrochen, dazu die Meldungszeile: 380 Pixel reichen nicht mehr.
  Resize(TAtlasStabilityLayout.cMinWidth, TAtlasStabilityLayout.cMinHeight);
  Note('Die Aufzeichnung ist aus.');
  CheckOrder('kleinste Größe');
  Assert.IsTrue(FPanes.Parts.Versions.Height >= FPanes.ScaleValue(TAtlasStabilityLayout.cMinVersions),
    'Tabelle je Version: ' + IntToStr(FPanes.Parts.Versions.Height));
  Assert.IsTrue(FPanes.Parts.Bars.Height >= FPanes.ScaleValue(TAtlasStabilityLayout.cMinBars));
  Assert.IsTrue(FPanes.Lower.Height >= FPanes.ScaleValue(TAtlasStabilityLayout.cMinEvents));
  Assert.IsTrue(FPanes.Lower.Top + FPanes.Lower.Height <= FPanes.Body.Height, 'nichts ragt über den Inhalt');
end;

procedure TAtlasStabilityPanesTests.ArrangingAgainKeepsTheScrollPosition;
begin
  Resize(TAtlasStabilityLayout.cMinWidth, TAtlasStabilityLayout.cMinHeight);
  Note('Die Aufzeichnung ist aus.');
  FLowest := FPanes.Body.Height;
  FPanes.Body.OnResize := BodyResize;
  FPanes.Arrange;
  // Würde der Inhalt zwischendurch niedriger, setzte die VCL den Bildlauf zurück.
  Assert.AreEqual(FPanes.Body.Height, FLowest);
  Assert.IsTrue(FLowest > FPanes.ScaleValue(TAtlasStabilityLayout.cMinHeight), 'der Inhalt rollt');
end;

procedure TAtlasStabilityPanesTests.WiderWindowGivesTheHeightBack;
begin
  Resize(TAtlasStabilityLayout.cMinWidth, TAtlasStabilityLayout.cMinHeight);
  Note('Die Aufzeichnung ist aus.');
  Resize(800, TAtlasStabilityLayout.cMinHeight);
  Assert.AreEqual(FPanes.ScaleValue(TAtlasStabilityLayout.cMinHeight), FPanes.Body.Height, 'nichts bricht mehr um');
  Assert.IsFalse(FPanes.VertScrollBar.IsScrollBarVisible);
end;

procedure TAtlasStabilityPanesTests.DraggedHeightReturnsWithTheSpace;
var
  mDragged: Integer;
begin
  Resize(600, 900);
  mDragged := FPanes.ScaleValue(300);
  FPanes.Lower.Height := mDragged;
  FPanes.Parts.Splitter.OnMoved(FPanes.Parts.Splitter);
  Assert.AreEqual(mDragged, FPanes.Lower.Height);
  Resize(600, 450);
  Assert.IsTrue(FPanes.Lower.Height < mDragged, 'knapp: gibt Höhe ab');
  Resize(600, 900);
  Assert.AreEqual(mDragged, FPanes.Lower.Height, 'wieder Platz: gezogene Höhe');
end;

procedure TAtlasStabilityPanesTests.TooSmallAWindowScrolls;
begin
  Resize(600, 600);
  Assert.AreEqual(FPanes.ClientWidth, FPanes.Body.Width);
  Assert.AreEqual(FPanes.ClientHeight, FPanes.Body.Height);
  Assert.IsFalse(FPanes.VertScrollBar.IsScrollBarVisible);
  Resize(600, 200);
  Assert.AreEqual(FPanes.ScaleValue(TAtlasStabilityLayout.cMinHeight), FPanes.Body.Height);
  Assert.IsTrue(FPanes.VertScrollBar.IsScrollBarVisible, 'rollt senkrecht');
  Assert.IsFalse(FPanes.HorzScrollBar.IsScrollBarVisible, 'breit genug');
end;

/// <summary>Prüft, dass die Tabulatortaste AControls, alle im selben Parent, in dieser Folge erreicht.</summary>
procedure CheckTabOrder(const AControls: TArray<TWinControl>);
var
  mIndex: Integer;
begin
  for mIndex := 1 to High(AControls) do
  begin
    Assert.IsTrue(AControls[mIndex].TabOrder > AControls[mIndex - 1].TabOrder,
      Format('%d: %s', [mIndex, AControls[mIndex].ClassName]));
  end;
end;

procedure TAtlasStabilityPanesTests.TabGoesFromTheButtonsToTheEvents;
var
  mBar: TAtlasStabilityFilterBar;
  mParts: TAtlasStabilityParts;
begin
  mParts := FPanes.Parts;
  mBar := mParts.Filter;
  CheckTabOrder(TArray<TWinControl>.Create(mParts.Commands.Parent, FPanes.Lower));
  CheckTabOrder(TArray<TWinControl>.Create(mParts.Commands, mParts.Filter, mParts.Versions));
  CheckTabOrder(TArray<TWinControl>.Create(mParts.CopyReport, mParts.ClearBook));
  CheckTabOrder(TArray<TWinControl>.Create(mBar.Boxes[TAtlasStabilityChoice.Period],
    mBar.Boxes[TAtlasStabilityChoice.Version], mBar.Boxes[TAtlasStabilityChoice.Kind]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityPanesTests);

end.
