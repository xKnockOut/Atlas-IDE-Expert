unit Atlas.Plugin.Settings.WindowBars.Tests;

// Ausgeblendete Elemente der Leisten aller Andockfenster (ui.windowBars.hiddenControls): Lesen, Ersetzen,
// Zusammenführen und Ordnen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasWindowBarsTests = class
  public
    [Test]
    procedure NormalizeMergesSortsAndDropsInvalid;
    [Test]
    procedure HiddenOfReadsOneWindow;
    [Test]
    procedure WithHiddenReplacesAndRemovesEmptyWindow;
    [Test]
    procedure IdsAllowOnlySafeCharacters;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.WindowBars;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join(' ', AItems);
end;

{ TAtlasWindowBarsTests }

procedure TAtlasWindowBarsTests.NormalizeMergesSortsAndDropsInvalid;
begin
  Assert.AreEqual('a.tests:run,Flaky;b.points:tag',
    TAtlasWindowBars.Normalize(' b.points : tag ; a.tests:run,Flaky,flaky ;A.TESTS:run'));
  Assert.AreEqual('', TAtlasWindowBars.Normalize(''));
  Assert.AreEqual('', TAtlasWindowBars.Normalize('ohne-doppelpunkt;leer:;:los'));
  Assert.AreEqual('x:ok', TAtlasWindowBars.Normalize('x:ok,nicht ok,ä;y z:a'));
  Assert.AreEqual('a.tests b.points', Joined(TAtlasWindowBars.Windows('b.points:tag;a.tests:run;c:')));
end;

procedure TAtlasWindowBarsTests.HiddenOfReadsOneWindow;
begin
  Assert.AreEqual('run flaky', Joined(TAtlasWindowBars.HiddenOf('a:run,flaky;b:tag', 'A')));
  Assert.AreEqual(0, Integer(Length(TAtlasWindowBars.HiddenOf('a:run', 'b'))));
  Assert.AreEqual(0, Integer(Length(TAtlasWindowBars.HiddenOf('', 'a'))));
end;

procedure TAtlasWindowBarsTests.WithHiddenReplacesAndRemovesEmptyWindow;
begin
  Assert.AreEqual('a:search;b:tag',
    TAtlasWindowBars.WithHidden('a:run,flaky;b:tag', 'a', TArray<string>.Create('search', 'Search')));
  Assert.AreEqual('b:tag', TAtlasWindowBars.WithHidden('a:run;b:tag', 'a', nil));
  Assert.AreEqual('a:run;c:x', TAtlasWindowBars.WithHidden('a:run', 'c', TArray<string>.Create('x')));
  Assert.AreEqual('a:run', TAtlasWindowBars.WithHidden('a:run', 'kein fenster', TArray<string>.Create('x')));
end;

procedure TAtlasWindowBarsTests.IdsAllowOnlySafeCharacters;
begin
  Assert.IsTrue(TAtlasWindowBars.IsValidId('debugger.breakpoints-2_x'));
  Assert.IsFalse(TAtlasWindowBars.IsValidId(''));
  Assert.IsFalse(TAtlasWindowBars.IsValidId('a:b'));
  Assert.IsFalse(TAtlasWindowBars.IsValidId('a,b'));
  Assert.IsFalse(TAtlasWindowBars.IsValidId('ä'));
end;

end.
