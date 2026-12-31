/// <summary>KI-Anbieter des Moduls KI-Assistenten: eine Schnittstelle für alle Anbieter.</summary>
/// <remarks>
/// KI-Anbieter des Moduls KI-Assistenten (#1922): eine Schnittstelle für alle
/// Anbieter (Anthropic-API, OpenAI-kompatible Server, #2056), damit
/// Schattentext und andere Nutzer nur „Text zu einer Aufgabe“ kennen.
/// - IAtlasAiProvider.Complete schickt eine Aufgabe (System- und Nutzertext,
///   Höchstlänge der Antwort, Zeitlimit) und liefert Text oder einen Fehler.
///   Läuft im Hintergrund-Thread; blockiert bis zur Antwort, zum Zeitlimit oder
///   zum Abbruch über IAtlasAiHttp.Cancel.
/// - IAtlasAiHttp ist der Transport (HTTPS über THTTPClient in
///   Atlas.IDE.Assistants.Ai.Providers.Http); Tests setzen eine Attrappe ein.
/// - Schlüssel liest ein Anbieter erst beim Senden aus dem Anmeldespeicher von
///   Windows (TAtlasAiKeys.Target); sie stehen nie in Einstellungen, Dateien
///   oder Protokollen, auch nicht in Fehlermeldungen.
/// Nur Records, Interfaces, Aufzählungen und Methodenreferenzen.</remarks>
unit Atlas.IDE.Assistants.Ai.Contract;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Warum keine Antwort kam.</summary>
  TAtlasAiError = (None, NoKey, Unreachable, Timeout, Unauthorized, ModelMissing, RateLimited, ServerError,
    BadAnswer, Cancelled, Refused, Rejected);

  /// <summary>Eine Aufgabe an den Anbieter.</summary>
  TAtlasAiPrompt = record
    Instructions: string;
    Task: string;
    /// <summary>Höchstzahl der Token der Antwort.</summary>
    MaxTokens: Integer;
    TimeoutMs: Integer;
  end;

  TAtlasAiAnswer = record
    /// <summary>Text der Antwort; '' bei Fehler.</summary>
    Text: string;
    /// <summary>Modell, das geantwortet hat (aus der Antwort).</summary>
    Model: string;
    Error: TAtlasAiError;
    /// <summary>HTTP-Status; 0 ohne Antwort.</summary>
    Status: Integer;
    /// <summary>Meldung des Anbieters ohne Schlüssel, höchstens cMaxAiDetail Zeichen.</summary>
    Detail: string;
    /// <summary>Ohne Fehler?</summary>
    function Ok: Boolean;
    /// <summary>Fehler nach dem HTTP-Status einer Fehlerantwort (gleich für alle Anbieter).</summary>
    class function ErrorOfStatus(AStatus: Integer): TAtlasAiError; static;
  end;

  TAtlasAiHeader = record
    Name: string;
    Value: string;
    /// <summary>Kopf aus Name und Wert.</summary>
    class function Create(const AName, AValue: string): TAtlasAiHeader; static;
  end;

  /// <summary>Antwort des Transports.</summary>
  TAtlasAiHttpReply = record
    /// <summary>HTTP-Status; 0, wenn keine Antwort kam.</summary>
    Status: Integer;
    Body: string;
    /// <summary>None, Unreachable, Timeout oder Cancelled.</summary>
    Failure: TAtlasAiError;
  end;

  /// <summary>HTTP für die Anbieter; im Hintergrund-Thread.</summary>
  IAtlasAiHttp = interface
    ['{5E1A9C34-7B2D-4F80-9A61-3D8C2E4B7F15}']
    /// <summary>AMethod "GET" oder "POST"; ABody nur bei POST (JSON, UTF-8).</summary>
    function Send(const AMethod, AUrl: string; const AHeaders: TArray<TAtlasAiHeader>; const ABody: string;
      ATimeoutMs: Integer): TAtlasAiHttpReply;
    /// <summary>Laufende Anfragen abbrechen; danach endet jedes Send mit Cancelled.</summary>
    procedure Cancel;
  end;

  /// <summary>Liest den Schlüssel eines Anbieters; '' ohne Schlüssel. Im Hintergrund-Thread.</summary>
  TAtlasAiKeyReader = reference to function(const AProviderId: string): string;

  IAtlasAiProvider = interface
    ['{A4C2E7D1-3B85-4F96-8E0A-6D1F2B9C5A47}']
    /// <summary>Wert von assistants.provider, z. B. "anthropic".</summary>
    function Id: string;
    /// <summary>Aufgabe APrompt schicken und auf Text oder Fehler warten; läuft im Hintergrund-Thread.</summary>
    function Complete(const APrompt: TAtlasAiPrompt): TAtlasAiAnswer;
  end;

  /// <summary>Anbieter, der seine Modelle auflisten kann (OpenAI-kompatibel, #2056); im Hintergrund-Thread.
  /// </summary>
  IAtlasAiModels = interface
    ['{C7E3A915-4D28-4B6F-8F01-2A9D5E6C3B78}']
    /// <summary>Namen der Modelle; Fehler wie bei Complete.</summary>
    function Models(out AModels: TArray<string>): TAtlasAiAnswer;
  end;

  /// <summary>Einträge der Schlüssel im Anmeldespeicher.</summary>
  TAtlasAiKeys = record
    /// <summary>Ziel im Anmeldespeicher für den Anbieter AProviderId ("Atlas:ai:anthropic").</summary>
    class function Target(const AProviderId: string): string; static;
  end;

  /// <summary>Werte der Optionsseite für eine Probe oder die Modellliste (#2056), auch ungespeichert.</summary>
  TAtlasAssistantsProbeInput = record
    ProviderId: string;
    Model: string;
    Url: string;
    TimeoutMs: Integer;
  end;

  /// <summary>Ergebnis im Hauptthread: Text für die Zeile unter den Knöpfen.</summary>
  TAtlasAssistantsProbeDone = reference to procedure(const AText: string);
  /// <summary>Ergebnis im Hauptthread: Modelle (nil bei Fehler) und Text.</summary>
  TAtlasAssistantsModelsDone = reference to procedure(const AModels: TArray<string>; const AText: string);
  TAtlasAssistantsProbe = reference to procedure(const AInput: TAtlasAssistantsProbeInput;
    const ADone: TAtlasAssistantsProbeDone);
  TAtlasAssistantsModels = reference to procedure(const AInput: TAtlasAssistantsProbeInput;
    const ADone: TAtlasAssistantsModelsDone);

const
  /// <summary>Benutzername und Kommentar der Einträge im Anmeldespeicher.</summary>
  cAiKeyUser = 'Atlas';
  cAiKeyComment = 'Atlas: KI-Anbieter';
  /// <summary>Höchstlänge von TAtlasAiAnswer.Detail.</summary>
  cMaxAiDetail = 300;
  /// <summary>HTTP-Status der Antworten: Erfolg, Anmeldung, Modell, Drosselung, Serverfehler.</summary>
  cAiHttpOkFirst = 200;
  cAiHttpOkLast = 299;
  cAiHttpBadRequest = 400;
  cAiHttpUnauthorized = 401;
  cAiHttpForbidden = 403;
  cAiHttpNotFound = 404;
  cAiHttpRequestTimeout = 408;
  cAiHttpTooManyRequests = 429;
  cAiHttpServerError = 500;
  /// <summary>Anthropic: überlastet.</summary>
  cAiHttpOverloaded = 529;

implementation

uses
  System.SysUtils;

{ TAtlasAiAnswer }

function TAtlasAiAnswer.Ok: Boolean;
begin
  Result := Error = TAtlasAiError.None;
end;

class function TAtlasAiAnswer.ErrorOfStatus(AStatus: Integer): TAtlasAiError;
begin
  case AStatus of
    cAiHttpUnauthorized, cAiHttpForbidden:
      Result := TAtlasAiError.Unauthorized;
    cAiHttpNotFound:
      Result := TAtlasAiError.ModelMissing;
    cAiHttpRequestTimeout:
      Result := TAtlasAiError.Timeout;
    cAiHttpTooManyRequests, cAiHttpOverloaded:
      Result := TAtlasAiError.RateLimited;
  else
    if AStatus >= cAiHttpServerError then
    begin
      Result := TAtlasAiError.ServerError;
    end
    else if AStatus >= cAiHttpBadRequest then
    begin
      // Übrige 4xx (etwa 400 invalid_request_error): Der Anbieter hat geantwortet und die Anfrage abgelehnt.
      Result := TAtlasAiError.Rejected;
    end
    else
    begin
      Result := TAtlasAiError.BadAnswer;
    end;
  end;
end;

{ TAtlasAiHeader }

class function TAtlasAiHeader.Create(const AName, AValue: string): TAtlasAiHeader;
begin
  Result.Name := AName;
  Result.Value := AValue;
end;

{ TAtlasAiKeys }

class function TAtlasAiKeys.Target(const AProviderId: string): string;
begin
  Result := 'Atlas:ai:' + LowerCase(Trim(AProviderId));
end;

end.
