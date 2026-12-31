/// <summary>Adressen, Anfragen und Schreibweg der YouTrack-REST-API; das Netz kommt über IAtlasCiTransport.</summary>
/// <remarks>
/// Adressen und Anfragen der YouTrack-REST-API (#765) für alle YouTrack-Units
/// des Features: Adressen, Felder der Abfragen, Zuordnung von HTTP-Status zu
/// Fehlern und der Schreibweg über Befehle (#1266). Das Netz kommt über
/// IAtlasCiTransport von außen, damit alles ohne Server testbar ist.
/// TAtlasYouTrackBodies baut die Inhalte schreibender Anfragen.
/// Unter einer Zustandsmaschine (#1569, #2122) gilt im Befehl der Name des
/// Übergangs, nicht der Zielwert; ApplyChange löst deshalb einen Übergang
/// (TAtlasTrackerWrite.Transition) über POST &lt;url&gt;/api/issues/&lt;Kennung&gt;/
/// fields/&lt;Feld-ID&gt; aus, wie das Board von YouTrack. Kommentar und
/// Zuständigkeit gehen vorher als eigener Befehl bzw. Kommentar hinaus.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

interface

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackVisibility,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  TAtlasYouTrackApi = class
  public const
    cProviderName = 'youtrack';
    /// <summary>Vorgabe der Abfrage „Meine Issues“.</summary>
    cDefaultQuery = 'for: me #Unresolved';
    /// <summary>Felder einer Person mit ihrem Bild (#2455).</summary>
    cUserFields = 'login,fullName,avatarUrl';
    /// <summary>Felder der Tags eines Issues (#3803).</summary>
    cTagFields = 'tags(id,name,color(background,foreground))';
    /// <summary>Felder der Liste „Meine Issues“; votes: Zahl der Stimmen (#2457), reporter: Verfasser für die Rechte
    /// (#2437), watchers: Stern (#2435).</summary>
    cFields = 'idReadable,numberInProject,summary,customFields(name,value(name,presentation,' + cUserFields +
      ')),updated,votes,reporter(login),watchers(hasStar),' + cTagFields;
    /// <summary>Felder der Freitextsuche: dazu angelegt und erledigt (#3805).</summary>
    cSearchFields = cFields + ',created,resolved';
    cLocalePath = '/api/admin/globalSettings/localeSettings?fields=locale(id,language,locale)';
    /// <summary>Felder der Vorschau (#1264) ohne Kommentare; Stimmen und Urheber für #2457.</summary>
    cDetailFields = 'idReadable,numberInProject,summary,description,created,updated,votes,' +
      'voters(hasVote,original(login),duplicate(user(login))),reporter(login),watchers(hasStar),' +
      'customFields($type,name,value(text,name,presentation,' + cUserFields + ')),' + cTagFields + ',' +
      'attachments(name,size,url,mimeType,removed),' +
      'links(direction,linkType(name,localizedName,sourceToTarget,localizedSourceToTarget,targetToSource,' +
      'localizedTargetToSource,aggregation),issues(idReadable,summary,resolved,customFields(name,value(name))))';
    /// <summary>Kommentare samt Reaktionen (#2457) und Sichtbarkeit (#2436).</summary>
    cCommentFields = 'comments(id,text,created,deleted,author(' + cUserFields +
      '),reactions(id,reaction,author(login,fullName)),' + TAtlasYouTrackVisibilityJson.cFields + ')';
    /// <summary>Felder der Projekte für die Klapplisten (#1266).</summary>
    cProjectFields = 'shortName,customFields(field(name,fieldType(id)),bundle(values(name,archived)))';
    /// <summary>Höchstens so viele Werte je Klappliste.</summary>
    cMaxValues = 200;
    /// <summary>Felder der Zeiterfassung eines Projekts (#1267).</summary>
    cTimeSettingsFields = 'enabled,workItemTypes(name)';
    /// <summary>Felder der Linktypen (#1279).</summary>
    cLinkTypeFields = 'id,name,localizedName,sourceToTarget,localizedSourceToTarget,targetToSource,' +
      'localizedTargetToSource,aggregation';
    /// <summary>Felder der Änderungsabfrage (#1271).</summary>
    cChangeIssueFields = 'idReadable,summary,updated';
    cActivityFields = 'timestamp,author(' + cUserFields + '),category(id),field(name),' +
      'added(id,name,login,fullName,text,presentation,created),removed(id,name,login,fullName,presentation)';
    cActivityCategories = 'CommentsCategory,CustomFieldCategory';
    /// <summary>Höchstens so viele geänderte Issues je Abfrage bekommen ihre Einzelheiten.</summary>
    cMaxChangedIssues = 20;
    /// <summary>Höchstens so viele geänderte Issues liest eine Abfrage; was über cMaxChangedIssues geht, meldet sich
    /// ohne Einzelheiten (#4534).</summary>
    cMaxListedIssues = 200;
    /// <summary>$type eines Feldes unter einer Zustandsmaschine (#1569).</summary>
    cStateMachineType = 'StateMachineIssueCustomField';
    /// <summary>Felder der Regeln des Zustandsfeldes eines Issues (#2122).</summary>
    cStateRuleFields = 'idReadable,customFields(name,id,value(name),possibleEvents(id,presentation))';
    /// <summary>Bereich der HTTP-Status, die ein Schreiben bestätigen.</summary>
    cStatusOkFirst = 200;
    cStatusOkLast = 299;
  public
    /// <summary>Abfrage, wie sie an YouTrack geht: mit "project: …" davor, wenn sie selbst kein Projekt nennt
    /// (Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText).</summary>
    class function FullQuery(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Adresse der Issue-Abfrage mit höchstens AMax Treffern; '' ohne Server.</summary>
    class function IssuesUrl(const ATarget: TAtlasTrackerTarget; AMax: Integer): string; static;
    /// <summary>Freitextsuche der Palette (#1270): "project: &lt;Kürzel&gt; &lt;Text&gt;" ohne die Abfrage der
    /// Einstellungen; '' ohne Server oder Text.</summary>
    class function TextSearchUrl(const ATarget: TAtlasTrackerTarget; const AText: string; AMax: Integer): string;
      static;
    /// <summary>Fehler zu einem HTTP-Status außer 200.</summary>
    class function ErrorOfStatus(AStatus: Integer): TAtlasCiFetchError; static;
    /// <summary>Ein Issue mit den Feldern der Liste (#1270); '' bei ungültiger Kennung oder ohne Server.</summary>
    class function LookupUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string; static;
    /// <summary>Adresse der Vorschau eines Issues; '' bei ungültiger Kennung oder ohne Server.</summary>
    class function DetailsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string; AComments: Boolean): string;
      static;
    /// <summary>Seite des Issues AKey im Browser; '' ohne Server oder gültige Kennung.</summary>
    class function IssuePage(const ATarget: TAtlasTrackerTarget; const AKey: string): string; static;
    /// <summary>Fehlertext aus einer Antwort ("error_description", sonst "error"); '' ohne.</summary>
    class function ErrorMessage(const AJson: string): string; static;
    /// <summary>Suche nach Benutzern für Erwähnungen (#1278); '' ohne Server.</summary>
    class function UsersUrl(const ATarget: TAtlasTrackerTarget; const AText: string; AMax: Integer): string; static;
    /// <summary>Änderung AChange an AKey schreiben: Übergang oder Befehl; ohne Änderung nichts. Einen beschränkten
    /// Kommentar (#2436) schreibt nur TAtlasYouTrackComments.Apply; hier geht er nicht hinaus.</summary>
    class function ApplyChange(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const AKey: string; const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult; static;
    /// <summary>Feld AField von AKey auf AValue setzen (#2123): ein Befehl „Feld Wert“ über /api/commands.
    /// </summary>
    class function SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField, AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult; static;
    /// <summary>Den Befehl AQuery ohne Kommentar auf AKey anwenden, POST …/api/commands.</summary>
    class function RunCommand(const ACall: TAtlasTrackerCall; const AKey, AQuery: string): TAtlasTrackerWriteResult;
      static;
    /// <summary>Projekte mit ihren Feldern und Werten (cProjectFields); '' ohne Server.</summary>
    class function ProjectFieldsUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Projektkürzel aus der Kennung ("ATL-123" → "ATL"); '' ohne Bindestrich.</summary>
    class function ProjectOfKey(const AKey: string): string; static;
    /// <summary>ATarget mit dem Projekt aus der Kennung AKey; ohne Projekt darin bleibt das von ATarget. Ein Issue kann
    /// über eine Verknüpfung oder eine Verbindung ohne Projekt geöffnet sein.</summary>
    class function TargetOfKey(const ATarget: TAtlasTrackerTarget; const AKey: string): TAtlasTrackerTarget; static;
    /// <summary>Die Buchung scheiterte, weil die Zeiterfassung im Projekt aus ist (400 mit Hinweis darauf).
    /// </summary>
    class function TimeTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean; static;
    /// <summary>Adresse zum Lesen (AFields "idReadable,description") bzw. Schreiben ("idReadable") der
    /// Beschreibung (#1273); '' bei ungültiger Kennung oder ohne Server.</summary>
    class function IssueUrl(const ATarget: TAtlasTrackerTarget; const AKey, AFields: string): string; static;
    /// <summary>Adresse des Feldes AFieldId am Issue AKey (Übergang auslösen, #1569); '' ohne Server oder bei
    /// ungültiger Kennung bzw. ID.</summary>
    class function FieldUrl(const ATarget: TAtlasTrackerTarget; const AKey, AFieldId: string): string; static;
    /// <summary>Adresse der Linktypen; '' ohne Server.</summary>
    class function LinkTypesUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Verbleibende Zeit bis ATimeoutMs, gemessen mit AWatch.</summary>
    class function Rest(const AWatch: TStopwatch; ATimeoutMs: Integer): Integer; static;
    /// <summary>GET mit Fehler aus dem Status; True nur mit 200.</summary>
    class function GetText(const ATransport: IAtlasCiTransport; const AUrl: string; ATimeoutMs: Integer;
      out AText: string;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Derselbe Aufruf mit der restlichen Zeit seit AWatch.</summary>
    class function Later(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch): TAtlasTrackerCall; static;
    /// <summary>GET AUrl mit dem Inhalt in AText (#2434); eine Ablehnung trägt Status und Text von YouTrack.
    /// </summary>
    class function Load(const ACall: TAtlasTrackerCall; const AUrl: string; out AText: string):
      TAtlasTrackerWriteResult; static;
    /// <summary>POST von ABody an AUrl; AText ist die Antwort. Fehler mit Status und Text von YouTrack,
    /// NotConfigured ohne Adresse oder ohne Anmeldung, Timeout ohne restliche Zeit.</summary>
    class function PostText(const ACall: TAtlasTrackerCall; const AUrl, ABody: string;
      out AText: string): TAtlasTrackerWriteResult; static;
    /// <summary>AMethod (POST, DELETE) auf AUrl mit ABody, sonst wie PostText.</summary>
    class function SendText(const ACall: TAtlasTrackerCall; const AMethod, AUrl, ABody: string;
      out AText: string): TAtlasTrackerWriteResult; static;
    /// <summary>Adresse des angemeldeten Benutzers; '' ohne Server.</summary>
    class function MeUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Anmeldename des angemeldeten Benutzers; '' ohne Server, bei jedem Fehler und ohne Zeit.</summary>
    class function OwnLogin(const ACall: TAtlasTrackerCall): string; static;
    /// <summary>POST AUrl mit ABody; Fehler mit Status und Text von YouTrack.</summary>
    class function PostJson(const ASend: IAtlasCiSend; const AUrl, ABody: string;
      ATimeoutMs: Integer): TAtlasTrackerWriteResult; static;
    /// <summary>Wert für den Benutzer AMe in einer Suchabfrage: der Anmeldename, mit Sonderzeichen in geschweiften
    /// Klammern; ohne Anmeldename „me“ bzw. in Deutsch „meine“.</summary>
    class function UserValue(const AMe, ALanguage: string): string; static;
    /// <summary>Umfang als Suchausdruck (#1271, #2435; ohne Mentioned, '' ohne Teile) in der Sprache ALanguage ("de"
    /// oder sonst Englisch) für den Benutzer AMe, z. B. "(for: marco OR reporter: marco)" bzw.
    /// "(assignee: marco OR reporter: marco)". Mit Anmeldename hängt nur der Attributname an der Sprache; ohne ihn
    /// steht „me“ bzw. „meine“ (YouTrack liest diese Werte in der Systemsprache des Servers und lehnt die anderen
    /// ab).</summary>
    class function ScopeQuery(AScope: TAtlasTrackerNotifyScope; const ALanguage, AMe: string): string; static;
    /// <summary>Suchabfrage der geänderten Issues ab ASince (UTC) im Umfang AScope für AMe, Suchbegriffe in
    /// ALanguage.</summary>
    class function ChangedIssuesQuery(ASince: TDateTime; AScope: TAtlasTrackerNotifyScope;
      const ALanguage, AMe: string): string; static;
    /// <summary>Adresse der geänderten Issues ab ASince (UTC) im Umfang AScope für AMe, Suchbegriffe in ALanguage;
    /// '' ohne Server.</summary>
    class function ChangedIssuesUrl(const ATarget: TAtlasTrackerTarget; ASince: TDateTime;
      AScope: TAtlasTrackerNotifyScope; const ALanguage, AMe: string): string; static;
    /// <summary>Sprachen, in denen die Änderungsabfrage versucht wird: AKnown zuerst (die zuletzt gelungene oder
    /// die erkannte), dann die andere; ohne bekannte Sprache Englisch, dann Deutsch.</summary>
    class function QueryLanguages(const AKnown: string): TArray<string>; static;
    /// <summary>Adresse der Aktivitäten von AKey nach ASince; '' bei ungültiger Kennung oder ohne Server.</summary>
    class function ActivitiesUrl(const ATarget: TAtlasTrackerTarget; const AKey: string; ASince: TDateTime): string;
      static;
    /// <summary>Adresse zum Hochladen von Anhängen (#1276); '' bei ungültiger Kennung oder ohne Server.</summary>
    class function AttachmentsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string; static;
    /// <summary>Adresse für einen neuen Kommentar (#1276); '' bei ungültiger Kennung oder ohne Server.</summary>
    class function CommentsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string; static;
  end;

  TAtlasYouTrackBodies = class
  public
    /// <summary>Name bzw. Wert für einen Befehl: mit Leerzeichen oder Klammern in geschweiften Klammern.</summary>
    class function CommandWord(const AText: string): string; static;
    /// <summary>Befehl zu AChange ohne Kommentar ("State {In Arbeit} Assignee me"); '' = nur Kommentar.</summary>
    class function CommandQuery(const AChange: TAtlasTrackerWrite): string; static;
    /// <summary>Befehl, der in ASprint aufnimmt ("Board Atlas-Board {Sprint 47}", #2128); '' ohne Sprint.
    /// </summary>
    class function SprintQuery(const ASprint: TAtlasTrackerSprintRef): string; static;
    /// <summary>Befehl, der Feld AField auf AValue setzt ("{Behoben in Version} 2.1.0"); '' ohne Feld oder Wert.
    /// </summary>
    class function FieldQuery(const AField, AValue: string): string; static;
    /// <summary>Inhalt für /api/commands.</summary>
    class function CommandJson(const AKey, AQuery, AComment: string): string; static;
    /// <summary>Inhalt des POST auf FieldUrl, der ATransition am Feld AFieldId auslöst.</summary>
    class function EventJson(const AFieldId: string; const ATransition: TAtlasTrackerTransition): string; static;
    /// <summary>Inhalt für …/comments: {"text": AText}.</summary>
    class function CommentJson(const AText: string): string; static;
    /// <summary>Körper für timeTracking/workItems (#1267); "date" = Mittag des Tages in UTC (Millisekunden), damit
    /// der Tag in jeder Zeitzone stimmt.</summary>
    class function WorkItemJson(const AItem: TAtlasTrackerWorkItem): string; static;
    /// <summary>Inhalt des POST: {"description": AText}.</summary>
    class function DescriptionJson(const AText: string): string; static;
    /// <summary>Inhalt für POST /api/issues.</summary>
    class function NewIssueBody(const AProjectId, ATitle, ADescription: string): string; static;
    /// <summary>Inhalt für POST …/links/&lt;Typ&gt;/issues.</summary>
    class function LinkBody(const AKey: string): string; static;
  end;

implementation

uses
  System.DateUtils,
  System.Generics.Collections,
  System.JSON,
  System.Math,
  System.StrUtils,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.Templates,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.Text.Json,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Contract.Templates,
  Atlas.Text.Durations;

const
  /// <summary>Zeichen darunter sind ASCII.</summary>
  cFirstNonAscii = 128;
  /// <summary>Mittag des Tages: das Datum bleibt in jeder Zeitzone gleich.</summary>
  cNoon = 0.5;
  cMsPerSecond = 1000;
  /// <summary>Methode zum Schreiben.</summary>
  cPost = 'POST';
  /// <summary>Höchstens so viele Issues je Abfrage ($top).</summary>
  cMaxTop = 100;

/// <summary>Adresse der Abfrage von ATarget mit den Feldern AFields und höchstens AMax Treffern (1 bis 100); '' ohne
/// Server.</summary>
function QueryUrl(const ATarget: TAtlasTrackerTarget; const AFields: string; AMax: Integer): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/issues?query=' + TTextUris.PercentEncode(TAtlasYouTrackApi.FullQuery(ATarget)) +
      '&fields=' + TTextUris.PercentEncode(AFields) + '&$top=' + IntToStr(EnsureRange(AMax, 1, cMaxTop));
  end;
end;

{ TAtlasYouTrackApi }

class function TAtlasYouTrackApi.FullQuery(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := ATarget.Query;
  if Result = '' then
  begin
    Result := TAtlasTrackerTemplates.DefaultQuery(cProviderName, ATarget.Language);
  end;
  if Result = '' then
  begin
    Result := cDefaultQuery;
  end;
  Result := TAtlasYouTrackQueryText.InProject(ATarget.Project, Result);
end;

class function TAtlasYouTrackApi.IssuesUrl(const ATarget: TAtlasTrackerTarget; AMax: Integer): string;
begin
  Result := QueryUrl(ATarget, cFields, AMax);
end;

class function TAtlasYouTrackApi.TextSearchUrl(const ATarget: TAtlasTrackerTarget; const AText: string;
  AMax: Integer): string;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := '';
  if Trim(AText) = '' then
  begin
    Exit;
  end;
  // Der Suchtext ersetzt die Abfrage der Einstellungen; "project: …" setzt FullQuery davor.
  mTarget := ATarget;
  mTarget.Query := Trim(AText);
  Result := QueryUrl(mTarget, cSearchFields, AMax);
end;

class function TAtlasYouTrackApi.ErrorOfStatus(AStatus: Integer): TAtlasCiFetchError;
begin
  case AStatus of
    TAtlasHttpStatus.cUnauthorized, TAtlasHttpStatus.cForbidden:
      Result := TAtlasCiFetchError.Unauthorized;
    TAtlasHttpStatus.cNotFound:
      Result := TAtlasCiFetchError.NotFound;
    TAtlasHttpStatus.cBadRequest:
      Result := TAtlasCiFetchError.Invalid;
  else
    Result := TAtlasCiFetchError.Server;
  end;
end;

class function TAtlasYouTrackApi.LookupUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if (ATarget.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Exit;
  end;
  Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '?fields=' + TTextUris.PercentEncode(cFields);
end;

class function TAtlasYouTrackApi.DetailsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string;
  AComments: Boolean): string;
var
  mFields: string;
begin
  Result := '';
  if (ATarget.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Exit;
  end;
  mFields := cDetailFields;
  if AComments then
  begin
    mFields := mFields + ',' + cCommentFields;
  end;
  Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '?fields=' + TTextUris.PercentEncode(mFields);
end;

class function TAtlasYouTrackApi.IssuePage(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
var
  mKey: string;
  mIndex: Integer;
begin
  Result := '';
  mKey := Trim(AKey);
  if (ATarget.Server = '') or (mKey = '') then
  begin
    Exit;
  end;
  for mIndex := 1 to Length(mKey) do
  begin
    if not CharInSet(mKey[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
    begin
      Exit;
    end;
  end;
  Result := ATarget.Url + '/issue/' + mKey;
end;

class function TAtlasYouTrackApi.ErrorMessage(const AJson: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if mValue is TJSONObject then
    begin
      Result := TJsonRead.Text(TJSONObject(mValue), 'error_description');
      if Result = '' then
      begin
        Result := TJsonRead.Text(TJSONObject(mValue), 'error');
      end;
    end;
  finally
    mValue.Free;
  end;
  Result := TAtlasYouTrackJson.Shorten(Result, TAtlasTrackerTextLimits.cMessage);
end;

class function TAtlasYouTrackApi.UsersUrl(const ATarget: TAtlasTrackerTarget; const AText: string;
  AMax: Integer): string;
var
  mLimit: Integer;
begin
  Result := '';
  if ATarget.Server = '' then
  begin
    Exit;
  end;
  // Etwas mehr als gezeigt: Gesperrte fallen heraus.
  mLimit := EnsureRange(AMax * 2, 1, cMaxValues);
  Result := ATarget.Url + '/api/users?query=' + TTextUris.PercentEncode(Trim(AText)) + '&fields=' +
    TTextUris.PercentEncode(cUserFields + ',banned') + '&$top=' + IntToStr(mLimit);
end;

/// <summary>AMethod auf AUrl mit ABody, AText ist die Antwort; Fehler mit Status und Text von YouTrack.</summary>
function SendForText(const ASend: IAtlasCiSend; const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AText: string): TAtlasTrackerWriteResult;
var
  mResponse: TAtlasCiResponse;
begin
  AText := '';
  Result := TAtlasTrackerWriteResult.Ok;
  if not ASend.Send(AMethod, AUrl, ABody, ATimeoutMs, mResponse) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(mResponse.Error, 0, ''));
  end;
  AText := mResponse.Text;
  if (mResponse.Status < TAtlasYouTrackApi.cStatusOkFirst) or (mResponse.Status > TAtlasYouTrackApi.cStatusOkLast) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasYouTrackApi.ErrorOfStatus(mResponse.Status), mResponse.Status,
      TAtlasYouTrackApi.ErrorMessage(mResponse.Text));
  end;
end;

class function TAtlasYouTrackApi.PostJson(const ASend: IAtlasCiSend; const AUrl, ABody: string;
  ATimeoutMs: Integer): TAtlasTrackerWriteResult;
var
  mIgnored: string;
begin
  Result := SendForText(ASend, cPost, AUrl, ABody, ATimeoutMs, mIgnored);
end;

class function TAtlasYouTrackApi.PostText(const ACall: TAtlasTrackerCall; const AUrl, ABody: string;
  out AText: string): TAtlasTrackerWriteResult;
begin
  Result := SendText(ACall, cPost, AUrl, ABody, AText);
end;

class function TAtlasYouTrackApi.SendText(const ACall: TAtlasTrackerCall; const AMethod, AUrl, ABody: string;
  out AText: string): TAtlasTrackerWriteResult;
var
  mSend: IAtlasCiSend;
begin
  AText := '';
  if (AUrl = '') or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  if ACall.TimeoutMs <= 0 then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, ''));
  end;
  Result := SendForText(mSend, AMethod, AUrl, ABody, ACall.TimeoutMs, AText);
end;

/// <summary>Übergang von AChange auslösen: zuerst Zuständigkeit und Kommentar (ohne Zustand), dann das Ereignis.
/// </summary>
function FireTransition(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const ASend: IAtlasCiSend; const AKey: string; const AChange: TAtlasTrackerWrite;
  ATimeoutMs: Integer): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mBefore: TAtlasTrackerWrite;
  mUrl: string;
begin
  mUrl := TAtlasYouTrackApi.FieldUrl(ATarget, AKey, AChange.FieldId);
  if mUrl = '' then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mWatch := TStopwatch.StartNew;
  mBefore := AChange;
  mBefore.State := '';
  mBefore.Transition := TAtlasTrackerTransition.Create('', '');
  Result := TAtlasYouTrackApi.ApplyChange(ATarget, ATransport, AKey, mBefore, ATimeoutMs);
  if Result.Succeeded then
  begin
    Result := TAtlasYouTrackApi.PostJson(ASend, mUrl,
      TAtlasYouTrackBodies.EventJson(AChange.FieldId, AChange.Transition),
      TAtlasYouTrackApi.Rest(mWatch, ATimeoutMs));
    Result.CommentWritten := not Result.Succeeded and (Trim(AChange.Comment) <> '');
  end;
end;

class function TAtlasYouTrackApi.ApplyChange(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
var
  mSend: IAtlasCiSend;
  mQuery, mUrl, mBody: string;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  if not AChange.HasWork then
  begin
    Exit;
  end;
  if (ATarget.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) or
    not Supports(ATransport, IAtlasCiSend, mSend) or
    ((Trim(AChange.Comment) <> '') and AChange.Audience.Limited) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  if AChange.Transition.Id <> '' then
  begin
    Exit(FireTransition(ATarget, ATransport, mSend, AKey, AChange, ATimeoutMs));
  end;
  mQuery := TAtlasYouTrackBodies.CommandQuery(AChange);
  if mQuery = '' then
  begin
    mUrl := ATarget.Url + '/api/issues/' + Trim(AKey) + '/comments?fields=id';
    mBody := TAtlasYouTrackBodies.CommentJson(AChange.Comment);
  end
  else
  begin
    mUrl := ATarget.Url + '/api/commands';
    mBody := TAtlasYouTrackBodies.CommandJson(AKey, mQuery, AChange.Comment);
  end;
  Result := PostJson(mSend, mUrl, mBody, ATimeoutMs);
end;


class function TAtlasYouTrackApi.SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField, AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Result := RunCommand(TAtlasTrackerCall.Create(ATarget, ATransport, ATimeoutMs), AKey,
    TAtlasYouTrackBodies.FieldQuery(AField, AValue));
end;

class function TAtlasYouTrackApi.RunCommand(const ACall: TAtlasTrackerCall; const AKey, AQuery: string):
  TAtlasTrackerWriteResult;
var
  mSend: IAtlasCiSend;
begin
  if (AQuery = '') or (ACall.Target.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) or
    not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  Result := PostJson(mSend, ACall.Target.Url + '/api/commands', TAtlasYouTrackBodies.CommandJson(AKey, AQuery, ''),
    ACall.TimeoutMs);
end;

class function TAtlasYouTrackApi.ProjectFieldsUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/admin/projects?fields=' + TTextUris.PercentEncode(cProjectFields) + '&$top=500';
  end;
end;

class function TAtlasYouTrackApi.ProjectOfKey(const AKey: string): string;
var
  mDash: Integer;
begin
  Result := '';
  mDash := LastDelimiter('-', Trim(AKey));
  if mDash > 1 then
  begin
    Result := Copy(Trim(AKey), 1, mDash - 1);
  end;
end;

class function TAtlasYouTrackApi.TargetOfKey(const ATarget: TAtlasTrackerTarget;
  const AKey: string): TAtlasTrackerTarget;
var
  mProject: string;
begin
  Result := ATarget;
  mProject := ProjectOfKey(AKey);
  if mProject <> '' then
  begin
    Result.Project := mProject;
  end;
end;

class function TAtlasYouTrackApi.TimeTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := (AResult.Status = TAtlasHttpStatus.cBadRequest) and (ContainsText(AResult.Message, 'time tracking') or
    ContainsText(AResult.Message, 'timetracking') or ContainsText(AResult.Message, 'Zeiterfassung'));
end;

class function TAtlasYouTrackApi.IssueUrl(const ATarget: TAtlasTrackerTarget; const AKey,
  AFields: string): string;
begin
  Result := '';
  if (ATarget.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Exit;
  end;
  Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '?fields=' + TTextUris.PercentEncode(AFields);
end;


class function TAtlasYouTrackApi.FieldUrl(const ATarget: TAtlasTrackerTarget; const AKey, AFieldId: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidKey(Trim(AKey)) and
    TAtlasYouTrackJson.ValidKey(AFieldId) then
  begin
    Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '/fields/' + AFieldId + '?fields=id';
  end;
end;

class function TAtlasYouTrackApi.LinkTypesUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/issueLinkTypes?fields=' + TTextUris.PercentEncode(cLinkTypeFields);
  end;
end;

class function TAtlasYouTrackApi.Rest(const AWatch: TStopwatch; ATimeoutMs: Integer): Integer;
begin
  Result := TAtlasTicks.LeftOf(AWatch, ATimeoutMs);
end;

/// <summary>GET mit Fehler aus dem Status; True nur mit 200.</summary>
class function TAtlasYouTrackApi.GetText(const ATransport: IAtlasCiTransport; const AUrl: string; ATimeoutMs: Integer;
  out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
var
  mStatus: Integer;
begin
  Result := False;
  AText := '';
  if AUrl = '' then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  if not ATransport.Get(AUrl, ATimeoutMs, mStatus, AText, AError) then
  begin
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := ErrorOfStatus(mStatus);
    Exit;
  end;
  Result := True;
end;

class function TAtlasYouTrackApi.Later(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch): TAtlasTrackerCall;
begin
  Result := ACall;
  Result.TimeoutMs := Rest(AWatch, ACall.TimeoutMs);
end;

class function TAtlasYouTrackApi.Load(const ACall: TAtlasTrackerCall; const AUrl: string;
  out AText: string): TAtlasTrackerWriteResult;
var
  mStatus: Integer;
  mError: TAtlasCiFetchError;
begin
  AText := '';
  Result := TAtlasTrackerWriteResult.Ok;
  if (AUrl = '') or (ACall.Transport = nil) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
  end
  else if ACall.TimeoutMs <= 0 then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  end
  else if not ACall.Transport.Get(AUrl, ACall.TimeoutMs, mStatus, AText, mError) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(mError, 0, '');
  end
  else if mStatus <> TAtlasHttpStatus.cOk then
  begin
    Result := TAtlasTrackerWriteResult.Failed(ErrorOfStatus(mStatus), mStatus, ErrorMessage(AText));
  end;
end;

class function TAtlasYouTrackApi.MeUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/users/me?fields=login';
  end;
end;

class function TAtlasYouTrackApi.OwnLogin(const ACall: TAtlasTrackerCall): string;
var
  mText: string;
begin
  Result := '';
  if Load(ACall, MeUrl(ACall.Target), mText).Succeeded then
  begin
    Result := TAtlasTrackerNotify.LoginOf(mText);
  end;
end;

class function TAtlasYouTrackApi.UserValue(const AMe, ALanguage: string): string;
var
  mChar: Char;
begin
  if Trim(AMe) = '' then
  begin
    Result := 'me';
    if TAtlasTrackerTemplates.NormalLanguage(ALanguage) = TAtlasTrackerTemplate.cGerman then
    begin
      Result := 'meine';
    end;
    Exit;
  end;
  Result := Trim(AMe);
  for mChar in Result do
  begin
    if not CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '.', '_', '-']) then
    begin
      Result := '{' + Result + '}';
      Exit;
    end;
  end;
end;

class function TAtlasYouTrackApi.ScopeQuery(AScope: TAtlasTrackerNotifyScope; const ALanguage, AMe: string): string;
const
  // %0:s Attribut des Zuständigen, %1:s Benutzer; Erwähnungen findet eine eigene Abfrage (TAtlasYouTrackMentions.Url).
  cParts: array[TAtlasTrackerNotifyPart] of string = ('%0:s: %1:s', 'reporter: %1:s', 'has: star', '');
var
  mPart: TAtlasTrackerNotifyPart;
  mAssignee: string;
  mParts: TArray<string>;
begin
  // Systemsprache Deutsch: „for“ gibt es dort nicht, „assignee“ und die Operatoren in Großbuchstaben schon (an
  // einem deutschen YouTrack geprüft). Der Anmeldename statt „me“ macht den Wert unabhängig von der Sprache.
  mAssignee := 'for';
  if TAtlasTrackerTemplates.NormalLanguage(ALanguage) = TAtlasTrackerTemplate.cGerman then
  begin
    mAssignee := 'assignee';
  end;
  mParts := nil;
  for mPart in AScope do
  begin
    if cParts[mPart] <> '' then
    begin
      mParts := mParts + [Format(cParts[mPart], [mAssignee, UserValue(AMe, ALanguage)])];
    end;
  end;
  Result := string.Join(' OR ', mParts);
  if Length(mParts) > 1 then
  begin
    Result := '(' + Result + ')';
  end;
end;

class function TAtlasYouTrackApi.ChangedIssuesQuery(ASince: TDateTime; AScope: TAtlasTrackerNotifyScope;
  const ALanguage, AMe: string): string;
var
  mUpdated: string;
begin
  mUpdated := 'updated';
  if TAtlasTrackerTemplates.NormalLanguage(ALanguage) = TAtlasTrackerTemplate.cGerman then
  begin
    mUpdated := 'Aktualisiert';
  end;
  // Einen Tag früher: Der Server wertet den Tag in seiner Zeitzone; genau gefiltert wird mit "updated". Das AND
  // ausdrücklich, wie in der an einem deutschen YouTrack geprüften Abfrage.
  Result := ScopeQuery(AScope, ALanguage, AMe) + ' AND ' + mUpdated + ': ' +
    FormatDateTime('yyyy"-"mm"-"dd', ASince - 1) + ' .. *';
end;

class function TAtlasYouTrackApi.ChangedIssuesUrl(const ATarget: TAtlasTrackerTarget; ASince: TDateTime;
  AScope: TAtlasTrackerNotifyScope; const ALanguage, AMe: string): string;
begin
  Result := '';
  if ATarget.Server = '' then
  begin
    Exit;
  end;
  Result := ATarget.Url + '/api/issues?query=' +
    TTextUris.PercentEncode(ChangedIssuesQuery(ASince, AScope, ALanguage, AMe)) + '&fields=' +
    TTextUris.PercentEncode(cChangeIssueFields) + '&$top=' + IntToStr(cMaxListedIssues);
end;

class function TAtlasYouTrackApi.QueryLanguages(const AKnown: string): TArray<string>;
begin
  if TAtlasTrackerTemplates.NormalLanguage(AKnown) = TAtlasTrackerTemplate.cGerman then
  begin
    Result := TArray<string>.Create(TAtlasTrackerTemplate.cGerman, TAtlasTrackerTemplate.cEnglish);
  end
  else
  begin
    Result := TArray<string>.Create(TAtlasTrackerTemplate.cEnglish, TAtlasTrackerTemplate.cGerman);
  end;
end;

class function TAtlasYouTrackApi.ActivitiesUrl(const ATarget: TAtlasTrackerTarget; const AKey: string;
  ASince: TDateTime): string;
begin
  Result := '';
  if (ATarget.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Exit;
  end;
  Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '/activities?categories=' + cActivityCategories +
    '&start=' + IntToStr(TAtlasYouTrackJson.MsOf(ASince) + 1) + '&fields=' + TTextUris.PercentEncode(cActivityFields) + '&$top=100';
end;

class function TAtlasYouTrackApi.AttachmentsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '/attachments?fields=id,name';
  end;
end;

class function TAtlasYouTrackApi.CommentsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '/comments?fields=id';
  end;
end;

{ TAtlasYouTrackBodies }

class function TAtlasYouTrackBodies.CommandWord(const AText: string): string;
var
  mIndex: Integer;
  mPlain: Boolean;
begin
  Result := Trim(AText);
  mPlain := Result <> '';
  for mIndex := 1 to Length(Result) do
  begin
    if (Ord(Result[mIndex]) < cFirstNonAscii) and
      not CharInSet(Result[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.', '@']) then
    begin
      mPlain := False;
    end;
  end;
  // Umlaute stehen in der Oberfläche ohne Klammern; Leerzeichen und Satzzeichen brauchen sie.
  if not mPlain then
  begin
    Result := '{' + StringReplace(StringReplace(Result, '{', '', [rfReplaceAll]), '}', '', [rfReplaceAll]) + '}';
  end;
end;

/// <summary>Zustand und Zuständigkeit von AChange als Befehl; '' ohne.</summary>
function StateAssignQuery(const AChange: TAtlasTrackerWrite): string;
var
  mField: string;
begin
  Result := '';
  if Trim(AChange.State) <> '' then
  begin
    mField := Trim(AChange.StateField);
    if mField = '' then
    begin
      mField := 'State';
    end;
    Result := TAtlasYouTrackBodies.CommandWord(mField) + ' ' + TAtlasYouTrackBodies.CommandWord(AChange.State);
  end;
  if AChange.Assign = TAtlasTrackerAssign.Keep then
  begin
    Exit;
  end;
  if (AChange.Assign = TAtlasTrackerAssign.User) and (Trim(AChange.Assignee) = '') then
  begin
    Exit;
  end;
  mField := Trim(AChange.AssigneeField);
  if mField = '' then
  begin
    mField := 'Assignee';
  end;
  if Result <> '' then
  begin
    Result := Result + ' ';
  end;
  if AChange.Assign = TAtlasTrackerAssign.Me then
  begin
    Result := Result + TAtlasYouTrackBodies.CommandWord(mField) + ' me';
  end
  else
  begin
    Result := Result + TAtlasYouTrackBodies.CommandWord(mField) + ' ' +
      TAtlasYouTrackBodies.CommandWord(AChange.Assignee);
  end;
end;

class function TAtlasYouTrackBodies.CommandQuery(const AChange: TAtlasTrackerWrite): string;
begin
  Result := StateAssignQuery(AChange);
  if SprintQuery(AChange.Sprint) <> '' then
  begin
    Result := Trim(Result + ' ' + SprintQuery(AChange.Sprint));
  end;
end;

class function TAtlasYouTrackBodies.SprintQuery(const ASprint: TAtlasTrackerSprintRef): string;
begin
  Result := '';
  if ASprint.IsSet then
  begin
    Result := 'Board ' + CommandWord(ASprint.Board) + ' ' + CommandWord(ASprint.Sprint);
  end;
end;

class function TAtlasYouTrackBodies.FieldQuery(const AField, AValue: string): string;
begin
  Result := '';
  if (Trim(AField) <> '') and (Trim(AValue) <> '') then
  begin
    Result := CommandWord(AField) + ' ' + CommandWord(AValue);
  end;
end;

class function TAtlasYouTrackBodies.CommandJson(const AKey, AQuery, AComment: string): string;
var
  mObject, mIssue: TJSONObject;
  mIssues: TJSONArray;
begin
  mObject := TJSONObject.Create;
  try
    mObject.AddPair('query', AQuery);
    mIssues := TJSONArray.Create;
    mIssue := TJSONObject.Create;
    mIssue.AddPair('idReadable', Trim(AKey));
    mIssues.AddElement(mIssue);
    mObject.AddPair('issues', mIssues);
    if Trim(AComment) <> '' then
    begin
      mObject.AddPair('comment', AComment);
    end;
    Result := mObject.ToJSON;
  finally
    mObject.Free;
  end;
end;

class function TAtlasYouTrackBodies.EventJson(const AFieldId: string;
  const ATransition: TAtlasTrackerTransition): string;
var
  mObject, mEvent: TJSONObject;
begin
  mObject := TJSONObject.Create;
  try
    mEvent := TJSONObject.Create;
    mEvent.AddPair('id', ATransition.Id);
    mEvent.AddPair('presentation', ATransition.Name);
    mEvent.AddPair('$type', 'Event');
    mObject.AddPair('event', mEvent);
    mObject.AddPair('id', AFieldId);
    mObject.AddPair('$type', TAtlasYouTrackApi.cStateMachineType);
    Result := mObject.ToJSON;
  finally
    mObject.Free;
  end;
end;

class function TAtlasYouTrackBodies.CommentJson(const AText: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  try
    mObject.AddPair('text', AText);
    Result := mObject.ToJSON;
  finally
    mObject.Free;
  end;
end;

class function TAtlasYouTrackBodies.WorkItemJson(const AItem: TAtlasTrackerWorkItem): string;
var
  mObject, mDuration, mType: TJSONObject;
begin
  mObject := TJSONObject.Create;
  try
    mDuration := TJSONObject.Create;
    mDuration.AddPair('presentation', TTextDurations.Presentation(AItem.Minutes));
    mObject.AddPair('duration', mDuration);
    mObject.AddPair('date', TJSONNumber.Create(DateTimeToUnix(Trunc(AItem.Date) + cNoon, True) * cMsPerSecond));
    if AItem.WorkType <> '' then
    begin
      mType := TJSONObject.Create;
      mType.AddPair('name', AItem.WorkType);
      mObject.AddPair('type', mType);
    end;
    if Trim(AItem.Text) <> '' then
    begin
      mObject.AddPair('text', AItem.Text);
    end;
    Result := mObject.ToJSON;
  finally
    mObject.Free;
  end;
end;

class function TAtlasYouTrackBodies.DescriptionJson(const AText: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  try
    mObject.AddPair('description', AText);
    Result := mObject.ToJSON;
  finally
    mObject.Free;
  end;
end;

class function TAtlasYouTrackBodies.NewIssueBody(const AProjectId, ATitle, ADescription: string): string;
var
  mRoot, mProject: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mProject := TJSONObject.Create;
    mProject.AddPair('id', AProjectId);
    mRoot.AddPair('project', mProject);
    mRoot.AddPair('summary', Trim(ATitle));
    if Trim(ADescription) <> '' then
    begin
      mRoot.AddPair('description', ADescription);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasYouTrackBodies.LinkBody(const AKey: string): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('idReadable', Trim(AKey));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

end.
