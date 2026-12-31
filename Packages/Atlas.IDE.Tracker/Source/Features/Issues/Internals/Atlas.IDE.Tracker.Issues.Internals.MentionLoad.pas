/// <summary>Hintergrundarbeit für die Nennungen offener Issues: holen, kürzen, zuordnen.</summary>
/// <remarks>
/// Die Schritte aus Atlas.IDE.Tracker.Issues.Internals.MentionProgress ohne IDE (#2139);
/// Atlas.IDE.Tracker.Issues.Providers.Mentions ruft sie in einem Hintergrund-Thread. Vom
/// Text der Issues bleibt nur der Auszug (Atlas.IDE.Tracker.Issues.Internals.Mentions).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MentionLoad;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.MentionStore,
  Atlas.IDE.Tracker.Issues.Contract.MentionHooks;

type
  /// <summary>Stand der offenen Issues mit den Namen darin.</summary>
  TAtlasMentionFetch = record
    /// <summary>None = Issues gilt; sonst der Grund des Fehlschlags.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>Auszüge der Issues.</summary>
    Issues: TAtlasOpenIssues;
    /// <summary>Namen für die Anfrage beim Server.</summary>
    Names: TArray<string>;
    /// <summary>Fehlschlag mit AError.</summary>
    class function Failed(AError: TAtlasCiFetchError): TAtlasMentionFetch; static;
    /// <summary>Stand AIssues mit seinen Namen.</summary>
    class function FromIssues(const AIssues: TAtlasOpenIssues): TAtlasMentionFetch; static;
  end;

  /// <summary>Holt offene Issues und bildet daraus die Nennungen.</summary>
  TAtlasMentionLoad = class
  public const
    /// <summary>Höchstens so viele offene Issues, die neuesten zuerst.</summary>
    cMaxIssues = 1000;
    /// <summary>Zeitgrenze für alle Seiten zusammen: tausend Issues mit Kommentaren sind über zwanzig Anfragen. Je
    /// Seite gilt TAtlasIssuePages.cPageTimeoutMs.</summary>
    cTimeoutMs = 180000;
  public
    /// <summary>Offene Issues über ACall bei AProvider, mit AComments samt Kommentaren; ANowUtc ist der Zeitpunkt.
    /// </summary>
    class function Fetch(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall; AComments: Boolean;
      ANowUtc: TDateTime): TAtlasMentionFetch; static;
    /// <summary>Nennungen im Stand AIssues nach der Antwort AAnswer des Servers; AFileAt liest alte Stände für
    /// Permalinks (nil = nicht). AComplete: Der Server war fertig. nil bei unlesbarer Antwort.</summary>
    class function Build(const AIssues: TAtlasOpenIssues; const AAnswer: string;
      const AFileAt: TAtlasMentionFileAt; out AComplete: Boolean): IAtlasMentionBook; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.MentionNames,
  Atlas.IDE.Tracker.Issues.Internals.MentionBook,
  Atlas.IDE.Tracker.Issues.Internals.MentionLines;

{ TAtlasMentionFetch }

class function TAtlasMentionFetch.Failed(AError: TAtlasCiFetchError): TAtlasMentionFetch;
begin
  Result.Error := AError;
  Result.Issues := TAtlasOpenIssues.Empty;
  Result.Names := nil;
end;

class function TAtlasMentionFetch.FromIssues(const AIssues: TAtlasOpenIssues): TAtlasMentionFetch;
begin
  Result.Error := TAtlasCiFetchError.None;
  Result.Issues := AIssues;
  Result.Names := TAtlasIssueMentions.Candidates(AIssues.Issues);
end;

{ TAtlasMentionLoad }

class function TAtlasMentionLoad.Fetch(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
  AComments: Boolean; ANowUtc: TDateTime): TAtlasMentionFetch;
var
  mTracker: IAtlasTrackerOpenIssues;
  mFound: TArray<TAtlasIssueText>;
  mIssues: TAtlasOpenIssues;
  mError: TAtlasCiFetchError;
  mIndex: Integer;
begin
  if not Supports(AProvider, IAtlasTrackerOpenIssues, mTracker) then
  begin
    Exit(TAtlasMentionFetch.Failed(TAtlasCiFetchError.NotConfigured));
  end;
  if ACall.Transport = nil then
  begin
    Exit(TAtlasMentionFetch.Failed(TAtlasCiFetchError.Unauthorized));
  end;
  if not mTracker.OpenIssues(ACall, cMaxIssues, AComments, mFound, mError) then
  begin
    Exit(TAtlasMentionFetch.Failed(mError));
  end;
  mIssues := TAtlasOpenIssues.Empty;
  mIssues.Fetched := ANowUtc;
  mIssues.Comments := AComments;
  SetLength(mIssues.Issues, Length(mFound));
  for mIndex := 0 to High(mFound) do
  begin
    mIssues.Issues[mIndex] := TAtlasIssueMentions.Extract(mFound[mIndex]);
  end;
  Result := TAtlasMentionFetch.FromIssues(mIssues);
end;

class function TAtlasMentionLoad.Build(const AIssues: TAtlasOpenIssues; const AAnswer: string;
  const AFileAt: TAtlasMentionFileAt; out AComplete: Boolean): IAtlasMentionBook;
var
  mIndex: TAtlasMentionIndex;
  mMentions: TArray<TAtlasIssueMention>;
begin
  Result := nil;
  mIndex := TAtlasMentionIndex.Create;
  try
    if TAtlasMentionNames.Read(AAnswer, mIndex, AComplete) then
    begin
      mMentions := TAtlasIssueMentions.FindAll(mIndex, AIssues.Issues);
      TAtlasMentionLines.Resolve(mIndex, AFileAt, mMentions);
      Result := TAtlasMentionBook.Create(AIssues.Issues, mMentions, mIndex, AIssues.Fetched);
    end;
  finally
    mIndex.Free;
  end;
end;

end.
