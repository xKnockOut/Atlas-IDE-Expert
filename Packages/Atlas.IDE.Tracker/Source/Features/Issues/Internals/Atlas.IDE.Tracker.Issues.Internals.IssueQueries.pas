/// <summary>Abfragen des Trackers für eigene Kacheln: auflisten, nacheinander ausführen, Treffer öffnen.</summary>
/// <remarks>
/// Abfragen für eigene Kacheln der Willkommensseite (#3807), Teil des Trackers, für Base über
/// Atlas.IDE.Tracker.Adapters.IssueQueries als IAtlasIssueQueries, solange „Meine Issues“ läuft.
/// - Load bestimmt Tracker, Abfrage und Zugang sofort (TAtlasIssueQueryPlan): Wechselt danach das Projekt oder ändert
///   sich eine Einstellung, gehört die Antwort weiter zu dieser Anfrage. Alles Weitere läuft über TAtlasIssueQueryRuns,
///   auch eine Anfrage, der etwas fehlt; so kommt ihr Rückruf nie schon während Load.
/// - Gefragt wird wie bei „Testen“ (TAtlasTrackerQueryTest): eine Anfrage mit einem Issue mehr als gezählt wird,
///   gleiche Zeitgrenze, gleiche Auswertung. Keine Wiederholung und kein Zwischenspeicher; beides macht die Kachel.
/// - Detach vor dem Stoppen von „Meine Issues“: bricht die laufende Anfrage ab, danach kommt kein Rückruf mehr und
///   alles antwortet leer.
/// - Gespeicherte Suchen des Trackers (#2439, IAtlasTrackerSavedQueries): LoadSaved holt sie über dieselbe
///   Warteschlange. Load holt bei Kind = Saved zuerst die Suchen, nimmt die mit der Kennung und fragt dann mit ihrer
///   Abfrage; so gilt immer, was gerade im Tracker steht. Gibt es sie nicht mehr, ist das NotFound.
/// Einstellungen, Netz, Hintergrund und Vorschau kommen über IAtlasIssueQuerySource; in der IDE
/// Atlas.IDE.Tracker.Issues.Internals.IdeIssueQueries. Hauptthread; nur die Anfrage läuft im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueQueries;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueQueries,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueryPlan,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueryRuns;

type
  /// <summary>Was die Abfragen von der Sitzung „Meine Issues“ brauchen.</summary>
  IAtlasIssueQuerySource = interface
    ['{1F6D82B9-C435-4E0A-9D71-58B3E7A4C026}']
    /// <summary>Stand der Einstellungen; der Tracker darin ist der des Delphi-Projekts AProject ('' = keiner).
    /// </summary>
    function Book(const AProject: string): TAtlasIssueQueryBook;
    /// <summary>Anbieter AName; nil, wenn es ihn nicht gibt.</summary>
    function ProviderOf(const AName: string): IAtlasTrackerProvider;
    /// <summary>Netz mit dem Zugang zu ATarget; nil ohne Token.</summary>
    function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
      IAtlasCiTransport;
    /// <summary>Änderungsnummer der Zugänge.</summary>
    function AccessNumber: Integer;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread, auch bei abgeschaltetem Tracker; wie
    /// TAtlasIssueQueryRunner.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Vorschau des Issues AKey bei ATarget zeigen, ohne Vorschau seine Seite im Browser.</summary>
    procedure Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Kein Ende mehr melden und kurz auf die laufende Arbeit warten.</summary>
    procedure Stop;
  end;

  /// <summary>Abfragen des Trackers für andere Module.</summary>
  TAtlasTrackerIssueQueries = class(TInterfacedObject, IAtlasTrackerIssueQueries)
  private
    /// <summary>Sitzung „Meine Issues“; nil nach Detach.</summary>
    FSource: IAtlasIssueQuerySource;
    /// <summary>Anfragen, eine zur Zeit.</summary>
    FRuns: TAtlasIssueQueryRuns;
  public
    /// <summary>Abfragen über ASource.</summary>
    constructor Create(const ASource: IAtlasIssueQuerySource);
    /// <summary>Verwirft wie Detach.</summary>
    destructor Destroy; override;
    /// <summary>Vor dem Stoppen von „Meine Issues“: laufende Anfrage abbrechen, danach kein Rückruf mehr.</summary>
    procedure Detach;
    /// <inheritdoc/>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <inheritdoc/>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <inheritdoc/>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
    /// <inheritdoc/>
    procedure Cancel(ARun: Integer);
    /// <inheritdoc/>
    procedure Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
    /// <inheritdoc/>
    function Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
    /// <inheritdoc/>
    function AccessNumber: Integer;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Internals.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest;

const
  // Protokoll ohne Adresse, Projekt und Abfrage.
  cLogAborted = 'Eigene Kachel: Abfrage beim Tracker mit %s abgebrochen'; // german-ok Protokoll

type
  /// <summary>Was eine Anfrage braucht, bestimmt bei Load.</summary>
  TAtlasIssueQueryJob = record
    /// <summary>Adresse der Liste; '' = es gibt nichts zu fragen, Answer steht schon fest.</summary>
    Url: string;
    /// <summary>Anbieter, der die Antwort liest.</summary>
    Provider: IAtlasTrackerProvider;
    /// <summary>Tracker, Projekt und Abfrage; bei einer gespeicherten Suche kommt die Abfrage erst mit ihr.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Kennung der gespeicherten Suche, die zuerst zu holen ist; '' = Target ist vollständig.</summary>
    SavedId: string;
    /// <summary>Netz mit Zugang.</summary>
    Transport: IAtlasCiTransport;
    /// <summary>So viele Treffer liefern.</summary>
    MaxItems: Integer;
    /// <summary>Antwort ohne Url; bei einer gespeicherten Suche die, dass es sie nicht mehr gibt.</summary>
    Answer: TAtlasIssueQueryResult;
  end;

  /// <summary>Eine Abfrage in der Warteschlange.</summary>
  TAtlasIssueQueryLoad = class(TInterfacedObject, IAtlasIssueQueryStep)
  private
    /// <summary>Was zu fragen ist.</summary>
    FJob: TAtlasIssueQueryJob;
    /// <summary>Rückruf des Aufrufers; nil nach Abort.</summary>
    FDone: TAtlasIssueQueryDone;
    /// <summary>Auswertung der Antwort, vom Hintergrund geschrieben und danach im Hauptthread gelesen.</summary>
    FEvaluated: TAtlasTrackerQueryTestResult;
    /// <summary>Abfrage der gespeicherten Suche holen; ohne sie bleibt FJob ohne Url, und Answer nennt den Grund.
    /// </summary>
    procedure TakeSaved;
    /// <summary>Beim Tracker nachfragen und die Antwort auswerten.</summary>
    procedure Ask;
  public
    /// <summary>Anfrage AJob mit dem Rückruf ADone.</summary>
    constructor Create(const AJob: TAtlasIssueQueryJob; const ADone: TAtlasIssueQueryDone);
    /// <inheritdoc/>
    procedure Execute;
    /// <inheritdoc/>
    procedure Abort;
    /// <inheritdoc/>
    procedure Deliver;
  end;

  /// <summary>Die gespeicherten Suchen einer Verbindung in der Warteschlange; ein Fehler ergibt keine.</summary>
  TAtlasIssueQuerySavedLoad = class(TInterfacedObject, IAtlasIssueQueryStep)
  private
    /// <summary>Verbindung, deren Suchen gefragt sind.</summary>
    FConnection: string;
    /// <summary>Anbieter, der seine gespeicherten Suchen nennt.</summary>
    FProvider: IAtlasTrackerSavedQueries;
    /// <summary>Ziel, Netz mit Zugang und Zeitgrenze.</summary>
    FCall: TAtlasTrackerCall;
    /// <summary>Rückruf des Aufrufers; nil nach Abort.</summary>
    FDone: TAtlasIssueQueryListDone;
    /// <summary>Gelesene Suchen, vom Hintergrund geschrieben und danach im Hauptthread gelesen.</summary>
    FFound: TArray<TAtlasSavedQuery>;
  public
    /// <summary>Suchen der Verbindung AConnection über AProvider und ACall mit dem Rückruf ADone.</summary>
    constructor Create(const AConnection: string; const AProvider: IAtlasTrackerSavedQueries;
      const ACall: TAtlasTrackerCall; const ADone: TAtlasIssueQueryListDone);
    /// <inheritdoc/>
    procedure Execute;
    /// <inheritdoc/>
    procedure Abort;
    /// <inheritdoc/>
    procedure Deliver;
  end;

/// <summary>Hintergrund von ASource für die Warteschlange.</summary>
function RunnerOf(const ASource: IAtlasIssueQuerySource): TAtlasIssueQueryRunner;
var
  mSource: IAtlasIssueQuerySource;
begin
  mSource := ASource;
  Result :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mSource.Run(AWork, ADone);
    end;
end;

/// <summary>Anzeigename eines Anbieters von ASource; '' ohne den Anbieter.</summary>
function CaptionsOf(const ASource: IAtlasIssueQuerySource): TFunc<string, string>;
var
  mSource: IAtlasIssueQuerySource;
begin
  mSource := ASource;
  Result :=
    function(AName: string): string
    var
      mProvider: IAtlasTrackerProvider;
    begin
      Result := '';
      mProvider := mSource.ProviderOf(AName);
      if mProvider <> nil then
      begin
        Result := mProvider.Caption;
      end;
    end;
end;

/// <summary>Laufende Anfrage über ATransport abbrechen, wenn er das kann.</summary>
procedure CancelTransport(const ATransport: IAtlasCiTransport);
var
  mCancel: IAtlasCiCancel;
begin
  if Supports(ATransport, IAtlasCiCancel, mCancel) then
  begin
    mCancel.Cancel;
  end;
end;

/// <summary>AError im Protokoll; die Kachel zeigt „nicht erreichbar“ und bietet „Wiederholen“ an.</summary>
procedure LogAborted(AError: Exception);
begin
  TAtlasGuard.Log(Format(cLogAborted, [AError.ClassName], TFormatSettings.Invariant));
end;

/// <summary>Anbieter und Adresse zu ARoute in AJob eintragen; ohne sie bekommt ARoute die Lücke.</summary>
procedure TakeAddress(const ASource: IAtlasIssueQuerySource; var ARoute: TAtlasIssueQueryRoute;
  var AJob: TAtlasIssueQueryJob);
begin
  AJob.Target := ARoute.Target;
  AJob.SavedId := ARoute.SavedId;
  AJob.Provider := ASource.ProviderOf(ARoute.Target.Provider);
  if AJob.Provider <> nil then
  begin
    AJob.Url := AJob.Provider.ListUrl(ARoute.Target, TAtlasTrackerQueryTest.cMaxIssues + 1);
    if AJob.Url = '' then
    begin
      ARoute.Gap := TAtlasIssueQueryGap.NoRepository;
    end
    else if (ARoute.SavedId <> '') and not Supports(AJob.Provider, IAtlasTrackerSavedQueries) then
    begin
      // Die Verbindung zeigt inzwischen auf einen Tracker ohne gespeicherte Suchen.
      ARoute.Gap := TAtlasIssueQueryGap.SavedGone;
    end;
  end
  else if ARoute.Connection <> '' then
  begin
    ARoute.Gap := TAtlasIssueQueryGap.NoConnection;
  end
  else
  begin
    ARoute.Gap := TAtlasIssueQueryGap.NoTracker;
  end;
end;

/// <summary>Was ARequest nach dem jetzigen Stand von ASource zu fragen hat.</summary>
function JobOf(const ASource: IAtlasIssueQuerySource; const ARequest: TAtlasIssueQueryRequest):
  TAtlasIssueQueryJob;
var
  mRoute: TAtlasIssueQueryRoute;
begin
  Result := Default(TAtlasIssueQueryJob);
  Result.MaxItems := ARequest.MaxItems;
  mRoute := TAtlasIssueQueryPlan.RouteOf(ASource.Book(ARequest.Project), ARequest.Query);
  if mRoute.Gap = TAtlasIssueQueryGap.None then
  begin
    TakeAddress(ASource, mRoute, Result);
  end;
  if mRoute.Gap <> TAtlasIssueQueryGap.None then
  begin
    Result.Url := '';
    Result.Answer := TAtlasIssueQueryPlan.GapResult(mRoute);
    Exit;
  end;
  if Result.SavedId <> '' then
  begin
    mRoute.Gap := TAtlasIssueQueryGap.SavedGone;
    Result.Answer := TAtlasIssueQueryPlan.GapResult(mRoute);
  end;
  Result.Transport := ASource.TransportOf(Result.Provider, Result.Target);
  if Result.Transport = nil then
  begin
    Result.Url := '';
    Result.Answer := TAtlasIssueQueryPlan.ResultOf(
      TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.NoToken, ''), 0);
  end;
end;

{ TAtlasIssueQueryLoad }

constructor TAtlasIssueQueryLoad.Create(const AJob: TAtlasIssueQueryJob; const ADone: TAtlasIssueQueryDone);
begin
  inherited Create;
  FJob := AJob;
  FDone := ADone;
  FEvaluated := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.Unreachable, '');
end;

procedure TAtlasIssueQueryLoad.TakeSaved;
var
  mProvider: IAtlasTrackerSavedQueries;
  mQueries: TArray<TAtlasSavedQuery>;
  mQuery: TAtlasSavedQuery;
  mError: TAtlasCiFetchError;
  mRead: Boolean;
begin
  mQueries := nil;
  mError := TAtlasCiFetchError.Invalid;
  mRead := Supports(FJob.Provider, IAtlasTrackerSavedQueries, mProvider) and
    mProvider.SavedQueries(TAtlasTrackerCall.Create(FJob.Target, FJob.Transport, TAtlasTrackerQueryTest.cTimeoutMs),
    mQueries, mError);
  FJob.Url := '';
  if not mRead then
  begin
    FJob.Answer := TAtlasIssueQueryPlan.SavedFailure(mError);
    Exit;
  end;
  for mQuery in mQueries do
  begin
    if mQuery.Id = FJob.SavedId then
    begin
      FJob.Target.Query := mQuery.Query;
      FJob.Url := FJob.Provider.ListUrl(FJob.Target, TAtlasTrackerQueryTest.cMaxIssues + 1);
    end;
  end;
end;

procedure TAtlasIssueQueryLoad.Ask;
var
  mAnswered: Boolean;
  mStatus: Integer;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  mAnswered := FJob.Transport.Get(FJob.Url, TAtlasTrackerQueryTest.cTimeoutMs, mStatus, mText, mError);
  FEvaluated := TAtlasTrackerQueryTest.Evaluate(FJob.Provider, FJob.Target, mAnswered, mStatus, mText);
end;

procedure TAtlasIssueQueryLoad.Execute;
begin
  try
    if (FJob.Url <> '') and (FJob.SavedId <> '') then
    begin
      TakeSaved;
    end;
    if FJob.Url <> '' then
    begin
      Ask;
    end;
  except
    // Kein Fehler an die IDE.
    on E: Exception do
    begin
      LogAborted(E);
    end;
  end;
end;

procedure TAtlasIssueQueryLoad.Abort;
begin
  // Der Rückruf gehört dem Modul des Aufrufers. Die laufende Arbeit hält diese Anfrage bis zu ihrem Ende, und bis
  // dahin kann das Modul entladen sein: Seinen Code gleich loslassen, vor dem Abbruch, der scheitern kann.
  FDone := nil;
  CancelTransport(FJob.Transport);
end;

procedure TAtlasIssueQueryLoad.Deliver;
var
  mAnswer: TAtlasIssueQueryResult;
begin
  mAnswer := FJob.Answer;
  if FJob.Url <> '' then
  begin
    mAnswer := TAtlasIssueQueryPlan.ResultOf(FEvaluated, FJob.MaxItems);
  end;
  if Assigned(FDone) then
  begin
    FDone(mAnswer);
  end;
end;

{ TAtlasIssueQuerySavedLoad }

constructor TAtlasIssueQuerySavedLoad.Create(const AConnection: string; const AProvider: IAtlasTrackerSavedQueries;
  const ACall: TAtlasTrackerCall; const ADone: TAtlasIssueQueryListDone);
begin
  inherited Create;
  FConnection := AConnection;
  FProvider := AProvider;
  FCall := ACall;
  FDone := ADone;
end;

procedure TAtlasIssueQuerySavedLoad.Execute;
var
  mFound: TArray<TAtlasSavedQuery>;
  mError: TAtlasCiFetchError;
begin
  try
    if FProvider.SavedQueries(FCall, mFound, mError) then
    begin
      FFound := mFound;
    end;
  except
    // Kein Fehler an die IDE: Der Dialog bietet dann nur die benannten Abfragen an.
    on E: Exception do
    begin
      LogAborted(E);
    end;
  end;
end;

procedure TAtlasIssueQuerySavedLoad.Abort;
begin
  // Erst loslassen, dann abbrechen, wie bei TAtlasIssueQueryLoad.
  FDone := nil;
  CancelTransport(FCall.Transport);
end;

procedure TAtlasIssueQuerySavedLoad.Deliver;
begin
  if Assigned(FDone) then
  begin
    FDone(TAtlasIssueQueryPlan.SavedRefs(FFound, FConnection));
  end;
end;

{ TAtlasTrackerIssueQueries }

constructor TAtlasTrackerIssueQueries.Create(const ASource: IAtlasIssueQuerySource);
begin
  inherited Create;
  FSource := ASource;
  FRuns := TAtlasIssueQueryRuns.Create(RunnerOf(ASource));
end;

destructor TAtlasTrackerIssueQueries.Destroy;
begin
  Detach;
  FRuns.Free;
  inherited Destroy;
end;

procedure TAtlasTrackerIssueQueries.Detach;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  // Zuerst abbrechen, dann auf das Ende der Arbeit warten.
  FRuns.Stop;
  FSource.Stop;
  FSource := nil;
end;

function TAtlasTrackerIssueQueries.Connections: TArray<TAtlasIssueQueryConnection>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := TAtlasIssueQueryPlan.Connections(FSource.Book(''), CaptionsOf(FSource));
  end;
end;

function TAtlasTrackerIssueQueries.Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := TAtlasIssueQueryPlan.Queries(FSource.Book(''), AConnection);
  end;
end;

function TAtlasTrackerIssueQueries.LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone):
  Integer;
var
  mQuery: TAtlasIssueQueryRef;
  mTarget: TAtlasTrackerTarget;
  mProvider: IAtlasTrackerProvider;
  mSaved: IAtlasTrackerSavedQueries;
  mTransport: IAtlasCiTransport;
begin
  Result := 0;
  if FSource = nil then
  begin
    Exit;
  end;
  mQuery := Default(TAtlasIssueQueryRef);
  mQuery.Kind := TAtlasIssueQueryKind.Saved;
  mQuery.Connection := AConnection;
  // Ohne Kennung fehlt nur die Suche, das Ziel steht trotzdem fest.
  mTarget := TAtlasIssueQueryPlan.RouteOf(FSource.Book(''), mQuery).Target;
  mProvider := FSource.ProviderOf(mTarget.Provider);
  if not mTarget.Configured or not Supports(mProvider, IAtlasTrackerSavedQueries, mSaved) then
  begin
    Exit;
  end;
  mTransport := FSource.TransportOf(mProvider, mTarget);
  if mTransport <> nil then
  begin
    Result := FRuns.Add(TAtlasIssueQuerySavedLoad.Create(AConnection, mSaved,
      TAtlasTrackerCall.Create(mTarget, mTransport, TAtlasTrackerQueryTest.cTimeoutMs), ADone));
  end;
end;

function TAtlasTrackerIssueQueries.Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone):
  Integer;
var
  mStep: IAtlasIssueQueryStep;
begin
  mStep := nil;
  if FSource <> nil then
  begin
    mStep := TAtlasIssueQueryLoad.Create(JobOf(FSource, ARequest), ADone);
  end;
  // Nach Detach vergibt die Warteschlange nur noch die Nummer.
  Result := FRuns.Add(mStep);
end;

procedure TAtlasTrackerIssueQueries.Cancel(ARun: Integer);
begin
  FRuns.Cancel(ARun);
end;

procedure TAtlasTrackerIssueQueries.Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
var
  mTarget: TAtlasTrackerTarget;
begin
  if (FSource = nil) or (AKey = '') then
  begin
    Exit;
  end;
  // Ohne die Abfrage steht das Ziel trotzdem fest.
  mTarget := TAtlasIssueQueryPlan.RouteOf(FSource.Book(ARequest.Project), ARequest.Query).Target;
  if mTarget.Configured then
  begin
    FSource.Show(mTarget, AKey);
  end;
end;

function TAtlasTrackerIssueQueries.Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
begin
  Result := '';
  if FSource <> nil then
  begin
    Result := TAtlasIssueQueryPlan.FingerprintOf(TAtlasIssueQueryPlan.RouteOf(FSource.Book(ARequest.Project),
      ARequest.Query));
  end;
end;

function TAtlasTrackerIssueQueries.AccessNumber: Integer;
begin
  Result := 0;
  if FSource <> nil then
  begin
    Result := FSource.AccessNumber;
  end;
end;

end.
