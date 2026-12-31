unit Atlas.Tests.CancelAfter;

// Testhilfe: Abbruchsignal einer Anfrage, das nach einer Zahl von Abfragen ausgelöst wird, für Befehle, die zwischen
// ihren Schritten nach dem Abbruch fragen, und das Signal einer Anfrage ohne Client.

interface

uses
  Atlas.Common.JsonRpc.Contract;

type
  /// <summary>Abbruchsignal, das nach AAfter Abfragen ausgelöst wird.</summary>
  TCancelAfter = class(TInterfacedObject, IJsonRpcCancellationToken)
  private
    FAfter: Integer;
    FAsked: Integer;
  public
    /// <summary>AAfter: so viele Abfragen bleiben ohne Abbruch.</summary>
    constructor Create(AAfter: Integer);
    /// <inheritdoc/>
    function IsCancellationRequested: Boolean;
    /// <inheritdoc/>
    procedure ThrowIfCancellationRequested;
  end;

/// <summary>Token einer Anfrage, deren Client nicht mehr da ist.</summary>
function OrphanedToken: IJsonRpcCancellationToken;

implementation

uses
  Atlas.Common.JsonRpc.PendingRequests;

function OrphanedToken: IJsonRpcCancellationToken;
var
  mSource: TJsonRpcCancellation;
begin
  mSource := TJsonRpcCancellation.Create;
  Result := mSource;
  mSource.Orphan;
end;

constructor TCancelAfter.Create(AAfter: Integer);
begin
  inherited Create;
  FAfter := AAfter;
end;

function TCancelAfter.IsCancellationRequested: Boolean;
begin
  Inc(FAsked);
  Result := FAsked > FAfter;
end;

procedure TCancelAfter.ThrowIfCancellationRequested;
begin
  if IsCancellationRequested then
  begin
    raise EJsonRpcRequestCancelled.Create;
  end;
end;

end.
