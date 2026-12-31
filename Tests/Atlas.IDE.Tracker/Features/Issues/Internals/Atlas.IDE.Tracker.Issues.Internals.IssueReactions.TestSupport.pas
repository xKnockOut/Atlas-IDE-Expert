/// <summary>Prüfstand der Stimmen und Reaktionen (#2457): Steuerung mit nachgestelltem Tracker, Fenster und
/// Hintergrund.</summary>
/// <remarks>Was in den Hintergrund geht, sammelt eine Warteschlange, bis der Test es ausführt: Reihenfolge und
/// Zeitpunkt der Antworten bestimmt der Test. Laden heißt wie im Fenster: Select, danach Loaded mit dem Stand des
/// Trackers.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueReactions.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Contract.ReactionsView,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.IssueReactions,
  Atlas.IDE.Tracker.Issues.IssueBench.TestSupport,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport;

type
  /// <summary>Tracker, der Stimmen und Reaktionen annimmt oder ablehnt und die Aufrufe mitschreibt.</summary>
  TFakeReactionsTracker = class(TInterfacedObject, IAtlasTrackerReactions)
  public
    /// <summary>Ergebnis jedes Schreibens.</summary>
    Outcome: TAtlasTrackerWriteResult;
    /// <summary>Jedes Schreiben endet mit einer Ausnahme.</summary>
    Raises: Boolean;
    /// <summary>Aufrufe in ihrer Reihenfolge, jeder mit „|“ am Ende.</summary>
    Calls: string;
    /// <summary>Tracker, der alles annimmt.</summary>
    constructor Create;
    /// <summary>Aufruf AText notieren und mit Outcome antworten.</summary>
    function Answer(const ACall: TAtlasTrackerCall; const AText: string): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function ReactionNames: TArray<string>;
    /// <inheritdoc/>
    function Vote(const ACall: TAtlasTrackerCall; const AKey: string; AOn: Boolean): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function React(const ACall: TAtlasTrackerCall; const AKey: string; const AComment: TAtlasTrackerComment;
      const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
  end;

  /// <summary>Teilansicht der Stimmen und Reaktionen, die sich merkt, was sie zeigen soll.</summary>
  TFakeReactionsView = class(TInterfacedObject, IAtlasIssueReactionsView)
  private
    /// <summary>Wünsche an die Steuerung.</summary>
    FEvents: TAtlasIssueReactionsEvents;
  public
    /// <summary>Zuletzt gesetzte Regeln.</summary>
    Rules: TAtlasIssueReactionsRules;
    /// <summary>Nachgereichte Stände in ihrer Reihenfolge, jeder mit „|“ am Ende: „7*“ bzw. „4-1:+1=2*“; der Stern
    /// steht für die eigene Stimme bzw. Reaktion.</summary>
    Shown: string;
    /// <inheritdoc/>
    procedure SetRules(const ARules: TAtlasIssueReactionsRules);
    /// <inheritdoc/>
    procedure ShowVotes(const AVotes: TAtlasTrackerVotes);
    /// <inheritdoc/>
    procedure ShowReactions(const ACommentId: string; const AReactions: TArray<TAtlasTrackerReaction>);
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueReactionsEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueReactionsEvents);
  end;

  /// <summary>Steuerung mit allem, was sie von außen braucht.</summary>
  TAtlasIssueReactionsBench = class(TAtlasIssueBench)
  private
    /// <summary>Dasselbe Fenster wie Window, für die Texte aus ShowError; gehalten von Window.</summary>
    FFakeWindow: TFakeIssueView;
    /// <summary>Quelle der Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Hält Tracker, Teilansichten und Steuerung am Leben.</summary>
    FKeep: TArray<IInterface>;
    /// <summary>Tracker anlegen, der alles annimmt.</summary>
    procedure NewTracker;
    /// <summary>Steuerung anlegen.</summary>
    procedure NewReactions;
    /// <summary>Verbindungen der Steuerung zu diesem Prüfstand.</summary>
    function Hooks: TAtlasIssueReactionsHooks;
    /// <summary>Anbieter und Zugang, wie WithReactions und WithToken sie zulassen.</summary>
    function Source: TAtlasIssueReactionsSource;
  public
    /// <summary>Nachgestellter Tracker.</summary>
    Tracker: TFakeReactionsTracker;
    /// <summary>Teilansicht im Fenster.</summary>
    View: TFakeReactionsView;
    /// <summary>Fenster „Atlas-Issue“; nil = gibt es nicht.</summary>
    Window: IAtlasIssueView;
    /// <summary>Prüfling.</summary>
    Reactions: TAtlasIdeIssueReactions;
    /// <summary>Zwischenspeicher der Vorschau, nur im Speicher.</summary>
    Cache: TAtlasTrackerIssueCache;
    /// <summary>Stand beim Tracker: 6 Stimmen; Kommentar 4-1 mit „+1“ von Ben und dem eigenen „eyes“ (ID 7-3), 4-2 ohne
    /// Reaktion.</summary>
    Details: TAtlasTrackerDetails;
    /// <summary>Der Anbieter kann Stimmen und Reaktionen.</summary>
    WithReactions: Boolean;
    /// <summary>Es gibt ein Token.</summary>
    WithToken: Boolean;
    /// <summary>Grund, warum niemand reagieren darf; '' = keiner.</summary>
    Lock: string;
    /// <summary>Eigener Name wie in People.</summary>
    Me: string;
    /// <summary>Kennungen, die neu geladen werden sollen, jede mit „|“ am Ende.</summary>
    Reloads: string;
    /// <summary>Stand im Zwischenspeicher (Cached), als zuletzt neu geladen werden sollte.</summary>
    CachedAtReload: string;
    /// <summary>Gemeldete Zahlen der Stimmen („ATL-1=7“), jede mit „|“ am Ende.</summary>
    VoteCounts: string;
    /// <summary>Fragen nach Anbieter und Zugang.</summary>
    Connects: Integer;
    /// <summary>Steuerung am offenen Fenster, deutsche Texte, issues.reactions an.</summary>
    constructor Create;
    /// <summary>Stellt Sprache und Einstellungen wieder her.</summary>
    destructor Destroy; override;
    /// <summary>issues.reactions auf AValue.</summary>
    procedure UseSetting(AValue: Boolean);
    /// <summary>AObject bis zum Ende des Prüfstands am Leben halten.</summary>
    procedure KeepAlive(const AObject: IInterface);
    /// <summary>Neues Fenster und die Steuerung daran anbinden.</summary>
    procedure NewWindow;
    /// <summary>Tracker des Issues.</summary>
    function Target: TAtlasTrackerTarget;
    /// <summary>Issue AKey wählen; sein Stand ist noch nicht gelesen.</summary>
    procedure Select(const AKey: string);
    /// <summary>Issue AKey wählen und Details als gelesenen Stand melden, auch in den Zwischenspeicher.</summary>
    procedure Show(const AKey: string);
    /// <summary>Abzeichen der Stimmen anklicken: stimmen (AAdds) bzw. zurücknehmen.</summary>
    procedure ClickVote(AAdds: Boolean);
    /// <summary>Reaktion AName am Kommentar ACommentId anklicken: setzen (AAdds) bzw. entfernen.</summary>
    procedure ClickReaction(const ACommentId, AName: string; AAdds: Boolean);
    /// <summary>Fehlerzeile des Fensters.</summary>
    function Notice: string;
    /// <summary>ADetails, wie die Steuerung sie ins Fenster gibt: Stimmen, dann die Reaktionen am Kommentar 4-1.
    /// </summary>
    function Drawn(const ADetails: TAtlasTrackerDetails): string;
    /// <summary>Stand von AKey im Zwischenspeicher: Stimmen, dann die Reaktionen am Kommentar 4-1; '' ohne.</summary>
    function Cached(const AKey: string): string;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

/// <summary>Reaktion AName von APerson; mit AOwnId ist es die eigene.</summary>
function Reaction(const AName, APerson, AOwnId: string): TAtlasTrackerReaction;
begin
  Result := Default(TAtlasTrackerReaction);
  Result.Name := AName;
  Result.Count := 1;
  Result.Own := AOwnId <> '';
  Result.OwnId := AOwnId;
  Result.People := TArray<string>.Create(APerson);
end;

/// <summary>Stand beim Tracker zum Beginn jedes Tests, siehe TAtlasIssueReactionsBench.Details.</summary>
function BenchDetails: TAtlasTrackerDetails;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Votes.Known := True;
  Result.Votes.Count := 6;
  Result.CommentsLoaded := True;
  SetLength(Result.Comments, 2);
  Result.Comments[0].Id := '4-1';
  SetLength(Result.Comments[0].Reactions, 2);
  Result.Comments[0].Reactions[0] := Reaction('+1', 'Ben', '');
  Result.Comments[0].Reactions[1] := Reaction('eyes', 'Ich', '7-3');
  Result.Comments[1].Id := '4-2';
end;

/// <summary>„*“, wenn AOwn gilt.</summary>
function Star(AOwn: Boolean): string;
begin
  Result := '';
  if AOwn then
  begin
    Result := '*';
  end;
end;

/// <summary>AReactions als „+1=1,eyes=1*“.</summary>
function ReactionsText(const AReactions: TArray<TAtlasTrackerReaction>): string;
var
  mReaction: TAtlasTrackerReaction;
begin
  Result := '';
  for mReaction in AReactions do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mReaction.Name + '=' + IntToStr(mReaction.Count) + Star(mReaction.Own);
  end;
end;

/// <summary>Stimmen von ADetails, dann die Reaktionen am ersten Kommentar.</summary>
function DetailsText(const ADetails: TAtlasTrackerDetails): string;
begin
  Result := IntToStr(ADetails.Votes.Count) + Star(ADetails.Votes.Own) + ' ' +
    ReactionsText(ADetails.Comments[0].Reactions);
end;

{ TFakeReactionsTracker }

constructor TFakeReactionsTracker.Create;
begin
  inherited Create;
  Outcome := TAtlasTrackerWriteResult.Ok;
end;

function TFakeReactionsTracker.Answer(const ACall: TAtlasTrackerCall; const AText: string): TAtlasTrackerWriteResult;
begin
  Calls := Calls + AText;
  if (ACall.Transport = nil) or (ACall.TimeoutMs <= 0) then
  begin
    Calls := Calls + ' ohne Zugang';
  end;
  Calls := Calls + '|';
  if Raises then
  begin
    raise EInvalidOpException.Create('Abbruch');
  end;
  Result := Outcome;
end;

function TFakeReactionsTracker.ReactionNames: TArray<string>;
begin
  Result := TArray<string>.Create('+1', 'eyes', 'rocket');
end;

function TFakeReactionsTracker.Vote(const ACall: TAtlasTrackerCall; const AKey: string;
  AOn: Boolean): TAtlasTrackerWriteResult;
begin
  if AOn then
  begin
    Result := Answer(ACall, 'stimmen ' + AKey);
  end
  else
  begin
    Result := Answer(ACall, 'zurücknehmen ' + AKey);
  end;
end;

function TFakeReactionsTracker.React(const ACall: TAtlasTrackerCall; const AKey: string;
  const AComment: TAtlasTrackerComment; const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
begin
  if AOn then
  begin
    Result := Answer(ACall, 'setzen ' + AKey + ' ' + AComment.Id + ' ' + AReaction.Name);
  end
  else
  begin
    Result := Answer(ACall, 'entfernen ' + AKey + ' ' + AComment.Id + ' ' + AReaction.Name + ' ' + AReaction.OwnId);
  end;
end;

{ TFakeReactionsView }

procedure TFakeReactionsView.SetRules(const ARules: TAtlasIssueReactionsRules);
begin
  Rules := ARules;
end;

procedure TFakeReactionsView.ShowVotes(const AVotes: TAtlasTrackerVotes);
begin
  Shown := Shown + IntToStr(AVotes.Count) + Star(AVotes.Own) + '|';
end;

procedure TFakeReactionsView.ShowReactions(const ACommentId: string;
  const AReactions: TArray<TAtlasTrackerReaction>);
begin
  Shown := Shown + ACommentId + ':' + ReactionsText(AReactions) + '|';
end;

function TFakeReactionsView.GetEvents: TAtlasIssueReactionsEvents;
begin
  Result := FEvents;
end;

procedure TFakeReactionsView.SetEvents(const AEvents: TAtlasIssueReactionsEvents);
begin
  FEvents := AEvents;
end;

{ TAtlasIssueReactionsBench }

constructor TAtlasIssueReactionsBench.Create;
begin
  inherited Create;
  FSettings := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  UseSetting(True);
  WithReactions := True;
  WithToken := True;
  Me := 'Ich';
  Details := BenchDetails;
  Cache := TAtlasTrackerIssueCache.Create('', TTrackerTestEnvironment.Files);
  NewTracker;
  NewReactions;
  NewWindow;
end;

destructor TAtlasIssueReactionsBench.Destroy;
begin
  if Reactions <> nil then
  begin
    Reactions.Stop;
  end;
  DropRuns;
  Window := nil;
  FKeep := nil;
  Cache.Free;
  TAtlasSettings.Use(FSettings);
  TAtlasStrings.Language := FLanguage;
  inherited;
end;

procedure TAtlasIssueReactionsBench.UseSetting(AValue: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesReactions', AValue);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIssueReactionsBench.KeepAlive(const AObject: IInterface);
begin
  FKeep := FKeep + [AObject];
end;

procedure TAtlasIssueReactionsBench.NewTracker;
var
  mTracker: TFakeReactionsTracker;
begin
  mTracker := TFakeReactionsTracker.Create;
  KeepAlive(mTracker);
  Tracker := mTracker;
end;

procedure TAtlasIssueReactionsBench.NewReactions;
var
  mReactions: TAtlasIdeIssueReactions;
begin
  mReactions := TAtlasIdeIssueReactions.Create(Hooks);
  KeepAlive(mReactions);
  Reactions := mReactions;
end;

procedure TAtlasIssueReactionsBench.NewWindow;
var
  mWindow: TFakeIssueView;
  mParts: TAtlasIssueViewParts;
begin
  View := TFakeReactionsView.Create;
  KeepAlive(View);
  mParts := Default(TAtlasIssueViewParts);
  mParts.Reactions := View;
  mWindow := TFakeIssueView.Create;
  mWindow.UseParts(mParts);
  FFakeWindow := mWindow;
  Window := mWindow;
  Reactions.Wire(Window);
end;

function TAtlasIssueReactionsBench.Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud', 'ATL', '');
end;

function TAtlasIssueReactionsBench.Source: TAtlasIssueReactionsSource;
begin
  Inc(Connects);
  Result := Default(TAtlasIssueReactionsSource);
  if WithReactions then
  begin
    Result.Reactions := Tracker;
  end;
  if WithToken then
  begin
    Result.Transport := TNotFoundTransport.Create;
  end;
end;

function TAtlasIssueReactionsBench.Hooks: TAtlasIssueReactionsHooks;
begin
  Result := Default(TAtlasIssueReactionsHooks);
  Result.Cache := Cache;
  Result.View :=
    function: IAtlasIssueView
    begin
      Result := Window;
    end;
  Result.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueReactionsSource
    begin
      Result := Source;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := Enqueue(AWork, ADone);
    end;
  Result.Now :=
    function: TDateTime
    begin
      Result := EncodeDate(2026, 12, 22);
    end;
  Result.ReactLock :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): string
    begin
      Result := Lock;
    end;
  Result.Me :=
    function(const ATarget: TAtlasTrackerTarget): string
    begin
      Result := Me;
    end;
  Result.Votes :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; ACount: Integer)
    begin
      VoteCounts := VoteCounts + AKey + '=' + IntToStr(ACount) + '|';
    end;
  Result.Reload :=
    procedure(AEntry: TAtlasIssueHistoryEntry)
    begin
      Reloads := Reloads + AEntry.Key + '|';
      CachedAtReload := Cached(AEntry.Key);
    end;
end;

procedure TAtlasIssueReactionsBench.Select(const AKey: string);
begin
  Reactions.Select(Target, AKey);
end;

procedure TAtlasIssueReactionsBench.Show(const AKey: string);
begin
  Select(AKey);
  Details.Key := AKey;
  Cache.Put(Target, Details);
  Reactions.Loaded(Details);
end;

procedure TAtlasIssueReactionsBench.ClickVote(AAdds: Boolean);
var
  mEvents: TAtlasIssueReactionsEvents;
begin
  mEvents := View.GetEvents;
  mEvents.Vote(AAdds);
end;

procedure TAtlasIssueReactionsBench.ClickReaction(const ACommentId, AName: string; AAdds: Boolean);
var
  mEvents: TAtlasIssueReactionsEvents;
begin
  mEvents := View.GetEvents;
  mEvents.React(ACommentId, AName, AAdds);
end;

function TAtlasIssueReactionsBench.Notice: string;
begin
  Result := '';
  if (Window <> nil) and (FFakeWindow.Notices <> nil) then
  begin
    Result := FFakeWindow.Notices[High(FFakeWindow.Notices)];
  end;
end;

function TAtlasIssueReactionsBench.Drawn(const ADetails: TAtlasTrackerDetails): string;
begin
  Result := DetailsText(Reactions.WithClicks(ADetails));
end;

function TAtlasIssueReactionsBench.Cached(const AKey: string): string;
var
  mDetails: TAtlasTrackerDetails;
begin
  Result := '';
  if Cache.Get(Target, AKey, EncodeDate(2026, 12, 22), mDetails) then
  begin
    Result := DetailsText(mDetails);
  end;
end;

end.
