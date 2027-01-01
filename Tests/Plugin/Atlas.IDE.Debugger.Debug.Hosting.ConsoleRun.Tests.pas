unit Atlas.IDE.Debugger.Debug.Hosting.ConsoleRun.Tests;

// Lauf eines Konsolenprogramms (#581) außerhalb der IDE: Zustand vor dem Start, fehlendes Projekt, Fundstellen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConsoleRunTests = class
  private
    FDebug: TAtlasDebugContext;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Vor dem Start läuft nichts; Takt, Eingabe und Beenden tun nichts.</summary>
    [Test]
    procedure IdleBeforeStart;
    /// <summary>Ohne Projekt gibt es weder Startoptionen noch Ausgabedatei.</summary>
    [Test]
    procedure WithoutProjectNothingToStart;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleRun,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

{ TAtlasConsoleRunTests }

procedure TAtlasConsoleRunTests.Setup;
begin
  FDebug := TAtlasDebugContext.Create(Default(TAtlasDebugHost), NewDebugLogic);
end;

procedure TAtlasConsoleRunTests.TearDown;
begin
  FreeAndNil(FDebug);
end;

procedure TAtlasConsoleRunTests.IdleBeforeStart;
var
  mRun: TAtlasIdeConsoleRun;
  mRunning: Boolean;
begin
  mRun := TAtlasIdeConsoleRun.Create(FDebug, nil, nil);
  try
    Assert.IsFalse(mRun.Running);
    Assert.IsFalse(mRun.Resumed);
    Assert.IsFalse(mRun.Tick);
    mRunning := True;
    Assert.AreEqual(TAtlasConsoleStrings.Text(TAtlasConsoleTextId.StateIdle), mRun.StateText(mRunning));
    Assert.IsFalse(mRunning);
    mRun.Send('x');
    mRun.CloseInput;
    mRun.Stop;
    Assert.IsFalse(mRun.Running);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasConsoleRunTests.WithoutProjectNothingToStart;
begin
  Assert.AreEqual('', TAtlasIdeConsoleRun.TargetOf(nil));
  Assert.AreEqual('', TAtlasIdeConsoleRun.OptionsOf(FDebug, nil).Parameters);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConsoleRunTests);

end.
