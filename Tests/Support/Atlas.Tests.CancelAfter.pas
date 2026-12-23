unit Atlas.Tests.CancelAfter;

// Testhilfe: Abbruchsignal einer Anfrage, das nach einer Zahl von Abfragen ausgelöst wird, für Befehle, die zwischen
// ihren Schritten nach dem Abbruch fragen.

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

implementation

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
