/// <summary>Abfrage einer Issue-Suche beim Tracker, die dem Tippen folgt: entprellt, im Hintergrund, mit
/// Abbruch.</summary>
/// <remarks>
/// Abfrage einer Issue-Suche, die dem Tippen folgt: Befehlspalette (#1270, Anzeige in
/// Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearch) und ähnliche Issues beim Anlegen (#3805). Was die beiden
/// unterscheidet, steht in TAtlasIssueSearchUse; die Anfragen selbst stellt
/// Atlas.IDE.Tracker.Issues.Internals.SearchRun.
/// - Entprellt um Limits.DelayMs (TAtlasIssueSearchDebounce); ein Takt der IDE (IAtlasTrackerHost)
///   fragt, solange die Oberfläche offen ist, alle 50 ms, ob die Suche fällig ist.
/// - Ist die Minutengrenze erreicht (TAtlasIssueSearchBudget), wartet die Suche; es bleibt die letzte Eingabe.
/// - Eine Suche zur Zeit im Hintergrund; eine neue Eingabe bricht die
///   laufende ab (IAtlasCiCancel). Die Antwort kommt über
///   TAtlasMainThread zurück und zählt nur, solange keine neuere Eingabe kam.
/// - OnDue meldet, dass die Wartezeit um ist: Die Abfrage-Hilfe (#2438) fragt im
///   selben Takt, aber unabhängig von der Antwort der Suche.
/// - Die letzte Antwort bleibt bis zum nächsten Öffnen: dieselbe Eingabe noch
///   einmal (Rücktaste und neu getippt) braucht kein Netz.
/// - Protokoll anonym: Anbieter, Anzahl und Fehlerart, nie Suchtext, Kennung
///   oder Adresse.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeIssueSearchFetch;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearchPlan,
  Atlas.IDE.Tracker.Issues.Internals.SearchRun,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Wofür gesucht wird: Grenzen, Bereich der Sicherung, Name im Protokoll.</summary>
  TAtlasIssueSearchUse = record
    /// <summary>Wartezeit, Treffer und Zeitgrenzen.</summary>
    Limits: TAtlasIssueSearchLimits;
    /// <summary>Bereich, den ein Fehler im Rückruf abschaltet.</summary>
    Feature: TAtlasFeature;
    /// <summary>Anfang der Protokollzeilen.</summary>
    LogName: string;
    /// <summary>Befehlspalette (#1270).</summary>
    class function Palette: TAtlasIssueSearchUse; static;
    /// <summary>Ähnliche Issues beim Anlegen (#3805).</summary>
    class function NewIssue: TAtlasIssueSearchUse; static;
  end;

  /// <summary>Antwort auf die aktuelle Anfrage; AAnswer sagt, was damit geschieht.</summary>
  TAtlasIssueSearchAnswered = reference to procedure(const AQuery: TAtlasIssueSearchQuery;
    AAnswer: TAtlasIssueSearchAnswer; const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);

  TAtlasIdeIssueSearchFetch = class(TInterfacedObject)
  public const
    /// <summary>Abstand des Takts, solange die Oberfläche offen ist.</summary>
    cPollMs = 50;
  private type
    /// <summary>Eine Anfrage, wie sie in den Hintergrund geht; der Thread liest nur sie, nie das Objekt.</summary>
    TSearchJob = record
      Generation: Integer;
      Use: TAtlasIssueSearchUse;
      Query: TAtlasIssueSearchQuery;
      Provider: IAtlasTrackerProvider;
      Target: TAtlasTrackerTarget;
      Transport: IAtlasCiTransport;
    end;
  private
    FUse: TAtlasIssueSearchUse;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FTransport: TAtlasTrackerTransportHook;
    FAnswered: TAtlasIssueSearchAnswered;
    /// <summary>Siehe OnDue.</summary>
    FOnDue: TProc;
    FStarted: Boolean;
    FOpen: Boolean;
    FDebounce: TAtlasIssueSearchDebounce;
    FBudget: TAtlasIssueSearchBudget;
    FTicker: IInterface;
    FTarget: TAtlasTrackerTarget;
    FProvider: IAtlasTrackerProvider;
    FQuery: TAtlasIssueSearchQuery;
    FLastQuery: TAtlasIssueSearchQuery;
    FLastIssues: TArray<TAtlasTrackerIssue>;
    FHasLast: Boolean;
    FCancel: IAtlasCiCancel;
    FGeneration: Integer;
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Takt: nach Ablauf der Entprellung die wartende Suche abschicken, sobald die Minutengrenze es zulässt.
    /// </summary>
    procedure Tick;
    /// <summary>Takt für die offene Oberfläche; nie im eigenen Takt lösen.</summary>
    procedure StartTicker;
    /// <summary>Suche AQuery im Hintergrund schicken; eine laufende wird abgebrochen.</summary>
    procedure Request(const AQuery: TAtlasIssueSearchQuery);
    /// <summary>Arbeit des Hintergrundthreads; die Antwort geht über den Hauptthread an Answered, solange AKeep
    /// das Objekt hält.</summary>
    function Worker(const AKeep: IInterface; const AJob: TSearchJob): TProc;
    /// <summary>Antwort der Suche AGeneration weitergeben, wenn sie noch zählt.</summary>
    procedure Answered(AGeneration: Integer; const AQuery: TAtlasIssueSearchQuery; ASucceeded: Boolean;
      const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);
    /// <summary>Laufende Anfrage abbrechen; ihre Antwort zählt nicht mehr.</summary>
    procedure CancelRequest;
    /// <summary>Stand der Uhr in Millisekunden (TAtlasTicks).</summary>
    class function NowMs: UInt64; static;
  public
    /// <summary>ATransport: Transport mit dem Token aus dem Anmeldespeicher, ohne Dialog; AAnswered bekommt die
    /// Antworten im Hauptthread; AUse: Grenzen, Sicherung und Name des Benutzers. AEnvironment: Fenster, Dateizugriff
    /// und Shell.</summary>
    constructor Create(const ATransport: TAtlasTrackerTransportHook; const AAnswered: TAtlasIssueSearchAnswered;
      const AUse: TAtlasIssueSearchUse; const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Oberfläche geöffnet: Tracker AProvider (nil = keiner) bei ATarget; vergisst die letzte Antwort.
    /// </summary>
    procedure Open(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget);
    /// <summary>Wartende und laufende Anfrage verwerfen (jede neue Eingabe).</summary>
    procedure Cancel;
    /// <summary>AQuery nach der Wartezeit abfragen.</summary>
    procedure Search(const AQuery: TAtlasIssueSearchQuery);
    /// <summary>Antwort auf dieselbe Anfrage seit dem Öffnen; False ohne.</summary>
    function Last(const AQuery: TAtlasIssueSearchQuery; out AIssues: TArray<TAtlasTrackerIssue>): Boolean;
    /// <summary>Oberfläche geschlossen: nichts mehr abfragen, keine Antwort mehr melden.</summary>
    procedure Close;
    /// <summary>Abbrechen, kurz auf Anfragen warten, Rückrufe lösen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Tracker seit dem letzten Öffnen; nil ohne.</summary>
    property Provider: IAtlasTrackerProvider read FProvider;
    /// <summary>Tracker der laufenden Suche.</summary>
    property Target: TAtlasTrackerTarget read FTarget;
    /// <summary>Läuft im Hauptthread, sobald die Suche nach der Wartezeit hinausging; nil ohne.</summary>
    property OnDue: TProc read FOnDue write FOnDue;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.RequestCancel;

const
  cLogPalette = 'Palettensuche'; // german-ok: Diagnoseprotokoll
  cLogNewIssue = 'Ähnliche Issues'; // german-ok: Diagnoseprotokoll

{ TAtlasIssueSearchUse }

class function TAtlasIssueSearchUse.Palette: TAtlasIssueSearchUse;
begin
  Result.Limits := TAtlasIssueSearchLimits.Palette;
  Result.Feature := TAtlasFeature.Palette;
  Result.LogName := cLogPalette;
end;

class function TAtlasIssueSearchUse.NewIssue: TAtlasIssueSearchUse;
begin
  Result.Limits := TAtlasIssueSearchLimits.NewIssue;
  Result.Feature := TAtlasFeature.Tracker;
  Result.LogName := cLogNewIssue;
end;

{ TAtlasIdeIssueSearchFetch }

constructor TAtlasIdeIssueSearchFetch.Create(const ATransport: TAtlasTrackerTransportHook;
  const AAnswered: TAtlasIssueSearchAnswered; const AUse: TAtlasIssueSearchUse;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FUse := AUse;
  FTransport := ATransport;
  FAnswered := AAnswered;
  FStarted := True;
  FDebounce := TAtlasIssueSearchDebounce.Create(AUse.Limits.DelayMs);
  FBudget := TAtlasIssueSearchBudget.Create(AUse.Limits.MaxPerMinute);
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FQuery := TAtlasIssueSearchQuery.None;
  FLastQuery := TAtlasIssueSearchQuery.None;
end;

destructor TAtlasIdeIssueSearchFetch.Destroy;
begin
  Stop;
  FWorkers.Free;
  FBudget.Free;
  FDebounce.Free;
  inherited;
end;

class function TAtlasIdeIssueSearchFetch.NowMs: UInt64;
begin
  Result := TAtlasTicks.Now;
end;

procedure TAtlasIdeIssueSearchFetch.Tick;
var
  mText: string;
begin
  if not FStarted or not FOpen or (FDebounce.WaitMs(NowMs) <> 0) or not FBudget.HasRoom(NowMs, 1) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(FUse.Feature,
    procedure
    begin
      if FDebounce.Take(NowMs, mText) then
      begin
        FBudget.Use(NowMs, 1);
        Request(FQuery);
        if Assigned(FOnDue) then
        begin
          FOnDue();
        end;
      end;
    end);
end;

procedure TAtlasIdeIssueSearchFetch.StartTicker;
var
  mOwner: TAtlasIdeIssueSearchFetch;
begin
  if FTicker <> nil then
  begin
    Exit;
  end;
  // Eigene Variable: Der Takt hält nur das Objekt; Close und Stop geben ihn frei.
  mOwner := Self;
  FTicker := FEnvironment.Views.Host.StartTicker(cPollMs,
    procedure
    begin
      mOwner.Tick;
    end);
end;

function TAtlasIdeIssueSearchFetch.Worker(const AKeep: IInterface; const AJob: TSearchJob): TProc;
var
  mJob: TSearchJob;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueSearchFetch;
begin
  // Eigene Routine: Die anonyme Methode hält nur diese Werte.
  mJob := AJob;
  mKeep := AKeep;
  mOwner := Self;
  Result :=
    procedure
    var
      mIssues: TArray<TAtlasTrackerIssue>;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mOk := False;
      mError := TAtlasCiFetchError.Network;
      try
        mOk := TAtlasIssueSearchRun.Fetch(mJob.Provider, TAtlasTrackerCall.Create(mJob.Target, mJob.Transport,
          mJob.Use.Limits.TimeoutMs), mJob.Query, mJob.Use.Limits, mIssues, mError);
      except
        // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
        on E: Exception do
        begin
          mOk := False;
          mIssues := nil;
          mError := TAtlasCiFetchError.Network;
          TAtlasGuard.Log(mJob.Use.LogName + ': Abfrage mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mJob.Transport := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(mJob.Use.Feature,
        procedure
        begin
          if mKeep <> nil then
          begin
            mOwner.Answered(mJob.Generation, mJob.Query, mOk, mIssues, mError);
          end;
        end);
    end;
end;

procedure TAtlasIdeIssueSearchFetch.Request(const AQuery: TAtlasIssueSearchQuery);
var
  mJob: TSearchJob;
begin
  FWorkers.Release(False);
  CancelRequest;
  mJob := Default(TSearchJob);
  mJob.Generation := FGeneration;
  mJob.Use := FUse;
  mJob.Query := AQuery;
  mJob.Provider := FProvider;
  mJob.Target := FTarget;
  if (mJob.Provider = nil) or not Assigned(FTransport) then
  begin
    Answered(mJob.Generation, AQuery, False, nil, TAtlasCiFetchError.NotConfigured);
    Exit;
  end;
  // Der Transport entsteht hier, damit eine neue Eingabe ihn abbrechen kann; er liest das Token ohne Dialog.
  mJob.Transport := FTransport(mJob.Provider, mJob.Target);
  if mJob.Transport = nil then
  begin
    Answered(mJob.Generation, AQuery, False, nil, TAtlasCiFetchError.Unauthorized);
    Exit;
  end;
  if not Supports(mJob.Transport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  FWorkers.Start(TThread.CreateAnonymousThread(Worker(Self, mJob)));
end;

procedure TAtlasIdeIssueSearchFetch.Answered(AGeneration: Integer; const AQuery: TAtlasIssueSearchQuery;
  ASucceeded: Boolean; const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);
var
  mName: string;
  mAnswer: TAtlasIssueSearchAnswer;
begin
  FWorkers.Release(False);
  // Neuere Eingabe, abgebrochen oder Oberfläche zu: diese Antwort zählt nicht.
  if not FStarted or (AGeneration <> FGeneration) or not FOpen then
  begin
    Exit;
  end;
  FCancel := nil;
  mName := '';
  if FProvider <> nil then
  begin
    mName := FProvider.Name;
  end;
  TAtlasGuard.Log(TAtlasIssuePaletteSearchPlan.AnswerLog(FUse.LogName, mName, ASucceeded, Length(AIssues),
    AError));
  mAnswer := TAtlasIssuePaletteSearchPlan.AnswerOf(ASucceeded, AError);
  if mAnswer = TAtlasIssueSearchAnswer.Show then
  begin
    FLastQuery := AQuery;
    FLastIssues := AIssues;
    FHasLast := True;
  end;
  if Assigned(FAnswered) then
  begin
    FAnswered(AQuery, mAnswer, AIssues, AError);
  end;
end;

procedure TAtlasIdeIssueSearchFetch.CancelRequest;
begin
  // Die Antwort einer abgebrochenen Anfrage zählt nicht mehr (Generation).
  Inc(FGeneration);
  TAtlasRequestCancel.Drop(FCancel);
end;

procedure TAtlasIdeIssueSearchFetch.Open(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget);
begin
  FOpen := FStarted;
  FProvider := AProvider;
  FTarget := ATarget;
  FQuery := TAtlasIssueSearchQuery.None;
  FHasLast := False;
  FLastIssues := nil;
end;

procedure TAtlasIdeIssueSearchFetch.Cancel;
begin
  FDebounce.Clear;
  CancelRequest;
end;

procedure TAtlasIdeIssueSearchFetch.Search(const AQuery: TAtlasIssueSearchQuery);
begin
  FQuery := AQuery;
  FDebounce.Input(TAtlasIssuePaletteSearchPlan.InputKey(AQuery), NowMs);
  if FOpen then
  begin
    StartTicker;
  end;
end;

function TAtlasIdeIssueSearchFetch.Last(const AQuery: TAtlasIssueSearchQuery;
  out AIssues: TArray<TAtlasTrackerIssue>): Boolean;
begin
  Result := FHasLast and AQuery.SameAs(FLastQuery);
  AIssues := nil;
  if Result then
  begin
    AIssues := FLastIssues;
  end;
end;

procedure TAtlasIdeIssueSearchFetch.Close;
begin
  FOpen := False;
  FTicker := nil;
  Cancel;
  FWorkers.Release(False);
end;

procedure TAtlasIdeIssueSearchFetch.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  FOpen := False;
  Inc(FGeneration);
  // Der Takt gehört dem Hauptthread; die letzte Referenz kann ein Hintergrund-Thread lösen.
  FTicker := nil;
  FDebounce.Clear;
  CancelRequest;
  FWorkers.Release(True);
  FProvider := nil;
  FTransport := nil;
  FAnswered := nil;
  FOnDue := nil;
end;

end.
