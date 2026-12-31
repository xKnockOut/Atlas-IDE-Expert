/// <summary>Netzzugriff des Abgleichs mit OSV.dev, der sich einen Ausfall merkt.</summary>
/// <remarks>
/// Host-Adapter (ISbomHttp): Hülle um den Netzzugriff des Abgleichs mit OSV.dev (#3616). Antwortet der Dienst nicht,
/// fragt eine Minute lang niemand mehr, der nicht länger warten darf als der vergebliche Versuch: Sonst wartete ein
/// Prüflauf über viele Projekte ohne Netz bei jedem Projekt von vorn. Wer mehr Zeit hat (--sbom nach dem
/// Release-Wächter), versucht es selbst. Eine Antwort beendet den Ausfall. Ein Objekt gilt für alle Projekte und
/// Threads eines Laufs bzw. einer Sitzung des Servers; die Shell legt es in TCoreSbomHost.Http.</remarks>
unit Adapters.Sbom.Outage;

interface

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract;

type
  /// <summary>ISbomHttp, das einen Ausfall des eigentlichen Zugriffs für alle Nutzer merkt. Threadsicher.</summary>
  TSbomOutageHttp = class(TInterfacedObject, ISbomHttp)
  public const
    /// <summary>So lange gilt ein Ausfall, in Millisekunden.</summary>
    cRetryMs = 60000;
  private
    FInner: TFunc<ISbomHttp>;
    FTicks: TFunc<UInt64>;
    FLock: TObject;
    /// <summary>Grund des Ausfalls; '' = keiner bekannt.</summary>
    FReason: string;
    FOutcome: TSbomHttpOutcome;
    /// <summary>Zeitlimit des vergeblichen Versuchs; High(Integer), wenn mehr Zeit nichts ändert.</summary>
    FTimeoutMs: Integer;
    /// <summary>Beginn des Ausfalls nach FTicks.</summary>
    FSince: UInt64;
    /// <summary>True, wenn der Ausfall für jemanden gilt, der ATimeoutMs warten darf; Ausgang und Grund dazu.
    /// </summary>
    function IsDown(ATimeoutMs: Integer; out AOutcome: TSbomHttpOutcome; out AError: string): Boolean;
    /// <summary>Merkt bzw. beendet den Ausfall nach dem Ausgang AOutcome eines Versuchs mit ATimeoutMs.</summary>
    procedure Remember(AOutcome: TSbomHttpOutcome; ATimeoutMs: Integer; const AError: string);
  public
    /// <summary>Hülle um den Zugriff aus AInner, der erst bei einer Anfrage entsteht; ATicks zählt Millisekunden
    /// (nil = die Uhr des Rechners).</summary>
    constructor Create(const AInner: TFunc<ISbomHttp>; const ATicks: TFunc<UInt64> = nil);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Post(const AUrl, ABody: string; ATimeoutMs: Integer; out AResponse, AError: string): TSbomHttpOutcome;
  end;

implementation

uses
  System.Classes,
  Atlas.Text.Locked;

/// <summary>Millisekunden seit dem Start des Rechners.</summary>
function MachineTicks: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

{ TSbomOutageHttp }

constructor TSbomOutageHttp.Create(const AInner: TFunc<ISbomHttp>; const ATicks: TFunc<UInt64>);
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FInner := AInner;
  FTicks := ATicks;
  if not Assigned(FTicks) then
  begin
    FTicks := MachineTicks;
  end;
end;

destructor TSbomOutageHttp.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TSbomOutageHttp.IsDown(ATimeoutMs: Integer; out AOutcome: TSbomHttpOutcome; out AError: string): Boolean;
var
  mNow: UInt64;
begin
  mNow := FTicks();
  System.TMonitor.Enter(FLock);
  try
    AOutcome := FOutcome;
    AError := FReason;
    Result := (FReason <> '') and (ATimeoutMs <= FTimeoutMs) and (mNow - FSince < cRetryMs);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TSbomOutageHttp.Remember(AOutcome: TSbomHttpOutcome; ATimeoutMs: Integer; const AError: string);
var
  mNow: UInt64;
begin
  mNow := FTicks();
  System.TMonitor.Enter(FLock);
  try
    FReason := '';
    if AOutcome in [TSbomHttpOutcome.TimedOut, TSbomHttpOutcome.Unreachable] then
    begin
      FReason := AError;
      FOutcome := AOutcome;
      FSince := mNow;
      FTimeoutMs := ATimeoutMs;
      if AOutcome = TSbomHttpOutcome.Unreachable then
      begin
        FTimeoutMs := High(Integer);
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TSbomOutageHttp.Post(const AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse, AError: string): TSbomHttpOutcome;
begin
  AResponse := '';
  if IsDown(ATimeoutMs, Result, AError) then
  begin
    Exit;
  end;
  Result := FInner().Post(AUrl, ABody, ATimeoutMs, AResponse, AError);
  Remember(Result, ATimeoutMs, AError);
end;

end.
