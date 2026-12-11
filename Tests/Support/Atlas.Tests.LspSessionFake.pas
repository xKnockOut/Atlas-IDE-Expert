unit Atlas.Tests.LspSessionFake;

// Fälschung für die Sitzung zum Server (TLspSession): Der Client antwortet auf jede Anfrage sofort mit einer festen
// JSON-RPC-Antwort und merkt sich die letzte Anfrage. So lassen sich Dienste prüfen, die einen Serverbefehl über
// ExecuteCommand schicken (Versionskonstante, Lieferumfang, SBOM), ohne Server und ohne Windows.

interface

uses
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
    /// <summary>Die letzte Anfrage des Dienstes als JSON.</summary>
    property Sent: string read FSent;
    property Session: TLspSession read FSession;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Framing;

/// <summary>Liest die JSON-Nachricht aus gerahmten Bytes.</summary>
function Unframe(const ABytes: TBytes): TJSONObject;
var
  mText: string;
begin
  mText := TEncoding.UTF8.GetString(ABytes);
  Result := TJSONObject.ParseJSONValue(mText.Substring(mText.IndexOf(#13#10#13#10) + 4)) as TJSONObject;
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
      mRequest := Unframe(ABytes);
      try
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

end.
