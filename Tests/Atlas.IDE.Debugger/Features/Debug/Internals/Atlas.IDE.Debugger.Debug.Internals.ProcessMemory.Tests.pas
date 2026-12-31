unit Atlas.IDE.Debugger.Debug.Internals.ProcessMemory.Tests;

// Lesender Zugriff auf den Speicher eines Prozesses (#858), geprüft am Testprogramm selbst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasProcessMemoryTests = class
  public
    /// <summary>Read liefert den Inhalt einer Variablen, eine ungültige Adresse nichts.</summary>
    [Test]
    procedure ReadsOwnMemory;
    /// <summary>Regions nennt Speicher des Heaps und Abbilder, aufsteigend.</summary>
    [Test]
    procedure ListsRegions;
    /// <summary>Ein unbekannter Prozess meldet den Text von Windows.</summary>
    [Test]
    procedure UnknownProcessReportsError;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Internals.ProcessMemory;

const
  /// <summary>Wert der gelesenen Variablen.</summary>
  cValue = Int64($1122334455667788);
  /// <summary>Größe des gesuchten Blocks im Heap.</summary>
  cHeapBytes = 4096;

{ TAtlasProcessMemoryTests }

procedure TAtlasProcessMemoryTests.ReadsOwnMemory;
var
  mMemory: IAtlasProcessMemory;
  mError: string;
  mSource, mTarget: Int64;
begin
  Assert.IsTrue(TAtlasProcessMemory.Open(GetCurrentProcessId, mMemory, mError), mError);
  Assert.AreEqual(Integer(SizeOf(Pointer)), mMemory.PointerSize);
  mSource := cValue;
  mTarget := 0;
  Assert.AreEqual(Integer(SizeOf(mTarget)), mMemory.Read(UInt64(NativeUInt(@mSource)), mTarget, SizeOf(mTarget)));
  Assert.AreEqual(cValue, mTarget);
  Assert.AreEqual(Integer(0), mMemory.Read(0, mTarget, SizeOf(mTarget)));
  Assert.AreEqual(Integer(0), mMemory.Read(UInt64(NativeUInt(@mSource)), mTarget, 0));
end;

procedure TAtlasProcessMemoryTests.ListsRegions;
var
  mMemory: IAtlasProcessMemory;
  mError: string;
  mRegion: TAtlasMemoryRegion;
  mHeap: TArray<Byte>;
  mAddress, mLast: UInt64;
  mFound, mImage: Boolean;
begin
  Assert.IsTrue(TAtlasProcessMemory.Open(GetCurrentProcessId, mMemory, mError), mError);
  SetLength(mHeap, cHeapBytes);
  mAddress := UInt64(NativeUInt(@mHeap[0]));
  mLast := 0;
  mFound := False;
  mImage := False;
  for mRegion in mMemory.Regions do
  begin
    Assert.IsTrue(mRegion.Base >= mLast, 'aufsteigend');
    mLast := mRegion.Base + mRegion.Size;
    mImage := mImage or (mRegion.Kind = TAtlasMemoryRegionKind.Image);
    mFound := mFound or ((mRegion.Kind = TAtlasMemoryRegionKind.Data) and (mRegion.Base <= mAddress) and
      (mAddress < mLast));
  end;
  Assert.IsTrue(mFound, 'Speicher des Heaps');
  Assert.IsTrue(mImage, 'Abbild des Programms');
end;

procedure TAtlasProcessMemoryTests.UnknownProcessReportsError;
var
  mMemory: IAtlasProcessMemory;
  mError: string;
begin
  Assert.IsFalse(TAtlasProcessMemory.Open(0, mMemory, mError));
  Assert.IsTrue(mMemory = nil);
  Assert.IsTrue(mError <> '');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProcessMemoryTests);

end.
