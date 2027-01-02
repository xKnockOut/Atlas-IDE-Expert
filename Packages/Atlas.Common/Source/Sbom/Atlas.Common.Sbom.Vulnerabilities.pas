/// <summary>Gleicht die Komponenten einer Stückliste mit OSV.dev ab (#3616) und schreibt den Bericht für die
/// Kommandozeile.</summary>
/// <remarks>
/// Abgleich der Komponenten einer Stückliste mit OSV.dev (#3616, opt-in über --vulnerabilities osv) und Bericht für
/// die Kommandozeile:
///
///   libeay32.dll 1.0.2.21 (OpenSSL 1.0.2u)
///     CVE-2023-0286  hoch  X.400 address type confusion
///     OpenSSL 1.0.2 seit 2020-01-01 ohne öffentliche Updates
///     OSV.dev gibt zu OpenSSL 1.0.2u keine verlässliche Auskunft: Schwachstellen können fehlen, gemeldete behoben sein
///   sqlite3.dll 3.55.1.0 (SQLite 3.55.1): keine Treffer bei OSV.dev zu version-3.55.1, Bitnami sqlite 3.55.1 (kein
///     Beleg für Sicherheit)
///   Geprüft: 2 von 9 Komponenten (7 ohne Paketkennung)
///
/// Abgefragt werden nur Komponenten mit Paketkennung (Atlas.Common.Sbom.Internals.KnownLibraries); hinaus gehen nur Paketkennung
/// und Version. Eine Komponente kann mehrere Abfragen haben (Repository und Bitnami): Ihre Treffer gelten zusammen,
/// dieselbe Schwachstelle zählt einmal. Geprüft ist sie erst, wenn jede Abfrage eine Antwort hat; fehlt eine, stehen
/// die Treffer der übrigen trotzdem im Bericht, mit dem Hinweis, dass der Abgleich unvollständig ist. Gemerkt wird je
/// Abfrage: Der nächste Lauf fragt nur, was noch fehlt. Netzzugriff (ISbomHttp) und Zwischenspeicher
/// (ISbomVulnerabilityCache) kommen vom Host. Eine gemerkte Antwort erspart die Anfrage, solange sie jung genug ist;
/// kommt keine neue, gilt die alte mit dem Hinweis auf ihr Alter. Ohne Netz bleibt es bei einer Anfrage: Die übrigen
/// Komponenten tragen denselben Grund, das Lebensende bekannter Fassungen steht trotzdem im Bericht. Lehnt OSV.dev nur
/// eine Anfrage ab, betrifft das nur ihre Komponente. Alle Anfragen eines Laufs teilen sich TSbomCheckOptions.LimitMs.
/// „Keine Treffer“ heißt nicht „sicher“: OSV.dev führt
/// nicht zu jedem Tag alle Schwachstellen, die es kennt. Der Text sagt das und nennt Tag bzw. Package-URL, nach denen
/// gefragt wurde, und die Zahl der Treffer, die diese Fassung nicht aufführen. Package-URLs, die OSV.dev nicht
/// beantworten kann (Atlas.Common.Sbom.Internals.PackageUrl), gehen nicht hinaus und gelten als nicht geprüft.</remarks>
unit Atlas.Common.Sbom.Vulnerabilities;

interface

uses
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.JsonWriter;

type
  TSbomVulnerabilities = class
  public
    /// <summary>Gleicht die Komponenten von ADocument mit AOptions ab. Wirft nicht: Fehlschläge stehen je
    /// Komponente im Ergebnis.</summary>
    class function Check(const ADocument: TSbomDocument; const AOptions: TSbomCheckOptions):
      TSbomVulnerabilityReport; static;
    /// <summary>Die Einträge von AReport, zu denen es etwas zu melden gibt. Dateien desselben Pakets an derselben
    /// Stelle (libeay32.dll und ssleay32.dll) stehen einmal darin, mit beiden Namen.</summary>
    class function Findings(const AReport: TSbomVulnerabilityReport): TArray<TSbomComponentCheck>; static;
    /// <summary>Komponente mit Version und Paket: "libeay32.dll 1.0.2.21 (OpenSSL 1.0.2u)" bzw. mit der Package-URL
    /// in Klammern.</summary>
    class function LabelOf(const ACheck: TSbomComponentCheck): string; static;
    /// <summary>Meldung zu ACheck, für die Regel component-known-vulnerability und den Release-Wächter: Komponente
    /// mit Version, Zahl der Schwachstellen mit höchstem Schweregrad und den ersten Kennungen, Lebensende, ladende Unit
    /// und Alter der Antwort.</summary>
    class function FindingText(const ACheck: TSbomComponentCheck): string; static;
    /// <summary>Bericht für den Menschen, ohne Zeilenende am Schluss.</summary>
    class function Text(const AReport: TSbomVulnerabilityReport): string; static;
    /// <summary>Schreibt AReport als Objekt "vulnerabilities" in AWriter: checked (mit Antwort), unanswered,
    /// unsupported (kann OSV.dev nicht beantworten), components und je Komponente mit Paketkennung ein Eintrag in
    /// items.</summary>
    class procedure Write(AWriter: TSbomJsonWriter; const AReport: TSbomVulnerabilityReport); static;
    /// <summary>Warum AReport nicht auf dem heutigen Stand ist: der Grund der ersten Komponente ohne Antwort, sonst Tag
    /// und Grund der ersten, für die nur eine alte gilt; '' = alle haben eine neue.</summary>
    class function MissingText(const AReport: TSbomVulnerabilityReport): string; static;
    /// <summary>Schreibt AVulns als Liste AName (id, aliases, severity, summary) in AWriter.</summary>
    class procedure WriteList(AWriter: TSbomJsonWriter; const AName: string;
      const AVulns: TArray<TSbomVulnerability>); static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Diagnostics,
  System.Math,
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.Internals.KnownLibraries,
  Atlas.Common.Sbom.Internals.Osv,
  Atlas.Common.Sbom.Internals.PackageUrl;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte des Abgleichs und des Berichts in beiden Sprachen (#1458).</summary>
  TVulnerabilityText = (Unreachable, Rejected, NoNetwork, Unreadable, TooManyPages, TimeLimit, NotChecked, NoneKnown,
    Incomplete, Unlisted, EndOfLife, Unreliable, WholeProduct, Stale, Counts, Unanswered, UnansweredType, NoRepository,
    NoUuid, Unsupported);
  /// <summary>Teile der Meldung zu einer Komponente (FindingText).</summary>
  TFindingText = (One, Several, More, Incomplete, Imprecise, WholeProduct, EndOfLife, Unreliable,
    LoadedBy, Stale);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TVulnerabilityText] of TAtlasText = (
    (De: 'OSV.dev nicht erreichbar: %s'; En: 'OSV.dev not reachable: %s'),
    (De: 'OSV.dev lehnt die Anfrage ab: %s'; En: 'OSV.dev rejects the request: %s'),
    (De: 'kein Netzzugriff'; En: 'no network access'),
    (De: 'Antwort von OSV.dev nicht lesbar'; En: 'answer from OSV.dev not readable'),
    (De: 'Antwort von OSV.dev hat mehr als %d Seiten'; En: 'answer from OSV.dev has more than %d pages'),
    (De: 'Zeitlimit für OSV.dev erreicht'; En: 'time limit for OSV.dev reached'),
    (De: '%s: nicht geprüft (%s)'; En: '%s: not checked (%s)'),
    (De: '%s: keine Treffer bei OSV.dev zu %s (kein Beleg für Sicherheit)';
      En: '%s: no hits at OSV.dev for %s (no proof of safety)'),
    (De: 'Abgleich unvollständig: %s'; En: 'comparison incomplete: %s'),
    (De: 'Treffer zum selben Repository, die diese Fassung nicht aufführen: %d (zählen nicht)';
     En: 'hits for the same repository that do not list this version: %d (not counted)'),
    (De: '%s seit %s ohne öffentliche Updates'; En: '%s without public updates since %s'),
    (De: 'OSV.dev gibt zu %s keine verlässliche Auskunft: Schwachstellen können fehlen, gemeldete behoben sein';
     En: 'OSV.dev gives no reliable answer for %s: vulnerabilities may be missing, reported ones may be fixed'),
    (De: 'Die Treffer gelten für ganz %s samt Server, nicht nur für die Client-Bibliothek: prüfen, ob sie zutreffen';
     En: 'The hits apply to all of %s including the server, not only to the client library: check if they apply'),
    (De: 'Antwort vom %s, keine neue: %s'; En: 'answer of %s, no new one: %s'),
    (De: 'Geprüft: %d von %d Komponenten (%d ohne Paketkennung)';
      En: 'Checked: %d of %d components (%d without package id)'),
    (De: 'Ohne Antwort von OSV.dev: %d'; En: 'Without an answer from OSV.dev: %d'),
    (De: 'OSV.dev beantwortet keine Package-URLs der Art %s';
      En: 'OSV.dev does not answer package URLs of type %s'),
    (De: 'die Package-URL nennt kein Repository bei %s mit einem Tag als Fassung';
     En: 'the package URL names no repository at %s with a tag as version'),
    (De: 'der Package-URL fehlt der Qualifier uuid'; En: 'the package URL lacks the qualifier uuid'),
    (De: 'Von OSV.dev nicht zu beantworten: %d'; En: 'Not answerable by OSV.dev: %d'));

  cSeverityTexts: array[TSbomSeverity] of TAtlasText = (
    (De: 'unbekannt'; En: 'unknown'),
    (De: 'niedrig'; En: 'low'),
    (De: 'mittel'; En: 'medium'),
    (De: 'hoch'; En: 'high'),
    (De: 'kritisch'; En: 'critical'));

  cFindingTexts: array[TFindingText] of TAtlasText = (
    (De: ' OSV.dev kennt eine Schwachstelle, Schweregrad %s: %s.';
     En: ' OSV.dev knows one vulnerability, severity %s: %s.'),
    (De: ' OSV.dev kennt %d Schwachstellen, höchster Schweregrad %s: %s.';
     En: ' OSV.dev knows %d vulnerabilities, highest severity %s: %s.'),
    (De: ' und %d weitere'; En: ' and %d more'),
    (De: ' Der Abgleich ist unvollständig: Eine Abfrage blieb ohne Antwort.';
     En: ' The comparison is incomplete: one query got no answer.'),
    (De: ' Die Fassungen von %s ordnet OSV.dev ungenau zu: prüfen, ob es zutrifft.';
     En: ' OSV.dev assigns the versions of %s imprecisely: check whether it applies.'),
    (De: ' Die Treffer gelten für ganz %s samt Server, nicht nur für die Client-Bibliothek: prüfen, ob sie zutreffen.';
     En: ' The hits apply to all of %s including the server, not only to the client library: check if they apply.'),
    (De: ' %s bekommt seit %s keine öffentlichen Updates.'; En: ' %s has had no public updates since %s.'),
    (De: ' OSV.dev gibt zu %s keine verlässliche Auskunft: Schwachstellen können fehlen, gemeldete behoben sein.';
     En: ' OSV.dev gives no reliable answer for %s: vulnerabilities may be missing, reported ones may be fixed.'),
    (De: ' Geladen von %s.'; En: ' Loaded by %s.'),
    (De: ' Stand der Antwort: %s.'; En: ' Answer as of %s.'));

  /// <summary>So viele Kennungen nennt FindingText; alle stehen in Text und Write.</summary>
  cMaxIds = 3;
  /// <summary>Höchstzahl der Seiten je Abfrage (OSV teilt große Antworten mit next_page_token).</summary>
  cMaxPages = 10;
  /// <summary>Zeitlimit einer Anfrage in Millisekunden, auch wenn der Lauf keine Grenze hat.</summary>
  cMaxRequestMs = 20000;
  cNameSeparator = ', ';
  cIndent = '  ';
  cIsoDay = 'yyyy-mm-dd';
  cStates: array[TSbomCheckState] of string = ('checked', 'failed', 'unsupported');

/// <summary>ATime als Tag (JJJJ-MM-TT), unabhängig von den Ländereinstellungen.</summary>
function IsoDay(ATime: TDateTime): string;
begin
  Result := FormatDateTime(cIsoDay, ATime, TFormatSettings.Invariant);
end;

type
  /// <summary>Ein Abgleich: holt die Antworten aus dem Zwischenspeicher oder von OSV.dev und merkt sich, dass das Netz
  /// fehlt.</summary>
  TVulnerabilityRun = class
  private
    FOptions: TSbomCheckOptions;
    /// <summary>Grund, aus dem der Lauf OSV.dev nicht mehr fragt (kein Netz, Zeitlimit); '' = er fragt.</summary>
    FUnreachable: string;
    /// <summary>Dauer des Laufs, gegen FOptions.LimitMs.</summary>
    FWatch: TStopwatch;
    /// <summary>Zeitlimit der nächsten Anfrage in Millisekunden: der Rest des Laufs, höchstens cMaxRequestMs; 0,
    /// wenn er verbraucht ist.</summary>
    function RestMs: Integer;
    /// <summary>Holt die Seite APageToken zu ALookup; False mit Grund in AError. Kommt keine Antwort, steht der Grund
    /// auch in FUnreachable (dann fragt der Lauf nicht weiter).</summary>
    function Fetch(const ALookup: TSbomLookup; const APageToken: string; out APage: TSbomOsvPage;
      out AError: string): Boolean;
    /// <summary>Fragt OSV.dev nach ALookup, Seite für Seite, und setzt Treffer und die Kennungen der übrigen in AEntry;
    /// False mit Grund in AError.</summary>
    function Query(const ALookup: TSbomLookup; var AEntry: TSbomCachedVulnerabilities;
      out AError: string): Boolean;
    /// <summary>Gemerkte Antwort zu ALookup in AEntry; AFresh = jung genug.</summary>
    function Remembered(const ALookup: TSbomLookup; out AEntry: TSbomCachedVulnerabilities;
      out AFresh: Boolean): Boolean;
    /// <summary>Antwort auf ALookup in AEntry: eine gemerkte junge, sonst eine neue, sonst eine gemerkte alte (dann
    /// steht in AError, warum keine neue kam); False ohne jede, mit Grund in AError.</summary>
    function Ask(const ALookup: TSbomLookup; out AEntry: TSbomCachedVulnerabilities; out AError: string): Boolean;
  public
    /// <summary>Lauf mit AOptions.</summary>
    constructor Create(const AOptions: TSbomCheckOptions);
    /// <summary>Setzt Treffer, Stand und Grund in ACheck, aus allen Abfragen seines Pakets.</summary>
    procedure Answer(var ACheck: TSbomComponentCheck);
  end;

constructor TVulnerabilityRun.Create(const AOptions: TSbomCheckOptions);
begin
  inherited Create;
  FOptions := AOptions;
  FWatch := TStopwatch.StartNew;
  if FOptions.Http = nil then
  begin
    FUnreachable := cTexts[TVulnerabilityText.Unreachable].Fmt([cTexts[TVulnerabilityText.NoNetwork].Text]);
  end;
end;

function TVulnerabilityRun.RestMs: Integer;
begin
  Result := cMaxRequestMs;
  if FOptions.LimitMs > 0 then
  begin
    Result := Max(0, Min(cMaxRequestMs, FOptions.LimitMs - FWatch.ElapsedMilliseconds));
  end;
end;

function TVulnerabilityRun.Fetch(const ALookup: TSbomLookup; const APageToken: string; out APage: TSbomOsvPage;
  out AError: string): Boolean;
var
  mResponse, mError: string;
  mOutcome: TSbomHttpOutcome;
  mRestMs: Integer;
begin
  APage := Default(TSbomOsvPage);
  AError := '';
  mError := '';
  mResponse := '';
  mRestMs := RestMs;
  mOutcome := TSbomHttpOutcome.TimedOut;
  if mRestMs > 0 then
  begin
    mOutcome := FOptions.Http.Post(TSbomOsv.cQueryUrl, TSbomOsv.RequestBody(ALookup, APageToken), mRestMs, mResponse,
      mError);
  end;
  case mOutcome of
    TSbomHttpOutcome.Unreachable:
      FUnreachable := cTexts[TVulnerabilityText.Unreachable].Fmt([mError]);
    TSbomHttpOutcome.TimedOut:
      FUnreachable := cTexts[TVulnerabilityText.TimeLimit].Text;
    TSbomHttpOutcome.Rejected:
      AError := cTexts[TVulnerabilityText.Rejected].Fmt([mError]);
  else
    if not TSbomOsv.TryParse(mResponse, ALookup, APage) then
    begin
      AError := cTexts[TVulnerabilityText.Unreadable].Text;
    end;
  end;
  if FUnreachable <> '' then
  begin
    AError := FUnreachable;
  end;
  Result := AError = '';
end;

function TVulnerabilityRun.Query(const ALookup: TSbomLookup; var AEntry: TSbomCachedVulnerabilities;
  out AError: string): Boolean;
var
  mPage: TSbomOsvPage;
  mToken: string;
  mPages: Integer;
begin
  AError := FUnreachable;
  Result := FUnreachable = '';
  mPage := Default(TSbomOsvPage);
  mPages := 0;
  while Result and ((mPages = 0) or (mPage.NextToken <> '')) do
  begin
    Inc(mPages);
    if mPages > cMaxPages then
    begin
      AError := cTexts[TVulnerabilityText.TooManyPages].Fmt([cMaxPages]);
      Exit(False);
    end;
    // Eigene Variable: mPage wird beim Aufruf geleert, der Verweis auf die Folgeseite wäre sonst weg.
    mToken := mPage.NextToken;
    Result := Fetch(ALookup, mToken, mPage, AError);
    AEntry.Vulnerabilities := AEntry.Vulnerabilities + mPage.Vulnerabilities;
    AEntry.Unlisted := AEntry.Unlisted + mPage.Unlisted;
  end;
  // Eine Schwachstelle und ihr Alias können auf verschiedenen Seiten stehen.
  AEntry.Vulnerabilities := TSbomOsv.Distinct(AEntry.Vulnerabilities);
  TSbomOsv.Sort(AEntry.Vulnerabilities);
end;

function TVulnerabilityRun.Remembered(const ALookup: TSbomLookup; out AEntry: TSbomCachedVulnerabilities;
  out AFresh: Boolean): Boolean;
begin
  AEntry := Default(TSbomCachedVulnerabilities);
  Result := (FOptions.Cache <> nil) and FOptions.Cache.TryGet(ALookup.Key, AEntry);
  // Ein Zeitpunkt in der Zukunft (Uhr verstellt) zählt als alt, sonst bliebe die Antwort zu lange stehen.
  AFresh := Result and (AEntry.CheckedAt <= FOptions.Now) and
    (HourSpan(FOptions.Now, AEntry.CheckedAt) < FOptions.CacheHours);
end;

function TVulnerabilityRun.Ask(const ALookup: TSbomLookup; out AEntry: TSbomCachedVulnerabilities;
  out AError: string): Boolean;
var
  mNew: TSbomCachedVulnerabilities;
  mFresh: Boolean;
begin
  AError := '';
  Result := Remembered(ALookup, AEntry, mFresh);
  mNew := Default(TSbomCachedVulnerabilities);
  if not mFresh and Query(ALookup, mNew, AError) then
  begin
    mNew.Package := ALookup.Key;
    mNew.CheckedAt := FOptions.Now;
    AEntry := mNew;
    Result := True;
    if FOptions.Cache <> nil then
    begin
      FOptions.Cache.Put(AEntry);
    end;
  end;
end;

/// <summary>Warum OSV.dev die Package-URL APurl nicht beantworten kann.</summary>
function UnsupportedText(const APurl: string): string;
var
  mKind, mHost: string;
begin
  mKind := TSbomPackageUrl.KindOf(APurl);
  mHost := TSbomPackageUrl.RepositoryHost(mKind);
  if mHost <> '' then
  begin
    Result := cTexts[TVulnerabilityText.NoRepository].Fmt([mHost]);
  end
  else if TSbomPackageUrl.LacksUuid(APurl) then
  begin
    Result := cTexts[TVulnerabilityText.NoUuid].Text;
  end
  else
  begin
    Result := cTexts[TVulnerabilityText.UnansweredType].Fmt([TSbomPackageUrl.UnansweredKind(APurl)]);
  end;
end;

procedure TVulnerabilityRun.Answer(var ACheck: TSbomComponentCheck);
var
  mLookup: TSbomLookup;
  mEntry: TSbomCachedVulnerabilities;
  mUnlisted: TArray<string>;
  mError: string;
begin
  if ACheck.Package.Lookups = nil then
  begin
    ACheck.State := TSbomCheckState.Unsupported;
    ACheck.Error := UnsupportedText(ACheck.Package.Purl);
    Exit;
  end;
  mUnlisted := nil;
  ACheck.State := TSbomCheckState.Checked;
  for mLookup in ACheck.Package.Lookups do
  begin
    if not Ask(mLookup, mEntry, mError) then
    begin
      ACheck.State := TSbomCheckState.Failed;
    end
    else
    begin
      ACheck.Stale := ACheck.Stale or (mError <> '');
      ACheck.Vulnerabilities := ACheck.Vulnerabilities + mEntry.Vulnerabilities;
      mUnlisted := mUnlisted + mEntry.Unlisted;
      if (ACheck.CheckedAt = 0) or (mEntry.CheckedAt < ACheck.CheckedAt) then
      begin
        ACheck.CheckedAt := mEntry.CheckedAt;
      end;
    end;
    if ACheck.Error = '' then
    begin
      ACheck.Error := mError;
    end;
  end;
  ACheck.Vulnerabilities := TSbomOsv.Distinct(ACheck.Vulnerabilities);
  TSbomOsv.Sort(ACheck.Vulnerabilities);
  ACheck.Unlisted := TSbomOsv.UnlistedCount(mUnlisted, ACheck.Vulnerabilities);
end;

/// <summary>Übernimmt die Antwort eines früheren Eintrags zum selben Paket (libssl und libcrypto); False ohne.
/// </summary>
function TakeSame(const AChecks: TArray<TSbomComponentCheck>; var ACheck: TSbomComponentCheck): Boolean;
var
  mCheck: TSbomComponentCheck;
begin
  for mCheck in AChecks do
  begin
    if mCheck.Package.Key = ACheck.Package.Key then
    begin
      ACheck.State := mCheck.State;
      ACheck.Error := mCheck.Error;
      ACheck.CheckedAt := mCheck.CheckedAt;
      ACheck.Stale := mCheck.Stale;
      ACheck.Vulnerabilities := mCheck.Vulnerabilities;
      ACheck.Unlisted := mCheck.Unlisted;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ordner der Bibliothek AComponent bzw. Quelldatei der Unit, die sie lädt; '' unbekannt.</summary>
function PlaceOf(const ADocument: TSbomDocument; const AComponent: TSbomComponent): string;
var
  mUnit: TSbomUnit;
begin
  Result := AComponent.Folder;
  if AComponent.LoadedBy = '' then
  begin
    Exit;
  end;
  for mUnit in ADocument.Units do
  begin
    if SameText(mUnit.Name, AComponent.LoadedBy) then
    begin
      Exit(mUnit.FileName);
    end;
  end;
end;

function VulnerabilityLine(const AVuln: TSbomVulnerability): string;
begin
  Result := TrimRight(cIndent + AVuln.Id + cIndent + cSeverityTexts[AVuln.Severity].Text + cIndent + AVuln.Summary);
end;

/// <summary>Wonach OSV.dev gefragt wurde: Tag, Paket von Bitnami bzw. Package-URL. Zwei Repositorys mit demselben Tag
/// nennen ihn einmal.</summary>
function AskedFor(const APackage: TSbomPackageId): string;
var
  mAsked: TArray<string>;
  mLookup: TSbomLookup;
begin
  mAsked := nil;
  for mLookup in APackage.Lookups do
  begin
    if not MatchStr(mLookup.Asked, mAsked) then
    begin
      mAsked := mAsked + [mLookup.Asked];
    end;
  end;
  Result := string.Join(cNameSeparator, mAsked);
end;

/// <summary>Produkt mit Fassung: „OpenSSL 1.0.2u“.</summary>
function ProductOf(const APackage: TSbomPackageId): string;
begin
  Result := APackage.Product + ' ' + APackage.Version;
end;

/// <summary>Dass zu ACheck nur eine alte Antwort gilt, mit ihrem Tag und dem Grund.</summary>
function StaleText(const ACheck: TSbomComponentCheck): string;
begin
  Result := cTexts[TVulnerabilityText.Stale].Fmt([IsoDay(ACheck.CheckedAt), ACheck.Error]);
end;

/// <summary>Das Ergebnis zu ACheck: die Treffer, auch wenn eine Abfrage fehlschlug, sonst dass es keine gibt oder nicht
/// geprüft ist.</summary>
function ResultText(const ACheck: TSbomComponentCheck): string;
var
  mVuln: TSbomVulnerability;
begin
  Result := TSbomVulnerabilities.LabelOf(ACheck);
  if (ACheck.Vulnerabilities = nil) and (ACheck.State <> TSbomCheckState.Checked) then
  begin
    Result := cTexts[TVulnerabilityText.NotChecked].Fmt([Result, ACheck.Error]);
  end
  else if ACheck.Vulnerabilities = nil then
  begin
    Result := cTexts[TVulnerabilityText.NoneKnown].Fmt([Result, AskedFor(ACheck.Package)]);
  end;
  for mVuln in ACheck.Vulnerabilities do
  begin
    Result := Result + sLineBreak + VulnerabilityLine(mVuln);
  end;
end;

/// <summary>Der Abgleich von ACheck hat Treffer, aber mindestens eine Abfrage blieb ohne Antwort.</summary>
function IsIncomplete(const ACheck: TSbomComponentCheck): Boolean;
begin
  Result := (ACheck.State = TSbomCheckState.Failed) and (ACheck.Vulnerabilities <> nil);
end;

function CheckText(const ACheck: TSbomComponentCheck): string;
begin
  Result := ResultText(ACheck);
  if IsIncomplete(ACheck) then
  begin
    Result := Result + sLineBreak + cIndent + cTexts[TVulnerabilityText.Incomplete].Fmt([ACheck.Error]);
  end;
  if ACheck.Package.WholeProduct and (ACheck.Vulnerabilities <> nil) then
  begin
    Result := Result + sLineBreak + cIndent + cTexts[TVulnerabilityText.WholeProduct].Fmt([ACheck.Package.Product]);
  end;
  if ACheck.Unlisted > 0 then
  begin
    Result := Result + sLineBreak + cIndent + cTexts[TVulnerabilityText.Unlisted].Fmt([ACheck.Unlisted]);
  end;
  if ACheck.EndOfLife.Branch <> '' then
  begin
    Result := Result + sLineBreak + cIndent + cTexts[TVulnerabilityText.EndOfLife].Fmt([ACheck.EndOfLife.Branch,
      IsoDay(ACheck.EndOfLife.Since)]);
  end;
  if ACheck.Package.Unreliable then
  begin
    Result := Result + sLineBreak + cIndent +
      cTexts[TVulnerabilityText.Unreliable].Fmt([ProductOf(ACheck.Package)]);
  end;
  if ACheck.Stale then
  begin
    Result := Result + sLineBreak + cIndent + StaleText(ACheck);
  end;
end;

/// <summary>Die ersten Kennungen (höchster Schweregrad zuerst), dann die Zahl der übrigen.</summary>
function IdsOf(const AVulns: TArray<TSbomVulnerability>): string;
var
  mIds: TArray<string>;
  mIndex: Integer;
begin
  mIds := nil;
  for mIndex := 0 to High(AVulns) do
  begin
    if mIndex < cMaxIds then
    begin
      mIds := mIds + [AVulns[mIndex].Id];
    end;
  end;
  Result := string.Join(cNameSeparator, mIds);
  if Length(AVulns) > cMaxIds then
  begin
    Result := Result + cFindingTexts[TFindingText.More].Fmt([Length(AVulns) - cMaxIds]);
  end;
end;

/// <summary>Der Teil der Meldung über die Schwachstellen; '' ohne.</summary>
function KnownText(const ACheck: TSbomComponentCheck): string;
var
  mSeverity: string;
begin
  Result := '';
  if ACheck.Vulnerabilities = nil then
  begin
    Exit;
  end;
  mSeverity := cSeverityTexts[ACheck.Vulnerabilities[0].Severity].Text;
  if Length(ACheck.Vulnerabilities) = 1 then
  begin
    Result := cFindingTexts[TFindingText.One].Fmt([mSeverity, IdsOf(ACheck.Vulnerabilities)]);
  end
  else
  begin
    Result := cFindingTexts[TFindingText.Several].Fmt([Length(ACheck.Vulnerabilities), mSeverity,
      IdsOf(ACheck.Vulnerabilities)]);
  end;
  if IsIncomplete(ACheck) then
  begin
    Result := Result + cFindingTexts[TFindingText.Incomplete].Text;
  end;
  // Unreliable sagt mehr als Imprecise und steht auch ohne Treffer (FindingText).
  if ACheck.Package.Imprecise and not ACheck.Package.Unreliable then
  begin
    Result := Result + cFindingTexts[TFindingText.Imprecise].Fmt([ACheck.Package.Product]);
  end;
  if ACheck.Package.WholeProduct then
  begin
    Result := Result + cFindingTexts[TFindingText.WholeProduct].Fmt([ACheck.Package.Product]);
  end;
end;

/// <summary>Ein Eintrag von items: Komponente, Paketkennung, Stand, Treffer und Lebensende.</summary>
procedure WriteCheck(AWriter: TSbomJsonWriter; const ACheck: TSbomComponentCheck);
begin
  AWriter.OpenObject;
  AWriter.Text('component', ACheck.Component);
  AWriter.Text('version', ACheck.ComponentVersion);
  AWriter.Text('package', ACheck.Package.Key);
  AWriter.Text('state', cStates[ACheck.State]);
  AWriter.Text('error', ACheck.Error);
  AWriter.Text('checkedAt', TJsonBuild.IsoTime(ACheck.CheckedAt));
  AWriter.Flag('stale', ACheck.Stale);
  AWriter.Flag('unreliable', ACheck.Package.Unreliable);
  AWriter.Flag('wholeProduct', ACheck.Package.WholeProduct);
  TSbomVulnerabilities.WriteList(AWriter, 'vulnerabilities', ACheck.Vulnerabilities);
  AWriter.Number('unlisted', ACheck.Unlisted);
  if ACheck.EndOfLife.Branch <> '' then
  begin
    AWriter.OpenObject('endOfLife');
    AWriter.Text('branch', ACheck.EndOfLife.Branch);
    AWriter.Text('since', IsoDay(ACheck.EndOfLife.Since));
    AWriter.CloseObject;
  end;
  AWriter.CloseObject;
end;

{ TSbomVulnerabilities }

class function TSbomVulnerabilities.Check(const ADocument: TSbomDocument; const AOptions: TSbomCheckOptions):
  TSbomVulnerabilityReport;
var
  mComponent: TSbomComponent;
  mCheck: TSbomComponentCheck;
  mPackage: TSbomPackageId;
  mRun: TVulnerabilityRun;
begin
  Result := Default(TSbomVulnerabilityReport);
  Result.Done := True;
  Result.Components := Length(ADocument.Components);
  mRun := TVulnerabilityRun.Create(AOptions);
  try
    for mComponent in ADocument.Components do
    begin
      if not TSbomKnownLibraries.TryIdentify(mComponent, AOptions.KnownLibraries, mPackage) then
      begin
        Continue;
      end;
      mCheck := Default(TSbomComponentCheck);
      mCheck.Component := mComponent.Name;
      mCheck.ComponentVersion := mComponent.Version;
      mCheck.LoadedBy := mComponent.LoadedBy;
      mCheck.Place := PlaceOf(ADocument, mComponent);
      mCheck.Package := mPackage;
      mCheck.EndOfLife := TSbomKnownLibraries.EndOfLife(mPackage, AOptions.Now);
      if not TakeSame(Result.Checks, mCheck) then
      begin
        mRun.Answer(mCheck);
      end;
      Result.Checks := Result.Checks + [mCheck];
    end;
  finally
    mRun.Free;
  end;
end;

/// <summary>Stelle in AFindings mit demselben Paket am selben Ort wie ACheck; -1 ohne.</summary>
function SamePlaceIndex(const AFindings: TArray<TSbomComponentCheck>; const ACheck: TSbomComponentCheck): Integer;
begin
  for Result := 0 to High(AFindings) do
  begin
    if (AFindings[Result].Package.Key = ACheck.Package.Key) and SameText(AFindings[Result].Place, ACheck.Place) and
      (AFindings[Result].ComponentVersion = ACheck.ComponentVersion) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TSbomVulnerabilities.Findings(const AReport: TSbomVulnerabilityReport): TArray<TSbomComponentCheck>;
var
  mCheck: TSbomComponentCheck;
  mIndex: Integer;
begin
  Result := nil;
  for mCheck in AReport.Checks do
  begin
    if not mCheck.HasFinding then
    begin
      Continue;
    end;
    mIndex := SamePlaceIndex(Result, mCheck);
    if mIndex < 0 then
    begin
      Result := Result + [mCheck];
    end
    else
    begin
      Result[mIndex].Component := Result[mIndex].Component + cNameSeparator + mCheck.Component;
    end;
  end;
end;

class function TSbomVulnerabilities.LabelOf(const ACheck: TSbomComponentCheck): string;
var
  mPackage: string;
begin
  mPackage := ACheck.Package.Purl;
  if mPackage = '' then
  begin
    mPackage := ProductOf(ACheck.Package);
  end;
  Result := Trim(ACheck.Component + ' ' + ACheck.ComponentVersion) + ' (' + mPackage + ')';
end;

class function TSbomVulnerabilities.FindingText(const ACheck: TSbomComponentCheck): string;
begin
  Result := LabelOf(ACheck) + ':' + KnownText(ACheck);
  if ACheck.EndOfLife.Branch <> '' then
  begin
    Result := Result + cFindingTexts[TFindingText.EndOfLife].Fmt([ACheck.EndOfLife.Branch,
      IsoDay(ACheck.EndOfLife.Since)]);
  end;
  if ACheck.Package.Unreliable then
  begin
    Result := Result + cFindingTexts[TFindingText.Unreliable].Fmt([ProductOf(ACheck.Package)]);
  end;
  if ACheck.LoadedBy <> '' then
  begin
    Result := Result + cFindingTexts[TFindingText.LoadedBy].Fmt([ACheck.LoadedBy]);
  end;
  if ACheck.Stale then
  begin
    Result := Result + cFindingTexts[TFindingText.Stale].Fmt([IsoDay(ACheck.CheckedAt)]);
  end;
end;

class procedure TSbomVulnerabilities.WriteList(AWriter: TSbomJsonWriter; const AName: string;
  const AVulns: TArray<TSbomVulnerability>);
var
  mVuln: TSbomVulnerability;
begin
  AWriter.OpenArray(AName);
  for mVuln in AVulns do
  begin
    AWriter.OpenObject;
    AWriter.Text('id', mVuln.Id);
    AWriter.Texts('aliases', mVuln.Aliases);
    AWriter.Text('severity', mVuln.SeverityKey);
    AWriter.Text('summary', mVuln.Summary);
    AWriter.CloseObject;
  end;
  AWriter.CloseArray;
end;

/// <summary>Zahl der Komponenten von AReport mit einer Antwort.</summary>
function CheckedCount(const AReport: TSbomVulnerabilityReport): Integer;
begin
  Result := Length(AReport.Checks) - AReport.Unanswered - AReport.Unsupported;
end;

class procedure TSbomVulnerabilities.Write(AWriter: TSbomJsonWriter; const AReport: TSbomVulnerabilityReport);
var
  mCheck: TSbomComponentCheck;
begin
  AWriter.OpenObject('vulnerabilities');
  AWriter.Text('source', 'osv');
  AWriter.Number('checked', CheckedCount(AReport));
  AWriter.Number('unanswered', AReport.Unanswered);
  AWriter.Number('unsupported', AReport.Unsupported);
  AWriter.Number('components', AReport.Components);
  AWriter.OpenArray('items');
  for mCheck in AReport.Checks do
  begin
    WriteCheck(AWriter, mCheck);
  end;
  AWriter.CloseArray;
  AWriter.CloseObject;
end;

class function TSbomVulnerabilities.Text(const AReport: TSbomVulnerabilityReport): string;
var
  mCheck: TSbomComponentCheck;
begin
  Result := '';
  for mCheck in AReport.Checks do
  begin
    Result := Result + CheckText(mCheck) + sLineBreak;
  end;
  Result := Result + cTexts[TVulnerabilityText.Counts].Fmt([CheckedCount(AReport), AReport.Components,
    AReport.Components - Length(AReport.Checks)]);
  if AReport.Unanswered > 0 then
  begin
    Result := Result + sLineBreak + cTexts[TVulnerabilityText.Unanswered].Fmt([AReport.Unanswered]);
  end;
  if AReport.Unsupported > 0 then
  begin
    Result := Result + sLineBreak + cTexts[TVulnerabilityText.Unsupported].Fmt([AReport.Unsupported]);
  end;
end;

class function TSbomVulnerabilities.MissingText(const AReport: TSbomVulnerabilityReport): string;
var
  mCheck: TSbomComponentCheck;
begin
  Result := AReport.FirstError;
  if Result <> '' then
  begin
    Exit;
  end;
  for mCheck in AReport.Checks do
  begin
    if mCheck.Stale then
    begin
      Exit(StaleText(mCheck));
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Sbom.Vulnerabilities', cTexts);
  TAtlasTextTables.Add('Atlas.Common.Sbom.Vulnerabilities.Severity', cSeverityTexts);
  TAtlasTextTables.Add('Atlas.Common.Sbom.Vulnerabilities.Finding', cFindingTexts);

end.
