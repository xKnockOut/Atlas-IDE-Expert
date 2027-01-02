/// <summary>Stimmen und Reaktionen bei YouTrack lesen und schreiben.</summary>
/// <remarks>
/// Stimmen und Reaktionen (#2457), ohne VCL und ohne Netz testbar.
/// - Stimmen kommen mit dem Issue: votes, voters für die eigene, reporter(login) für das eigene Issue. hasVote gilt
///   auch, wenn die eigene Stimme an einem Duplikat steht; „unvote“ nimmt sie hier nicht zurück. Wer wo abgestimmt
///   hat, nennen original(login) und duplicate(user(login)); ohne das Recht darauf fehlen sie.
///   Geschrieben wird mit dem Befehl „vote“ bzw. „unvote“ über POST &lt;url&gt;/api/commands. YouTrack liest Befehle in
///   seiner Systemsprache und lehnt fremde ab (400): zuerst die erkannte Sprache, danach einmal die andere. Für das
///   eigene Issue lehnt YouTrack den Befehl immer ab.
/// - Reaktionen kommen mit den Kommentaren: reactions(id,reaction,author(login,fullName)), je Person ein Eintrag; hier
///   je Name zusammengefasst. Hinzu mit POST &lt;url&gt;/api/issues/&lt;Kennung&gt;/comments/&lt;ID&gt;/reactions
///   {"reaction": "thumbs-up"}, weg mit DELETE …/reactions/&lt;ID der eigenen&gt;.
/// - Was davon das eigene ist, entscheidet der Anmeldename (TAtlasYouTrackApi.OwnLogin); ohne ihn gilt nur
///   hasVote.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackReactions;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Reactions;

type
  /// <summary>Liest und schreibt Stimmen und Reaktionen; ohne Zustand.</summary>
  TAtlasYouTrackReactions = class
  public const
    /// <summary>Höchstens so viele Namen je Reaktion für den Tooltip.</summary>
    cMaxPeople = 10;
  public
    /// <summary>Siehe IAtlasTrackerReactions.ReactionNames.</summary>
    class function Names: TArray<string>; static;
    /// <summary>Stimmen des Issues AIssue für den Benutzer AMe ('' unbekannt).</summary>
    class function VotesOf(AIssue: TJSONObject; const AMe: string): TAtlasTrackerVotes; static;
    /// <summary>Reaktionen des Kommentars AComment, je Name eine, in der Reihenfolge ihres ersten Eintrags; eigene
    /// die von AMe ('' unbekannt).</summary>
    class function ReactionsOf(AComment: TJSONObject; const AMe: string): TArray<TAtlasTrackerReaction>; static;
    /// <summary>Adresse der Reaktionen am Kommentar ACommentId von AKey; '' bei ungültiger Kennung oder ohne Server.
    /// </summary>
    class function ReactionsUrl(const ATarget: TAtlasTrackerTarget; const AKey, ACommentId: string): string; static;
    /// <summary>Siehe IAtlasTrackerReactions.Vote.</summary>
    class function Vote(const ACall: TAtlasTrackerCall; const AKey: string; AOn: Boolean): TAtlasTrackerWriteResult;
      static;
    /// <summary>Siehe IAtlasTrackerReactions.React. NotFound ohne Anfrage, wenn beim Entfernen OwnId fehlt.</summary>
    class function React(const ACall: TAtlasTrackerCall; const AKey: string; const AComment: TAtlasTrackerComment;
      const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult; static;
  end;

  /// <summary>Stimmen und Reaktionen als Teil des Anbieters, der auch die Referenzen zählt.</summary>
  TAtlasYouTrackReactionsPart = class(TAggregatedObject, IAtlasTrackerReactions)
  public
    /// <inheritdoc/>
    function ReactionNames: TArray<string>;
    /// <inheritdoc/>
    function Vote(const ACall: TAtlasTrackerCall; const AKey: string; AOn: Boolean): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function React(const ACall: TAtlasTrackerCall; const AKey: string; const AComment: TAtlasTrackerComment;
      const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
  end;

implementation

uses
  System.Diagnostics,
  System.Math,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Contract.Templates;

{ TAtlasYouTrackReactions }

class function TAtlasYouTrackReactions.Names: TArray<string>;
begin
  Result := TArray<string>.Create('thumbs-up', 'thumbs-down', 'red-heart', 'clapping', 'congratulations', 'joy',
    'surprised', 'tears', 'rocket', 'eyes', 'question', '100', 'ok', 'thanks', 'plus-one', 'minus-one', 'yes', 'no',
    'glad');
end;

/// <summary>Ist die Person AUser der angemeldete Benutzer AMe? Ohne Anmeldenamen nie.</summary>
function IsMe(AUser: TJSONObject; const AMe: string): Boolean;
begin
  Result := (AMe <> '') and SameText(TJsonRead.TrimmedText(AUser, 'login'), AMe);
end;

/// <summary>Hat AMe nur an einem Duplikat abgestimmt? AVoters: "voters" des Issues; ohne genannte Personen False.
/// </summary>
function VotedOnDuplicate(AVoters: TJSONObject; const AMe: string): Boolean;
var
  mVote: TJSONObject;
begin
  Result := False;
  for mVote in TJsonRead.Objects(AVoters, 'duplicate') do
  begin
    Result := Result or IsMe(TJsonRead.Obj(mVote, 'user'), AMe);
  end;
  for mVote in TJsonRead.Objects(AVoters, 'original') do
  begin
    Result := Result and not IsMe(mVote, AMe);
  end;
end;

class function TAtlasYouTrackReactions.VotesOf(AIssue: TJSONObject; const AMe: string): TAtlasTrackerVotes;
var
  mVoters: TJSONObject;
begin
  Result := Default(TAtlasTrackerVotes);
  if TJsonRead.Value(AIssue, 'votes') is TJSONNumber then
  begin
    mVoters := TJsonRead.Obj(AIssue, 'voters');
    Result.Known := True;
    Result.Count := Max(0, TJsonRead.Int(AIssue, 'votes'));
    Result.Own := TJsonRead.Flag(mVoters, 'hasVote');
    Result.OwnKnown := TJsonRead.Value(mVoters, 'hasVote') is TJSONBool;
    Result.OnDuplicate := Result.Own and VotedOnDuplicate(mVoters, AMe);
    Result.Mine := IsMe(TJsonRead.Obj(AIssue, 'reporter'), AMe);
    Result.MineKnown := AMe <> '';
  end;
end;

/// <summary>Stelle der Reaktion AName in AReactions, -1 ohne.</summary>
function IndexOfName(const AReactions: TArray<TAtlasTrackerReaction>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AReactions) do
  begin
    if AReactions[mIndex].Name = AName then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Eintrag AItem (eine Person) an AReactions; ohne Namen der Reaktion nichts.</summary>
procedure AddReaction(AItem: TJSONObject; const AMe: string; var AReactions: TArray<TAtlasTrackerReaction>);
var
  mName, mPerson: string;
  mIndex: Integer;
begin
  mName := TJsonRead.TrimmedText(AItem, 'reaction');
  if mName = '' then
  begin
    Exit;
  end;
  mIndex := IndexOfName(AReactions, mName);
  if mIndex < 0 then
  begin
    mIndex := Length(AReactions);
    SetLength(AReactions, mIndex + 1);
    AReactions[mIndex] := Default(TAtlasTrackerReaction);
    AReactions[mIndex].Name := mName;
  end;
  Inc(AReactions[mIndex].Count);
  mPerson := TAtlasYouTrackJson.Shorten(TAtlasYouTrackJson.ValueText(TJsonRead.Obj(AItem, 'author')),
    TAtlasTrackerTextLimits.cPerson);
  if (mPerson <> '') and (Length(AReactions[mIndex].People) < TAtlasYouTrackReactions.cMaxPeople) then
  begin
    AReactions[mIndex].People := AReactions[mIndex].People + [mPerson];
  end;
  if IsMe(TJsonRead.Obj(AItem, 'author'), AMe) then
  begin
    AReactions[mIndex].Own := True;
    AReactions[mIndex].OwnId := TJsonRead.TrimmedText(AItem, 'id');
    AReactions[mIndex].OwnName := mPerson;
  end;
end;

class function TAtlasYouTrackReactions.ReactionsOf(AComment: TJSONObject;
  const AMe: string): TArray<TAtlasTrackerReaction>;
var
  mItem: TJSONObject;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AComment, 'reactions') do
  begin
    AddReaction(mItem, AMe, Result);
  end;
end;

class function TAtlasYouTrackReactions.ReactionsUrl(const ATarget: TAtlasTrackerTarget; const AKey,
  ACommentId: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidKey(Trim(AKey)) and
    TAtlasYouTrackJson.ValidKey(ACommentId) then
  begin
    Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '/comments/' + ACommentId + '/reactions';
  end;
end;

/// <summary>Befehl zum Abstimmen (AOn) bzw. Zurücknehmen in der Systemsprache ALanguage.</summary>
function VoteCommand(const ALanguage: string; AOn: Boolean): string;
const
  cEnglish: array[Boolean] of string = ('unvote', 'vote');
  cGerman: array[Boolean] of string = ('Stimme zurücknehmen', 'Stimme abgeben'); // german-ok: Befehl
begin
  if ALanguage = TAtlasTrackerTemplate.cGerman then
  begin
    Result := cGerman[AOn];
  end
  else
  begin
    Result := cEnglish[AOn];
  end;
end;

class function TAtlasYouTrackReactions.Vote(const ACall: TAtlasTrackerCall; const AKey: string;
  AOn: Boolean): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mLanguages: TArray<string>;
  mIndex: Integer;
  mTried: TAtlasTrackerWriteResult;
  mIgnored: string;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
  if (ACall.Target.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  mLanguages := TAtlasYouTrackApi.QueryLanguages(ACall.Target.Language);
  for mIndex := 0 to High(mLanguages) do
  begin
    mTried := TAtlasYouTrackApi.PostText(TAtlasYouTrackApi.Later(ACall, mWatch), ACall.Target.Url + '/api/commands',
      TAtlasYouTrackBodies.CommandJson(AKey, VoteCommand(mLanguages[mIndex], AOn), ''), mIgnored);
    if (mIndex = 0) or (mTried.Status <> TAtlasHttpStatus.cBadRequest) then
    begin
      // Lehnt YouTrack beide ab, nennt die Ablehnung in der erkannten Sprache den Grund.
      Result := mTried;
    end;
    if mTried.Status <> TAtlasHttpStatus.cBadRequest then
    begin
      Break;
    end;
  end;
end;

class function TAtlasYouTrackReactions.React(const ACall: TAtlasTrackerCall; const AKey: string;
  const AComment: TAtlasTrackerComment; const AReaction: TAtlasTrackerReaction;
  AOn: Boolean): TAtlasTrackerWriteResult;
var
  mUrl, mIgnored: string;
begin
  mUrl := ReactionsUrl(ACall.Target, AKey, AComment.Id);
  if (mUrl = '') or (Trim(AReaction.Name) = '') then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
  end
  else if AOn then
  begin
    Result := TAtlasYouTrackApi.PostText(ACall, mUrl + '?fields=id', '{"reaction":' +
      TJsonText.Quote(Trim(AReaction.Name)) + '}', mIgnored);
  end
  else if not TAtlasYouTrackJson.ValidKey(AReaction.OwnId) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 0, '');
  end
  else
  begin
    Result := TAtlasYouTrackApi.SendText(ACall, 'DELETE', mUrl + '/' + AReaction.OwnId, '', mIgnored);
  end;
end;

{ TAtlasYouTrackReactionsPart }

function TAtlasYouTrackReactionsPart.ReactionNames: TArray<string>;
begin
  Result := TAtlasYouTrackReactions.Names;
end;

function TAtlasYouTrackReactionsPart.Vote(const ACall: TAtlasTrackerCall; const AKey: string;
  AOn: Boolean): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackReactions.Vote(ACall, AKey, AOn);
end;

function TAtlasYouTrackReactionsPart.React(const ACall: TAtlasTrackerCall; const AKey: string;
  const AComment: TAtlasTrackerComment; const AReaction: TAtlasTrackerReaction;
  AOn: Boolean): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackReactions.React(ACall, AKey, AComment, AReaction, AOn);
end;

end.
