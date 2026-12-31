unit Atlas.IDE.Debugger.Debug.Internals.LaunchProbe.Tests;

// Probe der Startverbünde (#867): meldet Hauptfenster und Port aus dem Hintergrund, endet mit der Freigabe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLaunchProbeTests = class
  public
    /// <summary>Ohne Port und Prozess findet die Probe nichts und die Freigabe kehrt sofort zurück.</summary>
    [Test]
    procedure WithoutTargetFindsNothing;
    /// <summary>Die Kennung lässt sich nachtragen; danach findet die Probe das Hauptfenster.</summary>
    [Test]
    procedure FindsWindowOfLatePid;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Diagnostics,
  Atlas.IDE.Debugger.Debug.Contract.Launch,
  Atlas.IDE.Debugger.Debug.Internals.LaunchProbe;

const
  /// <summary>Längste Wartezeit auf ein Ergebnis bzw. das Ende des Threads.</summary>
  cTimeoutMs = 10000;
  cPollMs = 20;
  /// <summary>Position außerhalb der Bildschirme.</summary>
  cOffScreen = -20000;

{ TAtlasLaunchProbeTests }

procedure TAtlasLaunchProbeTests.WithoutTargetFindsNothing;
var
  mProbe: IAtlasLaunchProbe;
  mWatch: TStopwatch;
begin
  mProbe := TAtlasLaunchProbe.Create(0, 0);
  Sleep(cPollMs);
  Assert.IsFalse(mProbe.PortOpen);
  Assert.IsFalse(mProbe.WindowFound);
  mWatch := TStopwatch.StartNew;
  mProbe := nil;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cTimeoutMs);
end;

procedure TAtlasLaunchProbeTests.FindsWindowOfLatePid;
var
  mProbe: IAtlasLaunchProbe;
  mWindow: HWND;
  mWatch: TStopwatch;
begin
  mWindow := CreateWindowEx(WS_EX_TOOLWINDOW, 'STATIC', 'Atlas', WS_POPUP or WS_VISIBLE, cOffScreen, cOffScreen, 1, 1,
    0, 0, HInstance, nil);
  Assert.IsTrue(mWindow <> 0);
  try
    mProbe := TAtlasLaunchProbe.Create(0, 0);
    mProbe.SetPid(GetCurrentProcessId);
    mWatch := TStopwatch.StartNew;
    while not mProbe.WindowFound and (mWatch.ElapsedMilliseconds < cTimeoutMs) do
    begin
      TThread.Sleep(cPollMs);
    end;
    Assert.IsTrue(mProbe.WindowFound);
    Assert.IsFalse(mProbe.PortOpen);
    mProbe := nil;
  finally
    DestroyWindow(mWindow);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLaunchProbeTests);

end.
