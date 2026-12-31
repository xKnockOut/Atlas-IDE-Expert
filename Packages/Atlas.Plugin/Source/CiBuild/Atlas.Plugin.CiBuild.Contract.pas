/// <summary>Stand des Build-Servers als Daten: letzter Build, Testbericht, Fehlerart einer Abfrage und Job.</summary>
/// <remarks>
/// Stand des Build-Servers (CI, #763) als Daten, ohne VCL, Open Tools API und
/// Netz: Ergebnis und Testbericht des letzten Builds (TAtlasCiBuild), Fehlerart
/// einer Abfrage und der abgefragte Job (TAtlasCiJob, aus der .atlas #486 und
/// der Versionsverwaltung #571; nie Zugangsdaten). Liegt in Atlas.Plugin,
/// weil die Projekt-Zusammenfassung (Atlas.Plugin.Projects.Summary) den Stand
/// speichert (#1455); Abfrage, Anbieter und Transport bleiben im Modul Tracker (Atlas.IDE.Tracker.Issues.Contract.Ci).
/// </remarks>
unit Atlas.Plugin.CiBuild.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis eines Builds auf dem Server.</summary>
  TAtlasCiOutcome = (Unknown, Success, Unstable, Failure, Aborted, NotBuilt);

  /// <summary>Warum eine Abfrage nichts brachte. NoBuild: Der Job ist da, hat aber noch keinen fertigen Lauf (z. B.
  /// ein neuer Branch); RateLimited: Der Server nimmt gerade keine weiteren Anfragen an.</summary>
  TAtlasCiFetchError = (None, NotConfigured, Network, Timeout, Unauthorized, NotFound, Server, Invalid, Cancelled,
    UnknownProvider, NoCredentials, NoBuild, RateLimited);
{$SCOPEDENUMS OFF}

  /// <summary>Fehlgeschlagener Test auf dem Server.</summary>
  TAtlasCiFailure = record
    /// <summary>Voller Name wie bei DUnitX (Klasse.Methode), damit „erneut ausführen“ ihn an --run geben kann.
    /// </summary>
    Test: string;
    /// <summary>Erste Zeile der Fehlermeldung; '' ohne.</summary>
    Message: string;
  end;

  /// <summary>Letzter abgeschlossener Build mit Testbericht.</summary>
  TAtlasCiBuild = record
  public const
    /// <summary>Höchstens so viele fehlgeschlagene Tests werden gelesen und gespeichert.</summary>
    cMaxFailures = 50;
  public
    /// <summary>Build-Nummer; 0 = kein Build bekannt.</summary>
    Number: Integer;
    /// <summary>Kennung des Laufs beim Anbieter, wenn seine Seite sie statt Number braucht (#1435, GitHub Actions
    /// und GitLab CI); 0 = keine.</summary>
    RunId: Int64;
    /// <summary>Name des Workflows, zu dem der Lauf gehört, wenn der Job keinen festlegt (GitHub Actions); sonst ''.
    /// </summary>
    Workflow: string;
    Outcome: TAtlasCiOutcome;
    /// <summary>Start des Builds (UTC); 0 = unbekannt.</summary>
    StartedUtc: TDateTime;
    /// <summary>Dauer in ms; 0 = unbekannt.</summary>
    DurationMs: Int64;
    /// <summary>Der Build hat einen Testbericht (JUnit-Plugin).</summary>
    TestsKnown: Boolean;
    Passed: Integer;
    /// <summary>Alle fehlgeschlagenen Tests, auch über cMaxFailures hinaus.</summary>
    Failed: Integer;
    Skipped: Integer;
    Failures: TArray<TAtlasCiFailure>;
    /// <summary>Leerer Stand: kein Build bekannt.</summary>
    class function Empty: TAtlasCiBuild; static;
    /// <summary>"success", "unstable", "failure", "aborted", "notBuilt" bzw. "unknown".</summary>
    class function OutcomeKey(AOutcome: TAtlasCiOutcome): string; static;
    /// <summary>Umkehrung von OutcomeKey; Unknown für fremde Texte.</summary>
    class function OutcomeOf(const AKey: string): TAtlasCiOutcome; static;
    /// <summary>Kennung für Datei und Protokoll ("timeout", "unauthorized" …); '' für None.</summary>
    class function ErrorKey(AError: TAtlasCiFetchError): string; static;
    /// <summary>Fehlerart zur Kennung AKey (ohne Groß-/Kleinschreibung); None für leere, Network für fremde Texte.
    /// </summary>
    class function ErrorOf(const AKey: string): TAtlasCiFetchError; static;
  end;

  /// <summary>Was abgefragt wird; ohne Zugangsdaten.</summary>
  TAtlasCiJob = record
  public const
    /// <summary>Kennungen der CI-Anbieter (#763, #1435) wie in .atlas und in welcomePage.tests.ci.provider.</summary>
    cJenkins = 'jenkins';
    cGitHub = 'github';
    cGitLab = 'gitlab';
    cTeamCity = 'teamcity';
    /// <summary>Alle Anbieter in der Reihenfolge der Auswahl.</summary>
    cProviders: array[0..3] of string = (cJenkins, cGitHub, cGitLab, cTeamCity);
    /// <summary>Produktnamen zu cProviders, unübersetzt.</summary>
    cProviderCaptions: array[0..3] of string = ('Jenkins', 'GitHub Actions', 'GitLab CI', 'TeamCity');
  public
    /// <summary>Kennung des Anbieters, eine aus cProviders.</summary>
    Provider: string;
    /// <summary>Adresse des Servers, z. B. "https://ci.firma.de" (ohne /job/…).</summary>
    Url: string;
    /// <summary>Job; Ordner mit „/“ getrennt, z. B. "team/kasse".</summary>
    Job: string;
    /// <summary>Multibranch-Job: abgefragt wird der Job des Branches.</summary>
    Multibranch: Boolean;
    /// <summary>Aktueller Branch des Projekts (#571); nur bei Multibranch Teil der Adresse.</summary>
    Branch: string;
    /// <summary>Job AJob des Anbieters AProvider unter AUrl, bereinigt (ohne „/“ am Rand); AMultibranch mit Branch
    /// ABranch.</summary>
    class function Create(const AProvider, AUrl, AJob: string; AMultibranch: Boolean;
      const ABranch: string): TAtlasCiJob; static;
    /// <summary>cProviders als Liste (Auswahl in den Einstellungen).</summary>
    class function Providers: TArray<string>; static;
    /// <summary>cProviderCaptions als Liste.</summary>
    class function ProviderCaptions: TArray<string>; static;
    /// <summary>Steht das Repository fest, sind Adresse und Job bei diesem Anbieter bekannt (GitHub, GitLab)?
    /// </summary>
    class function KnowsRepository(const AProvider: string): Boolean; static;
    /// <summary>Server, Job und (bei Multibranch) Branch bekannt.</summary>
    function Configured: Boolean;
    /// <summary>Branch, der zur Abfrage gehört: bei Multibranch Branch, sonst ''.</summary>
    function JobBranch: string;
    /// <summary>Kennung für Vergleich und Merker (klein, ohne „/“ am Ende).</summary>
    function Key: string;
    /// <summary>Schema, Rechner und Port in Kleinbuchstaben, z. B. "https://ci.firma.de:8443"; '' bei
    /// ungültiger Adresse.</summary>
    function Server: string;
    /// <summary>Name des Eintrags im Anmeldespeicher von Windows: "Atlas:ci:" + Server.</summary>
    function CredentialTarget: string;
    /// <summary>Server mit https://.</summary>
    function Secure: Boolean;
  end;

implementation

uses
  System.StrUtils;

const
  cOutcomeKeys: array[TAtlasCiOutcome] of string = ('unknown', 'success', 'unstable', 'failure', 'aborted',
    'notBuilt');
  cErrorKeys: array[TAtlasCiFetchError] of string = ('', 'notConfigured', 'network', 'timeout', 'unauthorized',
    'notFound', 'server', 'invalid', 'cancelled', 'unknownProvider', 'noCredentials', 'noBuild', 'rateLimited');

{ TAtlasCiBuild }

class function TAtlasCiBuild.Empty: TAtlasCiBuild;
begin
  Result := Default(TAtlasCiBuild);
  Result.Failures := nil;
end;

class function TAtlasCiBuild.OutcomeKey(AOutcome: TAtlasCiOutcome): string;
begin
  Result := cOutcomeKeys[AOutcome];
end;

class function TAtlasCiBuild.OutcomeOf(const AKey: string): TAtlasCiOutcome;
var
  mOutcome: TAtlasCiOutcome;
begin
  for mOutcome := Low(TAtlasCiOutcome) to High(TAtlasCiOutcome) do
  begin
    if SameText(cOutcomeKeys[mOutcome], AKey) then
    begin
      Exit(mOutcome);
    end;
  end;
  Result := TAtlasCiOutcome.Unknown;
end;

class function TAtlasCiBuild.ErrorKey(AError: TAtlasCiFetchError): string;
begin
  Result := cErrorKeys[AError];
end;

class function TAtlasCiBuild.ErrorOf(const AKey: string): TAtlasCiFetchError;
var
  mError: TAtlasCiFetchError;
begin
  if AKey = '' then
  begin
    Exit(TAtlasCiFetchError.None);
  end;
  for mError := Succ(Low(TAtlasCiFetchError)) to High(TAtlasCiFetchError) do
  begin
    if SameText(cErrorKeys[mError], AKey) then
    begin
      Exit(mError);
    end;
  end;
  // Unbekannte Kennung aus einer neueren Fassung: als Netzfehler zeigen.
  Result := TAtlasCiFetchError.Network;
end;

{ TAtlasCiJob }

class function TAtlasCiJob.Create(const AProvider, AUrl, AJob: string; AMultibranch: Boolean;
  const ABranch: string): TAtlasCiJob;
begin
  Result.Provider := LowerCase(Trim(AProvider));
  Result.Url := Trim(AUrl);
  while (Result.Url <> '') and (Result.Url[Length(Result.Url)] = '/') do
  begin
    Delete(Result.Url, Length(Result.Url), 1);
  end;
  Result.Job := Trim(AJob);
  while (Result.Job <> '') and (Result.Job[1] = '/') do
  begin
    Delete(Result.Job, 1, 1);
  end;
  while (Result.Job <> '') and (Result.Job[Length(Result.Job)] = '/') do
  begin
    Delete(Result.Job, Length(Result.Job), 1);
  end;
  Result.Multibranch := AMultibranch;
  Result.Branch := Trim(ABranch);
end;

/// <summary>ATexts als dynamische Liste.</summary>
function ListOf(const ATexts: array of string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATexts));
  for mIndex := 0 to High(ATexts) do
  begin
    Result[mIndex] := ATexts[mIndex];
  end;
end;

class function TAtlasCiJob.Providers: TArray<string>;
begin
  Result := ListOf(cProviders);
end;

class function TAtlasCiJob.ProviderCaptions: TArray<string>;
begin
  Result := ListOf(cProviderCaptions);
end;

class function TAtlasCiJob.KnowsRepository(const AProvider: string): Boolean;
begin
  Result := MatchText(AProvider, [cGitHub, cGitLab]);
end;

function TAtlasCiJob.Configured: Boolean;
begin
  Result := (Provider <> '') and (Server <> '') and (Job <> '') and (not Multibranch or (Branch <> ''));
end;

function TAtlasCiJob.JobBranch: string;
begin
  Result := '';
  if Multibranch then
  begin
    Result := Branch;
  end;
end;

function TAtlasCiJob.Key: string;
begin
  Result := LowerCase(Provider + '|' + Url + '|' + Job + '|' + JobBranch);
end;

function TAtlasCiJob.Server: string;
var
  mRest: string;
  mScheme: string;
  mIndex: Integer;
begin
  Result := '';
  if StartsText('https://', Url) then
  begin
    mScheme := 'https://';
  end
  else if StartsText('http://', Url) then
  begin
    mScheme := 'http://';
  end
  else
  begin
    Exit;
  end;
  mRest := Copy(Url, Length(mScheme) + 1, MaxInt);
  mIndex := Pos('/', mRest);
  if mIndex > 0 then
  begin
    mRest := Copy(mRest, 1, mIndex - 1);
  end;
  // Benutzer in der Adresse („user@host“) lässt .atlas nicht zu; hier trotzdem nie übernehmen.
  if (mRest = '') or (Pos('@', mRest) > 0) or (Pos(' ', mRest) > 0) then
  begin
    Exit;
  end;
  Result := LowerCase(mScheme + mRest);
end;

function TAtlasCiJob.CredentialTarget: string;
begin
  Result := '';
  if Server <> '' then
  begin
    Result := 'Atlas:ci:' + Server;
  end;
end;

function TAtlasCiJob.Secure: Boolean;
begin
  Result := StartsText('https://', Server);
end;

end.
