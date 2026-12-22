/// <summary>Tests der Messung von GDI- und USER-Objekten (#4010) gegen das laufende Windows.</summary>
/// <remarks>Die Bewertung ohne Windows prüft Atlas.Plugin.Diagnostics.GuiHandles.Tests.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.GuiHandles.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Messung im eigenen Prozess.</summary>
  [TestFixture]
  TAtlasIdeGuiHandlesTests = class
  public
    /// <summary>Ein Pinsel mehr heißt ein GDI-Objekt mehr.</summary>
    [Test]
    procedure CountsGdiObjects;
    /// <summary>Grenzen sind immer bekannt, auch ohne Eintrag in der Registry.</summary>
    [Test]
    procedure KnowsTheLimits;
    /// <summary>Den größten freien Block sucht die Messung nur im 32-Bit-Prozess.</summary>
    [Test]
    procedure MeasuresTheFreeBlockOnlyIn32Bit;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.IDE.Base.Platform.Diagnostics.GuiHandles;

procedure TAtlasIdeGuiHandlesTests.CountsGdiObjects;
const
  cBrushes = 20;
var
  mBefore: TAtlasGuiHandles;
  mAfter: TAtlasGuiHandles;
  mBrushes: array[0..cBrushes - 1] of HBRUSH;
  i: Integer;
begin
  mBefore := TAtlasIdeGuiHandles.Measure;
  for i := 0 to High(mBrushes) do
  begin
    mBrushes[i] := CreateSolidBrush(RGB(i, i, i));
  end;
  try
    mAfter := TAtlasIdeGuiHandles.Measure;
  finally
    for i := 0 to High(mBrushes) do
    begin
      DeleteObject(mBrushes[i]);
    end;
  end;
  Assert.IsTrue(mAfter.Gdi - mBefore.Gdi >= cBrushes div 2, 'neue Pinsel zählen mit');
end;

procedure TAtlasIdeGuiHandlesTests.KnowsTheLimits;
var
  mState: TAtlasGuiHandles;
begin
  mState := TAtlasIdeGuiHandles.Measure;
  Assert.IsTrue(mState.GdiLimit > 0, 'GDI');
  Assert.IsTrue(mState.UserLimit > 0, 'USER');
  Assert.IsTrue(mState.UsedMb > 0, 'Adressraum');
end;

procedure TAtlasIdeGuiHandlesTests.MeasuresTheFreeBlockOnlyIn32Bit;
var
  mProbe: TAtlasGuiHandleProbe;
  mState: TAtlasGuiHandles;
begin
  mProbe := TAtlasGuiHandleProbe.Create;
  try
    mState := mProbe.Read;
    Assert.AreEqual(mState.Bounded, mState.LargestFreeMb > 0);
  finally
    mProbe.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeGuiHandlesTests);

end.
