/// <summary>Transport ohne Gegenstelle: verwirft, was der Server schreibt.</summary>
/// <remarks>
/// Für Läufe ohne LSP-Client (--check, MCP-Modus): Fortschritt und logMessage der Arbeitsbereiche gehen ins Leere,
/// lesen lässt sich nichts.</remarks>
unit Atlas.Common.JsonRpc.SilentTransport;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract;

type
  /// <summary>Nimmt Nachrichten auf und verwirft sie; ohne Client gibt es niemanden, der sie liest.</summary>
  TJsonRpcSilentTransport = class(TInterfacedObject, IJsonRpcTransport)
  public
    /// <summary>Löst immer EJsonRpcTransportClosed aus.</summary>
    function ReadMessage: TJSONObject;
    /// <summary>Tut nichts; AMessage bleibt beim Aufrufer.</summary>
    procedure WriteMessage(const AMessage: TJSONObject);
  end;

implementation

{ TJsonRpcSilentTransport }

function TJsonRpcSilentTransport.ReadMessage: TJSONObject;
begin
  raise EJsonRpcTransportClosed.Create('Kein LSP-Client');
end;

procedure TJsonRpcSilentTransport.WriteMessage(const AMessage: TJSONObject);
begin
end;

end.
