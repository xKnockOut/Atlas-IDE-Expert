unit Atlas.Tests.OutgoingFake;

// Testhilfe: eigene Anfragen des Servers an den Client (IJsonRpcOutgoing) mit fester Antwort, ohne Transport.

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract.Outgoing;

type
  /// <summary>Antwortet auf jede Anfrage mit AOutcome und, bei Answered, mit AResponse.</summary>
  TFixedOutgoing = class(TInterfacedObject, IJsonRpcOutgoing)
  private
    FOutcome: TJsonRpcOutgoingOutcome;
    FResponse: string;
  public
    constructor Create(AOutcome: TJsonRpcOutgoingOutcome; const AResponse: string);
    /// <inheritdoc/>
    function Observe(AMessage: TJSONObject): Boolean;
    /// <inheritdoc/>
    function Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
      out AResponse: TJSONObject): TJsonRpcOutgoingOutcome;
    /// <inheritdoc/>
    procedure Notify(const AMethod: string; AParams: TJSONValue);
    /// <inheritdoc/>
    procedure CloseAll;
  end;

implementation

{ TFixedOutgoing }

constructor TFixedOutgoing.Create(AOutcome: TJsonRpcOutgoingOutcome; const AResponse: string);
begin
  inherited Create;
  FOutcome := AOutcome;
  FResponse := AResponse;
end;

function TFixedOutgoing.Observe(AMessage: TJSONObject): Boolean;
begin
  Result := False;
end;

function TFixedOutgoing.Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
  out AResponse: TJSONObject): TJsonRpcOutgoingOutcome;
begin
  AParams.Free;
  AResponse := nil;
  if FOutcome = TJsonRpcOutgoingOutcome.Answered then
  begin
    AResponse := TJSONObject.ParseJSONValue(FResponse) as TJSONObject;
  end;
  Result := FOutcome;
end;

procedure TFixedOutgoing.Notify(const AMethod: string; AParams: TJSONValue);
begin
  AParams.Free;
end;

procedure TFixedOutgoing.CloseAll;
begin
  // Keine offenen Anfragen: Request antwortet sofort.
end;

end.
