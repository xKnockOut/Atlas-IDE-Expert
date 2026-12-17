unit Atlas.Linux.Console.StdStreams.Tests;

// Tests für TStdStreams unter Linux (#3990): Die Streams zeigen auf die Deskriptoren 0, 1 und 2, ein geschlossener
// Deskriptor ist ein Fehler, und ReserveOutputForProtocol trennt das Protokoll von allem anderen auf stdout. Ein vom
// Client geschlossenes Leseende meldet der Protokoll-Stream als EJsonRpcPeerClosed, andere Schreibfehler als
// EWriteError. Die Tests laufen im FPC-Lauf (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxStdStreamsTests = class
  private
    FFolder: string;
    function PathOf(const AName: string): string;
    function TextOf(const AName: string): string;
    /// <summary>Schreibt AText über AStream und gibt den Stream frei.</summary>
    procedure WriteAndFree(AStream: TObject; const AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>CreateInput liest, was auf Deskriptor 0 liegt.</summary>
    [Test]
    procedure InputReadsDescriptorZero;
    /// <summary>CreateError schreibt auf Deskriptor 2.</summary>
    [Test]
    procedure ErrorWritesDescriptorTwo;
    /// <summary>CreateOutput schreibt auf Deskriptor 1.</summary>
    [Test]
    procedure OutputWritesDescriptorOne;
    /// <summary>Ist Deskriptor 0 geschlossen, gibt es keinen Stream, sondern EStreamError.</summary>
    [Test]
    procedure ClosedDescriptorRaises;
    /// <summary>Write auf Output landet nach der Umleitung auf stderr.</summary>
    [Test]
    procedure TextOutputGoesToStdErr;
    /// <summary>Der Protokoll-Stream schreibt an das alte stdout, Deskriptor 1 danach an stderr.</summary>
    [Test]
    procedure ProtocolKeepsOldStdout;
    /// <summary>Der Deskriptor des Protokolls erbt kein Kindprozess.</summary>
    [Test]
    procedure ProtocolDescriptorClosesOnExec;
    /// <summary>Ohne freien Deskriptor gibt es kein Protokoll, sondern EStreamError; stdout bleibt, wo es war.
    /// </summary>
    [Test]
    procedure ProtocolWithoutFreeDescriptorRaises;
    /// <summary>Leseende geschlossen: EJsonRpcPeerClosed statt eines allgemeinen Schreibfehlers.</summary>
    [Test]
    procedure ClosedReaderIsPeerClosed;
    /// <summary>Andere Schreibfehler bleiben EWriteError.</summary>
    [Test]
    procedure OtherWriteErrorStaysWriteError;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  BaseUnix,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Linux.Console.StdStreams,
  Atlas.Linux.Tests.Descriptors;

const
  cStdIn = 0;
  cStdOut = 1;
  cStdErr = 2;
  cWriteFlags = O_WRONLY or O_CREAT or O_TRUNC;
  // FD_CLOEXEC aus fcntl.h; BaseUnix kennt den Namen nicht.
  cCloseOnExec = 1;

{ TLinuxStdStreamsTests }

procedure TLinuxStdStreamsTests.Setup;
begin
  FFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath,
    'AtlasLinuxStd' + IntToStr(Random(1000000))));
  ForceDirectories(FFolder);
end;

procedure TLinuxStdStreamsTests.TearDown;
begin
  // Write und Writeln gehen wieder an stdout, auch wenn ein Test vorzeitig endete.
  TTextRec(Output).Handle := cStdOut;
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TLinuxStdStreamsTests.PathOf(const AName: string): string;
begin
  Result := FFolder + AName;
end;

function TLinuxStdStreamsTests.TextOf(const AName: string): string;
begin
  Result := TFile.ReadAllText(PathOf(AName), TEncoding.ASCII);
end;

procedure TLinuxStdStreamsTests.WriteAndFree(AStream: TObject; const AText: string);
var
  mBytes: TBytes;
begin
  try
    mBytes := TEncoding.ASCII.GetBytes(AText);
    TStream(AStream).WriteBuffer(mBytes[0], Length(mBytes));
  finally
    AStream.Free;
  end;
end;

procedure TLinuxStdStreamsTests.InputReadsDescriptorZero;
var
  mRedirect: TRedirectedFd;
  mStream: TStream;
  mBuffer: TBytes;
  mCount: Integer;
begin
  TFile.WriteAllText(PathOf('in.txt'), 'hallo', TEncoding.ASCII);
  mRedirect := TRedirectedFd.OntoFile(cStdIn, PathOf('in.txt'), O_RDONLY);
  try
    mStream := TStdStreams.CreateInput;
    try
      Assert.AreEqual(cStdIn, Integer(THandleStream(mStream).Handle));
      SetLength(mBuffer, 16);
      mCount := mStream.Read(mBuffer[0], Length(mBuffer));
    finally
      mStream.Free;
    end;
  finally
    mRedirect.Restore;
  end;
  Assert.AreEqual(5, mCount);
  Assert.AreEqual('hallo', TEncoding.ASCII.GetString(mBuffer, 0, mCount));
end;

procedure TLinuxStdStreamsTests.ErrorWritesDescriptorTwo;
var
  mRedirect: TRedirectedFd;
begin
  mRedirect := TRedirectedFd.OntoFile(cStdErr, PathOf('err.txt'), cWriteFlags);
  try
    WriteAndFree(TStdStreams.CreateError, 'fehler');
  finally
    mRedirect.Restore;
  end;
  Assert.AreEqual('fehler', TextOf('err.txt'));
end;

procedure TLinuxStdStreamsTests.OutputWritesDescriptorOne;
var
  mRedirect: TRedirectedFd;
begin
  mRedirect := TRedirectedFd.OntoFile(cStdOut, PathOf('out.txt'), cWriteFlags);
  try
    WriteAndFree(TStdStreams.CreateOutput, 'ausgabe');
  finally
    mRedirect.Restore;
  end;
  Assert.AreEqual('ausgabe', TextOf('out.txt'));
end;

procedure TLinuxStdStreamsTests.ClosedDescriptorRaises;
var
  mSaved: cint;
begin
  mSaved := FpDup(cStdIn);
  FpClose(cStdIn);
  try
    Assert.WillRaise(
      procedure
      begin
        TStdStreams.CreateInput.Free;
      end, EStreamError);
  finally
    FpDup2(mSaved, cStdIn);
    FpClose(mSaved);
  end;
end;

procedure TLinuxStdStreamsTests.TextOutputGoesToStdErr;
var
  mRedirect: TRedirectedFd;
begin
  mRedirect := TRedirectedFd.OntoFile(cStdErr, PathOf('err.txt'), cWriteFlags);
  try
    TStdStreams.RedirectTextOutputToStdErr;
    Write(Output, 'text');
    Flush(Output);
  finally
    TTextRec(Output).Handle := cStdOut;
    mRedirect.Restore;
  end;
  Assert.AreEqual('text', TextOf('err.txt'));
end;

procedure TLinuxStdStreamsTests.ProtocolKeepsOldStdout;
var
  mOut, mErr: TRedirectedFd;
  mStream: TStream;
  mHandle: THandle;
begin
  mOut := TRedirectedFd.OntoFile(cStdOut, PathOf('out.txt'), cWriteFlags);
  mErr := TRedirectedFd.OntoFile(cStdErr, PathOf('err.txt'), cWriteFlags);
  try
    mStream := TStdStreams.ReserveOutputForProtocol;
    mHandle := THandleStream(mStream).Handle;
    try
      WriteAndFree(mStream, 'protokoll');
      FpWrite(cStdOut, PAnsiChar('anderes'), 7);
    finally
      FpClose(mHandle);
    end;
  finally
    TTextRec(Output).Handle := cStdOut;
    mErr.Restore;
    mOut.Restore;
  end;
  Assert.AreEqual('protokoll', TextOf('out.txt'));
  Assert.AreEqual('anderes', TextOf('err.txt'));
end;

procedure TLinuxStdStreamsTests.ProtocolDescriptorClosesOnExec;
var
  mOut: TRedirectedFd;
  mStream: TStream;
  mHandle: THandle;
  mFlags: cint;
begin
  mOut := TRedirectedFd.OntoFile(cStdOut, PathOf('out.txt'), cWriteFlags);
  try
    mStream := TStdStreams.ReserveOutputForProtocol;
    mHandle := THandleStream(mStream).Handle;
    mStream.Free;
    mFlags := FpFcntl(mHandle, F_GETFD);
    FpClose(mHandle);
  finally
    TTextRec(Output).Handle := cStdOut;
    mOut.Restore;
  end;
  Assert.IsTrue(mHandle > cStdErr, 'own descriptor');
  Assert.AreEqual(cCloseOnExec, mFlags and cCloseOnExec);
end;

procedure TLinuxStdStreamsTests.ProtocolWithoutFreeDescriptorRaises;
var
  mOut, mErr: TRedirectedFd;
  mNoFds: TNoFreeDescriptors;
  mRaised: Boolean;
begin
  mOut := TRedirectedFd.OntoFile(cStdOut, PathOf('out.txt'), cWriteFlags);
  mErr := TRedirectedFd.OntoFile(cStdErr, PathOf('err.txt'), cWriteFlags);
  try
    mRaised := False;
    mNoFds := TNoFreeDescriptors.Take;
    try
      try
        TStdStreams.ReserveOutputForProtocol.Free;
      except
        on EStreamError do
          mRaised := True;
      end;
    finally
      mNoFds.Restore;
    end;
    FpWrite(cStdOut, PAnsiChar('weiter'), 6);
  finally
    TTextRec(Output).Handle := cStdOut;
    mErr.Restore;
    mOut.Restore;
  end;
  Assert.IsTrue(mRaised);
  Assert.AreEqual('weiter', TextOf('out.txt'));
  Assert.AreEqual('', TextOf('err.txt'));
end;

procedure TLinuxStdStreamsTests.ClosedReaderIsPeerClosed;
var
  mPipe: TFilDes;
  mOut: TRedirectedFd;
  mStream: TStream;
  mHandle: THandle;
  mOldPipe: SignalHandler;
begin
  Assert.AreEqual(0, Integer(FpPipe(mPipe)));
  FpClose(mPipe[0]);
  // Ohne SIG_IGN beendete SIGPIPE den Testlauf, bevor write EPIPE meldet.
  mOldPipe := FpSignal(SIGPIPE, SignalHandler(SIG_IGN));
  mOut := TRedirectedFd.Onto(cStdOut, mPipe[1]);
  try
    FpClose(mPipe[1]);
    mStream := TStdStreams.ReserveOutputForProtocol;
    mHandle := THandleStream(mStream).Handle;
    try
      Assert.WillRaise(
        procedure
        begin
          WriteAndFree(mStream, 'x');
        end, EJsonRpcPeerClosed);
    finally
      FpClose(mHandle);
    end;
  finally
    TTextRec(Output).Handle := cStdOut;
    mOut.Restore;
    FpSignal(SIGPIPE, mOldPipe);
  end;
end;

procedure TLinuxStdStreamsTests.OtherWriteErrorStaysWriteError;
var
  mOut: TRedirectedFd;
  mStream: TStream;
  mHandle: THandle;
  mRaised: Exception;
begin
  TFile.WriteAllText(PathOf('nur-lesen.txt'), '', TEncoding.ASCII);
  mOut := TRedirectedFd.OntoFile(cStdOut, PathOf('nur-lesen.txt'), O_RDONLY);
  mRaised := nil;
  try
    mStream := TStdStreams.ReserveOutputForProtocol;
    mHandle := THandleStream(mStream).Handle;
    try
      WriteAndFree(mStream, 'x');
    except
      on Exception do
        mRaised := Exception(AcquireExceptionObject);
    end;
    FpClose(mHandle);
  finally
    TTextRec(Output).Handle := cStdOut;
    mOut.Restore;
  end;
  try
    Assert.IsNotNull(mRaised, 'write error expected');
    Assert.AreEqual(EWriteError.ClassName, mRaised.ClassName);
  finally
    mRaised.Free;
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxStdStreamsTests);
{$ENDIF}

end.
