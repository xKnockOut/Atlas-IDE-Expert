/// <summary>Kommentare in YouTrack mit begrenzter Sichtbarkeit schreiben und die Gruppen dafür lesen (#2436).</summary>
/// <remarks>
/// - Gruppen: GET /api/groups?fields=id,name,allUsersGroup nennt die Gruppen, die der Benutzer sehen darf. Das braucht
///   „Gruppen lesen“ oder „Projekt bearbeiten“; ohne antwortet YouTrack mit 403. Dann bleibt das Team des Projekts
///   (/api/admin/projects/&lt;Kürzel&gt;?fields=team(id,name), ab YouTrack 2026.1), beim Schreiben das des Projekts
///   aus der Kennung. Kennt der Server auch das nicht, ist die Liste leer und kein Fehler: Zur Wahl stehen dann die
///   Gruppen, die schon an Kommentaren stehen. Eine Liste genau der wählbaren Gruppen gibt es in der Schnittstelle
///   nicht. 401 heißt „nicht angemeldet“ und ist ein Fehler.
/// - Schreiben: Ein Befehl kann die Sichtbarkeit nicht setzen (die Gruppen sind dort schreibgeschützt). Ein
///   beschränkter Kommentar geht deshalb einzeln über …/comments hinaus, vor der Änderung wie bei Übergängen und bei
///   GitHub: Scheitert er, bleibt das Issue unverändert. Scheitert erst die Änderung, nennt das Ergebnis den
///   Kommentar (CommentWritten), damit ihn eine Wiederholung nicht noch einmal schreibt.
/// - Ist nur der Name der Gruppe bekannt (Vorgabe aus den Einstellungen), wird sie zuerst gesucht. Findet sie sich
///   nicht, passiert gar nichts, auch keine Änderung am Issue.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackComments;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>Lesen der Gruppen und Schreiben an sie.</summary>
  TAtlasYouTrackComments = class
  strict private
    /// <summary>AText von AUrl lesen; gescheitert mit dem HTTP-Status, auch bei allem außer 200.</summary>
    class function ReadText(const ACall: TAtlasTrackerCall; const AUrl: string; ATimeoutMs: Integer;
      out AText: string): TAtlasTrackerWriteResult; static;
    /// <summary>Gruppen, die der Benutzer sieht; Ok mit leerer Liste, wenn er keine sehen darf.</summary>
    class function ReadGroups(const ACall: TAtlasTrackerCall;
      out AGroups: TArray<TAtlasCommentGroup>): TAtlasTrackerWriteResult; static;
  public
    /// <summary>Siehe IAtlasTrackerCommentGroups.CommentGroups.</summary>
    class function Groups(const ACall: TAtlasTrackerCall; out AGroups: TArray<TAtlasCommentGroup>;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>AResolved ist AAudience für AKey mit der Kennung der Gruppe; False mit AFailure, wenn es sie nicht gibt
    /// oder das Lesen scheitert.</summary>
    class function Resolve(const ACall: TAtlasTrackerCall; const AKey: string; const AAudience: TAtlasCommentAudience;
      out AResolved: TAtlasCommentAudience; out AFailure: TAtlasTrackerWriteResult): Boolean; static;
    /// <summary>AChange auf AKey anwenden, den Kommentar nur für AChange.Audience sichtbar.</summary>
    class function Apply(const ACall: TAtlasTrackerCall; const AKey: string;
      const AChange: TAtlasTrackerWrite): TAtlasTrackerWriteResult; static;
  end;

  /// <summary>Gruppen als Teil des Anbieters, der auch die Referenzen zählt.</summary>
  TAtlasYouTrackGroupsPart = class(TAggregatedObject, IAtlasTrackerCommentGroups)
  strict private
    /// <summary>Vorgabe je Projekt; nil = immer für alle.</summary>
    FDefaults: IAtlasCommentDefaults;
  public
    /// <summary>Teil von AOwner mit den Vorgaben ADefaults (nil = keine).</summary>
    constructor Create(const AOwner: IInterface; const ADefaults: IAtlasCommentDefaults);
    /// <inheritdoc/>
    function CommentGroups(const ACall: TAtlasTrackerCall; out AGroups: TArray<TAtlasCommentGroup>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function DefaultGroup(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <inheritdoc/>
    function ResolveAudience(const ACall: TAtlasTrackerCall; const AKey: string; const AWanted: TAtlasCommentAudience;
      out AResolved: TAtlasCommentAudience; out AFailure: TAtlasTrackerWriteResult): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackVisibility,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

const
  /// <summary>Gruppen, die der Benutzer sehen darf; ohne $top kommen höchstens 42.</summary>
  cGroupsPath = '/api/groups?fields=id,name,allUsersGroup&$top=500';
  /// <summary>Team des Projekts.</summary>
  cTeamPath = '/api/admin/projects/%s?fields=team(id,name)';

/// <summary>Der Server zeigt die Gruppen nicht: kein Recht (403) oder den Endpunkt gibt es nicht. 401 gehört nicht
/// dazu: Der Zugang ist abgelehnt.</summary>
function Hidden(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := (AResult.Status = TAtlasHttpStatus.cForbidden) or (AResult.Status = TAtlasHttpStatus.cNotFound) or
    (AResult.Status = TAtlasHttpStatus.cBadRequest);
end;

{ TAtlasYouTrackComments }

class function TAtlasYouTrackComments.ReadText(const ACall: TAtlasTrackerCall; const AUrl: string;
  ATimeoutMs: Integer; out AText: string): TAtlasTrackerWriteResult;
var
  mStatus: Integer;
  mError: TAtlasCiFetchError;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  if not ACall.Transport.Get(AUrl, ATimeoutMs, mStatus, AText, mError) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(mError, 0, ''));
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasYouTrackApi.ErrorOfStatus(mStatus), mStatus, '');
  end;
end;

class function TAtlasYouTrackComments.ReadGroups(const ACall: TAtlasTrackerCall;
  out AGroups: TArray<TAtlasCommentGroup>): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mText: string;
begin
  AGroups := nil;
  if (ACall.Target.Server = '') or (ACall.Transport = nil) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mWatch := TStopwatch.StartNew;
  Result := ReadText(ACall, ACall.Target.Url + cGroupsPath, ACall.TimeoutMs, mText);
  if Hidden(Result) and (ACall.Target.Project <> '') then
  begin
    Result := ReadText(ACall, ACall.Target.Url +
      Format(cTeamPath, [TTextUris.PercentEncode(ACall.Target.Project)]),
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs), mText);
  end;
  if Hidden(Result) then
  begin
    Exit(TAtlasTrackerWriteResult.Ok);
  end;
  if Result.Succeeded and not TAtlasYouTrackVisibilityJson.ParseGroups(mText, AGroups) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, '');
  end;
end;

class function TAtlasYouTrackComments.Groups(const ACall: TAtlasTrackerCall;
  out AGroups: TArray<TAtlasCommentGroup>; out AError: TAtlasCiFetchError): Boolean;
var
  mRead: TAtlasTrackerWriteResult;
begin
  mRead := ReadGroups(ACall, AGroups);
  AError := mRead.Error;
  Result := mRead.Succeeded;
end;

class function TAtlasYouTrackComments.Resolve(const ACall: TAtlasTrackerCall; const AKey: string;
  const AAudience: TAtlasCommentAudience; out AResolved: TAtlasCommentAudience;
  out AFailure: TAtlasTrackerWriteResult): Boolean;
var
  mCall: TAtlasTrackerCall;
  mGroups: TArray<TAtlasCommentGroup>;
  mGroup: TAtlasCommentGroup;
begin
  AResolved := AAudience;
  AFailure := TAtlasTrackerWriteResult.Ok;
  if not AAudience.Limited or (AAudience.Group.Id <> '') then
  begin
    Exit(True);
  end;
  mCall := ACall;
  mCall.Target := TAtlasYouTrackApi.TargetOfKey(ACall.Target, AKey);
  AFailure := ReadGroups(mCall, mGroups);
  if not AFailure.Succeeded then
  begin
    Exit(False);
  end;
  for mGroup in mGroups do
  begin
    if mGroup.SameAs(AAudience.Group) then
    begin
      AResolved := TAtlasCommentAudience.Only(mGroup);
      Exit(True);
    end;
  end;
  AFailure := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, '');
  AFailure.MissingGroup := AAudience.Group.Name;
  Result := False;
end;

class function TAtlasYouTrackComments.Apply(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasTrackerWrite): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mChange: TAtlasTrackerWrite;
  mAudience: TAtlasCommentAudience;
  mIgnored: string;
begin
  if (Trim(AChange.Comment) = '') or not AChange.Audience.Limited then
  begin
    Exit(TAtlasYouTrackApi.ApplyChange(ACall.Target, ACall.Transport, AKey, AChange, ACall.TimeoutMs));
  end;
  mWatch := TStopwatch.StartNew;
  if not Resolve(ACall, AKey, AChange.Audience, mAudience, Result) then
  begin
    Exit;
  end;
  Result := TAtlasYouTrackApi.PostText(TAtlasTrackerCall.Create(ACall.Target, ACall.Transport,
    TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs)), TAtlasYouTrackApi.CommentsUrl(ACall.Target, AKey),
    TAtlasYouTrackVisibilityJson.CommentJson(AChange.Comment, mAudience), mIgnored);
  if Result.Succeeded then
  begin
    mChange := AChange;
    mChange.Comment := '';
    Result := TAtlasYouTrackApi.ApplyChange(ACall.Target, ACall.Transport, AKey, mChange,
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs));
    Result.CommentWritten := not Result.Succeeded;
  end;
end;

{ TAtlasYouTrackGroupsPart }

constructor TAtlasYouTrackGroupsPart.Create(const AOwner: IInterface; const ADefaults: IAtlasCommentDefaults);
begin
  inherited Create(AOwner);
  FDefaults := ADefaults;
end;

function TAtlasYouTrackGroupsPart.CommentGroups(const ACall: TAtlasTrackerCall;
  out AGroups: TArray<TAtlasCommentGroup>; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackComments.Groups(ACall, AGroups, AError);
end;

function TAtlasYouTrackGroupsPart.DefaultGroup(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if FDefaults <> nil then
  begin
    Result := FDefaults.GroupFor(ATarget, AKey);
  end;
end;

function TAtlasYouTrackGroupsPart.ResolveAudience(const ACall: TAtlasTrackerCall; const AKey: string;
  const AWanted: TAtlasCommentAudience; out AResolved: TAtlasCommentAudience;
  out AFailure: TAtlasTrackerWriteResult): Boolean;
begin
  Result := TAtlasYouTrackComments.Resolve(ACall, AKey, AWanted.OrDefault(DefaultGroup(ACall.Target, AKey)), AResolved,
    AFailure);
end;

end.
