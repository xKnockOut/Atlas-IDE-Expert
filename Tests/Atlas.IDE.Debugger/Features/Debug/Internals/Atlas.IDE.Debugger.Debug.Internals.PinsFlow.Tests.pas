unit Atlas.IDE.Debugger.Debug.Internals.PinsFlow.Tests;

// Tests für die Entscheidungen der angehefteten Werte außerhalb der Ablage (#526, #1967): Halt, Grenze, Aktion,
// Felder einer Zeile, Klick und Kreuz; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasPinsFlowTests = class
  public
    [Test]
    procedure StopHoldsUntilNextStop;
    [Test]
    procedure LimitOnlyWhenFull;
    [Test]
    procedure OfferNeedsExpression;
    [Test]
    procedure OnLineKeepsOrder;
    [Test]
    procedure ClickNeedsPlainLeft;
    [Test]
    procedure HitAtPrefersLast;
    /// <summary>#4572: Nach Bildlauf, Dateiwechsel oder im anderen Editor trifft die alte Fläche nicht.</summary>
    [Test]
    procedure HitAtNeedsSamePlace;
    [Test]
    procedure RepaintedLineDropsHit;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Internals.Pins,
  Atlas.IDE.Debugger.Debug.Internals.PinsFlow,
  Atlas.IDE.Debugger.Debug.Contract.Pins;

function Pin(ALine: Integer; const AExpression: string): TAtlasDebugPin;
begin
  Result := TAtlasDebugPin.Create('P.dproj', 'Kunden.pas', ALine, AExpression);
end;

/// <summary>Ein Editor mit Kunden.pas ab Zeile ATopRow.</summary>
function Place(ATopRow: Integer): TAtlasPinPlace;
begin
  Result := Default(TAtlasPinPlace);
  Result.Editor := Pointer(1);
  Result.FileName := 'C:\P\Kunden.pas';
  Result.TopRow := ATopRow;
  Result.LeftColumn := 1;
end;

function Hit(const APin: TAtlasDebugPin; ALeft, ARight: Integer): TAtlasPinHit;
begin
  Result := Default(TAtlasPinHit);
  Result.Pin := APin;
  Result.Place := Place(1);
  Result.Rect := TRect.Create(ALeft, 0, ARight, 10);
end;

{ TAtlasPinsFlowTests }

procedure TAtlasPinsFlowTests.StopHoldsUntilNextStop;
begin
  Assert.IsTrue(TAtlasPinsFlow.StillStopped(True, 4, 4, True));
  Assert.IsFalse(TAtlasPinsFlow.StillStopped(True, 4, 5, True));
  Assert.IsFalse(TAtlasPinsFlow.StillStopped(True, 4, 4, False));
  Assert.IsFalse(TAtlasPinsFlow.StillStopped(False, 4, 4, True));
end;

procedure TAtlasPinsFlowTests.LimitOnlyWhenFull;
begin
  Assert.IsTrue(TAtlasPinsFlow.ReportLimit(False, TAtlasDebugPins.cLimit));
  // Doppelt angeheftet: still.
  Assert.IsFalse(TAtlasPinsFlow.ReportLimit(False, TAtlasDebugPins.cLimit - 1));
  Assert.IsFalse(TAtlasPinsFlow.ReportLimit(True, TAtlasDebugPins.cLimit));
end;

procedure TAtlasPinsFlowTests.OfferNeedsExpression;
begin
  Assert.IsTrue(TAtlasPinsFlow.CanOffer(True, 'Kunde.Name'));
  Assert.IsFalse(TAtlasPinsFlow.CanOffer(True, ''));
  Assert.IsFalse(TAtlasPinsFlow.CanOffer(False, 'Kunde.Name'));
end;

procedure TAtlasPinsFlowTests.OnLineKeepsOrder;
var
  mPins: TAtlasDebugPinList;
begin
  mPins := TAtlasPinsFlow.OnLine([Pin(3, 'a'), Pin(4, 'b'), Pin(3, 'c')], 3);
  Assert.AreEqual(2, Integer(Length(mPins)));
  Assert.AreEqual('a', mPins[0].Expression);
  Assert.AreEqual('c', mPins[1].Expression);
  Assert.AreEqual(0, Integer(Length(TAtlasPinsFlow.OnLine(nil, 3))));
end;

procedure TAtlasPinsFlowTests.ClickNeedsPlainLeft;
begin
  Assert.IsTrue(TAtlasPinsFlow.WantsClick(True, False, True));
  Assert.IsFalse(TAtlasPinsFlow.WantsClick(False, False, True));
  Assert.IsFalse(TAtlasPinsFlow.WantsClick(True, True, True));
  Assert.IsFalse(TAtlasPinsFlow.WantsClick(True, False, False));
end;

procedure TAtlasPinsFlowTests.HitAtPrefersLast;
var
  mPin: TAtlasDebugPin;
begin
  Assert.IsTrue(TAtlasPinsFlow.HitAt([Hit(Pin(3, 'a'), 0, 20), Hit(Pin(3, 'b'), 10, 30)], Place(1), Point(15, 5),
    mPin));
  Assert.AreEqual('b', mPin.Expression);
  Assert.IsFalse(TAtlasPinsFlow.HitAt([Hit(Pin(3, 'a'), 0, 20)], Place(1), Point(25, 5), mPin));
  Assert.AreEqual('', mPin.Expression);
end;

procedure TAtlasPinsFlowTests.HitAtNeedsSamePlace;
var
  mHits: TAtlasPinHits;
  mPlace: TAtlasPinPlace;
  mPin: TAtlasDebugPin;
begin
  mHits := [Hit(Pin(3, 'a'), 0, 20)];
  mPlace := Place(1);
  mPlace.FileName := 'c:\p\KUNDEN.pas';
  Assert.IsTrue(TAtlasPinsFlow.HitAt(mHits, mPlace, Point(5, 5), mPin), 'Schreibweise egal');
  Assert.IsFalse(TAtlasPinsFlow.HitAt(mHits, Place(40), Point(5, 5), mPin), 'gerollt');
  mPlace.FileName := 'C:\P\Lager.pas';
  Assert.IsFalse(TAtlasPinsFlow.HitAt(mHits, mPlace, Point(5, 5), mPin), 'andere Datei');
  mPlace := Place(1);
  mPlace.LeftColumn := 9;
  Assert.IsFalse(TAtlasPinsFlow.HitAt(mHits, mPlace, Point(5, 5), mPin), 'waagrecht gerollt');
  mPlace := Place(1);
  mPlace.Editor := Pointer(2);
  Assert.IsFalse(TAtlasPinsFlow.HitAt(mHits, mPlace, Point(5, 5), mPin), 'anderer Editor');
  Assert.AreEqual('', mPin.Expression);
end;

procedure TAtlasPinsFlowTests.RepaintedLineDropsHit;
var
  mHit: TAtlasPinHit;
begin
  mHit := Hit(Pin(3, 'a'), 0, 20);
  Assert.IsTrue(TAtlasPinsFlow.Overpainted(mHit, Pointer(1), TRect.Create(0, 0, 500, 10)));
  Assert.IsFalse(TAtlasPinsFlow.Overpainted(mHit, Pointer(1), TRect.Create(0, 10, 500, 20)), 'Zeile darunter');
  Assert.IsFalse(TAtlasPinsFlow.Overpainted(mHit, Pointer(2), TRect.Create(0, 0, 500, 10)), 'anderer Editor');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPinsFlowTests);

end.
