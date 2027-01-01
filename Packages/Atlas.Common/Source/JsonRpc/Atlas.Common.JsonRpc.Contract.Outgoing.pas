/// <summary>Contract des Framework-Features JsonRpc: eigene Anfragen an die Gegenseite (#2620).</summary>
/// <remarks>Umgesetzt in Atlas.Common.JsonRpc.Outgoing; wer nur fragt, kennt Verbindung und Lese-Thread nicht.</remarks>
unit Atlas.Common.JsonRpc.Contract.Outgoing;

interface

uses
  System.JSON;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang einer eigenen Anfrage.</summary>
  TJsonRpcOutgoingOutcome = (Answered, TimedOut, Closed);
{$SCOPEDENUMS OFF}

  /// <summary>Eigene Anfragen und Benachrichtigungen an die Gegenseite.</summary>
  IJsonRpcOutgoing = interface
    ['{6C2B8E41-0F3D-4A97-B5E2-8D17A4C93F60}']
    /// <summary>Lese-Thread: True, wenn AMessage die Antwort auf eine wartende eigene Anfrage ist; sie gehört dann
    /// diesem Objekt. Sonst False, AMessage bleibt beim Aufrufer.</summary>
    function Observe(AMessage: TJSONObject): Boolean;
    /// <summary>Sendet AMethod mit AParams (geht in die Nachricht über) und wartet höchstens ATimeoutMs auf die
    /// Antwort. Bei Answered gehört AResponse (die ganze Antwort mit result oder error) dem Aufrufer.</summary>
    function Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
      out AResponse: TJSONObject): TJsonRpcOutgoingOutcome;
    /// <summary>Sendet die Benachrichtigung AMethod mit AParams (geht in die Nachricht über); nach CloseAll nichts.
    /// </summary>
    procedure Notify(const AMethod: string; AParams: TJSONValue);
    /// <summary>Verbindung beendet: Wartende kehren mit Closed zurück, neue Anfragen ebenso.</summary>
    procedure CloseAll;
  end;

implementation

end.
