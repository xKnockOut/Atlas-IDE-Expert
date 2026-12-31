unit Atlas.IDE.Debugger.Debug.Internals.MemoryCounters.Tests;

// Speicherwerte eines Prozesses (#858), gemessen am Testprogramm selbst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasMemoryCountersTests = class
  public
    /// <summary>Geöffnet liefert Read Werte, nach Close nicht mehr.</summary>
    [Test]
    procedure ReadsOwnProcess;
    /// <summary>Ein unbekannter Prozess lässt sich nicht öffnen; LastError nennt den Fehler.</summary>
    [Test]
    procedure UnknownProcessReportsError;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.IDE.Debugger.Debug.Contract.Memory,
  Atlas.IDE.Debugger.Debug.Internals.MemoryCounters;

{ TAtlasMemoryCountersTests }

procedure TAtlasMemoryCountersTests.ReadsOwnProcess;
var
  mCounters: IAtlasMemoryCounters;
  mValues: TAtlasMemoryValues;
begin
  mCounters := TAtlasMemoryCounters.Create;
  Assert.IsFalse(mCounters.Read(mValues), 'noch nicht geöffnet');
  Assert.IsTrue(mCounters.Open(GetCurrentProcessId));
  Assert.IsTrue(mCounters.IsOpen);
  Assert.IsTrue(mCounters.Read(mValues));
  Assert.IsTrue(mValues[TAtlasMemorySeries.PrivateBytes] > 0);
  Assert.IsTrue(mValues[TAtlasMemorySeries.WorkingSet] > 0);
  Assert.IsTrue(mValues[TAtlasMemorySeries.Handles] > 0);
  mCounters.Close;
  Assert.IsFalse(mCounters.IsOpen);
  Assert.IsFalse(mCounters.Read(mValues));
  Assert.IsTrue(mValues[TAtlasMemorySeries.PrivateBytes] = 0);
end;

procedure TAtlasMemoryCountersTests.UnknownProcessReportsError;
var
  mCounters: IAtlasMemoryCounters;
begin
  mCounters := TAtlasMemoryCounters.Create;
  // Kennung 0 (Leerlaufprozess) lässt sich nie öffnen.
  Assert.IsFalse(mCounters.Open(0));
  Assert.IsFalse(mCounters.IsOpen);
  Assert.IsTrue(mCounters.LastError <> 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMemoryCountersTests);

end.
