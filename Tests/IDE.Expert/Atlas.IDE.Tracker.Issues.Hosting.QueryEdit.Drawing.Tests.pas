/// <summary>Tests der Lage von Zeichen und Fehlerstellen im Eingabefeld für Abfragen (#2438).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Drawing.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.StdCtrls;

type
  /// <summary>Stellen im Text und ihre Flächen im Feld, mit der Schrift des Fensters.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryEditDrawingTests = class
  private
    /// <summary>Formular des Felds.</summary>
    FForm: TForm;
    /// <summary>Feld mit „Status: Offn“.</summary>
    FEdit: TEdit;
  public
    /// <summary>Feld ohne Fenster anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Formular freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Stellen liegen nebeneinander in der Reihenfolge des Textes.</summary>
    [Test]
    procedure PlacesFollowTheText;
    /// <summary>Die Mitte einer Stelle führt zu ihren Zeichen zurück.</summary>
    [Test]
    procedure CharactersAreFoundAgain;
    /// <summary>Die Liste beginnt am Zeichen, hinter dem Text am rechten Rand des letzten.</summary>
    [Test]
    procedure CaretStandsAlsoBehindTheText;
    /// <summary>Ohne Fenster gibt es keine Fläche, und nichts wird gezeichnet.</summary>
    [Test]
    procedure WithoutWindowNothingIsDrawn;
    /// <summary>Zeichnen gelingt auch für Stellen am Ende und außerhalb des Textes.</summary>
    [Test]
    procedure DrawingStandsPlacesOutside;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Drawing;

const
  /// <summary>Breite des Felds.</summary>
  cWidth = 300;

{ TAtlasQueryEditDrawingTests }

procedure TAtlasQueryEditDrawingTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FEdit := TEdit.Create(FForm);
  FEdit.Parent := FForm;
  FEdit.Width := cWidth;
  FEdit.Text := 'Status: Offn';
end;

procedure TAtlasQueryEditDrawingTests.TearDown;
begin
  FEdit := nil;
  FForm.Free;
  FForm := nil;
end;

procedure TAtlasQueryEditDrawingTests.PlacesFollowTheText;
var
  mFirst, mSecond: TRect;
begin
  FEdit.HandleNeeded;
  mFirst := TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(0, 6));
  mSecond := TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(8, 4));
  Assert.IsTrue(mFirst.Left < mFirst.Right, 'erste Stelle');
  Assert.IsTrue(mFirst.Right < mSecond.Left, 'Lücke');
  Assert.IsTrue(mSecond.Left < mSecond.Right, 'letztes Wort');
  Assert.IsTrue(mSecond.Bottom <= FEdit.ClientHeight, 'im Feld');
end;

procedure TAtlasQueryEditDrawingTests.CharactersAreFoundAgain;
var
  mRect: TRect;
  mIndex: Integer;
begin
  FEdit.HandleNeeded;
  mRect := TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(8, 4));
  mIndex := TAtlasQueryEditDrawing.CharAt(FEdit, mRect.CenterPoint);
  Assert.IsTrue((mIndex >= 8) and (mIndex < 12));
end;

procedure TAtlasQueryEditDrawingTests.CaretStandsAlsoBehindTheText;
begin
  Assert.AreEqual(0, TAtlasQueryEditDrawing.CaretLeft(FEdit, 8), 'ohne Fenster');
  FEdit.HandleNeeded;
  Assert.AreEqual(TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(8, 1)).Left,
    TAtlasQueryEditDrawing.CaretLeft(FEdit, 8));
  Assert.AreEqual(TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(8, 4)).Right,
    TAtlasQueryEditDrawing.CaretLeft(FEdit, 12), 'hinter dem Text');
end;

procedure TAtlasQueryEditDrawingTests.WithoutWindowNothingIsDrawn;
begin
  Assert.AreEqual(0, TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(8, 4)).Right);
  Assert.AreEqual(-1, TAtlasQueryEditDrawing.CharAt(FEdit, Point(1, 1)));
  TAtlasQueryEditDrawing.DrawErrors(FEdit, [TAtlasQueryRange.Create(8, 4)]);
  Assert.IsFalse(FEdit.HandleAllocated, 'kein Fenster angelegt');
end;

procedure TAtlasQueryEditDrawingTests.DrawingStandsPlacesOutside;
begin
  FEdit.HandleNeeded;
  TAtlasQueryEditDrawing.DrawErrors(FEdit, [TAtlasQueryRange.Create(8, 4), TAtlasQueryRange.Create(90, 2)]);
  Assert.AreEqual(0, TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(90, 2)).Right);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryEditDrawingTests);

end.
