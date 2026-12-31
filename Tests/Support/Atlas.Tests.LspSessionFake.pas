unit Atlas.Tests.LspSessionFake;

// Fälschung für die Sitzung zum Server (TLspSession): Der Client antwortet auf jede Anfrage sofort mit einer festen
// JSON-RPC-Antwort und merkt sich die letzte Anfrage. So lassen sich Dienste prüfen, die einen Serverbefehl über
// ExecuteCommand schicken (Versionskonstante, Lieferumfang, SBOM), ohne Server und ohne Windows. Benachrichtigungen
// (Abgleich des Editortexts) nimmt sie still an. Dazu die Zeilen eines Servers mit zeilenweisem Protokoll (MCP).

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Session;

type
  /// <summary>Sitzung mit Antwort aus einem Text; Session gehört der Fälschung.</summary>
  TAtlasLspSessionFake = class
  private
    FClient: TLspClient;
    FSession: TLspSession;
    FSent: string;
  public
    /// <summary>AReply: der Rest der Antwort ohne id, z. B. '"result":{"found":true}' oder
    /// '"error":{"code":-32603,"message":"kaputt"}'.</summary>
    constructor Create(const AReply: string);
    destructor Destroy; override;
    /// <summary>Liefert ASession (auch nil), wie die Shell die laufende Sitzung an einen Provider reicht.</summary>
    class function Running(ASession: TLspSession): TFunc<TLspSession>; static;
    /// <summary>Die letzte Anfrage des Dienstes als JSON.</summary>
    property Sent: string read FSent;
    property Session: TLspSession read FSession;
  end;

  /// <summary>Server mit einer Nachricht je Zeile.</summary>
  TAtlasServerLines = class
  public
    /// <summary>Gibt AConnection die Zeile ALine des Servers.</summary>
    class procedure Send(const AConnection: IAtlasLspConnection; const ALine: string); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Lsp.Internals.Framing;

/// <summary>Die Anfrage aus den gerahmten Bytes, gelesen mit dem Leser des Clients.</summary>
function RequestOf(const ABytes: TBytes): TJSONObject;
var
  mReader: TLspFrameReader;
  mText: string;
begin
  Result := nil;
  mReader := TLspFrameReader.Create;
  try
    mReader.Append(ABytes, Length(ABytes));
    if mReader.TakeMessage(mText) then
    begin
      Result := TJSONObject.ParseJSONValue(mText) as TJSONObject;
    end;
  finally
    mReader.Free;
  end;
end;

constructor TAtlasLspSessionFake.Create(const AReply: string);
begin
  inherited Create;
  FClient := TLspClient.Create(
    procedure(const ABytes: TBytes)
    var
      mRequest: TJSONObject;
      mReply: TBytes;
    begin
      mRequest := RequestOf(ABytes);
      try
        // Benachrichtigungen (didOpen, didChange) haben keine id und bekommen keine Antwort.
        if mRequest.GetValue('id') = nil then
        begin
          Exit;
        end;
        FSent := mRequest.ToJSON;
        mReply := TLspFrameReader.Frame(Format('{"jsonrpc":"2.0","id":%d,%s}', [mRequest.GetValue<Integer>('id'),
          AReply]));
      finally
        mRequest.Free;
      end;
      FClient.Receive(mReply, Length(mReply));
    end);
  FSession := TLspSession.Create(FClient);
end;

destructor TAtlasLspSessionFake.Destroy;
begin
  FSession.Free;
  FClient.Free;
  inherited;
end;

class function TAtlasLspSessionFake.Running(ASession: TLspSession): TFunc<TLspSession>;
var
  mSession: TLspSession;
begin
  mSession := ASession;
  Result :=
    function: TLspSession
    begin
      Result := mSession;
    end;
end;

{ TAtlasServerLines }

class procedure TAtlasServerLines.Send(const AConnection: IAtlasLspConnection; const ALine: string);
var
  mBytes: TBytes;
begin
  mBytes := TEncoding.UTF8.GetBytes(ALine + #10);
  AConnection.Receive(mBytes, Length(mBytes));
end;

end.
