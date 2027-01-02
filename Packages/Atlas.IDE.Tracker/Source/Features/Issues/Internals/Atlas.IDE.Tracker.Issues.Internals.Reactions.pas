/// <summary>Reaktionen und Stimmen (#2457) ohne VCL: Zeichen je Name, Personen im Tooltip und der Stand, den das
/// Fenster nach einem Klick sofort zeigt.</summary>
/// <remarks>
/// YouTrack und GitHub benennen Reaktionen verschieden ("thumbs-up", "+1"); beide bekommen dasselbe Zeichen. Ein
/// unbekannter Name bleibt als Text stehen, damit keine Reaktion fehlt. Der sofort gezeigte Stand gilt nur, bis der
/// Tracker geantwortet hat; danach zählt der neu gelesene.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Reactions;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Ein Klick des angemeldeten Benutzers: abstimmen, reagieren oder eins davon zurücknehmen.</summary>
  TAtlasReactionChange = record
    /// <summary>Stimme für das Issue; sonst Reaktion auf einen Kommentar.</summary>
    IsVote: Boolean;
    /// <summary>Kommentar (ID beim Tracker); bei einer Stimme ''.</summary>
    CommentId: string;
    /// <summary>Name der Reaktion beim Tracker; bei einer Stimme ''.</summary>
    Name: string;
    /// <summary>Abstimmen bzw. reagieren; False = zurücknehmen.</summary>
    Adds: Boolean;
    /// <summary>Für das Issue stimmen (AAdds) bzw. die eigene Stimme zurücknehmen.</summary>
    class function Vote(AAdds: Boolean): TAtlasReactionChange; static;
    /// <summary>Auf den Kommentar ACommentId mit AName reagieren (AAdds) bzw. die eigene Reaktion entfernen.</summary>
    class function Reaction(const ACommentId, AName: string; AAdds: Boolean): TAtlasReactionChange; static;
    /// <summary>Betrifft AOther dieselbe Stimme bzw. dieselbe Reaktion am selben Kommentar, gleich in welche
    /// Richtung?</summary>
    function SameTarget(const AOther: TAtlasReactionChange): Boolean;
  end;

  /// <summary>Anzeige von Reaktionen und Stimmen, und was ein Klick daran ändert.</summary>
  TAtlasReactions = class
  public const
    /// <summary>Höchstens so viele Namen nennt Hint.</summary>
    cMaxPeople = 10;
  public
    /// <summary>Zeichen zum Namen AName einer Reaktion (ohne Groß-/Kleinschreibung); unbekannt = AName.</summary>
    class function Symbol(const AName: string): string; static;
    /// <summary>Personen einer Reaktion: „Anna, Ben und 3 weitere“; ohne bekannte Namen „4 Personen“, ohne Personen
    /// ''.</summary>
    class function Hint(const AReaction: TAtlasTrackerReaction): string; static;
    /// <summary>AReactions, nachdem der angemeldete Benutzer mit AName reagiert (AOn) bzw. seine Reaktion entfernt
    /// hat; ohne Personen fällt sie weg. Eine neue Reaktion kommt ans Ende. AMe: sein Name wie in People, '' =
    /// unbekannt. AReactions selbst bleibt unverändert.</summary>
    class function Toggled(const AReactions: TArray<TAtlasTrackerReaction>; const AName: string; AOn: Boolean;
      const AMe: string): TArray<TAtlasTrackerReaction>; static;
    /// <summary>AVotes, nachdem der angemeldete Benutzer abgestimmt (AOn) bzw. seine Stimme zurückgenommen hat;
    /// unverändert, wo man nicht abstimmen kann (TAtlasTrackerVotes.CanVote).</summary>
    class function ToggledVotes(const AVotes: TAtlasTrackerVotes; AOn: Boolean): TAtlasTrackerVotes; static;
    /// <summary>Kommentar in ADetails, den AChange betrifft, und seine Reaktion mit diesem Namen (ohne eine solche nur
    /// der Name); False ohne den Kommentar und bei einer Stimme.</summary>
    class function Find(const ADetails: TAtlasTrackerDetails; const AChange: TAtlasReactionChange;
      out AComment: TAtlasTrackerComment; out AReaction: TAtlasTrackerReaction): Boolean; static;
    /// <summary>Würde AChange an ADetails etwas ändern? False auch, wo man nicht abstimmen kann
    /// (TAtlasTrackerVotes.CanVote), und ohne den Kommentar.</summary>
    class function Alters(const ADetails: TAtlasTrackerDetails; const AChange: TAtlasReactionChange): Boolean; static;
    /// <summary>Steht AChange schon in ADetails? False auch, wo sich das nicht sagen lässt: ohne den Kommentar und wo
    /// man nicht abstimmen kann.</summary>
    class function Holds(const ADetails: TAtlasTrackerDetails; const AChange: TAtlasReactionChange): Boolean; static;
    /// <summary>ADetails, nachdem der angemeldete Benutzer AChange getan hat; AMe wie bei Toggled. ADetails selbst
    /// bleibt unverändert.</summary>
    class function Changed(const ADetails: TAtlasTrackerDetails; const AChange: TAtlasReactionChange;
      const AMe: string): TAtlasTrackerDetails; static;
    /// <summary>Name des mit ALogin angemeldeten Benutzers, wie People ihn nennt: aus einer eigenen Reaktion oder einem
    /// eigenen Kommentar in ADetails; sonst ALogin, wenn der Tracker Anmeldenamen zeigt (AShowsLogins), und ''.
    /// </summary>
    class function PersonName(const ADetails: TAtlasTrackerDetails; const ALogin: string;
      AShowsLogins: Boolean): string; static;
    /// <summary>Stimmen für den Zwischenspeicher, in dem bisher ACached steht: die aus AFresh. Ohne Kommentare gefragt,
    /// weiß der Tracker oft weniger; was er dann nicht sicher sagt (OwnKnown, MineKnown), bleibt aus ACached.
    /// </summary>
    class function KeptVotes(const AFresh, ACached: TAtlasTrackerDetails): TAtlasTrackerVotes; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

type
  /// <summary>Zeichen zu einem Namen beim Tracker.</summary>
  TNamedSymbol = record
    /// <summary>Name beim Tracker.</summary>
    Name: string;
    /// <summary>Zeichen, über U+FFFF als Ersatzzeichenpaar.</summary>
    Symbol: string;
  end;

const
  /// <summary>Zeichen je Name: zuerst die von YouTrack, dann die von GitHub.</summary>
  cSymbols: array[0..24] of TNamedSymbol = (
    (Name: 'thumbs-up'; Symbol: #$D83D#$DC4D),
    (Name: 'thumbs-down'; Symbol: #$D83D#$DC4E),
    (Name: 'red-heart'; Symbol: #$2764),
    (Name: 'clapping'; Symbol: #$D83D#$DC4F),
    (Name: 'congratulations'; Symbol: #$D83C#$DF89),
    (Name: 'joy'; Symbol: #$D83D#$DE02),
    (Name: 'surprised'; Symbol: #$D83D#$DE2E),
    (Name: 'tears'; Symbol: #$D83D#$DE22),
    (Name: 'rocket'; Symbol: #$D83D#$DE80),
    (Name: 'eyes'; Symbol: #$D83D#$DC40),
    (Name: 'question'; Symbol: #$2753),
    (Name: '100'; Symbol: #$D83D#$DCAF),
    (Name: 'ok'; Symbol: #$D83D#$DC4C),
    (Name: 'thanks'; Symbol: #$D83D#$DE4F),
    (Name: 'plus-one'; Symbol: '+1'),
    (Name: 'minus-one'; Symbol: #$2212'1'),
    (Name: 'yes'; Symbol: #$2705),
    (Name: 'no'; Symbol: #$274C),
    (Name: 'glad'; Symbol: #$D83D#$DE0A),
    (Name: '+1'; Symbol: #$D83D#$DC4D),
    (Name: '-1'; Symbol: #$D83D#$DC4E),
    (Name: 'laugh'; Symbol: #$D83D#$DE04),
    (Name: 'hooray'; Symbol: #$D83C#$DF89),
    (Name: 'confused'; Symbol: #$D83D#$DE15),
    (Name: 'heart'; Symbol: #$2764));
  /// <summary>Trennt die Namen im Tooltip.</summary>
  cNameSeparator = ', ';

/// <summary>Index der Reaktion AName in AReactions (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
function IndexOfName(const AReactions: TArray<TAtlasTrackerReaction>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AReactions) do
  begin
    if SameText(AReactions[mIndex].Name, AName) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

/// <summary>Index des Kommentars ACommentId in AComments; -1 ohne, auch bei '' (alter Zwischenspeicher).</summary>
function IndexOfComment(const AComments: TArray<TAtlasTrackerComment>; const ACommentId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AComments) do
  begin
    if (ACommentId <> '') and (AComments[mIndex].Id = ACommentId) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

/// <summary>Namen aus APeople ohne leere und ohne ASkip (ohne Groß-/Kleinschreibung), höchstens AMax.</summary>
function NamesOf(const APeople: TArray<string>; const ASkip: string; AMax: Integer): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in APeople do
  begin
    if (Trim(mName) <> '') and not SameText(mName, ASkip) and (Length(Result) < AMax) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

/// <summary>Nur eine Zahl: „1 Person“ bzw. „4 Personen“; '' bei 0.</summary>
function CountText(ACount: Integer): string;
begin
  Result := '';
  if ACount = 1 then
  begin
    Result := Format(TAtlasReactionMessages.Text(TAtlasReactionMessageId.OnePerson), [ACount]);
  end
  else if ACount > 1 then
  begin
    Result := Format(TAtlasReactionMessages.Text(TAtlasReactionMessageId.People), [ACount]);
  end;
end;

/// <summary>Eigene Reaktion in AReaction eintragen; AMe wie bei Toggled.</summary>
procedure AddOwn(var AReaction: TAtlasTrackerReaction; const AMe: string);
begin
  if AReaction.Own then
  begin
    Exit;
  end;
  AReaction.Own := True;
  AReaction.OwnName := AMe;
  Inc(AReaction.Count);
  if AMe <> '' then
  begin
    AReaction.People := NamesOf(AReaction.People, AMe, High(Integer)) + [AMe];
  end;
end;

/// <summary>Eigene Reaktion aus AReaction nehmen; AMe wie bei Toggled.</summary>
procedure RemoveOwn(var AReaction: TAtlasTrackerReaction; const AMe: string);
var
  mName: string;
begin
  if not AReaction.Own then
  begin
    Exit;
  end;
  mName := AReaction.OwnName;
  if mName = '' then
  begin
    mName := AMe;
  end;
  AReaction.Own := False;
  AReaction.OwnId := '';
  AReaction.OwnName := '';
  Dec(AReaction.Count);
  AReaction.People := NamesOf(AReaction.People, mName, High(Integer));
end;

{ TAtlasReactionChange }

class function TAtlasReactionChange.Vote(AAdds: Boolean): TAtlasReactionChange;
begin
  Result := Default(TAtlasReactionChange);
  Result.IsVote := True;
  Result.Adds := AAdds;
end;

class function TAtlasReactionChange.Reaction(const ACommentId, AName: string; AAdds: Boolean): TAtlasReactionChange;
begin
  Result := Default(TAtlasReactionChange);
  Result.CommentId := ACommentId;
  Result.Name := AName;
  Result.Adds := AAdds;
end;

function TAtlasReactionChange.SameTarget(const AOther: TAtlasReactionChange): Boolean;
begin
  Result := (IsVote = AOther.IsVote) and (CommentId = AOther.CommentId) and SameText(Name, AOther.Name);
end;

{ TAtlasReactions }

class function TAtlasReactions.Symbol(const AName: string): string;
var
  mSymbol: TNamedSymbol;
begin
  Result := AName;
  for mSymbol in cSymbols do
  begin
    if SameText(mSymbol.Name, AName) then
    begin
      Result := mSymbol.Symbol;
      Break;
    end;
  end;
end;

class function TAtlasReactions.Hint(const AReaction: TAtlasTrackerReaction): string;
var
  mNames: TArray<string>;
  mCount, mMore, mLast: Integer;
begin
  mNames := NamesOf(AReaction.People, '', cMaxPeople);
  mCount := Max(AReaction.Count, Integer(Length(AReaction.People)));
  mMore := mCount - Integer(Length(mNames));
  mLast := High(mNames);
  if mLast < 0 then
  begin
    Result := CountText(mCount);
  end
  else if mMore > 0 then
  begin
    Result := Format(TAtlasReactionMessages.Text(TAtlasReactionMessageId.AndMore),
      [string.Join(cNameSeparator, mNames), mMore]);
  end
  else if mLast = 0 then
  begin
    Result := mNames[0];
  end
  else
  begin
    Result := Format(TAtlasReactionMessages.Text(TAtlasReactionMessageId.AndLast),
      [string.Join(cNameSeparator, Copy(mNames, 0, mLast)), mNames[mLast]]);
  end;
end;

class function TAtlasReactions.Toggled(const AReactions: TArray<TAtlasTrackerReaction>; const AName: string;
  AOn: Boolean; const AMe: string): TArray<TAtlasTrackerReaction>;
var
  mIndex: Integer;
begin
  Result := Copy(AReactions);
  mIndex := IndexOfName(Result, AName);
  if AOn and (mIndex < 0) then
  begin
    mIndex := Length(Result);
    SetLength(Result, mIndex + 1);
    Result[mIndex].Name := AName;
  end;
  if AOn then
  begin
    AddOwn(Result[mIndex], AMe);
  end
  else if mIndex >= 0 then
  begin
    RemoveOwn(Result[mIndex], AMe);
    if Result[mIndex].Count <= 0 then
    begin
      Delete(Result, mIndex, 1);
    end;
  end;
end;

class function TAtlasReactions.ToggledVotes(const AVotes: TAtlasTrackerVotes; AOn: Boolean): TAtlasTrackerVotes;
begin
  Result := AVotes;
  if AVotes.CanVote and (AVotes.Own <> AOn) then
  begin
    Result.Own := AOn;
    if AOn then
    begin
      Inc(Result.Count);
    end
    else
    begin
      Result.Count := Max(0, Result.Count - 1);
    end;
  end;
end;

class function TAtlasReactions.Find(const ADetails: TAtlasTrackerDetails; const AChange: TAtlasReactionChange;
  out AComment: TAtlasTrackerComment; out AReaction: TAtlasTrackerReaction): Boolean;
var
  mComment, mReaction: Integer;
begin
  AComment := Default(TAtlasTrackerComment);
  AReaction := Default(TAtlasTrackerReaction);
  AReaction.Name := AChange.Name;
  mComment := IndexOfComment(ADetails.Comments, AChange.CommentId);
  Result := mComment >= 0;
  if Result then
  begin
    AComment := ADetails.Comments[mComment];
    mReaction := IndexOfName(AComment.Reactions, AChange.Name);
    if mReaction >= 0 then
    begin
      AReaction := AComment.Reactions[mReaction];
    end;
  end;
end;

class function TAtlasReactions.Alters(const ADetails: TAtlasTrackerDetails;
  const AChange: TAtlasReactionChange): Boolean;
var
  mComment: TAtlasTrackerComment;
  mReaction: TAtlasTrackerReaction;
begin
  if AChange.IsVote then
  begin
    Result := ADetails.Votes.CanVote and (ADetails.Votes.Own <> AChange.Adds);
  end
  else
  begin
    Result := (AChange.Name <> '') and Find(ADetails, AChange, mComment, mReaction) and
      (mReaction.Own <> AChange.Adds);
  end;
end;

class function TAtlasReactions.Holds(const ADetails: TAtlasTrackerDetails;
  const AChange: TAtlasReactionChange): Boolean;
var
  mOpposite: TAtlasReactionChange;
begin
  // Enthalten ist, was sich zurücknehmen ließe.
  mOpposite := AChange;
  mOpposite.Adds := not AChange.Adds;
  Result := Alters(ADetails, mOpposite);
end;

class function TAtlasReactions.Changed(const ADetails: TAtlasTrackerDetails; const AChange: TAtlasReactionChange;
  const AMe: string): TAtlasTrackerDetails;
var
  mIndex: Integer;
begin
  Result := ADetails;
  if AChange.IsVote then
  begin
    Result.Votes := ToggledVotes(ADetails.Votes, AChange.Adds);
    Exit;
  end;
  mIndex := IndexOfComment(ADetails.Comments, AChange.CommentId);
  if mIndex >= 0 then
  begin
    // Eigene Kopie: Dieselben Kommentare halten Fenster und Zwischenspeicher.
    Result.Comments := Copy(ADetails.Comments);
    Result.Comments[mIndex].Reactions := Toggled(ADetails.Comments[mIndex].Reactions, AChange.Name, AChange.Adds, AMe);
  end;
end;

/// <summary>Eigener Name aus den Reaktionen AReactions; '' ohne eigene.</summary>
function OwnNameIn(const AReactions: TArray<TAtlasTrackerReaction>): string;
var
  mReaction: TAtlasTrackerReaction;
begin
  Result := '';
  for mReaction in AReactions do
  begin
    if mReaction.Own and (mReaction.OwnName <> '') then
    begin
      Result := mReaction.OwnName;
      Break;
    end;
  end;
end;

class function TAtlasReactions.PersonName(const ADetails: TAtlasTrackerDetails; const ALogin: string;
  AShowsLogins: Boolean): string;
var
  mComment: TAtlasTrackerComment;
  mReacted, mWrote: string;
begin
  mReacted := '';
  mWrote := '';
  for mComment in ADetails.Comments do
  begin
    if mReacted = '' then
    begin
      mReacted := OwnNameIn(mComment.Reactions);
    end;
    if (ALogin <> '') and SameText(mComment.User.Login, ALogin) then
    begin
      mWrote := mComment.Author;
    end;
  end;
  Result := mReacted;
  if Result = '' then
  begin
    Result := mWrote;
  end;
  if (Result = '') and AShowsLogins then
  begin
    Result := ALogin;
  end;
end;

class function TAtlasReactions.KeptVotes(const AFresh, ACached: TAtlasTrackerDetails): TAtlasTrackerVotes;
begin
  Result := AFresh.Votes;
  if AFresh.CommentsLoaded then
  begin
    Exit;
  end;
  if not Result.Known then
  begin
    Result := ACached.Votes;
    Exit;
  end;
  if not Result.OwnKnown then
  begin
    Result.Own := Result.Own or ACached.Votes.Own;
  end;
  if not Result.MineKnown then
  begin
    Result.Mine := Result.Mine or ACached.Votes.Mine;
    Result.OnDuplicate := Result.Own and ACached.Votes.OnDuplicate;
  end;
end;

end.
