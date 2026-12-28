/// <summary>Tagesbalken des Reiters „Stabilität“ (#4016): Farbe je Ereignisart, ein Klick wählt den Tag, Zeichnen mit
/// und ohne Tage.</summary>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityBars.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Graphics,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityBars;

type
  /// <summary>Klickt und zeichnet ohne Fenster.</summary>
  TBarsAccess = class(TAtlasStabilityBars)
  public
    /// <summary>Linker Klick an der Stelle AX.</summary>
    procedure Click(AX: Integer); reintroduce;
    /// <summary>Zeichnet auf ein neues Bild; der Aufrufer gibt es frei.</summary>
    function Picture: TBitmap;
  end;

  [TestFixture]
  TAtlasStabilityBarsTests = class
  public
    [Test]
    procedure EachKindHasItsOwnColor;
    [Test]
    procedure ClickSelectsTheDayBelowTheMouse;
    [Test]
    procedure PaintsTheHighestBarInTheErrorColor;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Atlas.Plugin.Style.Palette,
  Atlas.Text.Stability.Contract;

/// <summary>Zwei Tage mit 2.5.0, dann einer mit 2.6.0; am letzten Tag ACrashes Abstürze.</summary>
function Days(ACrashes: Integer): TArray<TStabilityDay>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, 3);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Day := 46000 + mIndex;
    Result[mIndex].Version := '2.5.0';
  end;
  Result[2].Version := '2.6.0';
  Result[2].VersionStart := True;
  Result[2].Counts[TStabilityKind.Crash] := ACrashes;
end;

{ TBarsAccess }

procedure TBarsAccess.Click(AX: Integer);
begin
  MouseDown(mbLeft, [], AX, 1);
end;

function TBarsAccess.Picture: TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(Width, Height);
  Canvas.Handle := Result.Canvas.Handle;
  try
    Paint;
  finally
    Canvas.Handle := 0;
  end;
end;

{ TAtlasStabilityBarsTests }

procedure TAtlasStabilityBarsTests.EachKindHasItsOwnColor;
var
  mColors: TList<TColor>;
  mKind: TStabilityKind;
begin
  mColors := TList<TColor>.Create;
  try
    for mKind := Low(TStabilityKind) to High(TStabilityKind) do
    begin
      Assert.IsFalse(mColors.Contains(TAtlasStabilityBars.KindColor(mKind, TAtlasColors.Dark)));
      mColors.Add(TAtlasStabilityBars.KindColor(mKind, TAtlasColors.Dark));
    end;
  finally
    mColors.Free;
  end;
  Assert.AreEqual(Integer(TAtlasColors.Dark.Error),
    Integer(TAtlasStabilityBars.KindColor(TStabilityKind.Crash, TAtlasColors.Dark)));
end;

procedure TAtlasStabilityBarsTests.ClickSelectsTheDayBelowTheMouse;
var
  mBars: TBarsAccess;
  mDay: Integer;
begin
  mDay := -1;
  mBars := TBarsAccess.Create(nil);
  try
    mBars.SetBounds(0, 0, 300, 110);
    mBars.OnSelectDay :=
      procedure(AIndex: Integer)
      begin
        mDay := AIndex;
      end;
    mBars.Click(10);
    Assert.AreEqual(-1, mDay, 'ohne Tage nichts zu wählen');
    mBars.SetDays(Days(1), 2);
    mBars.Click(150);
    Assert.AreEqual(1, mDay);
    Assert.AreEqual(2, mBars.Selected, 'die Wahl setzt der Besitzer');
  finally
    mBars.Free;
  end;
end;

procedure TAtlasStabilityBarsTests.PaintsTheHighestBarInTheErrorColor;
var
  mBars: TBarsAccess;
  mPicture: TBitmap;
begin
  mBars := TBarsAccess.Create(nil);
  try
    mBars.SetBounds(0, 0, 300, 110);
    mBars.SetColors(TAtlasColors.Dark);
    mPicture := mBars.Picture;
    try
      Assert.AreEqual(Integer(TAtlasColors.Dark.Surface), Integer(mPicture.Canvas.Pixels[250, 55]), 'ohne Tage leer');
    finally
      mPicture.Free;
    end;
    mBars.SetDays(Days(4), 2);
    mPicture := mBars.Picture;
    try
      Assert.AreEqual(Integer(TAtlasColors.Dark.Error), Integer(mPicture.Canvas.Pixels[250, 55]), 'Balken am 3. Tag');
      Assert.AreEqual(Integer(TAtlasColors.Dark.Surface), Integer(mPicture.Canvas.Pixels[50, 55]), 'Tag ohne Ereignis');
    finally
      mPicture.Free;
    end;
  finally
    mBars.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityBarsTests);

end.
