/// <summary>Verknüpfungen im Fenster „Atlas-Issue“ schreiben: „Unteraufgabe anlegen …“ und „Verknüpfen …“.</summary>
/// <remarks>
/// Verknüpfungen im Fenster „Atlas-Issue“ (#1279, issues.preview.links): kann
/// der Anbieter schreiben (IAtlasTrackerLinkWriter), legen „Unteraufgabe
/// anlegen …“ und „Verknüpfen …“ nach dem Dialog im Hintergrund an
/// (Zeitgrenze WriteTimeoutMs), danach lädt das Fenster neu und meldet das
/// Ergebnis über dem Inhalt. CheckBlocked liest für „Beginnen“
/// (issues.warnBlocked) die Verknüpfungen frisch (BlockedTimeoutMs, ohne
/// Kommentare), ohne Netz aus dem Zwischenspeicher.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueLinkWrites;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext;

type
  /// <summary>Schreibender Auftrag im Hintergrund (#1279); AKey: Kennung des angelegten bzw. verknüpften Issues.
  /// </summary>
  TAtlasIssueWriteWork = reference to function(const AWriter: IAtlasTrackerLinkWriter;
    const ATransport: IAtlasCiTransport; out AKey: string; out AError: TAtlasCiFetchError): Boolean;
  /// <summary>Ende eines schreibenden Auftrags, im Hauptthread.</summary>
  TAtlasIssueWriteDone = reference to procedure(ASucceeded: Boolean; const AKey: string;
    AError: TAtlasCiFetchError);
  /// <summary>Ergebnis von CheckBlocked im Hauptthread: AKnown = frisch geladen oder aus dem Zwischenspeicher.
  /// </summary>
  TAtlasIssueBlockedDone = reference to procedure(AKnown: Boolean; const ADetails: TAtlasTrackerDetails);

  TAtlasIdeIssueLinkWrites = class
  public const
    /// <summary>Zeitgrenze für Anlegen und Verknüpfen (#1279).</summary>
    cWriteTimeoutMs = 15000;
    /// <summary>Zeitgrenze der Prüfung vor „Beginnen“ (#1279).</summary>
    cBlockedTimeoutMs = 5000;
  private
    FContext: TAtlasIdeIssueContext;
    /// <summary>Das gezeigte Issue neu laden.</summary>
    FRefresh: TProc;
    /// <summary>Meldung nach Anlegen bzw. Verknüpfen, gezeigt mit dem frisch geladenen Stand.</summary>
    FNotice: string;
    /// <summary>Issue, zu dem FNotice gehört.</summary>
    FNoticeEntry: TAtlasIssueHistoryEntry;
  public
    /// <summary>Über den Kontext AContext; ARefresh lädt das Issue danach neu.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; const ARefresh: TProc);
    destructor Destroy; override;
    /// <summary>„Unteraufgabe anlegen …“ für das gezeigte Issue.</summary>
    procedure CreateSubtask;
    /// <summary>„Verknüpfen …“ für das gezeigte Issue.</summary>
    procedure AddLink;
    /// <summary>Meldung für den frisch geladenen Stand von AEntry ('' ohne oder für ein anderes Issue); danach leer.
    /// </summary>
    function TakeNotice(const AEntry: TAtlasIssueHistoryEntry): string;
    /// <summary>Verknüpfungen von AKey für die Warnung beim Beginnen (#1279): frisch im Hintergrund, ohne Antwort
    /// der letzte Stand; ADone im Hauptthread (sofort, wenn kein Transport da ist).</summary>
    procedure CheckBlocked(const ATarget: TAtlasTrackerTarget; const AKey: string;
      const ADone: TAtlasIssueBlockedDone);
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Internals.Keys;

/// <summary>Projekt einer YouTrack-Kennung ("ATL-12" → "ATL"); '' ohne Bindestrich.</summary>
function ProjectOfKey(const AKey: string): string;
var
  mAt: Integer;
begin
  Result := '';
  mAt := LastDelimiter('-', AKey);
  if mAt > 1 then
  begin
    Result := Copy(AKey, 1, mAt - 1);
  end;
end;

/// <summary>Kennung und Tracker des gezeigten Issues mit Inhalt; sonst False. Beide vom gezeigten: Gewählt sein kann
/// schon ein anderes, das noch lädt oder dessen Laden gescheitert ist.</summary>
function ShownIssue(AOwner: TAtlasIdeIssueLinkWrites; out AKey: string; out ATarget: TAtlasTrackerTarget): Boolean;
var
  mView: IAtlasIssueView;
begin
  AKey := '';
  ATarget := AOwner.FContext.Shown.Target;
  mView := AOwner.FContext.View;
  Result := AOwner.FContext.Started and AOwner.FContext.HasCurrent and (mView <> nil);
  Result := Result and mView.State.HasDetails;
  if Result then
  begin
    AKey := mView.State.Details.Key;
  end;
end;

/// <summary>AEntry ist geschrieben: neu laden und AText über dem neuen Stand zeigen.</summary>
procedure Written(AOwner: TAtlasIdeIssueLinkWrites; const AEntry: TAtlasIssueHistoryEntry; const AText: string);
begin
  if not AOwner.FContext.Started then
  begin
    Exit;
  end;
  TAtlasGuard.Log('Issue-Vorschau: Verknüpfung geschrieben');
  // Neu laden: Der Baum zeigt die neue Unteraufgabe bzw. Verknüpfung, die Meldung steht darüber.
  AOwner.FNotice := AText;
  AOwner.FNoticeEntry := AEntry;
  AOwner.FRefresh();
end;

procedure WriteFailed(AOwner: TAtlasIdeIssueLinkWrites; const AText: string; AError: TAtlasCiFetchError);
var
  mView: IAtlasIssueView;
begin
  if not AOwner.FContext.Started then
  begin
    Exit;
  end;
  TAtlasGuard.Log('Issue-Vorschau: Schreiben nicht möglich (' + TAtlasCiBuild.ErrorKey(AError) + ')');
  mView := AOwner.FContext.View;
  if mView <> nil then
  begin
    mView.ShowError(AText, TAtlasIssuePreview.FixOf(AError));
  end;
end;

/// <summary>AWork im Hintergrund; ADone im Hauptthread.</summary>
procedure StartWrite(AOwner: TAtlasIdeIssueLinkWrites; const AWriter: IAtlasTrackerLinkWriter;
  const ATransport: IAtlasCiTransport; const AWork: TAtlasIssueWriteWork; const ADone: TAtlasIssueWriteDone);
var
  mWriter: IAtlasTrackerLinkWriter;
  mTransport: IAtlasCiTransport;
begin
  mWriter := AWriter;
  mTransport := ATransport;
  AOwner.FContext.Run(TThread.CreateAnonymousThread(
    procedure
    var
      mKey: string;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mKey := '';
      mError := TAtlasCiFetchError.Network;
      mOk := False;
      try
        mOk := AWork(mWriter, mTransport, mKey, mError);
      except
        // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
        on E: Exception do
        begin
          mOk := False;
          mError := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Issue-Vorschau: Schreiben mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mTransport := nil;
      mWriter := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          ADone(mOk, mKey, mError);
        end);
    end));
end;

procedure RunWrite(AOwner: TAtlasIdeIssueLinkWrites; const ATarget: TAtlasTrackerTarget;
  const AWork: TAtlasIssueWriteWork; const ADone: TAtlasIssueWriteDone);
var
  mProvider: IAtlasTrackerProvider;
  mWriter: IAtlasTrackerLinkWriter;
  mTransport: IAtlasCiTransport;
  mView: IAtlasIssueView;
begin
  mProvider := AOwner.FContext.ProviderOf(ATarget);
  if not Supports(mProvider, IAtlasTrackerLinkWriter, mWriter) or not AOwner.FContext.CanTransport then
  begin
    ADone(False, '', TAtlasCiFetchError.NotConfigured);
    Exit;
  end;
  // Liest das Token ohne Dialog; ohne Token wie eine abgelehnte Anmeldung (Knopf „Token hinterlegen …“).
  mTransport := AOwner.FContext.TransportOf(mProvider, ATarget);
  if mTransport = nil then
  begin
    ADone(False, '', TAtlasCiFetchError.Unauthorized);
    Exit;
  end;
  mView := AOwner.FContext.View;
  if mView <> nil then
  begin
    mView.ShowError(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueLinkWorking), TAtlasIssueFix.None);
  end;
  AOwner.FContext.ReleaseThreads(False);
  StartWrite(AOwner, mWriter, mTransport, AWork, ADone);
end;

/// <summary>Meldung nach dem Anlegen einer Unteraufgabe unter AParent.</summary>
procedure SubtaskDone(AOwner: TAtlasIdeIssueLinkWrites; ASucceeded: Boolean; const AKey: string;
  const AParent: TAtlasIssueHistoryEntry; AError: TAtlasCiFetchError);
begin
  if ASucceeded then
  begin
    Written(AOwner, AParent, TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueSubtaskCreated, [AKey]));
  end
  else if AKey <> '' then
  begin
    WriteFailed(AOwner, TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueSubtaskNotLinked, [AKey,
      TAtlasIssueMessages.FetchError(AError, AParent.Key)]), AError);
  end
  else
  begin
    WriteFailed(AOwner, TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueSubtaskFailed,
      [TAtlasIssueMessages.FetchError(AError, AParent.Key)]), AError);
  end;
end;

type
  /// <summary>Prüfung vor „Beginnen“: was abgefragt wird und was ohne Antwort gilt.</summary>
  TBlockedJob = record
    Target: TAtlasTrackerTarget;
    Key: string;
    Provider: IAtlasTrackerProvider;
    Transport: IAtlasCiTransport;
    /// <summary>Ohne Antwort: Stand aus dem Zwischenspeicher (Known = vorhanden).</summary>
    Known: Boolean;
    Cached: TAtlasTrackerDetails;
  end;

/// <summary>Frischer Stand im Hintergrund; ohne Antwort AJob.Known/AJob.Cached.</summary>
procedure StartBlocked(AOwner: TAtlasIdeIssueLinkWrites; const AJob: TBlockedJob; const ADone: TAtlasIssueBlockedDone);
var
  mJob: TBlockedJob;
begin
  mJob := AJob;
  AOwner.FContext.Run(TThread.CreateAnonymousThread(
    procedure
    var
      mDetails: TAtlasTrackerDetails;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mDetails := TAtlasTrackerDetails.Empty;
      mOk := False;
      try
        mOk := mJob.Provider.Details(TAtlasTrackerCall.Create(mJob.Target, mJob.Transport,
          TAtlasIdeIssueLinkWrites.cBlockedTimeoutMs), mJob.Key, False, mDetails, mError);
      except
        on E: Exception do
        begin
          mOk := False;
          TAtlasGuard.Log('Issue-Vorschau: Prüfung vor „Beginnen“ mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mJob.Transport := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          // Ohne Antwort der letzte Stand aus dem Zwischenspeicher.
          if mOk then
          begin
            ADone(True, mDetails);
          end
          else
          begin
            ADone(mJob.Known, mJob.Cached);
          end;
        end);
    end));
end;

{ TAtlasIdeIssueLinkWrites }

constructor TAtlasIdeIssueLinkWrites.Create(AContext: TAtlasIdeIssueContext; const ARefresh: TProc);
begin
  inherited Create;
  FContext := AContext;
  FRefresh := ARefresh;
end;

destructor TAtlasIdeIssueLinkWrites.Destroy;
begin
  FRefresh := nil;
  inherited;
end;

procedure TAtlasIdeIssueLinkWrites.CreateSubtask;
var
  mTarget: TAtlasTrackerTarget;
  mParent, mProject, mTitle, mDescription: string;
  mShown: TAtlasIssueHistoryEntry;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueLinkWrites;
begin
  if not ShownIssue(Self, mParent, mTarget) then
  begin
    Exit;
  end;
  mShown := FContext.Shown;
  // Vorbelegt: das Projekt des übergeordneten Issues (GitHub owner/repo, YouTrack Kürzel).
  mProject := mTarget.Project;
  if mProject = '' then
  begin
    mProject := ProjectOfKey(mParent);
  end;
  if not FContext.Environment.Views.Links.Subtask(mParent, mProject, mTitle, mDescription) then
  begin
    Exit;
  end;
  mKeep := FContext.Keep;
  mOwner := Self;
  RunWrite(Self, mTarget,
    function(const AWriter: IAtlasTrackerLinkWriter; const ATransport: IAtlasCiTransport; out AKey: string;
      out AError: TAtlasCiFetchError): Boolean
    begin
      Result := AWriter.CreateSubtask(TAtlasTrackerCall.Create(mTarget, ATransport, cWriteTimeoutMs), mParent, mTitle,
        mDescription, AKey, AError);
    end,
    procedure(ASucceeded: Boolean; const AKey: string; AError: TAtlasCiFetchError)
    begin
      if mKeep <> nil then
      begin
        SubtaskDone(mOwner, ASucceeded, AKey, mShown, AError);
      end;
    end);
end;

procedure TAtlasIdeIssueLinkWrites.AddLink;
var
  mTarget: TAtlasTrackerTarget;
  mKey, mOther: string;
  mShown: TAtlasIssueHistoryEntry;
  mKind: TAtlasTrackerLinkKind;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueLinkWrites;
begin
  if not ShownIssue(Self, mKey, mTarget) then
  begin
    Exit;
  end;
  mShown := FContext.Shown;
  if not FContext.Environment.Views.Links.LinkIssue(mKey, TAtlasTrackerKeys.Form(mTarget.Provider), mKind, mOther) then
  begin
    Exit;
  end;
  mKeep := FContext.Keep;
  mOwner := Self;
  RunWrite(Self, mTarget,
    function(const AWriter: IAtlasTrackerLinkWriter; const ATransport: IAtlasCiTransport; out AKey: string;
      out AError: TAtlasCiFetchError): Boolean
    begin
      AKey := mOther;
      Result := AWriter.AddLink(TAtlasTrackerCall.Create(mTarget, ATransport, cWriteTimeoutMs), mKey, mKind, mOther,
        AError);
    end,
    procedure(ASucceeded: Boolean; const AKey: string; AError: TAtlasCiFetchError)
    begin
      if mKeep = nil then
      begin
        Exit;
      end;
      if ASucceeded then
      begin
        Written(mOwner, mShown, TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueLinkAdded, [mKey, mOther]));
      end
      else
      begin
        WriteFailed(mOwner, TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueLinkFailed,
          [TAtlasIssueMessages.FetchError(AError, mOther)]), AError);
      end;
    end);
end;

function TAtlasIdeIssueLinkWrites.TakeNotice(const AEntry: TAtlasIssueHistoryEntry): string;
begin
  Result := '';
  if FNoticeEntry.SameAs(AEntry) then
  begin
    Result := FNotice;
  end;
  FNotice := '';
end;

procedure TAtlasIdeIssueLinkWrites.CheckBlocked(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const ADone: TAtlasIssueBlockedDone);
var
  mJob: TBlockedJob;
begin
  mJob := Default(TBlockedJob);
  mJob.Target := ATarget;
  mJob.Key := AKey;
  mJob.Cached := TAtlasTrackerDetails.Empty;
  mJob.Known := FContext.Started and FContext.Cache.Get(ATarget, AKey, TAtlasIdeIssueContext.NowUtc, mJob.Cached);
  if FContext.Started then
  begin
    mJob.Provider := FContext.ProviderOf(ATarget);
  end;
  mJob.Transport := FContext.TransportOf(mJob.Provider, ATarget);
  if mJob.Transport = nil then
  begin
    ADone(mJob.Known, mJob.Cached);
    Exit;
  end;
  FContext.ReleaseThreads(False);
  StartBlocked(Self, mJob, ADone);
end;

end.
