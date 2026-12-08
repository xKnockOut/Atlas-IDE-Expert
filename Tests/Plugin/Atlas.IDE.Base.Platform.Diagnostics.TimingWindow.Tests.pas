unit Atlas.IDE.Base.Platform.Diagnostics.TimingWindow.Tests;

// Fenster „Atlas-Diagnose“ (Atlas.IDE.Base.Platform.Diagnostics.TimingWindow, #3536): Das Testprogramm läuft außerhalb
// der IDE (BorlandIDEServices = nil), die IDE legt das andockbare Fenster hier nicht an. Geprüft werden das
// Anmelden und Abmelden (Prepare, Release), dass Show ohne IDE keinen Frame liefert und dass die Abfragen ohne
// Fenster leer und folgenlos sind.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeTimingWindowTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutWindowThereIsNoFrameAndItIsNotVisible;
    [Test]
    procedure HideAndApplyThemeWithoutWindowAreHarmless;
    [Test]
    procedure PrepareCreatesNoFrame;
    [Test]
    procedure PrepareTwiceIsHarmless;
    [Test]
    procedure ShowWithoutIdeGivesNoFrame;
    [Test]
    procedure ShowTwiceWithoutIdeIsHarmless;
    [Test]
    procedure ReleaseForgetsTheFrameCallback;
    [Test]
    procedure ReleaseWithoutPrepareIsHarmless;
    [Test]
    procedure ReleaseTwiceIsHarmless;
    [Test]
    procedure PrepareAfterReleaseWorks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame,
  Atlas.IDE.Base.Platform.Diagnostics.TimingWindow;

{ TIdeTimingWindowTests }

procedure TIdeTimingWindowTests.TearDown;
begin
  TAtlasIdeTimingWindow.Release;
end;

procedure TIdeTimingWindowTests.WithoutWindowThereIsNoFrameAndItIsNotVisible;
begin
  Assert.IsTrue(TAtlasIdeTimingWindow.ExistingFrame = nil);
  Assert.IsFalse(TAtlasIdeTimingWindow.Visible);
end;

procedure TIdeTimingWindowTests.HideAndApplyThemeWithoutWindowAreHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTimingWindow.Hide;
      TAtlasIdeTimingWindow.ApplyTheme;
    end);
end;

procedure TIdeTimingWindowTests.PrepareCreatesNoFrame;
begin
  TAtlasIdeTimingWindow.Prepare;
  Assert.IsTrue(TAtlasIdeTimingWindow.ExistingFrame = nil, 'Anmelden legt nichts an');
  Assert.IsFalse(TAtlasIdeTimingWindow.Visible);
end;

procedure TIdeTimingWindowTests.PrepareTwiceIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTimingWindow.Prepare;
      TAtlasIdeTimingWindow.Prepare;
    end);
end;

procedure TIdeTimingWindowTests.ShowWithoutIdeGivesNoFrame;
begin
  Assert.IsTrue(TAtlasIdeTimingWindow.Show = nil);
  Assert.IsFalse(TAtlasIdeTimingWindow.Visible);
end;

procedure TIdeTimingWindowTests.ShowTwiceWithoutIdeIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTimingWindow.Show;
      TAtlasIdeTimingWindow.Show;
    end);
end;

procedure TIdeTimingWindowTests.ReleaseForgetsTheFrameCallback;
begin
  TAtlasIdeTimingWindow.OnFrame :=
    procedure(AFrame: TAtlasDiagnosticsFrame)
    begin
    end;
  TAtlasIdeTimingWindow.Prepare;
  TAtlasIdeTimingWindow.Release;
  Assert.IsFalse(Assigned(TAtlasIdeTimingWindow.OnFrame));
end;

procedure TIdeTimingWindowTests.ReleaseWithoutPrepareIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTimingWindow.Release;
    end);
end;

procedure TIdeTimingWindowTests.ReleaseTwiceIsHarmless;
begin
  TAtlasIdeTimingWindow.Prepare;
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTimingWindow.Release;
      TAtlasIdeTimingWindow.Release;
    end);
end;

procedure TIdeTimingWindowTests.PrepareAfterReleaseWorks;
begin
  TAtlasIdeTimingWindow.Prepare;
  TAtlasIdeTimingWindow.Release;
  TAtlasIdeTimingWindow.Prepare;
  Assert.IsTrue(TAtlasIdeTimingWindow.ExistingFrame = nil);
end;

end.
