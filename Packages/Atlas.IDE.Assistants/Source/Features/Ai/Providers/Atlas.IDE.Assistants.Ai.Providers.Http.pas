/// <summary>HTTPS für die KI-Anbieter über THTTPClient, aus einem Hintergrund-Thread, mit Abbruch und Zeitgrenze
/// (#1922).</summary>
/// <remarks>
/// Wie die Abfragen des Build-Servers: asynchron, beendet beim Abbruchsignal des Plugins (TAtlasShutdown), bei Cancel
/// oder nach der Zeitgrenze; Client und Streams werden erst nach dem Ende einer abgebrochenen Anfrage freigegeben
/// (TAtlasAsyncWait.AwaitSettled). Die Antwort liest ein Stream mit Größengrenze. Keine Cookies und keine
/// Weiterleitungen: Der Schlüssel geht nur an die eingetragene Adresse. Weder Adresse noch Köpfe kommen ins Protokoll.
/// </remarks>
unit Atlas.IDE.Assistants.Ai.Providers.Http;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Net.URLClient,
  System.Net.HttpClient,
  Atlas.Plugin.Diagnostics.BoundedStream,
  Atlas.IDE.Assistants.Ai.Contract;

type
  TAtlasAiHttpClient = class(TInterfacedObject, IAtlasAiHttp)
  public const
    /// <summary>Größte Antwort; Vorschläge und Zusammenfassungen sind klein.</summary>
    cMaxBytes = 2 * 1024 * 1024;
  private type
    /// <summary>Client und Streams einer Anfrage; gehören Send.</summary>
    TExchange = record
      Client: THTTPClient;
      Source: TStream;
      Content: TAtlasBoundedStream;
    end;
  private
    FCancelled: Integer;
    /// <summary>Wurde Cancel gerufen?</summary>
    function Cancelled: Boolean;
    /// <summary>Anfrage AMethod an AUrl asynchron ausführen und bis zum Ende, zum Abbruch oder zur Zeitgrenze
    /// warten.</summary>
    function Run(const AExchange: TExchange; const AMethod, AUrl: string; const AHeaders: TNetHeaders;
      ATimeoutMs: Integer): TAtlasAiHttpReply;
  public
    /// <inheritdoc/>
    function Send(const AMethod, AUrl: string; const AHeaders: TArray<TAtlasAiHeader>; const ABody: string;
      ATimeoutMs: Integer): TAtlasAiHttpReply;
    /// <inheritdoc/>
    procedure Cancel;
  end;

implementation

uses
  System.Types,
  System.Math,
  Atlas.Text.Encoding,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.AsyncWait;

{ TAtlasAiHttpClient }

function TAtlasAiHttpClient.Cancelled: Boolean;
begin
  Result := AtomicCmpExchange(FCancelled, 0, 0) <> 0;
end;

procedure TAtlasAiHttpClient.Cancel;
begin
  AtomicExchange(FCancelled, 1);
end;

/// <summary>Köpfe für THTTPClient.</summary>
function NetHeadersOf(const AHeaders: TArray<TAtlasAiHeader>): TNetHeaders;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AHeaders));
  for mIndex := 0 to High(AHeaders) do
  begin
    Result[mIndex] := TNetHeader.Create(AHeaders[mIndex].Name, AHeaders[mIndex].Value);
  end;
end;

/// <summary>Fehler nach dem Ende des Wartens.</summary>
function FailureOf(AEnd: TAtlasAsyncEnd): TAtlasAiError;
begin
  if AEnd = TAtlasAsyncEnd.Timeout then
  begin
    Result := TAtlasAiError.Timeout;
  end
  else
  begin
    Result := TAtlasAiError.Cancelled;
  end;
end;

/// <summary>Fehler des Netzes oder der Übertragung (kein Netz, Name unbekannt, Zertifikat, Antwort zu groß)?
/// Andere Ausnahmen sind Programmfehler.</summary>
function IsNetError(AE: Exception): Boolean;
begin
  Result := (AE is ENetException) or (AE is EStreamError) or (AE is EOSError);
end;

/// <summary>Grund einer gescheiterten Anfrage: Antwort zu groß, Zeitlimit oder Dienst nicht erreichbar.</summary>
function ErrorFailure(AExceeded, ATimedOut: Boolean): TAtlasAiError;
begin
  Result := TAtlasAiError.Unreachable;
  if AExceeded then
  begin
    Result := TAtlasAiError.BadAnswer;
  end
  else if ATimedOut then
  begin
    Result := TAtlasAiError.Timeout;
  end;
end;

function TAtlasAiHttpClient.Run(const AExchange: TExchange; const AMethod, AUrl: string;
  const AHeaders: TNetHeaders; ATimeoutMs: Integer): TAtlasAiHttpReply;
var
  mAsync: IAsyncResult;
  mResponse: IHTTPResponse;
  mDeadline: TAtlasDeadline;
  mEnd: TAtlasAsyncEnd;
begin
  Result := Default(TAtlasAiHttpReply);
  mDeadline := TAtlasDeadline.After(Cardinal(Max(ATimeoutMs, 0)));
  try
    if SameText(AMethod, 'POST') then
    begin
      mAsync := AExchange.Client.BeginPost(AUrl, AExchange.Source, AExchange.Content, AHeaders);
    end
    else
    begin
      mAsync := AExchange.Client.BeginGet(AUrl, AExchange.Content, AHeaders);
    end;
    // Bei einem Abbruch erst nach dem Ende der Anfrage zurück: Bis dahin benutzt der Task der RTL Client und Streams.
    mEnd := TAtlasAsyncWait.AwaitSettled(
      function: Boolean
      begin
        Result := mAsync.IsCompleted;
      end,
      procedure
      begin
        mAsync.Cancel;
      end, mDeadline,
      function: Boolean
      begin
        Result := Cancelled;
      end);
    if mEnd <> TAtlasAsyncEnd.Done then
    begin
      Result.Failure := FailureOf(mEnd);
      Exit;
    end;
    mResponse := THTTPClient.EndAsyncHTTP(mAsync);
    Result.Status := mResponse.StatusCode;
    // Fehlerseiten von Gateways sind nicht immer UTF-8; der Rumpf bleibt lesbar, statt dass die Anfrage ohne
    // Ergebnis endet (TEncoding.UTF8 wirft unter Delphi).
    Result.Body := TTextEncodingProbe.DecodeMixedLines(
      Copy(AExchange.Content.Bytes, 0, Integer(AExchange.Content.Size)));
  except
    // Kein Netz, Name unbekannt, Zertifikat abgelehnt, Antwort zu groß …: still als Fehler der Anfrage.
    on E: Exception do
    begin
      if not IsNetError(E) then
      begin
        raise;
      end;
      Result.Status := 0;
      Result.Failure := ErrorFailure(AExchange.Content.Exceeded, mDeadline.Reached);
    end;
  end;
  // Erst die Schnittstellen lösen, sie verweisen auf den Client.
  mResponse := nil;
  mAsync := nil;
end;

function TAtlasAiHttpClient.Send(const AMethod, AUrl: string; const AHeaders: TArray<TAtlasAiHeader>;
  const ABody: string; ATimeoutMs: Integer): TAtlasAiHttpReply;
var
  mExchange: TExchange;
begin
  Result := Default(TAtlasAiHttpReply);
  if Cancelled then
  begin
    Result.Failure := TAtlasAiError.Cancelled;
    Exit;
  end;
  mExchange.Client := THTTPClient.Create;
  mExchange.Content := TAtlasBoundedStream.Create(cMaxBytes);
  mExchange.Source := TBytesStream.Create(TEncoding.UTF8.GetBytes(ABody));
  try
    // Kurz: Ein Abbruch während des Verbindungsaufbaus wirkt erst, wenn dieser endet.
    mExchange.Client.ConnectionTimeout := TAtlasAsyncWait.ConnectTimeout(ATimeoutMs);
    mExchange.Client.ResponseTimeout := ATimeoutMs;
    mExchange.Client.HandleRedirects := False;
    mExchange.Client.AllowCookies := False;
    mExchange.Client.UserAgent := 'Atlas';
    mExchange.Client.Accept := 'application/json';
    Result := Run(mExchange, AMethod, AUrl, NetHeadersOf(AHeaders), ATimeoutMs);
  finally
    mExchange.Source.Free;
    mExchange.Content.Free;
    mExchange.Client.Free;
  end;
end;

end.
