unit Lsp.Adapters.RuntimeFiles.Tests;

// Tests für den Befehl atlas.server.runtimeFiles (#573): Anfrage aus den Argumenten (Pfad oder URI, Vorgaben),
// Antwort des Hosts unverändert, Fehler des Hosts als ungültige Argumente, fehlende Argumente, Befehl ohne Host.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspRuntimeFilesTests = class
  public
    [Test]
    procedure PassesRequestFromArguments;
    [Test]
    procedure ConfigAndPlatformAreOptional;
    [Test]
    procedure AnswerComesFromHost;
    [Test]
    procedure HostErrorBecomesInvalidParams;
    [Test]
    procedure RefusesMissingArguments;
    [Test]
    procedure RefusesMissingProject;
    [Test]
    procedure WithoutHostRequestFails;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Contract,
  Lsp.Adapters.RuntimeFiles;

type
  /// <summary>Host, der die Anfrage merkt und eine feste Antwort gibt.</summary>
  TFakeRuntimeFiles = class(TInterfacedObject, ILspRuntimeFiles)
  public
    Request: TLspRuntimeFilesRequest;
    Error: string;
    function Run(const ARequest: TLspRuntimeFilesRequest; out AJson, AError: string): Boolean;
  end;

function TFakeRuntimeFiles.Run(const ARequest: TLspRuntimeFilesRequest; out AJson, AError: string): Boolean;
begin
  Request := ARequest;
  AError := Error;
  AJson := '{"entries":[{"project":"P"}]}';
  Result := Error = '';
end;

/// <summary>Neuer Host als Interface: ein Objekt direkt an einen const-Interface-Parameter gegeben würde nie
/// freigegeben.</summary>
function NewHost(const AError: string = ''): ILspRuntimeFiles;
var
  mFake: TFakeRuntimeFiles;
begin
  mFake := TFakeRuntimeFiles.Create;
  mFake.Error := AError;
  Result := mFake;
end;

function Execute(const AFake: ILspRuntimeFiles; const AArguments: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := TLspRuntimeFiles.Execute(AFake, mArguments) as TJSONObject;
  finally
    mArguments.Free;
  end;
end;

function ErrorCodeOf(const AFake: ILspRuntimeFiles; const AArguments: string): Integer;
begin
  Result := 0;
  try
    Execute(AFake, AArguments).Free;
  except
    on E: EJsonRpcError do
    begin
      Result := E.Code;
    end;
  end;
end;

{ TLspRuntimeFilesTests }

procedure TLspRuntimeFilesTests.PassesRequestFromArguments;
var
  mFake: TFakeRuntimeFiles;
  mHold: ILspRuntimeFiles;
  mAnswer: TJSONObject;
begin
  mFake := TFakeRuntimeFiles.Create;
  mHold := mFake;
  mAnswer := Execute(mHold, '[{"project": "file:///C:/P/Kasse.dproj", "config": " Debug ", "platform": "Win64"}]');
  mAnswer.Free;
  Assert.AreEqual('C:\P\Kasse.dproj', mFake.Request.Project);
  Assert.AreEqual('Debug', mFake.Request.Config);
  Assert.AreEqual('Win64', mFake.Request.Platform);
end;

procedure TLspRuntimeFilesTests.ConfigAndPlatformAreOptional;
var
  mFake: TFakeRuntimeFiles;
  mHold: ILspRuntimeFiles;
  mAnswer: TJSONObject;
begin
  mFake := TFakeRuntimeFiles.Create;
  mHold := mFake;
  mAnswer := Execute(mHold, '[{"project": "C:\\P\\Kasse.dproj"}]');
  mAnswer.Free;
  Assert.AreEqual('', mFake.Request.Config);
  Assert.AreEqual('', mFake.Request.Platform);
end;

procedure TLspRuntimeFilesTests.AnswerComesFromHost;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Execute(NewHost, '[{"project": "C:\\P\\Kasse.dproj"}]');
  try
    Assert.AreEqual(1, Integer((mAnswer.GetValue('entries') as TJSONArray).Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspRuntimeFilesTests.HostErrorBecomesInvalidParams;
begin
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams),
    ErrorCodeOf(NewHost('Ziel nicht gefunden'), '[{"project": "C:\\P\\Kasse.dproj"}]'));
end;

procedure TLspRuntimeFilesTests.RefusesMissingArguments;
begin
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams), ErrorCodeOf(NewHost, '[]'));
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams), ErrorCodeOf(NewHost, '[1]'));
end;

procedure TLspRuntimeFilesTests.RefusesMissingProject;
begin
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams), ErrorCodeOf(NewHost,
    '[{"config": "Release"}]'));
end;

procedure TLspRuntimeFilesTests.WithoutHostRequestFails;
begin
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cRequestFailed), ErrorCodeOf(nil, '[{"project": "C:\\P\\K.dproj"}]'));
end;

end.
