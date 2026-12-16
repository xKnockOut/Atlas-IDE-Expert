unit Atlas.Linux.Diagnostics.DebugOutput.Tests;

// Tests für TDebugOutput unter Linux (#3990): Der Text geht als eine UTF-8-Zeile nach stderr. Die Tests laufen im
// FPC-Lauf (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxDebugOutputTests = class
  private
    FFileName: string;
    /// <summary>Was AText über TDebugOutput.Write auf stderr hinterlässt.</summary>
    function Captured(const AText: string): TBytes;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Zeile mit Zeilenende, Umlaute als UTF-8.</summary>
    [Test]
    procedure WritesUtf8Line;
    /// <summary>Leerer Text: nur das Zeilenende.</summary>
    [Test]
    procedure EmptyTextWritesLineBreak;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  BaseUnix,
  System.IOUtils,
  Atlas.Linux.Diagnostics.DebugOutput,
  Atlas.Linux.Tests.Descriptors;

const
  cStdErr = 2;

{ TLinuxDebugOutputTests }

procedure TLinuxDebugOutputTests.Setup;
begin
  FFileName := TPath.Combine(TPath.GetTempPath, 'AtlasLinuxDebug' + IntToStr(Random(1000000)) + '.txt');
end;

procedure TLinuxDebugOutputTests.TearDown;
begin
  if FileExists(FFileName) then
  begin
    DeleteFile(FFileName);
  end;
  FFileName := '';
end;

function TLinuxDebugOutputTests.Captured(const AText: string): TBytes;
var
  mRedirect: TRedirectedFd;
begin
  mRedirect := TRedirectedFd.OntoFile(cStdErr, FFileName, O_WRONLY or O_CREAT or O_TRUNC);
  try
    TDebugOutput.Write(AText);
  finally
    mRedirect.Restore;
  end;
  Result := TFile.ReadAllBytes(FFileName);
end;

procedure TLinuxDebugOutputTests.WritesUtf8Line;
var
  mBytes: TBytes;
begin
  mBytes := Captured('M' + #$00E4 + 'rz');
  Assert.AreEqual(6, Integer(Length(mBytes)));
  Assert.AreEqual($C3, Integer(mBytes[1]));
  Assert.AreEqual($A4, Integer(mBytes[2]));
  Assert.AreEqual(10, Integer(mBytes[5]));
  Assert.AreEqual('M' + #$00E4 + 'rz' + #10, TEncoding.UTF8.GetString(mBytes));
end;

procedure TLinuxDebugOutputTests.EmptyTextWritesLineBreak;
var
  mBytes: TBytes;
begin
  mBytes := Captured('');
  Assert.AreEqual(1, Integer(Length(mBytes)));
  Assert.AreEqual(10, Integer(mBytes[0]));
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxDebugOutputTests);
{$ENDIF}

end.
