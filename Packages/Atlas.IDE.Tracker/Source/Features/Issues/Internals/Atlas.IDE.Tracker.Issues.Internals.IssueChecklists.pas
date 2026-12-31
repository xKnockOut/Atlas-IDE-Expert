/// <summary>Checklisten im Fenster „Atlas-Issue“: Punkte abhaken und hinzufügen über die aktuelle
/// Beschreibung.</summary>
/// <remarks>
/// Checklisten im Fenster „Atlas-Issue“ (#1273, issues.preview.checklists):
/// Klick auf ein Kästchen bzw. „Punkt hinzufügen …“ lädt im Hintergrund die
/// aktuelle Beschreibung (IAtlasTrackerDescriptions), prüft die Zeile
/// (TAtlasChecklist), schreibt zurück und zeigt den neuen Text; ein
/// Schreiben zur Zeit. Durch Tests belegte Punkte (#2644) hakt CheckItems auf
/// demselben Weg in einem Zug ab. Wurde die Beschreibung inzwischen geändert, schreibt
/// Atlas nichts, lädt neu und meldet es. Akzeptanzkriterien in einem Textfeld
/// (#3640) gehen denselben Weg über IAtlasTrackerTextFields; geschrieben wird
/// nur dieses Feld. Lehnt der Tracker ab (401/403) oder
/// kann der Anbieter nicht schreiben, bleibt die Liste für dieses Issue in der
/// Sitzung nur lesbar. Fehlt das Recht (#2437), sperrt es die Liste mit Grund und
/// ersetzt die gemerkte Ablehnung (ForgetDenied, TAtlasIdeIssueLocks).
/// Statusfeld (issues.checklistStatus): Progress liest den Fortschritt aus dem
/// Zwischenspeicher, Prefetch frischt ihn höchstens alle PrefetchMinutes im
/// Hintergrund auf.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueChecklists;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  TAtlasIdeIssueChecklists = class
  public const
    /// <summary>So lange gilt der Fortschritt einer Checkliste im Zwischenspeicher fürs Statusfeld (#1273).</summary>
    cPrefetchMinutes = 10;
  private
    FContext: TAtlasIdeIssueContext;
    /// <summary>Das Issue neu laden (Beschreibung wurde inzwischen geändert).</summary>
    FReload: TProc<TAtlasIssueHistoryEntry>;
    /// <summary>Ein Schreiben ist zu Ende (siehe OnWriteEnded).</summary>
    FOnWriteEnded: TProc<Boolean>;
    // Ein Schreiben zur Zeit, Hinweis nach dem Neuladen, nur lesbare Issues der Sitzung.
    FWriting: Boolean;
    FPendingNotice: string;
    FReadOnly: TStringList;
    // Statusfeld: zuletzt angestoßene Auffrischung (Kennung und Zeit, UTC).
    FPrefetchKey: string;
    FPrefetchAt: TDateTime;
    FPrefetching: Boolean;
  public
    /// <summary>Checklisten über den Kontext AContext; AReload lädt das Issue danach neu.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; const AReload: TProc<TAtlasIssueHistoryEntry>);
    destructor Destroy; override;
    /// <summary>Schalter der Checkliste für AEntry am Frame setzen.</summary>
    procedure Prepare(AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>Nur den Schalter „nur lesend“ für AEntry an AView setzen.</summary>
    procedure UpdateReadOnly(const AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>Gemerkte Ablehnungen zu AEntry und zum Projekt AProject bei demselben Tracker vergessen: Das dort
    /// fehlende Recht (#2437) erklärt sie, und mit dem Recht soll die Liste wieder schreibbar sein.</summary>
    procedure ForgetDenied(const AEntry: TAtlasIssueHistoryEntry; const AProject: string);
    /// <summary>Kästchen AIndex der gezeigten Beschreibung umschalten.</summary>
    procedure Toggle(AIndex: Integer);
    /// <summary>Offene Punkte AItems der gezeigten Beschreibung in einem Zug abhaken (#2644): alle oder keinen.
    /// False, wenn sie sich gerade nicht ändern lässt, z. B. weil ein anderes Schreiben läuft.</summary>
    function CheckItems(const AItems: TArray<TAtlasChecklistItem>): Boolean;
    /// <summary>„Punkt hinzufügen …“: Text erfragen und anhängen.</summary>
    procedure AddTask;
    /// <summary>Kästchen AIndex im Textfeld AName (#3640) umschalten.</summary>
    procedure ToggleField(const AName: string; AIndex: Integer);
    /// <summary>„Punkt hinzufügen …“ im Textfeld AName (#3640): Text erfragen und dort anhängen.</summary>
    procedure AddFieldTask(const AName: string);
    /// <summary>Hinweis für den nächsten frisch geladenen Stand ('' ohne); danach leer.</summary>
    function TakeNotice: string;
    /// <summary>Fortschritt der Checkliste von AKey aus dem Zwischenspeicher (ohne Netz); False ohne Stand.</summary>
    function Progress(const ATarget: TAtlasTrackerTarget; const AKey: string;
      out AProgress: TAtlasChecklistProgress): Boolean;
    /// <summary>Hinweis beim Beenden von AKey: „2 von 3 Akzeptanzkriterien sind noch offen.“ (#3640) aus dem
    /// Zwischenspeicher; '' ohne offene Punkte, ohne Stand oder abgeschaltet.</summary>
    function OpenAcceptance(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Stand von AKey im Hintergrund auffrischen, wenn er fehlt oder älter als PrefetchMinutes ist; je
    /// Kennung höchstens einmal in PrefetchMinutes (auch nach einem Fehler). Ohne Fenster.</summary>
    procedure Prefetch(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Ein Schreiben ist zu Ende, die Checkliste nimmt wieder Änderungen an. True: Die neue Beschreibung steht
    /// im Fenster, oder das Schreiben galt einem anderen Issue. False: Am gezeigten Issue wurde nichts geschrieben.
    /// </summary>
    property OnWriteEnded: TProc<Boolean> read FOnWriteEnded write FOnWriteEnded;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.TextFields,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Views,
  Atlas.Plugin.Markdown.Checklist,
  Atlas.IDE.Tracker.Issues.Internals.Preview;

type
  {$SCOPEDENUMS ON}
  TChecklistChange = (Toggle, Append);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Schreibauftrag an die Beschreibung oder ein Textfeld.</summary>
  TChecklistJob = record
    Entry: TAtlasIssueHistoryEntry;
    Editor: IAtlasTrackerDescriptions;
    /// <summary>Textfeld (#3640), das geändert wird; '' = die Beschreibung.</summary>
    Field: string;
    /// <summary>Schreibt das Textfeld; nil bei der Beschreibung.</summary>
    Fields: IAtlasTrackerTextFields;
    Transport: IAtlasCiTransport;
    Change: TChecklistChange;
    /// <summary>Bei Toggle: Punkte, wie sie angezeigt wurden; alle werden umgeschaltet oder keiner.</summary>
    Items: TArray<TAtlasChecklistItem>;
    /// <summary>Bei Append: Text des neuen Punkts.</summary>
    Text: string;
  end;

  /// <summary>Ergebnis eines Schreibauftrags.</summary>
  TChecklistResult = record
    Applied: Boolean;
    Changed: Boolean;
    /// <summary>Der Tracker hat das Schreiben abgelehnt: keine Schreibrechte.</summary>
    Denied: Boolean;
    Error: TAtlasCiFetchError;
    /// <summary>Der geschriebene Text.</summary>
    Text: string;
    /// <summary>Textfeld des Auftrags; '' = die Beschreibung.</summary>
    Field: string;
  end;

/// <summary>Anfang aller Schlüssel aus ReadOnlyKey zum Tracker ATarget.</summary>
function ReadOnlyPrefix(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := TAtlasTrackerIssueCache.TrackerId(ATarget) + '#';
end;

function ReadOnlyKey(const AEntry: TAtlasIssueHistoryEntry): string;
begin
  Result := ReadOnlyPrefix(AEntry.Target) + LowerCase(AEntry.Key);
end;

/// <summary>Checkliste des gezeigten Issues lässt sich gerade ändern. Nicht, solange schon ein anderes gewählt ist:
/// Bis es geladen ist (und wenn sein Laden scheitert), steht noch das vorige im Fenster.</summary>
function Writable(AOwner: TAtlasIdeIssueChecklists; AView: IAtlasIssueView): Boolean;
begin
  Result := AOwner.FContext.Started and AOwner.FContext.HasCurrent and not AOwner.FWriting and (AView <> nil);
  if Result then
  begin
    Result := AOwner.FContext.Current.SameAs(AOwner.FContext.Shown) and AView.State.HasDetails and
      not (TAtlasIssueFlag.ChecklistReadOnly in AView.Flags) and (AView.State.Locks.Edit = '');
  end;
end;

/// <summary>Im Hintergrund: aktuellen Text der Beschreibung bzw. des Textfelds lesen.</summary>
function ReadCurrent(const AJob: TChecklistJob; out AText: string; out AError: TAtlasCiFetchError): Boolean;
begin
  if AJob.Field <> '' then
  begin
    Result := AJob.Fields.TextField(TAtlasTrackerCall.Create(AJob.Entry.Target, AJob.Transport,
      TAtlasIssuePreview.cTimeoutMs), AJob.Entry.Key, AJob.Field, AText, AError);
  end
  else
  begin
    Result := AJob.Editor.Description(AJob.Entry.Target, AJob.Transport, AJob.Entry.Key,
      TAtlasIssuePreview.cTimeoutMs, AText, AError);
  end;
end;

/// <summary>Im Hintergrund: Beschreibung bzw. Textfeld durch AText ersetzen.</summary>
function WriteCurrent(const AJob: TChecklistJob; const AText: string; out AError: TAtlasCiFetchError): Boolean;
begin
  if AJob.Field <> '' then
  begin
    Result := AJob.Fields.UpdateTextField(TAtlasTrackerCall.Create(AJob.Entry.Target, AJob.Transport,
      TAtlasIssuePreview.cTimeoutMs), AJob.Entry.Key, AJob.Field, AText, AError);
  end
  else
  begin
    Result := AJob.Editor.UpdateDescription(AJob.Entry.Target, AJob.Transport, AJob.Entry.Key, AText,
      TAtlasIssuePreview.cTimeoutMs, AError);
  end;
end;

/// <summary>Im Hintergrund: aktuellen Stand lesen und nur schreiben, wenn der Punkt dort unverändert steht.</summary>
function WriteChecklist(const AJob: TChecklistJob): TChecklistResult;
var
  mCurrent: string;
  mOk: Boolean;
begin
  Result := Default(TChecklistResult);
  Result.Error := TAtlasCiFetchError.Network;
  if not ReadCurrent(AJob, mCurrent, Result.Error) then
  begin
    Exit;
  end;
  if AJob.Change = TChecklistChange.Toggle then
  begin
    mOk := TAtlasChecklist.ToggleAll(mCurrent, AJob.Items, Result.Text);
  end
  else
  begin
    mOk := TAtlasChecklist.Append(mCurrent, AJob.Text, Result.Text);
  end;
  if not mOk then
  begin
    Result.Changed := True;
    Result.Error := TAtlasCiFetchError.None;
  end
  else
  begin
    Result.Applied := WriteCurrent(AJob, Result.Text, Result.Error);
    // Nur eine Ablehnung beim Schreiben heißt „keine Schreibrechte“; Lesefehler nicht.
    Result.Denied := not Result.Applied and (Result.Error = TAtlasCiFetchError.Unauthorized);
  end;
end;

/// <summary>Ergebnis fürs Protokoll, anonym.</summary>
procedure LogWritten(const AProvider: IAtlasTrackerProvider; const AResult: TChecklistResult);
const
  cNotWritten = 'nicht geschrieben (%s)';
  cWritten = 'geschrieben';
  cDescriptionChanged = 'Text geändert';
var
  mText: string;
begin
  if AProvider = nil then
  begin
    Exit;
  end;
  mText := Format(cNotWritten, [TAtlasCiBuild.ErrorKey(AResult.Error)]);
  if AResult.Applied then
  begin
    mText := cWritten;
  end
  else if AResult.Changed then
  begin
    mText := cDescriptionChanged;
  end;
  TAtlasGuard.Log(Format('Issue-Vorschau: Checkliste bei %s %s', [AProvider.Name, mText]));
end;

/// <summary>Meldet das Ende eines Schreibens (OnWriteEnded).</summary>
procedure NotifyEnd(AOwner: TAtlasIdeIssueChecklists; ARetry: Boolean);
begin
  if Assigned(AOwner.FOnWriteEnded) then
  begin
    AOwner.FOnWriteEnded(ARetry);
  end;
end;

/// <summary>Ergebnis im Fenster zeigen; AEntry ist das gezeigte Issue.</summary>
procedure ShowWritten(AOwner: TAtlasIdeIssueChecklists; AView: IAtlasIssueView;
  const AEntry: TAtlasIssueHistoryEntry; const AResult: TChecklistResult);
begin
  if AResult.Applied then
  begin
    AView.ReplaceText(AResult.Field, AResult.Text);
  end
  else if AResult.Changed then
  begin
    // Nichts angewendet: neu laden, danach der Hinweis.
    AOwner.FPendingNotice := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueChecklistChanged);
    if AResult.Field <> '' then
    begin
      AOwner.FPendingNotice := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueFieldChanged, [AResult.Field]);
    end;
    AOwner.FReload(AEntry);
  end
  else if AResult.Denied then
  begin
    AView.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, True);
    AView.ShowError(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueChecklistDenied), TAtlasIssueFix.None);
  end
  else if AResult.Error <> TAtlasCiFetchError.Cancelled then
  begin
    AView.ShowError(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueChecklistFailed,
      [TAtlasIssueMessages.FetchError(AResult.Error, AEntry.Key)]), TAtlasIssueFix.None);
  end;
end;

/// <summary>Im Hauptthread: Zwischenspeicher, nur lesbare Issues und Fenster nachführen.</summary>
procedure Written(AOwner: TAtlasIdeIssueChecklists; const AEntry: TAtlasIssueHistoryEntry;
  const AResult: TChecklistResult);
var
  mView: IAtlasIssueView;
  mDetails: TAtlasTrackerDetails;
  mContext: TAtlasIdeIssueContext;
  mShown: Boolean;
begin
  mContext := AOwner.FContext;
  AOwner.FWriting := False;
  mContext.ReleaseThreads(False);
  if not mContext.Started then
  begin
    Exit;
  end;
  LogWritten(mContext.ProviderOf(AEntry.Target), AResult);
  if AResult.Applied and mContext.Cache.Get(AEntry.Target, AEntry.Key, TAtlasIdeIssueContext.NowUtc, mDetails) then
  begin
    // Der geschriebene Text ist der neue Stand, auch fürs Statusfeld; der Stern stammt weiter aus der Abfrage (#2435).
    if AResult.Field <> '' then
    begin
      mDetails.TextFields := TAtlasTrackerTextField.Replaced(mDetails.TextFields, AResult.Field, AResult.Text);
    end
    else
    begin
      mDetails.Description := AResult.Text;
    end;
    mDetails.Edited(TAtlasIdeIssueContext.NowUtc);
    mContext.Cache.Put(AEntry.Target, mDetails);
  end;
  if AResult.Denied then
  begin
    AOwner.FReadOnly.Add(ReadOnlyKey(AEntry));
  end;
  mView := mContext.View;
  if mView <> nil then
  begin
    mView.SetFlag(TAtlasIssueFlag.ChecklistBusy, False);
  end;
  mShown := mContext.HasCurrent and mContext.Current.SameAs(AEntry);
  if (mView <> nil) and mShown then
  begin
    ShowWritten(AOwner, mView, AEntry, AResult);
  end;
  NotifyEnd(AOwner, AResult.Applied or not mShown);
end;

/// <summary>Schreibauftrag im Hintergrund; das Ergebnis über Written im Hauptthread.</summary>
procedure StartWrite(AOwner: TAtlasIdeIssueChecklists; const AJob: TChecklistJob);
var
  mKeep: IInterface;
  mJob: TChecklistJob;
begin
  mKeep := AOwner.FContext.Keep;
  mJob := AJob;
  AOwner.FContext.Run(TThread.CreateAnonymousThread(
    procedure
    var
      mResult: TChecklistResult;
    begin
      try
        mResult := WriteChecklist(mJob);
      except
        on E: Exception do
        begin
          mResult := Default(TChecklistResult);
          mResult.Error := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Issue-Vorschau: Checkliste mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mResult.Field := mJob.Field;
      mJob.Transport := nil;
      mJob.Editor := nil;
      mJob.Fields := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            Written(AOwner, mJob.Entry, mResult);
          end;
        end);
    end));
end;

/// <summary>Ohne Schreibfähigkeit oder ohne Token wie eine Ablehnung des Trackers.</summary>
function Denied: TChecklistResult;
begin
  Result := Default(TChecklistResult);
  Result.Denied := True;
  Result.Error := TAtlasCiFetchError.Unauthorized;
end;

/// <summary>Schreibauftrag für das gezeigte Issue: Punkte AItems umschalten oder AText anhängen, im Textfeld AField
/// bzw. ('') in der Beschreibung.</summary>
procedure ChangeChecklist(AOwner: TAtlasIdeIssueChecklists; const AField: string; AChange: TChecklistChange;
  const AItems: TArray<TAtlasChecklistItem>; const AText: string);
var
  mJob: TChecklistJob;
  mProvider: IAtlasTrackerProvider;
  mView: IAtlasIssueView;
  mCanWrite: Boolean;
begin
  mJob := Default(TChecklistJob);
  mJob.Entry := AOwner.FContext.Current;
  mJob.Field := AField;
  mJob.Change := AChange;
  mJob.Items := AItems;
  mJob.Text := AText;
  mProvider := AOwner.FContext.ProviderOf(mJob.Entry.Target);
  if AField <> '' then
  begin
    mCanWrite := Supports(mProvider, IAtlasTrackerTextFields, mJob.Fields);
  end
  else
  begin
    mCanWrite := Supports(mProvider, IAtlasTrackerDescriptions, mJob.Editor);
  end;
  if mCanWrite then
  begin
    mJob.Transport := AOwner.FContext.TransportOf(mProvider, mJob.Entry.Target);
  end;
  // Ohne Token darf Atlas nicht schreiben.
  if mJob.Transport = nil then
  begin
    Written(AOwner, mJob.Entry, Denied);
    Exit;
  end;
  AOwner.FWriting := True;
  mView := AOwner.FContext.View;
  if mView <> nil then
  begin
    mView.SetFlag(TAtlasIssueFlag.ChecklistBusy, True);
  end;
  AOwner.FContext.ReleaseThreads(False);
  StartWrite(AOwner, mJob);
end;

/// <summary>„Punkt hinzufügen …“: Text erfragen und im Textfeld AField bzw. ('') in der Beschreibung anhängen.
/// </summary>
procedure AppendItem(AOwner: TAtlasIdeIssueChecklists; const AField: string);
var
  mText: string;
  mEntry: TAtlasIssueHistoryEntry;
begin
  if not Writable(AOwner, AOwner.FContext.View) then
  begin
    Exit;
  end;
  mEntry := AOwner.FContext.Current;
  mText := '';
  if not TAtlasTrackerViews.Prompts.AskText(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueChecklistAddTitle),
    TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueChecklistAddPrompt), mText) or (Trim(mText) = '') then
  begin
    Exit;
  end;
  // Während des Dialogs kann das Fenster gewechselt haben: Der Punkt gehört zum Issue des Klicks.
  if Writable(AOwner, AOwner.FContext.View) and AOwner.FContext.Current.SameAs(mEntry) then
  begin
    ChangeChecklist(AOwner, AField, TChecklistChange.Append, nil, mText);
  end;
end;

/// <summary>Frischer Stand im Zwischenspeicher, oder diese Kennung wurde eben erst versucht.</summary>
function PrefetchFresh(AOwner: TAtlasIdeIssueChecklists; const AEntry: TAtlasIssueHistoryEntry): Boolean;
var
  mDetails: TAtlasTrackerDetails;
  mNow: TDateTime;
begin
  mNow := TAtlasIdeIssueContext.NowUtc;
  Result := AOwner.FContext.Cache.Get(AEntry.Target, AEntry.Key, mNow, mDetails) and
    (mNow - mDetails.Fetched < TAtlasIdeIssueChecklists.cPrefetchMinutes / MinsPerDay);
  if not Result then
  begin
    Result := SameText(AOwner.FPrefetchKey, ReadOnlyKey(AEntry)) and
      (mNow - AOwner.FPrefetchAt < TAtlasIdeIssueChecklists.cPrefetchMinutes / MinsPerDay);
  end;
end;

procedure Prefetched(AOwner: TAtlasIdeIssueChecklists; const AEntry: TAtlasIssueHistoryEntry; ASucceeded: Boolean;
  const ADetails: TAtlasTrackerDetails);
begin
  AOwner.FPrefetching := False;
  AOwner.FContext.ReleaseThreads(False);
  if not AOwner.FContext.Started or not ASucceeded then
  begin
    Exit;
  end;
  AOwner.FContext.Stored(AEntry.Target, ADetails, False);
end;

/// <summary>Auffrischen im Hintergrund; das Ergebnis über Prefetched im Hauptthread.</summary>
procedure StartPrefetch(AOwner: TAtlasIdeIssueChecklists; const AEntry: TAtlasIssueHistoryEntry;
  const AProvider: IAtlasTrackerProvider; const ATransport: IAtlasCiTransport);
var
  mKeep: IInterface;
  mEntry: TAtlasIssueHistoryEntry;
  mProvider: IAtlasTrackerProvider;
  mTransport: IAtlasCiTransport;
  mComments, mOwn: Boolean;
  mStarted: TDateTime;
begin
  mKeep := AOwner.FContext.Keep;
  mEntry := AEntry;
  mProvider := AProvider;
  mTransport := ATransport;
  mComments := TAtlasTrackerIssuesSettings.Current.IssuesPreviewComments;
  mOwn := TAtlasTrackerIssuesSettings.Current.IssuesReactions;
  // Wie beim Laden des Fensters: Stand ist der Beginn der Abfrage.
  mStarted := TAtlasIdeIssueContext.NowUtc;
  AOwner.FContext.Run(TThread.CreateAnonymousThread(
    procedure
    var
      mResult: TAtlasTrackerDetails;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mResult := TAtlasTrackerDetails.Empty;
      mOk := False;
      try
        mOk := mProvider.Details(TAtlasTrackerCall.Create(mEntry.Target, mTransport,
          TAtlasIssuePreview.cTimeoutMs).WithOwn(mOwn), mEntry.Key, mComments, mResult, mError);
      except
        on E: Exception do
        begin
          mOk := False;
          TAtlasGuard.Log('Issue-Vorschau: Details mit ' + E.ClassName + ' abgebrochen'); // german-ok Protokoll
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
            Prefetched(AOwner, mEntry, mOk, mResult);
          end;
        end);
    end));
end;

{ TAtlasIdeIssueChecklists }

constructor TAtlasIdeIssueChecklists.Create(AContext: TAtlasIdeIssueContext;
  const AReload: TProc<TAtlasIssueHistoryEntry>);
begin
  inherited Create;
  FContext := AContext;
  FReload := AReload;
  FReadOnly := TStringList.Create;
  FReadOnly.Sorted := True;
  FReadOnly.Duplicates := dupIgnore;
end;

destructor TAtlasIdeIssueChecklists.Destroy;
begin
  FReload := nil;
  FOnWriteEnded := nil;
  FReadOnly.Free;
  inherited;
end;

procedure TAtlasIdeIssueChecklists.Prepare(AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry);
begin
  AView.SetFlag(TAtlasIssueFlag.Checklists, TAtlasTrackerIssuesSettings.Current.IssuesPreviewChecklists);
  UpdateReadOnly(AView, AEntry);
end;

procedure TAtlasIdeIssueChecklists.ForgetDenied(const AEntry: TAtlasIssueHistoryEntry; const AProject: string);
var
  mPrefix, mKey: string;
  mIndex: Integer;
begin
  mPrefix := ReadOnlyPrefix(AEntry.Target);
  for mIndex := FReadOnly.Count - 1 downto 0 do
  begin
    if FReadOnly[mIndex].StartsWith(mPrefix) then
    begin
      // Ein Tracker hat viele Projekte. Ein verschobenes Issue steht unter der Kennung, mit der es geöffnet wurde.
      mKey := FReadOnly[mIndex].Substring(Length(mPrefix));
      if SameText(mKey, AEntry.Key) or
        SameText(TAtlasTrackerRightAsk.ForIssue(AEntry.Target, mKey, '').Project, AProject) then
      begin
        FReadOnly.Delete(mIndex);
      end;
    end;
  end;
end;

procedure TAtlasIdeIssueChecklists.UpdateReadOnly(const AView: IAtlasIssueView;
  const AEntry: TAtlasIssueHistoryEntry);
var
  mProvider: IAtlasTrackerProvider;
begin
  // Nur lesbar: Anbieter kann nicht schreiben, oder der Tracker hat in dieser Sitzung abgelehnt.
  mProvider := FContext.ProviderOf(AEntry.Target);
  AView.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, (mProvider = nil) or
    not Supports(mProvider, IAtlasTrackerDescriptions) or (FReadOnly.IndexOf(ReadOnlyKey(AEntry)) >= 0));
end;

procedure TAtlasIdeIssueChecklists.Toggle(AIndex: Integer);
var
  mView: IAtlasIssueView;
  mItem: TAtlasChecklistItem;
begin
  mView := FContext.View;
  // Der Punkt, wie er angezeigt wurde; ChangeChecklist vergleicht ihn mit dem aktuellen Text.
  if Writable(Self, mView) and TAtlasChecklist.Find(mView.State.Details.Description, AIndex, mItem) then
  begin
    ChangeChecklist(Self, '', TChecklistChange.Toggle, TArray<TAtlasChecklistItem>.Create(mItem), '');
  end;
end;

function TAtlasIdeIssueChecklists.CheckItems(const AItems: TArray<TAtlasChecklistItem>): Boolean;
begin
  Result := Writable(Self, FContext.View);
  if Result and (Length(AItems) > 0) then
  begin
    ChangeChecklist(Self, '', TChecklistChange.Toggle, AItems, '');
  end;
end;

procedure TAtlasIdeIssueChecklists.AddTask;
begin
  AppendItem(Self, '');
end;

procedure TAtlasIdeIssueChecklists.ToggleField(const AName: string; AIndex: Integer);
var
  mView: IAtlasIssueView;
  mText: string;
  mItem: TAtlasChecklistItem;
begin
  mView := FContext.View;
  if Writable(Self, mView) and TAtlasIssueTextFields.Find(mView.State.Details.TextFields, AName, mText) and
    TAtlasChecklist.Find(mText, AIndex, mItem) then
  begin
    ChangeChecklist(Self, AName, TChecklistChange.Toggle, TArray<TAtlasChecklistItem>.Create(mItem), '');
  end;
end;

function TAtlasIdeIssueChecklists.OpenAcceptance(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
var
  mDetails: TAtlasTrackerDetails;
  mProgress: TAtlasChecklistProgress;
  mOpen: Integer;
begin
  Result := '';
  if not TAtlasTrackerIssuesSettings.Current.IssuesPreviewChecklists or
    not FContext.Cache.Get(ATarget, AKey, TAtlasIdeIssueContext.NowUtc, mDetails) then
  begin
    Exit;
  end;
  mProgress := TAtlasIssueViewRules.Acceptance(mDetails);
  mOpen := mProgress.Total - mProgress.Done;
  if mOpen = 1 then
  begin
    Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueAcceptanceOpenOne, [mProgress.Total]);
  end
  else if mOpen > 1 then
  begin
    Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueAcceptanceOpen, [mOpen, mProgress.Total]);
  end;
end;

procedure TAtlasIdeIssueChecklists.AddFieldTask(const AName: string);
begin
  AppendItem(Self, AName);
end;

function TAtlasIdeIssueChecklists.TakeNotice: string;
begin
  Result := FPendingNotice;
  FPendingNotice := '';
end;

function TAtlasIdeIssueChecklists.Progress(const ATarget: TAtlasTrackerTarget; const AKey: string;
  out AProgress: TAtlasChecklistProgress): Boolean;
var
  mDetails: TAtlasTrackerDetails;
begin
  AProgress := TAtlasChecklistProgress.Create(0, 0);
  Result := (Trim(AKey) <> '') and FContext.Cache.Get(ATarget, AKey, TAtlasIdeIssueContext.NowUtc, mDetails);
  if Result then
  begin
    AProgress := TAtlasChecklist.Progress(mDetails.Description);
  end;
end;

procedure TAtlasIdeIssueChecklists.Prefetch(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mProvider: IAtlasTrackerProvider;
  mTransport: IAtlasCiTransport;
  mEntry: TAtlasIssueHistoryEntry;
begin
  if not FContext.Started or FPrefetching or (Trim(AKey) = '') or not FContext.CanTransport then
  begin
    Exit;
  end;
  mEntry := TAtlasIssueHistoryEntry.Create(ATarget, AKey);
  if PrefetchFresh(Self, mEntry) then
  begin
    Exit;
  end;
  FPrefetchKey := ReadOnlyKey(mEntry);
  FPrefetchAt := TAtlasIdeIssueContext.NowUtc;
  mProvider := FContext.ProviderOf(ATarget);
  mTransport := FContext.TransportOf(mProvider, ATarget);
  if mTransport <> nil then
  begin
    FPrefetching := True;
    FContext.ReleaseThreads(False);
    StartPrefetch(Self, mEntry, mProvider, mTransport);
  end;
end;

end.
