unit Atlas.Plugin.Diagnostics.UnloadSafety.Tests;

// Kennzeichen „Entladen ohne Neustart nicht sicher“: Gründe sammeln, jedes
// Package nur einmal festhalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasUnloadSafetyTests = class
  private const
    /// <summary>Erfundenes Package: Der Test hält nichts im Speicher fest.</summary>
    cModule = $5B5B0000;
  private
    FPinned: TArray<NativeUInt>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnknownModuleIsSafe;
    [Test]
    procedure MarkUnsafeKeepsReasonsAndPinsOnce;
    /// <summary>Still festgehalten: kein Grund zur Warnung, ein späteres MarkUnsafe warnt weiter.</summary>
    [Test]
    procedure KeepLoadedPinsWithoutReason;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.UnloadSafety;

{ TAtlasUnloadSafetyTests }

procedure TAtlasUnloadSafetyTests.Setup;
begin
  FPinned := nil;
  TAtlasUnloadSafety.ResetForTests(
    procedure(AModule: NativeUInt)
    begin
      FPinned := FPinned + [AModule];
    end);
end;

procedure TAtlasUnloadSafetyTests.TearDown;
begin
  TAtlasUnloadSafety.ResetForTests(nil);
  FPinned := nil;
end;

procedure TAtlasUnloadSafetyTests.UnknownModuleIsSafe;
begin
  Assert.IsTrue(TAtlasUnloadSafety.IsSafe(cModule));
  Assert.AreEqual(0, Integer(Length(TAtlasUnloadSafety.Reasons)));
end;

procedure TAtlasUnloadSafetyTests.MarkUnsafeKeepsReasonsAndPinsOnce;
begin
  TAtlasUnloadSafety.MarkUnsafe(cModule, 'erster Grund');
  TAtlasUnloadSafety.MarkUnsafe(cModule, 'zweiter Grund');
  TAtlasUnloadSafety.MarkUnsafe(0, 'ohne Package');
  Assert.IsFalse(TAtlasUnloadSafety.IsSafe(cModule));
  Assert.IsTrue(TAtlasUnloadSafety.IsSafe(cModule + 1));
  Assert.AreEqual(2, Integer(Length(TAtlasUnloadSafety.Reasons)));
  Assert.AreEqual('zweiter Grund', TAtlasUnloadSafety.Reasons[1]);
  Assert.AreEqual(1, Integer(Length(FPinned)));
end;

procedure TAtlasUnloadSafetyTests.KeepLoadedPinsWithoutReason;
begin
  TAtlasUnloadSafety.KeepLoaded(cModule, 'Test');
  TAtlasUnloadSafety.KeepLoaded(0, 'ohne Package');
  Assert.AreEqual(1, Integer(Length(FPinned)));
  Assert.IsTrue(TAtlasUnloadSafety.IsSafe(cModule));
  Assert.AreEqual(0, Integer(Length(TAtlasUnloadSafety.Reasons)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnloadSafetyTests);

end.
