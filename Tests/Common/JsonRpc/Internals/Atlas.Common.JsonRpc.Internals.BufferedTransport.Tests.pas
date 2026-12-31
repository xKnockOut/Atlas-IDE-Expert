unit Atlas.Common.JsonRpc.Internals.BufferedTransport.Tests;

// Tests der gemeinsamen Grundlage der Transporte: byteweise lesen, nach dem Schließen nicht mehr schreiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TJsonRpcInternalsBufferedTransportTests = class
  public
    /// <summary>TryReadByte liefert jedes Byte einmal und am Ende False.</summary>
    [Test]
    procedure ReadsBytesUntilEnd;
    /// <summary>Nach dem ersten EJsonRpcPeerClosed fasst der Transport den Stream nicht mehr an.</summary>
    [Test]
    procedure ClosedPeerIsNotWrittenAgain;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.TestSupport,
  Atlas.Common.JsonRpc.Internals.BufferedTransport;

type
  /// <summary>Macht die geschützten Methoden der Grundlage erreichbar.</summary>
  TProbeTransport = class(TJsonRpcBufferedTransport);

{ TJsonRpcInternalsBufferedTransportTests }

procedure TJsonRpcInternalsBufferedTransportTests.ReadsBytesUntilEnd;
var
  mTransport: TProbeTransport;
  mByte: Byte;
begin
  mTransport := TProbeTransport.Create(TBytesStream.Create(TBytes.Create(1, 2)), TMemoryStream.Create, True);
  try
    Assert.IsTrue(mTransport.TryReadByte(mByte));
    Assert.AreEqual(1, Integer(mByte));
    Assert.IsTrue(mTransport.TryReadByte(mByte));
    Assert.AreEqual(2, Integer(mByte));
    Assert.IsFalse(mTransport.TryReadByte(mByte));
  finally
    mTransport.Free;
  end;
end;

procedure TJsonRpcInternalsBufferedTransportTests.ClosedPeerIsNotWrittenAgain;
var
  mOutput: TJsonRpcFailingOutput;
  mTransport: TProbeTransport;
  mTry, mRaised: Integer;
begin
  mOutput := TJsonRpcFailingOutput.Create(ofPeerClosed);
  mTransport := TProbeTransport.Create(TMemoryStream.Create, mOutput, True);
  try
    mRaised := 0;
    for mTry := 1 to 2 do
    begin
      try
        mTransport.WriteBytes(TBytes.Create(1));
      except
        on EJsonRpcPeerClosed do
        begin
          Inc(mRaised);
        end;
      end;
    end;
    Assert.AreEqual(2, mRaised);
    Assert.AreEqual(1, mOutput.Writes);
  finally
    mTransport.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TJsonRpcInternalsBufferedTransportTests);

end.
