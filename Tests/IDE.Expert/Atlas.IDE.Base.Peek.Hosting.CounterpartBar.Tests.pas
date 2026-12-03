unit Atlas.IDE.Base.Peek.Hosting.CounterpartBar.Tests;

// Leiste „Gegenstück“ (#2564): Hinweis vor dem ersten Inhalt, Scrollen begrenzt, Stelle der Zeile für den
// Doppelklick, Zeichnen im hellen und dunklen Thema, grau außerhalb einer Methode.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCounterpartBarTests = class
  public
    [Test]
    procedure WithoutContentShowsHintAndNoPlace;
    [Test]
    procedure ScrollIsLimitedToRows;
    [Test]
    procedure PlaceAtTargetRowIsTheName;
    [Test]
    procedure PaintsInLightAndDarkThemeAndStale;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Base.Peek.Hosting.Model,
  Atlas.IDE.Base.Peek.Hosting.Counterpart,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBar;

const
  cFile = 'C:\P\U.pas';
  /// <summary>Größe der Leiste bei 96 dpi.</summary>
  cWidth = 400;
  cHeight = 300;

/// <summary>Inhalt mit ARows Codezeilen ab Zeile 20, Zielzeile 20 mit dem Namen „Start“ ab Spalte 15.</summary>
function Content(ARows: Integer): TAtlasCounterpartContent;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mLines, 20 + ARows);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := Format('  X%d := 1;', [mIndex]);
  end;
  mLines[20] := 'procedure TRun.Start(const AFilter: string);';
  Result := Default(TAtlasCounterpartContent);
  Result.Kind := TAtlasCounterpartKind.Code;
  Result.Shows := TAtlasCounterpartSide.Body;
  Result.Name := 'Start';
  Result.Place := TAtlasPeekPlace.Create(cFile, 20, 15);
  SetLength(Result.Rows, ARows);
  for mIndex := 0 to ARows - 1 do
  begin
    Result.Rows[mIndex] := TAtlasPeek.CodeRow(cFile, mLines, 20 + mIndex, 2, Result.Place, True);
  end;
end;

function NewBar(AForm: TForm): TAtlasCounterpartBar;
begin
  Result := TAtlasCounterpartBar.Create(AForm);
  Result.SetColors(TAtlasColors.Light);
  Result.Parent := AForm;
  Result.SetBounds(0, 0, Result.ScaleValue(cWidth), Result.ScaleValue(cHeight));
end;

{ TAtlasCounterpartBarTests }

procedure TAtlasCounterpartBarTests.WithoutContentShowsHintAndNoPlace;
var
  mForm: TForm;
  mBar: TAtlasCounterpartBar;
  mPlace: TAtlasPeekPlace;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := NewBar(mForm);
    Assert.IsFalse(mBar.HasContent);
    Assert.IsFalse(mBar.PlaceAt(Point(100, 150), mPlace));
    Assert.AreEqual(0, mBar.MaxFirstRow);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasCounterpartBarTests.ScrollIsLimitedToRows;
var
  mForm: TForm;
  mBar: TAtlasCounterpartBar;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := NewBar(mForm);
    mBar.SetContent(Content(200));
    Assert.IsTrue(mBar.MaxFirstRow > 0);
    Assert.AreEqual(200 - mBar.PageRows, mBar.MaxFirstRow);
    mBar.FirstRow := 10000;
    Assert.AreEqual(mBar.MaxFirstRow, mBar.FirstRow);
    mBar.FirstRow := -5;
    Assert.AreEqual(0, mBar.FirstRow);
    mBar.FirstRow := 5;
    mBar.SetContent(Content(3));
    Assert.AreEqual(0, mBar.FirstRow, 'neuer Inhalt beginnt oben');
    Assert.AreEqual(0, mBar.MaxFirstRow);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasCounterpartBarTests.PlaceAtTargetRowIsTheName;
var
  mForm: TForm;
  mBar: TAtlasCounterpartBar;
  mPlace: TAtlasPeekPlace;
  Y: Integer;
  mFoundY: Integer;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := NewBar(mForm);
    mBar.SetContent(Content(10));
    mFoundY := -1;
    for Y := mBar.ClientHeight - 1 downto 0 do
    begin
      if mBar.PlaceAt(Point(50, Y), mPlace) and (mPlace.Line = 20) then
      begin
        mFoundY := Y;
      end;
    end;
    Assert.IsTrue(mFoundY >= 0, 'erste Codezeile unter dem Kopf');
    Assert.IsTrue(mBar.PlaceAt(Point(50, mFoundY), mPlace));
    Assert.AreEqual(cFile, mPlace.FileName);
    Assert.AreEqual(20, mPlace.Line);
    Assert.AreEqual(15, mPlace.Character, 'Zielzeile: Stelle des Namens');
    Assert.IsTrue(mBar.PlaceAt(Point(50, mFoundY + mBar.ScaleValue(60)), mPlace), 'einige Zeilen tiefer');
    Assert.IsTrue(mPlace.Line > 20);
    Assert.AreEqual(0, mPlace.Character);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasCounterpartBarTests.PaintsInLightAndDarkThemeAndStale;
var
  mForm: TForm;
  mBar: TAtlasCounterpartBar;
  mNoBody: TAtlasCounterpartContent;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := NewBar(mForm);
    mBar.Repaint;
    mBar.SetContent(Content(50));
    mBar.Repaint;
    mBar.SetColors(TAtlasColors.Dark);
    mBar.Position := TAtlasCounterpartPosition.Bottom;
    mBar.Repaint;
    mBar.Stale := True;
    mBar.Repaint;
    Assert.IsTrue(mBar.Stale);
    mNoBody := Default(TAtlasCounterpartContent);
    mNoBody.Kind := TAtlasCounterpartKind.NoBody;
    mNoBody.Name := 'Stop';
    mBar.SetContent(mNoBody);
    Assert.IsFalse(mBar.Stale, 'neuer Inhalt nimmt Grau zurück');
    mBar.Repaint;
    Assert.AreEqual(0, mBar.MaxFirstRow);
  finally
    mForm.Free;
  end;
end;

end.
