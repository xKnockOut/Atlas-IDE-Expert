/// <summary>HTTP-Zugriff auf Build-Server und Tracker aus einem Hintergrund-Thread: GET, Schreiben, Abbruch,
/// Anmeldung.</summary>
/// <remarks>
/// GET beim Build-Server (#763), aus einem Hintergrund-Thread. Wie die
/// Versionsabfrage (#495): asynchron, abgebrochen beim Entladen des Plugins
/// (TAtlasShutdown) oder nach der Zeitgrenze, keine Cookies, Weiterleitungen
/// folgt Atlas selbst. Client und Streams werden erst nach dem Ende einer
/// abgebrochenen Anfrage freigegeben (TAtlasAsyncWait.AwaitSettled); die
/// Antwort liest ein Stream, der an der Größengrenze der Anfrage abbricht.
/// Anmeldung: Benutzer und API-Token aus dem Anmeldespeicher von Windows
/// (Atlas.IDE.Tracker.Adapters.CiCredentials) gehen als „Authorization: Basic“ nur
/// über https und nur an den eingetragenen Server; über http fragt Atlas ohne
/// Anmeldung. Weiterleitungen nur auf denselben Rechner (http → https erlaubt),
/// damit das Token nie an einen anderen Server geht. Weder Adresse noch Token
/// kommen ins Protokoll.
/// Der Issue-Tracker (#765) nutzt denselben Transport mit
/// „Authorization: Bearer &lt;Token&gt;“ (GitHub und YouTrack), GitLab CI (#1435) mit
/// „PRIVATE-TOKEN“, unter denselben Regeln für https, Server und Weiterleitungen
/// (Kopf aus TAtlasCiAuthorization).
/// Artefakte eines Laufs (#1435, IAtlasCiArtifacts) lädt GitHub von einem anderen
/// Rechner: Nur diese Anfrage folgt einer Weiterleitung dorthin, nur über https
/// und ohne Anmeldung.
/// Die Issue-Vorschau (#1264) lädt darüber auch Bilder und Anhänge
/// (IAtlasCiDownload) und bricht beim Schließen des Fensters ab
/// (IAtlasCiCancel). Abgehakte Checklisten (#1273) schreibt sie mit POST bzw.
/// PATCH zurück (IAtlasCiSend, dort auch DELETE ohne Inhalt): nur mit Token, nur
/// über https an den eingetragenen Server, ohne Weiterleitungen.
/// Die Meldungen zu Issues (#1271) fragen GitHub bedingt
/// (IAtlasCiConditional: If-Modified-Since, Last-Modified, X-Poll-Interval).
/// „An Issue anhängen“ (#1276) sendet darüber Anhänge und Kommentare
/// (IAtlasCiPost, POST beliebigen Inhalts) unter denselben Regeln wie
/// IAtlasCiSend.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.CiHttp;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Net.URLClient,
  System.Net.HttpClient,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.BoundedStream,
  Atlas.IDE.Tracker.Issues.Internals.CiAuthorization;

type
  /// <summary>HTTP-Zugriff mit fester Anmeldung für einen Server: Abfragen, Artefakte, Änderungen am Tracker.</summary>
  TAtlasCiHttpTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiDownload, IAtlasCiArtifacts,
    IAtlasCiSend, IAtlasCiPost, IAtlasCiCancel, IAtlasCiConditional)
  private type
    /// <summary>Eine Anfrage: AMethod "GET", "POST", "PATCH" oder "DELETE"; Body nur bei POST und PATCH, mit
    /// ContentType; IfModifiedSince '' = ohne (#1271).</summary>
    TRequest = record
      Method: string;
      Url: string;
      Accept: string;
      ContentType: string;
      IfModifiedSince: string;
      Body: TBytes;
      TimeoutMs: Integer;
      MaxBytes: Integer;
      /// <summary>Artefakt: Weiterleitung auf andere Rechner über https erlaubt (#1435).</summary>
      Artifact: Boolean;
      /// <summary>Ohne Inhalt und Bedingung; Inhaltstyp JSON.</summary>
      class function Create(const AMethod, AUrl, AAccept: string; ATimeoutMs, AMaxBytes: Integer): TRequest;
        static;
    end;

    /// <summary>Antwort: Status, Inhalt und die Köpfe Last-Modified und X-Poll-Interval.</summary>
    TReply = record
      Status: Integer;
      Bytes: TBytes;
      LastModified: string;
      PollInterval: string;
      Error: TAtlasCiFetchError;
    end;
  private
    FServer: string;
    FUser: string;
    FToken: string;
    FScheme: TAtlasCiAuthScheme;
    FCancelled: Integer;
    /// <summary>Anfrage ARequest samt Weiterleitungen ausführen; False mit AReply.Error bei Abbruch, Netzfehler oder
    /// Zeitgrenze.</summary>
    function Request(const ARequest: TRequest; out AReply: TReply): Boolean;
    /// <summary>Anfrage an AUrl (nach Weiterleitungen) beginnen; ASource nur bei POST und PATCH.</summary>
    function StartRequest(AClient: THTTPClient; const ARequest: TRequest; const AUrl: string;
      ASource, AContent: TBytesStream): IAsyncResult;
    /// <summary>Auf das Ende von AAsync warten; False mit AError bei Zeitgrenze, Abbruch oder Entladen.</summary>
    function AwaitResponse(const AAsync: IAsyncResult; const ADeadline: TAtlasDeadline;
      var AError: TAtlasCiFetchError): Boolean;
    /// <summary>Anfrage samt Weiterleitungen senden und die Antwort in AReply lesen; False mit AReply.Error bei
    /// Netzfehler, Zeitgrenze oder Abbruch.</summary>
    function Exchange(AClient: THTTPClient; const ARequest: TRequest; ASource: TBytesStream;
      AContent: TAtlasBoundedStream; var AReply: TReply): Boolean;
    /// <summary>Schreiben nur angemeldet beim eingetragenen Server über https, nie ohne Token.</summary>
    function MayWrite(const AUrl: string): Boolean;
    /// <summary>Anmeldekopf für AUrl; leer ohne Token oder wenn AUrl nicht zum Server gehört.</summary>
    function AuthHeaders(const AUrl: string): TNetHeaders;
    /// <summary>Wurde Cancel aufgerufen? Threadsicher.</summary>
    function Cancelled: Boolean;
  public
    /// <summary>Anmeldung der Art AScheme beim Server AServer (wie TAtlasCiJob.Server); AToken leer = ohne
    /// Anmeldung. AUser nur bei Basic.</summary>
    constructor Create(AScheme: TAtlasCiAuthScheme; const AServer, AUser, AToken: string);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function GetBytes(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer; out ABytes: TBytes;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function SignedIn: Boolean;
    /// <inheritdoc/>
    function GetArtifact(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer;
      out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse):
      Boolean;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function GetConditional(const AUrl, AIfModifiedSince: string; ATimeoutMs: Integer;
      out AResponse: TAtlasCiResponse): Boolean;
    /// <inheritdoc/>
    function Post(const AUrl, AContentType: string; const ABody: TBytes; ATimeoutMs: Integer;
      out AResponse: TAtlasCiResponse): Boolean;
  end;

  /// <summary>IAtlasCiTransports über TAtlasCiHttpTransport (#1455); erzeugt nur die Komposition des Moduls
  /// Tracker.</summary>
  TAtlasCiHttpTransports = class(TInterfacedObject, IAtlasCiTransports)
  public
    /// <inheritdoc/>
    function Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
    /// <inheritdoc/>
    function Bearer(const AServer, AToken: string): IAtlasCiTransport;
    /// <inheritdoc/>
    function PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
  end;

implementation

uses
  System.NetConsts,
  System.Math,
  System.StrUtils,
  Atlas.Plugin.Diagnostics.AsyncWait,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Tracker.Issues.Internals.CiAddresses;

const
  // Testberichte mit tree=… bleiben klein; mehr nimmt der Antwort-Stream nicht an.
  cMaxBytes = 8 * 1024 * 1024;
  cMaxRedirects = 3;

function IsRedirect(AStatus: Integer): Boolean;
begin
  Result := (AStatus = TAtlasHttpStatus.cMovedPermanently) or (AStatus = TAtlasHttpStatus.cFound) or
    (AStatus = TAtlasHttpStatus.cSeeOther) or (AStatus = TAtlasHttpStatus.cTemporaryRedirect) or
    (AStatus = TAtlasHttpStatus.cPermanentRedirect);
end;

{ TAtlasCiHttpTransport }

constructor TAtlasCiHttpTransport.Create(AScheme: TAtlasCiAuthScheme; const AServer, AUser, AToken: string);
begin
  inherited Create;
  FScheme := AScheme;
  FServer := LowerCase(AServer);
  FUser := AUser;
  FToken := AToken;
end;

destructor TAtlasCiHttpTransport.Destroy;
begin
  // Das Token nicht länger als nötig im Speicher lassen.
  if FToken <> '' then
  begin
    UniqueString(FToken);
    FillChar(PChar(FToken)^, Length(FToken) * SizeOf(Char), 0);
  end;
  inherited;
end;

function TAtlasCiHttpTransport.StartRequest(AClient: THTTPClient; const ARequest: TRequest; const AUrl: string;
  ASource, AContent: TBytesStream): IAsyncResult;
var
  mHeaders: TNetHeaders;
begin
  mHeaders := AuthHeaders(AUrl);
  if ARequest.IfModifiedSince <> '' then
  begin
    mHeaders := mHeaders + [TNetHeader.Create('If-Modified-Since', ARequest.IfModifiedSince)];
  end;
  AContent.Clear;
  if ARequest.Method = 'GET' then
  begin
    Result := AClient.BeginGet(AUrl, AContent, mHeaders);
    Exit;
  end;
  if ARequest.Method = 'DELETE' then
  begin
    // Ohne Inhalt, also auch ohne Inhaltstyp.
    Result := AClient.BeginDelete(AUrl, AContent, mHeaders);
    Exit;
  end;
  mHeaders := mHeaders + [TNetHeader.Create('Content-Type', ARequest.ContentType)];
  ASource.Position := 0;
  if ARequest.Method = 'PATCH' then
  begin
    Result := AClient.BeginPatch(AUrl, ASource, AContent, mHeaders);
  end
  else
  begin
    Result := AClient.BeginPost(AUrl, ASource, AContent, mHeaders);
  end;
end;

function TAtlasCiHttpTransport.AwaitResponse(const AAsync: IAsyncResult; const ADeadline: TAtlasDeadline;
  var AError: TAtlasCiFetchError): Boolean;
var
  mEnd: TAtlasAsyncEnd;
begin
  // Bei einem Abbruch erst nach dem Ende der Anfrage zurück: Bis dahin benutzt der Task der RTL Client und Streams.
  mEnd := TAtlasAsyncWait.AwaitSettled(
    function: Boolean
    begin
      Result := AAsync.IsCompleted;
    end,
    procedure
    begin
      AAsync.Cancel;
    end, ADeadline,
    function: Boolean
    begin
      Result := Cancelled;
    end);
  Result := mEnd = TAtlasAsyncEnd.Done;
  if mEnd = TAtlasAsyncEnd.Timeout then
  begin
    AError := TAtlasCiFetchError.Timeout;
  end
  else if not Result then
  begin
    AError := TAtlasCiFetchError.Cancelled;
  end;
end;

/// <summary>ABytes als Text; was kein UTF-8 ist (Fehlerseite eines Proxys in ANSI), als ANSI. TEncoding.UTF8 wirft
/// dabei in Delphi, und aus „Anmeldung abgelehnt“ oder „nicht gefunden“ würde ein Netzwerkfehler.</summary>
function TextOf(const ABytes: TBytes): string;
begin
  Result := TAtlasTextFile.Decode(ABytes).Text;
end;

/// <summary>Antwort für die Aufrufer; Inhalt und X-Poll-Interval nur, wenn AOk.</summary>
function ResponseOf(const AReply: TAtlasCiHttpTransport.TReply; AOk: Boolean): TAtlasCiResponse;
begin
  Result := TAtlasCiResponse.Failed(AReply.Error);
  Result.Status := AReply.Status;
  Result.LastModified := AReply.LastModified;
  if AOk then
  begin
    Result.Text := TextOf(AReply.Bytes);
    if not TryStrToInt(Trim(AReply.PollInterval), Result.PollSeconds) or (Result.PollSeconds < 0) then
    begin
      Result.PollSeconds := 0;
    end;
  end;
end;

function TAtlasCiHttpTransport.MayWrite(const AUrl: string): Boolean;
begin
  Result := (FToken <> '') and TAtlasCiAddresses.MayAuthenticate(AUrl, FServer);
end;

function TAtlasCiHttpTransport.AuthHeaders(const AUrl: string): TNetHeaders;
var
  mName, mValue: string;
begin
  Result := nil;
  // Anmeldung nur über https beim eingetragenen Server.
  if TAtlasCiAddresses.MayAuthenticate(AUrl, FServer) and
    TAtlasCiAuthorization.Header(FScheme, FUser, FToken, mName, mValue) then
  begin
    Result := [TNetHeader.Create(mName, mValue)];
  end;
end;

function TAtlasCiHttpTransport.Cancelled: Boolean;
begin
  Result := AtomicCmpExchange(FCancelled, 0, 0) <> 0;
end;

function TAtlasCiHttpTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer;
  out AText: string; out AError: TAtlasCiFetchError): Boolean;
var
  mReply: TReply;
begin
  AText := '';
  Result := Request(TRequest.Create('GET', AUrl, 'application/json', ATimeoutMs, cMaxBytes), mReply);
  AStatus := mReply.Status;
  AError := mReply.Error;
  if Result then
  begin
    AText := TextOf(mReply.Bytes);
  end;
end;

function TAtlasCiHttpTransport.GetBytes(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer;
  out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
var
  mReply: TReply;
begin
  Result := Request(TRequest.Create('GET', AUrl, '*/*', ATimeoutMs, AMaxBytes), mReply);
  AStatus := mReply.Status;
  ABytes := mReply.Bytes;
  AError := mReply.Error;
end;

function TAtlasCiHttpTransport.SignedIn: Boolean;
begin
  Result := FToken <> '';
end;

function TAtlasCiHttpTransport.GetArtifact(const AUrl: string; ATimeoutMs, AMaxBytes: Integer;
  out AStatus: Integer; out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
var
  mRequest: TRequest;
  mReply: TReply;
begin
  mRequest := TRequest.Create('GET', AUrl, '*/*', ATimeoutMs, AMaxBytes);
  mRequest.Artifact := True;
  Result := Request(mRequest, mReply);
  AStatus := mReply.Status;
  ABytes := mReply.Bytes;
  AError := mReply.Error;
end;

function TAtlasCiHttpTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
var
  mRequest: TRequest;
  mReply: TReply;
begin
  Result := False;
  AResponse := TAtlasCiResponse.Failed(TAtlasCiFetchError.Unauthorized);
  if not MatchText(AMethod, ['POST', 'PATCH', 'DELETE']) or not MayWrite(AUrl) then
  begin
    Exit;
  end;
  mRequest := TRequest.Create(UpperCase(AMethod), AUrl, 'application/json', ATimeoutMs, cMaxBytes);
  mRequest.Body := TEncoding.UTF8.GetBytes(ABody);
  Result := Request(mRequest, mReply);
  AResponse := ResponseOf(mReply, Result);
end;

{ TAtlasCiHttpTransport.TRequest }

class function TAtlasCiHttpTransport.TRequest.Create(const AMethod, AUrl, AAccept: string;
  ATimeoutMs, AMaxBytes: Integer): TRequest;
const
  cJsonContentType = 'application/json; charset=utf-8';
begin
  Result := Default(TRequest);
  Result.Method := AMethod;
  Result.Url := AUrl;
  Result.Accept := AAccept;
  Result.ContentType := cJsonContentType;
  Result.IfModifiedSince := '';
  Result.Body := nil;
  Result.TimeoutMs := ATimeoutMs;
  Result.MaxBytes := AMaxBytes;
end;

procedure TAtlasCiHttpTransport.Cancel;
begin
  AtomicExchange(FCancelled, 1);
end;

/// <summary>Client ohne Cookies und ohne eigene Weiterleitungen, mit der Zeitgrenze von ARequest.</summary>
function ClientFor(const ARequest: TAtlasCiHttpTransport.TRequest): THTTPClient;
begin
  Result := THTTPClient.Create;
  // Kurz: Ein Abbruch während des Verbindungsaufbaus wirkt erst, wenn dieser endet.
  Result.ConnectionTimeout := TAtlasAsyncWait.ConnectTimeout(ARequest.TimeoutMs);
  Result.ResponseTimeout := ARequest.TimeoutMs;
  Result.HandleRedirects := False;
  Result.AllowCookies := False;
  Result.UserAgent := 'Atlas';
  Result.Accept := ARequest.Accept;
end;

function TAtlasCiHttpTransport.GetConditional(const AUrl, AIfModifiedSince: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
var
  mRequest: TRequest;
  mReply: TReply;
begin
  mRequest := TRequest.Create('GET', AUrl, 'application/json', ATimeoutMs, cMaxBytes);
  mRequest.ContentType := '';
  mRequest.IfModifiedSince := AIfModifiedSince;
  Result := Request(mRequest, mReply);
  AResponse := ResponseOf(mReply, Result);
end;

function TAtlasCiHttpTransport.Post(const AUrl, AContentType: string; const ABody: TBytes; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
var
  mRequest: TRequest;
  mReply: TReply;
begin
  Result := False;
  AResponse := TAtlasCiResponse.Failed(TAtlasCiFetchError.Unauthorized);
  if not MayWrite(AUrl) then
  begin
    Exit;
  end;
  // Leerer Inhalt: nichts zu senden.
  if Length(ABody) = 0 then
  begin
    AResponse.Error := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  mRequest := TRequest.Create('POST', AUrl, 'application/json', ATimeoutMs, cMaxBytes);
  mRequest.ContentType := AContentType;
  mRequest.Body := ABody;
  Result := Request(mRequest, mReply);
  AResponse := ResponseOf(mReply, Result);
end;

/// <summary>Ziel einer Weiterleitung in AUrl; False mit Status und Fehler in AReply, wenn ihr nicht gefolgt wird.
/// </summary>
function FollowRedirect(const AResponse: IHTTPResponse; const ARequest: TAtlasCiHttpTransport.TRequest;
  var AUrl: string; var ARedirects: Integer; var AReply: TAtlasCiHttpTransport.TReply): Boolean;
var
  mNext: string;
  mAllowed: Boolean;
begin
  Result := False;
  AReply.Status := AResponse.StatusCode;
  // Geschrieben wird nur an die eingetragene Adresse: Eine Weiterleitung ist ein Fehler, der Inhalt ginge sonst
  // an ein anderes Ziel.
  if ARequest.Method <> 'GET' then
  begin
    AReply.Error := TAtlasCiFetchError.Server;
    Exit;
  end;
  Inc(ARedirects);
  mNext := TAtlasCiAddresses.Resolve(AUrl, AResponse.HeaderValue['Location']);
  mAllowed := TAtlasCiAddresses.RedirectAllowed(AUrl, mNext) or
    (ARequest.Artifact and TAtlasCiAddresses.ArtifactRedirectAllowed(AUrl, mNext));
  if (ARedirects > cMaxRedirects) or not mAllowed then
  begin
    // Fremdes Ziel (z. B. Anmeldeseite eines anderen Rechners): wie eine abgelehnte Anmeldung.
    AReply.Error := TAtlasCiFetchError.Unauthorized;
    Exit;
  end;
  AReply.Status := 0;
  AUrl := mNext;
  Result := True;
end;

/// <summary>Status, Köpfe und Inhalt der letzten Antwort in AReply; die Größengrenze hat AContent schon beim Lesen
/// geprüft.</summary>
procedure ReadReply(const AResponse: IHTTPResponse; AContent: TBytesStream;
  var AReply: TAtlasCiHttpTransport.TReply);
begin
  AReply.Status := AResponse.StatusCode;
  AReply.LastModified := AResponse.HeaderValue['Last-Modified'];
  AReply.PollInterval := AResponse.HeaderValue['X-Poll-Interval'];
  AReply.Bytes := Copy(AContent.Bytes, 0, AContent.Size);
  AReply.Error := TAtlasCiFetchError.None;
end;

/// <summary>Fehler einer Anfrage, die mit einer Ausnahme endete: Invalid, wenn die Antwort über der Größengrenze
/// lag, Timeout nach der Zeitgrenze, sonst Network.</summary>
function FailureAfter(const ADeadline: TAtlasDeadline; AContent: TAtlasBoundedStream): TAtlasCiFetchError;
begin
  Result := TAtlasCiFetchError.Network;
  if AContent.Exceeded then
  begin
    Result := TAtlasCiFetchError.Invalid;
  end
  else if ADeadline.Reached then
  begin
    Result := TAtlasCiFetchError.Timeout;
  end;
end;

function TAtlasCiHttpTransport.Exchange(AClient: THTTPClient; const ARequest: TRequest; ASource: TBytesStream;
  AContent: TAtlasBoundedStream; var AReply: TReply): Boolean;
var
  mAsync: IAsyncResult;
  mResponse: IHTTPResponse;
  mDeadline: TAtlasDeadline;
  mUrl: string;
  mRedirects: Integer;
begin
  Result := False;
  mUrl := ARequest.Url;
  mRedirects := 0;
  mDeadline := TAtlasDeadline.After(Cardinal(Max(ARequest.TimeoutMs, 0)));
  try
    try
      repeat
        mAsync := StartRequest(AClient, ARequest, mUrl, ASource, AContent);
        if not AwaitResponse(mAsync, mDeadline, AReply.Error) then
        begin
          Exit;
        end;
        mResponse := THTTPClient.EndAsyncHTTP(mAsync);
        if IsRedirect(mResponse.StatusCode) and not FollowRedirect(mResponse, ARequest, mUrl, mRedirects,
          AReply) then
        begin
          Exit;
        end;
      until not IsRedirect(mResponse.StatusCode);
      ReadReply(mResponse, AContent, AReply);
      Result := True;
    except
      // Kein Netz, Name unbekannt, Zertifikat abgelehnt, Antwort zu groß …: still als Fehler der Abfrage.
      on E: Exception do
      begin
        if not ((E is ENetException) or (E is EStreamError) or (E is EOSError) or (E is EAtlasStreamLimit)) then
        begin
          raise;
        end;
        AReply.Error := FailureAfter(mDeadline, AContent);
      end;
    end;
  finally
    // Erst die Schnittstellen lösen, sie verweisen auf den Client.
    mResponse := nil;
    mAsync := nil;
  end;
end;

function TAtlasCiHttpTransport.Request(const ARequest: TRequest; out AReply: TReply): Boolean;
var
  mClient: THTTPClient;
  mContent: TAtlasBoundedStream;
  mSource: TBytesStream;
begin
  Result := False;
  AReply := Default(TReply);
  AReply.Error := TAtlasCiFetchError.Network;
  if Cancelled then
  begin
    AReply.Error := TAtlasCiFetchError.Cancelled;
    Exit;
  end;
  mClient := ClientFor(ARequest);
  mContent := TAtlasBoundedStream.Create(ARequest.MaxBytes);
  mSource := nil;
  if ARequest.Method <> 'GET' then
  begin
    mSource := TBytesStream.Create(ARequest.Body);
  end;
  try
    Result := Exchange(mClient, ARequest, mSource, mContent, AReply);
  finally
    mSource.Free;
    mContent.Free;
    mClient.Free;
  end;
end;

{ TAtlasCiHttpTransports }

function TAtlasCiHttpTransports.Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
begin
  Result := TAtlasCiHttpTransport.Create(TAtlasCiAuthScheme.Basic, AServer, AUser, AToken);
end;

function TAtlasCiHttpTransports.Bearer(const AServer, AToken: string): IAtlasCiTransport;
begin
  Result := TAtlasCiHttpTransport.Create(TAtlasCiAuthScheme.Bearer, AServer, '', AToken);
end;

function TAtlasCiHttpTransports.PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
begin
  Result := TAtlasCiHttpTransport.Create(TAtlasCiAuthScheme.PrivateToken, AServer, '', AToken);
end;

end.
