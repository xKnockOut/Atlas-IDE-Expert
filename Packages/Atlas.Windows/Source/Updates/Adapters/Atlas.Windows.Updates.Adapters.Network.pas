/// <summary>Adapter für Updates (#1519): lädt nur über https von den erlaubten Hosts mit dem Proxy des
/// Systems.</summary>
/// <remarks>
/// Framework-Feature "Updates" (#1519), Adapter: Laden über THTTPClient mit
/// dem Proxy des Systems. Nur https und nur die Hosts aus TUpdateHosts
/// (GitHub und seine Dateispeicher). Weiterleitungen (GitHub leitet Downloads
/// auf seinen Dateispeicher um) folgt Atlas selbst und prüft jede Adresse
/// (TUpdateRedirects); Cookies sind aus, denn THTTPClient gibt sie bei einer
/// Weiterleitung an den neuen Host weiter (Delphi 13). Fehlertexte nennen den
/// HTTP-Status, die Art des Fehlers oder den abgelehnten Host, nie die
/// Adresse.</remarks>
unit Atlas.Windows.Updates.Adapters.Network;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Updates.Contract;

type
  TUpdateWindowsNetwork = class(TInterfacedObject, IUpdateNetwork)
  public
    /// <inheritdoc/>
    function Fetch(const AUrl: string; out AText, AError: string): Boolean;
    /// <inheritdoc/>
    function Download(const AUrl, AFileName: string; const AProgress: TUpdateProgress; out AError: string): Boolean;
  end;

implementation

uses
  System.Net.HttpClient,
  System.Net.URLClient,
  Atlas.Text.Updates;

type
  /// <summary>Leitet den Fortschritt des Clients (Methodenzeiger) an die Methodenreferenz weiter.</summary>
  TUpdateDownloadProgress = class
  private
    FProgress: TUpdateProgress;
    FLast: Integer;
  public
    constructor Create(const AProgress: TUpdateProgress);
    procedure Received(const ASender: TObject; AContentLength, AReadCount: Int64; var AAbort: Boolean);
  end;

const
  cAgent = 'AtlasUpdate';
  cTimeoutMs = 30000;
  /// <summary>Versuche je Abruf: GitHub beendet Verbindungen zeitweise (WinHTTP 12030), frisch hochgeladene Dateien
  /// liefern kurz 404.</summary>
  cAttempts = 3;
  cRetryWaitMs = 2000;

{ TUpdateDownloadProgress }

constructor TUpdateDownloadProgress.Create(const AProgress: TUpdateProgress);
begin
  inherited Create;
  FProgress := AProgress;
  FLast := -1;
end;

procedure TUpdateDownloadProgress.Received(const ASender: TObject; AContentLength, AReadCount: Int64;
  var AAbort: Boolean);
var
  mPercent: Integer;
begin
  if AContentLength <= 0 then
  begin
    Exit;
  end;
  mPercent := Integer(AReadCount * 100 div AContentLength);
  if mPercent <> FLast then
  begin
    FLast := mPercent;
    FProgress(mPercent);
  end;
end;

function NewClient: THTTPClient;
begin
  Result := THTTPClient.Create;
  Result.UserAgent := cAgent;
  Result.ConnectionTimeout := cTimeoutMs;
  Result.ResponseTimeout := cTimeoutMs;
  Result.HandleRedirects := False;
  Result.AllowCookies := False;
end;

/// <summary>Holt AUrl (nach AStream, wenn angegeben) und folgt erlaubten Weiterleitungen. AError nennt den Status oder
/// die abgelehnte Weiterleitung; die Antwort behält dann deren Status, ein weiterer Versuch lohnt also nicht.</summary>
function GetFollowing(AClient: THTTPClient; const AUrl: string; AStream: TStream; out AError: string): IHTTPResponse;
var
  mUrl: string;
  mRedirects: Integer;
begin
  mUrl := AUrl;
  mRedirects := 0;
  repeat
    if AStream <> nil then
    begin
      // Ein abgebrochener Versuch und die Antwort einer Weiterleitung hinterlassen Teile der Datei.
      AStream.Size := 0;
    end;
    Result := AClient.Get(mUrl, AStream);
    AError := 'HTTP ' + IntToStr(Result.StatusCode);
    if not TUpdateRedirects.IsRedirect(Result.StatusCode) then
    begin
      Exit;
    end;
    Inc(mRedirects);
    mUrl := Result.HeaderValue['Location'];
  until not TUpdateRedirects.Accepts(mRedirects, mUrl, AError);
end;

/// <summary>Lohnt ein weiterer Versuch nach Status AStatus (0 = Verbindungsfehler)?</summary>
function Retryable(AStatus: Integer): Boolean;
begin
  Result := (AStatus = 0) or (AStatus = 404) or (AStatus >= 500);
end;

/// <summary>ATry bis zu cAttempts mal; liefert Erfolg und Status des letzten Versuchs.</summary>
function WithRetries(const ATry: TFunc<Integer>): Boolean;
var
  mAttempt, mStatus: Integer;
begin
  for mAttempt := 1 to cAttempts do
  begin
    mStatus := ATry();
    Result := mStatus = 200;
    if Result or not Retryable(mStatus) then
    begin
      Exit;
    end;
    if mAttempt < cAttempts then
    begin
      TThread.Sleep(cRetryWaitMs);
    end;
  end;
end;

{ TUpdateWindowsNetwork }

function TUpdateWindowsNetwork.Fetch(const AUrl: string; out AText, AError: string): Boolean;
var
  mClient: THTTPClient;
  mText, mError: string;
begin
  AText := '';
  if not TUpdateHosts.Accepts(AUrl, AError) then
  begin
    Exit(False);
  end;
  mClient := NewClient;
  try
    Result := WithRetries(
      function: Integer
      var
        mResponse: IHTTPResponse;
      begin
        Result := 0;
        try
          mResponse := GetFollowing(mClient, AUrl, nil, mError);
          Result := mResponse.StatusCode;
          if Result = 200 then
          begin
            mText := mResponse.ContentAsString(TEncoding.UTF8);
          end;
        except
          on mFailure: ENetException do
          begin
            mError := mFailure.ClassName + ': ' + mFailure.Message;
          end;
        end;
      end);
    AText := mText;
    if not Result then
    begin
      AError := mError;
    end;
  finally
    mClient.Free;
  end;
end;

function TUpdateWindowsNetwork.Download(const AUrl, AFileName: string; const AProgress: TUpdateProgress;
  out AError: string): Boolean;
var
  mClient: THTTPClient;
  mStream: TFileStream;
  mProgress: TUpdateDownloadProgress;
  mError: string;
begin
  if not TUpdateHosts.Accepts(AUrl, AError) then
  begin
    Exit(False);
  end;
  ForceDirectories(ExtractFileDir(AFileName));
  mProgress := nil;
  mStream := nil;
  mClient := nil;
  try
    mProgress := TUpdateDownloadProgress.Create(AProgress);
    mClient := NewClient;
    mStream := TFileStream.Create(AFileName, fmCreate);
    mClient.OnReceiveData := mProgress.Received;
    Result := WithRetries(
      function: Integer
      begin
        Result := 0;
        try
          Result := GetFollowing(mClient, AUrl, mStream, mError).StatusCode;
        except
          on mFailure: ENetException do
          begin
            mError := mFailure.ClassName + ': ' + mFailure.Message;
          end;
        end;
      end);
    if not Result then
    begin
      AError := mError;
    end;
  finally
    mStream.Free;
    mClient.Free;
    mProgress.Free;
  end;
end;

end.
