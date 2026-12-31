/// <summary>Vertrag des Features Replay: Absturzfall nachstellen und der Transport, gegen den er läuft.</summary>
/// <remarks>
/// Hosted-Feature Replay (#1355). IReplayPlayer setzt Replay.Providers.Player um; er legt den Transport über
/// TReplayTransportFactory an (Replay.Providers.Transport), der Host gibt den Server hinein.</remarks>
unit Replay.Contract;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Contract;

type
{$SCOPEDENUMS ON}
  TReplayOutcome = (Reproduced, NotReproduced, Unreadable);
  /// <summary>Automatic: mit den Projekten des Absturzes, wenn die Datei noch existiert, sonst isoliert.</summary>
  TReplayPlace = (Automatic, Isolated);
{$SCOPEDENUMS OFF}

  /// <summary>Lässt einen Server gegen ATransport laufen, bis die Eingabe endet; settings.json aus ASettingsFile,
  /// ohne eigene Absturzfälle.</summary>
  TReplayServer = reference to procedure(const ATransport: IJsonRpcTransport; const ALogger: ILogger;
    const ASettingsFile: string);

  /// <summary>Ergebnis des Nachstellens.</summary>
  TReplayResult = record
    Outcome: TReplayOutcome;
    /// <summary>Antwort des Servers bzw. Grund, kurz.</summary>
    Detail: string;
    /// <summary>Lief der Fall mit der Uri und den Projekten des Absturzes?</summary>
    Original: Boolean;
    /// <summary>„reproduziert (…): …“ bzw. „nicht reproduziert (…): …“.</summary>
    Text: string;
    /// <summary>Exit-Code der Kommandozeile: 0 nicht reproduziert, 1 reproduziert, 2 Fall nicht lesbar.</summary>
    ExitCode: Integer;
  end;

  /// <summary>Stellt Absturzfälle nach.</summary>
  IReplayPlayer = interface
    ['{A7D3E1C8-5B49-4F62-8E0D-3C16B9F27A54}']
    /// <summary>Liest den Fall aus AFileName (anfrage.json) samt der Dateien daneben und spielt ihn am Ort APlace
    /// nach.</summary>
    function Run(const AFileName: string; APlace: TReplayPlace): TReplayResult;
  end;

  /// <summary>Transport des Nachstellens: liefert die Nachrichten des Falls und fängt die Antwort ab.</summary>
  IReplayTransport = interface(IJsonRpcTransport)
    ['{6F0C2B7E-4D1A-4E8B-9C35-2A7B9E41D0F3}']
    /// <summary>Antwort auf die nachgestellte Anfrage, gehört dem Aufrufer; nil ohne.</summary>
    function TakeAnswer: TJSONObject;
  end;

  /// <summary>Neuer Transport mit AMessages; vor AMessages[ARequestIndex] wartet er auf die Ruhe der Indizierung,
  /// danach höchstens AAnswerMs auf die Antwort.</summary>
  TReplayTransportFactory = reference to function(const AMessages: TArray<TJSONObject>; ARequestIndex: Integer;
    AAnswerMs: Cardinal): IReplayTransport;

implementation

end.
