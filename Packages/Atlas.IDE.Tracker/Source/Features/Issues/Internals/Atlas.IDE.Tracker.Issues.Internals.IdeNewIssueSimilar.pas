/// <summary>Ähnliche Issues für den Dialog „Issue anlegen“ in der IDE: suchen, zeigen, kommentieren.</summary>
/// <remarks>
/// Ähnliche Issues beim Anlegen (#3805) in der IDE: verbindet den Dialog (IAtlasNewIssueSimilar) mit „Meine Issues“.
/// - Ob eine Eingabe sucht, entscheidet TAtlasNewIssueSimilarWatch; die Abfrage läuft entprellt und abbrechbar über
///   TAtlasIdeIssueSearchFetch, Reihenfolge und Auswahl kommen aus TAtlasNewIssueSimilarity.
/// - Die Issue-Suche der Tracker ist knapp. Deshalb gibt es ein Objekt je Modul: Die Minutengrenze gilt über alle
///   Dialoge hinweg, und nur Stop wartet auf eine laufende Anfrage. Es bedient immer nur einen Dialog; dass sie
///   nacheinander öffnen, dafür sorgt TAtlasIdeNewIssue.
/// - Fehler sind still: Der Kasten verschwindet, im Protokoll steht eine anonyme Zeile, gesucht wird erst wieder nach
///   einer geänderten Eingabe.
/// - Angezeigt und kommentiert wird im Fenster „Atlas-Issue“; gesendet nur dort und nur auf Knopfdruck. Fehlt im
///   Projekt das Recht „Kommentieren“ (#2437), bietet der Kasten es nicht an.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueSimilar;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Internals.IdeIssueSearchFetch,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueSimilar,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearchPlan;

type
  /// <summary>IAtlasNewIssueSimilar über „Meine Issues“.</summary>
  TAtlasIdeNewIssueSimilar = class(TInterfacedObject, IAtlasNewIssueSimilar)
  private
    FIssues: TAtlasIdeIssues;
    FWatch: TAtlasNewIssueSimilarWatch;
    FFetch: TAtlasIdeIssueSearchFetch;
    FFetchRef: IInterface;
    FShow: TAtlasNewIssueSimilarDone;
    /// <summary>Läuft „Meine Issues“ noch?</summary>
    function Ready: Boolean;
    /// <summary>Die Suche mit Transport und Rückruf anlegen.</summary>
    procedure CreateFetch;
    /// <summary>Antwort des Trackers: Treffer zeigen, bei einem Fehler nichts mehr zeigen.</summary>
    procedure Answered(AAnswer: TAtlasIssueSearchAnswer; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>Die Treffer AIssues zur jetzigen Eingabe ordnen und zeigen.</summary>
    procedure ShowRanked(const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>AIssues an den Dialog, solange einer offen ist; nil = Kasten ausblenden.</summary>
    procedure Show(const AIssues: TArray<TAtlasNewIssueSimilar>);
    /// <summary>Treffer zur jetzigen Eingabe zeigen, wenn sie noch da sind, sonst nach der Wartezeit fragen.</summary>
    procedure Search;
  public
    /// <summary>AIssues liefert Anbieter, Transport und Fenster und lebt bis Stop.</summary>
    constructor Create(AIssues: TAtlasIdeIssues);
    destructor Destroy; override;
    /// <summary>Beim Entladen: abbrechen, kurz warten; danach wirkungslos.</summary>
    procedure Stop;
    /// <inheritdoc/>
    procedure Open(const ATitle, AQuery: string; const AShow: TAtlasNewIssueSimilarDone);
    /// <inheritdoc/>
    procedure Changed(const AInput: TAtlasNewIssueSimilarInput);
    /// <inheritdoc/>
    function CanComment(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    procedure ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string; ABrowser: Boolean);
    /// <inheritdoc/>
    procedure CommentInstead(const AKey: string; const AInput: TAtlasNewIssueSimilarInput);
    /// <inheritdoc/>
    procedure Close;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.Rights;

{ TAtlasIdeNewIssueSimilar }

constructor TAtlasIdeNewIssueSimilar.Create(AIssues: TAtlasIdeIssues);
begin
  inherited Create;
  FIssues := AIssues;
  FWatch := TAtlasNewIssueSimilarWatch.Create;
  CreateFetch;
end;

destructor TAtlasIdeNewIssueSimilar.Destroy;
begin
  Stop;
  FFetch := nil;
  FFetchRef := nil;
  FWatch.Free;
  inherited Destroy;
end;

procedure TAtlasIdeNewIssueSimilar.CreateFetch;
var
  mOwner: TAtlasIdeNewIssueSimilar;
  mContext: TAtlasIdeIssuesContext;
begin
  // Die Suche lebt, solange eine Anfrage läuft; Stop löst beide Rückrufe.
  mOwner := Self;
  mContext := FIssues.Context;
  FFetch := TAtlasIdeIssueSearchFetch.Create(
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mContext.TransportOf(AProvider, ATarget);
    end,
    procedure(const AQuery: TAtlasIssueSearchQuery; AAnswer: TAtlasIssueSearchAnswer;
      const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError)
    begin
      mOwner.Answered(AAnswer, AIssues);
    end, TAtlasIssueSearchUse.NewIssue, mContext.Environment);
  FFetchRef := FFetch;
end;

function TAtlasIdeNewIssueSimilar.Ready: Boolean;
begin
  Result := (FIssues <> nil) and (FIssues.Services.Preview <> nil);
end;

procedure TAtlasIdeNewIssueSimilar.Stop;
begin
  FShow := nil;
  FFetch.Stop;
  FIssues := nil;
end;

procedure TAtlasIdeNewIssueSimilar.Open(const ATitle, AQuery: string; const AShow: TAtlasNewIssueSimilarDone);
begin
  FWatch.Start(ATitle, AQuery);
  FShow := AShow;
end;

procedure TAtlasIdeNewIssueSimilar.Close;
begin
  FShow := nil;
  FFetch.Close;
end;

procedure TAtlasIdeNewIssueSimilar.Show(const AIssues: TArray<TAtlasNewIssueSimilar>);
begin
  if Assigned(FShow) then
  begin
    FShow(AIssues);
  end;
end;

procedure TAtlasIdeNewIssueSimilar.ShowRanked(const AIssues: TArray<TAtlasTrackerIssue>);
begin
  Show(TAtlasNewIssueSimilarity.Rank(AIssues, FWatch.Terms.Stems, FWatch.Target.Provider,
    TAtlasIdeTrackerSync.Options(FWatch.Target).EndStates));
end;

procedure TAtlasIdeNewIssueSimilar.Answered(AAnswer: TAtlasIssueSearchAnswer;
  const AIssues: TArray<TAtlasTrackerIssue>);
begin
  case AAnswer of
    TAtlasIssueSearchAnswer.Show:
      ShowRanked(AIssues);
    TAtlasIssueSearchAnswer.Error:
      Show(nil);
    TAtlasIssueSearchAnswer.Ignore:
      ; // Abgebrochen: Eine neuere Eingabe zeigt ihr eigenes Ergebnis.
  end;
end;

procedure TAtlasIdeNewIssueSimilar.Search;
var
  mQuery: TAtlasIssueSearchQuery;
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  mQuery := TAtlasIssueSearchQuery.None;
  mQuery.Kind := TAtlasIssueSearchKind.Text;
  mQuery.Text := FWatch.Terms.Query;
  mQuery.Wider := FWatch.Terms.Wider;
  if FFetch.Last(mQuery, mIssues) then
  begin
    ShowRanked(mIssues);
  end
  else
  begin
    FFetch.Search(mQuery);
  end;
end;

procedure TAtlasIdeNewIssueSimilar.Changed(const AInput: TAtlasNewIssueSimilarInput);
var
  mStep: TAtlasNewIssueSimilarStep;
  mNewTarget: Boolean;
begin
  if not Ready then
  begin
    Exit;
  end;
  mStep := FWatch.Input(AInput, mNewTarget);
  if mStep = TAtlasNewIssueSimilarStep.Keep then
  begin
    Exit;
  end;
  FFetch.Cancel;
  if mNewTarget then
  begin
    FFetch.Open(FIssues.Context.ProviderOf(FWatch.Target.Provider), FWatch.Target);
  end;
  if mNewTarget or (mStep = TAtlasNewIssueSimilarStep.Clear) then
  begin
    // Kennungen eines anderen Trackers gelten hier nicht. Beim Suchen bleibt die alte Liste sonst stehen.
    Show(nil);
  end;
  if mStep = TAtlasNewIssueSimilarStep.Search then
  begin
    Search;
  end;
end;

function TAtlasIdeNewIssueSimilar.CanComment(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := Ready and FIssues.Services.CanComment(ATarget) and
    (TAtlasTrackerRightsPlan.Lock(FIssues.Services.Rights.Link, TAtlasTrackerRightAsk.ForProject(ATarget, ''),
    TAtlasTrackerRight.Comment) = '');
end;

procedure TAtlasIdeNewIssueSimilar.ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string;
  ABrowser: Boolean);
begin
  if not Ready then
  begin
    Exit;
  end;
  if ABrowser then
  begin
    FIssues.Commands.BrowseIssue(ATarget, AKey);
  end
  else
  begin
    FIssues.Commands.ShowIssue(ATarget, AKey);
  end;
end;

procedure TAtlasIdeNewIssueSimilar.CommentInstead(const AKey: string; const AInput: TAtlasNewIssueSimilarInput);
begin
  if Ready then
  begin
    FIssues.Services.Preview.ShowComment(AInput.Target, AKey,
      TAtlasNewIssueSimilarity.CommentText(AInput.Title, AInput.Description), nil);
  end;
end;

end.
