/// <summary>Zustand des aktuellen Issues im Statusfeld: Anzeige, Menü mit Übergängen, Kommentar und Beenden.</summary>
/// <remarks>
/// Zustand des aktuellen Issues im Statusfeld (#2124, issues.statusState):
/// - Ein Feld für Zustand und Zeit: „ATL-2052 · In Bearbeitung · 1:25“, ohne
///   Zeiterfassung „ATL-2052 · In Bearbeitung“, mit issues.statusState aus nur
///   „ATL-2052 · 1:25“ wie bisher (TAtlasIssueStatus.Text). Der Zustand kommt
///   aus „Meine Issues“ (SetIssue) und nach jedem Lesen vom Tracker; lange
///   Namen gekürzt, der volle im Hinweis.
/// - Klick: die erlaubten Übergänge, beim Öffnen frisch gelesen (ohne
///   Zustandsmaschine die Werte des Zustandsfeldes), „Mit Kommentar …“
///   (IAtlasWorkflowDialogs.AskState mit Kommentar-Editor #1278), „Beenden …“ wie die
///   Zeile atlas.issue, darunter die Einträge der Zeiterfassung.
/// - Befehlspalette: dieselben Übergänge als „ATL-2052: Zur Prüfung geben“
///   (PaletteRows, PaletteRun) aus dem zuletzt gelesenen Stand; gelesen wird
///   beim Wechsel des Issues, beim Öffnen des Menüs und nach jedem Übergang.
/// - Geschrieben wird über TAtlasIdeTrackerSync.Apply; das Ergebnis steht als
///   Zeile in der Meldungsansicht.
/// - Rechte im Tracker (#2437, Locks): Was der Benutzer nicht darf, ist im Menü
///   grau (TAtlasIssueStatus.MenuRows), fehlt in der Befehlspalette und wird
///   nie geschrieben; Run meldet dann den Grund.
/// Zustand nur mit issues.syncState und einem Anbieter, der schreiben kann.
/// Nach Stop erreicht nichts mehr das Feld: Lesen läuft über einen eigenen
/// TAtlasBackgroundJobs, Klicks und Antworten prüfen FStopped.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueState;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Internals.StatusState,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Internals.TimeTracking,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIdeIssueStateHooks = record
    /// <summary>Anbieter zum Namen; nil ohne.</summary>
    Provider: TAtlasTrackerProviderHook;
    /// <summary>Transport mit dem Token aus dem Anmeldespeicher (Hintergrund); nil ohne Token.</summary>
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Zusatzfeld im Statusfeld setzen; Text '' entfernt es.</summary>
    Field: TAtlasIdeTimeStatus;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Report: TProc<string>;
    /// <summary>„Beenden …“ des aktuellen Issues wie die Zeile atlas.issue.</summary>
    EndIssue: TProc;
    /// <summary>Kommentar-Editor für „Mit Kommentar …“ (#1278); nil mit issues.commentEditor aus.</summary>
    Assist: TAtlasIdeTrackerAssist;
    /// <summary>Neue Auswahl, wer den Kommentar sieht (#2436), hier und in den Dialogen; nil ohne.</summary>
    Audience: TAtlasAudienceHook;
    /// <summary>Hinweise im Beenden-Dialog (#2644, #3640).</summary>
    EndHints: TAtlasIdeTrackerEndHints;
    /// <summary>Rechte im Tracker (#2437); nil = alles erlaubt.</summary>
    Rights: IAtlasTrackerRights;
  end;

  /// <summary>Vom Tracker gelesen: Regeln des Zustandsfeldes und seine Werte.</summary>
  TAtlasIssueStateRead = record
    Key: string;
    Succeeded: Boolean;
    Rules: TAtlasTrackerStateRules;
    States: TArray<string>;
    /// <summary>Das GitHub-Projekt war nicht lesbar: States sind Labels, und so wird auch geschrieben.</summary>
    AsLabel: Boolean;
  end;

  TAtlasIdeIssueState = class
  public const
    /// <summary>So lange wartet Stop höchstens auf laufendes Lesen.</summary>
    cStopWaitMs = 1000;
  private
    FSync: TAtlasIdeTrackerSync;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FHooks: TAtlasIdeIssueStateHooks;
    FWorker: TAtlasBackgroundJobs;
    FIssue: TAtlasTimeIssue;
    // Zustand aus „Meine Issues“ (wie zuletzt gemeldet) und der angezeigte (nach Lesen bzw. Übergang neuer).
    FListState: string;
    FState: string;
    /// <summary>Melder des Issues für die Rechte (#2437); '' unbekannt.</summary>
    FAuthor: string;
    FTime: TAtlasIdeTimeField;
    FRead: TAtlasIssueStateRead;
    FEntries: TArray<TAtlasIssueStateEntry>;
    // Zuletzt gesetzter Text und Hinweis; '' = kein Feld.
    FShown: string;
    FStopped: Boolean;
    /// <summary>Feld mit Kennung, Zustand und Zeit zeichnen.</summary>
    procedure Render;
    /// <summary>Zeigt das Feld den Zustand (an und Tracker kann schreiben)?</summary>
    function ShowsState: Boolean;
    /// <summary>Anbieter und Tracker des Issues, wenn er schreiben kann.</summary>
    function Writable(out AProvider: IAtlasTrackerProvider; out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Zustand und Übergänge im Hintergrund lesen; ADone danach.</summary>
    procedure Read(const ADone: TProc);
    /// <summary>Gelesenen Zustand übernehmen, wenn er noch zum Issue gehört.</summary>
    procedure Readed(const ARead: TAtlasIssueStateRead);
    /// <summary>Klick auf das Feld: Übergänge frisch lesen, dann das Menü an APoint zeigen; ohne Zustand gleich das
    /// Menü.</summary>
    procedure Clicked(const APoint: TPoint);
    /// <summary>Menü an APoint zeigen (Übergänge, Kommentar, Beenden).</summary>
    procedure ShowMenu(const APoint: TPoint);
    /// <summary>Einstellungen zum Schreiben nach ATarget;
    /// der Zustand geht dorthin, woher die Einträge kommen.</summary>
    function WriteOptions(const ATarget: TAtlasTrackerTarget): TAtlasTrackerSyncOptions;
    /// <summary>Was am Issue mangels Recht gesperrt ist (#2437).</summary>
    function Locks: TAtlasIssueStateLocks;
    /// <summary>Menüeinträge der Übergänge bzw. Hinweis; was gesperrt ist, grau mit Grund (Locks).</summary>
    function StateEntries: TAtlasTrackerMenuEntries;
    /// <summary>Übergang bzw. Wert AIndex aus FEntries.</summary>
    procedure EntryClick(AIndex: Integer);
    /// <summary>„Kommentar …“: Kommentar abfragen und schreiben; ohne Recht nur den Grund melden.</summary>
    procedure CommentClick;
    /// <summary>„Beenden …“ über den Haken EndIssue.</summary>
    procedure EndClick;
    /// <summary>Übergang AEntry mit Kommentar AComment schreiben; fehlt das Recht, nur den Grund melden.</summary>
    procedure Run(const AEntry: TAtlasIssueStateEntry; const AComment: TAtlasTrackerWrite);
    /// <summary>Melden, dass der Zustand mangels Recht bleibt; AReason ist der Grund.</summary>
    procedure Refused(const AReason: string);
    /// <summary>Ergebnis des Schreibens melden und das Feld nachziehen.</summary>
    procedure Applied(const AKey: string; const AChange: TAtlasTrackerWrite; const AAfter: string;
      const AResult: TAtlasTrackerWriteResult);
  public
    /// <summary>Über die Nachführung ASync und die Haken AHooks. AEnvironment: Fenster, Dateizugriff und
    /// Shell.</summary>
    constructor Create(ASync: TAtlasIdeTrackerSync; const AHooks: TAtlasIdeIssueStateHooks;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Feld weg, kein Lesen und kein Menü mehr; danach wirkungslos (beim Entladen).</summary>
    procedure Stop;
    /// <summary>issues.statusState an?</summary>
    class function Active: Boolean; static;
    /// <summary>Aktuelles Issue (TAtlasTimeIssue.None = keins) mit seinem Zustand und seinem Melder aus „Meine
    /// Issues“ (AAuthor, '' unbekannt).</summary>
    procedure SetIssue(const AIssue: TAtlasTimeIssue; const AState, AAuthor: string);
    /// <summary>Zeit der Zeiterfassung fürs Feld (TAtlasIdeTrackerTime.OnStatus).</summary>
    procedure TimeChanged(const AField: TAtlasIdeTimeField);
    /// <summary>Übergänge des aktuellen Issues für die Befehlspalette, die zu APattern passen; ohne „Issue
    /// bearbeiten“ keine.</summary>
    function PaletteRows(const APattern: string): TArray<TAtlasCommand>;
    /// <summary>Zeile AId aus PaletteRows ausführen; False, wenn sie nicht von hier stammt.</summary>
    function PaletteRun(const AId: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.SyncPlan,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasIdeIssueState }

constructor TAtlasIdeIssueState.Create(ASync: TAtlasIdeTrackerSync; const AHooks: TAtlasIdeIssueStateHooks;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FSync := ASync;
  FHooks := AHooks;
  FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FIssue := TAtlasTimeIssue.None;
  FTime := TAtlasIdeTimeField.None;
end;

destructor TAtlasIdeIssueState.Destroy;
begin
  Stop;
  FWorker.Free;
  inherited;
end;

procedure TAtlasIdeIssueState.Render;
var
  mKey, mState, mText, mHint: string;
  mOwner: TAtlasIdeIssueState;
begin
  if FStopped or not Assigned(FHooks.Field) then
  begin
    Exit;
  end;
  mKey := TAtlasIssueStatus.FieldKey(FIssue.Key, FTime.Key);
  mState := '';
  if ShowsState then
  begin
    mState := FState;
  end;
  mText := TAtlasIssueStatus.Text(mKey, mState, FTime.Clock);
  mHint := FTime.Hint;
  if mState <> '' then
  begin
    mHint := Trim(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.StatusStateHint, [mKey, mState]) + sLineBreak +
      FTime.Hint);
  end;
  if TAtlasIssueStatus.Hidden(mKey, mState, FTime.Key) then
  begin
    if FShown <> '' then
    begin
      FHooks.Field('', '', nil);
    end;
    FShown := '';
    Exit;
  end;
  // Unverändert: nicht neu setzen (SetIssue und der Takt der Uhr kommen oft).
  if mText + #0 + mHint = FShown then
  begin
    Exit;
  end;
  FShown := mText + #0 + mHint;
  mOwner := Self;
  FHooks.Field(mText, mHint,
    procedure(APoint: TPoint)
    begin
      if not mOwner.FStopped then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tracker,
          procedure
          begin
            mOwner.Clicked(APoint);
          end);
      end;
    end);
end;

function TAtlasIdeIssueState.ShowsState: Boolean;
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
begin
  Result := Active and Writable(mProvider, mTarget);
end;

function TAtlasIdeIssueState.Writable(out AProvider: IAtlasTrackerProvider;
  out ATarget: TAtlasTrackerTarget): Boolean;
begin
  AProvider := nil;
  ATarget := TAtlasTrackerTarget.Create(FIssue.Provider, FIssue.Url, FIssue.Project, '');
  if not FStopped and not FIssue.IsEmpty and Assigned(FHooks.Provider) then
  begin
    AProvider := FHooks.Provider(FIssue.Provider);
  end;
  Result := (AProvider <> nil) and (FSync <> nil) and FSync.Enabled(AProvider, ATarget);
end;

function TAtlasIdeIssueState.WriteOptions(const ATarget: TAtlasTrackerTarget): TAtlasTrackerSyncOptions;
begin
  Result := TAtlasIdeTrackerSync.Options(ATarget);
  Result.GitHub.ToProject := Result.GitHub.ToProject and not FRead.AsLabel;
end;

function TAtlasIdeIssueState.Locks: TAtlasIssueStateLocks;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := TAtlasTrackerTarget.Create(FIssue.Provider, FIssue.Url, FIssue.Project, '');
  Result := TAtlasIssueStateLocks.Create(FHooks.Rights, TAtlasTrackerRightAsk.ForIssue(mTarget, FIssue.Key, FAuthor),
    WriteOptions(mTarget));
end;

procedure TAtlasIdeIssueState.Readed(const ARead: TAtlasIssueStateRead);
var
  mCurrent: string;
begin
  // Inzwischen ein anderes Issue: Die Antwort gilt nicht mehr.
  if FStopped or not SameText(ARead.Key, FIssue.Key) then
  begin
    Exit;
  end;
  FRead := ARead;
  if ARead.Succeeded and (ARead.Rules.Current <> '') then
  begin
    FState := ARead.Rules.Current;
  end;
  mCurrent := FState;
  FEntries := nil;
  if ARead.Succeeded then
  begin
    FEntries := TAtlasIssueStatus.Entries(ARead.Rules, ARead.States, mCurrent);
  end;
  Render;
end;

procedure TAtlasIdeIssueState.Clicked(const APoint: TPoint);
var
  mOwner: TAtlasIdeIssueState;
  mPoint: TPoint;
begin
  if not ShowsState then
  begin
    ShowMenu(APoint);
    Exit;
  end;
  // Übergänge frisch lesen, dann das Menü an derselben Stelle.
  mOwner := Self;
  mPoint := APoint;
  Read(
    procedure
    begin
      if not mOwner.FStopped then
      begin
        mOwner.ShowMenu(mPoint);
      end;
    end);
end;

procedure TAtlasIdeIssueState.EntryClick(AIndex: Integer);
begin
  if not FStopped and (AIndex >= 0) and (AIndex <= High(FEntries)) then
  begin
    Run(FEntries[AIndex], TAtlasTrackerWrite.CommentOnly(''));
  end;
end;

procedure TAtlasIdeIssueState.EndClick;
begin
  if not FStopped and Assigned(FHooks.EndIssue) then
  begin
    FHooks.EndIssue();
  end;
end;

/// <summary>Im Hintergrund: Regeln und Werte des Zustandsfeldes nach AOptions; ohne Regeln (GitHub) nur die Werte.
/// </summary>
procedure ReadState(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const ATransport: IAtlasCiTransport; const AOptions: TAtlasTrackerSyncOptions; var ARead: TAtlasIssueStateRead);
var
  mCall: TAtlasTrackerIssueCall;
begin
  mCall := Default(TAtlasTrackerIssueCall);
  mCall.Writer := TAtlasIdeTrackerSync.WriterOf(AProvider);
  mCall.Rules := TAtlasIdeTrackerSync.RulesOf(AProvider);
  mCall.Target := ATarget;
  mCall.Transport := ATransport;
  mCall.Key := ARead.Key;
  mCall.Field := AOptions.StateField;
  if (ATransport = nil) or (mCall.Writer = nil) then
  begin
    Exit;
  end;
  ARead.Succeeded := TAtlasTrackerSyncPlan.ReadStates(mCall, AOptions, ARead.States, ARead.AsLabel);
  if mCall.Rules <> nil then
  begin
    ARead.Succeeded := mCall.Rules.StateRules(ATarget, ATransport, mCall.Key, mCall.Field,
      TAtlasTrackerWorkflow.cWriteTimeoutMs, ARead.Rules).Succeeded;
  end;
end;

procedure TAtlasIdeIssueState.Read(const ADone: TProc);
var
  mOwner: TAtlasIdeIssueState;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mTransports: TAtlasTrackerTransportHook;
  mOptions: TAtlasTrackerSyncOptions;
  mRead: TAtlasIssueStateRead;
  mDone: TProc;
begin
  mOwner := Self;
  mDone := ADone;
  mTransports := FHooks.Transport;
  mRead := Default(TAtlasIssueStateRead);
  mRead.Key := FIssue.Key;
  // Ohne Lesen (kein Anbieter, Entladen) kommt ADone sofort: Das Menü erscheint trotzdem.
  if not Writable(mProvider, mTarget) or not Assigned(mTransports) then
  begin
    if Assigned(ADone) then
    begin
      ADone();
    end;
    Exit;
  end;
  // Rechte gleich mit anfragen: Bis das Menü erscheint, sind sie meist da.
  Locks;
  mOptions := TAtlasIdeTrackerSync.Options(mTarget);
  if not FWorker.Run(
    procedure
    begin
      try
        ReadState(mProvider, mTarget, mTransports(mProvider, mTarget), mOptions, mRead);
      except
        on E: Exception do
        begin
          mRead.Succeeded := False;
          TAtlasGuard.Log(Format('Zustand im Statusfeld: Lesen mit %s abgebrochen', // german-ok: Protokoll
            [E.ClassName]));
        end;
      end;
    end,
    procedure
    begin
      mOwner.Readed(mRead);
      if Assigned(mDone) then
      begin
        mDone();
      end;
    end) and Assigned(ADone) then
  begin
    ADone();
  end;
end;

procedure TAtlasIdeIssueState.Run(const AEntry: TAtlasIssueStateEntry; const AComment: TAtlasTrackerWrite);
var
  mOwner: TAtlasIdeIssueState;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mChange: TAtlasTrackerWrite;
  mKey, mAfter, mReason: string;
begin
  if not Writable(mProvider, mTarget) then
  begin
    Exit;
  end;
  mReason := Locks.ReasonFor(AComment.Comment);
  if mReason <> '' then
  begin
    Refused(mReason);
    Exit;
  end;
  mChange := TAtlasIssueStatus.Change(AEntry, WriteOptions(mTarget), FRead.Rules.FieldId, AComment);
  if not mChange.HasWork then
  begin
    Exit;
  end;
  mOwner := Self;
  mKey := FIssue.Key;
  mAfter := TAtlasIssueStatus.After(AEntry, FRead.States);
  FSync.Apply(mProvider, mTarget, mKey, mChange,
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      mOwner.Applied(mKey, mChange, mAfter, AResult);
    end);
end;

procedure TAtlasIdeIssueState.Refused(const AReason: string);
begin
  if Assigned(FHooks.Report) then
  begin
    FHooks.Report(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.StatusStateFailed, [FIssue.Key, AReason]));
  end;
end;

procedure TAtlasIdeIssueState.Applied(const AKey: string; const AChange: TAtlasTrackerWrite; const AAfter: string;
  const AResult: TAtlasTrackerWriteResult);
begin
  if FStopped or not Assigned(FHooks.Report) then
  begin
    Exit;
  end;
  if not AResult.Succeeded then
  begin
    FHooks.Report(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.StatusStateFailed,
      [AKey, TAtlasWorkflowMessages.WriteError(AKey, AResult)]));
    Exit;
  end;
  FHooks.Report(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerStartSynced,
    [AKey, TAtlasWorkflowMessages.SummaryText(AChange, AAfter)]));
  if not SameText(AKey, FIssue.Key) then
  begin
    Exit;
  end;
  if AAfter <> '' then
  begin
    FState := AAfter;
    Render;
  end;
  // Neuer Zustand und die ab hier erlaubten Übergänge (benannte Ereignisse verraten ihr Ziel nicht).
  Read(nil);
end;

/// <summary>Klick auf den Übergang AIndex; eigene Routine, damit die Methodenreferenz keinen fremden Rahmen hält.
/// </summary>
function EntryClickOf(AOwner: TAtlasIdeIssueState; AIndex: Integer): TProc;
begin
  Result :=
    procedure
    begin
      AOwner.EntryClick(AIndex);
    end;
end;

/// <summary>Klick auf „Mit Kommentar …“ bzw. „Beenden …“.</summary>
function CommandClickOf(AOwner: TAtlasIdeIssueState; AEnd: Boolean): TProc;
begin
  Result :=
    procedure
    begin
      if AEnd then
      begin
        AOwner.EndClick;
      end
      else
      begin
        AOwner.CommentClick;
      end;
    end;
end;

/// <summary>Klick auf die Menüzeile ARow; nil = grau.</summary>
function RowClickOf(AOwner: TAtlasIdeIssueState; const ARow: TAtlasIssueStateMenuRow): TProc;
begin
  if not ARow.Enabled then
  begin
    Exit(nil);
  end;
  case ARow.Kind of
    TAtlasIssueStateMenuKind.Entry:
      Result := EntryClickOf(AOwner, ARow.Index);
    TAtlasIssueStateMenuKind.Comment, TAtlasIssueStateMenuKind.Finish:
      Result := CommandClickOf(AOwner, ARow.Kind = TAtlasIssueStateMenuKind.Finish);
  else
    // Hinweis und Trennlinie
    Result := nil;
  end;
end;

procedure TAtlasIdeIssueState.ShowMenu(const APoint: TPoint);
var
  mEntries, mTime: TAtlasTrackerMenuEntries;
  mStates: Boolean;
begin
  mEntries := nil;
  mStates := ShowsState;
  if mStates then
  begin
    mEntries := StateEntries;
  end;
  if Assigned(FTime.Menu) then
  begin
    mTime := FTime.Menu();
    if mStates and (Length(mTime) > 0) then
    begin
      mEntries := mEntries + [TAtlasTrackerMenuEntry.Line];
    end;
    mEntries := mEntries + mTime;
  end;
  if Length(mEntries) > 0 then
  begin
    FEnvironment.Views.Host.PopupMenu(mEntries, APoint);
  end;
end;

function TAtlasIdeIssueState.StateEntries: TAtlasTrackerMenuEntries;
var
  mRow: TAtlasIssueStateMenuRow;
begin
  Result := nil;
  for mRow in TAtlasIssueStatus.MenuRows(FRead.Succeeded, FEntries, Locks) do
  begin
    if mRow.Kind = TAtlasIssueStateMenuKind.Line then
    begin
      Result := Result + [TAtlasTrackerMenuEntry.Line];
    end
    else
    begin
      Result := Result + [TAtlasTrackerMenuEntry.Make(mRow.Caption, RowClickOf(Self, mRow))];
    end;
  end;
end;

procedure TAtlasIdeIssueState.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FWorker.Stop(cStopWaitMs);
  if (FShown <> '') and Assigned(FHooks.Field) then
  begin
    FHooks.Field('', '', nil);
  end;
  FStopped := True;
  FShown := '';
  FTime := TAtlasIdeTimeField.None;
  FHooks := Default(TAtlasIdeIssueStateHooks);
  FSync := nil;
end;

procedure TAtlasIdeIssueState.CommentClick;
var
  mAssist: IAtlasCommentAssist;
  mAudience: IAtlasAudienceChoice;
  mTarget: TAtlasTrackerTarget;
  mChange: TAtlasTrackerWrite;
  mEntry: Integer;
  mComment, mReason: string;
begin
  if FStopped then
  begin
    Exit;
  end;
  // Gesperrt, während das Menü offen war: keinen Text abfragen, der danach nicht hinausgeht.
  mReason := Locks.Comment;
  if mReason <> '' then
  begin
    Refused(mReason);
    Exit;
  end;
  mTarget := TAtlasTrackerTarget.Create(FIssue.Provider, FIssue.Url, FIssue.Project, '');
  mAssist := nil;
  if Assigned(FHooks.Assist) then
  begin
    mAssist := FHooks.Assist(mTarget, FIssue.Key, TAtlasCommentDrafts.cFieldState);
  end;
  mAudience := nil;
  if Assigned(FHooks.Audience) then
  begin
    mAudience := FHooks.Audience(mTarget, FIssue.Key);
  end;
  if FEnvironment.Views.Workflow.AskState(FIssue.Key, TAtlasIssueStatus.Captions(FEntries), mAssist, mAudience,
    mEntry, mComment) and not FStopped then
  begin
    // Gesperrt, während der Dialog offen war: Run lehnt ab, der Kommentar bleibt als Entwurf.
    if (mAssist <> nil) and (Locks.ReasonFor(mComment) <> '') then
    begin
      mAssist.SaveDraft(mComment, TAtlasAudienceChoices.AudienceOf(mAudience).Group);
    end;
    mChange := TAtlasTrackerWrite.CommentOnly(mComment);
    mChange.Audience := TAtlasAudienceChoices.AudienceOf(mAudience);
    Run(TAtlasIssueStatus.EntryAt(FEntries, mEntry), mChange);
  end;
end;

class function TAtlasIdeIssueState.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesStatusState;
end;

procedure TAtlasIdeIssueState.SetIssue(const AIssue: TAtlasTimeIssue; const AState, AAuthor: string);
begin
  if FStopped then
  begin
    Exit;
  end;
  FAuthor := TAtlasIssueStatus.AuthorOf(FIssue.Same(AIssue), FAuthor, AAuthor);
  case TAtlasIssueStatus.Update(FIssue.Same(AIssue), FListState, AState, FRead.Key = '', FWorker.Pending,
    ShowsState) of
    TAtlasIssueStateUpdate.NewIssue:
      begin
        FIssue := AIssue;
        FListState := AState;
        FState := AState;
        FRead := Default(TAtlasIssueStateRead);
        FEntries := nil;
        if ShowsState then
        begin
          Read(nil);
        end;
      end;
    TAtlasIssueStateUpdate.NewState:
      begin
        // „Meine Issues“ kennt einen neueren Stand (anderswo geändert).
        FListState := AState;
        FState := AState;
      end;
    TAtlasIssueStateUpdate.ReadLate:
      // Erst später eingeschaltet (issues.statusState, issues.syncState): einmal lesen.
      Read(nil);
    TAtlasIssueStateUpdate.Keep:
      ; // Nichts Neues.
  end;
  Render;
end;

procedure TAtlasIdeIssueState.TimeChanged(const AField: TAtlasIdeTimeField);
begin
  if FStopped then
  begin
    Exit;
  end;
  FTime := AField;
  Render;
end;

function TAtlasIdeIssueState.PaletteRows(const APattern: string): TArray<TAtlasCommand>;
var
  mIndex: Integer;
  mRow: TAtlasCommand;
begin
  Result := nil;
  if FStopped or not ShowsState or (Locks.Change <> '') then
  begin
    Exit;
  end;
  for mIndex in TAtlasIssueStatus.Matching(FIssue.Key, FEntries, APattern) do
  begin
    mRow := Default(TAtlasCommand);
    mRow.Id := TAtlasIssueStatus.RowId(mIndex);
    mRow.Caption := TAtlasIssueStatus.RowCaption(FIssue.Key, FEntries[mIndex]);
    mRow.Badge := FState;
    Result := Result + [mRow];
  end;
end;

function TAtlasIdeIssueState.PaletteRun(const AId: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := TAtlasIssueStatus.IndexOf(AId);
  Result := mIndex >= 0;
  if Result and not FStopped and (mIndex <= High(FEntries)) then
  begin
    Run(FEntries[mIndex], TAtlasTrackerWrite.CommentOnly(''));
  end;
end;

end.
