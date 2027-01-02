/// <summary>Versionen eines YouTrack-Projekts: Versionsfeld mit Werten lesen, zählen, offene Issues, Befehl zum
/// Verschieben und Markieren als veröffentlicht.</summary>
/// <remarks>
/// IAtlasTrackerVersions für YouTrack, ohne VCL und Open Tools API:
/// - Liste: GET &lt;url&gt;/api/admin/projects/&lt;Kürzel&gt;/customFields liefert die Versionsfelder samt
///   Werten. Kommen genau so viele Werte, wie YouTrack ohne Angabe höchstens liefert, werden alle seitenweise aus dem
///   Versionssatz gelesen.
/// - Zahlen: bis zu drei Abfragen je Version über den Zählbaustein der Anfrage: offen, gesamt und blockiert (offene,
///   die von einem offenen Issue abhängen). Name des Felds und des Linktyps hängen in Abfragen an der Systemsprache
///   des Servers; lehnt er einen Namen ab, gilt der nächste, und der angenommene bleibt. Lehnt er jeden ab, ist die
///   Zahl unbekannt, nie 0. Blockierende Issues, die der Benutzer nicht sehen darf, zählen nicht mit.
/// - Seite einer Version ist die Suche nach ihren offenen Issues; eine eigene Seite je Version hat YouTrack nicht.
/// - Markieren: POST auf den Wert im Versionssatz. Verlangt „Update Project“ in allen Projekten, die den Satz
///   benutzen; die Version gilt danach in allen als veröffentlicht.
/// ARequest.Call.TimeoutMs gilt für alles zusammen; wiederholt wird nichts.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackVersions;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  /// <summary>Versionen aus YouTrack; zustandslos.</summary>
  TAtlasYouTrackVersions = class(TInterfacedObject, IAtlasTrackerVersions)
  public
    { IAtlasTrackerVersions }
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasTrackerVersionRequest; out ASnapshot: TAtlasTrackerVersionSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function OpenQuery(const AField: TAtlasTrackerVersionField; const AVersion: TAtlasTrackerVersion): string;
    /// <inheritdoc/>
    function OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MoveOf(const AField: TAtlasTrackerVersionField; const AFrom, ATo: TAtlasTrackerVersion;
      const AKeys: TArray<string>): TAtlasTrackerVersionMove;
    /// <inheritdoc/>
    function MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
    /// <summary>Adresse der Versionsfelder samt Werten; '' ohne Server oder Projekt.</summary>
    class function FieldsUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Adresse des Werts AVersion (Id) im Versionssatz von AField; '' bei ungültiger Id.</summary>
    class function ValueUrl(const ATarget: TAtlasTrackerTarget; const AField: TAtlasTrackerVersionField;
      const AVersion: string): string; static;
    /// <summary>Versionsfelder (Feldtyp version…) und ihre Werte lesen, AValues mit gleichem Platz wie AFields; False
    /// bei ungültigem JSON.</summary>
    class function Parse(const AJson: string; out AFields: TArray<TAtlasTrackerVersionField>;
      out AValues: TArray<TArray<TAtlasTrackerVersion>>): Boolean; static;
    /// <summary>Tag eines Release-Zeitpunkts ohne Uhrzeit. Mitternacht und Mittag UTC (AUtc) sind reine
    /// Datumsangaben, sonst zählt der Tag des Benutzers (ALocal, derselbe Zeitpunkt in Ortszeit).</summary>
    class function ReleaseDay(const AUtc, ALocal: TDateTime): TDateTime; static;
    /// <summary>„{Fix versions}: v2.2.0 #Unresolved“ mit dem Feldnamen AName.</summary>
    class function OpenText(const AName, AVersion: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Diagnostics,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.VersionsPlan,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFlow,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse;

const
  /// <summary>Felder eines Werts im Versionssatz.</summary>
  cValueFields = 'id,name,releaseDate,released,archived,ordinal';
  /// <summary>Felder der Projektfelder samt Werten.</summary>
  cProjectFields = 'id,field(name,localizedName,fieldType(id)),bundle(id,values(' + cValueFields + '))';
  /// <summary>Versionssätze des Servers.</summary>
  cBundlePath = '/api/admin/customFieldSettings/bundles/version/';
  /// <summary>Feldtyp einer Version, gefolgt von [1] bzw. [*].</summary>
  cVersionType = 'version';
  /// <summary>Ende des Feldtyps bei mehreren Werten.</summary>
  cMultiSuffix = '[*]';
  /// <summary>Nur offene Issues; diesen Ausdruck versteht YouTrack in jeder Sprache.</summary>
  cUnresolved = ' #Unresolved';
  /// <summary>So viele Einträge liefert YouTrack ohne $top höchstens.</summary>
  cDefaultTop = 42;
  /// <summary>Höchstens so viele Seiten eines Versionssatzes.</summary>
  cMaxValuePages = 20;
  /// <summary>Um so viele Issues überlappen sich die Seiten offener Issues: Wird eines erledigt, während gelesen wird,
  /// rücken die übrigen auf. Sortieren lässt sich nicht, das Schlüsselwort hängt an der Sprache des Servers.</summary>
  cPageOverlap = 10;
  /// <summary>Mittag als Teil des Tages.</summary>
  cNoon = 0.5;
  /// <summary>Zeitgrenze einer Zählung.</summary>
  cCountTimeoutMs = 10000;

type
  /// <summary>Zählt die Versionen eines Abrufs und merkt sich, welche Namen der Server annimmt.</summary>
  TVersionCounting = class
  private
    FRequest: TAtlasTrackerVersionRequest;
    FWatch: TStopwatch;
    /// <summary>„project: ATL “ vor jeder Abfrage.</summary>
    FProject: string;
    /// <summary>Feldnamen, die in Frage kommen; ab dem ersten Treffer nur noch dieser.</summary>
    FNames: TArray<string>;
    /// <summary>Der Server hat FNames[0] angenommen.</summary>
    FNameKnown: Boolean;
    /// <summary>Früher angenommener Name; '' ohne oder sobald der Server ihn ablehnt.</summary>
    FEarlier: string;
    /// <summary>Bei einer Version hat der Server jeden Feldnamen abgelehnt.</summary>
    FRejected: Boolean;
    /// <summary>Beschriftungen des Linktyps, die noch in Frage kommen.</summary>
    FPhrases: TArray<string>;
    /// <summary>Die Linktypen sind abgefragt.</summary>
    FPhrasesRead: Boolean;
    FError: TAtlasCiFetchError;
    /// <summary>Weitere Zählungen haben keinen Sinn (Zeit, Netz, kein Feldname angenommen).</summary>
    FStopped: Boolean;
    /// <summary>Treffer von „project: … AQuery“ in der restlichen Zeit.</summary>
    function Ask(const AQuery: string; out ACount: Integer; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Grund fehlender Zahlen festhalten; außer einer abgelehnten Abfrage endet damit das Zählen.</summary>
    procedure Fail(AError: TAtlasCiFetchError);
    /// <summary>Ist ACount bekannt? Sonst zählt der Tracker noch; das hält das Zählen der übrigen nicht auf.</summary>
    function Settled(ACount: Integer): Boolean;
    /// <summary>Offene Issues von AVersion über den ersten Feldnamen, den der Server annimmt.</summary>
    function CountOpen(const AVersion: string; out AOpen: Integer): Boolean;
    /// <summary>Offene Issues von AVersion, die von einem offenen Issue abhängen; cUnknown ohne Beschriftung.
    /// </summary>
    function CountBlocked(const AVersion: string): Integer;
    /// <summary>Beschriftungen des Linktyps „hängt ab von“, einmal je Abruf gelesen; nicht lesbar = keine, der Grund
    /// steht dann in Error.</summary>
    procedure ReadPhrases;
  public
    /// <summary>Zählen für ARequest über das Feld AField; AWatch läuft seit dem Beginn des Abrufs.</summary>
    constructor Create(const ARequest: TAtlasTrackerVersionRequest; const AField: TAtlasTrackerVersionField;
      const AWatch: TStopwatch);
    /// <summary>Zahlen von AVersion setzen; sie bleiben unbekannt, wenn offen oder gesamt fehlt.</summary>
    procedure Count(var AVersion: TAtlasTrackerVersion);
    /// <summary>Feldname, den der Server annimmt oder früher angenommen hat; '' ohne.</summary>
    function Accepted: string;
    /// <summary>Weitere Zählungen haben keinen Sinn.</summary>
    property Stopped: Boolean read FStopped;
    /// <summary>Grund fehlender Zahlen; None ohne.</summary>
    property Error: TAtlasCiFetchError read FError;
  end;

/// <summary>AText als Wort der Suche: Ein Minus am Anfang schließt sonst aus, zwei Punkte sind ein Bereich.
/// </summary>
function SearchWord(const AText: string): string;
begin
  Result := TAtlasYouTrackBodies.CommandWord(AText);
  if not StartsStr('{', Result) and (StartsStr('-', Result) or (Pos('..', Result) > 0)) then
  begin
    Result := '{' + Result + '}';
  end;
end;

/// <summary>AName: AVersion ohne weitere Bedingung.</summary>
function VersionText(const AName, AVersion: string): string;
begin
  Result := TAtlasYouTrackBodies.CommandWord(AName) + ': ' + SearchWord(AVersion);
end;

/// <summary>Name des Felds in Abfragen und Befehlen: der angenommene, sonst der englische.</summary>
function QueryName(const AField: TAtlasTrackerVersionField): string;
begin
  Result := AField.Query;
  if Result = '' then
  begin
    Result := AField.Name;
  end;
end;

/// <summary>Einen Wert des Versionssatzes lesen; False ohne Namen oder mit fremden Zeichen in der Id.</summary>
function VersionOf(AItem: TJSONObject; out AVersion: TAtlasTrackerVersion): Boolean;
var
  mRelease: TDateTime;
begin
  AVersion := Default(TAtlasTrackerVersion);
  AVersion.Counts := TAtlasTrackerVersionCounts.Unknown;
  AVersion.Id := TJsonRead.Text(AItem, 'id');
  AVersion.Name := TJsonRead.TrimmedText(AItem, 'name');
  mRelease := TAtlasYouTrackJson.TimeOf(AItem, 'releaseDate');
  if mRelease > 0 then
  begin
    AVersion.ReleaseDate := TAtlasYouTrackVersions.ReleaseDay(mRelease, TTimeZone.Local.ToLocalTime(mRelease));
  end;
  AVersion.Released := TJsonRead.Flag(AItem, 'released');
  AVersion.Archived := TJsonRead.Flag(AItem, 'archived');
  AVersion.Ordinal := TJsonRead.Int(AItem, 'ordinal');
  Result := TAtlasYouTrackJson.ValidId(AVersion.Id) and (AVersion.Name <> '');
end;

/// <summary>Alle lesbaren Werte aus AItems an AVersions anhängen; nil = keine.</summary>
procedure TakeVersions(AItems: TJSONArray; AVersions: TList<TAtlasTrackerVersion>);
var
  mItem: TJSONValue;
  mVersion: TAtlasTrackerVersion;
begin
  if AItems = nil then
  begin
    Exit;
  end;
  for mItem in AItems do
  begin
    if VersionOf(TJsonRead.AsObject(mItem), mVersion) then
    begin
      AVersions.Add(mVersion);
    end;
  end;
end;

/// <summary>Ein Projektfeld samt Werten lesen; False, wenn es keine Version aufnimmt.</summary>
function FieldOf(AItem: TJSONObject; out AField: TAtlasTrackerVersionField;
  out AValues: TArray<TAtlasTrackerVersion>): Boolean;
var
  mField, mBundle: TJSONObject;
  mItems: TJSONArray;
  mType: string;
  mValues: TList<TAtlasTrackerVersion>;
begin
  AField := Default(TAtlasTrackerVersionField);
  AValues := nil;
  mField := TJsonRead.Obj(AItem, 'field');
  mType := TJsonRead.Text(TJsonRead.Obj(mField, 'fieldType'), 'id');
  Result := StartsStr(cVersionType, mType);
  if not Result then
  begin
    Exit;
  end;
  AField.Id := TJsonRead.Text(AItem, 'id');
  AField.Name := TJsonRead.Text(mField, 'name');
  AField.LocalName := TJsonRead.Text(mField, 'localizedName');
  AField.Multi := EndsStr(cMultiSuffix, mType);
  mBundle := TJsonRead.Obj(AItem, 'bundle');
  if TAtlasYouTrackJson.ValidId(TJsonRead.Text(mBundle, 'id')) then
  begin
    AField.BundleId := TJsonRead.Text(mBundle, 'id');
  end;
  mValues := TList<TAtlasTrackerVersion>.Create;
  try
    mItems := TJsonRead.Items(mBundle, 'values');
    if mItems <> nil then
    begin
      AField.Listed := mItems.Count;
    end;
    TakeVersions(mItems, mValues);
    AValues := mValues.ToArray;
  finally
    mValues.Free;
  end;
end;

/// <summary>Alle Werte des Versionssatzes ABundleId seitenweise; False mit AError, wenn eine Seite fehlt.</summary>
function ReadBundle(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const ABundleId: string;
  out AValues: TArray<TAtlasTrackerVersion>; out AError: TAtlasCiFetchError): Boolean;
var
  mBase: string;
  mValues: TList<TAtlasTrackerVersion>;
begin
  AValues := nil;
  mBase := ACall.Target.Url + cBundlePath + ABundleId + '/values?fields=' + TTextUris.PercentEncode(cValueFields);
  mValues := TList<TAtlasTrackerVersion>.Create;
  try
    Result := TAtlasIssuePages.Read(ACall, AWatch, cMaxValuePages,
      function(APage: Integer): string
      begin
        Result := mBase + '&$skip=' + IntToStr(APage * TAtlasIssuePages.cPageSize) + '&$top=' +
          IntToStr(TAtlasIssuePages.cPageSize);
      end,
      function(AItems: TJSONArray): Boolean
      begin
        TakeVersions(AItems, mValues);
        Result := True;
      end, AError);
    if Result then
    begin
      AValues := mValues.ToArray;
    end;
  finally
    mValues.Free;
  end;
end;

/// <summary>Fehler beim Lesen der Projektfelder: 404 heißt, dass der Benutzer das Projekt nicht sieht.</summary>
function ProjectError(AError: TAtlasCiFetchError): TAtlasCiFetchError;
begin
  Result := AError;
  if Result = TAtlasCiFetchError.NotFound then
  begin
    Result := TAtlasCiFetchError.Unauthorized;
  end;
end;

/// <summary>Versionsfeld nach ARequest.Setting mit allen Werten; False mit AError ohne.</summary>
function ReadField(const ARequest: TAtlasTrackerVersionRequest; const AWatch: TStopwatch;
  out AField: TAtlasTrackerVersionField; out AValues: TArray<TAtlasTrackerVersion>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mText: string;
  mFields: TArray<TAtlasTrackerVersionField>;
  mValues: TArray<TArray<TAtlasTrackerVersion>>;
  mIndex: Integer;
begin
  AValues := nil;
  Result := TAtlasYouTrackApi.GetText(ARequest.Call.Transport,
    TAtlasYouTrackVersions.FieldsUrl(ARequest.Call.Target), TAtlasYouTrackApi.Rest(AWatch, ARequest.Call.TimeoutMs),
    mText, AError);
  if not Result then
  begin
    AError := ProjectError(AError);
    Exit;
  end;
  Result := TAtlasYouTrackVersions.Parse(mText, mFields, mValues);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  Result := TAtlasTrackerVersionPlan.ChooseField(mFields, ARequest.Setting, AField);
  if not Result then
  begin
    AError := TAtlasCiFetchError.NotFound;
    Exit;
  end;
  for mIndex := 0 to High(mFields) do
  begin
    if (mFields[mIndex].Id = AField.Id) and (mFields[mIndex].Name = AField.Name) then
    begin
      AValues := mValues[mIndex];
    end;
  end;
  if (AField.Listed >= cDefaultTop) and (AField.BundleId <> '') then
  begin
    // Die Vorgabe des Servers: Die Liste kann abgeschnitten sein, und dann fehlte still eine Version.
    Result := ReadBundle(ARequest.Call, AWatch, AField.BundleId, AValues, AError);
    AError := ProjectError(AError);
  end;
end;

/// <summary>Früher angenommener Feldname, wenn er zu AField gehört; '' ohne.</summary>
function EarlierName(const ARequest: TAtlasTrackerVersionRequest; const AField: TAtlasTrackerVersionField): string;
begin
  Result := '';
  if AField.Matches(ARequest.KnownQuery) then
  begin
    Result := Trim(ARequest.KnownQuery);
  end;
end;

{ TVersionCounting }

constructor TVersionCounting.Create(const ARequest: TAtlasTrackerVersionRequest;
  const AField: TAtlasTrackerVersionField; const AWatch: TStopwatch);
var
  mName: string;
begin
  inherited Create;
  FRequest := ARequest;
  FWatch := AWatch;
  FProject := TAtlasYouTrackFlow.ProjectQuery(ARequest.Call.Target) + ' ';
  FEarlier := EarlierName(ARequest, AField);
  if FEarlier <> '' then
  begin
    FNames := TArray<string>.Create(FEarlier);
  end;
  for mName in TArray<string>.Create(AField.Name, AField.LocalName) do
  begin
    if (mName <> '') and not MatchText(mName, FNames) then
    begin
      FNames := FNames + TArray<string>.Create(mName);
    end;
  end;
end;

function TVersionCounting.Accepted: string;
begin
  Result := FEarlier;
  if FNameKnown then
  begin
    Result := FNames[0];
  end;
end;

function TVersionCounting.Ask(const AQuery: string; out ACount: Integer; out AError: TAtlasCiFetchError): Boolean;
var
  mCall: TAtlasTrackerCall;
begin
  ACount := 0;
  mCall := FRequest.Call;
  mCall.TimeoutMs := Min(cCountTimeoutMs, TAtlasYouTrackApi.Rest(FWatch, FRequest.Call.TimeoutMs));
  if mCall.TimeoutMs <= 0 then
  begin
    AError := TAtlasCiFetchError.Timeout;
    Exit(False);
  end;
  Result := FRequest.Count(mCall, FProject + AQuery, ACount, AError);
end;

procedure TVersionCounting.Fail(AError: TAtlasCiFetchError);
begin
  FError := AError;
  FStopped := FStopped or (AError <> TAtlasCiFetchError.Invalid);
end;

function TVersionCounting.Settled(ACount: Integer): Boolean;
begin
  Result := ACount <> cAtlasCountUnknown;
  if not Result and (FError = TAtlasCiFetchError.None) then
  begin
    FError := TAtlasCiFetchError.Timeout;
  end;
end;

function TVersionCounting.CountOpen(const AVersion: string; out AOpen: Integer): Boolean;
var
  mName: string;
  mError: TAtlasCiFetchError;
begin
  AOpen := 0;
  for mName in FNames do
  begin
    Result := Ask(TAtlasYouTrackVersions.OpenText(mName, AVersion), AOpen, mError);
    if Result then
    begin
      FNames := TArray<string>.Create(mName);
      FNameKnown := True;
      Exit;
    end;
    if mError <> TAtlasCiFetchError.Invalid then
    begin
      Fail(mError);
      Exit;
    end;
    if SameText(mName, FEarlier) then
    begin
      FEarlier := '';
    end;
  end;
  Result := False;
  Fail(TAtlasCiFetchError.Invalid);
  // Einmal kann es am Namen der Version liegen; lehnt der Server auch bei der nächsten jeden ab, am Feld.
  FStopped := FRejected and not FNameKnown;
  FRejected := True;
end;

procedure TVersionCounting.ReadPhrases;
var
  mText: string;
  mRest: Integer;
  mError: TAtlasCiFetchError;
begin
  if FPhrasesRead then
  begin
    Exit;
  end;
  FPhrasesRead := True;
  mError := TAtlasCiFetchError.Timeout;
  mRest := Min(cCountTimeoutMs, TAtlasYouTrackApi.Rest(FWatch, FRequest.Call.TimeoutMs));
  if (mRest > 0) and TAtlasYouTrackApi.GetText(FRequest.Call.Transport,
    TAtlasYouTrackApi.LinkTypesUrl(FRequest.Call.Target), mRest, mText, mError) then
  begin
    FPhrases := TAtlasYouTrackParse.ParseLinkPhrases(mText, TAtlasTrackerLinkKind.DependsOn);
  end
  else if FError = TAtlasCiFetchError.None then
  begin
    // Offen und erledigt der übrigen Versionen lassen sich weiter zählen.
    FError := mError;
  end;
end;

function TVersionCounting.CountBlocked(const AVersion: string): Integer;
var
  mBlocked: Integer;
  mError: TAtlasCiFetchError;
begin
  Result := TAtlasTrackerVersionCounts.cUnknown;
  ReadPhrases;
  while FPhrases <> nil do
  begin
    if Ask(TAtlasYouTrackVersions.OpenText(FNames[0], AVersion) + ' {' + FPhrases[0] + '}: (' + Trim(cUnresolved) +
      ')', mBlocked, mError) then
    begin
      FPhrases := Copy(FPhrases, 0, 1);
      if Settled(mBlocked) then
      begin
        Result := mBlocked;
      end;
      Exit;
    end;
    if mError <> TAtlasCiFetchError.Invalid then
    begin
      Fail(mError);
      Exit;
    end;
    FPhrases := Copy(FPhrases, 1, MaxInt);
  end;
end;

procedure TVersionCounting.Count(var AVersion: TAtlasTrackerVersion);
var
  mOpen, mTotal: Integer;
  mError: TAtlasCiFetchError;
begin
  if not CountOpen(AVersion.Name, mOpen) or not Settled(mOpen) then
  begin
    Exit;
  end;
  if not Ask(VersionText(FNames[0], AVersion.Name), mTotal, mError) then
  begin
    Fail(mError);
    Exit;
  end;
  if not Settled(mTotal) then
  begin
    Exit;
  end;
  AVersion.Counts.Open := mOpen;
  // Zwischen den beiden Abfragen kann ein Issue die Version verlassen haben.
  AVersion.Counts.Done := Max(0, mTotal - mOpen);
  AVersion.Counts.Blocked := 0;
  if mOpen > 0 then
  begin
    AVersion.Counts.Blocked := CountBlocked(AVersion.Name);
  end;
end;

/// <summary>Zahlen aller Versionen von ASnapshot holen und den angenommenen Feldnamen merken.</summary>
procedure CountAll(const ARequest: TAtlasTrackerVersionRequest; const AWatch: TStopwatch;
  var ASnapshot: TAtlasTrackerVersionSnapshot);
var
  mCounting: TVersionCounting;
  mIndex: Integer;
begin
  mCounting := TVersionCounting.Create(ARequest, ASnapshot.Field, AWatch);
  try
    for mIndex := 0 to High(ASnapshot.Versions) do
    begin
      if not mCounting.Stopped then
      begin
        mCounting.Count(ASnapshot.Versions[mIndex]);
      end;
    end;
    ASnapshot.Field.Query := mCounting.Accepted;
    ASnapshot.CountsError := mCounting.Error;
  finally
    mCounting.Free;
  end;
end;

/// <summary>Liest Kennung und Titel eines Issues aus AItems, bis AMax erreicht ist; False = genug. Was in AKnown steht,
/// kam schon mit einer früheren Seite. Personen fragt die Abfrage nicht ab, deshalb ohne Server für ihre Bilder.
/// </summary>
function TakeIssues(AItems: TJSONArray; AKnown: TDictionary<string, Boolean>; AIssues: TList<TAtlasTrackerIssue>;
  AMax: Integer): Boolean;
var
  mItem: TJSONValue;
  mIssue: TAtlasTrackerIssue;
begin
  for mItem in AItems do
  begin
    if (AIssues.Count < AMax) and (mItem is TJSONObject) and
      TAtlasYouTrackParse.IssueOf(TJSONObject(mItem), '', mIssue) and AKnown.TryAdd(mIssue.Key, True) then
    begin
      AIssues.Add(mIssue);
    end;
  end;
  Result := AIssues.Count < AMax;
end;

{ TAtlasYouTrackVersions }

class function TAtlasYouTrackVersions.FieldsUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if (ATarget.Server <> '') and (Trim(ATarget.Project) <> '') then
  begin
    Result := ATarget.Url + '/api/admin/projects/' + TTextUris.PercentEncode(Trim(ATarget.Project)) +
      '/customFields?fields=' + TTextUris.PercentEncode(cProjectFields) + '&$top=100';
  end;
end;

class function TAtlasYouTrackVersions.ValueUrl(const ATarget: TAtlasTrackerTarget;
  const AField: TAtlasTrackerVersionField; const AVersion: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidId(AField.BundleId) and
    TAtlasYouTrackJson.ValidId(AVersion) then
  begin
    Result := ATarget.Url + cBundlePath + AField.BundleId + '/values/' + AVersion;
  end;
end;

class function TAtlasYouTrackVersions.Parse(const AJson: string; out AFields: TArray<TAtlasTrackerVersionField>;
  out AValues: TArray<TArray<TAtlasTrackerVersion>>): Boolean;
var
  mItems: TJSONArray;
  mItem: TJSONValue;
  mField: TAtlasTrackerVersionField;
  mValues: TArray<TAtlasTrackerVersion>;
  mCount: Integer;
begin
  AFields := nil;
  AValues := nil;
  mCount := 0;
  mItems := TJsonRead.ParseArray(AJson);
  try
    Result := mItems <> nil;
    if not Result then
    begin
      Exit;
    end;
    SetLength(AFields, mItems.Count);
    SetLength(AValues, mItems.Count);
    for mItem in mItems do
    begin
      if FieldOf(TJsonRead.AsObject(mItem), mField, mValues) then
      begin
        AFields[mCount] := mField;
        AValues[mCount] := mValues;
        Inc(mCount);
      end;
    end;
    SetLength(AFields, mCount);
    SetLength(AValues, mCount);
  finally
    mItems.Free;
  end;
end;

class function TAtlasYouTrackVersions.ReleaseDay(const AUtc, ALocal: TDateTime): TDateTime;
var
  mTime: TDateTime;
begin
  mTime := TimeOf(AUtc);
  if SameTime(mTime, 0) or SameTime(mTime, cNoon) then
  begin
    Exit(DateOf(AUtc));
  end;
  Result := DateOf(ALocal);
end;

class function TAtlasYouTrackVersions.OpenText(const AName, AVersion: string): string;
begin
  Result := VersionText(AName, AVersion) + cUnresolved;
end;

function TAtlasYouTrackVersions.Load(const ARequest: TAtlasTrackerVersionRequest;
  out ASnapshot: TAtlasTrackerVersionSnapshot; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mValues: TArray<TAtlasTrackerVersion>;
  mSearch: string;
  mIndex: Integer;
begin
  ASnapshot := Default(TAtlasTrackerVersionSnapshot);
  ASnapshot.Kind := TAtlasTrackerVersionKind.Version;
  ASnapshot.Setting := ARequest.Setting;
  AError := TAtlasCiFetchError.NotConfigured;
  mWatch := TStopwatch.StartNew;
  Result := (ARequest.Call.Transport <> nil) and ReadField(ARequest, mWatch, ASnapshot.Field, mValues, AError);
  if not Result then
  begin
    Exit;
  end;
  ASnapshot.Versions := TAtlasTrackerVersionPlan.Pending(mValues, ASnapshot.Later);
  ASnapshot.Field.Query := EarlierName(ARequest, ASnapshot.Field);
  if Assigned(ARequest.Count) then
  begin
    CountAll(ARequest, mWatch, ASnapshot);
  end;
  mSearch := ARequest.Call.Target.Url + '/issues?q=' +
    TTextUris.PercentEncode(TAtlasYouTrackFlow.ProjectQuery(ARequest.Call.Target) + ' ');
  for mIndex := 0 to High(ASnapshot.Versions) do
  begin
    ASnapshot.Versions[mIndex].Page := mSearch +
      TTextUris.PercentEncode(OpenQuery(ASnapshot.Field, ASnapshot.Versions[mIndex]));
  end;
end;

function TAtlasYouTrackVersions.OpenQuery(const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): string;
begin
  Result := OpenText(QueryName(AField), AVersion.Name);
end;

function TAtlasYouTrackVersions.OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mProject, mBase: string;
  mIssues: TList<TAtlasTrackerIssue>;
  mKnown: TDictionary<string, Boolean>;
begin
  AIssues := nil;
  mProject := TAtlasYouTrackFlow.ProjectQuery(ACall.Target);
  if (ACall.Transport = nil) or (ACall.Target.Server = '') or (mProject = '') then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  mBase := ACall.Target.Url + '/api/issues?query=' +
    TTextUris.PercentEncode(mProject + ' ' + OpenQuery(AField, AVersion)) + '&fields=' +
    TTextUris.PercentEncode('idReadable,summary') + '&$skip=';
  mKnown := nil;
  mIssues := TList<TAtlasTrackerIssue>.Create;
  try
    mKnown := TDictionary<string, Boolean>.Create;
    Result := TAtlasIssuePages.Read(ACall, TStopwatch.StartNew, MaxInt,
      function(APage: Integer): string
      begin
        Result := mBase + IntToStr(APage * (TAtlasIssuePages.cPageSize - cPageOverlap)) + '&$top=' +
          IntToStr(TAtlasIssuePages.cPageSize);
      end,
      function(AItems: TJSONArray): Boolean
      begin
        Result := TakeIssues(AItems, mKnown, mIssues, AMax);
      end, AError);
    if Result then
    begin
      AIssues := mIssues.ToArray;
    end;
  finally
    mKnown.Free;
    mIssues.Free;
  end;
end;

function TAtlasYouTrackVersions.MoveOf(const AField: TAtlasTrackerVersionField; const AFrom,
  ATo: TAtlasTrackerVersion; const AKeys: TArray<string>): TAtlasTrackerVersionMove;
var
  mName: string;
begin
  Result := Default(TAtlasTrackerVersionMove);
  Result.Keys := Copy(AKeys);
  mName := QueryName(AField);
  Result.Command := TAtlasYouTrackBodies.FieldQuery(mName, ATo.Name);
  if AField.Multi then
  begin
    Result.Command := 'add ' + Result.Command + ' remove ' + TAtlasYouTrackBodies.FieldQuery(mName, AFrom.Name);
  end;
end;

function TAtlasYouTrackVersions.MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
var
  mUrl: string;
  mSend: IAtlasCiSend;
begin
  mUrl := ValueUrl(ACall.Target, AField, AVersion.Id);
  if (mUrl = '') or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  Result := TAtlasYouTrackApi.PostJson(mSend, mUrl + '?fields=id,released', '{"released":true}', ACall.TimeoutMs);
end;

end.
