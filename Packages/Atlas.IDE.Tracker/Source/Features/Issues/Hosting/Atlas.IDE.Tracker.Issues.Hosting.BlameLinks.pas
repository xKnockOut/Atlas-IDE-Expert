/// <summary>Issues in der Zeilenhistorie: Kennungen der Commit-Nachricht mit Zustand, Klick und Menü.</summary>
/// <remarks>
/// Issues in der Zeilenhistorie (#1275): Die Zeilenhistorie am Ende der
/// Cursorzeile (editor.gitBlame, Modul Versionsverwaltung) zeigt die
/// Kennungen aus der Commit-Nachricht („anna, vor 3 Mon. · ATL-97 · Betreff“),
/// ihr Hover Titel und Zustand je Kennung, den Pull Request zum Commit mit
/// „Begründung anzeigen …“ (#2588, issues.blame.pullRequests) und den Link
/// „Issues zu dieser Methode (n)“. Strg+Klick auf die Randanzeige öffnet die Issue-Vorschau
/// (#1264), Strg+Umschalt+Klick den Browser, Rechtsklick ein Menü. Den Befehl
/// „Issues zu dieser Methode“ zeigt TAtlasIdeBlameScope
/// (Atlas.IDE.Tracker.Issues.Hosting.BlameScope) im Ergebnisfenster.
/// - Der Editor kennt den Tracker nicht: LineHooks liefert die Haken für
///   TAtlasLineChangeMarks.ProvideBlameHooks (Base, #1905), die Komposition setzt sie.
/// - Muster, Vorschau und „Issue anzeigen“ wie bei den Kennungen im Code
///   (TAtlasCodeLinksHooks aus „Meine Issues“).
/// - Die ganzen Nachrichten lädt die Zeilenhistorie nach jedem blame im
///   Hintergrund (IAtlasVcsLineHistory.Messages). Beim Zeichnen nur Speicher;
///   erst der Hover fragt den Tracker (Peek, sonst Lookup), der Befehl fragt
///   die Titel der gefundenen Issues nach.
/// - Die Zahl im Hover zählt die Issues des Bereichs einmal je Bereich und
///   Stand der Arbeitskopie (ChangeMarker) im Hintergrund.
/// - issues.blameLinks aus oder Atlas aus: Zeilenhistorie wie bisher, kein
///   Laden der Nachrichten, kein Abfangen von Klicks; den Befehl blendet die
///   Palette aus.
/// Gesichert über TAtlasFeature.BlameIssues (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BlameLinks;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.AppEvnts,
  Vcl.Menus,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.Blame,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkHooks,
  Atlas.IDE.Tracker.Issues.Hosting.BlamePulls,
  Atlas.IDE.Tracker.Issues.Hosting.BlameScope;

type
  TAtlasIdeBlameLinks = class
  private type
    /// <summary>Stand einer Kennung im Hover, solange der Zwischenspeicher nichts hat.</summary>
    TKeyState = record
      State: TAtlasBlameKeyState;
      Error: TAtlasCiFetchError;
    end;
  private class var
    FInstance: TAtlasIdeBlameLinks;
    FSerial: Integer;
  private
    FHooks: TAtlasCodeLinksHooks;
    FSerialOf: Integer;
    FAppEvents: TApplicationEvents;
    FMenu: TPopupMenu;
    FMenuCommit: TAtlasBlameCommit;
    /// <summary>Nach einem geschluckten Drücken auch das Loslassen schlucken.</summary>
    FSwallowUp: Cardinal;
    // Hover: Stand je Kennung (Muster|Kennung), für einen Commit; während Describe kein Neuaufbau.
    FKeyStates: TDictionary<string, TKeyState>;
    FStatesRevision: string;
    FDescribing: Boolean;
    /// <summary>Ziele der Links im letzten Hover, ohne den letzten Link („Issues zu dieser Methode“).</summary>
    FLinks: TArray<TAtlasBlameLink>;
    // Zahl „Issues zu dieser Methode (n)“: Bereich, Zahl (-1 = unbekannt), läuft.
    FCountKey: string;
    FCount: Integer;
    FCountBusy: Boolean;
    // „Issues zu dieser Methode“.
    FScope: TAtlasIdeBlameScope;
    /// <summary>Tracker ATarget und Muster APattern der Kennungen; False ohne.</summary>
    function PatternOf(out ATarget: TAtlasTrackerTarget; out APattern: TAtlasIssueKeyPattern): Boolean;
    /// <summary>Zustand der Kennung AMatch beim Tracker abfragen, wenn er noch nicht bekannt ist.</summary>
    procedure Ask(const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern;
      const AMatch: TAtlasIssueKeyMatch);
    /// <summary>Anzeigetext der Kennung AMatch mit bekanntem Zustand.</summary>
    function KeyText(const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern;
      const AMatch: TAtlasIssueKeyMatch): string;
    /// <summary>Pull Requests zu ACommit und Kennungen aus Nachricht (AMatches) und Pull Requests; ohne GitHub nur
    /// AMatches.</summary>
    function PullView(const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern;
      const ACommit: TAtlasBlameCommit; const AMatches: TArray<TAtlasIssueKeyMatch>): TAtlasCommitPullView;
    /// <summary>Kennungen in AText des Commits ACommit kenntlich machen; ALinks erhält die Verweise.</summary>
    function Describe(const ACommit: TAtlasBlameCommit; var AText: string; out ALinks: TArray<string>): Boolean;
    /// <summary>Verweis AIndex des Commits ACommit öffnen.</summary>
    procedure Link(const ACommit: TAtlasBlameCommit; AIndex: Integer);
    /// <summary>Anzahl der Issues zur Methode bzw. Unit an ALine in AFileName; -1 ohne. AMethod: innerhalb einer
    /// Methode.</summary>
    function ScopeCount(const AFileName: string; ALine: Integer; out AMethod: Boolean): Integer;
    /// <summary>Nachrichten der Anwendung: Klicks auf die Zeilenhistorie abfangen.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>Befehl ACommand des Menüs für ACommit und die Kennung AKey ausführen.</summary>
    procedure Act(const ACommit: TAtlasBlameCommit; ACommand, AKey: Integer);
    /// <summary>Menü zum Commit ACommit an APoint zeigen.</summary>
    procedure ShowMenu(const ACommit: TAtlasBlameCommit; const APoint: TPoint);
    /// <summary>Eintrag des Menüs gewählt.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Eintrag ACaption mit ATag unter AParent anlegen.</summary>
    function AddMenuItem(AParent: TMenuItem; const ACaption: string; ATag: Integer): TMenuItem;
    /// <summary>Kennungen der Nachricht von ACommit; nur mit Muster (PatternOf, also mit Regeln).</summary>
    function MessageMatches(const APattern: TAtlasIssueKeyPattern;
      const ACommit: TAtlasBlameCommit): TArray<TAtlasIssueKeyMatch>;
    /// <summary>Änderungsmarken des Editors aus den Hooks; False ohne.</summary>
    function Marks(out AMarks: IAtlasLineChanges): Boolean;
    /// <summary>Hover der Zeilenhistorie neu aufbauen.</summary>
    procedure RefreshTip;
  public
    /// <summary>AHooks wie für die Kennungen im Code (Tracker, Vorschau, Anzeigen, Browser).</summary>
    constructor Create(const AHooks: TAtlasCodeLinksHooks);
    destructor Destroy; override;
    /// <summary>Haken für TAtlasLineChangeMarks.ProvideBlameHooks.</summary>
    function LineHooks: TAtlasBlameHooks;
    /// <summary>Befehl „Issues zu dieser Methode“ für die Cursorzeile des Editors vorn.</summary>
    procedure ShowScope;
    /// <summary>issues.blameLinks an (für die Palette)?</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Controls.Menus;

const
  cTipStates: array[TAtlasBlameKeyState] of TAtlasIssueTipState = (TAtlasIssueTipState.Loading,
    TAtlasIssueTipState.Found, TAtlasIssueTipState.NotFound, TAtlasIssueTipState.Failed);

type
  /// <summary>Alles für das Zählen der Issues eines Bereichs im Hintergrund.</summary>
  TCountJob = record
    Key: string;
    FileName: string;
    Lines: TArray<string>;
    First: Integer;
    Last: Integer;
    Max: Integer;
    Serial: Integer;
    Vcs: IAtlasVersionControl;
    Rules: IAtlasBlameRules;
    Pattern: TAtlasIssueKeyPattern;
  end;

/// <summary>Messages-Haken der Zeilenhistorie (Hintergrund): ganze Nachrichten zu den Revisionen aus blame.</summary>
function LoadMessages(const ARules: IAtlasBlameRules; const AVcs: IAtlasVersionControl; const AFileName: string;
  const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>;
var
  mHistory: IAtlasVcsLineHistory;
begin
  Result := nil;
  if (AVcs = nil) or not Supports(AVcs, IAtlasVcsLineHistory, mHistory) then
  begin
    Exit;
  end;
  // Gescheitert: Die Randanzeige bleibt wie bisher (Betreff aus blame).
  if mHistory.Messages(AFileName, ARules.BlameRevisions(ALines), Result) <> TAtlasVcsOutcome.Ok then
  begin
    Result := nil;
  end;
end;

{ TAtlasIdeBlameLinks }

constructor TAtlasIdeBlameLinks.Create(const AHooks: TAtlasCodeLinksHooks);
begin
  inherited Create;
  FHooks := AHooks;
  Inc(FSerial);
  FSerialOf := FSerial;
  FInstance := Self;
  FCount := -1;
  FKeyStates := TDictionary<string, TKeyState>.Create;
  FMenu := TPopupMenu.Create(nil);
  FAppEvents := TApplicationEvents.Create(nil);
  FAppEvents.OnMessage := AppMessage;
  FScope := TAtlasIdeBlameScope.Create(AHooks);
end;

destructor TAtlasIdeBlameLinks.Destroy;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  FreeAndNil(FScope);
  if FAppEvents <> nil then
  begin
    FAppEvents.OnMessage := nil;
    FreeAndNil(FAppEvents);
  end;
  FreeAndNil(FMenu);
  FreeAndNil(FKeyStates);
  FMenuCommit := Default(TAtlasBlameCommit);
  FHooks := Default(TAtlasCodeLinksHooks);
  inherited Destroy;
end;

function TAtlasIdeBlameLinks.PatternOf(out ATarget: TAtlasTrackerTarget;
  out APattern: TAtlasIssueKeyPattern): Boolean;
begin
  Result := TAtlasIdeBlameScope.PatternOf(FHooks, ATarget, APattern);
end;

function TAtlasIdeBlameLinks.PullView(const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern;
  const ACommit: TAtlasBlameCommit; const AMatches: TArray<TAtlasIssueKeyMatch>): TAtlasCommitPullView;
var
  mPulls: IAtlasCommitPulls;
  mAsk: TAtlasCommitPullAsk;
  mSerial: Integer;
begin
  mPulls := nil;
  if Assigned(FHooks.CommitPulls) then
  begin
    mPulls := FHooks.CommitPulls();
  end;
  if mPulls = nil then
  begin
    Result := Default(TAtlasCommitPullView);
    Result.Keys := AMatches;
    Exit;
  end;
  mAsk.Folder := ExtractFileDir(ACommit.FileName);
  mAsk.Commit := ACommit.Revision;
  mAsk.Date := ACommit.Date;
  mAsk.Target := ATarget;
  mAsk.Pattern := APattern;
  mAsk.Keys := AMatches;
  mSerial := FSerialOf;
  Result := mPulls.View(mAsk,
    procedure
    begin
      if (FInstance <> nil) and (FInstance.FSerialOf = mSerial) then
      begin
        FInstance.RefreshTip;
      end;
    end);
end;

function TAtlasIdeBlameLinks.Describe(const ACommit: TAtlasBlameCommit; var AText: string;
  out ALinks: TArray<string>): Boolean;
var
  mTarget: TAtlasTrackerTarget;
  mPattern: TAtlasIssueKeyPattern;
  mMatches: TArray<TAtlasIssueKeyMatch>;
  mMatch: TAtlasIssueKeyMatch;
  mView: TAtlasCommitPullView;
  mMethod: Boolean;
  mCount: Integer;
begin
  ALinks := nil;
  FLinks := nil;
  Result := False;
  if not PatternOf(mTarget, mPattern) then
  begin
    Exit;
  end;
  // Anderer Commit: Stände der letzten Kennungen verwerfen, beim nächsten Hover wird neu gefragt.
  if ACommit.Revision <> FStatesRevision then
  begin
    FKeyStates.Clear;
    FStatesRevision := ACommit.Revision;
  end;
  mMatches := MessageMatches(mPattern, ACommit);
  mView := PullView(mTarget, mPattern, ACommit, mMatches);
  FDescribing := True;
  try
    for mMatch in mView.Keys do
    begin
      Ask(mTarget, mPattern, mMatch);
    end;
  finally
    FDescribing := False;
  end;
  FLinks := TAtlasBlamePulls.Links(mView, ALinks);
  for mMatch in mView.Keys do
  begin
    ALinks := ALinks + [KeyText(mTarget, mPattern, mMatch)];
    FLinks := FLinks + [TAtlasBlameLink.Create(mMatch.IssueTarget(mTarget), mMatch.IssueKey, False)];
  end;
  if Length(mMatches) > 0 then
  begin
    AText := TrimRight(AText) + #10#10 + TAtlasIssueTip.BlameFooter(TAtlasIdeBlameScope.PreviewActive(FHooks));
  end;
  mCount := ScopeCount(ACommit.FileName, ACommit.Line, mMethod);
  ALinks := ALinks + [TAtlasIssueTip.ScopeLink(mMethod, mCount)];
  Result := True;
end;

procedure TAtlasIdeBlameLinks.Link(const ACommit: TAtlasBlameCommit; AIndex: Integer);
var
  mLink: TAtlasBlameLink;
begin
  if (AIndex < 0) or (AIndex >= Length(FLinks)) then
  begin
    FScope.ShowAt(ACommit.FileName, ACommit.Line);
    Exit;
  end;
  mLink := FLinks[AIndex];
  if mLink.Browse and Assigned(FHooks.Browse) then
  begin
    FHooks.Browse(mLink.Target, mLink.Key);
  end
  else if not mLink.Browse and Assigned(FHooks.Show) then
  begin
    FHooks.Show(mLink.Target, mLink.Key);
  end;
end;

procedure TAtlasIdeBlameLinks.Act(const ACommit: TAtlasBlameCommit; ACommand, AKey: Integer);
var
  mTarget: TAtlasTrackerTarget;
  mPattern: TAtlasIssueKeyPattern;
  mMatches: TArray<TAtlasIssueKeyMatch>;
  mMatch: TAtlasIssueKeyMatch;
begin
  if ACommand = cAtlasBlameScope then
  begin
    FScope.ShowAt(ACommit.FileName, ACommit.Line);
    Exit;
  end;
  if not PatternOf(mTarget, mPattern) then
  begin
    Exit;
  end;
  mMatches := MessageMatches(mPattern, ACommit);
  if (AKey < 0) or (AKey >= Length(mMatches)) then
  begin
    Exit;
  end;
  mMatch := mMatches[AKey];
  case ACommand of
    cAtlasBlameShow:
      if Assigned(FHooks.Show) then
      begin
        FHooks.Show(mMatch.IssueTarget(mTarget), mMatch.IssueKey);
      end;
    cAtlasBlameBrowse:
      if Assigned(FHooks.Browse) then
      begin
        FHooks.Browse(mMatch.IssueTarget(mTarget), mMatch.IssueKey);
      end;
    cAtlasBlameCopy:
      Clipboard.AsText := mMatch.Key;
  end;
end;

/// <summary>Schlüssel des Stands einer Kennung im Hover (Muster|Kennung).</summary>
function StateKey(const ARules: IAtlasBlameRules; const APattern: TAtlasIssueKeyPattern;
  const AMatch: TAtlasIssueKeyMatch): string;
begin
  Result := ARules.StateKey(APattern.Key, AMatch.Key);
end;

procedure TAtlasIdeBlameLinks.Ask(const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern;
  const AMatch: TAtlasIssueKeyMatch);
var
  mLookups: IAtlasIssueLookups;
  mDetails: TAtlasTrackerDetails;
  mState: TKeyState;
  mKey: string;
  mSerial: Integer;
begin
  mLookups := TAtlasIdeBlameScope.Lookups(FHooks);
  mKey := StateKey(FHooks.BlameRules, APattern, AMatch);
  // Einmal je Hover und Kennung; ein frischer Stand braucht keine Abfrage.
  if (mLookups = nil) or FKeyStates.ContainsKey(mKey) then
  begin
    Exit;
  end;
  if mLookups.Peek(AMatch.IssueTarget(ATarget), AMatch.IssueKey, mDetails) and mLookups.Fresh(mDetails) then
  begin
    Exit;
  end;
  mState.State := TAtlasBlameKeyState.Loading;
  mState.Error := TAtlasCiFetchError.None;
  FKeyStates.Add(mKey, mState);
  mSerial := FSerialOf;
  mLookups.Lookup(AMatch.IssueTarget(ATarget), AMatch.IssueKey,
    procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError)
    var
      mDone: TKeyState;
    begin
      if (FInstance = nil) or (FInstance.FSerialOf <> mSerial) or not FInstance.FKeyStates.ContainsKey(mKey) then
      begin
        Exit;
      end;
      mDone.Error := AError;
      mDone.State := FInstance.FHooks.BlameRules.LookupState(ASucceeded, AError);
      FInstance.FKeyStates[mKey] := mDone;
      // Kam die Antwort sofort (aus Describe heraus), baut Describe den Text selbst.
      if not FInstance.FDescribing then
      begin
        FInstance.RefreshTip;
      end;
    end);
end;

function TAtlasIdeBlameLinks.KeyText(const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern;
  const AMatch: TAtlasIssueKeyMatch): string;
var
  mLookups: IAtlasIssueLookups;
  mDetails: TAtlasTrackerDetails;
  mState: TKeyState;
  mKnown, mCached: Boolean;
  mShown: TAtlasBlameKeyState;
begin
  mLookups := TAtlasIdeBlameScope.Lookups(FHooks);
  mCached := False;
  mDetails := TAtlasTrackerDetails.Empty;
  if mLookups <> nil then
  begin
    mCached := mLookups.Peek(AMatch.IssueTarget(ATarget), AMatch.IssueKey, mDetails);
  end;
  mKnown := FKeyStates.TryGetValue(StateKey(FHooks.BlameRules, APattern, AMatch), mState);
  if not mKnown then
  begin
    mState.Error := TAtlasCiFetchError.None;
  end;
  // Ohne Netz bleibt ein vorhandener Stand stehen.
  mShown := FHooks.BlameRules.ShownState(mKnown, mState.State, mCached);
  Result := TAtlasIssueTip.KeyLine(AMatch.Key, cTipStates[mShown], mDetails,
    FHooks.BlameRules.ShownError(mShown, mState.Error));
end;

procedure TAtlasIdeBlameLinks.ShowMenu(const ACommit: TAtlasBlameCommit; const APoint: TPoint);
var
  mTarget: TAtlasTrackerTarget;
  mPattern: TAtlasIssueKeyPattern;
  mMatches: TArray<TAtlasIssueKeyMatch>;
  mIndex: Integer;
  mParent: TMenuItem;
  mMethod: Boolean;
  mFirst, mLast: Integer;
  mLines: TArray<string>;
  mText, mName: string;
begin
  FMenu.Items.Clear;
  FMenuCommit := ACommit;
  mMatches := nil;
  if PatternOf(mTarget, mPattern) then
  begin
    mMatches := MessageMatches(mPattern, ACommit);
  end;
  for mIndex := 0 to High(mMatches) do
  begin
    // Eine Kennung: Einträge direkt; mehrere: je Kennung ein Untermenü.
    mParent := FMenu.Items;
    if Length(mMatches) > 1 then
    begin
      mParent := AddMenuItem(FMenu.Items, mMatches[mIndex].Key, 0);
      mParent.OnClick := nil;
    end;
    AddMenuItem(mParent, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueLinkMenuShow),
      FHooks.BlameRules.MenuTag(mIndex, cAtlasBlameShow)).Default :=
      True;
    AddMenuItem(mParent, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewBrowse),
      FHooks.BlameRules.MenuTag(mIndex, cAtlasBlameBrowse));
    AddMenuItem(mParent, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCopyKey),
      FHooks.BlameRules.MenuTag(mIndex, cAtlasBlameCopy));
  end;
  if Length(mMatches) > 0 then
  begin
    AddMenuItem(FMenu.Items, '-', 0).OnClick := nil;
  end;
  mMethod := TAtlasIdeBlameScope.BufferLines(ACommit.FileName, mLines, mText) and
    FHooks.BlameRules.Scope(mText, ACommit.Line, mFirst, mLast, mName);
  AddMenuItem(FMenu.Items, TAtlasIssueTip.ScopeLink(mMethod, -1), cAtlasBlameScope);
  FMenu.Popup(APoint.X, APoint.Y);
end;

function CountKey(const AJob: TCountJob; const AFileName, AName: string): string;
begin
  Result := AJob.Rules.CountKey(AFileName, AJob.First, AJob.Last, AName, AJob.Vcs.ChangeMarker, AJob.Pattern.Key);
end;

/// <summary>Gezählt (Hauptthread): Zahl merken und den Hover neu zeichnen, solange der Bereich derselbe ist.
/// </summary>
procedure CountDone(const AJob: TCountJob; const AHistory: TAtlasBlameHistory);
var
  mOwner: TAtlasIdeBlameLinks;
begin
  mOwner := TAtlasIdeBlameLinks.FInstance;
  if (mOwner = nil) or (mOwner.FSerialOf <> AJob.Serial) then
  begin
    Exit;
  end;
  mOwner.FCountBusy := False;
  if mOwner.FCountKey <> AJob.Key then
  begin
    Exit;
  end;
  if AHistory.Outcome = TAtlasBlameHistoryOutcome.Failed then
  begin
    // Ohne Zahl; der nächste Hover versucht es wieder.
    mOwner.FCountKey := '';
  end
  else
  begin
    mOwner.FCount := Length(AJob.Rules.Group(AJob.Pattern, AHistory.Commits).Issues);
  end;
  mOwner.RefreshTip;
end;

/// <summary>Commits des Bereichs im Hintergrund lesen; False, wenn die Versionsverwaltung beendet ist.</summary>
function StartCount(const AJob: TCountJob): Boolean;
var
  mJob: TCountJob;
  mHistory: TAtlasBlameHistory;
begin
  mJob := AJob;
  mHistory := Default(TAtlasBlameHistory);
  Result := mJob.Rules.Run(
    procedure
    begin
      mHistory := mJob.Rules.History(mJob.Vcs, mJob.FileName, mJob.Lines, mJob.First, mJob.Last, mJob.Max);
    end,
    procedure
    begin
      CountDone(mJob, mHistory);
    end);
end;

function TAtlasIdeBlameLinks.ScopeCount(const AFileName: string; ALine: Integer; out AMethod: Boolean): Integer;
var
  mJob: TCountJob;
  mText, mName: string;
  mTarget: TAtlasTrackerTarget;
begin
  Result := -1;
  AMethod := False;
  mJob := Default(TCountJob);
  if not TAtlasIdeBlameScope.BufferLines(AFileName, mJob.Lines, mText) or not PatternOf(mTarget, mJob.Pattern) then
  begin
    Exit;
  end;
  mJob.Rules := FHooks.BlameRules;
  AMethod := mJob.Rules.Scope(mText, ALine, mJob.First, mJob.Last, mName);
  mJob.Vcs := FHooks.BlameRules.Vcs(ExtractFileDir(AFileName));
  if (mJob.Vcs = nil) or (mJob.Vcs.Kind = TAtlasVcsKind.None) then
  begin
    Exit;
  end;
  mJob.Key := CountKey(mJob, AFileName, mName);
  if mJob.Key = FCountKey then
  begin
    Result := FCount;
  end
  else if not FCountBusy then
  begin
    FCountKey := mJob.Key;
    FCount := -1;
    FCountBusy := True;
    mJob.FileName := AFileName;
    mJob.Max := TAtlasIssueLinksSettings.Current.IssuesBlameMaxRevisions;
    mJob.Serial := FSerialOf;
    if not StartCount(mJob) then
    begin
      FCountBusy := False;
    end;
  end;
end;

procedure TAtlasIdeBlameLinks.MenuClick(Sender: TObject);
var
  mTag: Integer;
  mCommit: TAtlasBlameCommit;
begin
  mTag := TMenuItem(Sender).Tag;
  mCommit := FMenuCommit;
  TAtlasGuard.Run(TAtlasFeature.BlameIssues,
    procedure
    begin
      Act(mCommit, FHooks.BlameRules.MenuCommand(mTag), FHooks.BlameRules.MenuKey(mTag));
    end);
end;

function TAtlasIdeBlameLinks.AddMenuItem(AParent: TMenuItem; const ACaption: string; ATag: Integer): TMenuItem;
begin
  Result := TAtlasMenus.Add(FMenu, AParent, ACaption, ATag, MenuClick);
end;

/// <summary>Im Hauptthread nachgereicht: Menü zum Rechtsklick auf ACommit an AWhere.</summary>
procedure QueueMenu(const ACommit: TAtlasBlameCommit; const AWhere: TPoint; ASerial: Integer);
var
  mCommit: TAtlasBlameCommit;
  mWhere: TPoint;
begin
  mCommit := ACommit;
  mWhere := AWhere;
  TAtlasMainThread.ForceQueue(TAtlasFeature.BlameIssues,
    procedure
    begin
      if (TAtlasIdeBlameLinks.FInstance <> nil) and (TAtlasIdeBlameLinks.FInstance.FSerialOf = ASerial) then
      begin
        TAtlasGuard.Run(TAtlasFeature.BlameIssues,
          procedure
          begin
            TAtlasIdeBlameLinks.FInstance.ShowMenu(mCommit, mWhere);
          end);
      end;
    end);
end;

/// <summary>Im Hauptthread nachgereicht: Befehl ACommand für die erste Kennung von ACommit.</summary>
procedure QueueAct(const ACommit: TAtlasBlameCommit; ACommand, ASerial: Integer);
var
  mCommit: TAtlasBlameCommit;
begin
  mCommit := ACommit;
  TAtlasMainThread.ForceQueue(TAtlasFeature.BlameIssues,
    procedure
    begin
      if (TAtlasIdeBlameLinks.FInstance <> nil) and (TAtlasIdeBlameLinks.FInstance.FSerialOf = ASerial) then
      begin
        TAtlasGuard.Run(TAtlasFeature.BlameIssues,
          procedure
          begin
            TAtlasIdeBlameLinks.FInstance.Act(mCommit, ACommand, 0);
          end);
      end;
    end);
end;

/// <summary>Loslassen zum geschluckten Drücken: Ohne Drücken darf auch es nicht an den Editor; nach dem
/// Rechtsklick öffnet hier das eigene Menü.</summary>
procedure SwallowUp(AOwner: TAtlasIdeBlameLinks; const AMsg: TMsg; var AHandled: Boolean);
begin
  AOwner.FSwallowUp := 0;
  AHandled := True;
  if GetCapture = AMsg.hwnd then
  begin
    ReleaseCapture;
  end;
  if AMsg.message = WM_RBUTTONUP then
  begin
    QueueMenu(AOwner.FMenuCommit, Mouse.CursorPos, AOwner.FSerialOf);
  end;
end;

/// <summary>Strg+Klick oder Rechtsklick ohne Umschalt (Umschalt+Rechtsklick: Kontextmenü der IDE)?</summary>
function IsBlameClick(AOwner: TAtlasIdeBlameLinks; const AMsg: TMsg): Boolean;
begin
  Result := (AOwner.FHooks.BlameRules <> nil) and AOwner.FHooks.BlameRules.Catches(AMsg.message = WM_LBUTTONDOWN,
    AMsg.message = WM_RBUTTONDOWN, (AMsg.wParam and MK_CONTROL) <> 0, (AMsg.wParam and MK_SHIFT) <> 0);
end;

/// <summary>Klick auf die Randanzeige: Strg+Klick öffnet Vorschau bzw. Browser für die erste Kennung
/// (Strg+Umschalt+Klick: Browser), Rechtsklick merkt den Commit für das Menü beim Loslassen.</summary>
procedure BlameClick(AOwner: TAtlasIdeBlameLinks; const AMsg: TMsg; var AHandled: Boolean);
var
  mCommit: TAtlasBlameCommit;
  mTarget: TAtlasTrackerTarget;
  mPattern: TAtlasIssueKeyPattern;
  mCommand: Integer;
  mMarks: IAtlasLineChanges;
begin
  if not AOwner.Marks(mMarks) or not mMarks.BlameAt(AMsg.hwnd, SmallInt(LoWord(Cardinal(AMsg.lParam))),
    SmallInt(HiWord(Cardinal(AMsg.lParam))), mCommit) or not AOwner.PatternOf(mTarget, mPattern) then
  begin
    Exit;
  end;
  // Strg+Klick nur mit Kennung; ohne Kennung bleibt der Klick beim Editor.
  if (AMsg.message = WM_LBUTTONDOWN) and (Length(AOwner.MessageMatches(mPattern, mCommit)) = 0) then
  begin
    Exit;
  end;
  AHandled := True;
  mMarks.HideBlameTip;
  if AMsg.message = WM_RBUTTONDOWN then
  begin
    // Das eigene Menü ersetzt das Kontextmenü der IDE; es öffnet beim Loslassen.
    AOwner.FSwallowUp := WM_RBUTTONUP;
    AOwner.FMenuCommit := mCommit;
  end
  else
  begin
    AOwner.FSwallowUp := WM_LBUTTONUP;
    mCommand := AOwner.FHooks.BlameRules.ClickCommand((AMsg.wParam and MK_SHIFT) <> 0);
    QueueAct(mCommit, mCommand, AOwner.FSerialOf);
  end;
end;

procedure TAtlasIdeBlameLinks.AppMessage(var Msg: TMsg; var Handled: Boolean);
begin
  try
    if (FSwallowUp <> 0) and (Msg.message = FSwallowUp) then
    begin
      SwallowUp(Self, Msg, Handled);
    end
    else if IsBlameClick(Self, Msg) then
    begin
      BlameClick(Self, Msg, Handled);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.BlameIssues, E);
  end;
end;

function TAtlasIdeBlameLinks.Marks(out AMarks: IAtlasLineChanges): Boolean;
begin
  AMarks := nil;
  if Assigned(FHooks.LineChanges) then
  begin
    AMarks := FHooks.LineChanges();
  end;
  Result := AMarks <> nil;
end;

procedure TAtlasIdeBlameLinks.RefreshTip;
var
  mMarks: IAtlasLineChanges;
begin
  if Marks(mMarks) then
  begin
    mMarks.RefreshBlameTip;
  end;
end;

function TAtlasIdeBlameLinks.MessageMatches(const APattern: TAtlasIssueKeyPattern;
  const ACommit: TAtlasBlameCommit): TArray<TAtlasIssueKeyMatch>;
begin
  Result := FHooks.BlameRules.Keys(APattern, ACommit.Message);
end;

function TAtlasIdeBlameLinks.LineHooks: TAtlasBlameHooks;
var
  mSerial: Integer;
  mRules: IAtlasBlameRules;
begin
  mSerial := FSerialOf;
  mRules := FHooks.BlameRules;
  Result := Default(TAtlasBlameHooks);
  Result.Wanted :=
    function: Boolean
    var
      mTarget: TAtlasTrackerTarget;
      mPattern: TAtlasIssueKeyPattern;
    begin
      Result := (FInstance <> nil) and (FInstance.FSerialOf = mSerial) and FInstance.PatternOf(mTarget, mPattern);
    end;
  Result.Messages :=
    function(const AVcs: IAtlasVersionControl; const AFileName: string;
      const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>
    begin
      Result := nil;
      if mRules <> nil then
      begin
        Result := LoadMessages(mRules, AVcs, AFileName, ALines);
      end;
    end;
  Result.Suffix :=
    function(AMessage: string): string
    var
      mTarget: TAtlasTrackerTarget;
      mPattern: TAtlasIssueKeyPattern;
    begin
      Result := '';
      if (FInstance <> nil) and (FInstance.FSerialOf = mSerial) and FInstance.PatternOf(mTarget, mPattern) then
      begin
        Result := mRules.CaptionSuffix(mRules.Keys(mPattern, AMessage));
      end;
    end;
  Result.Describe :=
    function(const ACommit: TAtlasBlameCommit; var AText: string; out ALinks: TArray<string>): Boolean
    begin
      ALinks := nil;
      Result := (FInstance <> nil) and (FInstance.FSerialOf = mSerial) and FInstance.Describe(ACommit, AText, ALinks);
    end;
  Result.Link :=
    procedure(const ACommit: TAtlasBlameCommit; AIndex: Integer)
    begin
      if (FInstance <> nil) and (FInstance.FSerialOf = mSerial) then
      begin
        TAtlasGuard.Run(TAtlasFeature.BlameIssues,
          procedure
          begin
            FInstance.Link(ACommit, AIndex);
          end);
      end;
    end;
end;

procedure TAtlasIdeBlameLinks.ShowScope;
begin
  FScope.Show;
end;

class function TAtlasIdeBlameLinks.Enabled: Boolean;
begin
  Result := TAtlasIdeBlameScope.Enabled;
end;

end.
