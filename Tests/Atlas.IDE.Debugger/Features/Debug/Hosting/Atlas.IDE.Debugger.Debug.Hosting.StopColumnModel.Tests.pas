unit Atlas.IDE.Debugger.Debug.Hosting.StopColumnModel.Tests;

// Tests für die Entscheidungen der Spalte im Rand bei angehaltenem Programm (#851, #871, #1967): Spalte, Lesen
// des Texts, Zeile unter der Maus, Tooltip und ▶; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugStopColumnFlowTests = class
  public
    [Test]
    procedure ColumnAndReadTiming;
    [Test]
    procedure RowStillThereAndHover;
    [Test]
    procedure LineAtOnlyWhereStillVisible;
    [Test]
    procedure WithRowReplacesSameLine;
    [Test]
    procedure TipAfterDelay;
    [Test]
    procedure ArrowCenteredWithMinimum;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Hosting.StopColumnModel,
  Atlas.Tests.DebugLogic;

function Row(const AFileName: string; ALine, ATopRow: Integer): TAtlasDebugStopRow;
begin
  Result := Default(TAtlasDebugStopRow);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.TopRow := ATopRow;
end;

{ TAtlasDebugStopColumnFlowTests }

procedure TAtlasDebugStopColumnFlowTests.ColumnAndReadTiming;
begin
  Assert.IsTrue(TAtlasDebugStopColumnFlow.NeedsColumn(-1, 16, 16));
  Assert.IsTrue(TAtlasDebugStopColumnFlow.NeedsColumn(2, 16, 20));
  Assert.IsFalse(TAtlasDebugStopColumnFlow.NeedsColumn(2, 16, 16));
  Assert.IsTrue(TAtlasDebugStopColumnFlow.ReadDue(False, 100, 90, 500));
  Assert.IsFalse(TAtlasDebugStopColumnFlow.ReadDue(True, 100, 90, 500));
  Assert.IsTrue(TAtlasDebugStopColumnFlow.ReadDue(True, 600, 100, 500));
end;

procedure TAtlasDebugStopColumnFlowTests.RowStillThereAndHover;
begin
  Assert.IsTrue(TAtlasDebugStopColumnFlow.StillThere(Row('Kunden.pas', 4, 10), 'KUNDEN.PAS', 10));
  Assert.IsFalse(TAtlasDebugStopColumnFlow.StillThere(Row('Kunden.pas', 4, 10), 'Kunden.pas', 11));
  Assert.IsFalse(TAtlasDebugStopColumnFlow.StillThere(Row('Kunden.pas', 4, 10), 'Lager.pas', 10));
  Assert.IsTrue(TAtlasDebugStopColumnFlow.SameHover(True, Row('Kunden.pas', 4, 10), Row('kunden.pas', 4, 12)));
  Assert.IsFalse(TAtlasDebugStopColumnFlow.SameHover(False, Row('Kunden.pas', 4, 10), Row('Kunden.pas', 4, 10)));
  Assert.IsFalse(TAtlasDebugStopColumnFlow.SameHover(True, Row('Kunden.pas', 4, 10), Row('Kunden.pas', 5, 10)));
end;

procedure TAtlasDebugStopColumnFlowTests.LineAtOnlyWhereStillVisible;
var
  mRows: TArray<TAtlasDebugStopRow>;
begin
  SetLength(mRows, 2);
  mRows[0] := Row('Kunden.pas', 9, 1);
  mRows[0].Rect := TRect.Create(200, 160, 300, 176);
  // Nach dem Bildlauf um fünf Zeilen gezeichnet, an derselben Stelle wie vorher Zeile 9.
  mRows[1] := Row('Kunden.pas', 14, 6);
  mRows[1].Rect := TRect.Create(200, 160, 260, 176);
  Assert.AreEqual(9, TAtlasDebugStopColumnFlow.LineAt(mRows, Point(280, 165), 'KUNDEN.PAS', 1));
  Assert.AreEqual(14, TAtlasDebugStopColumnFlow.LineAt(mRows, Point(210, 165), 'Kunden.pas', 6));
  Assert.AreEqual(-1, TAtlasDebugStopColumnFlow.LineAt(mRows, Point(280, 165), 'Kunden.pas', 6), 'weggerollt');
  Assert.AreEqual(-1, TAtlasDebugStopColumnFlow.LineAt(mRows, Point(280, 165), 'Lager.pas', 1), 'andere Datei');
  Assert.AreEqual(-1, TAtlasDebugStopColumnFlow.LineAt(mRows, Point(400, 165), 'Kunden.pas', 1), 'daneben');
  Assert.AreEqual(-1, TAtlasDebugStopColumnFlow.LineAt(nil, Point(0, 0), 'Kunden.pas', 1));
end;

procedure TAtlasDebugStopColumnFlowTests.WithRowReplacesSameLine;
var
  mRows: TArray<TAtlasDebugStopRow>;
begin
  mRows := TAtlasDebugStopColumnFlow.WithRow(nil, Row('Kunden.pas', 9, 1));
  mRows := TAtlasDebugStopColumnFlow.WithRow(mRows, Row('Kunden.pas', 14, 1));
  Assert.AreEqual(2, Integer(Length(mRows)));
  mRows := TAtlasDebugStopColumnFlow.WithRow(mRows, Row('Kunden.pas', 9, 6));
  Assert.AreEqual(2, Integer(Length(mRows)), 'dieselbe Zeile nur einmal');
  Assert.AreEqual(14, mRows[0].Line);
  Assert.AreEqual(6, mRows[1].TopRow);
end;

procedure TAtlasDebugStopColumnFlowTests.TipAfterDelay;
begin
  Assert.IsFalse(TAtlasDebugStopColumnFlow.TipDue(False, 1399, 1000, 400));
  Assert.IsTrue(TAtlasDebugStopColumnFlow.TipDue(False, 1400, 1000, 400));
  Assert.IsFalse(TAtlasDebugStopColumnFlow.TipDue(True, 5000, 1000, 400));
end;

procedure TAtlasDebugStopColumnFlowTests.ArrowCenteredWithMinimum;
var
  mPoints: TArray<TPoint>;
begin
  mPoints := TAtlasDebugStopColumnFlow.Arrow(TRect.Create(0, 0, 20, 14), 6, 4);
  // Kante 14 - 4 = 10, mittig in 20 x 14.
  Assert.AreEqual(3, Integer(Length(mPoints)));
  Assert.AreEqual(5, mPoints[0].X);
  Assert.AreEqual(2, mPoints[0].Y);
  Assert.AreEqual(14, mPoints[1].X);
  Assert.AreEqual(7, mPoints[1].Y);
  Assert.AreEqual(11, mPoints[2].Y);
  // Zu kleine Zelle: Mindestgröße.
  mPoints := TAtlasDebugStopColumnFlow.Arrow(TRect.Create(0, 0, 8, 8), 6, 4);
  Assert.AreEqual(1, mPoints[0].X);
  Assert.AreEqual(6, mPoints[2].Y);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugStopColumnFlowTests);

end.
