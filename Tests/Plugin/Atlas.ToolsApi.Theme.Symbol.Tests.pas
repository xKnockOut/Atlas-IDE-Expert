unit Atlas.ToolsApi.Theme.Symbol.Tests;

// Atlas-Symbol in der IDE (Atlas.ToolsApi.Theme.Symbol, #3536): Ohne IDE (BorlandIDEServices und
// SplashScreenServices sind nil) meldet Register nichts an und Unregister räumt nur auf. Geprüft werden die Variante
// zum Windows-Thema, der Bildindex ohne Bildliste (-1) und dass Anmelden und Abmelden wiederholbar sind.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeSymbolTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CurrentFollowsTheStyleOfTheIde;
    [Test]
    procedure MenuImageIsMinusOneWithoutImageList;
    [Test]
    procedure RegisterWithoutIdeKeepsTheMenuImageAtMinusOne;
    [Test]
    procedure RegisterTwiceIsHarmless;
    [Test]
    procedure UnregisterWithoutRegisterIsHarmless;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Style.Symbol,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Theme.Symbol;

{ TIdeSymbolTests }

procedure TIdeSymbolTests.TearDown;
begin
  TAtlasIdeSymbol.Unregister;
end;

procedure TIdeSymbolTests.CurrentFollowsTheStyleOfTheIde;
var
  mExpected: TAtlasSymbolVariant;
begin
  mExpected := TAtlasSymbol.VariantFor(TAtlasIdeStyle.Colors.IsDark);
  Assert.AreEqual(Ord(mExpected), Ord(TAtlasIdeSymbol.Current));
end;

procedure TIdeSymbolTests.MenuImageIsMinusOneWithoutImageList;
begin
  Assert.AreEqual(-1, TAtlasIdeSymbol.MenuImage);
end;

procedure TIdeSymbolTests.RegisterWithoutIdeKeepsTheMenuImageAtMinusOne;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeSymbol.Register('Atlas 2.5', 'Beschreibung', nil);
    end);
  Assert.AreEqual(-1, TAtlasIdeSymbol.MenuImage);
end;

procedure TIdeSymbolTests.RegisterTwiceIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeSymbol.Register('Atlas', 'a', nil);
      TAtlasIdeSymbol.Register('Atlas', 'a', nil);
    end);
end;

procedure TIdeSymbolTests.UnregisterWithoutRegisterIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeSymbol.Unregister;
      TAtlasIdeSymbol.Unregister;
    end);
end;

end.
