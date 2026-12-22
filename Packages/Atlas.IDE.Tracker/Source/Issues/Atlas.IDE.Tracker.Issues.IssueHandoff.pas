/// <summary>Notiz an ein Issue weitergeben, Teil des Trackers: „Issue anlegen“ und Kommentar im
/// Issue-Fenster.</summary>
/// <remarks>
/// Notiz an ein Issue weitergeben (#3336), Teil des Trackers, für Base über Atlas.IDE.Tracker.Adapters.IssueHandoff
/// als IAtlasIssueHandoff, solange „Meine Issues“ läuft:
/// - Neues Issue: Dialog „Issue anlegen“ (TAtlasIdeNewIssue) mit Titel und Text aus Atlas.Text.Notes.Handoff samt
///   Branch und Commit der Arbeitskopie; danach bekommt die Codezeile die Kennung wie bei „Issue anlegen …“ im Editor.
/// - Kommentar: Fenster „Atlas-Issue“ mit dem Entwurf im Kommentarfeld (TAtlasIdeIssuePreview.ShowComment).
/// Gesendet wird nur in diesen Fenstern, nur auf Knopfdruck. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueHandoff;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Tracker.Issues.Contract.IssueHandoff,
  Atlas.IDE.Tracker.Issues.HandoffPlan,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.IssuesServices;

type
  /// <summary>Übergabe von Notizen an Dialog und Issue-Fenster des Trackers.</summary>
  TAtlasTrackerIssueHandoff = class(TInterfacedObject, IAtlasTrackerIssueHandoff)
  private
    /// <summary>Zustand des Features Issues.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Dienste der Shell.</summary>
    FServices: TAtlasIdeIssuesServices;
    /// <summary>Neue Issues, deren Dialog noch aussteht; die Kommentare merkt sich das Issue-Fenster.</summary>
    FJobs: TAtlasHandoffJobs;
    /// <summary>Rückmeldung des Dialogs für die Weitergabe AId; hält dieses Objekt.</summary>
    function DoneOf(AId: Integer): TProc<Boolean>;
  public
    /// <summary>AContext und AServices gehören „Meine Issues“ und leben bis Detach.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
    /// <summary>Gibt die offenen Weitergaben frei.</summary>
    destructor Destroy; override;
    /// <summary>Vor dem Stoppen von „Meine Issues“: danach ist nichts mehr möglich und nichts wird mehr gemeldet.
    /// </summary>
    procedure Detach;
    /// <inheritdoc/>
    function CanCreate(const AProject: string): Boolean;
    /// <inheritdoc/>
    function CanComment(const AProject: string): Boolean;
    /// <inheritdoc/>
    procedure CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
    /// <inheritdoc/>
    function KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
    /// <inheritdoc/>
    procedure CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote; const ASent: TProc);
    /// <inheritdoc/>
    procedure Forget;
  end;

implementation

uses
  Atlas.Text.IssueDraft,
  Atlas.Text.Notes.Handoff,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Keys,
  Atlas.IDE.Tracker.Issues.IdeNewIssue,
  Atlas.IDE.Tracker.Issues.IssuePreview,
  Atlas.IDE.Tracker.Issues.MyIssues,
  Atlas.IDE.Tracker.Issues.PathSuggestions,
  Atlas.IDE.Tracker.Issues.Texts,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.WorkingCopies;

/// <summary>Arbeitsbereiche zu ANote, relativ zu denen der Text die Datei nennt: Git-Wurzel, Arbeitskopie und Ordner
/// des Projekts.</summary>
function RootsOf(const ANote: TAtlasIssueHandoffNote): TArray<string>;
begin
  Result := [TAtlasTrackerPathSuggestions.GitRootOf(ExtractFileDir(ANote.FileName)),
    TAtlasIdeTrackerWorkingCopies.FolderOf(ANote.Project), ExtractFileDir(ANote.Project)];
end;

/// <summary>Titel und Text des neuen Issues aus ANote, sobald Branch und Commit bekannt sind.</summary>
function ComposeOf(const ANote: TAtlasIssueHandoffNote): TAtlasNewIssueCompose;
var
  mNote: TAtlasIssueHandoffNote;
begin
  mNote := ANote;
  Result :=
    procedure(const ABranch, ACommit: string; out ATitle, ADescription: string)
    var
      mDraft: TIssueDraft;
    begin
      mDraft := TNoteHandoff.IssueDraft(TAtlasHandoffPlan.InputOf(mNote, RootsOf(mNote), ABranch, ACommit));
      ATitle := mDraft.Title;
      ADescription := mDraft.Markdown;
    end;
end;

/// <summary>Kennung für ATarget erfragen; False bei Abbruch oder ungültiger Eingabe (dann mit Meldung über
/// AContext).</summary>
function AskKey(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget; out AKey: string): Boolean;
var
  mInput: string;
begin
  mInput := '';
  AKey := '';
  Result := TAtlasTrackerViews.Prompts.AskText(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewCaption),
    TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssuePreviewPrompt,
      [TAtlasTrackerKeys.KeyExample(ATarget.Provider)]), mInput);
  if not Result then
  begin
    Exit;
  end;
  AKey := TAtlasTrackerKeys.KeyOf(ATarget.Provider, mInput);
  Result := AKey <> '';
  if not Result then
  begin
    AContext.Messages.Say(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssuePreviewInvalidKey, [Trim(mInput)]));
  end;
end;

{ TAtlasTrackerIssueHandoff }

constructor TAtlasTrackerIssueHandoff.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
  FJobs := TAtlasHandoffJobs.Create;
end;

destructor TAtlasTrackerIssueHandoff.Destroy;
begin
  FJobs.Free;
  inherited;
end;

procedure TAtlasTrackerIssueHandoff.Detach;
begin
  Forget;
  FContext := nil;
  FServices := nil;
end;

function TAtlasTrackerIssueHandoff.DoneOf(AId: Integer): TProc<Boolean>;
var
  mKeep: IInterface;
  mOwner: TAtlasTrackerIssueHandoff;
  mId: Integer;
begin
  mKeep := Self;
  mOwner := Self;
  mId := AId;
  Result :=
    procedure(ACreated: Boolean)
    begin
      if mKeep <> nil then
      begin
        mOwner.FJobs.Finish(mId, ACreated);
      end;
    end;
end;

function TAtlasTrackerIssueHandoff.CanCreate(const AProject: string): Boolean;
begin
  Result := (FContext <> nil) and TAtlasIdeNewIssue.Enabled and
    ((FContext.ProviderOf(FContext.TargetOf(AProject).Provider) <> nil) or
    (Length(TAtlasIdeIssuesTargets.ConnectionTargets) > 0));
end;

function TAtlasTrackerIssueHandoff.CanComment(const AProject: string): Boolean;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := (FContext <> nil) and (FServices <> nil) and (FServices.Preview <> nil) and
    TAtlasIdeIssuePreview.Active and (FServices.Tracking.Sync <> nil);
  if Result then
  begin
    mTarget := FContext.TargetOf(AProject);
    Result := FServices.Tracking.Sync.Enabled(FContext.ProviderOf(mTarget.Provider), mTarget);
  end;
end;

procedure TAtlasTrackerIssueHandoff.CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
begin
  if CanCreate(ANote.Project) then
  begin
    TAtlasIdeNewIssue.FromDraft(ANote.Project, ExtractFileDir(ANote.FileName), TAtlasHandoffPlan.PlaceOf(ANote),
      ComposeOf(ANote), DoneOf(FJobs.Add('', '', '', ACreated)));
  end;
end;

function TAtlasTrackerIssueHandoff.KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
var
  mTarget: TAtlasTrackerTarget;
  mState: TAtlasIssuesState;
  mMine: TArray<TAtlasTrackerIssue>;
begin
  Result := nil;
  if not CanComment(AProject) then
  begin
    Exit;
  end;
  mTarget := FContext.TargetOf(AProject);
  mState := FContext.StateOf(AProject);
  mMine := nil;
  if mState.Matches(mTarget) then
  begin
    mMine := mState.Items;
  end;
  Result := TAtlasHandoffPlan.KnownIssues([mMine, FServices.Preview.RecentIssues(mTarget)]);
end;

procedure TAtlasTrackerIssueHandoff.CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote;
  const ASent: TProc);
var
  mTarget: TAtlasTrackerTarget;
  mKey: string;
begin
  if not CanComment(ANote.Project) then
  begin
    Exit;
  end;
  mTarget := FContext.TargetOf(ANote.Project);
  mKey := AKey;
  if (mKey <> '') or AskKey(FContext, mTarget, mKey) then
  begin
    FServices.Preview.ShowComment(mTarget, mKey,
      TNoteHandoff.CommentDraft(TAtlasHandoffPlan.InputOf(ANote, RootsOf(ANote), '', '')), ASent);
  end;
end;

procedure TAtlasTrackerIssueHandoff.Forget;
begin
  FJobs.Forget;
  if (FServices <> nil) and (FServices.Preview <> nil) then
  begin
    FServices.Preview.ForgetComments;
  end;
end;

end.
