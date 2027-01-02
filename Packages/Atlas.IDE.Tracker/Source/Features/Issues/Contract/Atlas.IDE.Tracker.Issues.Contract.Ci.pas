/// <summary>Vertrag der Build-Server (CI) und Tracker-Zugriffe ohne VCL: Anbieter, Transport, Anmeldedaten.</summary>
/// <remarks>
/// Build-Server (CI) für den Bereich „Testergebnisse“ der Willkommensseite
/// (#763), ohne VCL und Open Tools API.
/// - IAtlasCiProvider: ein CI-Anbieter (Atlas.IDE.Tracker.Issues.Providers.Jenkins,
///   .GitHubActions, .GitLab und .TeamCity, #1435), je eine Umsetzung, ohne dass
///   sich der Bereich ändert; die Komposition wählt sie über TAtlasCiJob.Provider.
/// - IAtlasCiTransport: ein GET mit Zeitlimit. Die echte Umsetzung
///   (Atlas.IDE.Tracker.Issues.Internals.CiHttpTransport) sendet Benutzer und Token aus dem
///   Anmeldespeicher von Windows (Atlas.IDE.Tracker.Adapters.CiCredentials); Tests
///   setzen eine Fassung mit festen Antworten ein.
/// - IAtlasCiSend (#1273): Schreiben (POST, PATCH) mit JSON, nur angemeldet;
///   die Issue-Vorschau schreibt darüber abgehakte Checklisten zurück.
/// - TAtlasCiJob, TAtlasCiBuild und die Fehlerart liegen als Daten in Base
///   (Atlas.Plugin.CiBuild.Contract, #1455), weil die Projekt-Zusammenfassung sie
///   speichert.
/// - IAtlasCiCredentialStore und IAtlasCiTransports (#1455, Rolle Providers):
///   Anmeldespeicher und Transporte als Schnittstellen; die Umsetzungen
///   erzeugt nur Atlas.IDE.Tracker.Shell.Composition.
/// Abfragen laufen im Hintergrund; nichts davon zeigt einen Dialog.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Ci;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract;

type
  /// <summary>HTTP-Statuscodes, die Tracker und CI-Anbieter auswerten.</summary>
  TAtlasHttpStatus = record
  public const
    cOk = 200;
    cCreated = 201;
    cLastSuccess = 299;
    cMovedPermanently = 301;
    cFound = 302;
    cSeeOther = 303;
    cNotModified = 304;
    cTemporaryRedirect = 307;
    cPermanentRedirect = 308;
    cBadRequest = 400;
    cUnauthorized = 401;
    cForbidden = 403;
    cNotFound = 404;
    cGone = 410;
    cUnprocessable = 422;
    cTooManyRequests = 429;
  end;

  /// <summary>Antwort einer Anfrage über IAtlasCiSend, IAtlasCiPost und IAtlasCiConditional.</summary>
  TAtlasCiResponse = record
    /// <summary>HTTP-Status; 0 ohne Antwort.</summary>
    Status: Integer;
    /// <summary>Inhalt der Antwort; '' ohne Antwort.</summary>
    Text: string;
    /// <summary>Kopf Last-Modified ('' ohne).</summary>
    LastModified: string;
    /// <summary>Kopf X-Poll-Interval in Sekunden (0 ohne).</summary>
    PollSeconds: Integer;
    Error: TAtlasCiFetchError;
    /// <summary>Ohne Antwort, mit AError.</summary>
    class function Failed(AError: TAtlasCiFetchError): TAtlasCiResponse; static;
  end;

  IAtlasCiTransport = interface
    ['{3E8B5C21-7D4A-4F96-A0B3-6C2E9F1D7A58}']
    /// <summary>GET auf AUrl mit höchstens ATimeoutMs. True, wenn eine Antwort kam (auch 404); AStatus ist der
    /// HTTP-Status, AText der Inhalt. False ohne Antwort (kein Netz, Zeitlimit, Abbruch) mit AError.</summary>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Binäre Inhalte (Bilder und Anhänge der Issue-Vorschau, #1264) über denselben Transport, unter
  /// denselben Regeln für Anmeldung, Server und Weiterleitungen.</summary>
  IAtlasCiDownload = interface
    ['{5B1E8D43-2C7A-4F09-9E36-A84D1C7F2B65}']
    /// <summary>GET auf AUrl, höchstens AMaxBytes und ATimeoutMs; sonst wie IAtlasCiTransport.Get.</summary>
    function GetBytes(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer; out ABytes: TBytes;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Schreiben über denselben Transport, für alle schreibenden Anfragen an den Tracker (#1273 Checklisten,
  /// #1279 Unteraufgaben und Verknüpfungen).</summary>
  IAtlasCiSend = interface
    ['{2D7A4E19-8B3C-4F61-A5D0-71E9C3B84F26}']
    /// <summary>AMethod ("POST", "PATCH", "DELETE") auf AUrl mit dem JSON ABody (bei "DELETE" ohne Inhalt), höchstens
    /// ATimeoutMs. Nur mit Anmeldung beim eingetragenen Server über https (sonst False mit Unauthorized, ohne Netz);
    /// eine Weiterleitung ist ein Fehler (False mit Server), damit der Inhalt nie an ein anderes Ziel geht. True, wenn
    /// eine Antwort kam (auch 4xx); Status und Text von AResponse wie bei IAtlasCiTransport.Get.</summary>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse):
      Boolean;
  end;

  /// <summary>Laufende und künftige Anfragen eines Transports abbrechen (Fenster geschlossen, #1264); sie enden
  /// mit TAtlasCiFetchError.Cancelled.</summary>
  IAtlasCiCancel = interface
    ['{9C4F2A71-6D3B-4E58-B1A7-3E0D5C8F9A24}']
    /// <summary>Bricht die laufende Anfrage ab.</summary>
    procedure Cancel;
  end;

  /// <summary>Bedingte Abfrage (#1271, GitHub /notifications): sendet If-Modified-Since und liest Last-Modified und
  /// X-Poll-Interval aus der Antwort, unter denselben Regeln wie IAtlasCiTransport.Get.</summary>
  IAtlasCiConditional = interface
    ['{E2A7C953-4B18-4D6F-9C31-7F5A0B2D8E46}']
    /// <summary>GET auf AUrl; AIfModifiedSince '' = ohne Bedingung. 304 heißt „unverändert“ (Text leer).
    /// AResponse trägt dazu LastModified und PollSeconds.</summary>
    function GetConditional(const AUrl, AIfModifiedSince: string; ATimeoutMs: Integer;
      out AResponse: TAtlasCiResponse): Boolean;
  end;

  /// <summary>POST beliebigen Inhalts an den Tracker (Anhänge und Kommentare, #1276) über denselben Transport, unter
  /// denselben Regeln wie IAtlasCiSend: nur mit Token über https an den eingetragenen Server (sonst False mit
  /// Unauthorized, ohne Netz); eine Weiterleitung ist ein Fehler.</summary>
  IAtlasCiPost = interface
    ['{2D7A5E19-8C43-4B6F-A1E0-7F3B9C25D814}']
    /// <summary>POST von ABody (AContentType) an AUrl mit höchstens ATimeoutMs. True, wenn eine Antwort kam (auch
    /// 4xx; Status und Text in AResponse). False ohne Antwort mit dem Error von AResponse.</summary>
    function Post(const AUrl, AContentType: string; const ABody: TBytes; ATimeoutMs: Integer;
      out AResponse: TAtlasCiResponse): Boolean;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Wie sich ein CI-Anbieter anmelden lässt (#1435).</summary>
  TAtlasCiLoginKind = (
    /// <summary>Benutzer und Token („Authorization: Basic“, Jenkins).</summary>
    UserAndToken,
    /// <summary>Benutzer und Passwort bzw. Token (Basic); ohne Benutzer nur ein Token (Bearer, TeamCity).</summary>
    TokenOrUser,
    /// <summary>Nur ein Token („Authorization: Bearer“, GitHub).</summary>
    Token,
    /// <summary>Nur ein Token im Kopf „PRIVATE-TOKEN“ (GitLab).</summary>
    PrivateToken);
{$SCOPEDENUMS OFF}

  /// <summary>Anmeldung bei einem Job.</summary>
  TAtlasCiLogin = record
    /// <summary>Was die Anmeldung braucht und wie sie gesendet wird.</summary>
    Kind: TAtlasCiLoginKind;
    /// <summary>Server, an den das Token gehen darf; bei github.com die API (api.github.com), sonst der des
    /// Jobs.</summary>
    Server: string;
    /// <summary>Anmeldung der Art AKind beim Server AServer.</summary>
    class function Create(AKind: TAtlasCiLoginKind; const AServer: string): TAtlasCiLogin; static;
  end;

  /// <summary>Artefakte eines Laufs (#1435, GitHub): wie IAtlasCiDownload, folgt aber auch einer Weiterleitung auf den
  /// Speicher eines anderen Rechners. Dorthin geht die Anfrage nur über https und immer ohne Anmeldung.</summary>
  IAtlasCiArtifacts = interface
    ['{D0B7A2C4-6E15-4B9D-8C3F-52A9E7F01B68}']
    /// <summary>Sendet der Transport eine Anmeldung?</summary>
    function SignedIn: Boolean;
    /// <summary>GET auf AUrl, höchstens AMaxBytes und ATimeoutMs; sonst wie IAtlasCiTransport.Get.</summary>
    function GetArtifact(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer;
      out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
  end;

  IAtlasCiProvider = interface
    ['{9A4D7E12-5B3C-4E81-8F6A-1D2C7B9E4F30}']
    /// <summary>Kennung wie in .atlas, z. B. "jenkins".</summary>
    function Name: string;
    /// <summary>Letzter abgeschlossener Build von AJob samt Testbericht, insgesamt höchstens ATimeoutMs; im
    /// Hintergrund. False mit AError, wenn kein Build gelesen werden konnte.</summary>
    function Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Seite des Builds ABuild (Number, RunId) für den Browser; '' ohne.</summary>
    function BuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild): string;
    /// <summary>Wie sich Atlas für AJob anmeldet.</summary>
    function Login(const AJob: TAtlasCiJob): TAtlasCiLogin;
  end;

  /// <summary>Anbieter, der die Testberichte eines schon gelesenen Laufs nicht noch einmal lädt (#4307, GitHub
  /// Actions).</summary>
  IAtlasCiRefresh = interface
    ['{7C1E5B92-3F4A-4D08-A6B7-E29D40C8F315}']
    /// <summary>Wie IAtlasCiProvider.Fetch. ABuild bringt den bekannten Stand des Jobs mit (Empty = keiner); ist es
    /// noch derselbe Lauf, bleiben seine Tests.</summary>
    function Refresh(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      var ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Zugänge im Anmeldespeicher (Ziel wie TAtlasCiJob.CredentialTarget); Lesen auch im Hintergrund.
  /// </summary>
  IAtlasCiCredentialStore = interface
    ['{5B55F5F5-5096-42DC-888A-6C79045AB11D}']
    /// <summary>Eintrag zu ATarget lesen; False ohne Eintrag.</summary>
    function Read(const ATarget: string; out AUser, AToken: string): Boolean;
    /// <summary>Eintrag anlegen oder ersetzen, AComment für die Anmeldeinformationsverwaltung ('' = Vorgabe);
    /// False bei Fehler oder zu langem Token.</summary>
    function Write(const ATarget, AUser, AToken, AComment: string): Boolean;
    /// <summary>Eintrag entfernen; True auch, wenn es keinen gab.</summary>
    function Delete(const ATarget: string): Boolean;
  end;

  /// <summary>Transporte zum Build-Server bzw. zur API eines Trackers; im Hintergrund.</summary>
  IAtlasCiTransports = interface
    ['{93BA3560-1066-45CA-ABA7-0FAF3535C8DB}']
    /// <summary>Anmeldung mit Benutzer und Token (Basic); beide leer = ohne Anmeldung.</summary>
    function Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
    /// <summary>Anmeldung mit „Authorization: Bearer“ (#765); AToken leer = ohne Anmeldung.</summary>
    function Bearer(const AServer, AToken: string): IAtlasCiTransport;
    /// <summary>Anmeldung mit dem Kopf „PRIVATE-TOKEN“ (#1435, GitLab); AToken leer = ohne Anmeldung.</summary>
    function PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
  end;

implementation

{ TAtlasCiLogin }

class function TAtlasCiLogin.Create(AKind: TAtlasCiLoginKind; const AServer: string): TAtlasCiLogin;
begin
  Result.Kind := AKind;
  Result.Server := AServer;
end;

{ TAtlasCiResponse }

class function TAtlasCiResponse.Failed(AError: TAtlasCiFetchError): TAtlasCiResponse;
begin
  Result := Default(TAtlasCiResponse);
  Result.Error := AError;
end;

end.
