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
/// - Wechselt das Issue mit der Kennung (#2434, anderes Projekt), ziehen Entwurf
///   und weitergegebene Notizen mit (Moved).</remarks>
unit Atlas.IDE.Tracker.Issues.IssueComments;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.HandoffPlan,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

type
  /// <summary>Kommentar zu AKey schreiben (#1266); ADone im Hauptthread, genau einmal.</summary>
  TAtlasIssuePreviewCommentHook = reference to procedure(const ATarget: TAtlasTrackerTarget;
    const AKey, AText: string; const ADone: TAtlasTrackerSendDone);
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
    /// <summary>Weitergegebene Notizen (#3336).</summary>
    FHandoffs: TAtlasHandoffJobs;
  public
    /// <summary>Kommentare über den Kontext AContext und die Haken AHooks.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; const AHooks: TAtlasIssueCommentHooks;
      const ARefresh: TProc);
    destructor Destroy; override;
    /// <summary>Kommentarfeld und „Beenden …“ nach issues.syncState und dem aktuellen Issue.</summary>
    procedure UpdateWrite;
    /// <summary>Neues Fenster: das Kommentarfeld ist noch nicht gebunden.</summary>
    procedure Unbind;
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
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

/// <summary>Kommentarfeld an das gezeigte Issue binden (#1278).</summary>
procedure BindComment(AOwner: TAtlasIdeIssueComments; AView: IAtlasIssueView; AWrite: Boolean);
var
  mKey: string;
  mActive: Boolean;
  mAssist: IAtlasCommentAssist;
  mCurrent: TAtlasIssueHistoryEntry;
begin
  mCurrent := AOwner.FContext.Current;
  mKey := '';
  if AWrite then
  begin
    mKey := TAtlasCommentDrafts.TrackerKey(mCurrent.Target) + '|' + mCurrent.Key;
  end;
  mActive := TAtlasSettings.Current.IssuesCommentEditor;
  // Dasselbe Issue mit derselben Einstellung: die Bindung (und der getippte Text) bleibt.
  if SameText(mKey, AOwner.FBoundKey) and (mActive = AOwner.FBoundActive) then
  begin
    Exit;
  end;
  AOwner.FBoundKey := mKey;
  AOwner.FBoundActive := mActive;
  mAssist := nil;
  if (mKey <> '') and mActive and Assigned(AOwner.FHooks.CommentAssist) then
  begin
    mAssist := AOwner.FHooks.CommentAssist(mCurrent.Target, mCurrent.Key);
  end;
  AView.BindComment(mAssist);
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
end;

destructor TAtlasIdeIssueComments.Destroy;
begin
  Stop;
  FHandoffs.Free;
  inherited;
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
  BindComment(Self, mView, mWrite);
  ShowDrafts(Self, mView);
end;

procedure TAtlasIdeIssueComments.Unbind;
begin
  FBoundKey := '';
  FBoundActive := False;
end;

procedure TAtlasIdeIssueComments.Send(const AText: string);
var
  mView: IAtlasIssueView;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueComments;
  mKey, mText: string;
  mTarget: TAtlasTrackerTarget;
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
  mView.SetFlag(TAtlasIssueFlag.CommentSending, True);
  FHooks.Comment(mTarget, mKey, AText,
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
    // Das Lösen speichert den getippten Text als Entwurf der alten Kennung.
    mView.BindComment(nil);
    Unbind;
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
  FHooks := Default(TAtlasIssueCommentHooks);
  FRefresh := nil;
end;

end.
