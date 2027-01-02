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
    /// <summary>KillLeftGroup beendet, was der Prozess in seiner Gruppe zurückgelassen hat; ohne Rest geschieht
    /// nichts.</summary>
    [Test]
    procedure KillsWhatTheGroupLeft;
    /// <summary>Der Prozess erbt nur stdin, stdout und stderr, mit close_range und ohne (#4330).</summary>
    [Test]
    procedure ClosesInheritedDescriptors;
  private
    /// <summary>TProcess.OnForkEvent: EndWithParent.</summary>
    procedure JoinParent(ASender: TObject);
    /// <summary>TProcess.OnForkEvent: CloseInheritedOnExec.</summary>
    procedure CloseInherited(ASender: TObject);
    /// <summary>TProcess.OnForkEvent: CloseEachOnExec.</summary>
    procedure CloseEach(ASender: TObject);
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  System.Classes,
  BaseUnix,
  Process,
  Atlas.Linux.Process.ExitCodes,
  Atlas.Tests.Wait;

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

procedure TLinuxExitCodesTests.CloseInherited(ASender: TObject);
begin
  TLinuxExitCodes.CloseInheritedOnExec;
end;

procedure TLinuxExitCodesTests.CloseEach(ASender: TObject);
begin
  TLinuxExitCodes.CloseEachOnExec;
end;

/// <summary>Offene Deskriptoren einer Shell, die mit AOnFork startet, je Zeile einer.</summary>
function OpenDescriptors(AOnFork: TProcessForkEvent): string;
var
  mChild: TProcess;
  mBytes: TBytes;
  mCount, mRead: Integer;
begin
  mChild := TProcess.Create(nil);
  try
    mChild.Executable := '/bin/sh';
    mChild.Parameters.Add('-c');
    // ls läuft als eigener Prozess: Sein Deskriptor für den Ordner steht nicht in der Liste der Shell.
    mChild.Parameters.Add('ls /proc/$$/fd; exit 0');
    mChild.Options := [poUsePipes];
    mChild.OnForkEvent := AOnFork;
    mChild.Execute;
    SetLength(mBytes, 4096);
    mCount := 0;
    repeat
      mRead := mChild.Output.Read(mBytes[mCount], Length(mBytes) - mCount);
      Inc(mCount, mRead);
    until mRead <= 0;
    Result := TEncoding.ASCII.GetString(mBytes, 0, mCount);
    TLinuxExitCodes.WaitFor(mChild);
  finally
    mChild.Free;
  end;
end;

procedure TLinuxExitCodesTests.ClosesInheritedDescriptors;
const
  cStandardOnly = '0'#10'1'#10'2'#10;
begin
  Assert.AreEqual(cStandardOnly, OpenDescriptors(CloseInherited), 'close_range');
  Assert.AreEqual(cStandardOnly, OpenDescriptors(CloseEach), 'einzeln');
end;

procedure TLinuxExitCodesTests.KillsWhatTheGroupLeft;
var
  mChild: TProcess;
  mRead: Integer;
  mBytes: TBytes;
  mLeft: Integer;
begin
  mChild := TProcess.Create(nil);
  try
    mChild.Executable := '/usr/bin/setsid';
    mChild.Parameters.Add('/bin/sh');
    mChild.Parameters.Add('-c');
    // Der Rest hält die Ausgabe nicht offen, die Shell endet sofort.
    mChild.Parameters.Add('sleep 30 >/dev/null 2>&1 & printf %s $!');
    mChild.Options := [poUsePipes];
    mChild.Execute;
    SetLength(mBytes, 16);
    mRead := mChild.Output.Read(mBytes[0], Length(mBytes));
    mLeft := StrToInt(TEncoding.ASCII.GetString(mBytes, 0, mRead));
    Assert.AreEqual(0, TLinuxExitCodes.WaitFor(mChild));
    Assert.AreEqual(0, Integer(FpKill(mLeft, 0)), 'der Rest läuft noch');
    TLinuxExitCodes.KillLeftGroup(mChild);
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := FpKill(mLeft, 0) <> 0;
      end, 5000), 'der Rest ist beendet');
    TLinuxExitCodes.KillLeftGroup(mChild);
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
