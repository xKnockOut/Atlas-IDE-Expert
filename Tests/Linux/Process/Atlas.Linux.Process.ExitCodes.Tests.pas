unit Atlas.Linux.Process.ExitCodes.Tests;

// Tests für TLinuxExitCodes (#4033): der Exit-Code eines beendeten TProcess wie in der Shell, nach einem Signal
// 128 + Signalnummer; auch nach Kill. Die Tests laufen im FPC-Lauf (Tools/Linux/FpcTests.txt); unter Windows
// ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxExitCodesTests = class
  public
    /// <summary>0 und Codes mit gesetzten unteren sieben Bits kommen unverändert zurück.</summary>
    [Test]
    procedure ReturnsExitCode;
    /// <summary>Durch ein Signal beendet: 128 + Signalnummer.</summary>
    [Test]
    procedure SignalGivesShellCode;
    /// <summary>Nach Kill: SIGKILL, nie 0.</summary>
    [Test]
    procedure KilledGivesSignalCode;
    /// <summary>Hat Running den Prozess schon abgeholt, gilt derselbe Code (roher Status von waitpid).</summary>
    [Test]
    procedure ReapedByRunningGivesSameCode;
    /// <summary>Endet der Thread, der den Prozess gestartet hat (so endet auch ein abgeschossener Server), beendet der
    /// Kernel das Kind.</summary>
    [Test]
    procedure EndsWithParentThread;
  private
    /// <summary>TProcess.OnForkEvent: EndWithParent.</summary>
    procedure JoinParent(ASender: TObject);
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  System.Classes,
  Process,
  Atlas.Linux.Process.ExitCodes;

/// <summary>Startet /bin/sh -c AScript und wartet auf das Ende; der Exit-Code über TLinuxExitCodes.</summary>
function ShellCode(const AScript: string): Integer;
var
  mChild: TProcess;
begin
  mChild := TProcess.Create(nil);
  try
    mChild.Executable := '/bin/sh';
    mChild.Parameters.Add('-c');
    mChild.Parameters.Add(AScript);
    mChild.Execute;
    Result := TLinuxExitCodes.WaitFor(mChild);
  finally
    mChild.Free;
  end;
end;

{ TLinuxExitCodesTests }

procedure TLinuxExitCodesTests.ReturnsExitCode;
begin
  Assert.AreEqual(0, ShellCode('exit 0'));
  Assert.AreEqual(1, ShellCode('exit 1'));
  Assert.AreEqual(127, ShellCode('exit 127'));
  Assert.AreEqual(200, ShellCode('exit 200'));
end;

procedure TLinuxExitCodesTests.SignalGivesShellCode;
begin
  // SIGKILL ist 9.
  Assert.AreEqual(128 + 9, ShellCode('kill -9 $$'));
end;

procedure TLinuxExitCodesTests.KilledGivesSignalCode;
var
  mChild: TProcess;
begin
  mChild := TProcess.Create(nil);
  try
    mChild.Executable := '/bin/sleep';
    mChild.Parameters.Add('30');
    mChild.Execute;
    TLinuxExitCodes.Kill(mChild);
    // SIGKILL ist 9.
    Assert.AreEqual(128 + 9, TLinuxExitCodes.WaitFor(mChild));
  finally
    mChild.Free;
  end;
end;

procedure TLinuxExitCodesTests.ReapedByRunningGivesSameCode;
var
  mChild: TProcess;
begin
  mChild := TProcess.Create(nil);
  try
    mChild.Executable := '/bin/sh';
    mChild.Parameters.Add('-c');
    mChild.Parameters.Add('exit 3');
    mChild.Execute;
    while mChild.Running do
    begin
      Sleep(5);
    end;
    Assert.AreEqual(3, TLinuxExitCodes.WaitFor(mChild));
  finally
    mChild.Free;
  end;
end;

procedure TLinuxExitCodesTests.JoinParent(ASender: TObject);
begin
  TLinuxExitCodes.EndWithParent;
end;

procedure TLinuxExitCodesTests.EndsWithParentThread;
var
  mChild: TProcess;
  mParent: TThread;
begin
  mChild := TProcess.Create(nil);
  try
    mChild.Executable := '/bin/sh';
    mChild.Parameters.Add('-c');
    mChild.Parameters.Add('echo da; exec sleep 30');
    mChild.Options := [poUsePipes];
    mChild.OnForkEvent := JoinParent;
    mParent := TThread.CreateAnonymousThread(
      procedure
      var
        mByte: Byte;
      begin
        mChild.Execute;
        // Erst mit der ersten Ausgabe steht fest, dass EndWithParent im Kind schon gelaufen ist.
        mChild.Output.Read(mByte, SizeOf(mByte));
      end);
    mParent.FreeOnTerminate := False;
    try
      mParent.Start;
      mParent.WaitFor;
    finally
      mParent.Free;
    end;
    // SIGKILL ist 9.
    Assert.AreEqual(128 + 9, TLinuxExitCodes.WaitFor(mChild));
  finally
    mChild.Free;
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxExitCodesTests);
{$ENDIF}

end.
