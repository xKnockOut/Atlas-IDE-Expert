unit Atlas.Tests.RecordingTransport;

// Testhilfe: ein JSON-RPC-Transport, der die geschriebenen Nachrichten als Text sammelt und nichts liefert.

interface

uses
  System.Classes,
  System.JSON,
  Atlas.Common.JsonRpc.Contract;

type
  /// <summary>Sammelt die geschriebenen Nachrichten als JSON-Text.</summary>
  TRecordingTransport = class(TInterfacedObject, IJsonRpcTransport)
  public
    Messages: TStringList;
    constructor Create;
    destructor Destroy; override;
    function ReadMessage: TJSONObject;
    procedure WriteMessage(const AMessage: TJSONObject);
  end;

implementation

{ TRecordingTransport }

constructor TRecordingTransport.Create;
begin
  inherited Create;
  Messages := TStringList.Create;
end;

destructor TRecordingTransport.Destroy;
begin
  Messages.Free;
  inherited;
end;

function TRecordingTransport.ReadMessage: TJSONObject;
begin
  raise EJsonRpcTransportClosed.Create('Keine Eingabe');
end;

procedure TRecordingTransport.WriteMessage(const AMessage: TJSONObject);
begin
  Messages.Add(AMessage.ToJSON);
end;

end.
