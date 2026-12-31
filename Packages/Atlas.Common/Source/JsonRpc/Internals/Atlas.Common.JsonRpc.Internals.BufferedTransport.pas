/// <summary>Grundlage der JSON-RPC-Transporte über zwei Streams: gepufferte Eingabe, gesperrte Ausgabe.</summary>
unit Atlas.Common.JsonRpc.Internals.BufferedTransport;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs;

type
  /// <summary>Gemeinsame Grundlage der Transporte über zwei Streams: gepufferte Eingabe und eine Ausgabe, auf die
  /// immer nur ein Thread schreibt.</summary>
  TJsonRpcBufferedTransport = class(TInterfacedObject)
  protected const
    /// <summary>Größe des Eingabepuffers in Byte.</summary>
    cBufferSize = 64 * 1024;
  protected
    FInput: TStream;
    FOutput: TStream;
    FOwnsStreams: Boolean;
    FBuffer: TBytes;
    FBufferPos: Integer;
    FBufferLen: Integer;
    FWriteLock: TCriticalSection;
    // Unter FWriteLock: Die Gegenseite hat geschlossen (EJsonRpcPeerClosed des Streams); nichts mehr schreiben.
    FOutputClosed: Boolean;
    /// <summary>Liest den nächsten Block der Eingabe in den Puffer; False am Ende der Eingabe.</summary>
    function FillBuffer: Boolean;
    /// <summary>Nächstes Byte der Eingabe; False am Ende.</summary>
    function TryReadByte(out AByte: Byte): Boolean;
    /// <summary>Schreibt AData in einem Stück, damit sich Nachrichten mehrerer Threads nicht mischen. Hat die
    /// Gegenseite geschlossen (EJsonRpcPeerClosed des Streams), löst dieses und jedes weitere Schreiben
    /// EJsonRpcPeerClosed aus, ohne den Stream noch einmal anzufassen.</summary>
    procedure WriteBytes(const AData: TBytes);
  public
    /// <summary>AInput liefert die Nachrichten der Gegenseite, AOutput nimmt die eigenen auf. Bei AOwnsStreams
    /// gibt der Transport beide Streams frei.</summary>
    constructor Create(AInput, AOutput: TStream; AOwnsStreams: Boolean);
    destructor Destroy; override;
  end;

implementation

uses
  System.Math,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit.</summary>
  TBufferedTransportText = (ThePeerClosedTheConnection);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  cTexts: array[TBufferedTransportText] of TAtlasText = (
    // ThePeerClosedTheConnection
    (De: 'Die Gegenseite hat die Verbindung geschlossen'; En: 'The peer closed the connection'));

{ TJsonRpcBufferedTransport }

constructor TJsonRpcBufferedTransport.Create(AInput, AOutput: TStream; AOwnsStreams: Boolean);
begin
  inherited Create;
  FInput := AInput;
  FOutput := AOutput;
  FOwnsStreams := AOwnsStreams;
  SetLength(FBuffer, cBufferSize);
  FWriteLock := TCriticalSection.Create;
end;

destructor TJsonRpcBufferedTransport.Destroy;
begin
  FWriteLock.Free;
  if FOwnsStreams then
  begin
    FInput.Free;
    FOutput.Free;
  end;
  inherited;
end;

function TJsonRpcBufferedTransport.FillBuffer: Boolean;
var
  mCount: Integer;
begin
  // Bei Pipes liefert Read, sobald Daten anliegen, auch weniger als angefordert.
  mCount := FInput.Read(FBuffer[0], cBufferSize);
  FBufferPos := 0;
  FBufferLen := Max(mCount, 0);
  Result := FBufferLen > 0;
end;

function TJsonRpcBufferedTransport.TryReadByte(out AByte: Byte): Boolean;
begin
  if (FBufferPos >= FBufferLen) and not FillBuffer then
  begin
    Exit(False);
  end;
  AByte := FBuffer[FBufferPos];
  Inc(FBufferPos);
  Result := True;
end;

procedure TJsonRpcBufferedTransport.WriteBytes(const AData: TBytes);
begin
  FWriteLock.Enter;
  try
    if FOutputClosed then
    begin
      raise EJsonRpcPeerClosed.Create(cTexts[TBufferedTransportText.ThePeerClosedTheConnection].Text);
    end;
    try
      FOutput.WriteBuffer(AData, Length(AData));
    except
      on EJsonRpcPeerClosed do
      begin
        FOutputClosed := True;
        raise;
      end;
    end;
  finally
    FWriteLock.Leave;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.JsonRpc.Internals.BufferedTransport', cTexts);

end.
