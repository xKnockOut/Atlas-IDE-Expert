/// <summary>„Issues zu dieser Methode“: Issues aus den Commits der Methode am Cursor im Ergebnisfenster.</summary>
/// <remarks>
/// „Issues zu dieser Methode“ (#1275): listet im Ergebnisfenster alle Issues,
/// deren Commits die Methode am Cursor (außerhalb einer Methode die Unit)
/// geändert haben; Klick öffnet die Vorschau, Doppelklick zeigt den Commit.
/// - Teil der Issues in der Zeilenhistorie (Atlas.IDE.Tracker.Issues.Hosting.BlameLinks); von
///   hier kommen auch die gemeinsamen Abfragen (Schalter, Muster, Vorschau,
///   Zeilen des Puffers).
/// - Die Commits des Bereichs liest ein Hintergrundlauf (IAtlasBlameRules.Run);
///   danach fragt die Liste die Titel nach, die der Zwischenspeicher nicht
///   frisch hat.
/// Gesichert über TAtlasFeature.BlameIssues (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BlameScope;

interface

uses
  Atlas.Plugin.Results.Model,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.Blame,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkHooks;

type
  TAtlasIdeBlameScope = class
  private const
    /// <summary>Höchstens so viele Titel fragt der Befehl nach.</summary>
    cMaxLookups = 30;
  private class var
    FInstance: TAtlasIdeBlameScope;
    FSerial: Integer;
  private
    FHooks: TAtlasCodeLinksHooks;
    FSerialOf: Integer;
    // Ergebnisliste des Befehls.
    FList: Integer;
    FListTarget: TAtlasTrackerTarget;
    FListKind: TAtlasVcsKind;
    FListResult: TAtlasBlameIssueList;
    /// <summary>Issues der Historie AHistory als Liste AList unter AName zeigen, sonst das Problem melden.</summary>
    procedure ShowList(AList: Integer; const AName: string; const AHistory: TAtlasBlameHistory;
      const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern; AKind: TAtlasVcsKind);
    /// <summary>Zeile des Issues AIssue mit Einzelheiten ADetails, sofern AKnown.</summary>
    function IssueText(AIssue: Integer; AKnown: Boolean; const ADetails: TAtlasTrackerDetails): string;
    /// <summary>Einzelheiten der Zeile AId der Liste AList beim Tracker abfragen.</summary>
    procedure AskRow(const ALookups: IAtlasIssueLookups; AList, AId: Integer);
    /// <summary>Issue AId der Liste AList in der Vorschau öffnen.</summary>
    procedure IssueOpen(AList, AId: Integer);
    /// <summary>Commit des Issues AId der Liste AList zeigen.</summary>
    procedure IssueCommit(AList, AId: Integer);
    /// <summary>Issues AIssues als Liste AList mit Titel ATitle zeigen.</summary>
    procedure ShowIssues(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>);
  public
    /// <summary>AHooks wie für die Kennungen im Code (Tracker, Vorschau, Anzeigen, Browser).</summary>
    constructor Create(const AHooks: TAtlasCodeLinksHooks);
    destructor Destroy; override;
    /// <summary>Befehl für die Cursorzeile des Editors vorn.</summary>
    procedure Show;
    /// <summary>Befehl für Zeile ALine (ab 0) von AFileName.</summary>
    procedure ShowAt(const AFileName: string; ALine: Integer);
    /// <summary>issues.blameLinks an und die Funktion nicht abgeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Tracker und Muster der Kennungen; False ohne Tracker, ohne Muster oder abgeschaltet.</summary>
    class function PatternOf(const AHooks: TAtlasCodeLinksHooks; out ATarget: TAtlasTrackerTarget;
      out APattern: TAtlasIssueKeyPattern): Boolean; static;
    /// <summary>Die Kurzabfrage aus den Hooks; nil ohne.</summary>
    class function Lookups(const AHooks: TAtlasCodeLinksHooks): IAtlasIssueLookups; static;
    /// <summary>issues.preview an (Fußzeile und Strg+Klick)?</summary>
    class function PreviewActive(const AHooks: TAtlasCodeLinksHooks): Boolean; static;
    /// <summary>Zeilen und Text des Puffers vorn, wenn er AFileName zeigt.</summary>
    class function BufferLines(const AFileName: string; out ALines: TArray<string>; out AText: string): Boolean;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip,
  Atlas.Vcl.Forms.DiffView,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer;

type
  /// <summary>Alles für einen Lauf des Befehls.</summary>
  TScopeJob = record
    FileName: string;
    Name: string;
    Lines: TArray<string>;
    First: Integer;
    Last: Integer;
    Max: Integer;
    List: Integer;
    Serial: Integer;
    Vcs: IAtlasVersionControl;
    Rules: IAtlasBlameRules;
    Target: TAtlasTrackerTarget;
    Pattern: TAtlasIssueKeyPattern;
    Kind: TAtlasVcsKind;
  end;

{ TAtlasIdeBlameScope }

constructor TAtlasIdeBlameScope.Create(const AHooks: TAtlasCodeLinksHooks);
begin
  inherited Create;
  FHooks := AHooks;
  Inc(FSerial);
  FSerialOf := FSerial;
  FInstance := Self;
  if not Assigned(FHooks.IssueActions) then
  begin
    Exit;
  end;
  FHooks.IssueActions(
    procedure(AList, AId: Integer)
    begin
      if FInstance <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.BlameIssues,
          procedure
          begin
            FInstance.IssueOpen(AList, AId);
          end);
      end;
    end,
    procedure(AList, AId: Integer)
    begin
      if FInstance <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.BlameIssues,
          procedure
          begin
            FInstance.IssueCommit(AList, AId);
          end);
      end;
    end);
end;

destructor TAtlasIdeBlameScope.Destroy;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
    if Assigned(FHooks.IssueActions) then
    begin
      FHooks.IssueActions(nil, nil);
    end;
  end;
  FListResult := Default(TAtlasBlameIssueList);
  FHooks := Default(TAtlasCodeLinksHooks);
  inherited Destroy;
end;

function TAtlasIdeBlameScope.IssueText(AIssue: Integer; AKnown: Boolean; const ADetails: TAtlasTrackerDetails): string;
var
  mIssue: TAtlasBlameIssue;
begin
  mIssue := FListResult.Issues[AIssue];
  Result := TAtlasIssueTip.IssueRow(mIssue.Match.Key, AKnown, ADetails, mIssue.LastDate,
    TTimeZone.Local.ToUniversalTime(Now), Length(mIssue.Commits));
end;

procedure TAtlasIdeBlameScope.AskRow(const ALookups: IAtlasIssueLookups; AList, AId: Integer);
var
  mMatch: TAtlasIssueKeyMatch;
  mSerial: Integer;
begin
  // Eigene Routine: Jede Rückmeldung fängt ihr eigenes AId ein (nicht die Schleifenvariable).
  mMatch := FListResult.Issues[AId].Match;
  mSerial := FSerialOf;
  ALookups.Lookup(mMatch.IssueTarget(FListTarget), mMatch.IssueKey,
    procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError)
    begin
      if ASucceeded and (FInstance <> nil) and (FInstance.FSerialOf = mSerial) and (FInstance.FList = AList) and
        (AId <= High(FInstance.FListResult.Issues)) then
      begin
        if Assigned(FInstance.FHooks.SetIssueText) then
        begin
          FInstance.FHooks.SetIssueText(AList, AId, FInstance.IssueText(AId, True, ADetails));
        end;
      end;
    end);
end;

procedure TAtlasIdeBlameScope.IssueOpen(AList, AId: Integer);
var
  mMatch: TAtlasIssueKeyMatch;
begin
  if (AList <> FList) or (AId < 0) or (AId > High(FListResult.Issues)) or not Assigned(FHooks.Show) then
  begin
    Exit;
  end;
  mMatch := FListResult.Issues[AId].Match;
  FHooks.Show(mMatch.IssueTarget(FListTarget), mMatch.IssueKey);
end;

procedure TAtlasIdeBlameScope.IssueCommit(AList, AId: Integer);
var
  mCommit: TAtlasVcsLineCommit;
  mLines: TArray<string>;
begin
  if (AList <> FList) or (AId < 0) or (AId > High(FListResult.Commits)) then
  begin
    Exit;
  end;
  mCommit := FListResult.Commits[AId];
  // Nachricht, Leerzeile, dann der Unterschied des Bereichs.
  mLines := TTextLines.SplitLines(TrimRight(mCommit.Message));
  mLines := mLines + [''] + mCommit.Patch;
  TAtlasUndoDiffView.Execute(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.BlameIssuesDiffTitle,
    [FHooks.BlameRules.ShortRevision(FListKind, mCommit.Revision), FHooks.BlameRules.Subject(mCommit.Message)]),
    mLines);
end;

procedure TAtlasIdeBlameScope.ShowIssues(const ATitle: string; AList: Integer;
  const AIssues: TArray<TAtlasResultIssue>);
begin
  if Assigned(FHooks.ShowIssues) then
  begin
    FHooks.ShowIssues(ATitle, AList, AIssues);
  end;
end;

procedure TAtlasIdeBlameScope.Show;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) or (mView.Buffer.FileName = '') then
  begin
    Inc(FList);
    ShowIssues(TAtlasIssueStrings.Text(TAtlasIssueTextId.BlameIssuesNoEditor), FList, nil);
    Exit;
  end;
  ShowAt(mView.Buffer.FileName, mView.CursorPos.Line - 1);
end;

/// <summary>Puffer, Tracker, Versionsverwaltung und Bereich für AJob; Ergebnis: warum es nicht geht, '' = geht.
/// </summary>
function PrepareJob(const AHooks: TAtlasCodeLinksHooks; const AFileName: string; ALine: Integer;
  var AJob: TScopeJob): string;
var
  mText: string;
begin
  Result := '';
  AJob.FileName := AFileName;
  if not TAtlasIdeBlameScope.BufferLines(AFileName, AJob.Lines, mText) then
  begin
    Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.BlameIssuesNoEditor);
  end
  else if not TAtlasIdeBlameScope.PatternOf(AHooks, AJob.Target, AJob.Pattern) then
  begin
    Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.BlameIssuesNoTracker);
  end
  else
  begin
    AJob.Vcs := AHooks.BlameRules.Vcs(ExtractFileDir(AFileName));
    if (AJob.Vcs = nil) or (AJob.Vcs.Kind = TAtlasVcsKind.None) then
    begin
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.BlameIssuesNoVcs);
      Exit;
    end;
    AJob.Rules := AHooks.BlameRules;
    if not AJob.Rules.Scope(mText, ALine, AJob.First, AJob.Last, AJob.Name) then
    begin
      AJob.Name := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.BlameIssuesUnitName, [ExtractFileName(AFileName)]);
    end;
    AJob.Kind := AJob.Vcs.Kind;
    AJob.Max := TAtlasIssueLinksSettings.Current.IssuesBlameMaxRevisions;
  end;
end;

/// <summary>Commits des Bereichs im Hintergrund lesen und danach zeigen, solange niemand eine neue Liste
/// angefordert hat; False, wenn die Versionsverwaltung beendet ist.</summary>
function RunJob(const AJob: TScopeJob): Boolean;
var
  mJob: TScopeJob;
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
      if (TAtlasIdeBlameScope.FInstance <> nil) and (TAtlasIdeBlameScope.FInstance.FSerialOf = mJob.Serial) and
        (TAtlasIdeBlameScope.FInstance.FList = mJob.List) then
      begin
        TAtlasGuard.Run(TAtlasFeature.BlameIssues,
          procedure
          begin
            TAtlasIdeBlameScope.FInstance.ShowList(mJob.List, mJob.Name, mHistory, mJob.Target, mJob.Pattern,
              mJob.Kind);
          end);
      end;
    end);
end;

procedure TAtlasIdeBlameScope.ShowAt(const AFileName: string; ALine: Integer);
var
  mJob: TScopeJob;
  mProblem: string;
begin
  Inc(FList);
  mJob := Default(TScopeJob);
  mJob.List := FList;
  mJob.Serial := FSerialOf;
  mProblem := PrepareJob(FHooks, AFileName, ALine, mJob);
  if mProblem <> '' then
  begin
    ShowIssues(mProblem, mJob.List, nil);
    Exit;
  end;
  ShowIssues(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.BlameIssuesSearching,
    [mJob.Name]), mJob.List, nil);
  if not RunJob(mJob) then
  begin
    // Versionsverwaltung beendet (Entladen): kein Ergebnis mehr.
    ShowIssues(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.BlameIssuesFailed,
      [mJob.Name, AtlasVcsOutcomeName(TAtlasVcsOutcome.Cancelled)]), mJob.List, nil);
  end;
end;

class function TAtlasIdeBlameScope.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasIssueLinksSettings.From(mSettings).IssuesBlameLinks and
    not TAtlasGuard.Disabled(TAtlasFeature.BlameIssues);
end;

/// <summary>Warum die Liste leer bleibt (nicht eingecheckt, gescheitert); '' = Commits gelesen.</summary>
function HistoryProblem(const AName: string; const AHistory: TAtlasBlameHistory): string;
begin
  Result := '';
  case AHistory.Outcome of
    TAtlasBlameHistoryOutcome.NotCommitted:
      Result := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.BlameIssuesNotCommitted, [AName]);
    TAtlasBlameHistoryOutcome.Failed:
      Result := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.BlameIssuesFailed,
        [AName, AtlasVcsOutcomeName(AHistory.VcsOutcome)]);
    TAtlasBlameHistoryOutcome.Ok: ;
  end;
end;

/// <summary>Zeilen der Commits von Issue AIssue.</summary>
function CommitRows(const ARules: IAtlasBlameRules; const AResult: TAtlasBlameIssueList; AIssue: Integer;
  AKind: TAtlasVcsKind): TArray<TAtlasResultCommit>;
var
  mIndex, mId: Integer;
  mLine: TAtlasVcsLineCommit;
begin
  SetLength(Result, Length(AResult.Issues[AIssue].Commits));
  for mIndex := 0 to High(AResult.Issues[AIssue].Commits) do
  begin
    mId := AResult.Issues[AIssue].Commits[mIndex];
    mLine := AResult.Commits[mId];
    Result[mIndex].Id := mId;
    Result[mIndex].Text := TAtlasIssueTip.CommitRow(ARules.ShortRevision(AKind, mLine.Revision),
      mLine.Author, TTimeZone.Local.ToLocalTime(mLine.Date), ARules.Subject(mLine.Message));
  end;
end;

/// <summary>Zeilen der Issues mit dem Stand aus dem Zwischenspeicher; AKnown: Stand vorhanden.</summary>
function IssueRows(AOwner: TAtlasIdeBlameScope; const ALookups: IAtlasIssueLookups;
  out AKnown: TArray<Boolean>): TArray<TAtlasResultIssue>;
var
  mIndex: Integer;
  mMatch: TAtlasIssueKeyMatch;
  mDetails: TAtlasTrackerDetails;
begin
  SetLength(Result, Length(AOwner.FListResult.Issues));
  SetLength(AKnown, Length(AOwner.FListResult.Issues));
  for mIndex := 0 to High(AOwner.FListResult.Issues) do
  begin
    mMatch := AOwner.FListResult.Issues[mIndex].Match;
    AKnown[mIndex] := False;
    mDetails := TAtlasTrackerDetails.Empty;
    if ALookups <> nil then
    begin
      AKnown[mIndex] := ALookups.Peek(mMatch.IssueTarget(AOwner.FListTarget), mMatch.IssueKey, mDetails);
    end;
    Result[mIndex].Id := mIndex;
    Result[mIndex].Text := AOwner.IssueText(mIndex, AKnown[mIndex], mDetails);
    Result[mIndex].Commits := CommitRows(AOwner.FHooks.BlameRules, AOwner.FListResult, mIndex, AOwner.FListKind);
  end;
end;

/// <summary>Titel und Zustand nachfragen, die der Zwischenspeicher nicht (frisch) hat; die Zeile folgt der Antwort.
/// </summary>
procedure AskMissing(AOwner: TAtlasIdeBlameScope; const ALookups: IAtlasIssueLookups; AList: Integer;
  const AKnown: TArray<Boolean>);
var
  mIndex, mAsked: Integer;
  mMatch: TAtlasIssueKeyMatch;
  mDetails: TAtlasTrackerDetails;
begin
  mAsked := 0;
  for mIndex := 0 to High(AOwner.FListResult.Issues) do
  begin
    mMatch := AOwner.FListResult.Issues[mIndex].Match;
    if AKnown[mIndex] and ALookups.Peek(mMatch.IssueTarget(AOwner.FListTarget), mMatch.IssueKey, mDetails) and
      ALookups.Fresh(mDetails) then
    begin
      Continue;
    end;
    if mAsked >= TAtlasIdeBlameScope.cMaxLookups then
    begin
      Break;
    end;
    Inc(mAsked);
    AOwner.AskRow(ALookups, AList, mIndex);
  end;
end;

procedure TAtlasIdeBlameScope.ShowList(AList: Integer; const AName: string; const AHistory: TAtlasBlameHistory;
  const ATarget: TAtlasTrackerTarget; const APattern: TAtlasIssueKeyPattern; AKind: TAtlasVcsKind);
var
  mIssues: TArray<TAtlasResultIssue>;
  mLookups: IAtlasIssueLookups;
  mKnown: TArray<Boolean>;
  mProblem: string;
begin
  mProblem := HistoryProblem(AName, AHistory);
  if mProblem = '' then
  begin
    FListTarget := ATarget;
    FListKind := AKind;
    FListResult := FHooks.BlameRules.Group(APattern, AHistory.Commits);
    if Length(FListResult.Issues) = 0 then
    begin
      mProblem := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.BlameIssuesNone, [AName, Length(FListResult.Commits)]);
    end;
  end;
  if mProblem <> '' then
  begin
    ShowIssues(mProblem, AList, nil);
    Exit;
  end;
  mLookups := Lookups(FHooks);
  mIssues := IssueRows(Self, mLookups, mKnown);
  ShowIssues(TAtlasIssueTip.ScopeTitle(AName, Length(FListResult.Issues),
    Length(FListResult.Commits), FListResult.Unlinked), AList, mIssues);
  if mLookups <> nil then
  begin
    AskMissing(Self, mLookups, AList, mKnown);
  end;
end;

class function TAtlasIdeBlameScope.PatternOf(const AHooks: TAtlasCodeLinksHooks; out ATarget: TAtlasTrackerTarget;
  out APattern: TAtlasIssueKeyPattern): Boolean;
begin
  APattern := TAtlasIssueKeyPattern.Empty;
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  Result := Assigned(AHooks.Target) and (AHooks.Rules <> nil) and (AHooks.BlameRules <> nil) and Enabled and
    AHooks.Target(ATarget);
  if Result then
  begin
    APattern := AHooks.Rules.PatternFor(ATarget);
    Result := APattern.Active;
  end;
end;

class function TAtlasIdeBlameScope.Lookups(const AHooks: TAtlasCodeLinksHooks): IAtlasIssueLookups;
begin
  Result := nil;
  if Assigned(AHooks.Lookups) then
  begin
    Result := AHooks.Lookups();
  end;
end;

class function TAtlasIdeBlameScope.PreviewActive(const AHooks: TAtlasCodeLinksHooks): Boolean;
begin
  Result := Assigned(AHooks.PreviewActive) and AHooks.PreviewActive();
end;

class function TAtlasIdeBlameScope.BufferLines(const AFileName: string; out ALines: TArray<string>;
  out AText: string): Boolean;
var
  mView: IOTAEditView;
begin
  ALines := nil;
  AText := '';
  mView := TAtlasEditorBuffer.ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and TPathKeys.Same(mView.Buffer.FileName, AFileName);
  if not Result then
  begin
    Exit;
  end;
  AText := TAtlasEditorBuffer.Text(mView.Buffer);
  ALines := TTextLines.SplitLines(AText);
end;

end.
