unit Lsp.Adapters.Commands.Tests;

// Befehle über workspace/executeCommand: Handler mit Abbruchsignal bekommen das
// Token der Anfrage, ohne ausdrückliches Token das der laufenden Anfrage
// (TJsonRpcCurrentRequest); normale Handler laufen unverändert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspCommandsTests = class
  public
    [Test]
    procedure CancellableHandlerGetsToken;
    [Test]
    procedure ExecuteTakesCurrentRequestToken;
    [Test]
    procedure PlainHandlerStillRuns;
    [Test]
    procedure ConcurrentCancellableIsConcurrent;
    [Test]
    procedure UnknownCommandRaises;
    /// <summary>Änderungen an einer Datei mit Merge-Konflikt lehnt Execute ab, im Feld edit und als Ergebnis selbst;
    /// gelöschte Dateien zählen, neue und saubere nicht.</summary>
    [Test]
    procedure RefusesEditsOfConflictedFiles;
    /// <summary>Ein Feature meldet seine Befehle über IServerCommandRegistrar an; die Interface-Referenz gibt die
    /// Tabelle nicht frei.</summary>
    [Test]
    procedure FeatureRegistersThroughRegistrar;
    /// <summary>Attach meldet workspace/executeCommand an; der Verteiler führt den Befehl aus.</summary>
    [Test]
    procedure DispatcherRunsCommand;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.JsonRpc.Dispatcher,
  Lsp.Adapters.Commands;

type
  /// <summary>Abbruchsignal, das nur zum Vergleich dient.</summary>
  TProbeToken = class(TInterfacedObject, IJsonRpcCancellationToken)
  public
    function IsCancellationRequested: Boolean;
    procedure ThrowIfCancellationRequested;
  end;

  /// <summary>Feature mit einem Befehl in der Reihenfolge und einem nebenläufigen.</summary>
  TProbeFeature = class(TInterfacedObject, IServerCommandFeature)
  private
    function Answer(const AArguments: TJSONArray): TJSONValue;
  public
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

{ TProbeFeature }

procedure TProbeFeature.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register('atlas.ordered', Answer);
  ARegistrar.RegisterConcurrent('atlas.concurrent', Answer);
end;

function TProbeFeature.Answer(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TJSONString.Create('ok');
end;

{ TProbeToken }

function TProbeToken.IsCancellationRequested: Boolean;
begin
  Result := False;
end;

procedure TProbeToken.ThrowIfCancellationRequested;
begin
end;

/// <summary>Handler, der das erhaltene Token in AReceived ablegt.</summary>
function Recorder(var AReceived: IJsonRpcCancellationToken): TServerCancellableCommandHandler;
var
  mReceived: ^IJsonRpcCancellationToken;
begin
  mReceived := @AReceived;
  Result :=
    function(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      mReceived^ := ACancellation;
      Result := TJSONTrue.Create;
    end;
end;

{ TLspCommandsTests }

procedure TLspCommandsTests.CancellableHandlerGetsToken;
var
  mCommands: TLspCommands;
  mToken, mReceived: IJsonRpcCancellationToken;
begin
  mToken := TProbeToken.Create;
  mReceived := nil;
  mCommands := TLspCommands.Create;
  try
    mCommands.RegisterCancellable('atlas.test', Recorder(mReceived));
    mCommands.Execute('atlas.test', nil, mToken).Free;
    Assert.AreSame(mToken, mReceived);
  finally
    mCommands.Free;
    mReceived := nil;
    mToken := nil;
  end;
end;

procedure TLspCommandsTests.ExecuteTakesCurrentRequestToken;
var
  mCommands: TLspCommands;
  mToken, mReceived: IJsonRpcCancellationToken;
  mPrevious: Pointer;
begin
  mToken := TProbeToken.Create;
  mReceived := nil;
  mCommands := TLspCommands.Create;
  try
    mCommands.RegisterCancellable('atlas.test', Recorder(mReceived));
    // Außerhalb einer Anfrage: kein Token.
    mCommands.Execute('atlas.test', nil).Free;
    Assert.IsNull(mReceived);
    mPrevious := TJsonRpcCurrentRequest.Enter(mToken);
    try
      mCommands.Execute('atlas.test', nil).Free;
    finally
      TJsonRpcCurrentRequest.Leave(mPrevious);
    end;
    Assert.AreSame(mToken, mReceived);
  finally
    mCommands.Free;
    mReceived := nil;
    mToken := nil;
  end;
end;

procedure TLspCommandsTests.PlainHandlerStillRuns;
var
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mReply: TJSONValue;
  mToken: IJsonRpcCancellationToken;
begin
  mCommands := TLspCommands.Create;
  try
    mCommands.Register('atlas.plain',
      function(const AArguments: TJSONArray): TJSONValue
      begin
        Result := TJSONString.Create(AArguments.Items[0].Value);
      end);
    mArguments := TJSONArray.Create;
    try
      mArguments.Add('x');
      // Nicht TProbeToken.Create direkt an den const-Interface-Parameter: Delphi zählt dann nie hoch und gibt
      // das Objekt nicht frei (Leck).
      mToken := TProbeToken.Create;
      mReply := mCommands.Execute('atlas.plain', mArguments, mToken);
      try
        Assert.AreEqual('x', mReply.Value);
      finally
        mReply.Free;
      end;
    finally
      mArguments.Free;
    end;
    // Ohne Ergebnis antwortet der Befehl mit null.
    mCommands.Register('atlas.nothing',
      function(const AArguments: TJSONArray): TJSONValue
      begin
        Result := nil;
      end);
    mReply := mCommands.Execute('atlas.nothing', nil);
    try
      Assert.IsTrue(mReply is TJSONNull);
    finally
      mReply.Free;
    end;
  finally
    mCommands.Free;
  end;
end;

procedure TLspCommandsTests.ConcurrentCancellableIsConcurrent;
var
  mCommands: TLspCommands;
  mReceived: IJsonRpcCancellationToken;
  mCapability: TJSONObject;
begin
  mReceived := nil;
  mCommands := TLspCommands.Create;
  try
    mCommands.RegisterConcurrentCancellable('atlas.read', Recorder(mReceived));
    mCommands.RegisterCancellable('atlas.write', Recorder(mReceived));
    Assert.IsTrue(mCommands.IsConcurrentCommand('atlas.read'));
    Assert.IsFalse(mCommands.IsConcurrentCommand('atlas.write'));
    mCapability := mCommands.Capability;
    try
      Assert.AreEqual('["atlas.read","atlas.write"]', mCapability.GetValue('commands').ToJSON);
    finally
      mCapability.Free;
    end;
  finally
    mCommands.Free;
    mReceived := nil;
  end;
end;

procedure TLspCommandsTests.UnknownCommandRaises;
var
  mCommands: TLspCommands;
begin
  mCommands := TLspCommands.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        mCommands.Execute('atlas.unknown', nil, nil).Free;
      end,
      EJsonRpcError);
  finally
    mCommands.Free;
  end;
end;

/// <summary>Texte: Nur Konflikt.pas enthält Marken.</summary>
function ConflictReader: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := 'unit U;'#10'end.';
      if AFileName.Contains('Konflikt') then
      begin
        AText := '<<<<<<< HEAD'#10'A'#10'======='#10'B'#10'>>>>>>> x'#10;
      end;
      Result := True;
    end;
end;

/// <summary>Meldung, mit der ein Befehl mit dem Ergebnis AResult (JSON) abgelehnt wird; '' wenn er durchgeht.</summary>
function RefusalOf(const AResult: string): string;
var
  mCommands: TLspCommands;
  mResult: string;
begin
  Result := '';
  mResult := AResult;
  mCommands := TLspCommands.Create;
  try
    // Mit (): ConflictReader liefert eine Methodenreferenz, ohne Klammern sieht Delphi die Funktion selbst (E2010).
    mCommands.ReadText := ConflictReader();
    mCommands.Register('atlas.change',
      function(const AArguments: TJSONArray): TJSONValue
      begin
        Result := TJSONObject.ParseJSONValue(mResult);
      end);
    try
      mCommands.Execute('atlas.change', nil, nil).Free;
    except
      on E: EJsonRpcError do
      begin
        Result := E.Message;
      end;
    end;
  finally
    mCommands.Free;
  end;
end;

procedure TLspCommandsTests.RefusesEditsOfConflictedFiles;
const
  cRange = '{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}';
  cEdits = '[{"range":' + cRange + ',"newText":"x"}]';
  cClean = '{"documentChanges":[{"kind":"create","uri":"file:///p/Konflikt.pas"},{"textDocument":{"uri":' +
    '"file:///p/Sauber.pas"},"edits":' + cEdits + '}]}';
begin
  Assert.Contains(RefusalOf('{"edit":{"changes":{"file:///p/Konflikt.pas":' + cEdits + '}}}'), 'Konflikt.pas');
  Assert.Contains(RefusalOf('{"edit":{"documentChanges":[{"textDocument":{"uri":"file:///p/Konflikt.pas"},"edits":' +
    cEdits + '}]}}'), 'Konflikt.pas');
  Assert.Contains(RefusalOf('{"documentChanges":[{"kind":"delete","uri":"file:///p/Konflikt.pas"}]}'), 'Konflikt.pas');
  Assert.AreEqual('', RefusalOf('{"edit":' + cClean + '}'));
  Assert.AreEqual('', RefusalOf('{"edit":null,"changes":[{"file":"Konflikt.pas"}]}'));
  Assert.AreEqual('', RefusalOf('null'));
end;

procedure TLspCommandsTests.FeatureRegistersThroughRegistrar;
var
  mCommands: TLspCommands;
  mFeature: IServerCommandFeature;
  mReply: TJSONValue;
begin
  mFeature := TProbeFeature.Create;
  mCommands := TLspCommands.Create;
  try
    mFeature.RegisterCommands(mCommands);
    Assert.IsFalse(mCommands.IsConcurrentCommand('atlas.ordered'));
    Assert.IsTrue(mCommands.IsConcurrentCommand('atlas.concurrent'));
    mReply := mCommands.Execute('atlas.ordered', nil);
    try
      Assert.AreEqual('ok', mReply.Value);
    finally
      mReply.Free;
    end;
  finally
    mCommands.Free;
  end;
end;

procedure TLspCommandsTests.DispatcherRunsCommand;
var
  mCommands: TLspCommands;
  mDispatcher: TJsonRpcDispatcher;
  mFeature: IServerCommandFeature;
  mMessage, mResponse: TJSONObject;
begin
  mFeature := TProbeFeature.Create;
  mCommands := TLspCommands.Create;
  mDispatcher := TJsonRpcDispatcher.Create;
  try
    mFeature.RegisterCommands(mCommands);
    mCommands.Attach(mDispatcher);
    mMessage := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":1,"method":"workspace/executeCommand",' +
      '"params":{"command":"atlas.ordered"}}') as TJSONObject;
    try
      mResponse := mDispatcher.DispatchMessage(mMessage);
      try
        Assert.AreEqual('ok', mResponse.GetValue<string>('result'));
      finally
        mResponse.Free;
      end;
    finally
      mMessage.Free;
    end;
  finally
    mDispatcher.Free;
    mCommands.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCommandsTests);

end.
