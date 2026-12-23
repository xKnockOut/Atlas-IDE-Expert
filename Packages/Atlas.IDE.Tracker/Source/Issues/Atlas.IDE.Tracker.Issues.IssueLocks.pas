/// <summary>Sperren mangels Recht im Fenster „Atlas-Issue“: rechnet die Gründe an einer Stelle und zeigt sie.</summary>
/// <remarks>
/// Sperren mangels Recht im Tracker im Fenster „Atlas-Issue“ (#2437). Welches Recht welche Aktion braucht, steht nur
/// hier: Beginnen und „Prüfen …“ (StartLock und ReviewLock, wie in „Meine Issues“), Checkliste (Issue bearbeiten),
/// Kommentar, Anhang, Verknüpfen und Unteraufgabe (verknüpfen und anlegen), die Felder der Feldleiste (Issue
/// bearbeiten, private Felder mit eigenem Recht).
/// - Apply beim Zeigen eines Issues, auch aus dem Zwischenspeicher; Update nach jedem Lesen der Rechte, nach geänderten
///   Einstellungen und beim Wechsel des Issues.
/// - Die Feldleiste (#2434) fragt je Feld (FieldLock), sooft sie ihre Zeilen zeigt; ebenso fragen die Reaktionen an
///   Kommentaren (#2457, ReactLock). Reagieren braucht dasselbe Recht wie Kommentieren.
/// - Text und Knöpfe gehören zum gezeigten Issue (Context.Shown), Kommentar und Anhang gehen an das gewählte
///   (Context.Current). Scheitert das Laden, sind das zwei; wer das gewählte angelegt hat, ist dann nicht bekannt.
/// - Fehlt das Recht zum Bearbeiten, ersetzt es gemerkte Ablehnungen der Checkliste im selben Projekt: Kommt es
///   zurück, ist die Liste wieder schreibbar.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.IssueLocks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.IssueChecklists,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Woher die Gründe kommen.</summary>
  TAtlasIssueLockHooks = record
    /// <summary>Rechte im Tracker; nil = alles erlaubt.</summary>
    Rights: IAtlasTrackerRights;
    /// <summary>Grund, warum „Beginnen“ für dieses Issue gesperrt ist; '' = frei.</summary>
    StartLock: TFunc<TAtlasTrackerTarget, TAtlasTrackerIssue, string>;
    /// <summary>Grund, warum „Prüfen …“ gesperrt ist; nil = nie.</summary>
    ReviewLock: TFunc<TAtlasTrackerTarget, TAtlasTrackerIssue, string>;
  end;

  /// <summary>Rechnet die Sperren des gezeigten Issues und gibt sie an das Fenster.</summary>
  TAtlasIdeIssueLocks = class
  private
    /// <summary>Gezeigtes und gewähltes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Checkliste mit gemerkten Ablehnungen des Trackers.</summary>
    FChecklists: TAtlasIdeIssueChecklists;
    /// <summary>Quelle der Gründe; leer nach Stop.</summary>
    FHooks: TAtlasIssueLockHooks;
    /// <summary>Grund, warum ARight an AAsk gesperrt ist; '' = frei.</summary>
    function Reason(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
    /// <summary>Frage nach den Rechten am gewählten Issue; AShown ist die nach denen am gezeigten.</summary>
    function CurrentAsk(const AShown: TAtlasTrackerRightAsk): TAtlasTrackerRightAsk;
    /// <summary>Grund, warum ARight am Issue AKey bei ATarget gesperrt ist; '' = frei. Wer das Issue angelegt hat,
    /// zählt erst, wenn das Fenster es zeigt.</summary>
    function IssueReason(const ATarget: TAtlasTrackerTarget; const AKey: string; ARight: TAtlasTrackerRight): string;
    /// <summary>Alle Sperren zum gezeigten Issue ADetails.</summary>
    function LocksOf(const ADetails: TAtlasTrackerDetails): TAtlasIssueLocks;
  public
    /// <summary>AContext und AChecklists gehören dem Aufrufer.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; AChecklists: TAtlasIdeIssueChecklists;
      const AHooks: TAtlasIssueLockHooks);
    /// <summary>AView zeigt gleich ADetails (Context.Shown): seine Sperren setzen.</summary>
    procedure Apply(const AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails);
    /// <summary>Rechte, Einstellungen oder gewähltes Issue haben sich geändert: Sperren nachziehen, ohne den Inhalt neu
    /// zu bauen. Ohne gezeigtes Issue geschieht nichts.</summary>
    procedure Update;
    /// <summary>Grund, warum sich das Feld AField am Issue AKey bei ATarget mangels Recht nicht ändern lässt; '' =
    /// frei. Wer das Issue angelegt hat, zählt erst, wenn das Fenster es zeigt; bei GitHub zählt es für Felder nie.
    /// </summary>
    function FieldLock(const ATarget: TAtlasTrackerTarget; const AKey: string; const AField: TAtlasIssueField): string;
    /// <summary>Grund, warum am Issue AKey bei ATarget mangels Recht niemand auf Kommentare reagieren kann; '' = frei.
    /// Autor wie bei FieldLock.</summary>
    function ReactLock(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Abgemeldet: keine Hooks mehr.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

{ TAtlasIdeIssueLocks }

constructor TAtlasIdeIssueLocks.Create(AContext: TAtlasIdeIssueContext; AChecklists: TAtlasIdeIssueChecklists;
  const AHooks: TAtlasIssueLockHooks);
begin
  inherited Create;
  FContext := AContext;
  FChecklists := AChecklists;
  FHooks := AHooks;
end;

function TAtlasIdeIssueLocks.Reason(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
begin
  Result := TAtlasTrackerRightsPlan.Lock(FHooks.Rights, AAsk, ARight);
end;

function TAtlasIdeIssueLocks.CurrentAsk(const AShown: TAtlasTrackerRightAsk): TAtlasTrackerRightAsk;
begin
  Result := AShown;
  if FContext.HasCurrent and not FContext.Current.SameAs(FContext.Shown) then
  begin
    Result := TAtlasTrackerRightAsk.ForIssue(FContext.Current.Target, FContext.Current.Key, '');
  end;
end;

function TAtlasIdeIssueLocks.LocksOf(const ADetails: TAtlasTrackerDetails): TAtlasIssueLocks;
var
  mShown, mCurrent: TAtlasTrackerRightAsk;
begin
  Result := TAtlasIssueLocks.None;
  mShown := TAtlasTrackerRightAsk.ForIssue(FContext.Shown.Target, ADetails.Key, ADetails.Author);
  mCurrent := CurrentAsk(mShown);
  if Assigned(FHooks.StartLock) then
  begin
    Result.Start := FHooks.StartLock(FContext.Shown.Target, ADetails.Issue);
  end;
  if Assigned(FHooks.ReviewLock) then
  begin
    Result.Review := FHooks.ReviewLock(FContext.Shown.Target, ADetails.Issue);
  end;
  Result.Edit := Reason(mShown, TAtlasTrackerRight.UpdateIssue);
  Result.Links := Reason(mShown, TAtlasTrackerRight.LinkIssue);
  // Eine Unteraufgabe ist ein neues Issue mit einer Verknüpfung: Es braucht beides.
  Result.Subtask := Result.Links;
  if Result.Subtask = '' then
  begin
    Result.Subtask := Reason(mShown, TAtlasTrackerRight.CreateIssue);
  end;
  Result.Comment := Reason(mCurrent, TAtlasTrackerRight.Comment);
  Result.Attach := Reason(mCurrent, TAtlasTrackerRight.Attach);
end;

procedure TAtlasIdeIssueLocks.Apply(const AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails);
var
  mLocks: TAtlasIssueLocks;
  mShown: TAtlasTrackerRightAsk;
begin
  mLocks := LocksOf(ADetails);
  AView.SetLocks(mLocks);
  if (mLocks.Edit <> '') and FContext.HasCurrent then
  begin
    mShown := TAtlasTrackerRightAsk.ForIssue(FContext.Shown.Target, ADetails.Key, ADetails.Author);
    FChecklists.ForgetDenied(FContext.Shown, mShown.Project);
    FChecklists.UpdateReadOnly(AView, FContext.Current);
  end;
end;

procedure TAtlasIdeIssueLocks.Update;
begin
  FContext.Refresh(Apply);
end;

function TAtlasIdeIssueLocks.IssueReason(const ATarget: TAtlasTrackerTarget; const AKey: string;
  ARight: TAtlasTrackerRight): string;
var
  mView: IAtlasIssueView;
  mAuthor: string;
begin
  mAuthor := '';
  mView := FContext.View;
  if (mView <> nil) and mView.State.HasDetails and
    FContext.Shown.SameAs(TAtlasIssueHistoryEntry.Create(ATarget, AKey)) then
  begin
    mAuthor := mView.State.Details.Author;
  end;
  Result := Reason(TAtlasTrackerRightAsk.ForIssue(ATarget, AKey, mAuthor), ARight);
end;

function TAtlasIdeIssueLocks.FieldLock(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const AField: TAtlasIssueField): string;
var
  mRight: TAtlasTrackerRight;
begin
  mRight := TAtlasTrackerRight.UpdateIssue;
  if SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    // Das eigene Issue darf jeder bearbeiten, Labels, Zuständige und Meilenstein aber erst ab der Rolle Triage. Die
    // verlangt GitHub auch zum Verknüpfen, dort ohne Ausnahme für eigene Issues.
    mRight := TAtlasTrackerRight.LinkIssue;
  end
  else if AField.Restricted then
  begin
    mRight := TAtlasTrackerRight.UpdatePrivate;
  end;
  Result := IssueReason(ATarget, AKey, mRight);
end;

function TAtlasIdeIssueLocks.ReactLock(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := IssueReason(ATarget, AKey, TAtlasTrackerRight.Comment);
end;

procedure TAtlasIdeIssueLocks.Stop;
begin
  FHooks := Default(TAtlasIssueLockHooks);
end;

end.
