/// <summary>Contract des Framework-Features Http (#2429): Sockets des kleinen HTTP-Servers, die die Plattformen nur an
/// 127.0.0.1 binden.</summary>
/// <remarks>
/// Framework-Feature Http (#2429), Contract: Sockets für den kleinen HTTP-Server (Atlas.Common.Http.Server). Die
/// Plattformen setzen sie um (Atlas.Windows.Http.Adapters.Listener, Atlas.Linux.Http.Adapters.Listener) und binden
/// nur an 127.0.0.1; die Shell reicht sie als THttpListenerFactory weiter.</remarks>
unit Atlas.Common.Http.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Socket ließ sich nicht öffnen (Port belegt) oder Senden scheiterte.</summary>
  EHttpListenError = class(Exception);

  /// <summary>Eine angenommene Verbindung; freigegeben schließt sie.</summary>
  IHttpConnection = interface
    ['{6F0B3D52-2E4A-4C86-9B8E-4C51B7E7A9D1}']
    /// <summary>Nächste empfangene Bytes in AData; False, wenn die Gegenseite geschlossen hat, nach ATimeoutMs
    /// nichts kam oder ein Fehler auftrat.</summary>
    function Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
    /// <summary>Schickt AData ganz.</summary>
    procedure Send(const AData: TBytes);
  end;

  /// <summary>Lauschender Socket an 127.0.0.1; freigegeben schließt er.</summary>
  IHttpListener = interface
    ['{0C6E1F7A-8B1D-4F0B-A2C3-5D9E4F6A7B80}']
    /// <summary>Port, an dem er lauscht (auch wenn 0 = frei gewählt verlangt war).</summary>
    function Port: Integer;
    /// <summary>Nächste Verbindung; nil, wenn binnen ATimeoutMs keine kam.</summary>
    function Accept(ATimeoutMs: Integer): IHttpConnection;
  end;

  /// <summary>Lauscht an 127.0.0.1:APort (0 = frei); EHttpListenError, wenn der Port belegt ist.</summary>
  THttpListenerFactory = reference to function(APort: Integer): IHttpListener;

  THttpLoopbackAddress = record
  public const
    /// <summary>127.0.0.1 in Host-Reihenfolge; an keine andere Adresse binden die Plattformen.</summary>
    cValue = $7F000001;
  end;

implementation

end.
