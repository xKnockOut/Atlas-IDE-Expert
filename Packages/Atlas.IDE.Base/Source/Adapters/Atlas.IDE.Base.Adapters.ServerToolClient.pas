/// <summary>Clientseite eines Serverprozesses, der ein einzelnes MCP-Werkzeug ausführt.</summary>
/// <remarks>
/// Clientseite eines Serverprozesses mit --mcp, der ein einzelnes Werkzeug ausführt (#3932, #4003): initialize,
/// notifications/initialized und tools/call senden, notifications/progress melden, Rückfragen (elicitation/create)
/// mit der ersten Antwort bestätigen oder ablehnen und das Ergebnis genau einmal liefern. MCP trennt Nachrichten mit
/// Zeilenenden, anders als LSP. Die Ereignisse kommen im Lese-Thread des Prozesses.</remarks>
unit Atlas.IDE.Base.Adapters.ServerToolClient;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.JSON,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Base.Core.Session.ServerTools;

type
  /// <summary>Clientseite für genau einen Aufruf; der Konstruktor sendet initialize.</summary>
  TAtlasServerToolClient = class(TInterfacedObject, IAtlasLspConnection)
  private type
    {$SCOPEDENUMS ON}
    /// <summary>initialize gesendet, Werkzeug aufgerufen, Ergebnis geliefert.</summary>
    TState = (Starting, Calling, Finished);
    {$SCOPEDENUMS OFF}
  private
    /// <summary>Schützt FState und FCancelled: Cancel kommt aus dem Hauptthread.</summary>
    FLock: TCriticalSection;
    FCall: TAtlasServerToolCall;
    FSend: TLspSendProc;
    FState: TState;
    FCancelled: Boolean;
    /// <summary>Angefangene Zeile; nur im Lese-Thread.</summary>
    FRest: TBytes;
    /// <summary>Sendet AMessage als eine Zeile und gibt sie frei.</summary>
    procedure Send(AMessage: TJSONObject);
    /// <summary>Verarbeitet eine Zeile des Servers; Zeilen ohne JSON-Objekt zählen nicht.</summary>
    procedure Handle(const ALine: string);
    /// <summary>Antwort AMessage des Servers auf initialize oder tools/call.</summary>
    procedure HandleResponse(AMessage: TJSONObject);
    /// <summary>Anfrage AMessage des Servers beantworten: elicitation/create, ping, sonst ablehnen.</summary>
    procedure HandleRequest(AMessage: TJSONObject; const AMethod: string);
    /// <summary>Werkzeug aufrufen; nach einem Cancel stattdessen beenden.</summary>
    procedure CallTool;
    /// <summary>Ergebnis genau einmal liefern; nach einem Cancel ist jedes Ende ohne Antwort ein Abbruch.</summary>
    procedure Finish(AOutcome: TAtlasServerToolOutcome; const AText: string);
  public
    /// <summary>Verbindung für ACall; ASend schreibt an den Server.</summary>
    constructor Create(const ACall: TAtlasServerToolCall; const ASend: TLspSendProc);
    destructor Destroy; override;
    /// <summary>Werkzeug abbrechen: Läuft es, antwortet der Server danach; sonst ruft der Client es nicht mehr auf.
    /// Aus jedem Thread, mehrfach erlaubt.</summary>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Receive(const ABytes: TBytes; ACount: Integer);
    /// <inheritdoc/>
    procedure CloseWith(const AInfo: TLspCloseInfo);
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function IsClosed: Boolean;
  end;

/// <summary>Clientseite von ACall für TAtlasServerTools; ASend schreibt an den Server.</summary>
function NewServerToolClient(const ACall: TAtlasServerToolCall; const ASend: TLspSendProc): TAtlasToolClient;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json;

const
  cVersion = '2025-06-18';
  cClientName = 'Atlas IDE Expert';
  /// <summary>Kennungen der beiden Anfragen; die des Aufrufs ist auch der Schlüssel seines Fortschritts.</summary>
  cInitializeId = 1;
  cCallId = 2;
  cMethodNotFound = -32601;
  cLineEnd = 10;
  /// <summary>Feld der Antwort in einer Rückfrage des Servers.</summary>
  cAnswerField = 'answer';

/// <summary>Leere Nachricht des Protokolls. Der Aufrufer gibt sie frei.</summary>
function NewMessage: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('jsonrpc', '2.0');
end;

/// <summary>Nachricht AMethod mit AParams (gehört danach ihr). Der Aufrufer gibt sie frei.</summary>
function NewNotification(const AMethod: string; AParams: TJSONObject): TJSONObject;
begin
  Result := NewMessage;
  Result.AddPair('method', AMethod);
  Result.AddPair('params', AParams);
end;

/// <summary>Anfrage AId mit AMethod und AParams (gehört danach ihr). Der Aufrufer gibt sie frei.</summary>
function NewRequest(AId: Integer; const AMethod: string; AParams: TJSONObject): TJSONObject;
begin
  Result := NewNotification(AMethod, AParams);
  Result.AddPair('id', TJSONNumber.Create(AId));
end;

/// <summary>Parameter von initialize; elicitation meldet, dass dieser Client Rückfragen beantwortet.</summary>
function InitializeParams: TJSONObject;
var
  mCapabilities, mInfo: TJSONObject;
begin
  mCapabilities := TJSONObject.Create;
  mCapabilities.AddPair('elicitation', TJSONObject.Create);
  mInfo := TJSONObject.Create;
  mInfo.AddPair('name', cClientName);
  mInfo.AddPair('version', '1');
  Result := TJSONObject.Create;
  Result.AddPair('protocolVersion', cVersion);
  Result.AddPair('capabilities', mCapabilities);
  Result.AddPair('clientInfo', mInfo);
end;

/// <summary>Antwort auf die Rückfrage AParams: die erste angebotene Antwort, wenn AConfirmed, sonst abgelehnt. Der
/// Aufrufer gibt sie frei.</summary>
function ElicitationResult(AParams: TJSONObject; AConfirmed: Boolean): TJSONObject;
var
  mContent: TJSONObject;
  mAnswer: string;
begin
  mAnswer := TJsonRead.FirstText(TJsonRead.Items(TJsonRead.Obj(TJsonRead.Obj(TJsonRead.Obj(AParams,
    'requestedSchema'), 'properties'), cAnswerField), 'enum'));
  Result := TJSONObject.Create;
  if not AConfirmed or (mAnswer = '') then
  begin
    Result.AddPair('action', 'decline');
    Exit;
  end;
  mContent := TJSONObject.Create;
  mContent.AddPair(cAnswerField, mAnswer);
  Result.AddPair('action', 'accept');
  Result.AddPair('content', mContent);
end;

/// <summary>Text der Antwort AResult eines Werkzeugs: ihre Textteile, durch Zeilenenden getrennt.</summary>
function ToolText(AResult: TJSONObject): string;
var
  mItems: TJSONArray;
  mIndex: Integer;
  mText: string;
begin
  Result := '';
  mItems := TJsonRead.Items(AResult, 'content');
  if mItems = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    mText := TJsonRead.Text(TJsonRead.AsObject(mItems.Items[mIndex]), 'text');
    if (Result <> '') and (mText <> '') then
    begin
      Result := Result + sLineBreak;
    end;
    Result := Result + mText;
  end;
end;

function NewServerToolClient(const ACall: TAtlasServerToolCall; const ASend: TLspSendProc): TAtlasToolClient;
var
  mClient: TAtlasServerToolClient;
begin
  mClient := TAtlasServerToolClient.Create(ACall, ASend);
  Result.Connection := mClient;
  Result.Cancel :=
    procedure
    begin
      mClient.Cancel;
    end;
end;

{ TAtlasServerToolClient }

constructor TAtlasServerToolClient.Create(const ACall: TAtlasServerToolCall; const ASend: TLspSendProc);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FCall := ACall;
  FSend := ASend;
  Send(NewRequest(cInitializeId, 'initialize', InitializeParams));
end;

destructor TAtlasServerToolClient.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TAtlasServerToolClient.Send(AMessage: TJSONObject);
begin
  FSend(TEncoding.UTF8.GetBytes(TJsonBuild.TextAndFree(AMessage) + #10));
end;

procedure TAtlasServerToolClient.Receive(const ABytes: TBytes; ACount: Integer);
var
  mStart, mIndex: Integer;
begin
  mIndex := Length(FRest);
  FRest := FRest + Copy(ABytes, 0, ACount);
  mStart := 0;
  while mIndex < Length(FRest) do
  begin
    if FRest[mIndex] = cLineEnd then
    begin
      Handle(TEncoding.UTF8.GetString(FRest, mStart, mIndex - mStart));
      mStart := mIndex + 1;
    end;
    Inc(mIndex);
  end;
  FRest := Copy(FRest, mStart, Length(FRest) - mStart);
end;

procedure TAtlasServerToolClient.Handle(const ALine: string);
var
  mMessage: TJSONObject;
  mMethod: string;
begin
  mMessage := TJsonRead.ParseObject(ALine);
  try
    mMethod := TJsonRead.Text(mMessage, 'method');
    if mMessage = nil then
    begin
      Exit;
    end;
    if mMethod = '' then
    begin
      HandleResponse(mMessage);
    end
    else if TJsonRead.Value(mMessage, 'id') <> nil then
    begin
      HandleRequest(mMessage, mMethod);
    end
    else if (mMethod = 'notifications/progress') and Assigned(FCall.OnProgress) then
    begin
      FCall.OnProgress(TJsonRead.Int(TJsonRead.Obj(mMessage, 'params'), 'progress'),
        TJsonRead.Int(TJsonRead.Obj(mMessage, 'params'), 'total'));
    end;
  finally
    mMessage.Free;
  end;
end;

procedure TAtlasServerToolClient.HandleResponse(AMessage: TJSONObject);
var
  mResult: TJSONObject;
begin
  if TJsonRead.Obj(AMessage, 'error') <> nil then
  begin
    Finish(TAtlasServerToolOutcome.Failed, TJsonRead.Text(TJsonRead.Obj(AMessage, 'error'), 'message'));
    Exit;
  end;
  if TJsonRead.Int(AMessage, 'id') = cInitializeId then
  begin
    CallTool;
    Exit;
  end;
  mResult := TJsonRead.Obj(AMessage, 'result');
  if TJsonRead.Flag(mResult, 'isError') then
  begin
    Finish(TAtlasServerToolOutcome.Failed, ToolText(mResult));
  end
  else
  begin
    Finish(TAtlasServerToolOutcome.Answered, ToolText(mResult));
  end;
end;

procedure TAtlasServerToolClient.HandleRequest(AMessage: TJSONObject; const AMethod: string);
var
  mReply, mError: TJSONObject;
begin
  mReply := NewMessage;
  mReply.AddPair('id', TJsonRead.Value(AMessage, 'id').Clone as TJSONValue);
  if AMethod = 'elicitation/create' then
  begin
    mReply.AddPair('result', ElicitationResult(TJsonRead.Obj(AMessage, 'params'), FCall.Confirmed));
  end
  else if AMethod = 'ping' then
  begin
    mReply.AddPair('result', TJSONObject.Create);
  end
  else
  begin
    mError := TJSONObject.Create;
    mError.AddPair('code', TJSONNumber.Create(cMethodNotFound));
    mError.AddPair('message', AMethod);
    mReply.AddPair('error', mError);
  end;
  Send(mReply);
end;

procedure TAtlasServerToolClient.CallTool;
var
  mParams, mMeta: TJSONObject;
begin
  FLock.Acquire;
  try
    if FState <> TState.Starting then
    begin
      Exit;
    end;
    if not FCancelled then
    begin
      // Unter der Sperre: Ein Cancel danach findet den Aufruf schon gesendet und schickt seine Meldung hinterher.
      FState := TState.Calling;
      mMeta := TJSONObject.Create;
      mMeta.AddPair('progressToken', TJSONNumber.Create(cCallId));
      mParams := TJSONObject.Create;
      mParams.AddPair('name', FCall.Tool);
      mParams.AddPair('arguments', TJsonRead.ParseObjectOrEmpty(FCall.ArgumentsJson));
      mParams.AddPair('_meta', mMeta);
      Send(NewNotification('notifications/initialized', TJSONObject.Create));
      Send(NewRequest(cCallId, 'tools/call', mParams));
      Exit;
    end;
  finally
    FLock.Release;
  end;
  Finish(TAtlasServerToolOutcome.Cancelled, '');
end;

procedure TAtlasServerToolClient.Cancel;
var
  mParams: TJSONObject;
begin
  FLock.Acquire;
  try
    if not FCancelled and (FState = TState.Calling) then
    begin
      mParams := TJSONObject.Create;
      mParams.AddPair('requestId', TJSONNumber.Create(cCallId));
      Send(NewNotification('notifications/cancelled', mParams));
    end;
    FCancelled := True;
  finally
    FLock.Release;
  end;
end;

procedure TAtlasServerToolClient.Finish(AOutcome: TAtlasServerToolOutcome; const AText: string);
var
  mAnswer: TAtlasServerToolAnswer;
begin
  mAnswer.Outcome := AOutcome;
  mAnswer.Text := AText;
  FLock.Acquire;
  try
    if FState = TState.Finished then
    begin
      Exit;
    end;
    FState := TState.Finished;
    if FCancelled and (AOutcome <> TAtlasServerToolOutcome.Answered) then
    begin
      mAnswer.Outcome := TAtlasServerToolOutcome.Cancelled;
      mAnswer.Text := '';
    end;
  finally
    FLock.Release;
  end;
  FCall.OnDone(mAnswer);
end;

procedure TAtlasServerToolClient.CloseWith(const AInfo: TLspCloseInfo);
begin
  Close;
end;

procedure TAtlasServerToolClient.Close;
begin
  Finish(TAtlasServerToolOutcome.Disconnected, '');
end;

function TAtlasServerToolClient.IsClosed: Boolean;
begin
  FLock.Acquire;
  try
    Result := FState = TState.Finished;
  finally
    FLock.Release;
  end;
end;

end.
