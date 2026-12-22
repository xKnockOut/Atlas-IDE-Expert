/// <summary>Verbindung zum Server, die Antworten zurückhält, solange der Selbsttest das verlangt.</summary>
/// <remarks>
/// Störfall „Server antwortet nicht“ (#4013, server.stall): Der Lese-Thread reicht jede Antwort erst weiter, wenn die
/// Störung vorbei ist (TAtlasFaultPoints, ServerStall). Für die IDE sieht das aus wie ein Server, der hängt: Er
/// läuft, nimmt Anfragen an und schweigt; danach kommt alles nach, in der alten Reihenfolge. Das Schließen der
/// Verbindung weckt den wartenden Lese-Thread, damit er die IDE beim Beenden nicht aufhält. Ohne Störung kostet jede
/// Antwort einen Vergleich.</remarks>
unit Atlas.Plugin.Lsp.StallConnection;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Reicht alles an die eigentliche Verbindung weiter, Empfangenes bei Bedarf verspätet.</summary>
  TAtlasStallConnection = class(TInterfacedObject, IAtlasLspConnection)
  private
    FInner: IAtlasLspConnection;
    /// <summary>Gesetzt, sobald die Verbindung geschlossen wird; weckt den wartenden Lese-Thread.</summary>
    FClosing: TEvent;
  public
    /// <summary>AInner: Clientseite, an die alles geht.</summary>
    constructor Create(const AInner: IAtlasLspConnection);
    /// <summary>Gibt das Signal frei.</summary>
    destructor Destroy; override;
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
  System.Math,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.Plugin.Diagnostics.FaultPoints;

const
  /// <summary>So oft prüft der wartende Lese-Thread, ob die Störung zu Ende ist (ms).</summary>
  cSliceMs = 20;

{ TAtlasStallConnection }

constructor TAtlasStallConnection.Create(const AInner: IAtlasLspConnection);
begin
  inherited Create;
  FInner := AInner;
  FClosing := TEvent.Create(nil, True, False, '');
end;

destructor TAtlasStallConnection.Destroy;
begin
  FreeAndNil(FClosing);
  inherited Destroy;
end;

procedure TAtlasStallConnection.Receive(const ABytes: TBytes; ACount: Integer);
var
  mFault: TAtlasFault;
begin
  while TAtlasFaultPoints.Active and not FInner.IsClosed and
    TAtlasFaultPoints.Take(TAtlasFaultKind.ServerStall, '', mFault) do
  begin
    if FClosing.WaitFor(EnsureRange(mFault.Ms, 1, cSliceMs)) = wrSignaled then
    begin
      Break;
    end;
  end;
  FInner.Receive(ABytes, ACount);
end;

procedure TAtlasStallConnection.CloseWith(const AInfo: TLspCloseInfo);
begin
  FInner.CloseWith(AInfo);
  FClosing.SetEvent;
end;

procedure TAtlasStallConnection.Close;
begin
  FInner.Close;
  FClosing.SetEvent;
end;

function TAtlasStallConnection.IsClosed: Boolean;
begin
  Result := FInner.IsClosed;
end;

end.
