/// <summary>MCP-Werkzeug find_breaking_commit: sucht den Commit, der einen Test rot gemacht hat.</summary>
/// <remarks>
/// Host-Rolle Core: MCP-Werkzeug find_breaking_commit (#3932). Sucht den Commit, der einen Test rot gemacht hat, durch
/// Halbierung (Core.BreakingCommit.Search) über die Commits zwischen einem guten und einem schlechten Stand, in einem
/// eigenen Worktree: Der Arbeitsstand des Benutzers bleibt unberührt, der Worktree wird am Ende und nach einem Abbruch
/// entfernt. Nur Commits, die Quelltext ändern (.pas, .inc, .dpr, .dpk, .dproj, .dfm, .fmx, .res, .rc), kommen als
/// Verursacher in Frage; die übrigen werden übersprungen, ohne zu bauen. Vorab läuft der Test auf dem guten Stand;
/// ist er dort schon rot, ist die Suche nicht nachstellbar. Dann läuft er auf dem schlechten Stand, zweimal: Ist er
/// dort grün, kommt das Rot aus nicht eingecheckten Änderungen oder der Umgebung, und jeder genannte Commit wäre
/// falsch; geht er verschieden aus, flackert er. Liegen zwischen dem letzten grünen Stand und dem gefundenen Commit
/// übersprungene Commits (Testdaten, Skripte), prüft ein weiterer Lauf den letzten davon; ist er rot, geht die
/// Halbierung unter ihnen weiter. Bauen und Testen je Stand übernimmt der Host (Probe).
/// Liegt der gute Stand nicht auf der Linie der ersten Eltern von bad (Tag auf einem Hotfix-Branch), dient der Abzweig
/// als guter Stand: Sonst enthielte der Bereich ältere Commits ohne die Korrektur des Branches.
/// Git über den gemeinsamen Zugang (TGitCall):
///   git rev-parse --show-toplevel                                  Wurzel (TTemporaryWorktree.RootOf)
///   git describe --tags --abbrev=0 &lt;bad&gt;                           Vorgabe für good: letztes Tag
///   git describe --tags --exact-match &lt;bad&gt;                         liegt es auf bad selbst, zählt das davor
///   git rev-parse --verify &lt;good&gt;^{commit}                       Commit des guten Stands
///   git log --first-parent --reverse --format=%H%x09%P%x09%s &lt;good&gt;..&lt;bad&gt;   alle Commits, Eltern, Titel
///   git log --first-parent --format=%H &lt;good&gt;..&lt;bad&gt; -- &lt;Muster&gt;   Commits mit Quelltext
/// Anlegen, Wechseln und Entfernen des Worktrees: Core.TemporaryWorktree.</remarks>
unit Core.BreakingCommit;

interface

uses
  System.SysUtils,
  Core.BreakingCommit.Search,
  Core.GitCall;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang der Suche.</summary>
  TBreakingCommitStatus = (Found, DryRun, NoCommits, NotReproducible, GoodUnbuildable, BadNotRed, BadUnbuildable,
    Flaky, Ambiguous, StepLimit, Cancelled, Unavailable, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Commit mit Titel und PR-Nummer aus dem Titel (0 = keine).</summary>
  TBreakingCommitInfo = record
    /// <summary>Hash des Commits.</summary>
    Id: string;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Title: string;
    /// <summary>Nummer des Pull Requests; 0 ohne.</summary>
    Pr: Integer;
  end;

  /// <summary>Was die Probe je Stand bekommt: Worktree, ausgecheckter Stand, Testprojekt und Tests.</summary>
  TBreakingCommitState = record
    /// <summary>Wurzel des Repositorys, aus dem der Worktree stammt.</summary>
    Root: string;
    /// <summary>Ordner des Worktrees.</summary>
    Worktree: string;
    /// <summary>Darin ausgecheckter Stand.</summary>
    Commit: string;
    /// <summary>Testprojekt; leer = Vorgabe des Hosts.</summary>
    Project: string;
    /// <summary>Auszuführende Tests.</summary>
    Tests: TArray<string>;
  end;

  /// <summary>Baut das Testprojekt im Worktree und lässt nur die gewählten Tests laufen; Skipped, wenn der Stand
  /// nicht baut. ADetail: kurzer Grund (Build-Fehler, roter Test).</summary>
  TBreakingCommitProbe = reference to function(const AState: TBreakingCommitState; out ADetail: string):
    TBreakingCommitOutcome;

  /// <summary>Ein Symbol, das der Verursacher geändert hat und das im Aufrufpfad der Tests liegt.</summary>
  TBreakingCommitSymbol = record
    /// <summary>Name mit Typ, etwa TAnker.Aufloesen.</summary>
    Name: string;
    /// <summary>Pfad relativ zur Wurzel des Repositorys.</summary>
    FileName: string;
    /// <summary>Zeile (1-basiert) im jetzigen Stand.</summary>
    Line: Integer;
  end;

  /// <summary>Symbole, die ACommit im Repository ARoot geändert hat und die ATests erreichen.</summary>
  TBreakingCommitSymbols = reference to function(const ARoot, ACommit: string; const ATests: TArray<string>):
    TArray<TBreakingCommitSymbol>;

  /// <summary>Was die Suche von außen braucht. Probe nil: nur dryRun möglich; Cancelled nil: kein Abbruch; Symbols
  /// nil: ohne geänderte Symbole.</summary>
  TBreakingCommitHost = record
    /// <summary>Zugang zu Git.</summary>
    Git: TGitCall;
    /// <summary>Bau und Testlauf je Stand.</summary>
    Probe: TBreakingCommitProbe;
    /// <summary>Abbruchwunsch.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Beginn eines Baus: seine Nummer ab 1 und die geschätzte Zahl der Bauten; nil = niemand hört zu.
    /// </summary>
    Progress: TProc<Integer, Integer>;
    /// <summary>Geänderte Symbole im Aufrufpfad der Tests.</summary>
    Symbols: TBreakingCommitSymbols;
    /// <summary>Neuer, noch nicht vorhandener Ordner für den Worktree.</summary>
    Worktree: TFunc<string>;
  end;

  /// <summary>Auftrag an die Suche.</summary>
  TBreakingCommitRequest = record
    /// <summary>Ordner im Repository.</summary>
    Folder: string;
    /// <summary>Tests, deren Verursacher gesucht wird.</summary>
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
    /// <summary>Dauer eines Schritts (Bau und Testlauf) für die Schätzung; 0 = unbekannt.</summary>
    StepSeconds: Integer;
  end;

  /// <summary>Ein gebauter Stand mit Ergebnis.</summary>
  TBreakingCommitStep = record
    /// <summary>Der gebaute Stand.</summary>
    Commit: TBreakingCommitInfo;
    /// <summary>Ergebnis des Testlaufs.</summary>
    Outcome: TBreakingCommitOutcome;
    /// <summary>Kurzer Grund (Fehler beim Bauen, roter Test); sonst leer.</summary>
    Detail: string;
    /// <summary>Dauer von Auschecken, Bau und Testlauf.</summary>
    Seconds: Integer;
  end;

  /// <summary>Ergebnis der Suche.</summary>
  TBreakingCommitResult = record
    /// <summary>Wie die Suche endete.</summary>
    Status: TBreakingCommitStatus;
    /// <summary>Benutzter guter Stand.</summary>
    Good: string;
    /// <summary>Benutzter schlechter Stand.</summary>
    Bad: string;
    /// <summary>Gesuchte Tests.</summary>
    Tests: TArray<string>;
    /// <summary>Alle Commits zwischen Good und Bad.</summary>
    Total: Integer;
    /// <summary>Commits mit Quelltext, ältester zuerst.</summary>
    Candidates: TArray<TBreakingCommitInfo>;
    /// <summary>Schätzung der Bauten samt gutem und schlechtem Stand.</summary>
    EstimatedSteps: Integer;
    /// <summary>Geschätzte Dauer der Suche; 0 = unbekannt.</summary>
    EstimatedSeconds: Integer;
    /// <summary>Good liegt nicht auf der Linie von Bad: dieser Abzweig dient als guter Stand; sonst ''.</summary>
    Fork: string;
    /// <summary>Letzter grüner Stand (Id = Good bzw. Fork, wenn kein Kandidat grün war).</summary>
    LastGood: TBreakingCommitInfo;
    /// <summary>Erster roter Stand; bei Found der Verursacher.</summary>
    FirstBad: TBreakingCommitInfo;
    /// <summary>Gebaute Stände der Reihe nach.</summary>
    Steps: TArray<TBreakingCommitStep>;
    /// <summary>Bei Found: vom Verursacher geänderte Symbole im Aufrufpfad der Tests.</summary>
    Symbols: TArray<TBreakingCommitSymbol>;
    /// <summary>Grund, aus dem Symbols fehlt; '' ohne Fehler.</summary>
    SymbolsError: string;
    /// <summary>Dauer der Suche.</summary>
    Seconds: Integer;
    /// <summary>Grund bei Unavailable und Failed.</summary>
    Error: string;
  end;

  /// <summary>Sucht den Commit, der Tests rot gemacht hat, und berichtet darüber.</summary>
  TBreakingCommits = class
  public
    /// <summary>Sucht nach ARequest; Fehler stehen im Ergebnis (Status Failed), nie als Ausnahme.</summary>
    class function Run(const ARequest: TBreakingCommitRequest; const AHost: TBreakingCommitHost):
      TBreakingCommitResult; static;
    /// <summary>PR-Nummer aus dem Titel wie in der Zeilenhistorie (TCommitLinks): Merge-Commit von GitHub, „(#n)“ am
    /// Ende eines Squash-Merges, Azure DevOps und Bitbucket; 0 ohne.</summary>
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
  System.Math,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.History.CommitLinks,
  Atlas.Common.Localization.Texts,
  Core.SearchDuration,
  Core.TemporaryWorktree;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte des Berichts.</summary>
  TBreakingCommitText = (Culprit, DryRun, NoCommits, NotReproducible, GoodUnbuildable, BadNotRed, BadUnbuildable,
    Flaky, Ambiguous, StepLimit, Cancelled, Unavailable, NoRepository, NoTag, GitFailed, Steps, Green, Red, Skipped,
    Duration, Symbols, SymbolsError, InvalidRef, Fork);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte des Berichts.</summary>
  cTexts: array[TBreakingCommitText] of TAtlasText = (
    (De: 'Verursacher: %s „%s“%s'; En: 'Culprit: %s "%s"%s'),
    (De: 'Probelauf: %d Commits zwischen %s und %s, davon %d mit Quelltext; etwa %d Bauten mit Testlauf (samt ' +
    'gutem und schlechtem Stand).';
    En: 'Dry run: %d commits between %s and %s, %d of them with source code; about %d builds with a test run ' +
    '(including the good and the bad state).'),
    (De: 'Zwischen %s und %s liegt kein Commit, der Quelltext ändert (%d Commits ohne Quelltext).';
    En: 'Between %s and %s there is no commit that changes source code (%d commits without source code).'),
    (De: 'Nicht nachstellbar: Der Test ist auch auf %s rot. Älteren guten Stand wählen.';
    En: 'Not reproducible: the test is red on %s as well. Choose an older good state.'),
    (De: 'Der gute Stand %s lässt sich nicht bauen und testen. Anderen guten Stand wählen.';
    En: 'The good state %s cannot be built and tested. Choose another good state.'),
    (De: 'Auf %s ist der Test grün. Das Rot kommt aus nicht eingecheckten Änderungen oder aus der Umgebung. ' +
    'Unter den Änderungen sucht find_breaking_change, in der IDE „Ursache unter meinen Änderungen suchen“.';
    En: 'The test is green on %s. The red comes from uncommitted changes or from the environment. ' +
    'find_breaking_change searches the changes, in the IDE "Find the cause among my changes".'),
    (De: 'Der schlechte Stand %s lässt sich nicht bauen und testen. Anderen schlechten Stand wählen.';
    En: 'The bad state %s cannot be built and tested. Choose another bad state.'),
    (De: 'Der Test flackert: Zwei Läufe auf %s gingen verschieden aus. Zuerst das Flackern beheben.';
    En: 'The test is flaky: two runs on %s ended differently. Fix the flakiness first.'),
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
    (De: 'Schritte: %d Stände gebaut (%d Commits im Bereich) · %s · %d ohne Quelltext übersprungen';
    En: 'Steps: %d states built (%d commits in the range) · %s · %d skipped without source code'),
    (De: 'grün'; En: 'green'),
    (De: 'rot'; En: 'red'),
    (De: 'übersprungen'; En: 'skipped'),
    (De: 'Geschätzte Dauer: %s (nach dem letzten Bau des Testprojekts).';
    En: 'Estimated duration: %s (based on the last build of the test project).'),
    (De: 'Im Pfad des Tests geändert: %s'; En: 'Changed in the path of the test: %s'),
    (De: 'Die geänderten Symbole ließen sich nicht ermitteln: %s';
    En: 'The changed symbols could not be determined: %s'),
    (De: 'Kein Stand: %s'; En: 'Not a state: %s'),
    (De: '%s liegt nicht auf der Linie von %s; als guter Stand diente der Abzweig %s.';
    En: '%s is not on the line of %s; the fork point %s served as the good state.'));

  /// <summary>Dateimuster des Quelltexts: Nur Commits, die eine solche Datei ändern, kommen als Verursacher in Frage.
  /// </summary>
  cSourcePatterns: array[0..8] of string = ('*.pas', '*.inc', '*.dpr', '*.dpk', '*.dproj', '*.dfm', '*.fmx', '*.res',
    '*.rc');
  /// <summary>Muster von git ohne Unterschied zwischen Groß- und Kleinschreibung (UNIT1.PAS).</summary>
  cIgnoreCase = ':(icase)';
  /// <summary>Namen der Ausgänge in JSON.</summary>
  cStatusNames: array[TBreakingCommitStatus] of string = ('found', 'dryRun', 'noCommits', 'notReproducible',
    'goodUnbuildable', 'badNotRed', 'badUnbuildable', 'flaky', 'ambiguous', 'stepLimit', 'cancelled', 'unavailable',
    'failed');
  /// <summary>Namen der Ergebnisse in JSON.</summary>
  cOutcomeNames: array[TBreakingCommitOutcome] of string = ('good', 'bad', 'skipped');
  /// <summary>Texte der Ergebnisse im Bericht.</summary>
  cOutcomeTexts: array[TBreakingCommitOutcome] of TBreakingCommitText = (TBreakingCommitText.Green,
    TBreakingCommitText.Red, TBreakingCommitText.Skipped);
  /// <summary>Ausgang zum Ende der Halbierung.</summary>
  cBisectStatus: array[TBisectEnd] of TBreakingCommitStatus = (TBreakingCommitStatus.Found,
    TBreakingCommitStatus.Ambiguous, TBreakingCommitStatus.StepLimit, TBreakingCommitStatus.Cancelled);
  /// <summary>Zeichen eines gekürzten Hashs.</summary>
  cShortId = 7;
  /// <summary>Kürzeste volle Commit-Kennung (SHA-1).</summary>
  cFullId = 40;
  /// <summary>Gebaute Stände neben der Halbierung: guter und schlechter Stand.</summary>
  cEndStates = 2;
  /// <summary>Millisekunden je Sekunde.</summary>
  cMsPerSecond = 1000;

type
  /// <summary>Ein Lauf von find_breaking_commit mit Zwischenständen.</summary>
  TBreakingCommitRun = class
  private
    /// <summary>Auftrag.</summary>
    FRequest: TBreakingCommitRequest;
    /// <summary>Zugänge nach außen.</summary>
    FHost: TBreakingCommitHost;
    /// <summary>Wurzel des Repositorys.</summary>
    FRoot: string;
    /// <summary>Worktree mit dem gerade geprüften Stand.</summary>
    FWorktree: TTemporaryWorktree;
    /// <summary>Alle Commits zwischen gutem und schlechtem Stand, ältester zuerst.</summary>
    FCommits: TArray<TBreakingCommitInfo>;
    /// <summary>Erster Elternteil des ältesten Commits; '' ohne.</summary>
    FParent: string;
    /// <summary>Ergebnis, füllt sich während des Laufs.</summary>
    FResult: TBreakingCommitResult;
    /// <summary>git in AFolder; bei einem Fehler Status Failed mit Grund.</summary>
    function Git(const AFolder: string; const AArgs: TArray<string>; out AOutput: string): Boolean;
    /// <summary>Wurzel, guter und schlechter Stand; ohne Angabe das letzte Tag und HEAD.</summary>
    function ResolveRefs: Boolean;
    /// <summary>Letztes Tag vor dem schlechten Stand als guter Stand; False mit Fehler.</summary>
    function ChooseTag: Boolean;
    /// <summary>Liest die Commits zwischen den Ständen und die Kandidaten darunter.</summary>
    function LoadCommits: Boolean;
    /// <summary>Guter Stand für die Suche: Good, wenn er der Vorgänger des ältesten Commits ist, sonst der
    /// Abzweig.</summary>
    function ChooseGood: Boolean;
    /// <summary>Hat der Aufrufer abgebrochen?</summary>
    function IsCancelled: Boolean;
    /// <summary>Sammelt in ASet die Commits aus ARange, die Quelltext ändern.</summary>
    function Touching(const ARange: string; ASet: TDictionary<string, Boolean>): Boolean;
    /// <summary>Baut und testet den Stand ACommit, der schon im Worktree steht.</summary>
    function Test(const ACommit: TBreakingCommitInfo; out ADetail: string): TBreakingCommitOutcome;
    /// <summary>Wechselt mit ACheckout auf den Stand ACommit, prüft ihn und merkt den Schritt.</summary>
    function Probe(const ACommit: TBreakingCommitInfo; ACheckout: Boolean): TBreakingCommitOutcome;
    /// <summary>Guter Stand grün? Sonst steht der Grund im Ergebnis.</summary>
    function CheckGood: Boolean;
    /// <summary>Schlechter Stand zweimal rot? Sonst steht der Grund im Ergebnis.</summary>
    function CheckBad: Boolean;
    /// <summary>Status AStatus oder Cancelled, wenn der Aufrufer abgebrochen hat; immer False.</summary>
    function Give(AStatus: TBreakingCommitStatus): Boolean;
    /// <summary>Ist die Höchstzahl der Halbierungsschritte erreicht?</summary>
    function OutOfSteps: Boolean;
    /// <summary>Halbiert über ACommits, deren letzter rot ist; Ausgang, letzter grüner und erster roter Stand stehen
    /// im Ergebnis.</summary>
    procedure Halve(const ACommits: TArray<TBreakingCommitInfo>);
    /// <summary>Commits zwischen dem letzten grünen und dem ersten roten Stand.</summary>
    function Between: TArray<TBreakingCommitInfo>;
    /// <summary>Prüft nach einem Fund die übersprungenen Commits davor.</summary>
    procedure CheckBetween;
    /// <summary>Halbiert über die Kandidaten, prüft Übersprungenes davor und ergänzt die Symbole.</summary>
    procedure Bisect;
    /// <summary>Geänderte Symbole des Verursachers; ein Fehler dabei verwirft das Ergebnis nicht.</summary>
    procedure AddSymbols;
    /// <summary>Legt den Worktree an, prüft die Enden und sucht.</summary>
    procedure Search;
  public
    /// <summary>Lauf für ARequest über AHost.</summary>
    constructor Create(const ARequest: TBreakingCommitRequest; const AHost: TBreakingCommitHost);
    /// <summary>Ganze Suche oder Probelauf.</summary>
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
  Result := FHost.Git(AFolder, AArgs).Ok(AOutput);
  if not Result then
  begin
    FResult.Status := TBreakingCommitStatus.Failed;
    FResult.Error := cTexts[TBreakingCommitText.GitFailed].Fmt([string.Join(' ', AArgs), Trim(AOutput)]);
  end;
end;

/// <summary>Kann ARef ein Stand sein? Mit „-“ am Anfang läse git ihn als Option (--output=… schriebe eine
/// Datei).</summary>
function IsRef(const ARef: string): Boolean;
begin
  Result := not ARef.StartsWith('-');
end;

function TBreakingCommitRun.ChooseTag: Boolean;
var
  mTag, mOnBad: string;
begin
  Result := FHost.Git(FRoot, ['describe', '--tags', '--abbrev=0', FResult.Bad]).Ok(mTag);
  // Ein Tag auf bad selbst ist kein guter Stand davor: Der Bereich wäre leer.
  if Result and FHost.Git(FRoot, ['describe', '--tags', '--exact-match', FResult.Bad]).Ok(mOnBad) and
    (Trim(mOnBad) <> '') then
  begin
    Result := FHost.Git(FRoot, ['describe', '--tags', '--abbrev=0', FResult.Bad + '^']).Ok(mTag);
  end;
  Result := Result and (Trim(mTag) <> '');
  if Result then
  begin
    FResult.Good := Trim(mTag);
    Exit;
  end;
  FResult.Status := TBreakingCommitStatus.Failed;
  FResult.Error := cTexts[TBreakingCommitText.NoTag].Fmt([FResult.Bad]);
  if not FHost.Git(FRoot, ['rev-parse', '--verify', FResult.Bad + '^{commit}']).Ok(mTag) then
  begin
    FResult.Error := cTexts[TBreakingCommitText.InvalidRef].Fmt([FResult.Bad]);
  end;
end;

function TBreakingCommitRun.ResolveRefs: Boolean;
begin
  if not TTemporaryWorktree.RootOf(FHost.Git, FRequest.Folder, FRoot) then
  begin
    FResult.Status := TBreakingCommitStatus.Failed;
    FResult.Error := cTexts[TBreakingCommitText.NoRepository].Fmt([FRequest.Folder]);
    Exit(False);
  end;
  if not IsRef(FResult.Good) or not IsRef(FResult.Bad) then
  begin
    FResult.Status := TBreakingCommitStatus.Failed;
    FResult.Error := cTexts[TBreakingCommitText.InvalidRef].Fmt([Trim(FResult.Good + ' ' + FResult.Bad)]);
    Exit(False);
  end;
  Result := (FResult.Good <> '') or ChooseTag;
end;

function TBreakingCommitRun.Touching(const ARange: string; ASet: TDictionary<string, Boolean>): Boolean;
var
  mArgs: TArray<string>;
  mOutput, mLine: string;
begin
  mArgs := ['log', '--first-parent', '--format=%H', ARange, '--'];
  for mLine in cSourcePatterns do
  begin
    mArgs := mArgs + [cIgnoreCase + mLine];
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

/// <summary>Commit aus der Zeile ALine von git log (Kennung, Eltern, Titel); False für andere Zeilen.</summary>
function ParseCommit(const ALine: string; out ACommit: TBreakingCommitInfo; out AParent: string): Boolean;
var
  mParts: TArray<string>;
begin
  ACommit := Default(TBreakingCommitInfo);
  AParent := '';
  mParts := ALine.Split([#9], 3);
  Result := Length(mParts) = 3;
  if Result then
  begin
    ACommit.Id := Trim(mParts[0]);
    ACommit.Title := Trim(mParts[2]);
    ACommit.Pr := TBreakingCommits.PrOf(ACommit.Title);
    AParent := Trim(Copy(mParts[1] + ' ', 1, Pos(' ', mParts[1] + ' ')));
  end;
end;

function TBreakingCommitRun.LoadCommits: Boolean;
var
  mOutput, mLine, mRange, mParent: string;
  mTouching: TDictionary<string, Boolean>;
  mCommit: TBreakingCommitInfo;
begin
  mRange := FResult.Good + '..' + FResult.Bad;
  if not Git(FRoot, ['log', '--first-parent', '--reverse', '--format=%H%x09%P%x09%s', mRange], mOutput) then
  begin
    Exit(False);
  end;
  mTouching := TDictionary<string, Boolean>.Create;
  try
    Result := Touching(mRange, mTouching);
    for mLine in TTextLines.SplitLines(mOutput) do
    begin
      if not ParseCommit(mLine, mCommit, mParent) then
      begin
        Continue;
      end;
      if FCommits = nil then
      begin
        FParent := mParent;
      end;
      FCommits := FCommits + [mCommit];
      if mTouching.ContainsKey(mCommit.Id) then
      begin
        FResult.Candidates := FResult.Candidates + [mCommit];
      end;
    end;
    FResult.Total := Length(FCommits);
  finally
    mTouching.Free;
  end;
end;

function TBreakingCommitRun.ChooseGood: Boolean;
var
  mGood: string;
begin
  Result := Git(FRoot, ['rev-parse', '--verify', FResult.Good + '^{commit}'], mGood);
  FResult.LastGood.Id := FResult.Good;
  if Result and (FParent <> '') and (Trim(mGood) <> FParent) then
  begin
    FResult.Fork := FParent;
    FResult.LastGood.Id := FParent;
  end;
end;

function TBreakingCommitRun.IsCancelled: Boolean;
begin
  Result := Assigned(FHost.Cancelled) and FHost.Cancelled();
end;

function TBreakingCommitRun.Test(const ACommit: TBreakingCommitInfo; out ADetail: string): TBreakingCommitOutcome;
var
  mState: TBreakingCommitState;
begin
  mState.Root := FRoot;
  mState.Worktree := FWorktree.Folder;
  mState.Commit := ACommit.Id;
  mState.Project := FRequest.Project;
  mState.Tests := FRequest.Tests;
  Result := FHost.Probe(mState, ADetail);
end;

function TBreakingCommitRun.Probe(const ACommit: TBreakingCommitInfo; ACheckout: Boolean): TBreakingCommitOutcome;
var
  mStep: TBreakingCommitStep;
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  if Assigned(FHost.Progress) then
  begin
    FHost.Progress(Length(FResult.Steps) + 1, Max(Length(FResult.Steps) + 1, FResult.EstimatedSteps));
  end;
  mStep := Default(TBreakingCommitStep);
  mStep.Commit := ACommit;
  mStep.Outcome := TBreakingCommitOutcome.Skipped;
  if not ACheckout or FWorktree.Checkout(ACommit.Id, mStep.Detail) then
  begin
    mStep.Outcome := Test(ACommit, mStep.Detail);
  end;
  Result := mStep.Outcome;
  // Ein Stand ohne Ergebnis nach dem Abbruchwunsch ist abgebrochen, nicht übersprungen.
  if (Result = TBreakingCommitOutcome.Skipped) and IsCancelled then
  begin
    Exit;
  end;
  mStep.Seconds := mWatch.ElapsedMilliseconds div cMsPerSecond;
  FResult.Steps := FResult.Steps + [mStep];
end;

function TBreakingCommitRun.Give(AStatus: TBreakingCommitStatus): Boolean;
begin
  FResult.Status := AStatus;
  if IsCancelled then
  begin
    FResult.Status := TBreakingCommitStatus.Cancelled;
  end;
  Result := False;
end;

function TBreakingCommitRun.CheckGood: Boolean;
begin
  // Der Worktree steht schon auf dem guten Stand.
  Result := True;
  case Probe(FResult.LastGood, False) of
    TBreakingCommitOutcome.Bad:
      Result := Give(TBreakingCommitStatus.NotReproducible);
    TBreakingCommitOutcome.Skipped:
      Result := Give(TBreakingCommitStatus.GoodUnbuildable);
  end;
end;

function TBreakingCommitRun.CheckBad: Boolean;
var
  mDetail: string;
begin
  Result := True;
  case Probe(FResult.FirstBad, True) of
    TBreakingCommitOutcome.Good:
      Result := Give(TBreakingCommitStatus.BadNotRed);
    TBreakingCommitOutcome.Skipped:
      Result := Give(TBreakingCommitStatus.BadUnbuildable);
  end;
  // Zweiter Lauf auf demselben Stand: Ein flackernder Test führte die Halbierung in die Irre.
  if Result and (Test(FResult.FirstBad, mDetail) <> TBreakingCommitOutcome.Bad) then
  begin
    Result := Give(TBreakingCommitStatus.Flaky);
  end;
end;

function TBreakingCommitRun.OutOfSteps: Boolean;
begin
  Result := (FRequest.MaxSteps > 0) and (Length(FResult.Steps) - cEndStates >= FRequest.MaxSteps);
end;

procedure TBreakingCommitRun.Halve(const ACommits: TArray<TBreakingCommitInfo>);
var
  mCommits: TArray<TBreakingCommitInfo>;
  mBisect: TBisectResult;
  mMaxSteps: Integer;
begin
  mCommits := ACommits;
  mMaxSteps := 0;
  if FRequest.MaxSteps > 0 then
  begin
    mMaxSteps := FRequest.MaxSteps - (Length(FResult.Steps) - cEndStates);
  end;
  mBisect := TBreakingCommitBisect.Run(Length(mCommits), mMaxSteps,
    function(AIndex: Integer): TBreakingCommitOutcome
    begin
      Result := Probe(mCommits[AIndex], True);
    end, FHost.Cancelled);
  FResult.Status := cBisectStatus[mBisect.EndKind];
  if mBisect.LastGood >= 0 then
  begin
    FResult.LastGood := mCommits[mBisect.LastGood];
  end;
  FResult.FirstBad := mCommits[mBisect.FirstBad];
end;

function TBreakingCommitRun.Between: TArray<TBreakingCommitInfo>;
var
  mCommit: TBreakingCommitInfo;
begin
  Result := nil;
  for mCommit in FCommits do
  begin
    if mCommit.Id = FResult.FirstBad.Id then
    begin
      Break;
    end;
    Result := Result + [mCommit];
    if mCommit.Id = FResult.LastGood.Id then
    begin
      Result := nil;
    end;
  end;
end;

procedure TBreakingCommitRun.CheckBetween;
var
  mBetween: TArray<TBreakingCommitInfo>;
begin
  mBetween := Between;
  if mBetween = nil then
  begin
    Exit;
  end;
  if OutOfSteps then
  begin
    FResult.Status := TBreakingCommitStatus.StepLimit;
    Exit;
  end;
  case Probe(mBetween[High(mBetween)], True) of
    TBreakingCommitOutcome.Good:
      FResult.LastGood := mBetween[High(mBetween)];
    TBreakingCommitOutcome.Bad:
      begin
        FResult.FirstBad := mBetween[High(mBetween)];
        if OutOfSteps and (Length(mBetween) > 1) then
        begin
          FResult.Status := TBreakingCommitStatus.StepLimit;
        end
        else
        begin
          Halve(mBetween);
        end;
      end;
    TBreakingCommitOutcome.Skipped:
      Give(TBreakingCommitStatus.Ambiguous);
  end;
end;

procedure TBreakingCommitRun.Bisect;
var
  mCommits: TArray<TBreakingCommitInfo>;
begin
  mCommits := FResult.Candidates;
  // Nach dem letzten Commit mit Quelltext kommen noch andere: Rot gesehen wurde nur der letzte von allen.
  if mCommits[High(mCommits)].Id <> FResult.FirstBad.Id then
  begin
    mCommits := mCommits + [FResult.FirstBad];
  end;
  Halve(mCommits);
  if FResult.Status = TBreakingCommitStatus.Found then
  begin
    CheckBetween;
  end;
  if (FResult.Status = TBreakingCommitStatus.Found) and Assigned(FHost.Symbols) then
  begin
    AddSymbols;
  end;
end;

procedure TBreakingCommitRun.AddSymbols;
begin
  try
    FResult.Symbols := FHost.Symbols(FRoot, FResult.FirstBad.Id, FRequest.Tests);
  except
    // Der Verursacher steht fest, die Suche hat Minuten gedauert; die Symbole sind nur eine Zugabe.
    on E: Exception do
    begin
      FResult.SymbolsError := E.Message;
    end;
  end;
end;

procedure TBreakingCommitRun.Search;
var
  mGood: string;
  mError: string;
begin
  mGood := FResult.LastGood.Id;
  FWorktree := TTemporaryWorktree.Create(FHost.Git, FRoot, FHost.Worktree());
  try
    if not FWorktree.Add(mGood, mError) then
    begin
      FResult.Status := TBreakingCommitStatus.Failed;
      FResult.Error := cTexts[TBreakingCommitText.GitFailed].Fmt(['worktree add ' + mGood, mError]);
    end
    else if CheckGood and CheckBad then
    begin
      Bisect;
    end;
  finally
    FreeAndNil(FWorktree);
  end;
end;

function TBreakingCommitRun.Execute: TBreakingCommitResult;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  if ResolveRefs and LoadCommits and ChooseGood then
  begin
    FResult.EstimatedSteps := TBreakingCommitBisect.EstimatedSteps(Length(FResult.Candidates)) + cEndStates;
    FResult.EstimatedSeconds := FResult.EstimatedSteps * FRequest.StepSeconds;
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
      FResult.FirstBad := FCommits[High(FCommits)];
      Search;
    end;
  end;
  FResult.Seconds := mWatch.ElapsedMilliseconds div cMsPerSecond;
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
begin
  Result := TCommitLinks.Parse(ATitle).PullRequest;
end;

/// <summary>Ist AId eine volle Commit-Kennung, kein Name?</summary>
function IsFullId(const AId: string): Boolean;
var
  mChar: Char;
begin
  Result := Length(AId) >= cFullId;
  for mChar in AId do
  begin
    Result := Result and CharInSet(mChar, ['0'..'9', 'a'..'f']);
  end;
end;

/// <summary>AId kurz: von einer vollen Kennung die ersten sieben Zeichen, Namen (Tag, Branch) ganz.</summary>
function Shortened(const AId: string): string;
begin
  Result := AId;
  if IsFullId(AId) then
  begin
    Result := Copy(AId, 1, cShortId);
  end;
end;

/// <summary>Commit kurz.</summary>
function ShortId(const ACommit: TBreakingCommitInfo): string;
begin
  Result := Shortened(ACommit.Id);
end;

/// <summary>Bereich, in dem der Verursacher liegt: nach LastGood bis FirstBad.</summary>
function RangeText(AText: TBreakingCommitText; const AResult: TBreakingCommitResult): string;
begin
  Result := cTexts[AText].Fmt([ShortId(AResult.LastGood), ShortId(AResult.FirstBad)]);
end;

/// <summary>Zeile mit den geänderten Symbolen im Aufrufpfad: Name und Datei:Zeile.</summary>
function SymbolsLine(const ASymbols: TArray<TBreakingCommitSymbol>): string;
var
  mSymbol: TBreakingCommitSymbol;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mSymbol in ASymbols do
  begin
    mNames := mNames + [Format('%s (%s:%d)', [mSymbol.Name,
      ExtractFileName(mSymbol.FileName.Replace('/', PathDelim)), mSymbol.Line])];
  end;
  Result := cTexts[TBreakingCommitText.Symbols].Fmt([string.Join(', ', mNames)]);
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
      Result := cTexts[TBreakingCommitText.NotReproducible].Fmt([ShortId(AResult.LastGood)]);
    TBreakingCommitStatus.GoodUnbuildable:
      Result := cTexts[TBreakingCommitText.GoodUnbuildable].Fmt([ShortId(AResult.LastGood)]);
    TBreakingCommitStatus.BadNotRed:
      Result := cTexts[TBreakingCommitText.BadNotRed].Fmt([Shortened(AResult.Bad)]);
    TBreakingCommitStatus.BadUnbuildable:
      Result := cTexts[TBreakingCommitText.BadUnbuildable].Fmt([Shortened(AResult.Bad)]);
    TBreakingCommitStatus.Flaky:
      Result := cTexts[TBreakingCommitText.Flaky].Fmt([Shortened(AResult.Bad)]);
    TBreakingCommitStatus.Ambiguous:
      Result := RangeText(TBreakingCommitText.Ambiguous, AResult);
    TBreakingCommitStatus.StepLimit:
      Result := cTexts[TBreakingCommitText.StepLimit].Fmt([Length(AResult.Steps) - cEndStates,
        ShortId(AResult.LastGood), ShortId(AResult.FirstBad)]);
    TBreakingCommitStatus.Cancelled:
      Result := RangeText(TBreakingCommitText.Cancelled, AResult);
    TBreakingCommitStatus.Unavailable:
      Result := cTexts[TBreakingCommitText.Unavailable].Fmt([AResult.Total, AResult.Good, AResult.Bad, mCount,
        AResult.EstimatedSteps]);
    TBreakingCommitStatus.Failed:
      Result := AResult.Error;
  end;
end;

/// <summary>Commits im Bereich, die weder Quelltext ändern noch gebaut wurden. Gebaut werden davon der schlechte Stand
/// und die Commits zwischen dem letzten grünen und dem ersten roten Stand.</summary>
function SkippedCount(const AResult: TBreakingCommitResult): Integer;
var
  mSource: TDictionary<string, Boolean>;
  mCommit: TBreakingCommitInfo;
  mIndex: Integer;
begin
  mSource := TDictionary<string, Boolean>.Create;
  try
    for mCommit in AResult.Candidates do
    begin
      mSource.AddOrSetValue(mCommit.Id, True);
    end;
    Result := AResult.Total - Length(AResult.Candidates);
    // Der erste Schritt ist der gute Stand; er liegt vor dem Bereich.
    for mIndex := 1 to High(AResult.Steps) do
    begin
      if mSource.TryAdd(AResult.Steps[mIndex].Commit.Id, True) then
      begin
        Dec(Result);
      end;
    end;
  finally
    mSource.Free;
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
  ALines.Add(cTexts[TBreakingCommitText.Steps].Fmt([Length(AResult.Steps), AResult.Total,
    TSearchDuration.Text(AResult.Seconds), SkippedCount(AResult)]));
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
    if (AResult.Status = TBreakingCommitStatus.DryRun) and (AResult.EstimatedSeconds > 0) then
    begin
      mLines.Add(cTexts[TBreakingCommitText.Duration].Fmt([TSearchDuration.Text(AResult.EstimatedSeconds)]));
    end;
    if AResult.Symbols <> nil then
    begin
      mLines.Add(SymbolsLine(AResult.Symbols));
    end;
    if AResult.SymbolsError <> '' then
    begin
      mLines.Add(cTexts[TBreakingCommitText.SymbolsError].Fmt([AResult.SymbolsError]));
    end;
    if AResult.Fork <> '' then
    begin
      mLines.Add(cTexts[TBreakingCommitText.Fork].Fmt([Shortened(AResult.Good), Shortened(AResult.Bad),
        Shortened(AResult.Fork)]));
    end;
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
    TJsonBuild.AddNumber(mItem, 'seconds', mStep.Seconds);
  end;
end;

/// <summary>Geänderte Symbole im Aufrufpfad als JSON-Liste.</summary>
procedure AddSymbolsJson(ARoot: TJSONObject; const ASymbols: TArray<TBreakingCommitSymbol>);
var
  mList: TJSONArray;
  mItem: TJSONObject;
  mSymbol: TBreakingCommitSymbol;
begin
  mList := TJSONArray.Create;
  ARoot.AddPair('symbols', mList);
  for mSymbol in ASymbols do
  begin
    mItem := TJSONObject.Create;
    mList.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'name', mSymbol.Name);
    TJsonBuild.AddText(mItem, 'file', mSymbol.FileName);
    TJsonBuild.AddNumber(mItem, 'line', mSymbol.Line);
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
    TJsonBuild.AddText(mRoot, 'fork', AResult.Fork);
    mRoot.AddPair('tests', TJsonBuild.Strings(AResult.Tests));
    TJsonBuild.AddNumber(mRoot, 'commits', AResult.Total);
    TJsonBuild.AddNumber(mRoot, 'candidates', Length(AResult.Candidates));
    TJsonBuild.AddNumber(mRoot, 'estimatedSteps', AResult.EstimatedSteps);
    TJsonBuild.AddNumber(mRoot, 'estimatedSeconds', AResult.EstimatedSeconds);
    if AResult.Status = TBreakingCommitStatus.Found then
    begin
      AddCommit(mRoot, 'culprit', AResult.FirstBad);
      AddSymbolsJson(mRoot, AResult.Symbols);
      TJsonBuild.AddText(mRoot, 'symbolsError', AResult.SymbolsError);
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
