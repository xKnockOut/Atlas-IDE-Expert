/// <summary>MCP-Werkzeug find_breaking_commit: sucht den Commit, der einen Test rot gemacht hat.</summary>
/// <remarks>
/// Host-Rolle Core: MCP-Werkzeug find_breaking_commit (#3932). Sucht den Commit, der einen Test rot gemacht hat, durch
/// Halbierung (Core.BreakingCommit.Search) über die Commits zwischen einem guten und einem schlechten Stand, in einem
/// eigenen Worktree: Der Arbeitsstand des Benutzers bleibt unberührt, der Worktree wird am Ende und nach einem Abbruch
/// entfernt. Nur Commits, die Quelltext ändern (.pas, .inc, .dpr, .dpk, .dproj, .dfm, .fmx, .res, .rc), kommen als
/// Verursacher in Frage; die übrigen werden übersprungen, ohne zu bauen. Vorab läuft der Test auf dem guten Stand;
/// ist er dort schon rot, ist die Suche nicht nachstellbar. Bauen und Testen je Stand übernimmt der Host (Probe).
/// Git über denselben Zugang wie check_ci (TCheckCiGit):
///   git rev-parse --show-toplevel                                  Wurzel
///   git describe --tags --abbrev=0 &lt;bad&gt;                           Vorgabe für good: letztes Tag
///   git log --first-parent --reverse --format=%H%x09%s &lt;good&gt;..&lt;bad&gt;   alle Commits mit Titel
///   git log --first-parent --format=%H &lt;good&gt;..&lt;bad&gt; -- &lt;Muster&gt;   Commits mit Quelltext
///   git worktree add --detach &lt;Ordner&gt; &lt;good&gt;                      eigener Worktree
///   git checkout --detach --force &lt;Commit&gt;                         Stand im Worktree
///   git worktree remove --force &lt;Ordner&gt;                           aufräumen</remarks>
unit Core.BreakingCommit;

interface

uses
  System.SysUtils,
  Core.CheckCi,
  Core.BreakingCommit.Search;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang der Suche.</summary>
  TBreakingCommitStatus = (Found, DryRun, NoCommits, NotReproducible, GoodUnbuildable, Ambiguous, StepLimit,
    Cancelled, Unavailable, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Commit mit Titel und PR-Nummer aus dem Titel (0 = keine).</summary>
  TBreakingCommitInfo = record
    Id: string;
    Title: string;
    Pr: Integer;
  end;

  /// <summary>Was die Probe je Stand bekommt: Worktree, ausgecheckter Stand, Testprojekt und Tests.</summary>
  TBreakingCommitState = record
    Worktree: string;
    Commit: string;
    Project: string;
    Tests: TArray<string>;
  end;

  /// <summary>Baut das Testprojekt im Worktree und lässt nur die gewählten Tests laufen; Skipped, wenn der Stand
  /// nicht baut. ADetail: kurzer Grund (Build-Fehler, roter Test).</summary>
  TBreakingCommitProbe = reference to function(const AState: TBreakingCommitState; out ADetail: string):
    TBreakingCommitOutcome;

  /// <summary>Was die Suche von außen braucht. Probe nil: nur dryRun möglich; Cancelled nil: kein Abbruch.</summary>
  TBreakingCommitHost = record
    Git: TCheckCiGit;
    Probe: TBreakingCommitProbe;
    Cancelled: TFunc<Boolean>;
    /// <summary>Neuer, noch nicht vorhandener Ordner für den Worktree.</summary>
    Worktree: TFunc<string>;
  end;

  TBreakingCommitRequest = record
    /// <summary>Ordner im Repository.</summary>
    Folder: string;
    Tests: TArray<string>;
    /// <summary>Guter Stand; '' = letztes Tag vor Bad.</summary>
    Good: string;
    /// <summary>Schlechter Stand; '' = HEAD.</summary>
    Bad: string;
    /// <summary>Testprojekt für die Probe; '' = Vorgabe des Hosts.</summary>
    Project: string;
    /// <summary>Höchstzahl der Halbierungsschritte; 0 = ohne Grenze.</summary>
    MaxSteps: Integer;
    /// <summary>Nur zählen und schätzen.</summary>
    DryRun: Boolean;
  end;

  /// <summary>Ein gebauter Stand mit Ergebnis.</summary>
  TBreakingCommitStep = record
    Commit: TBreakingCommitInfo;
    Outcome: TBreakingCommitOutcome;
    Detail: string;
  end;

  TBreakingCommitResult = record
    Status: TBreakingCommitStatus;
    Good: string;
    Bad: string;
    Tests: TArray<string>;
    /// <summary>Alle Commits zwischen Good und Bad.</summary>
    Total: Integer;
    /// <summary>Commits mit Quelltext, ältester zuerst.</summary>
    Candidates: TArray<TBreakingCommitInfo>;
    /// <summary>Schätzung der Bauten samt gutem Stand.</summary>
    EstimatedSteps: Integer;
    /// <summary>Letzter grüner Stand (Id = Good, wenn kein Kandidat grün war).</summary>
    LastGood: TBreakingCommitInfo;
    /// <summary>Erster roter Stand; bei Found der Verursacher.</summary>
    FirstBad: TBreakingCommitInfo;
    Steps: TArray<TBreakingCommitStep>;
    Seconds: Integer;
    Error: string;
  end;

  TBreakingCommits = class
  public
    /// <summary>Sucht nach ARequest; Fehler stehen im Ergebnis (Status Failed), nie als Ausnahme.</summary>
    class function Run(const ARequest: TBreakingCommitRequest; const AHost: TBreakingCommitHost):
      TBreakingCommitResult; static;
    /// <summary>PR-Nummer aus dem Titel: die letzte Angabe (#n); 0 ohne.</summary>
    class function PrOf(const ATitle: string): Integer; static;
    /// <summary>Bericht als Text in der aktuellen Sprache.</summary>
    class function Text(const AResult: TBreakingCommitResult): string; static;
    /// <summary>Bericht als JSON mit denselben Angaben.</summary>
    class function Json(const AResult: TBreakingCommitResult): string; static;
  end;

implementation

uses
  Atlas.Text.Json,
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
  System.JSON,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TBreakingCommitText = (Culprit, DryRun, NoCommits, NotReproducible, GoodUnbuildable, Ambiguous, StepLimit,
    Cancelled, Unavailable, NoRepository, NoTag, GitFailed, Steps, Green, Red, Skipped);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TBreakingCommitText] of TAtlasText = (
    (De: 'Verursacher: %s „%s“%s'; En: 'Culprit: %s "%s"%s'),
    (De: 'Probelauf: %d Commits zwischen %s und %s, davon %d mit Quelltext; etwa %d Bauten mit Testlauf (samt ' +
    'gutem Stand).';
    En: 'Dry run: %d commits between %s and %s, %d of them with source code; about %d builds with a test run ' +
    '(including the good state).'),
    (De: 'Zwischen %s und %s liegt kein Commit, der Quelltext ändert (%d Commits ohne Quelltext).';
    En: 'Between %s and %s there is no commit that changes source code (%d commits without source code).'),
    (De: 'Nicht nachstellbar: Der Test ist auch auf %s rot. Älteren guten Stand wählen.';
    En: 'Not reproducible: the test is red on %s as well. Choose an older good state.'),
    (De: 'Der gute Stand %s lässt sich nicht bauen. Anderen guten Stand wählen.';
    En: 'The good state %s does not build. Choose another good state.'),
    (De: 'Nicht eindeutig: Der Verursacher liegt nach %s bis einschließlich %s; die Stände dazwischen ließen sich ' +
    'nicht bauen.';
    En: 'Not unique: the culprit lies after %s up to and including %s; the states in between did not build.'),
    (De: 'Nach %d Schritten angehalten (maxSteps): Der Verursacher liegt nach %s bis einschließlich %s.';
    En: 'Stopped after %d steps (maxSteps): the culprit lies after %s up to and including %s.'),
    (De: 'Abgebrochen: Der Verursacher liegt nach %s bis einschließlich %s.';
    En: 'Cancelled: the culprit lies after %s up to and including %s.'),
    (De: 'Bauen und Testen je Stand ist hier nicht verfügbar. Mit dryRun: true zählt das Werkzeug die %d Commits ' +
    'zwischen %s und %s (%d mit Quelltext, etwa %d Bauten).';
    En: 'Building and testing per state is not available here. With dryRun: true the tool counts the %d commits ' +
    'between %s and %s (%d with source code, about %d builds).'),
    (De: 'Kein Git-Repository: %s'; En: 'Not a Git repository: %s'),
    (De: 'Kein Tag vor %s gefunden; good angeben.'; En: 'No tag found before %s; pass good.'),
    (De: 'git %s gescheitert: %s'; En: 'git %s failed: %s'),
    (De: 'Schritte: %d von %d Commits gebaut · %d s · %d übersprungen (ohne Quelltext)';
    En: 'Steps: %d of %d commits built · %d s · %d skipped (without source code)'),
    (De: 'grün'; En: 'green'),
    (De: 'rot'; En: 'red'),
    (De: 'übersprungen'; En: 'skipped'));

  /// <summary>Dateimuster des Quelltexts: Nur Commits, die eine solche Datei ändern, kommen als Verursacher in Frage.
  /// </summary>
  cSourcePatterns: array[0..8] of string = ('*.pas', '*.inc', '*.dpr', '*.dpk', '*.dproj', '*.dfm', '*.fmx', '*.res',
    '*.rc');
  cStatusNames: array[TBreakingCommitStatus] of string = ('found', 'dryRun', 'noCommits', 'notReproducible',
    'goodUnbuildable', 'ambiguous', 'stepLimit', 'cancelled', 'unavailable', 'failed');
  cOutcomeNames: array[TBreakingCommitOutcome] of string = ('good', 'bad', 'skipped');
  cOutcomeTexts: array[TBreakingCommitOutcome] of TBreakingCommitText = (TBreakingCommitText.Green,
    TBreakingCommitText.Red, TBreakingCommitText.Skipped);
  cBisectStatus: array[TBisectEnd] of TBreakingCommitStatus = (TBreakingCommitStatus.Found,
    TBreakingCommitStatus.Ambiguous, TBreakingCommitStatus.StepLimit, TBreakingCommitStatus.Cancelled);
  cShortId = 7;

type
  /// <summary>Ein Lauf von find_breaking_commit mit Zwischenständen.</summary>
  TBreakingCommitRun = class
  private
    FRequest: TBreakingCommitRequest;
    FHost: TBreakingCommitHost;
    FRoot: string;
    FWorktree: string;
    FResult: TBreakingCommitResult;
    /// <summary>git in AFolder; bei einem Fehler Status Failed mit Grund.</summary>
    function Git(const AFolder: string; const AArgs: TArray<string>; out AOutput: string): Boolean;
    function ResolveRefs: Boolean;
    function LoadCommits: Boolean;
    function Touching(const ARange: string; ASet: TDictionary<string, Boolean>): Boolean;
    function Probe(const ACommit: TBreakingCommitInfo; ACheckout: Boolean): TBreakingCommitOutcome;
    procedure Bisect;
    procedure Search;
  public
    constructor Create(const ARequest: TBreakingCommitRequest; const AHost: TBreakingCommitHost);
    function Execute: TBreakingCommitResult;
  end;

constructor TBreakingCommitRun.Create(const ARequest: TBreakingCommitRequest; const AHost: TBreakingCommitHost);
begin
  inherited Create;
  FRequest := ARequest;
  FHost := AHost;
  FResult := Default(TBreakingCommitResult);
  FResult.Tests := ARequest.Tests;
  FResult.Good := Trim(ARequest.Good);
  FResult.Bad := Trim(ARequest.Bad);
  if FResult.Bad = '' then
  begin
    FResult.Bad := 'HEAD';
  end;
end;

function TBreakingCommitRun.Git(const AFolder: string; const AArgs: TArray<string>; out AOutput: string): Boolean;
begin
  Result := FHost.Git(AFolder, AArgs, AOutput);
  if not Result then
  begin
    FResult.Status := TBreakingCommitStatus.Failed;
    FResult.Error := cTexts[TBreakingCommitText.GitFailed].Fmt([string.Join(' ', AArgs), Trim(AOutput)]);
  end;
end;

function TBreakingCommitRun.ResolveRefs: Boolean;
var
  mOutput: string;
begin
  if not FHost.Git(FRequest.Folder, ['rev-parse', '--show-toplevel'], FRoot) then
  begin
    FResult.Status := TBreakingCommitStatus.Failed;
    FResult.Error := cTexts[TBreakingCommitText.NoRepository].Fmt([FRequest.Folder]);
    Exit(False);
  end;
  FRoot := Trim(FRoot);
  Result := FResult.Good <> '';
  if not Result then
  begin
    Result := FHost.Git(FRoot, ['describe', '--tags', '--abbrev=0', FResult.Bad], mOutput) and (Trim(mOutput) <> '');
    FResult.Good := Trim(mOutput);
    if not Result then
    begin
      FResult.Status := TBreakingCommitStatus.Failed;
      FResult.Error := cTexts[TBreakingCommitText.NoTag].Fmt([FResult.Bad]);
    end;
  end;
end;

function TBreakingCommitRun.Touching(const ARange: string; ASet: TDictionary<string, Boolean>): Boolean;
var
  mArgs: TArray<string>;
  mOutput, mLine: string;
begin
  mArgs := ['log', '--first-parent', '--format=%H', ARange, '--'];
  for mLine in cSourcePatterns do
  begin
    mArgs := mArgs + [mLine];
  end;
  Result := Git(FRoot, mArgs, mOutput);
  for mLine in TTextLines.SplitLines(mOutput) do
  begin
    if Trim(mLine) <> '' then
    begin
      ASet.AddOrSetValue(Trim(mLine), True);
    end;
  end;
end;

function TBreakingCommitRun.LoadCommits: Boolean;
var
  mOutput, mLine, mRange: string;
  mTouching: TDictionary<string, Boolean>;
  mCommit: TBreakingCommitInfo;
  mTab: Integer;
begin
  mRange := FResult.Good + '..' + FResult.Bad;
  if not Git(FRoot, ['log', '--first-parent', '--reverse', '--format=%H%x09%s', mRange], mOutput) then
  begin
    Exit(False);
  end;
  mTouching := TDictionary<string, Boolean>.Create;
  try
    Result := Touching(mRange, mTouching);
    for mLine in TTextLines.SplitLines(mOutput) do
    begin
      mTab := Pos(#9, mLine);
      if mTab = 0 then
      begin
        Continue;
      end;
      Inc(FResult.Total);
      mCommit.Id := Trim(Copy(mLine, 1, mTab - 1));
      mCommit.Title := Trim(Copy(mLine, mTab + 1, MaxInt));
      mCommit.Pr := TBreakingCommits.PrOf(mCommit.Title);
      if mTouching.ContainsKey(mCommit.Id) then
      begin
        FResult.Candidates := FResult.Candidates + [mCommit];
      end;
    end;
  finally
    mTouching.Free;
  end;
end;

function TBreakingCommitRun.Probe(const ACommit: TBreakingCommitInfo; ACheckout: Boolean): TBreakingCommitOutcome;
var
  mStep: TBreakingCommitStep;
  mState: TBreakingCommitState;
begin
  mStep := Default(TBreakingCommitStep);
  mStep.Commit := ACommit;
  if ACheckout and not FHost.Git(FWorktree, ['checkout', '--detach', '--force', ACommit.Id], mStep.Detail) then
  begin
    mStep.Outcome := TBreakingCommitOutcome.Skipped;
    mStep.Detail := Trim(mStep.Detail);
  end
  else
  begin
    mState.Worktree := FWorktree;
    mState.Commit := ACommit.Id;
    mState.Project := FRequest.Project;
    mState.Tests := FRequest.Tests;
    mStep.Outcome := FHost.Probe(mState, mStep.Detail);
  end;
  FResult.Steps := FResult.Steps + [mStep];
  Result := mStep.Outcome;
end;

procedure TBreakingCommitRun.Bisect;
var
  mBisect: TBisectResult;
begin
  mBisect := TBreakingCommitBisect.Run(Length(FResult.Candidates), FRequest.MaxSteps,
    function(AIndex: Integer): TBreakingCommitOutcome
    begin
      Result := Probe(FResult.Candidates[AIndex], True);
    end, FHost.Cancelled);
  FResult.Status := cBisectStatus[mBisect.EndKind];
  if mBisect.LastGood >= 0 then
  begin
    FResult.LastGood := FResult.Candidates[mBisect.LastGood];
  end;
  FResult.FirstBad := FResult.Candidates[mBisect.FirstBad];
end;

procedure TBreakingCommitRun.Search;
var
  mOutput: string;
begin
  FWorktree := FHost.Worktree();
  if not Git(FRoot, ['worktree', 'add', '--detach', FWorktree, FResult.Good], mOutput) then
  begin
    Exit;
  end;
  try
    // Der Worktree steht schon auf dem guten Stand.
    case Probe(FResult.LastGood, False) of
      TBreakingCommitOutcome.Good:
        Bisect;
      TBreakingCommitOutcome.Bad:
        FResult.Status := TBreakingCommitStatus.NotReproducible;
      TBreakingCommitOutcome.Skipped:
        FResult.Status := TBreakingCommitStatus.GoodUnbuildable;
    end;
  finally
    FHost.Git(FRoot, ['worktree', 'remove', '--force', FWorktree], mOutput);
  end;
end;

function TBreakingCommitRun.Execute: TBreakingCommitResult;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  if ResolveRefs and LoadCommits then
  begin
    FResult.LastGood.Id := FResult.Good;
    FResult.EstimatedSteps := TBreakingCommitBisect.EstimatedSteps(Length(FResult.Candidates)) + 1;
    if FResult.Candidates = nil then
    begin
      FResult.Status := TBreakingCommitStatus.NoCommits;
    end
    else if FRequest.DryRun then
    begin
      FResult.Status := TBreakingCommitStatus.DryRun;
    end
    else if not Assigned(FHost.Probe) then
    begin
      FResult.Status := TBreakingCommitStatus.Unavailable;
    end
    else
    begin
      Search;
    end;
  end;
  FResult.Seconds := mWatch.ElapsedMilliseconds div 1000;
  Result := FResult;
end;

{ TBreakingCommits }

class function TBreakingCommits.Run(const ARequest: TBreakingCommitRequest; const AHost: TBreakingCommitHost):
  TBreakingCommitResult;
var
  mRun: TBreakingCommitRun;
begin
  mRun := TBreakingCommitRun.Create(ARequest, AHost);
  try
    Result := mRun.Execute;
  finally
    mRun.Free;
  end;
end;

class function TBreakingCommits.PrOf(const ATitle: string): Integer;
var
  mAt, mEnd: Integer;
begin
  Result := 0;
  mAt := ATitle.LastIndexOf('(#');
  if mAt < 0 then
  begin
    Exit;
  end;
  mEnd := ATitle.IndexOf(')', mAt);
  if mEnd > mAt + 2 then
  begin
    Result := StrToIntDef(ATitle.Substring(mAt + 2, mEnd - mAt - 2), 0);
  end;
end;

/// <summary>Commit kurz: die ersten sieben Zeichen.</summary>
function ShortId(const ACommit: TBreakingCommitInfo): string;
begin
  Result := Copy(ACommit.Id, 1, cShortId);
end;

/// <summary>Bereich, in dem der Verursacher liegt: nach LastGood bis FirstBad.</summary>
function RangeText(AText: TBreakingCommitText; const AResult: TBreakingCommitResult): string;
begin
  Result := cTexts[AText].Fmt([ShortId(AResult.LastGood), ShortId(AResult.FirstBad)]);
end;

/// <summary>Erste Zeile des Berichts je Ausgang.</summary>
function HeadLine(const AResult: TBreakingCommitResult): string;
var
  mCount: Integer;
begin
  Result := '';
  mCount := Length(AResult.Candidates);
  case AResult.Status of
    TBreakingCommitStatus.Found:
      Result := cTexts[TBreakingCommitText.Culprit].Fmt([ShortId(AResult.FirstBad), AResult.FirstBad.Title,
        IfThen(AResult.FirstBad.Pr > 0, Format(' (PR #%d)', [AResult.FirstBad.Pr]), '')]);
    TBreakingCommitStatus.DryRun:
      Result := cTexts[TBreakingCommitText.DryRun].Fmt([AResult.Total, AResult.Good, AResult.Bad, mCount,
        AResult.EstimatedSteps]);
    TBreakingCommitStatus.NoCommits:
      Result := cTexts[TBreakingCommitText.NoCommits].Fmt([AResult.Good, AResult.Bad, AResult.Total]);
    TBreakingCommitStatus.NotReproducible:
      Result := cTexts[TBreakingCommitText.NotReproducible].Fmt([AResult.Good]);
    TBreakingCommitStatus.GoodUnbuildable:
      Result := cTexts[TBreakingCommitText.GoodUnbuildable].Fmt([AResult.Good]);
    TBreakingCommitStatus.Ambiguous:
      Result := RangeText(TBreakingCommitText.Ambiguous, AResult);
    TBreakingCommitStatus.StepLimit:
      Result := cTexts[TBreakingCommitText.StepLimit].Fmt([Length(AResult.Steps) - 1, ShortId(AResult.LastGood),
        ShortId(AResult.FirstBad)]);
    TBreakingCommitStatus.Cancelled:
      Result := RangeText(TBreakingCommitText.Cancelled, AResult);
    TBreakingCommitStatus.Unavailable:
      Result := cTexts[TBreakingCommitText.Unavailable].Fmt([AResult.Total, AResult.Good, AResult.Bad, mCount,
        AResult.EstimatedSteps]);
    TBreakingCommitStatus.Failed:
      Result := AResult.Error;
  end;
end;

/// <summary>Zeilen der gebauten Stände mit Ergebnis.</summary>
procedure AddSteps(ALines: TStrings; const AResult: TBreakingCommitResult);
var
  mIndex: Integer;
  mStep: TBreakingCommitStep;
  mLine: string;
begin
  if AResult.Steps = nil then
  begin
    Exit;
  end;
  ALines.Add(cTexts[TBreakingCommitText.Steps].Fmt([Length(AResult.Steps), AResult.Total, AResult.Seconds,
    AResult.Total - Length(AResult.Candidates)]));
  for mIndex := 0 to High(AResult.Steps) do
  begin
    mStep := AResult.Steps[mIndex];
    mLine := Format('  %d  %s  %s  %s', [mIndex + 1, ShortId(mStep.Commit), mStep.Commit.Title,
      cTexts[cOutcomeTexts[mStep.Outcome]].Text]);
    if mStep.Detail <> '' then
    begin
      mLine := mLine + ' – ' + TTextLines.ShortLine(mStep.Detail, 120);
    end;
    ALines.Add(mLine.TrimRight);
  end;
end;

class function TBreakingCommits.Text(const AResult: TBreakingCommitResult): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(HeadLine(AResult));
    AddSteps(mLines, AResult);
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
  end;
end;

/// <summary>Commit als JSON-Objekt unter AName.</summary>
procedure AddCommit(AObject: TJSONObject; const AName: string; const ACommit: TBreakingCommitInfo);
var
  mItem: TJSONObject;
begin
  mItem := TJSONObject.Create;
  AObject.AddPair(AName, mItem);
  TJsonBuild.AddText(mItem, 'commit', ACommit.Id);
  TJsonBuild.AddText(mItem, 'title', ACommit.Title);
  TJsonBuild.AddNumber(mItem, 'pr', ACommit.Pr);
end;

/// <summary>Gebaute Stände als JSON-Liste.</summary>
procedure AddStepsJson(ARoot: TJSONObject; const AResult: TBreakingCommitResult);
var
  mSteps: TJSONArray;
  mItem: TJSONObject;
  mStep: TBreakingCommitStep;
begin
  mSteps := TJSONArray.Create;
  ARoot.AddPair('steps', mSteps);
  for mStep in AResult.Steps do
  begin
    mItem := TJSONObject.Create;
    mSteps.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'commit', mStep.Commit.Id);
    TJsonBuild.AddText(mItem, 'title', mStep.Commit.Title);
    TJsonBuild.AddNumber(mItem, 'pr', mStep.Commit.Pr);
    TJsonBuild.AddText(mItem, 'outcome', cOutcomeNames[mStep.Outcome]);
    TJsonBuild.AddText(mItem, 'detail', mStep.Detail);
  end;
end;

class function TBreakingCommits.Json(const AResult: TBreakingCommitResult): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    TJsonBuild.AddText(mRoot, 'status', cStatusNames[AResult.Status]);
    TJsonBuild.AddText(mRoot, 'good', AResult.Good);
    TJsonBuild.AddText(mRoot, 'bad', AResult.Bad);
    mRoot.AddPair('tests', TJsonBuild.Strings(AResult.Tests));
    TJsonBuild.AddNumber(mRoot, 'commits', AResult.Total);
    TJsonBuild.AddNumber(mRoot, 'candidates', Length(AResult.Candidates));
    TJsonBuild.AddNumber(mRoot, 'estimatedSteps', AResult.EstimatedSteps);
    if AResult.Status = TBreakingCommitStatus.Found then
    begin
      AddCommit(mRoot, 'culprit', AResult.FirstBad);
    end
    else if AResult.Status in [TBreakingCommitStatus.Ambiguous, TBreakingCommitStatus.StepLimit,
      TBreakingCommitStatus.Cancelled] then
    begin
      AddCommit(mRoot, 'lastGood', AResult.LastGood);
      AddCommit(mRoot, 'firstBad', AResult.FirstBad);
    end;
    AddStepsJson(mRoot, AResult);
    TJsonBuild.AddNumber(mRoot, 'seconds', AResult.Seconds);
    TJsonBuild.AddText(mRoot, 'message', HeadLine(AResult));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.BreakingCommit', cTexts);

end.
