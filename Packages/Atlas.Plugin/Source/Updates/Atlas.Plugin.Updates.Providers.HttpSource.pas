/// <summary>Versionsdatei über HTTPS aus einem Hintergrund-Thread lesen (#495), abbrechbar und mit Zeit- und
/// Größengrenze.</summary>
/// <remarks>
/// Jede Abfrage läuft asynchron und wird abgebrochen, sobald das Abbruchsignal des Plugins kommt (TAtlasShutdown,
/// Entladen in unter 1 s) oder die Zeit abgelaufen ist; Client und Antwort-Stream werden erst nach dem Ende der
/// abgebrochenen Anfrage freigegeben (TAtlasAsyncWait.AwaitSettled). Die Antwort liest ein Stream mit Größengrenze
/// (cMaxBytes). Weiterleitungen folgt Atlas selbst, höchstens fünf und nur auf https; gesendet wird außer der Adresse
/// nichts (keine Cookies). Nach einem Verbindungsfehler folgen bis zu zwei weitere Versuche innerhalb derselben Frist
/// (TAtlasUpdateAttempts); Fehler der Verbindung meldet sie mit dem WinHTTP-Code (TAtlasNetFailure).</remarks>
unit Atlas.Plugin.Updates.Providers.HttpSource;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Updates.Contract;

type
  TAtlasHttpVersionSource = class(TInterfacedObject, IAtlasVersionSource)
  public
    /// <inheritdoc/>
    function Fetch(const AUrl: string; ATimeoutMs: Integer; out AText, AError: string): Boolean;
  end;

implementation

uses
  System.Classes,
  System.Types,
  System.Math,
  System.Net.HttpClient,
  System.Net.URLClient,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.AsyncWait,
  Atlas.Plugin.Diagnostics.BoundedStream,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Updates.NetFailure,
  Atlas.Plugin.Updates.Internals.Attempts;

const
  // Die Versionsdatei ist ein paar Byte groß; mehr nimmt der Antwort-Stream nicht an.
  cMaxBytes = 64 * 1024;
  cMaxRedirects = 5;
  cHttpOk = 200;
  /// <summary>Statuscodes der Weiterleitungen: 301, 302, 303, 307, 308.</summary>
  cRedirectCodes: array[0..4] of Integer = (301, 302, 303, 307, 308);
  // Gründe fürs Protokoll (nie übersetzt).
  cHttpsOnly = 'nur https';
  cTooManyRedirects = 'zu viele Weiterleitungen';
  cHttpStatus = 'HTTP %d';
  cTooLarge = 'Antwort zu groß';
  cInterrupted = 'abgebrochen';

function IsRedirect(AStatus: Integer): Boolean;
var
  mCode: Integer;
begin
  for mCode in cRedirectCodes do
  begin
    if AStatus = mCode then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Versuch mit dem Grund AError, den eine Wiederholung nicht ändert.</summary>
function Refused(const AError: string): TAtlasUpdateAttempt;
begin
  Result.Ended := TAtlasUpdateAttemptEnd.Refused;
  Result.Error := AError;
end;

/// <summary>Holt AUrl in AContent; False, wenn das Abbruchsignal kommt oder ADeadline erreicht ist.</summary>
function AwaitGet(AClient: THTTPClient; const AUrl: string; AContent: TAtlasBoundedStream;
  const ADeadline: TAtlasDeadline; out AResponse: IHTTPResponse): Boolean;
var
  mAsync: IAsyncResult;
begin
  AResponse := nil;
  AContent.Clear;
  mAsync := AClient.BeginGet(AUrl, AContent);
  // Bei einem Abbruch erst nach dem Ende der Anfrage zurück: Bis dahin schreibt der Task der RTL in AContent.
  Result := TAtlasAsyncWait.AwaitSettled(
    function: Boolean
    begin
      Result := mAsync.IsCompleted;
    end,
    procedure
    begin
      mAsync.Cancel;
    end, ADeadline, nil) = TAtlasAsyncEnd.Done;
  if Result then
  begin
    AResponse := THTTPClient.EndAsyncHTTP(mAsync);
  end;
end;

/// <summary>Holt AUrl und folgt Weiterleitungen (höchstens cMaxRedirects, nur auf https), solange ADeadline reicht.
/// Done mit AResponse; sonst der Grund in Error.</summary>
function FollowRedirects(AClient: THTTPClient; const AUrl: string; AContent: TAtlasBoundedStream;
  const ADeadline: TAtlasDeadline; out AResponse: IHTTPResponse): TAtlasUpdateAttempt;
var
  mUrl: string;
  mRedirects: Integer;
begin
  Result.Ended := TAtlasUpdateAttemptEnd.Done;
  Result.Error := '';
  mUrl := AUrl;
  mRedirects := 0;
  repeat
    if not mUrl.StartsWith('https://', True) then
    begin
      Result := Refused(cHttpsOnly);
    end
    else if not AwaitGet(AClient, mUrl, AContent, ADeadline, AResponse) then
    begin
      Result.Ended := TAtlasUpdateAttemptEnd.Interrupted;
      Result.Error := cInterrupted;
    end
    else if IsRedirect(AResponse.StatusCode) then
    begin
      Inc(mRedirects);
      mUrl := AResponse.HeaderValue['Location'];
      if mRedirects > cMaxRedirects then
      begin
        Result := Refused(cTooManyRedirects);
      end;
    end;
  until (Result.Ended <> TAtlasUpdateAttemptEnd.Done) or not IsRedirect(AResponse.StatusCode);
end;

/// <summary>Ein Versuch, den Text unter AUrl über AContent zu holen; Verbindungsfehler enden mit Lost, eine zu große
/// Antwort und jeder andere Status als 200 mit Refused.</summary>
function TryFetch(AClient: THTTPClient; const AUrl: string; AContent: TAtlasBoundedStream;
  const ADeadline: TAtlasDeadline; out AText: string): TAtlasUpdateAttempt;
var
  mResponse: IHTTPResponse;
begin
  AText := '';
  try
    Result := FollowRedirects(AClient, AUrl, AContent, ADeadline, mResponse);
    if Result.Ended <> TAtlasUpdateAttemptEnd.Done then
    begin
      Exit;
    end;
    if mResponse.StatusCode = cHttpOk then
    begin
      AText := TEncoding.UTF8.GetString(AContent.Bytes, 0, AContent.Size);
    end
    else
    begin
      Result := Refused(Format(cHttpStatus, [mResponse.StatusCode]));
    end;
  except
    on E: Exception do
    begin
      Result := Refused(TAtlasNetFailure.Describe(E.Message, E.ClassName));
      if AContent.Exceeded then
      begin
        Result.Error := cTooLarge;
      end
      else if E is ENetException then
      begin
        Result.Ended := TAtlasUpdateAttemptEnd.Lost;
      end;
    end;
  end;
end;

{ TAtlasHttpVersionSource }

function TAtlasHttpVersionSource.Fetch(const AUrl: string; ATimeoutMs: Integer; out AText,
  AError: string): Boolean;
var
  mClient: THTTPClient;
  mContent: TAtlasBoundedStream;
  mDeadline: TAtlasDeadline;
  mLast: TAtlasUpdateAttempt;
  mText: string;
begin
  // mContent im try anlegen: Scheitert es, gibt finally den Client frei (Free auf nil ist harmlos).
  mContent := nil;
  mClient := THTTPClient.Create;
  try
    mContent := TAtlasBoundedStream.Create(cMaxBytes);
    // Kurz: Ein Abbruch während des Verbindungsaufbaus wirkt erst, wenn dieser endet.
    mClient.ConnectionTimeout := TAtlasAsyncWait.ConnectTimeout(ATimeoutMs);
    mClient.ResponseTimeout := ATimeoutMs;
    mClient.HandleRedirects := False;
    mClient.AllowCookies := False;
    mClient.UserAgent := 'Atlas';
    // Eine Frist für alle Versuche samt Pausen.
    mDeadline := TAtlasDeadline.After(Cardinal(Max(ATimeoutMs, 0)));
    mLast := TAtlasUpdateAttempts.Run(
      function: TAtlasUpdateAttempt
      begin
        Result := TryFetch(mClient, AUrl, mContent, mDeadline, mText);
      end,
      function(AMs: Cardinal): Boolean
      begin
        Result := TAtlasShutdown.Wait(AMs);
      end, mDeadline);
    AText := mText;
    AError := mLast.Error;
    Result := mLast.Ended = TAtlasUpdateAttemptEnd.Done;
  finally
    mContent.Free;
    mClient.Free;
  end;
end;

end.
