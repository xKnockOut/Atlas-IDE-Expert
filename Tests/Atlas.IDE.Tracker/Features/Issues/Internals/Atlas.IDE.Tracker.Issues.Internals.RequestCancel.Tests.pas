/// <summary>Tests zum Abbrechen einer Anfrage an den Tracker.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.RequestCancel.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Drop.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasRequestCancelTests = class
  public
    /// <summary>Abgebrochen wird genau einmal; danach hält niemand die Anfrage mehr.</summary>
    [Test]
    procedure CancelsOnceAndLetsGo;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.RequestCancel;

type
  /// <summary>Zählt die Abbrüche.</summary>
  TCountingCancel = class(TInterfacedObject, IAtlasCiCancel)
  private
    /// <summary>So oft kam Cancel.</summary>
    FCount: Integer;
  public
    /// <inheritdoc/>
    procedure Cancel;
    /// <summary>So oft kam Cancel.</summary>
    property Count: Integer read FCount;
  end;

procedure TCountingCancel.Cancel;
begin
  Inc(FCount);
end;

{ TAtlasRequestCancelTests }

procedure TAtlasRequestCancelTests.CancelsOnceAndLetsGo;
var
  mObject: TCountingCancel;
  mKeep, mCancel: IAtlasCiCancel;
begin
  mObject := TCountingCancel.Create;
  mKeep := mObject;
  mCancel := mKeep;
  TAtlasRequestCancel.Drop(mCancel);
  Assert.IsTrue(mCancel = nil);
  TAtlasRequestCancel.Drop(mCancel);
  Assert.AreEqual(1, mObject.Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRequestCancelTests);

end.
