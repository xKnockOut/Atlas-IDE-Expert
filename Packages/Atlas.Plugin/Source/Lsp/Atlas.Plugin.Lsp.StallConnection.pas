/// <summary>Verbindung zum Server, die Antworten zurückhält, solange der Selbsttest das verlangt.</summary>
/// <remarks>
/// Störfall „Server antwortet nicht“ (#4013, server.stall): Der Lese-Thread reicht jede Antwort erst weiter, wenn die
/// Störung vorbei ist (TAtlasFaultPoints, ServerStall). Für die IDE sieht das aus wie ein Server, der hängt: Er läuft,
/// nimmt Anfragen an und schweigt; danach kommt alles nach, in der alten Reihenfolge. Gewartet wird in kurzen Stücken und
/// nur, solange die Verbindung offen ist, damit der Lese-Thread beim Schließen der IDE nicht hängen bleibt. Ohne Störung
/// kostet jede Antwort einen Vergleich.</remarks>
unit Atlas.Plugin.Lsp.StallConnection;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Reicht alles an die eigentliche Verbindung weiter, Empfangenes bei Bedarf verspätet.</summary>
  TAtlasStallConnection = class(TInterfacedObject, IAtlasLspConnection)
  private
    FInner: IAtlasLspConnection;
  public
    /// <summary>AInner: Clientseite, an die alles geht.</summary>
    constructor Create(const AInner: IAtlasLspConnection);
    /// <inheritdoc/>
    procedure Receive(const ABytes: TBytes; ACount: Integer);
    /// <inheritdoc/>
    procedure CloseWith(const AInfo: TLspCloseInfo);
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function IsClosed: Boolean;
  end;

implementation

uses
  System.Classes,
  System.Math,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.Plugin.Diagnostics.FaultPoints;

const
  /// <summary>So oft prüft der wartende Lese-Thread, ob die Störung oder die Verbindung zu Ende ist (ms).</summary>
  cSliceMs = 20;

{ TAtlasStallConnection }

constructor TAtlasStallConnection.Create(const AInner: IAtlasLspConnection);
begin
  inherited Create;
  FInner := AInner;
end;

procedure TAtlasStallConnection.Receive(const ABytes: TBytes; ACount: Integer);
var
  mFault: TAtlasFault;
begin
  while TAtlasFaultPoints.Active and not FInner.IsClosed and
    TAtlasFaultPoints.Take(TAtlasFaultKind.ServerStall, '', mFault) do
  begin
    TThread.Sleep(EnsureRange(mFault.Ms, 1, cSliceMs));
  end;
  FInner.Receive(ABytes, ACount);
end;

procedure TAtlasStallConnection.CloseWith(const AInfo: TLspCloseInfo);
begin
  FInner.CloseWith(AInfo);
end;

procedure TAtlasStallConnection.Close;
begin
  FInner.Close;
end;

function TAtlasStallConnection.IsClosed: Boolean;
begin
  Result := FInner.IsClosed;
end;

end.
