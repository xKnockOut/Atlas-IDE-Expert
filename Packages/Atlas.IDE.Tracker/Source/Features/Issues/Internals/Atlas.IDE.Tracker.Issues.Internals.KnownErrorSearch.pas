/// <summary>Bekannte Fehler beim Exception-Halt, Teil des Trackers: Suche beim Tracker und Kommentar.</summary>
/// <remarks>
/// Bekannte Fehler beim Exception-Halt (#2460), Teil des Trackers, über den
/// Vertrag Atlas.IDE.Base.Foundation.KnownErrors (Debugger und Tracker kennen sich
/// nicht). TAtlasTrackerKnownErrors beantwortet IAtlasTrackerKnownErrors (für den Debugger über
/// Atlas.IDE.Tracker.Adapters.KnownErrors als IAtlasKnownErrors), solange
/// „Meine Issues“ läuft:
/// - Lookup: Signatur und Suchtexte aus Atlas.IDE.Tracker.Issues.Internals.KnownErrors; Treffer
///   aus dem Zwischenspeicher der Sitzung, sonst eine Suche im Hintergrund beim
///   Tracker des gestarteten Projekts (bis zu drei Freitextsuchen, je höchstens
///   cTimeoutMs). Das Ende meldet IAtlasKnownErrorsView.KnownErrorsChanged.
///   Ohne Netz bleibt die Signatur für die Sitzung ohne Treffer.
/// - Run: Öffnen im Fenster „Atlas-Issue“, Kommentar über den Schreibweg von
///   „Beginnen“ (issues.syncState), Wieder öffnen = Kommentar und Öffnen (den
///   Zustand setzt der Benutzer dort), Neues Issue über „Issue anlegen …“.
/// - Ohne das Recht „Kommentieren“ (#2437) meldet Lookup CanComment = False, die
///   Leiste zeigt den Knopf dann nicht; Wieder öffnen kommt ohne Kommentar aus.
/// Ohne issues.debugKnownErrors antwortet Lookup mit Off. Hauptthread.
/// Protokoll ohne Kennung, Titel oder Meldung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.KnownErrorSearch;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.KnownErrors,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Tracker.Issues.Contract.KnownErrors,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  TAtlasTrackerKnownErrors = class(TInterfacedObject, IAtlasTrackerKnownErrors)
  public const
    /// <summary>Zeitgrenze je Suche beim Tracker.</summary>
    cTimeoutMs = 5000;
  private type
    /// <summary>Eine Suche, wie sie in den Hintergrund geht.</summary>
    TJob = record
      Key: string;
      Queries: TArray<string>;
      Provider: IAtlasTrackerProvider;
      Target: TAtlasTrackerTarget;
      EndStates: TArray<string>;
      Transport: IAtlasCiTransport;
    end;
  private
    FContext: TAtlasIdeIssuesContext;
    FServices: TAtlasIdeIssuesServices;
    FNewIssue: IAtlasNewIssueEntry;
    FCache: TAtlasKnownErrorsCache;
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Arbeit des Hintergrund-Threads für AJob; hält AKeep bis zum Ende.</summary>
    function Worker(const AKeep: IInterface; const AJob: TJob): TProc;
    /// <summary>Gefundene Fehler AErrors zu AKey merken und die Anzeigen nachziehen.</summary>
    procedure Found(const AKey: string; const AErrors: TArray<TAtlasKnownError>);
    /// <summary>Bekannte Fehler zu AKey mit den Abfragen AQueries im Hintergrund suchen.</summary>
    procedure Search(const AKey: string; const AQueries: TArray<string>; const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget);
    /// <summary>Kann Atlas im Tracker kommentieren (issues.syncState)?</summary>
    function CanComment(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Grund, warum der Benutzer AKey bei ATarget nicht kommentieren darf (#2437); '' = frei.</summary>
    function CommentLock(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Bericht AReport als Kommentar an das Issue AKey schreiben; ohne Recht nur den Grund melden.</summary>
    procedure Comment(const AReport: TAtlasDebugExceptionReport; const AKey: string);
    /// <summary>Beschriftungen der Anzeige in der Sprache der Oberfläche.</summary>
    function Labels: TAtlasKnownErrorLabels;
    /// <summary>Branch des Projekts AProject; '' ohne Git.</summary>
    function BranchOf(const AProject: string): string;
  public
    /// <summary>AContext und AServices gehören „Meine Issues“ und leben bis Detach; ANewIssue: „Issue anlegen“
    /// (nil = nicht anbieten).</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
      const ANewIssue: IAtlasNewIssueEntry);
    destructor Destroy; override;
    /// <summary>Vor dem Stoppen von „Meine Issues“: Suchen abbrechen, danach antwortet das Objekt mit Off.</summary>
    procedure Detach;
    /// <inheritdoc/>
    function Lookup(const AReport: TAtlasDebugExceptionReport): TAtlasKnownErrorsResult;
    /// <inheritdoc/>
    procedure Run(AAction: TAtlasKnownErrorAction; const AReport: TAtlasDebugExceptionReport; const AKey: string);
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Views,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.BugDraft,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

/// <summary>Bis zu AJob.Queries beim Tracker suchen; bricht beim ersten Fehler ab und behält, was es hat.</summary>
function SearchAll(const AJob: TAtlasTrackerKnownErrors.TJob): TArray<TArray<TAtlasTrackerIssue>>;
var
  mQuery: string;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  Result := nil;
  for mQuery in AJob.Queries do
  begin
    if TAtlasShutdown.Signalled or not AJob.Provider.Search(TAtlasTrackerCall.Create(AJob.Target, AJob.Transport,
      TAtlasTrackerKnownErrors.cTimeoutMs), mQuery, TAtlasKnownErrorSearch.cMaxPerQuery, mIssues, mError) then
    begin
      Break;
    end;
    Result := Result + [mIssues];
  end;
end;

{ TAtlasTrackerKnownErrors }

constructor TAtlasTrackerKnownErrors.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
  const ANewIssue: IAtlasNewIssueEntry);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
  FNewIssue := ANewIssue;
  FCache := TAtlasKnownErrorsCache.Create;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasTrackerKnownErrors.Destroy;
begin
  Detach;
  FWorkers.Free;
  FCache.Free;
  inherited;
end;

procedure TAtlasTrackerKnownErrors.Detach;
begin
  FContext := nil;
  FServices := nil;
  FNewIssue := nil;
  FWorkers.Release(True);
end;

function TAtlasTrackerKnownErrors.Worker(const AKeep: IInterface; const AJob: TJob): TProc;
var
  mJob: TJob;
  mKeep: IInterface;
  mOwner: TAtlasTrackerKnownErrors;
begin
  // Eigene Routine: Die anonyme Methode hält nur diese Werte.
  mJob := AJob;
  mKeep := AKeep;
  mOwner := Self;
  Result :=
    procedure
    var
      mFound: TArray<TArray<TAtlasTrackerIssue>>;
      mErrors: TArray<TAtlasKnownError>;
    begin
      mFound := nil;
      try
        mFound := SearchAll(mJob);
      except
        // Kein Dialog aus dem Hintergrund: als „ohne Treffer“ werten.
        on E: Exception do
        begin
          TAtlasGuard.Log('Bekannte Fehler: Suche mit ' + E.ClassName + ' abgebrochen'); // german-ok: Protokoll
        end;
      end;
      mJob.Transport := nil;
      mErrors := TAtlasKnownErrorSearch.Rank(mFound, mJob.Target.Provider, mJob.EndStates);
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            mOwner.Found(mJob.Key, mErrors);
          end;
        end);
    end;
end;

procedure TAtlasTrackerKnownErrors.Found(const AKey: string; const AErrors: TArray<TAtlasKnownError>);
begin
  FWorkers.Prune;
  if FContext = nil then
  begin
    Exit;
  end;
  FCache.Finished(AKey, AErrors);
  TAtlasGuard.Log(Format('Bekannte Fehler: %d Treffer', [Length(AErrors)])); // german-ok: Protokoll
  TAtlasTrackerViews.KnownErrorsChanged;
end;

procedure TAtlasTrackerKnownErrors.Search(const AKey: string; const AQueries: TArray<string>;
  const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget);
var
  mJob: TJob;
begin
  mJob := Default(TJob);
  mJob.Key := AKey;
  mJob.Queries := AQueries;
  mJob.Provider := AProvider;
  mJob.Target := ATarget;
  mJob.EndStates := TAtlasIdeTrackerSync.Options(ATarget).EndStates;
  // Der Transport liest das Token ohne Dialog; ohne Token bleibt die Signatur ohne Treffer.
  mJob.Transport := FContext.TransportOf(AProvider, ATarget);
  FCache.Started(AKey);
  if mJob.Transport = nil then
  begin
    FCache.Finished(AKey, nil);
    Exit;
  end;
  FWorkers.Start(TThread.CreateAnonymousThread(Worker(Self, mJob)));
end;

function TAtlasTrackerKnownErrors.CanComment(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (FServices <> nil) and (FServices.Tracking <> nil) and (FServices.Tracking.Sync <> nil) and
    FServices.Tracking.Sync.Enabled(AProvider, ATarget);
end;

function TAtlasTrackerKnownErrors.CommentLock(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if FServices <> nil then
  begin
    Result := TAtlasKnownErrorSearch.CommentLock(FServices.Rights.Link, ATarget, AKey);
  end;
end;

function TAtlasTrackerKnownErrors.Lookup(const AReport: TAtlasDebugExceptionReport): TAtlasKnownErrorsResult;
var
  mTarget: TAtlasTrackerTarget;
  mProvider: IAtlasTrackerProvider;
  mSignature: TAtlasKnownErrorSignature;
  mQueries: TArray<string>;
  mKey: string;
begin
  Result := Default(TAtlasKnownErrorsResult);
  if (FContext = nil) or not TAtlasTrackerIssuesSettings.Current.IssuesDebugKnownErrors or (AReport.Project = '') then
  begin
    Exit;
  end;
  mTarget := FContext.TargetOf(AReport.Project);
  mProvider := FContext.ProviderOf(mTarget.Provider);
  mSignature := TAtlasKnownErrorSignature.FromReport(AReport);
  mQueries := TAtlasKnownErrorSearch.Queries(mSignature);
  if (mProvider = nil) or (Length(mQueries) = 0) then
  begin
    Exit;
  end;
  Result.CanCreate := (FNewIssue <> nil) and FNewIssue.BugsEnabled;
  mKey := LowerCase(mTarget.Provider + '|' + mTarget.Url + '|' + mTarget.Project) + '|' + mSignature.Key;
  Result.State := FCache.StateOf(mKey, Result.Errors);
  if Result.State = TAtlasKnownErrorsState.Off then
  begin
    Search(mKey, mQueries, mProvider, mTarget);
    Result.State := FCache.StateOf(mKey, Result.Errors);
  end;
  Result.CanComment := CanComment(mProvider, mTarget) and
    (CommentLock(mTarget, TAtlasKnownErrorSearch.BestKey(Result.Errors)) = '');
end;

function TAtlasTrackerKnownErrors.Labels: TAtlasKnownErrorLabels;
begin
  Result.Again := TAtlasIssueMessages.Text(TAtlasIssueMessageId.KnownErrorsAgain);
  Result.Location := TAtlasIssueMessages.Text(TAtlasIssueMessageId.KnownErrorsLocation);
  Result.Stack := TAtlasIssueMessages.Text(TAtlasIssueMessageId.KnownErrorsStack);
  Result.Branch := TAtlasIssueMessages.Text(TAtlasIssueMessageId.KnownErrorsBranch);
end;

function TAtlasTrackerKnownErrors.BranchOf(const AProject: string): string;
var
  mGitDir, mHead: string;
begin
  Result := '';
  mGitDir := '';
  if FContext <> nil then
  begin
    mGitDir := FContext.StateOf(AProject).GitDir;
  end;
  if (mGitDir <> '') and TAtlasTrackerFiles.Files.ReadText(TAtlasTrackerFiles.Join(mGitDir, 'HEAD'), mHead) then
  begin
    Result := TAtlasKnownErrorSearch.BranchOfHead(mHead);
  end;
end;

procedure TAtlasTrackerKnownErrors.Comment(const AReport: TAtlasDebugExceptionReport; const AKey: string);
var
  mTarget: TAtlasTrackerTarget;
  mMessages: TAtlasMessageSink;
  mKey, mLock: string;
begin
  mTarget := FContext.TargetOf(AReport.Project);
  mMessages := FContext.Messages;
  mKey := AKey;
  // Die Rechte können seit dem Zeigen des Knopfs gewechselt haben.
  mLock := CommentLock(mTarget, AKey);
  if mLock <> '' then
  begin
    mMessages.Say(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.KnownErrorsCommentFailed, [mKey]) + ' (' + mLock + ')');
    Exit;
  end;
  FServices.Tracking.Sync.SendComment(FContext.ProviderOf(mTarget.Provider), mTarget, AKey,
    TAtlasTrackerWrite.CommentOnly(TAtlasKnownErrorSearch.CommentText(AReport, Labels, BranchOf(AReport.Project))),
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      if AResult.Error = TAtlasCiFetchError.None then
      begin
        mMessages.Say(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.KnownErrorsCommented, [mKey]));
      end
      else
      begin
        mMessages.Say(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.KnownErrorsCommentFailed, [mKey]));
      end;
    end);
end;

procedure TAtlasTrackerKnownErrors.Run(AAction: TAtlasKnownErrorAction; const AReport: TAtlasDebugExceptionReport;
  const AKey: string);
var
  mTarget: TAtlasTrackerTarget;
begin
  if (FContext = nil) or (FServices = nil) then
  begin
    Exit;
  end;
  mTarget := FContext.TargetOf(AReport.Project);
  case AAction of
    TAtlasKnownErrorAction.Open:
      FServices.Preview.Show(mTarget, AKey);
    TAtlasKnownErrorAction.Comment:
      Comment(AReport, AKey);
    TAtlasKnownErrorAction.Reopen:
      begin
        // Zustand setzt der Benutzer im Fenster „Atlas-Issue“; der Kommentar sagt, warum.
        if CanComment(FContext.ProviderOf(mTarget.Provider), mTarget) then
        begin
          Comment(AReport, AKey);
        end;
        FServices.Preview.Show(mTarget, AKey);
      end;
    TAtlasKnownErrorAction.NewIssue:
      if FNewIssue <> nil then
      begin
        FNewIssue.FromBug(TAtlasBugDrafts.SourceOf(AReport));
      end;
  end;
end;

end.
