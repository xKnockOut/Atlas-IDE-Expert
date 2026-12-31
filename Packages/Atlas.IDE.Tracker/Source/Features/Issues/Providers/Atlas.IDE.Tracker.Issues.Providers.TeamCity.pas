/// <summary>CI-Anbieter TeamCity ohne VCL: Adressen der REST-API, Lesen der Antworten und Ablauf einer
/// Abfrage.</summary>
/// <remarks>
/// CI-Anbieter TeamCity (#1435), ohne VCL und Open Tools API: Adressen der
/// REST-API, Lesen der Antworten und Ablauf einer Abfrage. Das Netz kommt über
/// IAtlasCiTransport von außen, damit alles hier ohne Server testbar ist.
/// - Job: Kennung der Build-Konfiguration ("Atlas_Tests").
/// - Build: &lt;url&gt;/app/rest/builds?locator=buildType:(id:&lt;Job&gt;),state:finished,
///   canceled:any,failedToStart:any,count:1, bei Multibranch dazu
///   branch:(name:&lt;Branch&gt;) (sonst der Standard-Branch), mit fields nur für Kennung, Status, Zeiten, Abbruch und
///   die Zähler aus testOccurrences. Nummer = Kennung des Builds (die
///   Build-Nummer von TeamCity ist Text, z. B. "2.6.0.482"). SUCCESS = Erfolg,
///   FAILURE und ERROR = Fehlschlag, abgebrochen = Aborted. Kein Build =
///   NoBuild.
/// - Fehlschläge: nur wenn der Build welche zählt, über
///   /app/rest/testOccurrences?locator=build:(id:&lt;n&gt;),status:FAILURE; der Name
///   ohne die Suite davor ("Suite: Klasse.Methode"). Fehlt die Antwort, bleiben
///   die Zähler.
/// - Zeiten von TeamCity: ISO 8601 in der Grundform, "20261215T101500+0100"
///   (auch mit Z), gelesen von TTextTimestamp (Atlas.Text.Timestamps).
/// - Browser: viewLog.html?buildId=&lt;n&gt; aus der eingetragenen Adresse.
/// Die Zeitgrenze gilt für die ganze Abfrage (beide Aufrufe zusammen).</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.TeamCity;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract;

type
  TAtlasTeamCityProvider = class(TInterfacedObject, IAtlasCiProvider)
  public const
    cProviderName = TAtlasCiJob.cTeamCity;
  public
    /// <summary>Adresse des letzten abgeschlossenen Builds; '' ohne Server oder Konfiguration.</summary>
    class function BuildsApiUrl(const AJob: TAtlasCiJob): string; static;
    /// <summary>Adresse der fehlgeschlagenen Tests des Builds ANumber; '' ohne Server, Konfiguration oder Build.
    /// </summary>
    class function FailuresApiUrl(const AJob: TAtlasCiJob; ANumber: Integer): string; static;
    /// <summary>Zeitpunkt von TeamCity ("yyyymmddThhnnss" mit "+hhmm", "-hhmm" oder "Z") in UTC; 0 bei
    /// ungültigem Text.</summary>
    class function ParseTime(const AText: string): TDateTime; static;
    /// <summary>Antwort von /app/rest/builds lesen. False mit NoBuild ohne Build, mit Invalid bei ungültiger
    /// Antwort.</summary>
    class function ParseBuilds(const AJson: string; out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError):
      Boolean; static;
    /// <summary>Antwort von /app/rest/testOccurrences in ABuild.Failures eintragen; False bei ungültigem JSON.
    /// </summary>
    class function ParseFailures(const AJson: string; var ABuild: TAtlasCiBuild): Boolean; static;
    { IAtlasCiProvider }
    /// <inheritdoc/>
    function Name: string;
    /// <inheritdoc/>
    function Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function BuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild): string;
    /// <inheritdoc/>
    function Login(const AJob: TAtlasCiJob): TAtlasCiLogin;
  end;

implementation

uses
  System.Diagnostics,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Timestamps,
  Atlas.IDE.Tracker.Issues.Internals.CiReports;

const
  cBuildFields = 'build(id,status,state,startDate,finishDate,canceledInfo,' +
    'testOccurrences(count,passed,failed,ignored))';
  cFailureFields = 'testOccurrence(name,details)';
  // Zwischen Suite und Test: "Suite: Klasse.Methode".
  cSuiteSeparator = ': ';

/// <summary>Anfang der REST-API; '' ohne Server oder Konfiguration.</summary>
function RestUrl(const AJob: TAtlasCiJob): string;
begin
  Result := '';
  if (AJob.Server <> '') and (AJob.Job <> '') then
  begin
    Result := AJob.Url + '/app/rest/';
  end;
end;

{ TAtlasTeamCityProvider }

class function TAtlasTeamCityProvider.BuildsApiUrl(const AJob: TAtlasCiJob): string;
begin
  Result := RestUrl(AJob);
  if Result = '' then
  begin
    Exit;
  end;
  // Ohne Angabe lässt TeamCity abgebrochene und nicht gestartete Builds weg; dann bliebe ein älterer Stand stehen.
  Result := Result + 'builds?locator=buildType:(id:' + TAtlasCiReports.Encode(AJob.Job) +
    '),state:finished,canceled:any,failedToStart:any,count:1';
  if AJob.JobBranch <> '' then
  begin
    Result := Result + ',branch:(name:' + TAtlasCiReports.Encode(AJob.JobBranch) + ')';
  end;
  Result := Result + '&fields=' + cBuildFields;
end;

class function TAtlasTeamCityProvider.FailuresApiUrl(const AJob: TAtlasCiJob; ANumber: Integer): string;
begin
  Result := RestUrl(AJob);
  if (Result = '') or (ANumber <= 0) then
  begin
    Exit('');
  end;
  Result := Result + 'testOccurrences?locator=build:(id:' + IntToStr(ANumber) + '),status:FAILURE,count:' +
    IntToStr(TAtlasCiBuild.cMaxFailures) + '&fields=' + cFailureFields;
end;

class function TAtlasTeamCityProvider.ParseTime(const AText: string): TDateTime;
begin
  // ISO 8601 in der Grundform; TTextTimestamp liest jeden Zeitstempel (Kopien-Sperre).
  if not TTextTimestamp.TryParseIsoBasic(AText, Result) then
  begin
    Result := 0;
  end;
end;

/// <summary>Ergebnis aus Status und Zustand; abgebrochene Builds tragen canceledInfo.</summary>
function OutcomeOfBuild(ABuild: TJSONObject): TAtlasCiOutcome;
var
  mStatus: string;
begin
  Result := TAtlasCiOutcome.Unknown;
  if not SameText(TJsonRead.Text(ABuild, 'state'), 'finished') then
  begin
    Exit;
  end;
  mStatus := TJsonRead.Text(ABuild, 'status');
  if TJsonRead.Obj(ABuild, 'canceledInfo') <> nil then
  begin
    Result := TAtlasCiOutcome.Aborted;
  end
  else if SameText(mStatus, 'SUCCESS') then
  begin
    Result := TAtlasCiOutcome.Success;
  end
  else if SameText(mStatus, 'FAILURE') or SameText(mStatus, 'ERROR') then
  begin
    Result := TAtlasCiOutcome.Failure;
  end;
end;

/// <summary>Zähler aus testOccurrences; ohne sie bleiben die Tests unbekannt.</summary>
procedure ReadCounts(ABuildObject: TJSONObject; var ABuild: TAtlasCiBuild);
var
  mTests: TJSONObject;
begin
  mTests := TJsonRead.Obj(ABuildObject, 'testOccurrences');
  if mTests = nil then
  begin
    Exit;
  end;
  ABuild.TestsKnown := True;
  ABuild.Passed := TJsonRead.Int(mTests, 'passed');
  ABuild.Failed := TJsonRead.Int(mTests, 'failed');
  ABuild.Skipped := TJsonRead.Int(mTests, 'ignored');
end;

/// <summary>Felder des Builds ABuildObject in ABuild; False ohne Kennung.</summary>
function ReadBuild(ABuildObject: TJSONObject; out ABuild: TAtlasCiBuild): Boolean;
var
  mId: Int64;
begin
  ABuild := TAtlasCiBuild.Empty;
  Result := TJsonRead.TryInt64(ABuildObject, 'id', mId) and (mId > 0) and (mId <= MaxInt);
  if not Result then
  begin
    Exit;
  end;
  ABuild.Number := Integer(mId);
  ABuild.Outcome := OutcomeOfBuild(ABuildObject);
  ABuild.StartedUtc := TAtlasTeamCityProvider.ParseTime(TJsonRead.Text(ABuildObject, 'startDate'));
  ABuild.DurationMs := TAtlasCiReports.DurationMs(ABuild.StartedUtc,
    TAtlasTeamCityProvider.ParseTime(TJsonRead.Text(ABuildObject, 'finishDate')));
  ReadCounts(ABuildObject, ABuild);
end;

class function TAtlasTeamCityProvider.ParseBuilds(const AJson: string; out ABuild: TAtlasCiBuild;
  out AError: TAtlasCiFetchError): Boolean;
var
  mRoot, mBuild: TJSONObject;
begin
  ABuild := TAtlasCiBuild.Empty;
  Result := False;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    if mRoot = nil then
    begin
      AError := TAtlasCiFetchError.Invalid;
    end
    else if TJsonRead.Items(mRoot, 'build') = nil then
    begin
      // Ohne Build lässt TeamCity die Liste ganz weg.
      AError := TAtlasCiFetchError.NoBuild;
    end
    else
    begin
      Result := TAtlasCiReports.FirstItem(TJsonRead.Items(mRoot, 'build'), mBuild, AError) and
        ReadBuild(mBuild, ABuild);
    end;
  finally
    mRoot.Free;
  end;
  if not Result and (AError = TAtlasCiFetchError.None) then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

class function TAtlasTeamCityProvider.ParseFailures(const AJson: string; var ABuild: TAtlasCiBuild): Boolean;
var
  mRoot, mItem: TJSONObject;
  mName: string;
  mSuiteEnd: Integer;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := mRoot <> nil;
    if not Result then
    begin
      Exit;
    end;
    for mItem in TJsonRead.Objects(mRoot, 'testOccurrence') do
    begin
      mName := TJsonRead.Text(mItem, 'name');
      // "Suite: Klasse.Methode" → "Klasse.Methode", damit „erneut ausführen“ den Namen nutzen kann.
      mSuiteEnd := Pos(cSuiteSeparator, mName);
      if mSuiteEnd > 0 then
      begin
        mName := Copy(mName, mSuiteEnd + Length(cSuiteSeparator), MaxInt);
      end;
      TAtlasCiReports.AddFailure(ABuild, mName, TJsonRead.Text(mItem, 'details'));
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasTeamCityProvider.Name: string;
begin
  Result := cProviderName;
end;

function TAtlasTeamCityProvider.Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mText: string;
begin
  mWatch := TStopwatch.StartNew;
  Result := TAtlasCiReports.CanFetch(AJob, ATransport, ABuild, AError) and
    TAtlasCiReports.GetJson(ATransport, BuildsApiUrl(AJob), ATimeoutMs, mText, AError) and
    ParseBuilds(mText, ABuild, AError);
  // Namen der Fehlschläge in der restlichen Zeit; ohne Antwort bleiben die Zähler.
  if Result and ABuild.TestsKnown and (ABuild.Failed > 0) and
    TAtlasCiReports.GetInRest(ATransport, FailuresApiUrl(AJob, ABuild.Number), ATimeoutMs, mWatch, mText) then
  begin
    ParseFailures(mText, ABuild);
  end;
end;

function TAtlasTeamCityProvider.BuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild): string;
begin
  Result := '';
  if (ABuild.Number > 0) and (RestUrl(AJob) <> '') then
  begin
    Result := AJob.Url + '/viewLog.html?buildId=' + IntToStr(ABuild.Number) + '&buildTypeId=' +
      TAtlasCiReports.Encode(AJob.Job);
  end;
end;

function TAtlasTeamCityProvider.Login(const AJob: TAtlasCiJob): TAtlasCiLogin;
begin
  Result := TAtlasCiLogin.Create(TAtlasCiLoginKind.TokenOrUser, AJob.Server);
end;

end.
