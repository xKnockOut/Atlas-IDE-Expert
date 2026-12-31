/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Internals.CiCancels: laufende Anfrage abbrechen.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.CiCancels.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Abbrechen über einen Transport, der es vielleicht nicht kann.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiCancelsTests = class
  public
    /// <summary>Kann der Transport abbrechen, wird er genau einmal gefragt.</summary>
    [Test]
    procedure CancelsWhenSupported;
    /// <summary>Ohne Transport geschieht nichts.</summary>
    [Test]
    procedure NothingWithoutTransport;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

type
  /// <summary>Transport, der zählt, wie oft er abbrechen soll.</summary>
  TCountingCancel = class(TInterfacedObject, IAtlasCiCancel)
  public
    Count: Integer;
    procedure Cancel;
  end;

{ TCountingCancel }

procedure TCountingCancel.Cancel;
begin
  Inc(Count);
end;

{ TAtlasCiCancelsTests }

procedure TAtlasCiCancelsTests.CancelsWhenSupported;
var
  mCounting: TCountingCancel;
  mCancel: IAtlasCiCancel;
begin
  mCounting := TCountingCancel.Create;
  mCancel := mCounting;
  TAtlasCiCancels.Cancel(mCancel);
  Assert.AreEqual(1, mCounting.Count);
end;

procedure TAtlasCiCancelsTests.NothingWithoutTransport;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasCiCancels.Cancel(nil);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiCancelsTests);

end.
