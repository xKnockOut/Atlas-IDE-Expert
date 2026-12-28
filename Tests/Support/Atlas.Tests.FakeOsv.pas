/// <summary>OSV.dev für die Tests des Abgleichs (#3616).</summary>
unit Atlas.Tests.FakeOsv;

// OSV.dev für die Tests des Abgleichs (#3616): gespielter Netzzugriff, der sich merkt, was hinausgeht, Zwischenspeicher im
// Speicher und ein Projekt auf der Platte, dessen Bibliothek Spring eine Paketkennung hat.

interface

uses
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.SbomDiskProject,
  Core.Sbom;

type
  /// <summary>Gespielter Netzzugriff: Antwort nach einem Stück des Rumpfs (Tag, page_token; die zuletzt gesagte
  /// passende gilt), merkt sich Adressen und Rümpfe.</summary>
  TRecordingHttp = class(TInterfacedObject, ISbomHttp)
  public
    Answers: TList<TPair<string, string>>;
    Urls: TList<string>;
    Bodies: TList<string>;
    /// <summary>Zeitlimit jeder Anfrage in Millisekunden.</summary>
    Timeouts: TList<Integer>;
    /// <summary>Grund, mit dem jeder Aufruf scheitert; '' = antworten.</summary>
    Failure: string;
    /// <summary>Ausgang der scheiternden Aufrufe; ohne Angabe ist OSV.dev nicht erreichbar.</summary>
    FailureOutcome: TSbomHttpOutcome;
    /// <summary>So lange dauert jede Antwort (Zeitlimit).</summary>
    DelayMs: Integer;
    /// <summary>Ohne Antworten: Jede Anfrage bekommt ein leeres Objekt.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Antwortet mit AAnswer, wenn der Rumpf APart enthält.</summary>
    procedure Say(const APart, AAnswer: string);
    /// <summary>Wie Say mit der abgelegten echten Antwort AFixture (Tests/Data/Osv).</summary>
    procedure SayReal(const APart, AFixture: string);
    /// <inheritdoc/>
    function Post(const AUrl, ABody: string; ATimeoutMs: Integer; out AResponse, AError: string): TSbomHttpOutcome;
  end;

  /// <summary>Zwischenspeicher im Speicher.</summary>
  TMemoryVulnerabilityCache = class(TInterfacedObject, ISbomVulnerabilityCache)
  private
    FEntries: TArray<TSbomCachedVulnerabilities>;
  public
    /// <inheritdoc/>
    function TryGet(const APackage: string; out AEntry: TSbomCachedVulnerabilities): Boolean;
    /// <inheritdoc/>
    procedure Put(const AEntry: TSbomCachedVulnerabilities);
  end;

  /// <summary>Antworten, Host und Einstellungen für die Tests.</summary>
  TFakeOsv = class
  public
    const
      /// <summary>Antwort mit einem Treffer (hoch) für OpenSSL 1.0.2u.</summary>
      cOpenSslHit = '{"vulns":[{"id":"CVE-2016-7052","summary":"NULL pointer dereference in CRL handling",' +
        '"severity":[{"type":"CVSS_V3","score":"CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H"}],' +
        '"affected":[{"versions":["OpenSSL_1_0_2u"]}]}]}';
      /// <summary>Kennung der Bibliothek Spring in SpringSettings.</summary>
      cSpringPurl = 'pkg:npm/spring@1.2.3';
      /// <summary>Antwort mit einem Treffer (kritisch) für cSpringPurl.</summary>
      cSpringHit = '{"vulns":[{"id":"GHSA-spring","summary":"Remote code execution",' +
        '"database_specific":{"severity":"CRITICAL"}}]}';
  public
    /// <summary>Host der Stückliste mit den Dateien der Platte, dem Netzzugriff AHttp und dem Zwischenspeicher ACache
    /// (nil = ohne).</summary>
    class function Host(const AHttp: ISbomHttp; const ACache: ISbomVulnerabilityCache = nil): TCoreSbomHost; static;
    /// <summary>Einstellungen zu AProject: Abgleich mit OSV.dev an, Bibliothek Spring mit cSpringPurl.</summary>
    class function SpringSettings(AProject: TSbomDiskProject): TServerSettings; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.Files,
  Atlas.Common.Sbom.Settings;

{ TRecordingHttp }

constructor TRecordingHttp.Create;
begin
  inherited Create;
  Answers := TList<TPair<string, string>>.Create;
  Urls := TList<string>.Create;
  Bodies := TList<string>.Create;
  Timeouts := TList<Integer>.Create;
  FailureOutcome := TSbomHttpOutcome.Unreachable;
end;

destructor TRecordingHttp.Destroy;
begin
  Timeouts.Free;
  Bodies.Free;
  Urls.Free;
  Answers.Free;
  inherited;
end;

procedure TRecordingHttp.Say(const APart, AAnswer: string);
begin
  Answers.Add(TPair<string, string>.Create(APart, AAnswer));
end;

procedure TRecordingHttp.SayReal(const APart, AFixture: string);
begin
  Say(APart, TTestData.Fixture('Osv', AFixture));
end;

function TRecordingHttp.Post(const AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse, AError: string): TSbomHttpOutcome;
var
  mPair: TPair<string, string>;
begin
  Urls.Add(AUrl);
  Bodies.Add(ABody);
  Timeouts.Add(ATimeoutMs);
  AResponse := '';
  AError := Failure;
  if Failure <> '' then
  begin
    Exit(FailureOutcome);
  end;
  Sleep(DelayMs);
  AResponse := '{}';
  for mPair in Answers do
  begin
    if ABody.Contains(mPair.Key) then
    begin
      AResponse := mPair.Value;
    end;
  end;
  Result := TSbomHttpOutcome.Answered;
end;

{ TMemoryVulnerabilityCache }

function TMemoryVulnerabilityCache.TryGet(const APackage: string; out AEntry: TSbomCachedVulnerabilities): Boolean;
var
  mEntry: TSbomCachedVulnerabilities;
begin
  AEntry := Default(TSbomCachedVulnerabilities);
  Result := False;
  for mEntry in FEntries do
  begin
    if mEntry.Package = APackage then
    begin
      AEntry := mEntry;
      Result := True;
    end;
  end;
end;

procedure TMemoryVulnerabilityCache.Put(const AEntry: TSbomCachedVulnerabilities);
begin
  // Der jüngste Eintrag zum selben Paket gilt (TryGet nimmt den letzten).
  FEntries := FEntries + [AEntry];
end;

{ TFakeOsv }

/// <summary>ACache als Funktion, wie TCoreSbomHost sie verlangt.</summary>
function CacheFunc(const ACache: ISbomVulnerabilityCache): TFunc<ISbomVulnerabilityCache>;
begin
  Result :=
    function: ISbomVulnerabilityCache
    begin
      Result := ACache;
    end;
end;

class function TFakeOsv.Host(const AHttp: ISbomHttp; const ACache: ISbomVulnerabilityCache): TCoreSbomHost;
begin
  Result := TSbomDiskProject.DiskHost;
  Result.Http := AHttp;
  if ACache <> nil then
  begin
    Result.Cache := CacheFunc(ACache);
  end;
end;

class function TFakeOsv.SpringSettings(AProject: TSbomDiskProject): TServerSettings;
var
  mSbom: TSbomSettings;
begin
  Result := AProject.SpringSettings('1.2.3', 'Apache-2.0');
  mSbom := TSbomSettings.From(Result);
  mSbom.Components[0].Purl := cSpringPurl;
  mSbom.Vulnerabilities := TSbomVulnerabilitySource.Osv;
  mSbom.StoreIn(Result);
end;

end.
