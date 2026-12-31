unit Atlas.IDE.Editor.Wheel.Internals.Steps.Tests;

// Mausrad im Editor (#3412): welche Drehung Atlas übernimmt, Schritte je Raste mit Bruchteilen feiner Räder und die
// Grenzen der Ansicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasWheelStepsTests = class
  public
    [Test]
    procedure ShiftWheelScrollsHorizontally;
    [Test]
    procedure HorizontalOffLeavesWheelToIde;
    [Test]
    procedure CtrlAndAltStayWithTheIde;
    [Test]
    procedure DraggingExtendsSelection;
    [Test]
    procedure DraggingWithSelectOffStaysWithTheIde;
    [Test]
    procedure PlainWheelStaysWithTheIde;
    [Test]
    procedure NotchDownMovesRightOrDown;
    [Test]
    procedure FineWheelAccumulates;
    [Test]
    procedure DirectionChangeDropsRest;
    [Test]
    procedure LeftColumnStaysInRange;
    [Test]
    procedure TopRowStaysInRange;
    [Test]
    procedure SystemValuesFallBack;
  end;

implementation

uses
  Atlas.IDE.Editor.Wheel.Contract,
  Atlas.IDE.Editor.Wheel.Internals.Steps;

function Input(AShift, ACtrl, AAlt, ALeftButton: Boolean): TAtlasWheelInput;
begin
  Result := Default(TAtlasWheelInput);
  Result.Shift := AShift;
  Result.Ctrl := ACtrl;
  Result.Alt := AAlt;
  Result.LeftButton := ALeftButton;
  Result.HorizontalEnabled := True;
  Result.SelectEnabled := True;
end;

function ActionOf(const AInput: TAtlasWheelInput): Integer;
begin
  Result := Ord(TAtlasWheelSteps.Action(AInput));
end;

{ TAtlasWheelStepsTests }

procedure TAtlasWheelStepsTests.ShiftWheelScrollsHorizontally;
begin
  Assert.AreEqual(Ord(TAtlasWheelAction.Horizontal), ActionOf(Input(True, False, False, False)));
end;

procedure TAtlasWheelStepsTests.HorizontalOffLeavesWheelToIde;
var
  mInput: TAtlasWheelInput;
begin
  mInput := Input(True, False, False, False);
  mInput.HorizontalEnabled := False;
  Assert.AreEqual(Ord(TAtlasWheelAction.None), ActionOf(mInput));
end;

procedure TAtlasWheelStepsTests.CtrlAndAltStayWithTheIde;
begin
  Assert.AreEqual(Ord(TAtlasWheelAction.None), ActionOf(Input(True, True, False, False)), 'Umschalt+Strg');
  Assert.AreEqual(Ord(TAtlasWheelAction.None), ActionOf(Input(True, False, True, False)), 'Umschalt+Alt');
  Assert.AreEqual(Ord(TAtlasWheelAction.None), ActionOf(Input(False, True, False, True)), 'Strg beim Ziehen');
end;

procedure TAtlasWheelStepsTests.DraggingExtendsSelection;
begin
  Assert.AreEqual(Ord(TAtlasWheelAction.ExtendSelection), ActionOf(Input(False, False, False, True)));
  // Umschalt beim Ziehen scrollt weder waagerecht noch erweitert es: Das bleibt der IDE.
  Assert.AreEqual(Ord(TAtlasWheelAction.None), ActionOf(Input(True, False, False, True)));
end;

procedure TAtlasWheelStepsTests.DraggingWithSelectOffStaysWithTheIde;
var
  mInput: TAtlasWheelInput;
begin
  mInput := Input(False, False, False, True);
  mInput.SelectEnabled := False;
  Assert.AreEqual(Ord(TAtlasWheelAction.None), ActionOf(mInput));
end;

procedure TAtlasWheelStepsTests.PlainWheelStaysWithTheIde;
begin
  Assert.AreEqual(Ord(TAtlasWheelAction.None), ActionOf(Input(False, False, False, False)));
end;

procedure TAtlasWheelStepsTests.NotchDownMovesRightOrDown;
var
  mRest: Integer;
begin
  mRest := 0;
  Assert.AreEqual(3, TAtlasWheelSteps.Steps(mRest, -120, 3), 'eine Raste nach unten');
  Assert.AreEqual(0, mRest);
  Assert.AreEqual(-6, TAtlasWheelSteps.Steps(mRest, 240, 3), 'zwei Rasten nach oben');
  Assert.AreEqual(0, TAtlasWheelSteps.Steps(mRest, 0, 3), 'ohne Drehung');
  Assert.AreEqual(0, TAtlasWheelSteps.Steps(mRest, -120, 0), 'ohne Schritte je Raste');
end;

procedure TAtlasWheelStepsTests.FineWheelAccumulates;
var
  mRest: Integer;
begin
  mRest := 0;
  Assert.AreEqual(0, TAtlasWheelSteps.Steps(mRest, -20, 3), 'ein Sechstel Raste');
  Assert.AreEqual(1, TAtlasWheelSteps.Steps(mRest, -20, 3), 'zwei Sechstel = ein Zeichen');
  Assert.AreEqual(0, mRest);
  Assert.AreEqual(0, TAtlasWheelSteps.Steps(mRest, 30, 3));
  Assert.AreEqual(-1, TAtlasWheelSteps.Steps(mRest, 30, 3));
end;

procedure TAtlasWheelStepsTests.DirectionChangeDropsRest;
var
  mRest: Integer;
begin
  mRest := 0;
  Assert.AreEqual(0, TAtlasWheelSteps.Steps(mRest, -30, 3));
  Assert.AreNotEqual<Integer>(0, mRest, 'Rest gemerkt');
  // Zurückgedreht: Der Rest nach unten zählt nicht gegen die neue Richtung.
  Assert.AreEqual(0, TAtlasWheelSteps.Steps(mRest, 30, 3));
  Assert.AreEqual(-1, TAtlasWheelSteps.Steps(mRest, 10, 3));
end;

procedure TAtlasWheelStepsTests.LeftColumnStaysInRange;
begin
  Assert.AreEqual(4, TAtlasWheelSteps.LeftColumn(1, 3));
  Assert.AreEqual(1, TAtlasWheelSteps.LeftColumn(2, -3), 'nicht vor Spalte 1');
  Assert.AreEqual(TAtlasWheelSteps.cMaxColumn, TAtlasWheelSteps.LeftColumn(TAtlasWheelSteps.cMaxColumn, 3));
end;

procedure TAtlasWheelStepsTests.TopRowStaysInRange;
begin
  Assert.AreEqual(13, TAtlasWheelSteps.TopRow(10, 3, 100));
  Assert.AreEqual(1, TAtlasWheelSteps.TopRow(2, -3, 100), 'nicht über Zeile 1');
  Assert.AreEqual(100, TAtlasWheelSteps.TopRow(99, 3, 100), 'höchstens die letzte Zeile');
  Assert.AreEqual(1, TAtlasWheelSteps.TopRow(1, 3, 0), 'leerer Puffer');
end;

procedure TAtlasWheelStepsTests.SystemValuesFallBack;
begin
  Assert.AreEqual(3, TAtlasWheelSteps.LinesPerNotch(3, 40));
  Assert.AreEqual(40, TAtlasWheelSteps.LinesPerNotch($FFFFFFFF, 40), 'eine Seite je Raste');
  Assert.AreEqual(40, TAtlasWheelSteps.LinesPerNotch(0, 40));
  Assert.AreEqual(1, TAtlasWheelSteps.LinesPerNotch(0, 0), 'mindestens eine Zeile');
  Assert.AreEqual(5, TAtlasWheelSteps.CharsPerNotch(5));
  Assert.AreEqual(TAtlasWheelSteps.cDefaultChars, TAtlasWheelSteps.CharsPerNotch(0));
  Assert.AreEqual(TAtlasWheelSteps.cDefaultChars, TAtlasWheelSteps.CharsPerNotch($FFFFFFFF));
end;

end.
