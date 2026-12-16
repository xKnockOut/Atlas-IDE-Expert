unit Atlas.Linux.Diagnostics.StackTrace.Tests;

// Tests für TStackTrace unter Linux (#3990): Aufrufkette der laufenden Stelle und einer behandelten Exception aus den
// Rücksprungadressen der FPC-Laufzeit. Die Tests laufen im FPC-Lauf (Tools/Linux/FpcTests.txt); unter Windows ist
// die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxStackTraceTests = class
  public
    /// <summary>Install und Uninstall schalten Installed.</summary>
    [Test]
    procedure InstallSwitchesInstalled;
    /// <summary>Current hat eine Zeile je Rücksprungadresse, mindestens Test und Aufrufer.</summary>
    [Test]
    procedure CurrentListsCallers;
    /// <summary>Im except-Block beginnt die Kette mit der Stelle des raise.</summary>
    [Test]
    procedure ExceptionStartsAtRaise;
    /// <summary>Ohne Exception, oder für eine nicht ausgelöste, ist die Kette leer.</summary>
    [Test]
    procedure NoActiveExceptionGivesEmpty;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  System.Classes,
  Atlas.Linux.Diagnostics.StackTrace;

function LineCount(const AText: string): Integer;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Text := AText;
    Result := mLines.Count;
  finally
    mLines.Free;
  end;
end;

{ TLinuxStackTraceTests }

procedure TLinuxStackTraceTests.InstallSwitchesInstalled;
var
  mWas: Boolean;
begin
  mWas := TStackTrace.Installed;
  try
    TStackTrace.Install;
    Assert.IsTrue(TStackTrace.Installed);
    TStackTrace.Uninstall;
    Assert.IsFalse(TStackTrace.Installed);
  finally
    if mWas then
    begin
      TStackTrace.Install;
    end;
  end;
end;

procedure TLinuxStackTraceTests.CurrentListsCallers;
var
  mTrace: string;
begin
  mTrace := TStackTrace.Current;
  Assert.IsTrue(LineCount(mTrace) >= 2, mTrace);
  Assert.IsTrue(mTrace.EndsWith(sLineBreak));
end;

procedure TLinuxStackTraceTests.ExceptionStartsAtRaise;
var
  mTrace, mFirst: string;
begin
  mTrace := '';
  mFirst := '';
  try
    raise EArgumentException.Create('x');
  except
    on E: EArgumentException do
    begin
      mTrace := TStackTrace.OfException(E);
      mFirst := TStackTrace.DescribeAddress(ExceptAddr);
    end;
  end;
  Assert.AreNotEqual('', mFirst);
  Assert.IsTrue(mTrace.StartsWith(mFirst + sLineBreak), mTrace);
  Assert.IsTrue(LineCount(mTrace) >= 2, mTrace);
end;

procedure TLinuxStackTraceTests.NoActiveExceptionGivesEmpty;
var
  mError: Exception;
begin
  Assert.AreEqual('', TStackTrace.OfException(nil));
  mError := EArgumentException.Create('x');
  try
    Assert.AreEqual('', TStackTrace.OfException(mError));
  finally
    mError.Free;
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxStackTraceTests);
{$ENDIF}

end.
