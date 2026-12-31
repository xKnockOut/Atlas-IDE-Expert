/// <summary>Gemeinsamer Stand der Teile des Fensters „Atlas-Issue“: Anbieter, Transport, Zwischenspeicher, gezeigtes
/// Issue.</summary>
/// <remarks>
/// Gemeinsamer Stand der Teile des Fensters „Atlas-Issue“ (#1264): Anbieter und
/// Transport aus den Hooks, Zwischenspeicher, gezeigtes Issue, Generation der
/// Abfragen, zuletzt geöffnete Issues (#1270) und die Hintergrundthreads, die
/// beim Anhalten abgewartet werden. TAtlasIdeIssueParts
/// (Atlas.IDE.Tracker.Issues.Internals.IssueParts) legt ihn an und gibt ihn den
/// Teilen (Kurzabfrage, Checklisten, Verknüpfungen, Bilder, Kommentar …).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueContext;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearch,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type

  /// <summary>Etwas zum gezeigten Issue ADetails in AView setzen.</summary>
  TAtlasIssueApplyHook = reference to procedure(const AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails);

  TAtlasIdeIssueContext = class
  private
    FOwner: TInterfacedObject;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FProvider: TAtlasTrackerProviderHook;
    FTransport: TAtlasTrackerTransportHook;
    FCache: TAtlasTrackerIssueCache;
    FWorkers: TAtlasWorkerSlot;
    FStarted: Boolean;
    FCurrent: TAtlasIssueHistoryEntry;
    FHasCurrent: Boolean;
    FShown: TAtlasIssueHistoryEntry;
    FGeneration: Integer;
    FRecent: TAtlasRecentIssues;
    FRecentFile: string;
  public
    /// <summary>AOwner hält die Teile; Keep liefert ihn für Rückrufe. ACacheFolder: Ordner des Zwischenspeichers ('' =
    /// nur im Speicher). AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(AOwner: TInterfacedObject; const AProvider: TAtlasTrackerProviderHook;
      const ATransport: TAtlasTrackerTransportHook; const ACacheFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Hält den Besitzer am Leben, solange ein Rückruf ihn fängt.</summary>
    function Keep: IInterface;
    /// <summary>Inhalt des Fensters, falls es existiert; sonst nil.</summary>
    function View: IAtlasIssueView;
    /// <summary>AApply mit dem Fenster und dem gezeigten Issue aufrufen; ohne Fenster oder Issue geschieht nichts.
    /// </summary>
    procedure Refresh(const AApply: TAtlasIssueApplyHook);
    /// <summary>Anbieter des Trackers ATarget; nil ohne.</summary>
    function ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
    /// <summary>Es gibt einen Transport-Hook.</summary>
    function CanTransport: Boolean;
    /// <summary>Transport für AProvider und ATarget; nil ohne Hook oder ohne Token.</summary>
    function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
    /// <summary>Jetzt in UTC.</summary>
    class function NowUtc: TDateTime; static;
    /// <summary>Ergebnis eines Abrufs fürs Log: "geladen" oder "nicht geladen (Fehlerkennung)".</summary>
    class function LoadState(ASucceeded: Boolean; AError: TAtlasCiFetchError): string; static;
    /// <summary>Angemeldet: alten Zwischenspeicher aufräumen, zuletzt geöffnete laden.</summary>
    procedure Start;
    /// <summary>Abgemeldet: neue Generation, keine Hooks mehr.</summary>
    procedure Stop;
    /// <summary>AEntry ist jetzt das gezeigte Issue; liefert die neue Generation.</summary>
    function Select(const AEntry: TAtlasIssueHistoryEntry): Integer;
    /// <summary>AThread (nicht gestartet) merken und starten; ReleaseThreads gibt ihn frei.</summary>
    procedure Run(AThread: TThread);
    /// <summary>AWork im Hintergrund ausführen, danach ADone im Hauptthread, solange der Besitzer läuft. False
    /// vor Start und nach Stop. Eine Ausnahme in AWork steht nur im Protokoll.</summary>
    function RunThen(AFeature: TAtlasFeature; const AWork, ADone: TProc): Boolean;
    /// <summary>Einen eigenen Thread zum Aufräumen übergeben (nil = nichts).</summary>
    procedure Retire(AThread: TThread);
    /// <summary>Beendete Threads freigeben; AWait: auf alle warten (Anhalten).</summary>
    procedure ReleaseThreads(AWait: Boolean);
    /// <summary>Eben gelesenes Issue ADetails in den Zwischenspeicher; Ergebnis ist der abgelegte Stand mit der Zeit
    /// des Lesens. Ohne Kommentare gefragt, bleibt aus dem bisherigen Stand, was der Tracker dann über die Stimmen
    /// nicht sagt (#2457), mit AKeepComments auch die Kommentare.</summary>
    function Stored(const ATarget: TAtlasTrackerTarget; const ADetails: TAtlasTrackerDetails;
      AKeepComments: Boolean): TAtlasTrackerDetails;
    /// <summary>AIssue zuerst unter „zuletzt geöffnet“ und speichern.</summary>
    procedure Remember(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue);
    /// <summary>Zuletzt geöffnete Issues des Trackers ATarget.</summary>
    function RecentIssues(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    property Environment: IAtlasTrackerEnvironment read FEnvironment;
    /// <summary>Zwischenspeicher der Vorschau.</summary>
    property Cache: TAtlasTrackerIssueCache read FCache;
    /// <summary>Läuft die Vorschau?</summary>
    property Started: Boolean read FStarted;
    /// <summary>Gezeigtes Issue (Tracker und Kennung).</summary>
    property Current: TAtlasIssueHistoryEntry read FCurrent;
    /// <summary>Wird ein Issue gezeigt?</summary>
    property HasCurrent: Boolean read FHasCurrent;
    /// <summary>Issue, zu dem Text und Knöpfe im Fenster gehören. Anders als Current erst, wenn etwas zu zeigen
    /// ist: Scheitert das Laden, steht dort weiter das vorige.</summary>
    property Shown: TAtlasIssueHistoryEntry read FShown write FShown;
    /// <summary>Generation der jüngsten Abfrage; ältere Antworten zählen nicht.</summary>
    property Generation: Integer read FGeneration;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Tracker.Issues.Internals.Reactions;

{ TAtlasIdeIssueContext }

constructor TAtlasIdeIssueContext.Create(AOwner: TInterfacedObject; const AProvider: TAtlasTrackerProviderHook;
  const ATransport: TAtlasTrackerTransportHook; const ACacheFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FOwner := AOwner;
  FProvider := AProvider;
  FTransport := ATransport;
  FCache := TAtlasTrackerIssueCache.Create(ACacheFolder, AEnvironment.Files);
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FRecent := TAtlasRecentIssues.Create;
  if ACacheFolder <> '' then
  begin
    FRecentFile := TPath.Combine(ACacheFolder, 'recent.json');
  end;
end;

destructor TAtlasIdeIssueContext.Destroy;
begin
  FWorkers.Free;
  FRecent.Free;
  FCache.Free;
  inherited;
end;

function TAtlasIdeIssueContext.Keep: IInterface;
begin
  Result := FOwner;
end;

function TAtlasIdeIssueContext.View: IAtlasIssueView;
begin
  Result := FEnvironment.Views.IssueView;
end;

procedure TAtlasIdeIssueContext.Refresh(const AApply: TAtlasIssueApplyHook);
var
  mView: IAtlasIssueView;
begin
  mView := View;
  if (mView <> nil) and mView.State.HasDetails then
  begin
    AApply(mView, mView.State.Details);
  end;
end;

function TAtlasIdeIssueContext.ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
begin
  Result := nil;
  if Assigned(FProvider) then
  begin
    Result := FProvider(ATarget.Provider);
  end;
end;

function TAtlasIdeIssueContext.CanTransport: Boolean;
begin
  Result := Assigned(FTransport);
end;

function TAtlasIdeIssueContext.TransportOf(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := nil;
  if Assigned(FTransport) and (AProvider <> nil) then
  begin
    Result := FTransport(AProvider, ATarget);
  end;
end;

class function TAtlasIdeIssueContext.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasIdeIssueContext.LoadState(ASucceeded: Boolean; AError: TAtlasCiFetchError): string;
const
  // Für das Protokoll.
  cLoaded = 'geladen';
  cNotLoaded = 'nicht geladen (%s)';
begin
  Result := cLoaded;
  if not ASucceeded then
  begin
    Result := Format(cNotLoaded, [TAtlasCiBuild.ErrorKey(AError)]);
  end;
end;

procedure TAtlasIdeIssueContext.Start;
begin
  FStarted := True;
  FCache.Prune(NowUtc);
  // Fehlt, unbrauchbar oder gesperrt: leer anfangen (TAtlasDataFile protokolliert).
  if FRecentFile <> '' then
  begin
    FRecent.LoadFromFile(FRecentFile);
  end;
end;

procedure TAtlasIdeIssueContext.Stop;
begin
  FStarted := False;
  Inc(FGeneration);
  FProvider := nil;
  FTransport := nil;
end;

function TAtlasIdeIssueContext.Select(const AEntry: TAtlasIssueHistoryEntry): Integer;
begin
  FCurrent := AEntry;
  FHasCurrent := True;
  Inc(FGeneration);
  Result := FGeneration;
end;

procedure TAtlasIdeIssueContext.Run(AThread: TThread);
begin
  FWorkers.Start(AThread);
end;

function TAtlasIdeIssueContext.RunThen(AFeature: TAtlasFeature; const AWork, ADone: TProc): Boolean;
var
  mKeep: IInterface;
  mFeature: TAtlasFeature;
  mWork, mDone: TProc;
begin
  Result := FStarted;
  if not Result then
  begin
    Exit;
  end;
  ReleaseThreads(False);
  mKeep := Keep;
  mFeature := AFeature;
  mWork := AWork;
  mDone := ADone;
  Run(TThread.CreateAnonymousThread(
    procedure
    begin
      try
        mWork();
      except
        // Kein Dialog, kein Fehler an die IDE.
        on E: Exception do
        begin
          TAtlasGuard.Log('Tracker: background work aborted with ' + E.ClassName);
        end;
      end;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(mFeature,
        procedure
        begin
          // Der Besitzer lebt so lange wie mKeep; nach Stop gilt nichts mehr.
          if (mKeep <> nil) and FStarted then
          begin
            mDone();
          end;
        end);
    end));
end;

procedure TAtlasIdeIssueContext.Retire(AThread: TThread);
begin
  FWorkers.Keep(AThread);
end;

procedure TAtlasIdeIssueContext.ReleaseThreads(AWait: Boolean);
begin
  FWorkers.Release(AWait);
end;

function TAtlasIdeIssueContext.Stored(const ATarget: TAtlasTrackerTarget; const ADetails: TAtlasTrackerDetails;
  AKeepComments: Boolean): TAtlasTrackerDetails;
var
  mCached: TAtlasTrackerDetails;
begin
  Result := ADetails;
  // Wer die Abfrage zeitlich einordnen kann, nennt ihren Beginn; sonst zählt die Ankunft.
  if Result.Fetched = 0 then
  begin
    Result.Fetched := NowUtc;
  end;
  if FCache.Get(ATarget, Result.Key, Result.Fetched, mCached) then
  begin
    Result.Votes := TAtlasReactions.KeptVotes(ADetails, mCached);
    if AKeepComments and not Result.CommentsLoaded and mCached.CommentsLoaded then
    begin
      Result.CommentsLoaded := True;
      Result.Comments := mCached.Comments;
    end;
  end;
  FCache.Put(ATarget, Result);
end;

procedure TAtlasIdeIssueContext.Remember(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue);
begin
  FRecent.Add(ATarget, AIssue);
  if FRecentFile = '' then
  begin
    Exit;
  end;
  try
    FRecent.SaveToFile(FRecentFile);
  except
    // Die Liste bleibt im Speicher; der Grund steht einmal im Protokoll.
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(FRecent.Kind, E);
  end;
end;

function TAtlasIdeIssueContext.RecentIssues(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
begin
  Result := FRecent.Items(ATarget);
end;

end.
