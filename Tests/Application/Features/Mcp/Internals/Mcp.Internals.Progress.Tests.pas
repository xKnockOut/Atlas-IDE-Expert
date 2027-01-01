/// <summary>Tests von Mcp.Internals.Progress: Fortschritt eines Werkzeugaufrufs an den Client (#3932, #4003).</summary>
/// <remarks>
/// Über einen Server mit einem Werkzeug, das zwei Schritte meldet, und eine Verbindung, die Benachrichtigungen nur
/// merkt: Token als Zahl und als Zeichenkette, Aufruf ohne Token, Server ohne Verbindung, Token endet mit dem
/// Aufruf.</remarks>
unit Mcp.Internals.Progress.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests der Klasse TMcpProgress.</summary>
  [TestFixture]
  TMcpProgressTests = class
  public
    /// <summary>Jeder Schritt mit Token, Nummer, Schätzung und Text; das Token behält seine Art.</summary>
    [Test]
    [TestCase('Zahl', '7')]
    [TestCase('Text', '"abc"')]
    procedure ReportsStepsWithToken(const AToken: string);
    /// <summary>Ohne Token fragt der Client nicht nach Fortschritt.</summary>
    [Test]
    procedure SilentWithoutToken;
    /// <summary>Server ohne Rückweg zum Client: kein Melder.</summary>
    [Test]
    procedure NoReporterWithoutConnection;
    /// <summary>Nach dem Aufruf gilt das Token nicht weiter.</summary>
    [Test]
    procedure TokenEndsWithTheCall;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.JsonRpc.Contract.Outgoing,
  Mcp.Internals.Progress,
  Mcp.Internals.Server;

const
  cTool = 'lang';

type
  /// <summary>Verbindung zum Client, die Benachrichtigungen als „Methode Parameter“ merkt.</summary>
  TRecordingOutgoing = class(TInterfacedObject, IJsonRpcOutgoing)
  public
    /// <summary>Gemerkte Benachrichtigungen in ihrer Reihenfolge.</summary>
    Notes: TArray<string>;
    /// <summary>Keine Antwort gehört dieser Verbindung.</summary>
    function Observe(AMessage: TJSONObject): Boolean;
    /// <summary>Der Client antwortet nie.</summary>
    function Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
      out AResponse: TJSONObject): TJsonRpcOutgoingOutcome;
    /// <summary>Merkt die Benachrichtigung.</summary>
    procedure Notify(const AMethod: string; AParams: TJSONValue);
    /// <summary>Nichts zu tun.</summary>
    procedure CloseAll;
  end;

function TRecordingOutgoing.Observe(AMessage: TJSONObject): Boolean;
begin
  Result := False;
end;

function TRecordingOutgoing.Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
  out AResponse: TJSONObject): TJsonRpcOutgoingOutcome;
begin
  AParams.Free;
  AResponse := nil;
  Result := TJsonRpcOutgoingOutcome.Closed;
end;

procedure TRecordingOutgoing.Notify(const AMethod: string; AParams: TJSONValue);
begin
  Notes := Notes + [AMethod + ' ' + AParams.ToJSON([])];
  AParams.Free;
end;

procedure TRecordingOutgoing.CloseAll;
begin
  // Es gibt keine wartende Anfrage.
end;

/// <summary>Ruft über AOutgoing das Werkzeug cTool auf, das zwei von etwa fünf Schritten meldet; AMeta steht als
/// _meta in den Parametern, '' = ohne.</summary>
procedure CallTool(const AOutgoing: IJsonRpcOutgoing; const AMeta: string);
var
  mServer: TMcpServer;
  mDispatcher: TJsonRpcDispatcher;
  mMessage: TJSONObject;
  mMeta: string;
begin
  mMeta := AMeta;
  if mMeta <> '' then
  begin
    mMeta := ',"_meta":' + mMeta;
  end;
  mMessage := nil;
  mDispatcher := TJsonRpcDispatcher.Create;
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mServer.Outgoing := AOutgoing;
    mServer.AddTool(cTool, 'Dauert', '{"type":"object"}',
      function(const AArguments: TJSONObject): string
      var
        mReport: TProc<Integer, Integer>;
      begin
        Result := 'fertig';
        mReport := TMcpProgress.Reporter(AOutgoing);
        if Assigned(mReport) then
        begin
          mReport(1, 5);
          mReport(2, 5);
        end;
      end);
    mServer.Attach(mDispatcher);
    mMessage := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"' + cTool +
      '","arguments":{}' + mMeta + '}}') as TJSONObject;
    mDispatcher.DispatchMessage(mMessage).Free;
  finally
    mMessage.Free;
    mServer.Free;
    mDispatcher.Free;
  end;
end;

{ TMcpProgressTests }

procedure TMcpProgressTests.ReportsStepsWithToken(const AToken: string);
var
  mRecorder: TRecordingOutgoing;
  mOutgoing: IJsonRpcOutgoing;
begin
  mRecorder := TRecordingOutgoing.Create;
  mOutgoing := mRecorder;
  CallTool(mOutgoing, '{"progressToken":' + AToken + '}');
  Assert.AreEqual(2, Integer(Length(mRecorder.Notes)));
  Assert.IsTrue(mRecorder.Notes[0].StartsWith('notifications/progress {"progressToken":' + AToken +
    ',"progress":1,"total":5,"message":"'), mRecorder.Notes[0]);
  Assert.IsTrue(mRecorder.Notes[1].Contains('"progress":2,'), mRecorder.Notes[1]);
end;

procedure TMcpProgressTests.SilentWithoutToken;
var
  mRecorder: TRecordingOutgoing;
  mOutgoing: IJsonRpcOutgoing;
begin
  mRecorder := TRecordingOutgoing.Create;
  mOutgoing := mRecorder;
  CallTool(mOutgoing, '');
  CallTool(mOutgoing, '{"progressToken":null}');
  Assert.AreEqual(0, Integer(Length(mRecorder.Notes)));
end;

procedure TMcpProgressTests.NoReporterWithoutConnection;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.ParseJSONValue('{"_meta":{"progressToken":1}}') as TJSONObject;
  try
    TMcpProgress.During(mParams,
      procedure
      begin
        Assert.IsTrue(TMcpProgress.Wanted);
        Assert.IsFalse(Assigned(TMcpProgress.Reporter(nil)));
      end);
    Assert.IsFalse(TMcpProgress.Wanted);
  finally
    mParams.Free;
  end;
end;

procedure TMcpProgressTests.TokenEndsWithTheCall;
var
  mRecorder: TRecordingOutgoing;
  mOutgoing: IJsonRpcOutgoing;
begin
  mRecorder := TRecordingOutgoing.Create;
  mOutgoing := mRecorder;
  CallTool(mOutgoing, '{"progressToken":1}');
  Assert.IsFalse(Assigned(TMcpProgress.Reporter(mOutgoing)));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpProgressTests);

end.
