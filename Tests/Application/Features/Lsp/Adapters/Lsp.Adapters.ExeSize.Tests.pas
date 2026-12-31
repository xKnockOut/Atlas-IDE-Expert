unit Lsp.Adapters.ExeSize.Tests;

// Tests für den Befehl atlas.server.exeSize (#559): Anfrage aus den Argumenten (Schwelle optional), Fehler des
// Hosts als ungültige Argumente, fehlende Argumente, Befehl ohne Host.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspExeSizeTests = class
  public
    [Test]
    procedure PassesRequestWithThreshold;
    [Test]
    procedure ThresholdDefaultsToNegative;
    [Test]
    procedure HostErrorBecomesInvalidParams;
    [Test]
    procedure RefusesMissingProject;
    [Test]
    procedure WithoutHostRequestFails;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Contract,
  Lsp.Adapters.ExeSize;

type
  TFakeSizes = class(TInterfacedObject, ILspExeSize)
  public
    Asked: TLspExeSizeRequest;
    Failure: string;
    function Run(const ARequest: TLspExeSizeRequest; out AJson, AError: string): Boolean;
  end;

function TFakeSizes.Run(const ARequest: TLspExeSizeRequest; out AJson, AError: string): Boolean;
begin
  Asked := ARequest;
  AError := Failure;
  AJson := '{"entries":[]}';
  Result := Failure = '';
end;

function Ask(const ASizes: ILspExeSize; const AText: string): TJSONValue;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AText) as TJSONArray;
  try
    Result := TLspExeSize.Execute(ASizes, mArguments);
  finally
    mArguments.Free;
  end;
end;

/// <summary>Fehlercode, den Ask wirft; 0 ohne Fehler.</summary>
function CodeOfAsk(const ASizes: ILspExeSize; const AText: string): Integer;
begin
  Result := 0;
  try
    Ask(ASizes, AText).Free;
  except
    on E: EJsonRpcError do
    begin
      Result := E.Code;
    end;
  end;
end;

procedure TLspExeSizeTests.PassesRequestWithThreshold;
var
  mFake: TFakeSizes;
  mSizes: ILspExeSize;
begin
  mFake := TFakeSizes.Create;
  mSizes := mFake;
  Ask(mSizes, '[{"project":"C:\\p\\App.dproj","config":"Debug","platform":"Win64","threshold":128}]').Free;
  Assert.AreEqual('Debug', mFake.Asked.Config);
  Assert.AreEqual('Win64', mFake.Asked.Platform);
  Assert.AreEqual(Int64(128), mFake.Asked.Threshold);
end;

procedure TLspExeSizeTests.ThresholdDefaultsToNegative;
var
  mFake: TFakeSizes;
  mSizes: ILspExeSize;
begin
  mFake := TFakeSizes.Create;
  mSizes := mFake;
  Ask(mSizes, '[{"project":"C:\\p\\App.dproj"}]').Free;
  Assert.IsTrue(mFake.Asked.Threshold < 0);
  Assert.AreEqual('', mFake.Asked.Config);
end;

procedure TLspExeSizeTests.HostErrorBecomesInvalidParams;
var
  mFake: TFakeSizes;
  mSizes: ILspExeSize;
begin
  mFake := TFakeSizes.Create;
  mSizes := mFake;
  mFake.Failure := 'kaputt';
  Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, CodeOfAsk(mSizes, '[{"project":"P"}]'));
end;

procedure TLspExeSizeTests.RefusesMissingProject;
var
  mSizes: ILspExeSize;
begin
  mSizes := TFakeSizes.Create;
  Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, CodeOfAsk(mSizes, '[{}]'));
end;

procedure TLspExeSizeTests.WithoutHostRequestFails;
begin
  Assert.AreEqual(TJsonRpcErrorCode.cRequestFailed, CodeOfAsk(nil, '[{"project":"P"}]'));
end;

end.
