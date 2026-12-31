unit Atlas.IDE.Debugger.Debug.Hosting.ConsoleRun.Tests;

// Lauf eines Konsolenprogramms (#581) außerhalb der IDE: Zustand vor dem Start, fehlendes Projekt, Fundstellen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConsoleRunTests = class
  public
    [Setup]
    procedure Setup;
    /// <summary>Vor dem Start läuft nichts; Takt, Eingabe und Beenden tun nichts.</summary>
    [Test]
    procedure IdleBeforeStart;
    /// <summary>Ohne Projekt gibt es weder Startoptionen noch Ausgabedatei.</summary>
    [Test]
    procedure WithoutProjectNothingToStart;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleRun;

{ TAtlasConsoleRunTests }

procedure TAtlasConsoleRunTests.Setup;
begin
  UseDebugLogic;
end;

procedure TAtlasConsoleRunTests.IdleBeforeStart;
var
  mRun: TAtlasIdeConsoleRun;
  mRunning: Boolean;
begin
  mRun := TAtlasIdeConsoleRun.Create(nil, nil);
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
  Assert.AreEqual('', TAtlasIdeConsoleRun.OptionsOf(nil).Parameters);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConsoleRunTests);

end.
