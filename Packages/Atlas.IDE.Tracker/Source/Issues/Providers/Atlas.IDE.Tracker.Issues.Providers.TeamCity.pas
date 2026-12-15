unit Atlas.IDE.Tracker.Issues.Providers.TeamCity;

// CI-Anbieter TeamCity (#1435), ohne VCL und Open Tools API: Adressen der
// REST-API, Lesen der Antworten und Ablauf einer Abfrage. Das Netz kommt über
// IAtlasCiTransport von außen, damit alles hier ohne Server testbar ist.
// - Job: Kennung der Build-Konfiguration ("Atlas_Tests").
// - Build: <url>/app/rest/builds?locator=buildType:(id:<Job>),state:finished,
//   count:1, bei Multibranch dazu branch:(name:<Branch>) (sonst der
//   Standard-Branch), mit fields nur für Kennung, Status, Zeiten, Abbruch und
//   die Zähler aus testOccurrences. Nummer = Kennung des Builds (die
//   Build-Nummer von TeamCity ist Text, z. B. "2.6.0.482"). SUCCESS = Erfolg,
//   FAILURE und ERROR = Fehlschlag, abgebrochen = Aborted. Kein Build =
//   NotFound.
// - Fehlschläge: nur wenn der Build welche zählt, über
//   /app/rest/testOccurrences?locator=build:(id:<n>),status:FAILURE; der Name
//   ohne die Suite davor ("Suite: Klasse.Methode"). Fehlt die Antwort, bleiben
//   die Zähler.
// - Zeiten von TeamCity: "20261215T101500+0100" (auch mit Z).
// - Browser: viewLog.html?buildId=<n> aus der eingetragenen Adresse.
// Die Zeitgrenze gilt für die ganze Abfrage (beide Aufrufe zusammen).

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract;

type
  TAtlasTeamCityProvider = class(TInterfacedObject, IAtlasCiProvider)
  public const
    cProviderName = 'teamcity';
  public
    /// <summary>Adresse des letzten abgeschlossenen Builds; '' ohne Server oder Konfiguration.</summary>
    class function BuildsApiUrl(const AJob: TAtlasCiJob): string; static;
    /// <summary>Adresse der fehlgeschlagenen Tests des Builds ANumber; '' ohne Server, Konfiguration oder Build.
    /// </summary>
    class function FailuresApiUrl(const AJob: TAtlasCiJob; ANumber: Integer): string; static;
    /// <summary>Zeitpunkt von TeamCity ("yyyymmddThhnnss" mit "+hhmm", "-hhmm" oder "Z") in UTC; 0 bei
    /// ungültigem Text.</summary>
    class function ParseTime(const AText: string): TDateTime; static;
    /// <summary>Antwort von /app/rest/builds lesen. False mit NotFound ohne Build, mit Invalid bei ungültiger
    /// Antwort.</summary>
    class function ParseBuilds(const AJson: string; out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError):
      Boolean; static;
    /// <summary>Antwort von /app/rest/testOccurrences in ABuild.Failures eintragen; False bei ungültigem JSON.
    /// </summary>
    class function ParseFailures(const AJson: string; var ABuild: TAtlasCiBuild): Boolean; static;
    { IAtlasCiProvider }
    function Name: string;
    function Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
    function BuildPage(const AJob: TAtlasCiJob; ANumber: Integer): string;
  end;

implementation

uses
  System.DateUtils,
  System.Diagnostics,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.CiReports;

const
  cBuildFields = 'build(id,status,state,startDate,finishDate,canceledInfo,' +
    'testOccurrences(count,passed,failed,ignored))';
  cFailureFields = 'testOccurrence(name,details)';
  cDateLength = 15;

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
  Result := Result + 'builds?locator=buildType:(id:' + TAtlasCiReports.Encode(AJob.Job) + '),state:finished,count:1';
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

/// <summary>Versatz "+hhmm"/"-hhmm" bzw. "Z" in Minuten; False bei anderem Text.</summary>
function TryOffsetMinutes(const AText: string; out AMinutes: Integer): Boolean;
var
  mHours, mMinutes: Integer;
begin
  AMinutes := 0;
  if AText = 'Z' then
  begin
    Exit(True);
  end;
  Result := (Length(AText) = 5) and CharInSet(AText[1], ['+', '-']) and
    TryStrToInt(Copy(AText, 2, 2), mHours) and TryStrToInt(Copy(AText, 4, 2), mMinutes);
  if Result then
  begin
    AMinutes := mHours * 60 + mMinutes;
    if AText[1] = '-' then
    begin
      AMinutes := -AMinutes;
    end;
  end;
end;

class function TAtlasTeamCityProvider.ParseTime(const AText: string): TDateTime;
const
  // Jahr, Monat, Tag, Stunde, Minute, Sekunde in "yyyymmddThhnnss".
  cStarts: array[0..5] of Integer = (1, 5, 7, 10, 12, 14);
  cLengths: array[0..5] of Integer = (4, 2, 2, 2, 2, 2);
var
  mParts: array[0..5] of Integer;
  mIndex, mOffset: Integer;
begin
  Result := 0;
  if (Length(AText) <= cDateLength) or (AText[9] <> 'T') or
    not TryOffsetMinutes(Copy(AText, cDateLength + 1, MaxInt), mOffset) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mParts) do
  begin
    if not TryStrToInt(Copy(AText, cStarts[mIndex], cLengths[mIndex]), mParts[mIndex]) then
    begin
      Exit;
    end;
  end;
  if TryEncodeDateTime(mParts[0], mParts[1], mParts[2], mParts[3], mParts[4], mParts[5], 0, Result) then
  begin
    Result := IncMinute(Result, -mOffset);
  end
  else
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
      AError := TAtlasCiFetchError.NotFound;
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
      mSuiteEnd := Pos(': ', mName);
      if mSuiteEnd > 0 then
      begin
        mName := Copy(mName, mSuiteEnd + 2, MaxInt);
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

function TAtlasTeamCityProvider.BuildPage(const AJob: TAtlasCiJob; ANumber: Integer): string;
begin
  Result := '';
  if (ANumber > 0) and (RestUrl(AJob) <> '') then
  begin
    Result := AJob.Url + '/viewLog.html?buildId=' + IntToStr(ANumber) + '&buildTypeId=' +
      TAtlasCiReports.Encode(AJob.Job);
  end;
end;

end.
