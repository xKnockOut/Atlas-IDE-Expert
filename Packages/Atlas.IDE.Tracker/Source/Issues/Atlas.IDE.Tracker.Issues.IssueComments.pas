/// <summary>Kommentar im Fenster „Atlas-Issue“: schreiben, Entwurf und Hinweise.</summary>
/// <remarks>
/// Kommentar im Fenster „Atlas-Issue“:
/// - Tracker nachführen (#1266): Mit issues.syncState und einem Tracker, der
///   schreiben kann (Hook CanWrite), gibt es unten „Kommentar schreiben …“
///   (Strg+Enter sendet, danach wird das Issue neu geladen) und für das
///   aktuelle Issue (Hook IsActive) den Knopf „Beenden …“.
/// - Kommentar-Editor (#1278): Das Kommentarfeld wird je gezeigtem Issue an
///   Hook CommentAssist gebunden (Vorschläge, Textbausteine, Entwurf des Felds
///   "preview"); beim Wechsel des Issues bleibt der Entwurf gespeichert und das
///   Feld wird leer. Kommt das Senden zurück, wenn schon ein anderes Issue
///   gezeigt wird, löscht Hook CommentSent den Entwurf des gesendeten.
/// - Weitergegebene Notizen (#3336, AddDraft): Der Entwurf wartet, bis das Feld
///   sein Issue zeigt, und meldet sich, wenn ein Kommentar damit gesendet ist
///   (TAtlasHandoffJobs).
/// - Wechselt das Issue mit der Kennung (#2434, anderes Projekt), ziehen Entwurf, weitergegebene Notizen und die
///   Gruppe, für die der Text gedacht war, mit (Moved).
/// - Wer sieht den Kommentar? (#2436, Hook Audience): Die Auswahl gilt je Tracker-Projekt und bleibt, bis das Fenster
///   geschlossen wird; ohne eigene Wahl folgt sie der Vorgabe des Projekts, auch einer geänderten. Gruppen an den
///   gezeigten Kommentaren kommen dazu, auch wenn der Tracker keine nennt.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueComments;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.AudienceChoice,
  Atlas.IDE.Tracker.Issues.HandoffPlan,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice;

type
  /// <summary>Kommentar AComment (Text und wer ihn sieht) zu AKey schreiben (#1266); ADone im Hauptthread, genau
  /// einmal.</summary>
  TAtlasIssuePreviewCommentHook = reference to procedure(const ATarget: TAtlasTrackerTarget;
    const AKey: string; const AComment: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone);
  /// <summary>Kommentar-Editor für das Kommentarfeld zu AKey (#1278); nil mit issues.commentEditor aus.</summary>
  TAtlasIssuePreviewAssistHook = reference to function(const ATarget: TAtlasTrackerTarget;
    const AKey: string): IAtlasCommentAssist;
  TAtlasIssuePreviewSentHook = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string);

  /// <summary>Hooks des Kommentarfelds.</summary>
  TAtlasIssueCommentHooks = record
    /// <summary>issues.syncState an und der Tracker kann schreiben (#1266).</summary>
    CanWrite: TFunc<TAtlasTrackerTarget, Boolean>;
    /// <summary>Die Kennung ist das aktuelle Issue (#1266).</summary>
    IsActive: TFunc<TAtlasTrackerTarget, string, Boolean>;
    Comment: TAtlasIssuePreviewCommentHook;
    CommentAssist: TAtlasIssuePreviewAssistHook;
    /// <summary>Kommentar zu AKey gesendet, das Feld zeigt schon ein anderes Issue: dessen Entwurf löschen.
    /// </summary>
    CommentSent: TAtlasIssuePreviewSentHook;
    /// <summary>Neue Auswahl, wer Kommentare zu einem Issue sieht (#2436).</summary>
    Audience: TAtlasAudienceHook;
  end;

  TAtlasIdeIssueComments = class
  private
    FContext: TAtlasIdeIssueContext;
    FHooks: TAtlasIssueCommentHooks;
    /// <summary>Das gezeigte Issue neu laden.</summary>
    FRefresh: TProc;
    /// <summary>Tracker und Kennung, an die das Kommentarfeld gebunden ist; '' = ungebunden.</summary>
    FBoundKey: string;
    FBoundActive: Boolean;
    /// <summary>Das Feld hat den Kommentar-Editor: Bindet es ein anderes Issue, weicht sein Text dessen Entwurf.
    /// </summary>
    FBoundAssist: Boolean;
    /// <summary>Weitergegebene Notizen (#3336).</summary>
    FHandoffs: TAtlasHandoffJobs;
    /// <summary>Wer Kommentare sieht (#2436), solange das Fenster besteht.</summary>
    FChoices: TAtlasAudienceChoices;
    /// <summary>Wahl zu einem Text, der beim Schließen im Feld stand; nil ohne.</summary>
    FKept: IAtlasAudienceChoice;
    /// <summary>Tracker und Kennung des Issues, zu dem der Text zu FKept nach einem Projektwechsel gehört: Bis dieses
    /// sein leeres Feld zeigt, wartet er dort als Entwurf. '' = er steht im Feld.</summary>
    FKeptKey: string;
    /// <summary>Letzter Wechsel des Zugangs (UTC); 0 ohne.</summary>
    FAccessAt: TDateTime;
    /// <summary>Auswahl für das gezeigte Issue; nil, wenn der Tracker keine Sichtbarkeit kennt.</summary>
    function CurrentChoice: IAtlasAudienceChoice;
    /// <summary>Das Kommentarfeld gilt als ungebunden; Auswahl und Notizen bleiben.</summary>
    procedure ForgetBinding;
  public
    /// <summary>Kommentare über den Kontext AContext und die Haken AHooks.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; const AHooks: TAtlasIssueCommentHooks;
      const ARefresh: TProc);
    destructor Destroy; override;
    /// <summary>Kommentarfeld und „Beenden …“ nach issues.syncState und dem aktuellen Issue.</summary>
    procedure UpdateWrite;
    /// <summary>Neues Fenster: das Kommentarfeld ist noch nicht gebunden, und wer den Kommentar sieht, gibt wieder das
    /// Projekt vor.</summary>
    procedure Unbind;
    /// <summary>Fenster geschlossen: Wer Kommentare sieht, gibt wieder das Projekt vor. Steht noch Text im Feld, bleibt
    /// dessen Wahl, bis er gesendet ist oder das Feld ein anderes Issue zeigt.</summary>
    procedure WindowClosed;
    /// <summary>„Aktualisieren“: Gruppen für die Auswahl lesen, wenn sie fehlen.</summary>
    procedure ReloadGroups;
    /// <summary>Anderer Zugang (Token): Gruppen des alten Benutzers stehen nicht mehr zur Wahl.</summary>
    procedure AccessChanged;
    /// <summary>AText als Kommentar zum gezeigten Issue senden.</summary>
    procedure Send(const AText: string);
    /// <summary>ADraft ins Kommentarfeld von AKey, sobald es das Issue zeigt (#3336); ASent, wenn ein Kommentar damit
    /// gesendet ist.</summary>
    procedure AddDraft(const ATarget: TAtlasTrackerTarget; const AKey, ADraft: string; const ASent: TProc);
    /// <summary>Das gezeigte Issue ABefore heißt jetzt AAfter (Projektwechsel): Sein ungesendeter Text und die
    /// weitergegebenen Notizen ziehen um; ins Feld kommt der Text mit dem nächsten UpdateWrite.</summary>
    procedure Moved(const ABefore, AAfter: TAtlasIssueHistoryEntry);
    /// <summary>Rückmeldungen von AddDraft vergessen (Modulregel 3); die Entwürfe bleiben.</summary>
    procedure ForgetDrafts;
    /// <summary>Abgemeldet: keine Hooks mehr.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.CommentEditor,
  Atlas.IDE.Tracker.Issues.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

/// <summary>Der Text, der beim Schließen im Feld stand, ist gesendet oder einem anderen Issue gewichen: Hat der
/// Benutzer seither nicht neu gewählt, gilt wieder die Vorgabe des Projekts (#2436).</summary>
procedure ReleaseKept(AOwner: TAtlasIdeIssueComments);
begin
  if AOwner.FKept <> nil then
  begin
    AOwner.FKept.Release;
    AOwner.FKept := nil;
    AOwner.FKeptKey := '';
  end;
end;

/// <summary>Bindung des Kommentarfelds an das Issue AEntry: Tracker und Kennung.</summary>
function BindingKey(const AEntry: TAtlasIssueHistoryEntry): string;
begin
  Result := TAtlasCommentDrafts.TrackerKey(AEntry.Target) + '|' + AEntry.Key;
end;

/// <summary>Der Text im Feld zieht mit dem Issue ABefore nach AAfter (Projektwechsel): War er nur für eine Gruppe
/// gedacht, bleibt er es im neuen Projekt, bis er gesendet ist (#2436).</summary>
procedure MoveAudience(AOwner: TAtlasIdeIssueComments; const ABefore, AAfter: TAtlasIssueHistoryEntry);
var
  mOld, mNew: IAtlasAudienceChoice;
  mGroup: TAtlasCommentGroup;
  mRows: TArray<TAtlasCommentGroup>;
  mIndex: Integer;
begin
  mOld := AOwner.FChoices.Choice(ABefore.Target, ABefore.Key);
  mNew := AOwner.FChoices.Choice(AAfter.Target, AAfter.Key);
  if (mOld = nil) or (mNew = nil) or (mOld = mNew) or not mOld.Audience.Limited then
  begin
    Exit;
  end;
  mGroup := mOld.Audience.Group;
  ReleaseKept(AOwner);
  mNew.Offer(TArray<TAtlasCommentGroup>.Create(mGroup));
  mRows := mNew.Rows;
  for mIndex := 0 to High(mRows) do
  begin
    if mRows[mIndex].SameAs(mGroup) then
    begin
      mNew.Select(mIndex);
    end;
  end;
  mNew.Hold;
  AOwner.FKept := mNew;
  AOwner.FKeptKey := BindingKey(AAfter);
end;

/// <summary>Kommentarfeld an das gezeigte Issue binden (#1278).</summary>
procedure BindComment(AOwner: TAtlasIdeIssueComments; AView: IAtlasIssueView; AWrite: Boolean);
var
  mKey: string;
  mActive: Boolean;
  mAssist: IAtlasCommentAssist;
  mAudience: IAtlasAudienceChoice;
  mCurrent: TAtlasIssueHistoryEntry;
begin
  mCurrent := AOwner.FContext.Current;
  mKey := '';
  if AWrite then
  begin
    mKey := BindingKey(mCurrent);
  end;
  mActive := TAtlasSettings.Current.IssuesCommentEditor;
  // Dasselbe Issue mit derselben Einstellung: die Bindung (und der getippte Text) bleibt.
  if SameText(mKey, AOwner.FBoundKey) and (mActive = AOwner.FBoundActive) then
  begin
    Exit;
  end;
  if AOwner.FBoundAssist and (AOwner.FKeptKey = '') then
  begin
    ReleaseKept(AOwner);
  end;
  AOwner.FBoundKey := mKey;
  AOwner.FBoundActive := mActive;
  mAssist := nil;
  if (mKey <> '') and mActive and Assigned(AOwner.FHooks.CommentAssist) then
  begin
    mAssist := AOwner.FHooks.CommentAssist(mCurrent.Target, mCurrent.Key);
  end;
  mAudience := nil;
  if mKey <> '' then
  begin
    mAudience := AOwner.CurrentChoice;
  end;
  AOwner.FBoundAssist := mAssist <> nil;
  AView.BindComment(mAssist, mAudience);
end;

/// <summary>Gruppen an den gezeigten Kommentaren in die Auswahl aufnehmen (#2436): Ohne das Recht, Gruppen zu lesen,
/// kennt Atlas sonst keine.</summary>
procedure OfferGroups(AOwner: TAtlasIdeIssueComments; const AView: IAtlasIssueView);
var
  mChoice: IAtlasAudienceChoice;
  mComment: TAtlasTrackerComment;
  mGroups: TArray<TAtlasCommentGroup>;
begin
  // Beim Wechsel zeigt das Fenster noch das vorige Issue, vielleicht aus einem anderen Projekt; nach einem anderen
  // Zugang bis zum Neuladen, was der alte Benutzer sah.
  if not (TAtlasIssueFlag.CanWrite in AView.Flags) or not AView.State.HasDetails or
    not AOwner.FContext.Shown.SameAs(AOwner.FContext.Current) or
    (AView.State.Details.Fetched < AOwner.FAccessAt) then
  begin
    Exit;
  end;
  mGroups := nil;
  for mComment in AView.State.Details.Comments do
  begin
    mGroups := mGroups + mComment.Visibility.Groups;
  end;
  mChoice := AOwner.CurrentChoice;
  if (mChoice <> nil) and (mGroups <> nil) then
  begin
    mChoice.Offer(mGroups);
  end;
end;

/// <summary>Wartende Entwürfe zum gezeigten Issue ins Feld setzen (#3336); während des Sendens warten sie.</summary>
procedure ShowDrafts(AOwner: TAtlasIdeIssueComments; const AView: IAtlasIssueView);
var
  mCurrent: TAtlasIssueHistoryEntry;
  mDraft: string;
begin
  if not (TAtlasIssueFlag.CanWrite in AView.Flags) or (TAtlasIssueFlag.CommentSending in AView.Flags) then
  begin
    Exit;
  end;
  mCurrent := AOwner.FContext.Current;
  mDraft := AOwner.FHandoffs.TakeDraft(TAtlasCommentDrafts.TrackerKey(mCurrent.Target), mCurrent.Key);
  if mDraft <> '' then
  begin
    AView.AddCommentDraft(mDraft);
  end;
end;

/// <summary>Senden von AText ist zurück (Hauptthread): Feld, Entwurf, weitergegebene Notizen und Neuladen.</summary>
procedure CommentSent(AOwner: TAtlasIdeIssueComments; const ATarget: TAtlasTrackerTarget; const AKey, AText: string;
  const AResult: TAtlasTrackerWriteResult);
var
  mView: IAtlasIssueView;
  mSame: Boolean;
begin
  mView := AOwner.FContext.View;
  mSame := AOwner.FContext.HasCurrent and
    AOwner.FContext.Current.SameAs(TAtlasIssueHistoryEntry.Create(ATarget, AKey));
  // Zeigt das Feld inzwischen ein anderes Issue, gehört sein Text nicht zum gesendeten Kommentar.
  if mSame and (mView <> nil) then
  begin
    mView.CommentDone(TAtlasWorkflowMessages.WriteError(AKey, AResult));
  end
  else if mView <> nil then
  begin
    mView.SetFlag(TAtlasIssueFlag.CommentSending, False);
  end;
  if not mSame and AResult.Succeeded and Assigned(AOwner.FHooks.CommentSent) then
  begin
    AOwner.FHooks.CommentSent(ATarget, AKey);
  end;
  // Vor dem Neuladen: Das setzt den nächsten wartenden Entwurf ins Feld, und der war nicht dabei.
  if AResult.Succeeded then
  begin
    AOwner.FHandoffs.Sent(TAtlasCommentDrafts.TrackerKey(ATarget), AKey, AText);
  end;
  // Den neuen Kommentar zeigen: dasselbe Issue neu laden.
  if AResult.Succeeded and mSame then
  begin
    AOwner.FRefresh();
  end;
  // Während des Sendens weitergegebene Notizen.
  AOwner.UpdateWrite;
end;

{ TAtlasIdeIssueComments }

constructor TAtlasIdeIssueComments.Create(AContext: TAtlasIdeIssueContext; const AHooks: TAtlasIssueCommentHooks;
  const ARefresh: TProc);
begin
  inherited Create;
  FContext := AContext;
  FHooks := AHooks;
  FRefresh := ARefresh;
  FHandoffs := TAtlasHandoffJobs.Create;
  FChoices := TAtlasAudienceChoices.Create(AHooks.Audience);
end;

destructor TAtlasIdeIssueComments.Destroy;
begin
  Stop;
  FChoices.Free;
  FHandoffs.Free;
  inherited;
end;

function TAtlasIdeIssueComments.CurrentChoice: IAtlasAudienceChoice;
begin
  Result := FChoices.Choice(FContext.Current.Target, FContext.Current.Key);
end;

procedure TAtlasIdeIssueComments.UpdateWrite;
var
  mView: IAtlasIssueView;
  mWrite: Boolean;
begin
  mView := FContext.View;
  if mView = nil then
  begin
    Exit;
  end;
  mWrite := FContext.Started and FContext.HasCurrent and Assigned(FHooks.CanWrite);
  mWrite := mWrite and FHooks.CanWrite(FContext.Current.Target);
  mView.SetFlag(TAtlasIssueFlag.CanWrite, mWrite);
  mView.SetFlag(TAtlasIssueFlag.CanEnd, mWrite and Assigned(FHooks.IsActive) and
    FHooks.IsActive(FContext.Current.Target, FContext.Current.Key));
  // Vor dem Binden: Beim selben Issue bleibt die Bindung, die Vorgabe kann trotzdem neu sein.
  FChoices.FollowDefaults;
  BindComment(Self, mView, mWrite);
  if not mView.HasCommentText and ((FKeptKey = '') or SameText(FKeptKey, FBoundKey)) then
  begin
    ReleaseKept(Self);
  end;
  OfferGroups(Self, mView);
  ShowDrafts(Self, mView);
end;

procedure TAtlasIdeIssueComments.ForgetBinding;
begin
  FBoundKey := '';
  FBoundActive := False;
  FBoundAssist := False;
end;

procedure TAtlasIdeIssueComments.Unbind;
begin
  ForgetBinding;
  FKept := nil;
  FKeptKey := '';
  FChoices.Clear;
end;

procedure TAtlasIdeIssueComments.WindowClosed;
var
  mView: IAtlasIssueView;
begin
  mView := FContext.View;
  FKept := nil;
  FKeptKey := '';
  if (mView <> nil) and mView.HasCommentText then
  begin
    FKept := CurrentChoice;
  end;
  FChoices.Reset(FKept);
end;

procedure TAtlasIdeIssueComments.ReloadGroups;
begin
  FChoices.Reload;
end;

procedure TAtlasIdeIssueComments.AccessChanged;
begin
  FAccessAt := TAtlasIdeIssueContext.NowUtc;
  FChoices.AccessChanged;
end;

procedure TAtlasIdeIssueComments.Send(const AText: string);
var
  mView: IAtlasIssueView;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueComments;
  mKey, mText: string;
  mTarget: TAtlasTrackerTarget;
  mComment: TAtlasTrackerWrite;
begin
  mView := FContext.View;
  if (mView = nil) or not FContext.Started or not FContext.HasCurrent or not Assigned(FHooks.Comment) then
  begin
    Exit;
  end;
  mKeep := FContext.Keep;
  mOwner := Self;
  mKey := FContext.Current.Key;
  mText := AText;
  mTarget := FContext.Current.Target;
  mComment := TAtlasTrackerWrite.CommentOnly(AText);
  mComment.Audience := TAtlasAudienceChoices.AudienceOf(CurrentChoice);
  mView.SetFlag(TAtlasIssueFlag.CommentSending, True);
  FHooks.Comment(mTarget, mKey, mComment,
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      if (mKeep <> nil) and mOwner.FContext.Started then
      begin
        CommentSent(mOwner, mTarget, mKey, mText, AResult);
      end;
    end);
end;

procedure TAtlasIdeIssueComments.AddDraft(const ATarget: TAtlasTrackerTarget; const AKey, ADraft: string;
  const ASent: TProc);
begin
  FHandoffs.Add(TAtlasCommentDrafts.TrackerKey(ATarget), AKey, ADraft, ASent);
end;

procedure TAtlasIdeIssueComments.Moved(const ABefore, AAfter: TAtlasIssueHistoryEntry);
var
  mView: IAtlasIssueView;
  mOld, mNew: IAtlasCommentAssist;
  mText: string;
  mSaved: TDateTime;
begin
  mView := FContext.View;
  if (mView <> nil) and (FBoundKey <> '') then
  begin
    if mView.HasCommentText then
    begin
      MoveAudience(Self, ABefore, AAfter);
    end;
    // Das Lösen speichert den getippten Text als Entwurf der alten Kennung.
    mView.BindComment(nil, nil);
    ForgetBinding;
  end;
  FHandoffs.Move(TAtlasCommentDrafts.TrackerKey(ABefore.Target), ABefore.Key,
    TAtlasCommentDrafts.TrackerKey(AAfter.Target), AAfter.Key);
  if not Assigned(FHooks.CommentAssist) then
  begin
    Exit;
  end;
  mOld := FHooks.CommentAssist(ABefore.Target, ABefore.Key);
  mNew := FHooks.CommentAssist(AAfter.Target, AAfter.Key);
  if (mOld <> nil) and (mNew <> nil) and mOld.LoadDraft(mText, mSaved) then
  begin
    mNew.SaveDraft(mText);
    mOld.DeleteDraft;
  end;
end;

procedure TAtlasIdeIssueComments.ForgetDrafts;
begin
  FHandoffs.Forget;
end;

procedure TAtlasIdeIssueComments.Stop;
begin
  if FHandoffs <> nil then
  begin
    FHandoffs.Forget;
  end;
  FKept := nil;
  if FChoices <> nil then
  begin
    FChoices.Clear;
  end;
  FHooks := Default(TAtlasIssueCommentHooks);
  FRefresh := nil;
end;

end.
