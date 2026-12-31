unit Adapters.Diagnostics.Requests.Tests;

// Zeilen des Diagnoselogs je Anfrage (#647): Dokument als Kurz-ID mit Version und Länge, Ergebnis, Zeitlimit gegen
// Abbruch, Stand des Indexaufbaus; nach Close und bei abgeschaltetem Log keine Zeile.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDiagnosticRequestObserverTests = class
  public
    [Test]
    procedure DocumentAndPositionAreDescribed;
    [Test]
    procedure OutcomeFollowsTheResult;
    [Test]
    procedure CancelAfterTheLimitIsATimeout;
    [Test]
    procedure IndexLoadingIsReported;
    [Test]
    procedure ClosedOrDisabledWritesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Diagnostics.Contract,
  Adapters.Diagnostics.Requests;

const
  cUri = 'file:///C:/P/GeheimeUnit.pas';

type
  ILogProbe = interface(IDiagnosticLog)
    ['{0B6E6E0C-6F57-4E0B-9D0E-52C1A7B4D9F1}']
    function Requests: TArray<TDiagnosticRequest>;
  end;

  /// <summary>Merkt sich die Anfragezeilen; alles andere bleibt ohne Wirkung.</summary>
  TLogProbe = class(TInterfacedObject, IDiagnosticLog, ILogProbe)
  private
    FRequests: TArray<TDiagnosticRequest>;
    FEnabled: Boolean;
  public
    constructor Create;
    procedure LogRequest(const ARequest: TDiagnosticRequest);
    procedure LogStart(const AVersion: string; const AProcess: TDiagnosticProcess);
    procedure LogEnd(AReason: TDiagnosticEndReason; AExitCode: Integer; const AProcess: TDiagnosticProcess;
      const AException, AStack: string); overload;
    procedure LogEnd(AReason: TDiagnosticEndReason; AExitCode: Integer; const AProcess: TDiagnosticProcess;
      const AException: string); overload;
    procedure LogEnd(AReason: TDiagnosticEndReason; AExitCode: Integer;
      const AProcess: TDiagnosticProcess); overload;
    procedure LogEvent(const AText: string);
    procedure Configure(AEnabled: Boolean);
    function Enabled: Boolean;
    function Dropped: Integer;
    function Requests: TArray<TDiagnosticRequest>;
  end;

constructor TLogProbe.Create;
begin
  inherited Create;
  FEnabled := True;
end;

procedure TLogProbe.LogRequest(const ARequest: TDiagnosticRequest);
begin
  FRequests := FRequests + [ARequest];
end;

procedure TLogProbe.LogStart(const AVersion: string; const AProcess: TDiagnosticProcess);
begin
  // Der Beobachter meldet keinen Start.
end;

procedure TLogProbe.LogEnd(AReason: TDiagnosticEndReason; AExitCode: Integer; const AProcess: TDiagnosticProcess;
  const AException, AStack: string);
begin
  // Der Beobachter meldet kein Ende.
end;

procedure TLogProbe.LogEnd(AReason: TDiagnosticEndReason; AExitCode: Integer; const AProcess: TDiagnosticProcess;
  const AException: string);
begin
  LogEnd(AReason, AExitCode, AProcess, AException, '');
end;

procedure TLogProbe.LogEnd(AReason: TDiagnosticEndReason; AExitCode: Integer; const AProcess: TDiagnosticProcess);
begin
  LogEnd(AReason, AExitCode, AProcess, '', '');
end;

procedure TLogProbe.LogEvent(const AText: string);
begin
  // Der Beobachter schreibt keine freien Ereignisse.
end;

procedure TLogProbe.Configure(AEnabled: Boolean);
begin
  FEnabled := AEnabled;
end;

function TLogProbe.Enabled: Boolean;
begin
  Result := FEnabled;
end;

function TLogProbe.Dropped: Integer;
begin
  Result := 0;
end;

function TLogProbe.Requests: TArray<TDiagnosticRequest>;
begin
  Result := FRequests;
end;

/// <summary>Meldet eine Anfrage hover mit Parametern AParams, Ergebnis AResult und Fehler AError; gibt alle drei
/// frei.</summary>
procedure Report(const AObserver: IJsonRpcRequestObserver; const AParams, AResult: string; AError: Exception;
  AElapsedMs: Int64);
var
  mParams, mResult: TJSONValue;
begin
  mParams := TJSONObject.ParseJSONValue(AParams);
  mResult := TJSONObject.ParseJSONValue(AResult);
  try
    AObserver.Started('textDocument/hover');
    AObserver.Finished('textDocument/hover', mParams, mResult, AError, 0, AElapsedMs);
  finally
    AError.Free;
    mResult.Free;
    mParams.Free;
  end;
end;

{ TDiagnosticRequestObserverTests }

procedure TDiagnosticRequestObserverTests.DocumentAndPositionAreDescribed;
var
  mLog: ILogProbe;
  mDocuments: IDocumentStore;
  mObserver: IJsonRpcRequestObserver;
  mRequest: TDiagnosticRequest;
begin
  mLog := TLogProbe.Create;
  mDocuments := TDocumentStore.Create;
  mDocuments.Open(cUri, 'pascal', 4, 'unit A;');
  mObserver := TDiagnosticRequestObserver.Create(mLog, mDocuments, nil);
  Report(mObserver, '{"textDocument":{"uri":"' + cUri + '"},"position":{"line":2,"character":5}}', '[1,2]', nil, 7);
  Assert.AreEqual(1, Integer(Length(mLog.Requests)));
  mRequest := mLog.Requests[0];
  Assert.StartsWith('doc#', mRequest.Document);
  Assert.AreEqual(4, mRequest.Version);
  Assert.AreEqual(7, mRequest.Length_);
  Assert.AreEqual(8, Integer(Length(mRequest.Checksum)));
  Assert.AreEqual(2, mRequest.Line);
  Assert.AreEqual(5, mRequest.Column);
  Assert.AreEqual(Int64(7), mRequest.ElapsedMs);
  Assert.AreEqual(2, mRequest.Count);
end;

procedure TDiagnosticRequestObserverTests.OutcomeFollowsTheResult;
var
  mLog: ILogProbe;
  mObserver: IJsonRpcRequestObserver;
begin
  mLog := TLogProbe.Create;
  mObserver := TDiagnosticRequestObserver.Create(mLog, nil, nil);
  Report(mObserver, '{}', '{"items":[1,2,3]}', nil, 1);
  Report(mObserver, '{}', 'null', nil, 1);
  Report(mObserver, '{}', 'null', EConvertError.Create('x'), 1);
  Report(mObserver, '{}', 'null', EJsonRpcError.Create(TJsonRpcErrorCode.cContentModified, 'x'), 1);
  Assert.AreEqual(4, Integer(Length(mLog.Requests)));
  Assert.IsTrue(mLog.Requests[0].Outcome = TDiagnosticOutcome.Ok, 'mit Einträgen');
  Assert.AreEqual(3, mLog.Requests[0].Count);
  Assert.IsTrue(mLog.Requests[1].Outcome = TDiagnosticOutcome.Empty, 'null');
  Assert.IsTrue(mLog.Requests[2].Outcome = TDiagnosticOutcome.Error, 'Ausnahme');
  Assert.AreEqual('EConvertError', mLog.Requests[2].Reason);
  Assert.IsTrue(mLog.Requests[3].Outcome = TDiagnosticOutcome.Cancelled, 'Dokument geändert');
end;

procedure TDiagnosticRequestObserverTests.CancelAfterTheLimitIsATimeout;
var
  mLog: ILogProbe;
  mAdapter: TDiagnosticRequestObserver;
  mObserver: IJsonRpcRequestObserver;
begin
  mLog := TLogProbe.Create;
  mAdapter := TDiagnosticRequestObserver.Create(mLog, nil, nil);
  mObserver := mAdapter;
  mAdapter.TimeoutMs :=
    function: Cardinal
    begin
      Result := 1000;
    end;
  Report(mObserver, '{}', 'null', EJsonRpcRequestCancelled.Create, 1000);
  Report(mObserver, '{}', 'null', EJsonRpcRequestCancelled.Create, 200);
  Assert.AreEqual(2, Integer(Length(mLog.Requests)));
  Assert.IsTrue(mLog.Requests[0].Outcome = TDiagnosticOutcome.Timeout, 'am Zeitlimit');
  Assert.IsTrue(mLog.Requests[1].Outcome = TDiagnosticOutcome.Cancelled, 'vorher');
end;

procedure TDiagnosticRequestObserverTests.IndexLoadingIsReported;
var
  mLog: ILogProbe;
  mAdapter: TDiagnosticRequestObserver;
  mObserver: IJsonRpcRequestObserver;
begin
  mLog := TLogProbe.Create;
  mAdapter := TDiagnosticRequestObserver.Create(mLog, nil, nil);
  mObserver := mAdapter;
  Report(mObserver, '{}', 'null', nil, 1);
  mAdapter.IndexLoading :=
    function: Integer
    begin
      Result := 42;
    end;
  Report(mObserver, '{}', 'null', nil, 1);
  Assert.AreEqual(2, Integer(Length(mLog.Requests)));
  Assert.AreEqual(-1, mLog.Requests[0].IndexLoading, 'ohne Aufbau');
  Assert.AreEqual(42, mLog.Requests[1].IndexLoading);
end;

procedure TDiagnosticRequestObserverTests.ClosedOrDisabledWritesNothing;
var
  mLog: ILogProbe;
  mAdapter: TDiagnosticRequestObserver;
  mObserver: IJsonRpcRequestObserver;
begin
  mLog := TLogProbe.Create;
  mAdapter := TDiagnosticRequestObserver.Create(mLog, nil, nil);
  mObserver := mAdapter;
  mLog.Configure(False);
  Report(mObserver, '{}', 'null', nil, 1);
  Assert.AreEqual(0, Integer(Length(mLog.Requests)), 'abgeschaltet');
  mLog.Configure(True);
  mAdapter.Close;
  Report(mObserver, '{}', 'null', nil, 1);
  Assert.AreEqual(0, Integer(Length(mLog.Requests)), 'nach Close');
end;

initialization
  TDUnitX.RegisterTestFixture(TDiagnosticRequestObserverTests);

end.
