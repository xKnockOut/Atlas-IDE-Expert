/// <summary>Hält gespeicherte Suchen und Trefferzahlen von „Meine Issues“ im Hintergrund aktuell.</summary>
/// <remarks>
/// Neben der Abfrage der Liste (Atlas.IDE.Tracker.Issues.IssuesQuery), damit
/// ein langsam zählender Server die Liste nicht aufhält (#2439, #2440). Eigener
/// Zeitgeber fehlt mit Absicht: Refresh läuft nur, wenn die Kachel sich zeigt
/// oder etwas eintraf, sodass eine Kachel, die niemand sieht, nichts fragt.
/// Je Aufruf ein Projekt, das erste fällige; danach das nächste. Ohne
/// Klappliste (issues.queryPicker), issues.savedQueries und
/// issues.counts.queries gibt es nichts zu fragen. Was die IDE beiträgt, kommt
/// über TAtlasQueryInfoHooks; nur im Hauptthread, gefragt wird im Hintergrund.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.IdeQueryInfo;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.QueryInfo,
  Atlas.IDE.Tracker.Issues.SavedQueryBook;

type
  /// <summary>Tracker und eigene Abfragen von AProject in APlan; False ohne Tracker.</summary>
  TAtlasQueryInfoPlanHook = reference to function(const AProject: string; out APlan: TAtlasQueryInfoPlan): Boolean;
  /// <summary>Transport zu ATarget mit dem Token aus dem Anmeldespeicher; nil ohne. Läuft im Hintergrund.</summary>
  TAtlasQueryInfoTransportHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False = nicht gestartet.</summary>
  TAtlasQueryInfoRunHook = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was „Meine Issues“ beiträgt; alle Felder sind gesetzt.</summary>
  TAtlasQueryInfoHooks = record
    /// <summary>Gezeigte Projekte.</summary>
    Projects: TFunc<TArray<string>>;
    /// <summary>Tracker und eigene Abfragen eines Projekts.</summary>
    Plan: TAtlasQueryInfoPlanHook;
    /// <summary>Anbieter zum Namen; nil ohne.</summary>
    Provider: TFunc<string, IAtlasTrackerProvider>;
    /// <summary>Transport mit Token (im Hintergrund).</summary>
    Transport: TAtlasQueryInfoTransportHook;
    /// <summary>Hintergrundarbeit.</summary>
    Run: TAtlasQueryInfoRunHook;
    /// <summary>Neue Trefferzahlen zum Projekt.</summary>
    Counted: TProc<string, TAtlasQueryInfo>;
    /// <summary>Andere gespeicherte Suchen: Klappliste und Wahl neu bilden.</summary>
    SavedChanged: TProc;
  end;

  /// <summary>Lädt gespeicherte Suchen und zählt Treffer, wenn fällig.</summary>
  TAtlasIdeQueryInfo = class
  private
    /// <summary>Beiträge von „Meine Issues“.</summary>
    FHooks: TAtlasQueryInfoHooks;
    /// <summary>Gemerkte Suchen; gehören dem Aufrufer.</summary>
    FBook: TAtlasSavedQueryBook;
    /// <summary>Fristen der Zahlen.</summary>
    FClock: TAtlasQueryCountClock;
    /// <summary>Eine Frage läuft.</summary>
    FBusy: Boolean;
    /// <summary>Was in AProject jetzt zu fragen ist; False, wenn nichts fällig ist.</summary>
    function PlanFor(const AProject: string; out APlan: TAtlasQueryInfoPlan; out AProvider: IAtlasTrackerProvider):
      Boolean;
    /// <summary>APlan im Hintergrund bei AProvider ausführen.</summary>
    procedure Ask(const AProject: string; const APlan: TAtlasQueryInfoPlan; const AProvider: IAtlasTrackerProvider);
    /// <summary>Antwort AInfo auf APlan merken, dann das nächste Projekt.</summary>
    procedure Answered(const AProject: string; const APlan: TAtlasQueryInfoPlan; const AInfo: TAtlasQueryInfo);
  public
    /// <summary>Dienst mit den Beiträgen AHooks und der Ablage ABook; fragt noch nichts.</summary>
    constructor Create(const AHooks: TAtlasQueryInfoHooks; ABook: TAtlasSavedQueryBook);
    /// <summary>Gibt die Fristen frei; laufende Arbeit hält der Aufrufer vorher an.</summary>
    destructor Destroy; override;
    /// <summary>Das erste fällige Projekt fragen; nichts, solange eine Frage läuft.</summary>
    procedure Refresh;
    /// <summary>„Tracker jetzt abfragen“: Suchen und Zahlen gleich neu.</summary>
    procedure Expire;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Queries;

const
  /// <summary>Protokoll, anonym: Anbieter, Anzahlen, Fehlerart.</summary>
  cLogAsked = 'Meine Issues: %s, %d gespeicherte Suchen, %d Abfragen gezählt (%s)'; // german-ok: Protokoll
  /// <summary>Fehler im Hintergrund.</summary>
  cLogAborted = 'Meine Issues: Zählen beim Tracker mit %s abgebrochen'; // german-ok: Protokoll

/// <summary>Im Hintergrund: APlan bei AProvider; Fehler werden zu Netzfehlern, ohne Token kein Netz.</summary>
function AnswerTo(const APlan: TAtlasQueryInfoPlan; const AProvider: IAtlasTrackerProvider;
  const ATransport: TAtlasQueryInfoTransportHook): TAtlasQueryInfo;
var
  mTransport: IAtlasCiTransport;
begin
  Result := Default(TAtlasQueryInfo);
  Result.Error := TAtlasCiFetchError.NoCredentials;
  try
    mTransport := ATransport(AProvider, APlan.Target);
    if mTransport <> nil then
    begin
      Result := TAtlasQueryInfoReader.Ask(AProvider, mTransport, APlan,
        function: Boolean
        begin
          Result := TAtlasShutdown.Signalled;
        end);
    end;
  except
    on E: Exception do
    begin
      Result := Default(TAtlasQueryInfo);
      Result.Error := TAtlasCiFetchError.Network;
      TAtlasGuard.Log(Format(cLogAborted, [E.ClassName], TFormatSettings.Invariant));
    end;
  end;
end;

{ TAtlasIdeQueryInfo }

constructor TAtlasIdeQueryInfo.Create(const AHooks: TAtlasQueryInfoHooks; ABook: TAtlasSavedQueryBook);
begin
  inherited Create;
  FHooks := AHooks;
  FBook := ABook;
  FClock := TAtlasQueryCountClock.Create;
end;

destructor TAtlasIdeQueryInfo.Destroy;
begin
  FClock.Free;
  inherited;
end;

function TAtlasIdeQueryInfo.PlanFor(const AProject: string; out APlan: TAtlasQueryInfoPlan;
  out AProvider: IAtlasTrackerProvider): Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  AProvider := nil;
  mSettings := TAtlasSettings.Current;
  if not FHooks.Plan(AProject, APlan) then
  begin
    Exit(False);
  end;
  AProvider := FHooks.Provider(APlan.Target.Provider);
  if AProvider = nil then
  begin
    Exit(False);
  end;
  APlan.Saved := nil;
  APlan.LoadSaved := False;
  if mSettings.IssuesSavedQueries then
  begin
    APlan.Saved := FBook.QueriesOf(APlan.Target);
    APlan.LoadSaved := Supports(AProvider, IAtlasTrackerSavedQueries) and FBook.Due(APlan.Target);
  end;
  APlan.CountHits := mSettings.IssuesCountsQueries and
    FClock.Due(AProject, TAtlasTrackerQueries.WithSaved(APlan.Own, APlan.Saved));
  Result := APlan.LoadSaved or APlan.CountHits;
end;

procedure TAtlasIdeQueryInfo.Ask(const AProject: string; const APlan: TAtlasQueryInfoPlan;
  const AProvider: IAtlasTrackerProvider);
var
  mProject: string;
  mPlan: TAtlasQueryInfoPlan;
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasQueryInfoTransportHook;
  mInfo: TAtlasQueryInfo;
begin
  mProject := AProject;
  mPlan := APlan;
  mProvider := AProvider;
  mTransport := FHooks.Transport;
  FBusy := True;
  if not FHooks.Run(
    procedure
    begin
      mInfo := AnswerTo(mPlan, mProvider, mTransport);
    end,
    procedure
    begin
      Answered(mProject, mPlan, mInfo);
    end) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasIdeQueryInfo.Answered(const AProject: string; const APlan: TAtlasQueryInfoPlan;
  const AInfo: TAtlasQueryInfo);
var
  mChanged: Boolean;
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  FBusy := False;
  mChanged := False;
  if APlan.LoadSaved then
  begin
    if AInfo.SavedLoaded then
    begin
      mChanged := FBook.Keep(APlan.Target, AInfo.Saved);
    end
    else
    begin
      FBook.Failed(APlan.Target);
    end;
  end;
  if APlan.CountHits then
  begin
    // Auch ohne Antwort gilt die Frist: sonst fragte jede Anzeige der Kachel gleich wieder.
    mQueries := AInfo.Queries;
    if Length(mQueries) = 0 then
    begin
      mQueries := TAtlasTrackerQueries.WithSaved(APlan.Own, APlan.Saved);
    end;
    FClock.Counted(AProject, mQueries);
    FHooks.Counted(AProject, AInfo);
  end;
  TAtlasGuard.Log(Format(cLogAsked, [APlan.Target.Provider, Length(AInfo.Saved), Length(AInfo.Counts),
    TAtlasCiBuild.ErrorKey(AInfo.Error)], TFormatSettings.Invariant));
  if mChanged then
  begin
    FHooks.SavedChanged();
  end;
  Refresh;
end;

procedure TAtlasIdeQueryInfo.Refresh;
var
  mProject: string;
  mPlan: TAtlasQueryInfoPlan;
  mProvider: IAtlasTrackerProvider;
begin
  if FBusy or not TAtlasSettings.Current.IssuesQueryPicker then
  begin
    Exit;
  end;
  for mProject in FHooks.Projects() do
  begin
    if PlanFor(mProject, mPlan, mProvider) then
    begin
      Ask(mProject, mPlan, mProvider);
      Exit;
    end;
  end;
end;

procedure TAtlasIdeQueryInfo.Expire;
begin
  FBook.Expire;
  FClock.Expire;
end;

end.
