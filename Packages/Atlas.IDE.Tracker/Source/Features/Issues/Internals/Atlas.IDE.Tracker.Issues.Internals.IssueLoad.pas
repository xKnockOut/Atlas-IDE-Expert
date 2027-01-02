/// <summary>Gewähltes Issue im Fenster „Atlas-Issue“ laden und zeigen: erst der letzte Stand, dann frisch
/// (#1264).</summary>
/// <remarks>
/// - Sofort der letzte Stand aus dem Zwischenspeicher, dann die Abfrage im
///   Hintergrund; frisch geladen ersetzt ihn, ohne Netz bleibt er mit Grund
///   stehen.
/// - Den Ablauf (eine Abfrage zur Zeit, vormerken, abbrechen, Antwort nach
///   Generation einordnen) entscheidet TAtlasIssueLoadFlow
///   (Atlas.IDE.Tracker.Issues.Internals.PreviewLoad); diese Unit ist sein Lader: zeigt, startet
///   die Abfrage im Thread, bricht über IAtlasCiCancel ab. Rückkehr über
///   TAtlasMainThread.
/// - Zeigt Baum oder Liste der Verknüpfungen (#1279), Knöpfe nur, wenn der
///   Anbieter schreiben kann; Meldungen der Checklisten (#1273) und
///   Verknüpfungen über dem frischen Stand. Sperren mangels Recht (#2437) vor
///   dem Inhalt, damit er gleich gesperrt entsteht.
/// - Die Felder (#2434) werden nach dem Issue gelesen. Solange im Fenster noch
///   der Text des vorigen Issues steht, fehlt die Feldleiste. Nach einer
///   Änderung lädt das Issue neu (FieldWritten), nach einem Projektwechsel
///   unter der neuen Kennung; Zurück und Vor führen dann auch dorthin.
/// - Stimmen und Reaktionen (#2457): Jeder Stand kommt mit den Klicks ins
///   Fenster, die noch nicht darin stehen; frei sind Klicks erst am gelesenen.
/// Protokoll anonym: Anbieter und Ergebnis, nie Kennung oder Adresse.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueLoad;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.PreviewLoad,
  Atlas.IDE.Tracker.Issues.Internals.IssueParts,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Schalter aus „Meine Issues“ für das gezeigte Issue.</summary>
  TAtlasIssueLoadHooks = record
    /// <summary>„Beginnen“ möglich.</summary>
    CanStart: TFunc<TAtlasTrackerTarget, Boolean>;
    /// <summary>„Anhängen …“ zeigen.</summary>
    CanAttach: TFunc<Boolean>;
    /// <summary>„Prüfen …“ zeigen (#2126).</summary>
    CanReview: TFunc<TAtlasTrackerTarget, TAtlasTrackerIssue, Boolean>;
  end;

  TAtlasIdeIssueLoad = class
  private
    FParts: TAtlasIdeIssueParts;
    FHistory: TAtlasIssueHistory;
    FHooks: TAtlasIssueLoadHooks;
    FFlow: TAtlasIssueLoadFlow;
    /// <summary>Thread der laufenden Abfrage und ihr Abbruch-Griff (nil ohne).</summary>
    FThread: TThread;
    FCancel: IAtlasCiCancel;
    /// <summary>Lader des Ablaufs: Zeigen und Abfrage (TAtlasIssueLoaderStart).</summary>
    function StartFor(const AEntry: TAtlasIssueHistoryEntry; out AGeneration: Integer;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Lader des Ablaufs: eingeordnete Antwort loggen und zeigen.</summary>
    procedure Arrived(const AAnswer: TAtlasIssueLoadAnswer; AStep: TAtlasIssueLoadStep);
    /// <summary>Lader des Ablaufs: die laufende Abfrage abbrechen.</summary>
    procedure CancelRunning;
    /// <summary>Lader des Ablaufs: die laufende Abfrage ist zu Ende; Griff und Thread abgeben.</summary>
    procedure RunEnded;
    /// <summary>Lader des Ablaufs: Generation des jüngsten Wunsches.</summary>
    function CurrentGeneration: Integer;
    /// <summary>Abfrage im Hintergrund; das Ergebnis über den Ablauf (Finished) im Hauptthread.</summary>
    procedure StartLoad(AGeneration: Integer; const AEntry: TAtlasIssueHistoryEntry;
      const AProvider: IAtlasTrackerProvider; const ATransport: IAtlasCiTransport);
    /// <summary>Frisch geladen: Zwischenspeicher, zuletzt geöffnet und Fenster mit den Meldungen der Teile.</summary>
    procedure ShowLoaded(AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry;
      const ADetails: TAtlasTrackerDetails);
    /// <summary>Nicht geladen: ohne Netz der letzte Stand mit Grund, sonst die Meldung; abgebrochen nichts.</summary>
    procedure ShowFailed(AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry; AError: TAtlasCiFetchError);
    /// <summary>Sofort der letzte Stand aus dem Zwischenspeicher; frisch geladen ersetzt ihn.</summary>
    procedure ShowCached(const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>Issue im Frame zeigen; Baum oder Liste (#1279), die Knöpfe nur, wenn der Anbieter schreiben kann.
    /// </summary>
    procedure ShowOn(AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails; const AStatus: string);
    /// <summary>Knöpfe des Verlaufs in der Ansicht nachziehen.</summary>
    procedure UpdateHistory;
  public
    /// <summary>AParts und AHistory gehören dem Aufrufer.</summary>
    constructor Create(AParts: TAtlasIdeIssueParts; AHistory: TAtlasIssueHistory; const AHooks: TAtlasIssueLoadHooks);
    destructor Destroy; override;
    /// <summary>AEntry laden und zeigen; läuft schon eine Abfrage, folgt dieser Wunsch ihr.</summary>
    procedure Load(const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>AEntry nach einer Änderung neu laden (Checkliste, Tags, Stimmen und Reaktionen). Wartet schon ein
    /// anderes Issue, lädt das; dieses kommt frisch, sobald der Benutzer zurückgeht.</summary>
    procedure Reload(const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>Ein Feld des gezeigten Issues ist geändert: neu laden, auch den Verlauf. Nennt AEntry nach einem
    /// Projektwechsel eine andere Kennung, gilt sie ab jetzt, auch für einen ungesendeten Kommentar. Wartet schon ein
    /// anderes Issue, lädt das.</summary>
    procedure FieldWritten(const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>Gezeigtes Issue aus dem Zwischenspeicher zeigen (neuer Frame).</summary>
    procedure ShowCurrent;
    /// <summary>Schalter aus den Hooks, die nicht am Issue hängen: „Anhängen …“.</summary>
    procedure ApplyHookFlags(AView: IAtlasIssueView);
    /// <summary>Laufende Abfrage abbrechen, wartenden Wunsch vergessen.</summary>
    procedure CancelLoad;
    /// <summary>Beendete Threads freigeben; AWait: auf alle warten (Anhalten).</summary>
    procedure ReleaseThreads(AWait: Boolean);
    /// <summary>Hooks lösen und den Ablauf zurücksetzen (beim Abmelden, nach ReleaseThreads(True)).</summary>
    procedure Stop;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

function StaleText(const ADetails: TAtlasTrackerDetails; const AReason: string): string;
var
  mWhen: string;
begin
  mWhen := FormatDateTime('dd.mm.yyyy hh:nn', TTimeZone.Local.ToLocalTime(ADetails.Fetched), FormatSettings);
  if AReason = '' then
  begin
    Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssuePreviewStale, [mWhen]);
  end
  else
  begin
    Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssuePreviewStaleOffline, [mWhen, AReason]);
  end;
end;

/// <summary>Warum zu AAnswer kein Issue da ist, für die Sperren von Feldern und Reaktionen; '' = abgebrochen.</summary>
function FailReason(const AAnswer: TAtlasIssueLoadAnswer): string;
begin
  Result := '';
  if AAnswer.Error <> TAtlasCiFetchError.Cancelled then
  begin
    Result := TAtlasIssueMessages.FetchError(AAnswer.Error, AAnswer.Entry.Key);
  end;
end;

/// <summary>Lader für den Ablauf; eigene Routine, damit die anonymen Methoden nur AOwner fangen.</summary>
function LoaderOf(AOwner: TAtlasIdeIssueLoad): TAtlasIssueLoader;
begin
  Result := Default(TAtlasIssueLoader);
  Result.Start :=
    function(const AEntry: TAtlasIssueHistoryEntry; out AGeneration: Integer; out AError: TAtlasCiFetchError): Boolean
    begin
      Result := AOwner.StartFor(AEntry, AGeneration, AError);
    end;
  Result.Cancel :=
    procedure
    begin
      AOwner.CancelRunning;
    end;
  Result.Ended :=
    procedure
    begin
      AOwner.RunEnded;
    end;
  Result.Generation :=
    function: Integer
    begin
      Result := AOwner.CurrentGeneration;
    end;
  Result.Arrived :=
    procedure(const AAnswer: TAtlasIssueLoadAnswer; AStep: TAtlasIssueLoadStep)
    begin
      AOwner.Arrived(AAnswer, AStep);
    end;
end;

{ TAtlasIdeIssueLoad }

constructor TAtlasIdeIssueLoad.Create(AParts: TAtlasIdeIssueParts; AHistory: TAtlasIssueHistory;
  const AHooks: TAtlasIssueLoadHooks);
begin
  inherited Create;
  FParts := AParts;
  FHistory := AHistory;
  FHooks := AHooks;
  FFlow := TAtlasIssueLoadFlow.Create(LoaderOf(Self));
end;

destructor TAtlasIdeIssueLoad.Destroy;
begin
  FFlow.Free;
  inherited;
end;

procedure TAtlasIdeIssueLoad.UpdateHistory;
var
  mView: IAtlasIssueView;
begin
  mView := FParts.Context.View;
  if mView <> nil then
  begin
    mView.SetHistory(FHistory.CanBack, FHistory.CanForward);
  end;
end;

procedure TAtlasIdeIssueLoad.ShowOn(AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails;
  const AStatus: string);
var
  mContext: TAtlasIdeIssueContext;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mLinks: Boolean;
begin
  mContext := FParts.Context;
  mProvider := nil;
  if mContext.HasCurrent then
  begin
    mProvider := mContext.ProviderOf(mContext.Current.Target);
    // Kennungen im Text und „Beginnen“ gelten für den Tracker des gezeigten Textes (#2645).
    mContext.Shown := mContext.Current;
    FParts.TextLinks.Select(mContext.Shown);
    FParts.Fields.Cover(False);
  end;
  mLinks := TAtlasTrackerIssuesSettings.Current.IssuesPreviewLinks;
  AView.SetFlag(TAtlasIssueFlag.LinksAsTree, mLinks);
  AView.SetFlag(TAtlasIssueFlag.CanWriteLinks, mLinks and Supports(mProvider, IAtlasTrackerLinkWriter));
  AView.SetFlag(TAtlasIssueFlag.CanStart, mContext.HasCurrent and Assigned(FHooks.CanStart) and
    FHooks.CanStart(mContext.Current.Target));
  AView.SetFlag(TAtlasIssueFlag.CanReview, mContext.HasCurrent and Assigned(FHooks.CanReview) and
    FHooks.CanReview(mContext.Current.Target, ADetails.Issue));
  FParts.Locks.Apply(AView, ADetails);
  FParts.Star.Apply(AView, ADetails);
  mDetails := FParts.Reactions.WithClicks(ADetails);
  AView.ShowDetails(mDetails, TAtlasIdeIssueContext.NowUtc, AStatus,
    not TAtlasTrackerIssuesSettings.Current.IssuesPreviewComments);
  // Erst jetzt ist bekannt, wer das Issue angelegt hat; davon hängen die Rechte an Feldern und Reaktionen ab.
  FParts.Fields.UpdateLocks;
  FParts.Reactions.Update;
  // Zusammenfassen (#2462): Knopf nach Kommentaren, Karte aus dem Zwischenspeicher.
  FParts.Summary.Shown(AView, mDetails);
  // Marken der Tests (#2644) unter der Beschreibung, sobald sie steht.
  FParts.Tests.Shown;
end;

procedure TAtlasIdeIssueLoad.ApplyHookFlags(AView: IAtlasIssueView);
begin
  AView.SetFlag(TAtlasIssueFlag.CanAttach, Assigned(FHooks.CanAttach) and FHooks.CanAttach());
end;

procedure TAtlasIdeIssueLoad.ShowLoaded(AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry;
  const ADetails: TAtlasTrackerDetails);
var
  mDetails: TAtlasTrackerDetails;
  mNotice, mWritten: string;
begin
  mDetails := FParts.Context.Stored(AEntry.Target, ADetails, False);
  FParts.Context.Remember(AEntry.Target, mDetails.Issue);
  // Auch ohne Fenster: Ein später geöffnetes findet die Klicks erlaubt.
  FParts.Reactions.Loaded(mDetails);
  // Nach einem abgewiesenen Abhaken (Beschreibung geändert): Hinweis über dem neuen Stand.
  mNotice := FParts.Checklists.TakeNotice;
  // Ebenso nach einer Stimme oder Reaktion, von der offen ist, ob sie ankam.
  mWritten := FParts.Reactions.TakeNotice;
  if mNotice = '' then
  begin
    mNotice := mWritten;
  end;
  if AView = nil then
  begin
    FParts.LinkWrites.TakeNotice(AEntry);
    Exit;
  end;
  AView.SetFlag(TAtlasIssueFlag.Loading, False);
  ApplyHookFlags(AView);
  FParts.Checklists.Prepare(AView, AEntry);
  FParts.Tags.Prepare(AView, AEntry);
  // Meldung nach dem Anlegen bzw. Verknüpfen (#1279) über dem frischen Stand.
  // Mit den gemerkten Stimmen: Ohne Kommentare gefragt, weiß der Tracker oft nichts von der eigenen.
  ShowOn(AView, mDetails, FParts.LinkWrites.TakeNotice(AEntry));
  FParts.Comments.UpdateWrite;
  // Zustände der Kennungen im Text (#2645) erst nach dem Issue selbst: nie zwei Abfragen zugleich.
  FParts.TextLinks.Load(mDetails);
  if mNotice <> '' then
  begin
    AView.ShowError(mNotice, TAtlasIssueFix.None);
  end;
end;

procedure TAtlasIdeIssueLoad.ShowFailed(AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry;
  AError: TAtlasCiFetchError);
var
  mCached: TAtlasTrackerDetails;
begin
  // Die Meldungen gehören zu diesem Issue: Über dem nächsten geladenen wären sie falsch.
  FParts.Checklists.TakeNotice;
  FParts.LinkWrites.TakeNotice(AEntry);
  if AView = nil then
  begin
    Exit;
  end;
  AView.SetFlag(TAtlasIssueFlag.Loading, False);
  if AError = TAtlasCiFetchError.Cancelled then
  begin
    Exit;
  end;
  if FParts.Context.Cache.Get(AEntry.Target, AEntry.Key, TAtlasIdeIssueContext.NowUtc, mCached) then
  begin
    ShowOn(AView, mCached, StaleText(mCached, TAtlasIssueMessages.FetchError(AError, AEntry.Key)));
  end
  else
  begin
    AView.ShowError(TAtlasIssueMessages.FetchError(AError, AEntry.Key), TAtlasIssuePreview.FixOf(AError));
  end;
end;

procedure TAtlasIdeIssueLoad.ShowCached(const AEntry: TAtlasIssueHistoryEntry);
var
  mView: IAtlasIssueView;
  mDetails: TAtlasTrackerDetails;
begin
  mView := FParts.Context.View;
  if mView = nil then
  begin
    Exit;
  end;
  FParts.Checklists.Prepare(mView, AEntry);
  FParts.Tags.Prepare(mView, AEntry);
  if FParts.Context.Cache.Get(AEntry.Target, AEntry.Key, TAtlasIdeIssueContext.NowUtc, mDetails) then
  begin
    ShowOn(mView, mDetails, StaleText(mDetails, ''));
    FParts.Context.Remember(AEntry.Target, mDetails.Issue);
  end;
  mView.SetFlag(TAtlasIssueFlag.Loading, True);
end;

procedure TAtlasIdeIssueLoad.StartLoad(AGeneration: Integer; const AEntry: TAtlasIssueHistoryEntry;
  const AProvider: IAtlasTrackerProvider; const ATransport: IAtlasCiTransport);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueLoad;
  mEntry: TAtlasIssueHistoryEntry;
  mProvider: IAtlasTrackerProvider;
  mTransport: IAtlasCiTransport;
  mComments, mOwn: Boolean;
  mStarted: TDateTime;
begin
  // Der Besitzer der Teile hält auch dieses Objekt; die Antwort kommt nur, solange er lebt.
  mKeep := FParts.Context.Keep;
  mOwner := Self;
  mEntry := AEntry;
  mProvider := AProvider;
  mTransport := ATransport;
  mComments := TAtlasTrackerIssuesSettings.Current.IssuesPreviewComments;
  mOwn := TAtlasTrackerIssuesSettings.Current.IssuesReactions;
  // Stand ist der Beginn der Abfrage: Was währenddessen geschrieben wurde (Stern, #2435), kennt die Antwort nicht.
  mStarted := TAtlasIdeIssueContext.NowUtc;
  FreeAndNil(FThread);
  FThread := TThread.CreateAnonymousThread(
    procedure
    var
      mResult: TAtlasTrackerDetails;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mResult := TAtlasTrackerDetails.Empty;
      mOk := False;
      mError := TAtlasCiFetchError.Network;
      try
        mOk := mProvider.Details(TAtlasTrackerCall.Create(mEntry.Target, mTransport,
          TAtlasIssuePreview.cTimeoutMs).WithOwn(mOwn), mEntry.Key, mComments, mResult, mError);
      except
        // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
        on E: Exception do
        begin
          mOk := False;
          mError := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Issue-Vorschau: Abfrage mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mResult.Fetched := mStarted;
      mTransport := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            mOwner.FFlow.Finished(TAtlasIssueLoadAnswer.Create(AGeneration, mEntry, mOk, mResult, mError));
          end;
        end);
    end);
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

procedure TAtlasIdeIssueLoad.Load(const AEntry: TAtlasIssueHistoryEntry);
begin
  if FParts.Context.Started then
  begin
    FFlow.Request(AEntry);
  end;
end;

procedure TAtlasIdeIssueLoad.Reload(const AEntry: TAtlasIssueHistoryEntry);
begin
  if FParts.Context.Started then
  begin
    FFlow.RequestAgain(AEntry, AEntry);
  end;
end;

procedure TAtlasIdeIssueLoad.FieldWritten(const AEntry: TAtlasIssueHistoryEntry);
var
  mContext: TAtlasIdeIssueContext;
  mBefore, mEntry: TAtlasIssueHistoryEntry;
begin
  mContext := FParts.Context;
  if not mContext.Started or not mContext.HasCurrent then
  begin
    Exit;
  end;
  mBefore := mContext.Current;
  mEntry := AEntry;
  if SameText(mBefore.Key, mEntry.Key) then
  begin
    FParts.History.Refresh;
  end
  else
  begin
    mEntry.Target := FParts.TextLinks.MovedTo(mBefore.Target, mEntry.Key);
    FHistory.Rename(mBefore, mEntry);
    // Vor dem Laden: Das bindet das Kommentarfeld an die neue Kennung.
    FParts.Comments.Moved(mBefore, mEntry);
    if mContext.Shown.SameAs(mBefore) then
    begin
      // Der Text im Fenster ist schon der des umgezogenen Issues.
      mContext.Shown := mEntry;
    end;
  end;
  // Hat der Benutzer inzwischen ein anderes Issue gewählt, folgt das; dieses kommt frisch, sobald er zurückgeht.
  FFlow.RequestAgain(mBefore, mEntry);
end;

function TAtlasIdeIssueLoad.StartFor(const AEntry: TAtlasIssueHistoryEntry; out AGeneration: Integer;
  out AError: TAtlasCiFetchError): Boolean;
var
  mContext: TAtlasIdeIssueContext;
  mProvider: IAtlasTrackerProvider;
  mTransport: IAtlasCiTransport;
begin
  mContext := FParts.Context;
  AGeneration := mContext.Generation;
  AError := TAtlasCiFetchError.Cancelled;
  Result := False;
  if not mContext.Started then
  begin
    // Ein vorgemerkter Wunsch nach dem Abmelden: nichts mehr laden.
    Exit;
  end;
  // Die vorige Abfrage ist zu Ende (eine zur Zeit): ihren Thread abgeben.
  ReleaseThreads(False);
  FParts.Media.Cancel;
  AGeneration := mContext.Select(AEntry);
  FParts.Comments.UpdateWrite;
  // Kommentar und Anhang gehen ab jetzt an das neue Issue, auch wenn noch das alte zu sehen ist.
  FParts.Locks.Update;
  FParts.Development.Select(AEntry.Target, AEntry.Key);
  FParts.History.Select(AEntry.Target, AEntry.Key);
  // Bis zum neuen Text (ShowOn) stünde die Feldleiste neben dem des vorigen Issues.
  FParts.Fields.Cover(not mContext.Shown.SameAs(AEntry));
  FParts.Fields.Select(AEntry.Target, AEntry.Key);
  // Vor dem Stand aus dem Zwischenspeicher: Der gehört schon zum neuen Issue.
  FParts.Reactions.Select(AEntry.Target, AEntry.Key);
  FParts.TextLinks.Cancel;
  UpdateHistory;
  ShowCached(AEntry);
  mProvider := mContext.ProviderOf(AEntry.Target);
  // Der Transport entsteht hier, damit „Abbrechen“ ihn erreicht; er liest das Token ohne Dialog.
  mTransport := mContext.TransportOf(mProvider, AEntry.Target);
  if mTransport = nil then
  begin
    AError := TAtlasIssuePreview.MissingTransport(mProvider <> nil, mContext.CanTransport);
    Exit;
  end;
  if not Supports(mTransport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  StartLoad(AGeneration, AEntry, mProvider, mTransport);
  Result := True;
end;

procedure TAtlasIdeIssueLoad.Arrived(const AAnswer: TAtlasIssueLoadAnswer; AStep: TAtlasIssueLoadStep);
var
  mContext: TAtlasIdeIssueContext;
  mProvider: IAtlasTrackerProvider;
begin
  mContext := FParts.Context;
  if not mContext.Started then
  begin
    Exit;
  end;
  mProvider := mContext.ProviderOf(AAnswer.Entry.Target);
  if mProvider <> nil then
  begin
    TAtlasGuard.Log(Format('Issue-Vorschau: %s, %s', [mProvider.Name,
      TAtlasIdeIssueContext.LoadState(AAnswer.Succeeded, AAnswer.Error)]));
  end;
  case AStep of
    TAtlasIssueLoadStep.Show:
      begin
        ShowLoaded(mContext.View, AAnswer.Entry, AAnswer.Details);
        // Erst nach dem Issue selbst; auch ohne Fenster, damit ein später geöffnetes die Felder findet.
        FParts.Fields.Load;
      end;
    TAtlasIssueLoadStep.Fail:
      begin
        FParts.Reactions.Failed(FailReason(AAnswer));
        ShowFailed(mContext.View, AAnswer.Entry, AAnswer.Error);
        FParts.Fields.Failed(FailReason(AAnswer));
      end;
    TAtlasIssueLoadStep.Pending:
      begin
        // Ein anderer Wunsch wartet und folgt gleich: nichts zeigen.
      end;
    TAtlasIssueLoadStep.Outdated:
      begin
        // Veraltet: ein neuerer Wunsch läuft.
      end;
  end;
end;

procedure TAtlasIdeIssueLoad.CancelRunning;
begin
  TAtlasCiCancels.Cancel(FCancel);
end;

procedure TAtlasIdeIssueLoad.RunEnded;
begin
  FCancel := nil;
  ReleaseThreads(False);
end;

function TAtlasIdeIssueLoad.CurrentGeneration: Integer;
begin
  Result := FParts.Context.Generation;
end;

procedure TAtlasIdeIssueLoad.ShowCurrent;
var
  mContext: TAtlasIdeIssueContext;
  mView: IAtlasIssueView;
  mDetails: TAtlasTrackerDetails;
  mCurrent: TAtlasIssueHistoryEntry;
begin
  mContext := FParts.Context;
  mView := mContext.View;
  if mView = nil then
  begin
    Exit;
  end;
  UpdateHistory;
  FParts.Comments.UpdateWrite;
  if not mContext.HasCurrent then
  begin
    mView.ShowEmpty;
    Exit;
  end;
  mCurrent := mContext.Current;
  FParts.Checklists.Prepare(mView, mCurrent);
  FParts.Tags.Prepare(mView, mCurrent);
  if mContext.Cache.Get(mCurrent.Target, mCurrent.Key, TAtlasIdeIssueContext.NowUtc, mDetails) then
  begin
    ShowOn(mView, mDetails, '');
  end;
end;

procedure TAtlasIdeIssueLoad.CancelLoad;
begin
  FFlow.Cancel;
end;

procedure TAtlasIdeIssueLoad.ReleaseThreads(AWait: Boolean);
begin
  FParts.Context.Retire(FThread);
  FThread := nil;
  FParts.Media.Retire;
  FParts.Context.ReleaseThreads(AWait);
end;

procedure TAtlasIdeIssueLoad.Stop;
begin
  FHooks := Default(TAtlasIssueLoadHooks);
  FCancel := nil;
  FFlow.Reset;
end;

end.
