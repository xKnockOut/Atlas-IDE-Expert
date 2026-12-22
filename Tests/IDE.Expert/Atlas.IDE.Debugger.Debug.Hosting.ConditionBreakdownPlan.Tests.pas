unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPlan.Tests;

// Tests für die Lage des Fensters mit der zerlegten Bedingung (#3927): unter der Bedingung, ohne Platz darüber,
// Bildlauf bei vielen Zeilen, gekürzte Breiten.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPlan;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConditionPlanTests = class
  private
    /// <summary>Bedingung bei AX in den Pixelzeilen ATop bis ABottom auf einem Bildschirm mit 1000 x 800, Fenster mit
    /// ARows Zeilen zu 20 Pixeln und 22 Pixeln für Kopfzeile und Rahmen.</summary>
    function Placed(AX, ATop, ABottom, AWidth, ARows: Integer): string;
  public
    [Test]
    procedure StandsBelowTheCondition;
    [Test]
    procedure MovesLeftAtTheEdge;
    [Test]
    procedure WiderThanTheScreen;
    [Test]
    procedure StandsAboveWithoutRoomBelow;
    [Test]
    procedure ScrollsWhereMoreRoomIs;
    [Test]
    procedure HeadOnlyNeedsNoRows;
    [Test]
    procedure ScrollStaysWithinTheRows;
    [Test]
    procedure FitTakesFromTheFirstNamed;
    [Test]
    procedure FitLeavesRoomForLinks;
  end;

implementation

uses
  System.SysUtils,
  System.Types;

/// <summary>Zahlen aus AValues, mit Leerzeichen getrennt.</summary>
function Joined(const AValues: TArray<Integer>): string;
var
  mValue: Integer;
begin
  Result := '';
  for mValue in AValues do
  begin
    Result := Trim(Result + ' ' + IntToStr(mValue));
  end;
end;

{ TAtlasConditionPlanTests }

function TAtlasConditionPlanTests.Placed(AX, ATop, ABottom, AWidth, ARows: Integer): string;
var
  mRoom: TAtlasConditionRoom;
  mPlace: TAtlasConditionPlace;
begin
  mRoom.Area := TRect.Create(0, 0, 1000, 800);
  mRoom.Condition := TRect.Create(AX, ATop, AX + 50, ABottom);
  mRoom.Gap := 2;
  mRoom.Width := AWidth;
  mRoom.Frame := 22;
  mRoom.RowHeight := 20;
  mRoom.Rows := ARows;
  mPlace := TAtlasConditionPlan.Place(mRoom);
  Result := Format('%d,%d %dx%d Zeilen %d', [mPlace.Bounds.Left, mPlace.Bounds.Top, mPlace.Bounds.Width,
    mPlace.Bounds.Height, mPlace.Rows]);
end;

procedure TAtlasConditionPlanTests.StandsBelowTheCondition;
begin
  Assert.AreEqual('100,222 300x102 Zeilen 4', Placed(100, 180, 220, 300, 4));
end;

procedure TAtlasConditionPlanTests.MovesLeftAtTheEdge;
begin
  Assert.AreEqual('700,222 300x102 Zeilen 4', Placed(900, 200, 220, 300, 4));
end;

procedure TAtlasConditionPlanTests.WiderThanTheScreen;
begin
  Assert.AreEqual('0,222 1000x102 Zeilen 4', Placed(100, 200, 220, 3000, 4));
end;

procedure TAtlasConditionPlanTests.StandsAboveWithoutRoomBelow;
begin
  // Über der ersten Zeile, damit eine mehrzeilige Bedingung ganz zu lesen bleibt.
  Assert.AreEqual('100,596 300x102 Zeilen 4', Placed(100, 700, 760, 300, 4));
end;

procedure TAtlasConditionPlanTests.ScrollsWhereMoreRoomIs;
begin
  Assert.AreEqual('100,322 300x462 Zeilen 22', Placed(100, 300, 320, 300, 200), 'unten mehr Platz');
  Assert.AreEqual('100,16 300x582 Zeilen 28', Placed(100, 600, 620, 300, 200), 'oben mehr Platz');
end;

procedure TAtlasConditionPlanTests.HeadOnlyNeedsNoRows;
begin
  Assert.AreEqual('100,222 300x22 Zeilen 0', Placed(100, 200, 220, 300, 0));
end;

procedure TAtlasConditionPlanTests.ScrollStaysWithinTheRows;
begin
  Assert.AreEqual(3, TAtlasConditionPlan.Scrolled(0, 3, 20, 10));
  Assert.AreEqual(10, TAtlasConditionPlan.Scrolled(9, 3, 20, 10));
  Assert.AreEqual(0, TAtlasConditionPlan.Scrolled(2, -3, 20, 10));
  Assert.AreEqual(0, TAtlasConditionPlan.Scrolled(5, 0, 8, 10), 'alles sichtbar');
end;

procedure TAtlasConditionPlanTests.FitTakesFromTheFirstNamed;
begin
  Assert.AreEqual('10 60 20', Joined(TAtlasConditionPlan.Fit([10, 60, 20], 90, [1], 30)), 'passt');
  Assert.AreEqual('10 40 20', Joined(TAtlasConditionPlan.Fit([10, 60, 20], 70, [1, 2], 30)));
  Assert.AreEqual('10 15 15', Joined(TAtlasConditionPlan.Fit([10, 60, 20], 40, [1, 2], 15)),
    'erst die 1, dann die 2');
end;

procedure TAtlasConditionPlanTests.FitLeavesRoomForLinks;
begin
  Assert.AreEqual('10 30 20', Joined(TAtlasConditionPlan.Fit([10, 60, 20], 40, [1], 30)), 'nie unter 30');
  Assert.AreEqual('10 12 20', Joined(TAtlasConditionPlan.Fit([10, 12, 20], 20, [1], 30)), 'kurzer Text bleibt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionPlanTests);

end.
