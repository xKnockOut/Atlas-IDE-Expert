/// <summary>Kommentare in YouTrack mit begrenzter Sichtbarkeit schreiben und die Gruppen dafür lesen (#2436).</summary>
/// <remarks>
/// - Gruppen: GET /api/groups?fields=id,name,allUsersGroup nennt die Gruppen, die der Benutzer sehen darf. Das braucht
///   „Gruppen lesen“ oder „Projekt bearbeiten“; ohne antwortet YouTrack mit 403. Dann bleibt das Team des Projekts
///   (/api/admin/projects/&lt;Kürzel&gt;?fields=team(id,name), ab YouTrack 2026.1). Kennt der Server auch das nicht,
///   ist die Liste leer und kein Fehler: Zur Wahl stehen dann die Gruppen, die schon an Kommentaren stehen. Eine Liste
///   genau der wählbaren Gruppen gibt es in der Schnittstelle nicht.
/// - Schreiben: Ein Befehl kann die Sichtbarkeit nicht setzen (die Gruppen sind dort schreibgeschützt). Ein
///   beschränkter Kommentar geht deshalb einzeln über …/comments hinaus, vor der Änderung wie bei Übergängen und bei
///   GitHub: Scheitert er, bleibt das Issue unverändert.
/// - Ist nur der Name der Gruppe bekannt (Vorgabe aus den Einstellungen), wird sie zuerst gesucht. Findet sie sich
///   nicht, passiert gar nichts, auch keine Änderung am Issue.</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackComments;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>Lesen der Gruppen und Schreiben an sie.</summary>
  TAtlasYouTrackComments = class
  public
    /// <summary>Siehe IAtlasTrackerCommentGroups.CommentGroups.</summary>
    class function Groups(const ACall: TAtlasTrackerCall; out AGroups: TArray<TAtlasCommentGroup>;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>AResolved ist AAudience mit der Kennung der Gruppe; False mit AFailure, wenn es sie nicht gibt oder das
    /// Lesen scheitert.</summary>
    class function Resolve(const ACall: TAtlasTrackerCall; const AAudience: TAtlasCommentAudience;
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
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackVisibility,
  Atlas.IDE.Tracker.Issues.YouTrackApi;

const
  /// <summary>Gruppen, die der Benutzer sehen darf; ohne $top kommen höchstens 42.</summary>
  cGroupsPath = '/api/groups?fields=id,name,allUsersGroup&$top=500';
  /// <summary>Team des Projekts.</summary>
  cTeamPath = '/api/admin/projects/%s?fields=team(id,name)';

/// <summary>Der Server zeigt die Gruppen nicht: kein Recht oder den Endpunkt gibt es nicht.</summary>
function Hidden(AError: TAtlasCiFetchError): Boolean;
begin
  Result := AError in [TAtlasCiFetchError.Unauthorized, TAtlasCiFetchError.NotFound, TAtlasCiFetchError.Invalid];
end;

{ TAtlasYouTrackComments }

class function TAtlasYouTrackComments.Groups(const ACall: TAtlasTrackerCall;
  out AGroups: TArray<TAtlasCommentGroup>; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mText: string;
begin
  AGroups := nil;
  AError := TAtlasCiFetchError.NotConfigured;
  if (ACall.Target.Server = '') or (ACall.Transport = nil) then
  begin
    Exit(False);
  end;
  mWatch := TStopwatch.StartNew;
  Result := TAtlasYouTrackApi.GetText(ACall.Transport, ACall.Target.Url + cGroupsPath, ACall.TimeoutMs, mText, AError);
  if not Result and Hidden(AError) and (ACall.Target.Project <> '') then
  begin
    Result := TAtlasYouTrackApi.GetText(ACall.Transport, ACall.Target.Url +
      Format(cTeamPath, [TTextUris.PercentEncode(ACall.Target.Project)]),
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs), mText, AError);
  end;
  if not Result then
  begin
    Exit(Hidden(AError));
  end;
  Result := TAtlasYouTrackVisibilityJson.ParseGroups(mText, AGroups);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

class function TAtlasYouTrackComments.Resolve(const ACall: TAtlasTrackerCall;
  const AAudience: TAtlasCommentAudience; out AResolved: TAtlasCommentAudience;
  out AFailure: TAtlasTrackerWriteResult): Boolean;
var
  mGroups: TArray<TAtlasCommentGroup>;
  mGroup: TAtlasCommentGroup;
  mError: TAtlasCiFetchError;
begin
  AResolved := AAudience;
  AFailure := TAtlasTrackerWriteResult.Ok;
  if not AAudience.Limited or (AAudience.Group.Id <> '') then
  begin
    Exit(True);
  end;
  if not Groups(ACall, mGroups, mError) then
  begin
    AFailure := TAtlasTrackerWriteResult.Failed(mError, 0, '');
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
begin
  if (Trim(AChange.Comment) = '') or not AChange.Audience.Limited then
  begin
    Exit(TAtlasYouTrackApi.ApplyChange(ACall.Target, ACall.Transport, AKey, AChange, ACall.TimeoutMs));
  end;
  mWatch := TStopwatch.StartNew;
  if not Resolve(ACall, AChange.Audience, mAudience, Result) then
  begin
    Exit;
  end;
  Result := TAtlasYouTrackApi.PostText(ACall.Transport, TAtlasYouTrackApi.CommentsUrl(ACall.Target, AKey),
    TAtlasYouTrackVisibilityJson.CommentJson(AChange.Comment, mAudience),
    TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs));
  if Result.Succeeded then
  begin
    mChange := AChange;
    mChange.Comment := '';
    Result := TAtlasYouTrackApi.ApplyChange(ACall.Target, ACall.Transport, AKey, mChange,
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs));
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

end.
