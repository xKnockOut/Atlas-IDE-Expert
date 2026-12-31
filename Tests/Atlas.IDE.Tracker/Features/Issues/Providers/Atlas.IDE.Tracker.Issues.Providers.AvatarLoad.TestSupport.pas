/// <summary>Nachgestelltes Netz samt Anmeldespeicher für die Tests der Bilder von Personen (#2455).</summary>
unit Atlas.IDE.Tracker.Issues.Providers.AvatarLoad.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Anmeldespeicher und Netz in einem: gibt Transporte aus und merkt sich jede Anfrage.</summary>
  TFakeAvatarNet = class(TInterfacedObject, IAtlasCiCredentialStore, IAtlasCiTransports)
  public const
    /// <summary>Vor der Adresse in Requests, wenn das Token mitging.</summary>
    cSigned = 'Token ';
    /// <summary>Vor der Adresse in Requests, wenn es nicht mitging.</summary>
    cAnonymous = 'ohne ';
  private
    /// <summary>Server mit gespeichertem Token.</summary>
    FServers: TArray<string>;
    /// <summary>Anfragen der Reihe nach.</summary>
    FRequests: TArray<string>;
    /// <summary>Inhalt jeder Antwort.</summary>
    FData: TBytes;
    /// <summary>HTTP-Status jeder Antwort; 0 = keine Antwort.</summary>
    FStatus: Integer;
    /// <summary>Größengrenze der letzten Anfrage.</summary>
    FMaxBytes: Integer;
    /// <summary>Während einer Anfrage zu rufen; nil = nichts.</summary>
    FOnRequest: TProc;
  public
    /// <summary>Netz, das mit AData und Status 200 antwortet; AServers haben ein gespeichertes Token.</summary>
    constructor Create(const AServers: TArray<string>; const AData: TBytes);
    /// <summary>Kopf eines PNG mit 96 mal 96 Bildpunkten; für den Speicher ein Bild.</summary>
    class function Png: TBytes; static;
    /// <summary>Zugang über ANet mit den Anbietern GitHub und YouTrack.</summary>
    class function AccessTo(ANet: TFakeAvatarNet): IAtlasTrackerAccess; static;
    /// <summary>Token des Eintrags ATarget, wenn sein Server eins hat.</summary>
    function Read(const ATarget: string; out AUser, AToken: string): Boolean;
    /// <summary>Speichert nichts.</summary>
    function Write(const ATarget, AUser, AToken, AComment: string): Boolean;
    /// <summary>Löscht nichts.</summary>
    function Delete(const ATarget: string): Boolean;
    /// <summary>Transport mit Token für AServer.</summary>
    function Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
    /// <summary>Transport mit Token für AServer.</summary>
    function Bearer(const AServer, AToken: string): IAtlasCiTransport;
    /// <summary>Transport mit Token für AServer.</summary>
    function PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
    /// <summary>Alle Anfragen, mit Komma getrennt.</summary>
    function Log: string;
    /// <summary>Inhalt jeder Antwort.</summary>
    property Data: TBytes read FData write FData;
    /// <summary>HTTP-Status jeder Antwort; 0 = keine Antwort.</summary>
    property Status: Integer read FStatus write FStatus;
    /// <summary>Größengrenze der letzten Anfrage.</summary>
    property MaxBytes: Integer read FMaxBytes;
    /// <summary>Während einer Anfrage zu rufen; nil = nichts.</summary>
    property OnRequest: TProc read FOnRequest write FOnRequest;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Providers.TrackerAccess,
  Atlas.IDE.Tracker.Issues.Internals.CiAddresses,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Transport von TFakeAvatarNet; schickt das Token nach derselben Regel mit wie der echte.</summary>
  TFakeAvatarTransport = class(TNoReadTransport, IAtlasCiDownload, IAtlasCiCancel)
  private
    /// <summary>Netz, das die Anfragen merkt.</summary>
    FNet: TFakeAvatarNet;
    /// <summary>Hält FNet.</summary>
    FNetRef: IInterface;
    /// <summary>Server, der das Token bekommen darf.</summary>
    FServer: string;
    /// <summary>Wurde abgebrochen?</summary>
    FCancelled: Boolean;
  public
    /// <summary>Transport von ANet mit Token für AServer.</summary>
    constructor Create(ANet: TFakeAvatarNet; const AServer: string);
    /// <summary>Merkt die Anfrage und antwortet wie im Netz eingestellt; nach Cancel ohne Antwort.</summary>
    function GetBytes(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer; out ABytes: TBytes;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Bricht die laufende Anfrage ab.</summary>
    procedure Cancel;
  end;

{ TFakeAvatarTransport }

constructor TFakeAvatarTransport.Create(ANet: TFakeAvatarNet; const AServer: string);
begin
  inherited Create;
  FNet := ANet;
  FNetRef := ANet;
  FServer := AServer;
end;

function TFakeAvatarTransport.GetBytes(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer;
  out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
var
  mHead: string;
begin
  mHead := TFakeAvatarNet.cAnonymous;
  if TAtlasCiAddresses.MayAuthenticate(AUrl, FServer) then
  begin
    mHead := TFakeAvatarNet.cSigned;
  end;
  FNet.FRequests := FNet.FRequests + [mHead + AUrl];
  FNet.FMaxBytes := AMaxBytes;
  if Assigned(FNet.FOnRequest) then
  begin
    FNet.FOnRequest();
  end;
  AStatus := FNet.FStatus;
  ABytes := FNet.FData;
  AError := TAtlasCiFetchError.None;
  Result := (AStatus > 0) and not FCancelled;
end;

procedure TFakeAvatarTransport.Cancel;
begin
  FCancelled := True;
end;

{ TFakeAvatarNet }

constructor TFakeAvatarNet.Create(const AServers: TArray<string>; const AData: TBytes);
begin
  inherited Create;
  FServers := AServers;
  FData := AData;
  FStatus := TAtlasHttpStatus.cOk;
end;

class function TFakeAvatarNet.Png: TBytes;
const
  cEdge = 96;
begin
  Result := TBytes.Create($89, $50, $4E, $47, $0D, $0A, $1A, $0A, 0, 0, 0, 13, $49, $48, $44, $52, 0, 0, 0, cEdge,
    0, 0, 0, cEdge);
end;

class function TFakeAvatarNet.AccessTo(ANet: TFakeAvatarNet): IAtlasTrackerAccess;
var
  mParts: TAtlasAccessParts;
  mProviders: TAtlasTrackerProvidersFactory;
begin
  mParts := Default(TAtlasAccessParts);
  mParts.Prompts := TTrackerTestEnvironment.Prompts();
  mParts.Credentials := ANet;
  mParts.Transports := ANet;
  mProviders :=
    function: TArray<IAtlasTrackerProvider>
    begin
      SetLength(Result, 2);
      Result[0] := TAtlasYouTrackTracker.Create;
      Result[1] := TAtlasGitHubTracker.Create;
    end;
  Result := TAtlasTrackerAccess.Create(mProviders, mParts);
end;

function TFakeAvatarNet.Read(const ATarget: string; out AUser, AToken: string): Boolean;
var
  mServer: string;
begin
  AUser := '';
  AToken := '';
  Result := False;
  for mServer in FServers do
  begin
    if ATarget.EndsWith(mServer) then
    begin
      AToken := 'geheim';
      Result := True;
    end;
  end;
end;

function TFakeAvatarNet.Write(const ATarget, AUser, AToken, AComment: string): Boolean;
begin
  Result := False;
end;

function TFakeAvatarNet.Delete(const ATarget: string): Boolean;
begin
  Result := False;
end;

function TFakeAvatarNet.Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
begin
  Result := TFakeAvatarTransport.Create(Self, AServer);
end;

function TFakeAvatarNet.Bearer(const AServer, AToken: string): IAtlasCiTransport;
begin
  Result := TFakeAvatarTransport.Create(Self, AServer);
end;

function TFakeAvatarNet.PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
begin
  Result := TFakeAvatarTransport.Create(Self, AServer);
end;

function TFakeAvatarNet.Log: string;
begin
  Result := string.Join(', ', FRequests);
end;

end.
