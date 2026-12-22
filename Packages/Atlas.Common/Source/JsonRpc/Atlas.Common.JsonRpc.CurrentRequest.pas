/// <summary>Abbruchsignal der Anfrage, die im aktuellen Thread läuft, für tiefe Aufrufe ohne Token-Parameter.</summary>
/// <remarks>
/// Abbruchsignal der Anfrage, die im aktuellen Thread läuft.
/// Für tiefe Aufrufe ohne Token-Parameter, z. B. EnsureUnit über TEnsureUnitFunc
/// (rund 50 Verwendungen, die Signatur bleibt). Der Dispatcher setzt es für die
/// Dauer jedes Handlers.</remarks>
unit Atlas.Common.JsonRpc.CurrentRequest;

interface

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract;

type
  TJsonRpcCurrentRequest = record
  public
    /// <summary>Setzt AToken für den aktuellen Thread; liefert das vorige für Leave.</summary>
    class function Enter(const AToken: IJsonRpcCancellationToken): Pointer; static;
    /// <summary>Stellt das Token vor Enter wieder her.</summary>
    class procedure Leave(APrevious: Pointer); static;
    /// <summary>Token der laufenden Anfrage; nil außerhalb eines Handlers.</summary>
    class function Token: IJsonRpcCancellationToken; static;
    /// <summary>Ist die Anfrage abgebrochen, die beim Aufruf dieser Funktion läuft? Hält ihr Token fest und gilt
    /// damit in jedem Thread; außerhalb eines Handlers immer False.</summary>
    class function Cancelled: TFunc<Boolean>; static;
    /// <summary>Löst EJsonRpcRequestCancelled (bzw. EJsonRpcContentModified) aus, wenn die laufende Anfrage
    /// abgebrochen ist; außerhalb eines Handlers nichts.</summary>
    class procedure ThrowIfCancellationRequested; static;
  end;

implementation

threadvar
  // Nicht gezählt (threadvar verwaltet keine Interfaces): Der Dispatcher hält das Token, solange der
  // Handler läuft.
  Current: Pointer;

{ TJsonRpcCurrentRequest }

class function TJsonRpcCurrentRequest.Enter(const AToken: IJsonRpcCancellationToken): Pointer;
begin
  Result := Current;
  Current := Pointer(AToken);
end;

class procedure TJsonRpcCurrentRequest.Leave(APrevious: Pointer);
begin
  Current := APrevious;
end;

class function TJsonRpcCurrentRequest.Token: IJsonRpcCancellationToken;
begin
  Result := IJsonRpcCancellationToken(Current);
end;

class function TJsonRpcCurrentRequest.Cancelled: TFunc<Boolean>;
var
  mActive: IJsonRpcCancellationToken;
begin
  mActive := Token;
  Result :=
    function: Boolean
    begin
      Result := (mActive <> nil) and mActive.IsCancellationRequested;
    end;
end;

class procedure TJsonRpcCurrentRequest.ThrowIfCancellationRequested;
var
  mActive: IJsonRpcCancellationToken;
begin
  mActive := Token;
  if mActive <> nil then
  begin
    mActive.ThrowIfCancellationRequested;
  end;
end;

end.
