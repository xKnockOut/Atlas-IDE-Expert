/// <summary>Tests der Versionen aus YouTrack: Versionsfeld lesen, zählen, offene Issues, Befehl und Markieren, gegen
/// einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackVersions.Tests;

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  /// <summary>Zählbaustein mit festen Antworten je Abfrage; eine unbekannte Abfrage lehnt er ab wie der Server.
  /// </summary>
  TVersionCounter = class
  private
    FCounts: TDictionary<string, Integer>;
    FErrors: TDictionary<string, TAtlasCiFetchError>;
  public
    /// <summary>Gestellte Abfragen in ihrer Reihenfolge.</summary>
    Queries: TArray<string>;
    /// <summary>Längste Zeitgrenze eines Aufrufs.</summary>
    Longest: Integer;
    /// <summary>Zähler ohne Antworten.</summary>
    constructor Create;
    /// <summary>Gibt die Tabellen frei.</summary>
    destructor Destroy; override;
    /// <summary>ACount Treffer für AQuery.</summary>
    procedure Answer(const AQuery: string; ACount: Integer);
    /// <summary>AQuery scheitert mit AError.</summary>
    procedure Fail(const AQuery: string; AError: TAtlasCiFetchError);
    /// <summary>Baustein über diesen Zähler.</summary>
    function Block: TAtlasTrackerVersionCount;
  end;

  /// <summary>Tests von TAtlasYouTrackVersions.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackVersionsTests = class
  private
    FCounter: TVersionCounter;
    /// <summary>Zeitgrenze von Load.</summary>
    FTimeoutMs: Integer;
    /// <summary>Eine Version für das Feld im Projekt: Id, Name und weitere Angaben AMore (JSON).</summary>
    class function ValueJson(const AId, AName, AMore: string): string; static;
    /// <summary>Antwort der Projektfelder: „Fix versions“/„Beheben in“ (version[*]) mit den Werten AValues.</summary>
    class function FieldsJson(const AValues: string): string; static;
    /// <summary>v2.2.0 (nächste) und v2.3.0 ohne Datum.</summary>
    class function TwoVersions: string; static;
    /// <summary>Abfrage im Projekt ATL über den Feldnamen AName mit ARest.</summary>
    class function Query(const AName, ARest: string): string; static;
    /// <summary>Feld „Fix versions“ mit Versionssatz 71-3; AMulti: mehrere Versionen je Issue.</summary>
    class function FixField(AMulti: Boolean): TAtlasTrackerVersionField; static;
    /// <summary>Version mit Id und Name.</summary>
    class function Version(const AId, AName: string): TAtlasTrackerVersion; static;
    /// <summary>Zahlen als „offen/erledigt/blockiert“.</summary>
    class function CountsOf(const AVersion: TAtlasTrackerVersion): string; static;
    /// <summary>Lädt mit den Projektfeldern AFields; die Linktypen antworten mit ALinkTypes ('' = 404).</summary>
    function Load(const AFields, ALinkTypes, AKnownQuery: string; AWithCount: Boolean;
      out ASnapshot: TAtlasTrackerVersionSnapshot; out AError: TAtlasCiFetchError; out ACalls: string): Boolean;
    /// <summary>Lädt wie Load mit Zähler und den Linktypen aus der Beispieldatei; es muss gelingen.</summary>
    function Counted(const AValues: string): TAtlasTrackerVersionSnapshot;
  public
    /// <summary>Zähler ohne Antworten, 30 Sekunden Zeit.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Zähler freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Adressen der Felder und eines Werts; '' ohne Projekt bzw. bei fremden Zeichen in einer Id.</summary>
    [Test]
    procedure Addresses;
    /// <summary>Nur Felder vom Typ Version, mit übersetztem Namen, Versionssatz und der Angabe, ob mehrere
    /// Versionen möglich sind.</summary>
    [Test]
    procedure ReadsVersionFieldsOnly;
    /// <summary>Datum als Tag in UTC, veröffentlicht, archiviert und Platz; ohne Datum 0, fremde Ids entfallen.
    /// </summary>
    [Test]
    procedure ReadsValues;
    /// <summary>Tag eines Zeitpunkts: Mitternacht und Mittag UTC sind reine Datumsangaben, sonst zählt die Ortszeit.
    /// </summary>
    [Test]
    procedure ReleaseDayOfATime;
    /// <summary>Kein JSON-Array: False.</summary>
    [Test]
    procedure BrokenAnswerIsNoFieldList;
    /// <summary>Abfrage mit geschweiften Klammern, wo YouTrack sie braucht; Zeichen der Suchsprache im Namen der
    /// Version werden nicht zur Abfrage.</summary>
    [Test]
    [TestCase('schlicht', 'v2.2.0,{Fix versions}: v2.2.0 #Unresolved')]
    [TestCase('Leerzeichen', '2.2 Beta,{Fix versions}: {2.2 Beta} #Unresolved')]
    [TestCase('Klammern', '2.2 {x} (a),{Fix versions}: {2.2 x (a)} #Unresolved')]
    [TestCase('Minus am Anfang', '-dev,{Fix versions}: {-dev} #Unresolved')]
    [TestCase('Bereich', '1..2,{Fix versions}: {1..2} #Unresolved')]
    procedure OpenTextIsAQuery(const AVersion, AExpected: string);
    /// <summary>Drei Zählungen je Version, wörtlich; erledigt = gesamt − offen.</summary>
    [Test]
    procedure CountsOpenDoneAndBlocked;
    /// <summary>Zwischen zwei Zählungen erledigt: erledigt wird nie negativ.</summary>
    [Test]
    procedure DoneIsNeverNegative;
    /// <summary>Ohne offene Issues keine Frage nach blockierten und nach den Linktypen.</summary>
    [Test]
    procedure NothingOpenAsksNoFurther;
    /// <summary>Lehnt der Server den Namen des Felds ab, gilt der übersetzte, und nur noch dieser.</summary>
    [Test]
    procedure RejectedNameFallsBackToLocalName;
    /// <summary>Der zuletzt angenommene Name kommt zuerst; ein Name eines anderen Felds zählt nicht.</summary>
    [Test]
    procedure KnownQueryComesFirst;
    /// <summary>Kommt keine Zählung an oder fehlt der Zählbaustein, bleibt der gemerkte Name für Seite und Befehle;
    /// lehnt der Server ihn ab, nicht.</summary>
    [Test]
    procedure KnownQueryStaysWithoutCounts;
    /// <summary>Beide Namen abgelehnt: Versionen ohne Zahlen, geladen ist trotzdem.</summary>
    [Test]
    procedure RejectedNamesLeaveCountsUnknown;
    /// <summary>Nur der Name einer Version wird abgelehnt: Die übrigen behalten ihre Zahlen.</summary>
    [Test]
    procedure RejectedVersionLeavesOthers;
    /// <summary>Auch als erste: Abgelehnt sein kann der Name der Version statt des Felds.</summary>
    [Test]
    procedure RejectedFirstVersionLeavesOthers;
    /// <summary>Die erste Beschriftung des Linktyps abgelehnt: die zweite gilt, auch für weitere Versionen.</summary>
    [Test]
    procedure SecondPhraseCounts;
    /// <summary>Alle Beschriftungen abgelehnt oder kein passender Linktyp: blockiert unbekannt, nicht 0.</summary>
    [Test]
    procedure WithoutPhraseBlockedIsUnknown;
    /// <summary>Linktypen nicht lesbar: nur „blockiert“ ist unbekannt, und der Grund steht im Stand.</summary>
    [Test]
    procedure UnreadableLinkTypesNameTheReason;
    /// <summary>Zeitgrenze mitten im Zählen: frühere Zahlen bleiben, spätere sind unbekannt.</summary>
    [Test]
    procedure TimeoutKeepsEarlierCounts;
    /// <summary>Zählt der Tracker noch, fehlen nur diese Zahlen: Die übrigen Versionen werden trotzdem gezählt.
    /// </summary>
    [Test]
    procedure StillCountingLeavesOnlyThatUnknown;
    /// <summary>Zählt der Tracker noch, welche offenen blockiert sind, bleiben offen und erledigt.</summary>
    [Test]
    procedure StillCountingBlockedKeepsTheRest;
    /// <summary>Ist die Zeit schon mit der Liste verbraucht, wird nichts mehr gezählt.</summary>
    [Test]
    procedure NoTimeLeftAsksNothing;
    /// <summary>Ohne Zählbaustein die Versionen ohne Zahlen, mit genau einer Anfrage.</summary>
    [Test]
    procedure WithoutCounterOnlyTheList;
    /// <summary>Seite einer Version: die Suche nach ihren offenen Issues, mit dem Namen, den der Server annimmt.
    /// </summary>
    [Test]
    procedure PageIsTheSearch;
    /// <summary>Kein Versionsfeld: NotFound. Unbekanntes oder verborgenes Projekt und fehlendes Recht: Unauthorized,
    /// ohne Projekt NotConfigured.</summary>
    [Test]
    procedure LoadErrors;
    /// <summary>Liefert YouTrack nur seine Vorgabe von 42 Werten, kommen alle aus dem Versionssatz.</summary>
    [Test]
    procedure CutListIsReadFromTheBundle;
    /// <summary>Offene Issues seitenweise, höchstens so viele wie verlangt.</summary>
    [Test]
    procedure OpenIssuesByPages;
    /// <summary>Mehrere Versionen je Issue: nur die alte gegen die neue; sonst der Wert selbst.</summary>
    [Test]
    procedure MoveCommands;
    /// <summary>Markieren: ein POST auf den Wert im Versionssatz.</summary>
    [Test]
    procedure MarkReleasedOnce;
    /// <summary>403 kommt mit Status und Text des Servers; ohne Versionssatz oder Schreibweg geht nichts hinaus.
    /// </summary>
    [Test]
    procedure MarkReleasedRefused;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Math,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackVersions,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Tests.TrackerPages,
  Atlas.IDE.Tracker.Issues.Contract;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://tracker.example';
  /// <summary>Felder eines Werts, kodiert.</summary>
  cValueFields = 'id%2Cname%2CreleaseDate%2Creleased%2Carchived%2Cordinal';
  /// <summary>Werte eines Versionssatzes; dahinter stehen der erste Platz und cTop.</summary>
  cBundleUrl = cServer + '/api/admin/customFieldSettings/bundles/version/71-3/values?fields=' + cValueFields +
    '&$skip=';
  /// <summary>Größe einer Seite.</summary>
  cTop = '&$top=100';
  /// <summary>20.11.2026 23:00 UTC und 12.12.2026 12:00 UTC in Millisekunden.</summary>
  cNovember = '1795215600000';
  cDecember = '1797076800000';
  /// <summary>Zusatz „blockiert“ mit der englischen Beschriftung.</summary>
  cDepends = ' {depends on}: (#Unresolved)';
  /// <summary>Linktypen mit übersetzter Beschriftung.</summary>
  cGermanTypes = '[{"id":"80-1","name":"Depend","sourceToTarget":"is required for","targetToSource":"depends on",' +
    '"localizedSourceToTarget":"ist erforderlich für","localizedTargetToSource":"ist abhängig von"}]';

/// <summary>Aufruf beim Projekt AProject über ATransport.</summary>
function CallOf(const ATransport: IAtlasCiTransport; const AProject: string): TAtlasTrackerCall;
begin
  Result := TTrackerPages.CallOf(ATransport, 'youtrack', cServer, AProject);
end;

/// <summary>Adresse der Projektfelder wie im Programm.</summary>
function FieldsUrl: string;
begin
  Result := TAtlasYouTrackVersions.FieldsUrl(CallOf(nil, 'ATL').Target);
end;

{ TVersionCounter }

constructor TVersionCounter.Create;
begin
  inherited Create;
  FCounts := TDictionary<string, Integer>.Create;
  FErrors := TDictionary<string, TAtlasCiFetchError>.Create;
end;

destructor TVersionCounter.Destroy;
begin
  FErrors.Free;
  FCounts.Free;
  inherited Destroy;
end;

procedure TVersionCounter.Answer(const AQuery: string; ACount: Integer);
begin
  FCounts.AddOrSetValue(AQuery, ACount);
end;

procedure TVersionCounter.Fail(const AQuery: string; AError: TAtlasCiFetchError);
begin
  FErrors.AddOrSetValue(AQuery, AError);
end;

function TVersionCounter.Block: TAtlasTrackerVersionCount;
begin
  Result :=
    function(const ACall: TAtlasTrackerCall; const AQuery: string; out ACount: Integer;
      out AError: TAtlasCiFetchError): Boolean
    begin
      Queries := Queries + [AQuery];
      Longest := Max(Longest, ACall.TimeoutMs);
      AError := TAtlasCiFetchError.None;
      Result := FCounts.TryGetValue(AQuery, ACount);
      if not Result and not FErrors.TryGetValue(AQuery, AError) then
      begin
        AError := TAtlasCiFetchError.Invalid;
      end;
    end;
end;

{ TAtlasYouTrackVersionsTests }

procedure TAtlasYouTrackVersionsTests.SetUp;
begin
  FCounter := TVersionCounter.Create;
  FTimeoutMs := 30000;
end;

procedure TAtlasYouTrackVersionsTests.TearDown;
begin
  FreeAndNil(FCounter);
end;

class function TAtlasYouTrackVersionsTests.ValueJson(const AId, AName, AMore: string): string;
begin
  Result := '{"id":"' + AId + '","name":"' + AName + '",' + AMore + '}';
end;

class function TAtlasYouTrackVersionsTests.FieldsJson(const AValues: string): string;
begin
  Result := '[{"id":"92-1","field":{"name":"State","localizedName":null,"fieldType":{"id":"state[1]"}},' +
    '"bundle":{"id":"69-1","values":[{"id":"69-2","name":"Open"}]}},' +
    '{"id":"92-5","field":{"name":"Fix versions","localizedName":"Beheben in","fieldType":{"id":"version[*]"}},' +
    '"bundle":{"id":"71-3","values":[' + AValues + ']}}]';
end;

class function TAtlasYouTrackVersionsTests.TwoVersions: string;
begin
  Result := ValueJson('72-2', 'v2.3.0', '"releaseDate":null,"released":false,"archived":false,"ordinal":2') + ',' +
    ValueJson('72-1', 'v2.2.0', '"releaseDate":' + cNovember + ',"released":false,"archived":false,"ordinal":1');
end;

class function TAtlasYouTrackVersionsTests.Query(const AName, ARest: string): string;
begin
  Result := 'project: ATL ' + AName + ': ' + ARest;
end;

class function TAtlasYouTrackVersionsTests.FixField(AMulti: Boolean): TAtlasTrackerVersionField;
begin
  Result := Default(TAtlasTrackerVersionField);
  Result.Id := '92-5';
  Result.Name := 'Fix versions';
  Result.LocalName := 'Beheben in';
  Result.BundleId := '71-3';
  Result.Multi := AMulti;
end;

class function TAtlasYouTrackVersionsTests.Version(const AId, AName: string): TAtlasTrackerVersion;
begin
  Result := Default(TAtlasTrackerVersion);
  Result.Id := AId;
  Result.Name := AName;
end;

class function TAtlasYouTrackVersionsTests.CountsOf(const AVersion: TAtlasTrackerVersion): string;
begin
  Result := Format('%d/%d/%d', [AVersion.Counts.Open, AVersion.Counts.Done, AVersion.Counts.Blocked]);
end;

function TAtlasYouTrackVersionsTests.Load(const AFields, ALinkTypes, AKnownQuery: string; AWithCount: Boolean;
  out ASnapshot: TAtlasTrackerVersionSnapshot; out AError: TAtlasCiFetchError; out ACalls: string): Boolean;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mAccess: IAtlasTrackerVersions;
  mRequest: TAtlasTrackerVersionRequest;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(FieldsUrl, AFields);
  if ALinkTypes <> '' then
  begin
    mPages.Answer(TAtlasYouTrackApi.LinkTypesUrl(CallOf(nil, 'ATL').Target), ALinkTypes);
  end;
  mRequest := Default(TAtlasTrackerVersionRequest);
  mRequest.Call := CallOf(mTransport, 'ATL');
  mRequest.Call.TimeoutMs := FTimeoutMs;
  mRequest.KnownQuery := AKnownQuery;
  if AWithCount then
  begin
    mRequest.Count := FCounter.Block();
  end;
  mAccess := TAtlasYouTrackVersions.Create;
  Result := mAccess.Load(mRequest, ASnapshot, AError);
  ACalls := mPages.Calls;
end;

function TAtlasYouTrackVersionsTests.Counted(const AValues: string): TAtlasTrackerVersionSnapshot;
var
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  Assert.IsTrue(Load(FieldsJson(AValues), Fixture('YouTrack', 'issue-link-types.json'), '', True, Result, mError,
    mCalls));
end;

procedure TAtlasYouTrackVersionsTests.Addresses;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := CallOf(nil, 'ATL').Target;
  Assert.AreEqual(cServer + '/api/admin/projects/ATL/customFields?fields=' +
    'id%2Cfield%28name%2ClocalizedName%2CfieldType%28id%29%29%2Cbundle%28id%2Cvalues%28' + cValueFields +
    '%29%29&$top=100', TAtlasYouTrackVersions.FieldsUrl(mTarget));
  Assert.AreEqual('', TAtlasYouTrackVersions.FieldsUrl(CallOf(nil, '').Target));
  Assert.AreEqual(cServer + '/api/admin/customFieldSettings/bundles/version/71-3/values/72-1',
    TAtlasYouTrackVersions.ValueUrl(mTarget, FixField(True), '72-1'));
  Assert.AreEqual('', TAtlasYouTrackVersions.ValueUrl(mTarget, FixField(True), '72/1'));
  Assert.AreEqual('', TAtlasYouTrackVersions.ValueUrl(mTarget, Default(TAtlasTrackerVersionField), '72-1'));
end;

procedure TAtlasYouTrackVersionsTests.ReadsVersionFieldsOnly;
var
  mFields: TArray<TAtlasTrackerVersionField>;
  mValues: TArray<TArray<TAtlasTrackerVersion>>;
begin
  Assert.IsTrue(TAtlasYouTrackVersions.Parse('[{"id":"92-1","field":{"name":"State","fieldType":{"id":"state[1]"}}},' +
    '{"id":"92-5","field":{"name":"Fix versions","localizedName":"Beheben in","fieldType":{"id":"version[*]"}},' +
    '"bundle":{"id":"71-3","values":[]}},' +
    '{"id":"92-6","field":{"name":"Affected","localizedName":null,"fieldType":{"id":"version[1]"}},' +
    '"bundle":{"id":"71/4"}},{"id":"92-7","field":null}]', mFields, mValues));
  Assert.AreEqual(2, Integer(Length(mFields)));
  Assert.AreEqual(2, Integer(Length(mValues)));
  Assert.AreEqual('92-5 Fix versions Beheben in 71-3', mFields[0].Id + ' ' + mFields[0].Name + ' ' +
    mFields[0].LocalName + ' ' + mFields[0].BundleId);
  Assert.IsTrue(mFields[0].Multi);
  Assert.AreEqual('Affected', mFields[1].Caption);
  Assert.IsFalse(mFields[1].Multi);
  Assert.AreEqual('', mFields[1].BundleId, 'Id mit Schrägstrich');
end;

procedure TAtlasYouTrackVersionsTests.ReadsValues;
var
  mFields: TArray<TAtlasTrackerVersionField>;
  mValues: TArray<TArray<TAtlasTrackerVersion>>;
begin
  Assert.IsTrue(TAtlasYouTrackVersions.Parse(FieldsJson(TwoVersions + ',' +
    ValueJson('72-3', 'v2.1.0', '"releaseDate":' + cDecember + ',"released":true,"archived":true,"ordinal":0') +
    ',{"id":"72/4","name":"fremd"},{"id":"72-5","name":""},{"name":"ohne Id"}'), mFields, mValues));
  Assert.AreEqual(3, Integer(Length(mValues[0])));
  Assert.AreEqual('v2.3.0', mValues[0][0].Name);
  Assert.AreEqual(Double(0), Double(mValues[0][0].ReleaseDate), 0);
  Assert.AreEqual(2, mValues[0][0].Ordinal);
  Assert.AreEqual(Double(DateOf(TTimeZone.Local.ToLocalTime(EncodeDate(2026, 11, 20) + EncodeTime(23, 0, 0, 0)))),
    Double(mValues[0][1].ReleaseDate), 0, '23:00 UTC');
  Assert.IsFalse(mValues[0][1].Released or mValues[0][1].Archived);
  Assert.AreEqual(Double(EncodeDate(2026, 12, 12)), Double(mValues[0][2].ReleaseDate), 0);
  Assert.IsTrue(mValues[0][2].Released and mValues[0][2].Archived);
  Assert.IsFalse(mValues[0][1].Counts.Known, 'noch nicht gezählt');
end;

procedure TAtlasYouTrackVersionsTests.ReleaseDayOfATime;
var
  mDay: TDateTime;
begin
  mDay := EncodeDate(2026, 11, 20);
  Assert.AreEqual(Double(mDay), Double(TAtlasYouTrackVersions.ReleaseDay(mDay, IncHour(mDay, -5))), 0, 'Mitternacht');
  Assert.AreEqual(Double(mDay), Double(TAtlasYouTrackVersions.ReleaseDay(IncHour(mDay, 12), IncHour(mDay, 25))), 0,
    'Mittag');
  Assert.AreEqual(Double(mDay), Double(TAtlasYouTrackVersions.ReleaseDay(IncHour(mDay, -1), mDay)), 0,
    'Mitternacht in Ortszeit');
  Assert.AreEqual(Double(mDay), Double(TAtlasYouTrackVersions.ReleaseDay(IncHour(mDay, 13), IncHour(mDay, 14))), 0,
    'am Tag');
end;

procedure TAtlasYouTrackVersionsTests.BrokenAnswerIsNoFieldList;
var
  mFields: TArray<TAtlasTrackerVersionField>;
  mValues: TArray<TArray<TAtlasTrackerVersion>>;
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  Assert.IsFalse(TAtlasYouTrackVersions.Parse('<html>', mFields, mValues));
  Assert.IsFalse(TAtlasYouTrackVersions.Parse('{"error":"x"}', mFields, mValues));
  Assert.IsFalse(Load('<html>', '', '', True, mSnapshot, mError, mCalls));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
end;

procedure TAtlasYouTrackVersionsTests.OpenTextIsAQuery(const AVersion, AExpected: string);
begin
  Assert.AreEqual(AExpected, TAtlasYouTrackVersions.OpenText('Fix versions', AVersion));
end;

procedure TAtlasYouTrackVersionsTests.CountsOpenDoneAndBlocked;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved'), 4);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0'), 45);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved') + cDepends, 1);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0 #Unresolved'), 57);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0'), 57);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0 #Unresolved') + cDepends, 0);
  mSnapshot := Counted(TwoVersions);
  Assert.AreEqual(Ord(TAtlasTrackerVersionKind.Version), Ord(mSnapshot.Kind));
  Assert.AreEqual(2, Integer(Length(mSnapshot.Versions)));
  Assert.AreEqual('v2.2.0 4/41/1', mSnapshot.Versions[0].Name + ' ' + CountsOf(mSnapshot.Versions[0]));
  Assert.AreEqual('v2.3.0 57/0/0', mSnapshot.Versions[1].Name + ' ' + CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mSnapshot.CountsError));
  Assert.AreEqual('Fix versions', mSnapshot.Field.Query);
  Assert.AreEqual(6, Integer(Length(FCounter.Queries)));
  Assert.AreEqual(10000, FCounter.Longest, 'je Zählung höchstens 10 s');
end;

procedure TAtlasYouTrackVersionsTests.DoneIsNeverNegative;
begin
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved'), 4);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0'), 3);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved') + cDepends, 0);
  Assert.AreEqual('4/0/0', CountsOf(Counted(ValueJson('72-1', 'v2.2.0', '"ordinal":1')).Versions[0]));
end;

procedure TAtlasYouTrackVersionsTests.NothingOpenAsksNoFurther;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved'), 0);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0'), 12);
  Assert.IsTrue(Load(FieldsJson(ValueJson('72-1', 'v2.2.0', '"ordinal":1')), cGermanTypes, '', True, mSnapshot,
    mError, mCalls));
  Assert.AreEqual('0/12/0', CountsOf(mSnapshot.Versions[0]));
  Assert.AreEqual(2, Integer(Length(FCounter.Queries)));
  Assert.AreEqual(FieldsUrl, mCalls);
end;

procedure TAtlasYouTrackVersionsTests.RejectedNameFallsBackToLocalName;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  FCounter.Answer(Query('{Beheben in}', 'v2.2.0 #Unresolved'), 0);
  FCounter.Answer(Query('{Beheben in}', 'v2.2.0'), 2);
  FCounter.Answer(Query('{Beheben in}', 'v2.3.0 #Unresolved'), 0);
  FCounter.Answer(Query('{Beheben in}', 'v2.3.0'), 5);
  mSnapshot := Counted(TwoVersions);
  Assert.AreEqual('Beheben in', mSnapshot.Field.Query);
  Assert.AreEqual('0/2/0 0/5/0', CountsOf(mSnapshot.Versions[0]) + ' ' + CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual(5, Integer(Length(FCounter.Queries)), 'nur einmal der abgelehnte Name');
end;

procedure TAtlasYouTrackVersionsTests.KnownQueryComesFirst;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  FCounter.Answer(Query('{Beheben in}', 'v2.2.0 #Unresolved'), 0);
  FCounter.Answer(Query('{Beheben in}', 'v2.2.0'), 2);
  Assert.IsTrue(Load(FieldsJson(ValueJson('72-1', 'v2.2.0', '"ordinal":1')), '', 'Beheben in', True, mSnapshot, mError,
    mCalls));
  Assert.AreEqual(Query('{Beheben in}', 'v2.2.0 #Unresolved'), FCounter.Queries[0]);
  FCounter.Queries := nil;
  Assert.IsTrue(Load(FieldsJson(ValueJson('72-1', 'v2.2.0', '"ordinal":1')), '', 'Release', True, mSnapshot, mError,
    mCalls));
  Assert.AreEqual(Query('{Fix versions}', 'v2.2.0 #Unresolved'), FCounter.Queries[0]);
end;

procedure TAtlasYouTrackVersionsTests.KnownQueryStaysWithoutCounts;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mFields, mCalls: string;
begin
  mFields := FieldsJson(ValueJson('72-1', 'v2.2.0', '"ordinal":1'));
  FCounter.Fail(Query('{Beheben in}', 'v2.2.0 #Unresolved'), TAtlasCiFetchError.Timeout);
  Assert.IsTrue(Load(mFields, '', ' Beheben in ', True, mSnapshot, mError, mCalls));
  Assert.AreEqual('Beheben in', mSnapshot.Field.Query);
  Assert.IsTrue(mSnapshot.Versions[0].Page.Contains('Beheben%20in'), mSnapshot.Versions[0].Page);
  Assert.IsTrue(Load(mFields, '', 'Beheben in', False, mSnapshot, mError, mCalls));
  Assert.AreEqual('Beheben in', mSnapshot.Field.Query, 'ohne Zählbaustein');
  Assert.IsTrue(mSnapshot.Versions[0].Page.Contains('Beheben%20in'), mSnapshot.Versions[0].Page);
  Assert.IsTrue(Load(mFields, '', 'Release', False, mSnapshot, mError, mCalls));
  Assert.AreEqual('', mSnapshot.Field.Query, 'Name eines anderen Felds');
  // Abgelehnt, und der nächste Name kommt nicht mehr an: keinen der beiden merken.
  FCounter.Fail(Query('{Beheben in}', 'v2.2.0 #Unresolved'), TAtlasCiFetchError.Invalid);
  FCounter.Fail(Query('{Fix versions}', 'v2.2.0 #Unresolved'), TAtlasCiFetchError.Timeout);
  Assert.IsTrue(Load(mFields, '', 'Beheben in', True, mSnapshot, mError, mCalls));
  Assert.AreEqual('', mSnapshot.Field.Query, 'abgelehnt');
end;

procedure TAtlasYouTrackVersionsTests.RejectedNamesLeaveCountsUnknown;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := Counted(TwoVersions + ',' + ValueJson('72-3', 'v2.4.0', '"ordinal":3'));
  Assert.AreEqual(3, Integer(Length(mSnapshot.Versions)));
  Assert.IsFalse(mSnapshot.Versions[0].Counts.Known or mSnapshot.Versions[1].Counts.Known);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mSnapshot.CountsError));
  Assert.AreEqual('', mSnapshot.Field.Query);
  Assert.AreEqual(4, Integer(Length(FCounter.Queries)), 'je Name einmal, für zwei Versionen');
end;

procedure TAtlasYouTrackVersionsTests.RejectedVersionLeavesOthers;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  FCounter.Answer(Query('{Fix versions}', 'v1 #Unresolved'), 0);
  FCounter.Answer(Query('{Fix versions}', 'v1'), 1);
  FCounter.Answer(Query('{Fix versions}', 'v3 #Unresolved'), 0);
  FCounter.Answer(Query('{Fix versions}', 'v3'), 3);
  mSnapshot := Counted(ValueJson('72-1', 'v1', '"ordinal":1') + ',' + ValueJson('72-2', 'v2', '"ordinal":2') + ',' +
    ValueJson('72-3', 'v3', '"ordinal":3'));
  Assert.AreEqual('0/1/0', CountsOf(mSnapshot.Versions[0]));
  Assert.IsFalse(mSnapshot.Versions[1].Counts.Known);
  Assert.AreEqual('0/3/0', CountsOf(mSnapshot.Versions[2]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mSnapshot.CountsError));
end;

procedure TAtlasYouTrackVersionsTests.RejectedFirstVersionLeavesOthers;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  FCounter.Answer(Query('{Beheben in}', 'v2 #Unresolved'), 0);
  FCounter.Answer(Query('{Beheben in}', 'v2'), 2);
  FCounter.Answer(Query('{Beheben in}', 'v3 #Unresolved'), 0);
  FCounter.Answer(Query('{Beheben in}', 'v3'), 3);
  mSnapshot := Counted(ValueJson('72-1', 'v1', '"ordinal":1') + ',' + ValueJson('72-2', 'v2', '"ordinal":2') + ',' +
    ValueJson('72-3', 'v3', '"ordinal":3'));
  Assert.IsFalse(mSnapshot.Versions[0].Counts.Known);
  Assert.AreEqual('0/2/0', CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual('0/3/0', CountsOf(mSnapshot.Versions[2]));
  Assert.AreEqual('Beheben in', mSnapshot.Field.Query);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mSnapshot.CountsError));
end;

procedure TAtlasYouTrackVersionsTests.UnreadableLinkTypesNameTheReason;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved'), 4);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0'), 6);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0 #Unresolved'), 5);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0'), 5);
  Assert.IsTrue(Load(FieldsJson(TwoVersions), '', '', True, mSnapshot, mError, mCalls));
  Assert.AreEqual('4/2/-1 5/0/-1', CountsOf(mSnapshot.Versions[0]) + ' ' + CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotFound), Ord(mSnapshot.CountsError));
end;

procedure TAtlasYouTrackVersionsTests.SecondPhraseCounts;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved'), 4);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0'), 4);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved') + cDepends, 2);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0 #Unresolved'), 5);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0'), 5);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0 #Unresolved') + cDepends, 3);
  Assert.IsTrue(Load(FieldsJson(TwoVersions), cGermanTypes, '', True, mSnapshot, mError, mCalls));
  Assert.AreEqual('4/0/2 5/0/3', CountsOf(mSnapshot.Versions[0]) + ' ' + CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual(Query('{Fix versions}', 'v2.2.0 #Unresolved') + ' {ist abhängig von}: (#Unresolved)',
    FCounter.Queries[2]);
  Assert.AreEqual(7, Integer(Length(FCounter.Queries)), 'die abgelehnte nur einmal');
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mSnapshot.CountsError));
end;

procedure TAtlasYouTrackVersionsTests.WithoutPhraseBlockedIsUnknown;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0 #Unresolved'), 4);
  FCounter.Answer(Query('{Fix versions}', 'v2.2.0'), 6);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0 #Unresolved'), 5);
  FCounter.Answer(Query('{Fix versions}', 'v2.3.0'), 5);
  Assert.IsTrue(Load(FieldsJson(TwoVersions), cGermanTypes, '', True, mSnapshot, mError, mCalls));
  Assert.AreEqual('4/2/-1 5/0/-1', CountsOf(mSnapshot.Versions[0]) + ' ' + CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual(6, Integer(Length(FCounter.Queries)), 'abgelehnte Beschriftungen kein zweites Mal');
  // Linktypen nicht lesbar (404): ebenso unbekannt, ohne weitere Zählung und nur einmal gefragt.
  FCounter.Queries := nil;
  Assert.IsTrue(Load(FieldsJson(TwoVersions), '', '', True, mSnapshot, mError, mCalls));
  Assert.AreEqual('4/2/-1 5/0/-1', CountsOf(mSnapshot.Versions[0]) + ' ' + CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual(4, Integer(Length(FCounter.Queries)));
  Assert.AreEqual(FieldsUrl + ' | ' + TAtlasYouTrackApi.LinkTypesUrl(CallOf(nil, 'ATL').Target), mCalls);
end;

procedure TAtlasYouTrackVersionsTests.TimeoutKeepsEarlierCounts;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  FCounter.Answer(Query('{Fix versions}', 'v1 #Unresolved'), 0);
  FCounter.Answer(Query('{Fix versions}', 'v1'), 1);
  FCounter.Answer(Query('{Fix versions}', 'v2 #Unresolved'), 2);
  FCounter.Fail(Query('{Fix versions}', 'v2'), TAtlasCiFetchError.Timeout);
  mSnapshot := Counted(ValueJson('72-1', 'v1', '"ordinal":1') + ',' + ValueJson('72-2', 'v2', '"ordinal":2') + ',' +
    ValueJson('72-3', 'v3', '"ordinal":3'));
  Assert.AreEqual('0/1/0', CountsOf(mSnapshot.Versions[0]));
  Assert.AreEqual('-1/-1/-1', CountsOf(mSnapshot.Versions[1]), 'nur offen bekannt reicht nicht');
  Assert.AreEqual('-1/-1/-1', CountsOf(mSnapshot.Versions[2]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Timeout), Ord(mSnapshot.CountsError));
  Assert.AreEqual(4, Integer(Length(FCounter.Queries)), 'danach keine weitere Zählung');
end;

procedure TAtlasYouTrackVersionsTests.StillCountingLeavesOnlyThatUnknown;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  FCounter.Answer(Query('{Fix versions}', 'v1 #Unresolved'), cAtlasCountUnknown);
  FCounter.Answer(Query('{Fix versions}', 'v2 #Unresolved'), 0);
  FCounter.Answer(Query('{Fix versions}', 'v2'), cAtlasCountUnknown);
  FCounter.Answer(Query('{Fix versions}', 'v3 #Unresolved'), 0);
  FCounter.Answer(Query('{Fix versions}', 'v3'), 7);
  mSnapshot := Counted(ValueJson('72-1', 'v1', '"ordinal":1') + ',' + ValueJson('72-2', 'v2', '"ordinal":2') + ',' +
    ValueJson('72-3', 'v3', '"ordinal":3'));
  Assert.AreEqual('-1/-1/-1', CountsOf(mSnapshot.Versions[0]));
  Assert.AreEqual('-1/-1/-1', CountsOf(mSnapshot.Versions[1]));
  Assert.AreEqual('0/7/0', CountsOf(mSnapshot.Versions[2]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Timeout), Ord(mSnapshot.CountsError), 'der Grund steht im Stand');
  Assert.AreEqual('Fix versions', mSnapshot.Field.Query, 'der Name ist angenommen');
end;

procedure TAtlasYouTrackVersionsTests.StillCountingBlockedKeepsTheRest;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  FCounter.Answer(Query('{Fix versions}', 'v1 #Unresolved'), 2);
  FCounter.Answer(Query('{Fix versions}', 'v1'), 5);
  FCounter.Answer(Query('{Fix versions}', 'v1 #Unresolved') + cDepends, cAtlasCountUnknown);
  mSnapshot := Counted(ValueJson('72-1', 'v1', '"ordinal":1'));
  Assert.AreEqual('2/3/-1', CountsOf(mSnapshot.Versions[0]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Timeout), Ord(mSnapshot.CountsError));
end;

procedure TAtlasYouTrackVersionsTests.NoTimeLeftAsksNothing;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  FTimeoutMs := 0;
  Assert.IsTrue(Load(FieldsJson(TwoVersions), cGermanTypes, '', True, mSnapshot, mError, mCalls));
  Assert.AreEqual(2, Integer(Length(mSnapshot.Versions)));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Timeout), Ord(mSnapshot.CountsError));
  Assert.AreEqual(0, Integer(Length(FCounter.Queries)));
  Assert.AreEqual(FieldsUrl, mCalls);
end;

procedure TAtlasYouTrackVersionsTests.WithoutCounterOnlyTheList;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  Assert.IsTrue(Load(FieldsJson(TwoVersions), cGermanTypes, '', False, mSnapshot, mError, mCalls));
  Assert.AreEqual(2, Integer(Length(mSnapshot.Versions)));
  Assert.IsFalse(mSnapshot.Versions[0].Counts.Known);
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mSnapshot.CountsError));
  Assert.AreEqual(FieldsUrl, mCalls);
end;

procedure TAtlasYouTrackVersionsTests.PageIsTheSearch;
const
  cPage = cServer + '/issues?q=project%%3A%%20ATL%%20%%7B%s%%7D%%3A%%20v2.2.0%%20%%23Unresolved';
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCalls: string;
begin
  Assert.IsTrue(Load(FieldsJson(TwoVersions), '', '', False, mSnapshot, mError, mCalls));
  Assert.AreEqual(Format(cPage, ['Fix%20versions']), mSnapshot.Versions[0].Page);
  FCounter.Answer(Query('{Beheben in}', 'v2.2.0 #Unresolved'), 0);
  FCounter.Answer(Query('{Beheben in}', 'v2.2.0'), 2);
  Assert.IsTrue(Load(FieldsJson(TwoVersions), '', '', True, mSnapshot, mError, mCalls));
  Assert.AreEqual(Format(cPage, ['Beheben%20in']), mSnapshot.Versions[0].Page);
end;

procedure TAtlasYouTrackVersionsTests.LoadErrors;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mAccess: IAtlasTrackerVersions;
  mRequest: TAtlasTrackerVersionRequest;
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mAccess := TAtlasYouTrackVersions.Create;
  mRequest := Default(TAtlasTrackerVersionRequest);
  mRequest.Call := CallOf(mTransport, 'ATL');
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), '404');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  mPages.Reject(FieldsUrl, 403);
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), '403');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  mPages.Reject(FieldsUrl, 200);
  mPages.Answer(FieldsUrl, '[{"id":"92-1","field":{"name":"State","fieldType":{"id":"state[1]"}}}]');
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), 'kein Versionsfeld');
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotFound), Ord(mError));
  mPages.Answer(FieldsUrl, FieldsJson(TwoVersions));
  mRequest.Setting := 'Release';
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), 'eingestelltes Feld fehlt');
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotFound), Ord(mError));
  mRequest.Setting := 'beheben in';
  Assert.IsTrue(mAccess.Load(mRequest, mSnapshot, mError));
  Assert.AreEqual('beheben in', mSnapshot.Setting);
  mRequest.Call := CallOf(mTransport, '');
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), 'ohne Projekt');
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
end;

procedure TAtlasYouTrackVersionsTests.CutListIsReadFromTheBundle;
const
  cValue = '{"id":"72-%d","name":"v%d","released":true,"ordinal":%d}';
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mAccess: IAtlasTrackerVersions;
  mRequest: TAtlasTrackerVersionRequest;
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
  mCut: string;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mCut := TTrackerPages.Items(cValue, 1, 42);
  mPages.Answer(FieldsUrl, FieldsJson(Copy(mCut, 2, Length(mCut) - 2)));
  mAccess := TAtlasYouTrackVersions.Create;
  mRequest := Default(TAtlasTrackerVersionRequest);
  mRequest.Call := CallOf(mTransport, 'ATL');
  // Ohne die übrigen Werte ist die Liste nicht gelesen: lieber ein Fehler als fehlende Versionen.
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError));
  mPages.Answer(cBundleUrl + '0' + cTop, TTrackerPages.Items(cValue, 1, 100));
  mPages.Answer(cBundleUrl + '100' + cTop, '[{"id":"72-900","name":"v9","released":false,"ordinal":900}]');
  Assert.IsTrue(mAccess.Load(mRequest, mSnapshot, mError));
  Assert.AreEqual(1, Integer(Length(mSnapshot.Versions)));
  Assert.AreEqual('v9', mSnapshot.Versions[0].Name);
  // Ein Wert ohne Namen zählt mit: Auch dann ist die Liste abgeschnitten.
  mPages.Answer(FieldsUrl, FieldsJson('{"id":"72-999"},' + Copy(mCut, 2, Pos(',{"id":"72-42"', mCut) - 2)));
  Assert.IsTrue(mAccess.Load(mRequest, mSnapshot, mError));
  Assert.AreEqual(1, Integer(Length(mSnapshot.Versions)), 'ein Wert ohne Namen');
end;

procedure TAtlasYouTrackVersionsTests.OpenIssuesByPages;
const
  cIssue = '{"idReadable":"ATL-%d","summary":"Titel %d"}';
  cUrl = cServer + '/api/issues?query=project%3A%20ATL%20%7BFix%20versions%7D%3A%20v2.2.0%20%23Unresolved&fields=' +
    'idReadable%2Csummary&$skip=';
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mAccess: IAtlasTrackerVersions;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cUrl + '0&$top=100', TTrackerPages.Items(cIssue, 1, 100));
  // Ein Issue der ersten Seite ist inzwischen erledigt: Alles rückt auf, die Seiten überlappen sich trotzdem.
  mPages.Answer(cUrl + '90&$top=100', TTrackerPages.Items(cIssue, 92, 100));
  mAccess := TAtlasYouTrackVersions.Create;
  Assert.IsTrue(mAccess.OpenIssues(CallOf(mTransport, 'ATL'), FixField(True), Version('72-1', 'v2.2.0'), 120, mIssues,
    mError));
  Assert.AreEqual(120, Integer(Length(mIssues)));
  Assert.AreEqual('ATL-101', mIssues[100].Key, 'keines fehlt, keines doppelt');
  Assert.AreEqual('ATL-120 Titel 120', mIssues[119].Key + ' ' + mIssues[119].Title);
  Assert.AreEqual(cUrl + '0&$top=100 | ' + cUrl + '90&$top=100', mPages.Calls);
  Assert.IsFalse(mAccess.OpenIssues(CallOf(mTransport, ''), FixField(True), Version('72-1', 'v2.2.0'), 120, mIssues,
    mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
end;

procedure TAtlasYouTrackVersionsTests.MoveCommands;
var
  mAccess: IAtlasTrackerVersions;
  mMove: TAtlasTrackerVersionMove;
  mField: TAtlasTrackerVersionField;
begin
  mAccess := TAtlasYouTrackVersions.Create;
  mMove := mAccess.MoveOf(FixField(True), Version('72-1', 'v2.2.0'), Version('72-2', '2.3 Beta'),
    TArray<string>.Create('ATL-1', 'ATL-2'));
  Assert.AreEqual('add {Fix versions} {2.3 Beta} remove {Fix versions} v2.2.0', mMove.Command);
  Assert.AreEqual('ATL-1,ATL-2', string.Join(',', mMove.Keys));
  mField := FixField(False);
  mField.Query := 'Beheben in';
  mMove := mAccess.MoveOf(mField, Version('72-1', 'v2.2.0'), Version('72-2', 'v2.3.0'), nil);
  Assert.AreEqual('{Beheben in} v2.3.0', mMove.Command);
  Assert.AreEqual('{Beheben in}: v2.2.0 #Unresolved', mAccess.OpenQuery(mField, Version('72-1', 'v2.2.0')));
end;

procedure TAtlasYouTrackVersionsTests.MarkReleasedOnce;
var
  mPost: TFakePostTransport;
  mTransport: IAtlasCiTransport;
  mAccess: IAtlasTrackerVersions;
begin
  mPost := TFakePostTransport.Create;
  mTransport := mPost;
  mPost.AnswerPost(cServer, 200, '{"id":"72-1","released":true}');
  mAccess := TAtlasYouTrackVersions.Create;
  Assert.IsTrue(mAccess.MarkReleased(CallOf(mTransport, 'ATL'), FixField(True),
    Version('72-1', 'v2.2.0')).Succeeded);
  Assert.AreEqual('POST', string.Join(',', mPost.Methods));
  Assert.AreEqual(cServer + '/api/admin/customFieldSettings/bundles/version/71-3/values/72-1?fields=id,released',
    string.Join(',', mPost.Posts));
  Assert.AreEqual('{"released":true}', string.Join(',', mPost.Bodies));
  Assert.AreEqual(0, Integer(Length(mPost.Calls)), 'nichts gelesen');
end;

procedure TAtlasYouTrackVersionsTests.MarkReleasedRefused;
var
  mPost: TFakePostTransport;
  mTransport, mReadOnly: IAtlasCiTransport;
  mAccess: IAtlasTrackerVersions;
  mResult: TAtlasTrackerWriteResult;
begin
  mPost := TFakePostTransport.Create;
  mTransport := mPost;
  mPost.AnswerPost(cServer, 403, '{"error":"Forbidden","error_description":"No permission"}');
  mAccess := TAtlasYouTrackVersions.Create;
  mResult := mAccess.MarkReleased(CallOf(mTransport, 'ATL'), FixField(True), Version('72-1', 'v2.2.0'));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mResult.Error));
  Assert.AreEqual(403, mResult.Status);
  Assert.AreEqual('No permission', mResult.Message);
  mPost.Posts := nil;
  mResult := mAccess.MarkReleased(CallOf(mTransport, 'ATL'), Default(TAtlasTrackerVersionField),
    Version('72-1', 'v2.2.0'));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mResult.Error));
  Assert.AreEqual(0, Integer(Length(mPost.Posts)));
  mReadOnly := TTrackerPages.Create;
  mResult := mAccess.MarkReleased(CallOf(mReadOnly, 'ATL'), FixField(True), Version('72-1', 'v2.2.0'));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mResult.Error));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackVersionsTests);

end.
