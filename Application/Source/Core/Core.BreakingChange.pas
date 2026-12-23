/// <summary>find_breaking_change: welche der lokalen Änderungen einen Test rot macht.</summary>
/// <remarks>
/// Host-Rolle Core: Ablauf und Bericht von find_breaking_change (#4003). Die Änderungen seit dem Ausgangsstand (Vorgabe
/// HEAD) kommen in eine eigene Arbeitskopie (Core.BreakingChange.WorkingCopy), werden in Blöcke zerlegt und gekoppelt
/// (Core.BreakingChange.Blocks) und nach dem Aufrufgraph vorausgewählt (Host.Reachable). Was den Test nicht erreicht,
/// bleibt stehen. ddmin (Core.BreakingChange.Search) sucht die kleinste Menge, mit der der Test rot ist; die Probe des
/// Hosts baut und testet jede Auswahl.
/// Ist der Test auch ohne die vorausgewählten Änderungen rot, war die Vorauswahl zu eng: Dann beginnt die Suche mit
/// allen Änderungen noch einmal und nimmt die bekannten Ergebnisse mit; sie zählen nicht als Läufe. Bleibt der
/// Ausgangsstand rot, liegt die Ursache nicht unter den Änderungen (Umgebung, Daten).
/// Der Bericht zeigt je Block seine geänderten Stellen; ein Formular oder eine Projektdatei ist ein Block mit mehreren.
/// Gefunden ist eine kleinste Menge, nicht jede: Eine zweite, unabhängige Ursache kann bleiben. Eine andere Kodierung,
/// ein anderes BOM und andere Zeilenenden sind ein eigener Block ihrer Datei, den der Bericht mit altem und neuem
/// Format nennt. Lassen sie sich nicht für sich zurücknehmen (Core.BreakingChange.Format), nimmt die Arbeitskopie sie
/// nur mit allen Blöcken der Datei zurück; der Bericht sagt dann, dass auch sie die Ursache sein können.
/// Nur für Git; Dateien des Benutzers werden nie geschrieben, die Arbeitskopie verschwindet auch nach Abbruch und
/// Fehler.</remarks>
unit Core.BreakingChange;

interface

uses
  System.SysUtils,
  Core.BreakingChange.Blocks,
  Core.BreakingChange.Search,
  Core.GitCall;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang: Ursache gefunden, nur geschätzt, nichts geändert, jetziger Stand nicht rot oder nicht stabil
  /// rot, Ausgangsstand nicht grün, Höchstzahl der Läufe erreicht, abgebrochen, kein Bau möglich, Fehler.</summary>
  TBreakingChangeStatus = (Found, DryRun, NoChanges, NotRed, Flaky, BaseNotGreen, RunLimit, Cancelled, Unavailable,
    Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Anfrage.</summary>
  TBreakingChangeRequest = record
    /// <summary>Ordner im Repository.</summary>
    Folder: string;
    /// <summary>Testnamen (Unit.Fixture.Methode oder Unit.Fixture).</summary>
    Tests: TArray<string>;
    /// <summary>Ausgangsstand, auf dem die Tests grün sind; '' = HEAD.</summary>
    Base: string;
    /// <summary>Höchstzahl der Läufe; 0 = ohne Grenze.</summary>
    MaxRuns: Integer;
    /// <summary>Nur zählen und schätzen, nichts bauen.</summary>
    DryRun: Boolean;
    /// <summary>Dauer eines Baus für die Schätzung in Sekunden; 0 = unbekannt.</summary>
    StepSeconds: Integer;
  end;

  /// <summary>Eine Auswahl der Änderungen, die gebaut und getestet werden soll.</summary>
  TBreakingChangeState = record
    /// <summary>Wurzel des Repositorys.</summary>
    Root: string;
    /// <summary>Ordner der Arbeitskopie.</summary>
    Folder: string;
    /// <summary>Testnamen der Anfrage.</summary>
    Tests: TArray<string>;
  end;

  /// <summary>Baut AState und lässt nur seine Tests laufen; ADetail: kurzer Grund (Build-Fehler, roter Test).
  /// </summary>
  TBreakingChangeTestRun = reference to function(const AState: TBreakingChangeState; out ADetail: string):
    TBreakingChangeOutcome;

  /// <summary>Pfade aus AFiles (Repository ARoot), die einen der Tests ATests laut Aufrufgraph erreichen können; nach
  /// einem Abbruchwunsch ACancelled (nil = keiner) ist das Ergebnis ohne Bedeutung.</summary>
  TBreakingChangeReachable = reference to function(const ARoot: string; const AFiles: TArray<TBreakingChangeFile>;
    const ABlocks: TArray<TBreakingChangeBlock>; const ATests: TArray<string>;
    const ACancelled: TFunc<Boolean>): TArray<string>;

  /// <summary>Was die Suche von außen braucht.</summary>
  TBreakingChangeHost = record
    /// <summary>Zugang zu Git.</summary>
    Git: TGitCall;
    /// <summary>Neuer, noch nicht vorhandener Ordner für die Arbeitskopie.</summary>
    Worktree: TFunc<string>;
    /// <summary>Bau und Testlauf; nil: nur DryRun möglich.</summary>
    Probe: TBreakingChangeTestRun;
    /// <summary>Vorauswahl; nil = alle Dateien.</summary>
    Reachable: TBreakingChangeReachable;
    /// <summary>Deklarierte Namen je Unit für die Kopplung; nil = gröber koppeln.</summary>
    Exported: TBreakingChangeExports;
    /// <summary>Wartet höchstens so viele Millisekunden, bis der Index für Reachable und Exported vollständig ist (ein
    /// frisch gestarteter Server liest ihn erst); False: noch nicht. nil = vollständig.</summary>
    WaitIndex: TFunc<Cardinal, Boolean>;
    /// <summary>Abbruchwunsch; nil = kein Abbruch.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Beginn eines Laufs: seine Nummer ab 1 und die geschätzte Zahl der Läufe; nil = niemand hört zu.
    /// </summary>
    Progress: TProc<Integer, Integer>;
  end;

  /// <summary>Ein Lauf: wie viele Blöcke zurückgenommen waren und was herauskam.</summary>
  TBreakingChangeStep = record
    /// <summary>Zurückgenommene Blöcke.</summary>
    Reverted: Integer;
    /// <summary>Ergebnis des Laufs.</summary>
    Outcome: TBreakingChangeOutcome;
    /// <summary>Kurzer Grund (Build-Fehler, roter Test).</summary>
    Detail: string;
    /// <summary>Dauer von Herstellen, Bau und Testlauf.</summary>
    Seconds: Integer;
  end;

  /// <summary>Eine geänderte Stelle der Ursache: ein Block oder bei Formularen und Projektdateien, die nur als Ganzes
  /// ein Block sind, einer ihrer geänderten Abschnitte.</summary>
  TBreakingChangePlace = record
    /// <summary>Pfad wie in Git.</summary>
    FileName: string;
    /// <summary>Erste Zeile des Blocks in der jetzigen Datei, ab 1; bei entfernten Zeilen die Stelle, an der sie
    /// standen.</summary>
    Line: Integer;
    /// <summary>Zeilen im Ausgangsstand; nil bei Dateien ohne lesbaren Text.</summary>
    OldLines: TArray<string>;
    /// <summary>Zeilen jetzt; nil bei Dateien ohne lesbaren Text.</summary>
    NewLines: TArray<string>;
    /// <summary>Als Ganzes geändert: Daten, Kodierung oder Zeilenenden (dann ohne Zeilen), neue oder gelöschte Datei
    /// (Zeilen nur auf einer Seite).</summary>
    Whole: Boolean;
    /// <summary>Kodierung, BOM oder Zeilenenden haben sich geändert: Mit Whole ist das die Stelle selbst, ohne ließ
    /// es sich nicht für sich prüfen und kann ebenfalls die Ursache sein.</summary>
    FormatChanged: Boolean;
    /// <summary>Format im Ausgangsstand in der aktuellen Sprache; '', wenn die Stelle nicht das Format ist.</summary>
    OldFormat: string;
    /// <summary>Format jetzt; sonst wie OldFormat.</summary>
    NewFormat: string;
  end;

  /// <summary>Ergebnis der Suche.</summary>
  TBreakingChangeReport = record
    /// <summary>Ausgang.</summary>
    Status: TBreakingChangeStatus;
    /// <summary>Tests der Anfrage.</summary>
    Tests: TArray<string>;
    /// <summary>Ausgangsstand, wie angegeben.</summary>
    Base: string;
    /// <summary>Geänderte Dateien.</summary>
    Files: Integer;
    /// <summary>Änderungsblöcke.</summary>
    Blocks: Integer;
    /// <summary>Blöcke, die den Test erreichen können.</summary>
    Candidates: Integer;
    /// <summary>Gruppen gekoppelter Blöcke unter den Kandidaten.</summary>
    Groups: Integer;
    /// <summary>Geschätzte Zahl der Läufe.</summary>
    EstimatedRuns: Integer;
    /// <summary>Geschätzte Dauer in Sekunden; 0 = unbekannt.</summary>
    EstimatedSeconds: Integer;
    /// <summary>Läufe in ihrer Reihenfolge.</summary>
    Steps: TArray<TBreakingChangeStep>;
    /// <summary>Ursache; bei RunLimit und Cancelled die kleinste Menge, die bis dahin rot war, nil ohne
    /// Eingrenzung.</summary>
    Places: TArray<TBreakingChangePlace>;
    /// <summary>Blöcke, aus denen Places stammt.</summary>
    CauseBlocks: Integer;
    /// <summary>Dauer der Suche in Sekunden.</summary>
    Seconds: Integer;
    /// <summary>Grund bei Failed.</summary>
    Error: string;
  end;

  /// <summary>Suche und Bericht.</summary>
  TBreakingChanges = class
  public
    /// <summary>Sucht nach ARequest; Fehler von Git stehen im Ergebnis (Status Failed), nie als Ausnahme.</summary>
    class function Run(const ARequest: TBreakingChangeRequest; const AHost: TBreakingChangeHost):
      TBreakingChangeReport; static;
    /// <summary>Geschätzte Zahl der Läufe für AGroups Gruppen: zweimal jetzt, einmal Ausgangsstand, dann ddmin.
    /// </summary>
    class function EstimatedRuns(AGroups: Integer): Integer; static;
    /// <summary>Bericht als Text in der aktuellen Sprache.</summary>
    class function Text(const AReport: TBreakingChangeReport): string; static;
    /// <summary>Bericht als JSON mit denselben Angaben.</summary>
    class function Json(const AReport: TBreakingChangeReport): string; static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
  System.JSON,
  System.Math,
  System.StrUtils,
  Atlas.Text.Diff,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts,
  Core.BreakingChange.Format,
  Core.BreakingChange.WorkingCopy,
  Core.SearchDuration,
  Core.TemporaryWorktree;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte des Berichts.</summary>
  TBreakingChangeText = (Cause, DryRun, NoChanges, NotRed, NotBuildable, Flaky, BaseNotGreen, BaseNotBuildable,
    RunLimit, Cancelled, Narrowed, Unavailable, NoRepository, UnknownBase, CopyFailed, Runs, Step, Green, Red,
    Unresolved, Duration, More, Whole, NewFile, DeletedFile, OtherCause, FormatChanged,
    FormatBlock);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte des Berichts.</summary>
  cTexts: array[TBreakingChangeText] of TAtlasText = (
    (De: 'Ursache (Blöcke: %d, Läufe: %d, %s):'; En: 'Cause (blocks: %d, runs: %d, %s):'),
    (De: 'Probelauf: %d Änderungsblöcke in %d Dateien seit %s, davon %d im Pfad des Tests (%d Gruppen, die nur ' +
    'zusammen übersetzen); etwa %d Bauten mit Testlauf.';
    En: 'Dry run: %d change blocks in %d files since %s, %d of them in the path of the test (%d groups that only ' +
    'compile together); about %d builds with a test run.'),
    (De: 'Seit %s hat sich nichts geändert.'; En: 'Nothing has changed since %s.'),
    (De: 'Der Test ist auf dem jetzigen Stand nicht rot.'; En: 'The test is not red in the current state.'),
    (De: 'Der jetzige Stand lässt sich nicht bauen oder der Test nicht ausführen.';
    En: 'The current state does not build, or the test cannot run.'),
    (De: 'Der Test ist nicht stabil rot: Zwei Läufe auf demselben Stand gingen verschieden aus. Zuerst das Flackern ' +
    'beheben.';
    En: 'The test is not reliably red: two runs of the same state ended differently. Fix the flakiness first.'),
    (De: 'Keine Ursache unter den Änderungen: Der Test ist auch auf %s rot. Älteren Ausgangsstand wählen oder ' +
    'Umgebung und Daten prüfen.';
    En: 'No cause among the changes: the test is also red on %s. Choose an older base or check environment and data.'),
    (De: 'Der Ausgangsstand %s lässt sich nicht bauen oder der Test nicht ausführen. Anderen Ausgangsstand wählen.';
    En: 'The base %s does not build, or the test cannot run. Choose another base.'),
    (De: 'Höchstzahl der Läufe erreicht (%d).'; En: 'Maximum number of runs reached (%d).'),
    (De: 'Abgebrochen.'; En: 'Cancelled.'),
    (De: 'Bisher eingegrenzt auf %d von %d Blöcken:'; En: 'Narrowed down to %d of %d blocks so far:'),
    (De: 'Hier lässt sich nicht bauen; nur dryRun ist möglich.'; En: 'Building is not possible here; only dryRun.'),
    (De: '%s liegt in keinem Git-Repository.'; En: '%s is not in a Git repository.'),
    (De: 'Unbekannter Ausgangsstand %s: %s'; En: 'Unknown base %s: %s'),
    (De: 'Arbeitskopie nicht angelegt: %s'; En: 'Working copy not created: %s'),
    (De: 'Läufe: %d in %s'; En: 'Runs: %d in %s'),
    (De: '  %d  %d von %d Blöcken zurückgenommen: %s'; En: '  %d  %d of %d blocks reverted: %s'),
    (De: 'grün'; En: 'green'),
    (De: 'rot'; En: 'red'),
    (De: 'unbestimmt'; En: 'unresolved'),
    (De: 'Geschätzte Dauer: %s (nach dem letzten Bau des Testprojekts).';
    En: 'Estimated duration: %s (based on the last build of the test project).'),
    (De: '… %d weitere Zeilen'; En: '… %d more lines'),
    (De: 'Datei als Ganzes geändert (Daten, Kodierung oder Zeilenenden)';
    En: 'file changed as a whole (data, encoding or line endings)'),
    (De: 'Datei neu'; En: 'new file'),
    (De: 'Datei gelöscht'; En: 'file deleted'),
    (De: 'Bleibt der Test nach dem Beheben rot, gibt es eine weitere, unabhängige Ursache; dann noch einmal suchen.';
    En: 'If the test stays red after fixing this, there is another, independent cause; search again then.'),
    (De: 'In %s haben sich auch Kodierung, BOM oder Zeilenenden geändert; auch das kann die Ursache sein.';
    En: 'In %s the encoding, BOM or line endings have changed as well; that can also be the cause.'),
    (De: 'Kodierung, BOM oder Zeilenenden geändert: %s → %s';
    En: 'encoding, BOM or line endings changed: %s → %s'));

  /// <summary>Namen der Ausgänge in JSON.</summary>
  cStatusNames: array[TBreakingChangeStatus] of string = ('found', 'dryRun', 'noChanges', 'notRed', 'flaky',
    'baseNotGreen', 'runLimit', 'cancelled', 'unavailable', 'failed');
  /// <summary>Namen der Ergebnisse in JSON.</summary>
  cOutcomeNames: array[TBreakingChangeOutcome] of string = ('green', 'red', 'unresolved');
  /// <summary>Texte der Ergebnisse im Bericht.</summary>
  cOutcomeTexts: array[TBreakingChangeOutcome] of TBreakingChangeText = (TBreakingChangeText.Green,
    TBreakingChangeText.Red, TBreakingChangeText.Unresolved);
  /// <summary>Ausgang zum Ende der Suche.</summary>
  cEndings: array[TBreakingChangeEnd] of TBreakingChangeStatus = (TBreakingChangeStatus.Found,
    TBreakingChangeStatus.NoChanges, TBreakingChangeStatus.NotRed, TBreakingChangeStatus.Flaky,
    TBreakingChangeStatus.BaseNotGreen, TBreakingChangeStatus.RunLimit, TBreakingChangeStatus.Cancelled);
  /// <summary>Vorzeitiges Ende; die Ursache kann eingegrenzt sein.</summary>
  cUnfinished = [TBreakingChangeStatus.RunLimit, TBreakingChangeStatus.Cancelled];
  /// <summary>Höchste Wartezeit auf den Index in Millisekunden (5 Minuten: große Gruppen ohne Cache).</summary>
  cIndexWaitMs = 300000;
  /// <summary>So lange wartet ein Stück davon in Millisekunden; dazwischen zählt der Abbruchwunsch.</summary>
  cIndexStepMs = 100;
  /// <summary>Vorgabe des Ausgangsstands.</summary>
  cHead = 'HEAD';
  /// <summary>Millisekunden je Sekunde.</summary>
  cMsPerSecond = 1000;
  /// <summary>Läufe vor ddmin: zweimal der jetzige Stand, einmal der Ausgangsstand.</summary>
  cFixedRuns = 3;
  /// <summary>Läufe je zwei Halbierungen im Mittel: Mal ist der erste, mal der zweite Teil rot.</summary>
  cRunsPerTwoHalvings = 3;
  /// <summary>Zeilen je Seite eines Blocks im Text; JSON nennt alle.</summary>
  cMaxTextLines = 10;
  /// <summary>Höchstlänge des Grunds je Lauf im Bericht.</summary>
  cMaxDetail = 120;

type
  /// <summary>Ein Lauf von find_breaking_change mit seiner Arbeitskopie.</summary>
  TBreakingChangeRunner = class
  private
    /// <summary>Auftrag.</summary>
    FRequest: TBreakingChangeRequest;
    /// <summary>Zugänge nach außen.</summary>
    FHost: TBreakingChangeHost;
    /// <summary>Bericht, füllt sich während des Laufs.</summary>
    FReport: TBreakingChangeReport;
    /// <summary>Wurzel des Repositorys.</summary>
    FRoot: string;
    /// <summary>Arbeitskopie mit den Änderungen.</summary>
    FCopy: TBreakingChangeWorkingCopy;
    /// <summary>Alle Gruppen gekoppelter Blöcke.</summary>
    FGroups: TArray<TArray<Integer>>;
    /// <summary>Gruppen, unter denen gerade gesucht wird (Index in FGroups).</summary>
    FCandidates: TArray<Integer>;
    /// <summary>Ergebnisse der ersten Suche je Auswahl; die zweite liest daraus.</summary>
    FKnown: TDictionary<string, TBreakingChangeOutcome>;
    /// <summary>Merkt den Fehler AError; immer False.</summary>
    function Fail(const AError: string): Boolean;
    /// <summary>Will der Aufrufer abbrechen?</summary>
    function IsCancelled: Boolean;
    /// <summary>Wartet bis zu cIndexWaitMs, bis der Index vollständig ist oder der Benutzer abbricht; danach gilt, was
    /// da ist.</summary>
    procedure AwaitIndex;
    /// <summary>Wurzel des Repositorys und Ausgangsstand; False mit Fehler.</summary>
    function Resolve: Boolean;
    /// <summary>Legt die Arbeitskopie an, zerlegt, koppelt und wählt vor; False mit Fehler.</summary>
    function LoadChanges: Boolean;
    /// <summary>Gruppen, die den Test erreichen können; alle, wenn die Vorauswahl keine nennt.</summary>
    function Preselected: TArray<Integer>;
    /// <summary>Blöcke in den Gruppen AGroups (Index in FGroups).</summary>
    function BlocksIn(const AGroups: TArray<Integer>): Integer;
    /// <summary>Je Block: bleibt er stehen, wenn von den Kandidaten nur AKept bleiben?</summary>
    function Selection(const AKept: TArray<Integer>): TArray<Boolean>;
    /// <summary>Stellt die Kandidaten AKept her, baut, testet und merkt den Lauf.</summary>
    function Test(const AKept: TArray<Integer>): TBreakingChangeOutcome;
    /// <summary>Sucht unter den Kandidaten; was schon gelaufen ist, zählt nicht noch einmal.</summary>
    function SearchCandidates: TBreakingChangeResult;
    /// <summary>Sucht, bei zu enger Vorauswahl noch einmal unter allen Gruppen.</summary>
    procedure Search;
    /// <summary>Block AIndex als Stellen des Berichts: eine, bei einem Formular oder einer Projektdatei je geändertem
    /// Abschnitt eine; das Format einer Datei mit seinen beiden Ständen.</summary>
    function PlacesOfBlock(AIndex: Integer): TArray<TBreakingChangePlace>;
    /// <summary>Nimmt die Kandidaten ACulprits als Ursache in den Bericht auf.</summary>
    procedure AddCause(const ACulprits: TArray<Integer>);
  public
    /// <summary>Lauf für ARequest mit AHost.</summary>
    constructor Create(const ARequest: TBreakingChangeRequest; const AHost: TBreakingChangeHost);
    /// <summary>Entfernt die Arbeitskopie.</summary>
    destructor Destroy; override;
    /// <summary>Führt die Suche aus.</summary>
    function Execute: TBreakingChangeReport;
  end;

{ TBreakingChangeRunner }

constructor TBreakingChangeRunner.Create(const ARequest: TBreakingChangeRequest; const AHost: TBreakingChangeHost);
begin
  inherited Create;
  FRequest := ARequest;
  FHost := AHost;
  FKnown := TDictionary<string, TBreakingChangeOutcome>.Create;
  FReport.Tests := ARequest.Tests;
  FReport.Base := ARequest.Base;
  if FReport.Base = '' then
  begin
    FReport.Base := cHead;
  end;
end;

destructor TBreakingChangeRunner.Destroy;
begin
  FCopy.Free;
  FKnown.Free;
  inherited;
end;

function TBreakingChangeRunner.Fail(const AError: string): Boolean;
begin
  FReport.Status := TBreakingChangeStatus.Failed;
  FReport.Error := AError;
  Result := False;
end;

function TBreakingChangeRunner.IsCancelled: Boolean;
begin
  Result := Assigned(FHost.Cancelled) and FHost.Cancelled();
end;

procedure TBreakingChangeRunner.AwaitIndex;
var
  mWatch: TStopwatch;
  mReady: Boolean;
begin
  mReady := not Assigned(FHost.WaitIndex);
  mWatch := TStopwatch.StartNew;
  while not mReady and not IsCancelled and (mWatch.ElapsedMilliseconds < cIndexWaitMs) do
  begin
    mReady := FHost.WaitIndex(cIndexStepMs);
  end;
end;

function TBreakingChangeRunner.Resolve: Boolean;
var
  mOutput: string;
begin
  if not TTemporaryWorktree.RootOf(FHost.Git, FRequest.Folder, FRoot) then
  begin
    Exit(Fail(cTexts[TBreakingChangeText.NoRepository].Fmt([FRequest.Folder])));
  end;
  Result := FHost.Git(FRoot, ['rev-parse', '--verify', FReport.Base + '^{commit}']).Ok(mOutput) or
    Fail(cTexts[TBreakingChangeText.UnknownBase].Fmt([FReport.Base, Trim(mOutput)]));
end;

function TBreakingChangeRunner.BlocksIn(const AGroups: TArray<Integer>): Integer;
var
  mGroup: Integer;
begin
  Result := 0;
  for mGroup in AGroups do
  begin
    Inc(Result, Length(FGroups[mGroup]));
  end;
end;

/// <summary>0 bis ACount - 1.</summary>
function AllOf(ACount: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := mIndex;
  end;
end;

function TBreakingChangeRunner.Preselected: TArray<Integer>;
begin
  Result := nil;
  if Assigned(FHost.Reachable) then
  begin
    Result := TBreakingChangeBlocks.Preselect(FCopy.Files, FCopy.Blocks, FGroups,
      FHost.Reachable(FRoot, FCopy.Files, FCopy.Blocks, FRequest.Tests, FHost.Cancelled));
  end;
  if Result = nil then
  begin
    Result := AllOf(Length(FGroups));
  end;
end;

function TBreakingChangeRunner.LoadChanges: Boolean;
var
  mError: string;
begin
  FCopy := TBreakingChangeWorkingCopy.Create(FHost.Git, FRoot, FHost.Worktree());
  if not FCopy.Load(FReport.Base, mError) then
  begin
    Exit(Fail(cTexts[TBreakingChangeText.CopyFailed].Fmt([mError])));
  end;
  Result := True;
  FReport.Files := Length(FCopy.Files);
  FReport.Blocks := Length(FCopy.Blocks);
  if FCopy.Blocks = nil then
  begin
    Exit;
  end;
  AwaitIndex;
  FGroups := TBreakingChangeBlocks.Couple(FCopy.Files, FCopy.Blocks, FHost.Exported);
  FCandidates := Preselected;
  FReport.Groups := Length(FCandidates);
  FReport.Candidates := BlocksIn(FCandidates);
  FReport.EstimatedRuns := TBreakingChanges.EstimatedRuns(FReport.Groups);
  FReport.EstimatedSeconds := FReport.EstimatedRuns * FRequest.StepSeconds;
end;

function TBreakingChangeRunner.Selection(const AKept: TArray<Integer>): TArray<Boolean>;
var
  mCandidate: Integer;
  mBlock: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FCopy.Blocks));
  for mBlock := 0 to High(Result) do
  begin
    Result[mBlock] := True;
  end;
  for mCandidate := 0 to High(FCandidates) do
  begin
    for mBlock in FGroups[FCandidates[mCandidate]] do
    begin
      Result[mBlock] := False;
    end;
  end;
  for mCandidate in AKept do
  begin
    for mBlock in FGroups[FCandidates[mCandidate]] do
    begin
      Result[mBlock] := True;
    end;
  end;
end;

/// <summary>Auswahl als Schlüssel, ein Zeichen je Block; ACount die zurückgenommenen.</summary>
function KeyOf(const ASelection: TArray<Boolean>; out ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := StringOfChar(Char('1'), Length(ASelection));
  ACount := 0;
  for mIndex := 0 to High(ASelection) do
  begin
    if not ASelection[mIndex] then
    begin
      Result[mIndex + 1] := '0';
      Inc(ACount);
    end;
  end;
end;

function TBreakingChangeRunner.Test(const AKept: TArray<Integer>): TBreakingChangeOutcome;
var
  mSelection: TArray<Boolean>;
  mKey: string;
  mState: TBreakingChangeState;
  mStep: TBreakingChangeStep;
  mWatch: TStopwatch;
begin
  mSelection := Selection(AKept);
  mStep := Default(TBreakingChangeStep);
  mKey := KeyOf(mSelection, mStep.Reverted);
  mWatch := TStopwatch.StartNew;
  if Assigned(FHost.Progress) then
  begin
    FHost.Progress(Length(FReport.Steps) + 1, Max(Length(FReport.Steps) + 1, FReport.EstimatedRuns));
  end;
  FCopy.Apply(mSelection);
  mState.Root := FRoot;
  mState.Folder := FCopy.Folder;
  mState.Tests := FRequest.Tests;
  mStep.Outcome := FHost.Probe(mState, mStep.Detail);
  mStep.Seconds := mWatch.ElapsedMilliseconds div cMsPerSecond;
  Result := mStep.Outcome;
  // Ein abgebrochener Lauf sagt nichts über die Änderungen.
  if not IsCancelled then
  begin
    FReport.Steps := FReport.Steps + [mStep];
    FKnown.AddOrSetValue(mKey, Result);
  end;
end;

function TBreakingChangeRunner.SearchCandidates: TBreakingChangeResult;
var
  mKnown: TBreakingChangeKnown;
  mLimit: Integer;
begin
  mKnown := nil;
  mLimit := FRequest.MaxRuns;
  if FKnown.Count > 0 then
  begin
    mKnown :=
      function(const AKept: TArray<Integer>; out AOutcome: TBreakingChangeOutcome): Boolean
      var
        mReverted: Integer;
      begin
        Result := FKnown.TryGetValue(KeyOf(Selection(AKept), mReverted), AOutcome);
      end;
    Dec(mLimit, Length(FReport.Steps));
  end;
  if (FRequest.MaxRuns > 0) and (mLimit <= 0) then
  begin
    // Die erste Suche hat alle Läufe verbraucht; 0 hieße hier ohne Grenze.
    Result := Default(TBreakingChangeResult);
    Result.Ending := TBreakingChangeEnd.RunLimit;
    Result.Culprits := AllOf(Length(FCandidates));
    Exit;
  end;
  Result := TBreakingChangeSearch.Resume(Length(FCandidates), Max(0, mLimit),
    function(const AKept: TArray<Integer>): TBreakingChangeOutcome
    begin
      Result := Test(AKept);
    end, mKnown, FHost.Cancelled);
end;

/// <summary>Block ABlock der Datei AFile als Stelle des Berichts.</summary>
function PlaceOf(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock): TBreakingChangePlace;
begin
  Result := Default(TBreakingChangePlace);
  Result.FileName := AFile.Path;
  Result.Line := ABlock.NewStart + 1;
  // Eine neue bzw. gelöschte Datei: Zeilen zu ersetzen nimmt sie nicht zurück.
  Result.Whole := AFile.Whole or ABlock.IsFormat or (AFile.OldLines = nil) or (AFile.NewLines = nil);
  // Daten haben statt ihrer Zeilen eine leere: So bleibt erkennbar, ob die Datei neu, gelöscht oder geändert ist.
  if not AFile.Whole or (AFile.OldLines = nil) or (AFile.NewLines = nil) then
  begin
    Result.OldLines := Copy(AFile.OldLines, ABlock.OldStart, ABlock.OldCount);
    Result.NewLines := Copy(AFile.NewLines, ABlock.NewStart, ABlock.NewCount);
  end;
end;

/// <summary>Geänderte Abschnitte der Datei AFile, die nur als Ganzes der Block ABlock ist; ABlock selbst, wenn es eine
/// Fassung nicht gibt oder sie keinen lesbaren Text hat.</summary>
function SectionsOf(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock):
  TArray<TBreakingChangeBlock>;
var
  mHunk: TTextLineHunk;
  mSection: TBreakingChangeBlock;
begin
  Result := nil;
  if not AFile.Whole and (AFile.OldLines <> nil) and (AFile.NewLines <> nil) then
  begin
    for mHunk in TTextDiff.Hunks(AFile.OldLines, AFile.NewLines) do
    begin
      mSection := ABlock;
      mSection.OldStart := mHunk.OldStart;
      mSection.OldCount := mHunk.OldCount;
      mSection.NewStart := mHunk.NewStart;
      mSection.NewCount := mHunk.NewCount;
      Result := Result + [mSection];
    end;
  end;
  if Result = nil then
  begin
    Result := [ABlock];
  end;
end;

function TBreakingChangeRunner.PlacesOfBlock(AIndex: Integer): TArray<TBreakingChangePlace>;
var
  mBlock: TBreakingChangeBlock;
  mFile: TBreakingChangeFile;
  mFormats: TBreakingChangeFormats;
  mSections: TArray<TBreakingChangeBlock>;
  mSection: Integer;
begin
  mBlock := FCopy.Blocks[AIndex];
  mFile := FCopy.Files[mBlock.FileIndex];
  mFormats := FCopy.Formats[mBlock.FileIndex];
  mSections := [mBlock];
  if (mBlock.OldCount = Length(mFile.OldLines)) and (mBlock.NewCount = Length(mFile.NewLines)) then
  begin
    mSections := SectionsOf(mFile, mBlock);
  end;
  Result := nil;
  SetLength(Result, Length(mSections));
  for mSection := 0 to High(mSections) do
  begin
    Result[mSection] := PlaceOf(mFile, mSections[mSection]);
    Result[mSection].FormatChanged := mBlock.IsFormat or (not Result[mSection].Whole and not mFile.OwnFormat and
      mFormats.Changed);
    if mBlock.IsFormat then
    begin
      Result[mSection].OldFormat := TBreakingChangeFormats.Text(mFormats.Old);
      Result[mSection].NewFormat := TBreakingChangeFormats.Text(mFormats.New);
    end;
  end;
end;

procedure TBreakingChangeRunner.AddCause(const ACulprits: TArray<Integer>);
var
  mCulprit: Integer;
  mBlock: Integer;
begin
  for mCulprit in ACulprits do
  begin
    for mBlock in FGroups[FCandidates[mCulprit]] do
    begin
      Inc(FReport.CauseBlocks);
      FReport.Places := FReport.Places + PlacesOfBlock(mBlock);
    end;
  end;
end;

procedure TBreakingChangeRunner.Search;
var
  mFound: TBreakingChangeResult;
begin
  mFound := SearchCandidates;
  if (mFound.Ending = TBreakingChangeEnd.BaseNotGreen) and (Length(FCandidates) < Length(FGroups)) then
  begin
    FCandidates := AllOf(Length(FGroups));
    mFound := SearchCandidates;
  end;
  FReport.Status := cEndings[mFound.Ending];
  if (FReport.Status = TBreakingChangeStatus.Found) or ((FReport.Status in cUnfinished) and
    (Length(mFound.Culprits) < Length(FCandidates))) then
  begin
    AddCause(mFound.Culprits);
  end;
end;

function TBreakingChangeRunner.Execute: TBreakingChangeReport;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  if Resolve and LoadChanges then
  begin
    if FReport.Blocks = 0 then
    begin
      FReport.Status := TBreakingChangeStatus.NoChanges;
    end
    else if IsCancelled then
    begin
      // Auch die Vorauswahl eines Probelaufs kann abgebrochen sein; ihre Zahlen gelten dann nicht.
      FReport.Status := TBreakingChangeStatus.Cancelled;
    end
    else if FRequest.DryRun then
    begin
      FReport.Status := TBreakingChangeStatus.DryRun;
    end
    else if not Assigned(FHost.Probe) then
    begin
      FReport.Status := TBreakingChangeStatus.Unavailable;
    end
    else
    begin
      Search;
    end;
  end;
  FReport.Seconds := mWatch.ElapsedMilliseconds div cMsPerSecond;
  Result := FReport;
end;

{ TBreakingChanges }

class function TBreakingChanges.Run(const ARequest: TBreakingChangeRequest; const AHost: TBreakingChangeHost):
  TBreakingChangeReport;
var
  mRunner: TBreakingChangeRunner;
begin
  mRunner := TBreakingChangeRunner.Create(ARequest, AHost);
  try
    Result := mRunner.Execute;
  finally
    mRunner.Free;
  end;
end;

class function TBreakingChanges.EstimatedRuns(AGroups: Integer): Integer;
var
  mLeft: Integer;
  mHalvings: Integer;
begin
  mHalvings := 0;
  mLeft := AGroups;
  while mLeft > 1 do
  begin
    Inc(mHalvings);
    mLeft := (mLeft + 1) div 2;
  end;
  Result := cFixedRuns + (cRunsPerTwoHalvings * mHalvings + 1) div 2;
end;

/// <summary>Letzter Lauf ohne Ergebnis (nicht gebaut, Test nicht gelaufen)?</summary>
function LastUnresolved(const AReport: TBreakingChangeReport): Boolean;
begin
  Result := (AReport.Steps <> nil) and
    (AReport.Steps[High(AReport.Steps)].Outcome = TBreakingChangeOutcome.Unresolved);
end;

/// <summary>Erste Zeile des Berichts je Ausgang.</summary>
function HeadLine(const AReport: TBreakingChangeReport): string;
begin
  Result := '';
  case AReport.Status of
    TBreakingChangeStatus.Found:
      Result := cTexts[TBreakingChangeText.Cause].Fmt([AReport.CauseBlocks, Length(AReport.Steps),
        TSearchDuration.Text(AReport.Seconds)]);
    TBreakingChangeStatus.DryRun:
      Result := cTexts[TBreakingChangeText.DryRun].Fmt([AReport.Blocks, AReport.Files, AReport.Base,
        AReport.Candidates, AReport.Groups, AReport.EstimatedRuns]);
    TBreakingChangeStatus.NoChanges:
      Result := cTexts[TBreakingChangeText.NoChanges].Fmt([AReport.Base]);
    TBreakingChangeStatus.NotRed:
      if LastUnresolved(AReport) then
      begin
        Result := cTexts[TBreakingChangeText.NotBuildable].Text;
      end
      else
      begin
        Result := cTexts[TBreakingChangeText.NotRed].Text;
      end;
    TBreakingChangeStatus.Flaky:
      Result := cTexts[TBreakingChangeText.Flaky].Text;
    TBreakingChangeStatus.BaseNotGreen:
      if LastUnresolved(AReport) then
      begin
        Result := cTexts[TBreakingChangeText.BaseNotBuildable].Fmt([AReport.Base]);
      end
      else
      begin
        Result := cTexts[TBreakingChangeText.BaseNotGreen].Fmt([AReport.Base]);
      end;
    TBreakingChangeStatus.RunLimit:
      Result := cTexts[TBreakingChangeText.RunLimit].Fmt([Length(AReport.Steps)]);
    TBreakingChangeStatus.Cancelled:
      Result := cTexts[TBreakingChangeText.Cancelled].Text;
    TBreakingChangeStatus.Unavailable:
      Result := cTexts[TBreakingChangeText.Unavailable].Text;
    TBreakingChangeStatus.Failed:
      Result := AReport.Error;
  end;
end;

/// <summary>Sätze, die zur Ursache in AReport gehören: Dateien, deren Format sich auch geändert hat, ohne dass es für
/// sich zu prüfen war, und dass es eine zweite Ursache geben kann; nil ohne Ursache.</summary>
function NotesOf(const AReport: TBreakingChangeReport): TArray<string>;
var
  mPlace: TBreakingChangePlace;
  mFiles: TArray<string>;
begin
  Result := nil;
  mFiles := nil;
  for mPlace in AReport.Places do
  begin
    if mPlace.FormatChanged and not mPlace.Whole and not MatchStr(mPlace.FileName, mFiles) then
    begin
      mFiles := mFiles + [mPlace.FileName];
    end;
  end;
  if mFiles <> nil then
  begin
    Result := [cTexts[TBreakingChangeText.FormatChanged].Fmt([string.Join(', ', mFiles)])];
  end;
  if AReport.Status = TBreakingChangeStatus.Found then
  begin
    Result := Result + [cTexts[TBreakingChangeText.OtherCause].Text];
  end;
end;

/// <summary>Aussage für JSON: erste Zeile des Berichts und die Sätze zur Ursache in einer Zeile.</summary>
function MessageOf(const AReport: TBreakingChangeReport): string;
var
  mNotes: TArray<string>;
begin
  Result := HeadLine(AReport);
  mNotes := NotesOf(AReport);
  if mNotes <> nil then
  begin
    Result := Result.TrimRight([':', '.']) + '. ' + string.Join(' ', mNotes);
  end;
end;

/// <summary>Zeilen einer Seite eines Blocks mit dem Zeichen AMark davor, höchstens cMaxTextLines.</summary>
procedure AddSide(ATarget: TStrings; const AMark: string; const ALines: TArray<string>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to Min(High(ALines), cMaxTextLines - 1) do
  begin
    ATarget.Add('  ' + AMark + ' ' + ALines[mIndex]);
  end;
  if Length(ALines) > cMaxTextLines then
  begin
    ATarget.Add('  ' + AMark + ' ' + cTexts[TBreakingChangeText.More].Fmt([Length(ALines) - cMaxTextLines]));
  end;
end;

/// <summary>Was mit der ganzen Datei von APlace geschah.</summary>
function WholeText(const APlace: TBreakingChangePlace): string;
begin
  if APlace.NewFormat <> '' then
  begin
    Result := cTexts[TBreakingChangeText.FormatBlock].Fmt([APlace.OldFormat, APlace.NewFormat]);
  end
  else if (APlace.OldLines = nil) = (APlace.NewLines = nil) then
  begin
    Result := cTexts[TBreakingChangeText.Whole].Text;
  end
  else if APlace.OldLines = nil then
  begin
    Result := cTexts[TBreakingChangeText.NewFile].Text;
  end
  else
  begin
    Result := cTexts[TBreakingChangeText.DeletedFile].Text;
  end;
end;

/// <summary>Stellen mit Datei, Zeile und Vergleich.</summary>
procedure AddPlaces(ATarget: TStrings; const APlaces: TArray<TBreakingChangePlace>);
var
  mPlace: TBreakingChangePlace;
begin
  for mPlace in APlaces do
  begin
    ATarget.Add(Format('  %s:%d', [mPlace.FileName, mPlace.Line]));
    if mPlace.Whole then
    begin
      ATarget.Add('  ' + WholeText(mPlace));
    end;
    // Daten haben keinen lesbaren Text.
    if string.Join('', mPlace.OldLines + mPlace.NewLines) <> '' then
    begin
      AddSide(ATarget, '-', mPlace.OldLines);
      AddSide(ATarget, '+', mPlace.NewLines);
    end;
  end;
end;

/// <summary>Zeilen der Läufe mit Ergebnis.</summary>
procedure AddSteps(ATarget: TStrings; const AReport: TBreakingChangeReport);
var
  mIndex: Integer;
  mStep: TBreakingChangeStep;
  mLine: string;
begin
  if AReport.Steps = nil then
  begin
    Exit;
  end;
  ATarget.Add(cTexts[TBreakingChangeText.Runs].Fmt([Length(AReport.Steps), TSearchDuration.Text(AReport.Seconds)]));
  for mIndex := 0 to High(AReport.Steps) do
  begin
    mStep := AReport.Steps[mIndex];
    mLine := cTexts[TBreakingChangeText.Step].Fmt([mIndex + 1, mStep.Reverted, AReport.Blocks,
      cTexts[cOutcomeTexts[mStep.Outcome]].Text]);
    if mStep.Detail <> '' then
    begin
      mLine := mLine + ' – ' + TTextLines.ShortLine(mStep.Detail, cMaxDetail);
    end;
    ATarget.Add(mLine);
  end;
end;

class function TBreakingChanges.Text(const AReport: TBreakingChangeReport): string;
var
  mLines: TStringList;
  mNote: string;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(HeadLine(AReport));
    if (AReport.Status = TBreakingChangeStatus.DryRun) and (AReport.EstimatedSeconds > 0) then
    begin
      mLines.Add(cTexts[TBreakingChangeText.Duration].Fmt([TSearchDuration.Text(AReport.EstimatedSeconds)]));
    end;
    if (AReport.Status in cUnfinished) and (AReport.Places <> nil) then
    begin
      mLines.Add(cTexts[TBreakingChangeText.Narrowed].Fmt([AReport.CauseBlocks, AReport.Blocks]));
    end;
    AddPlaces(mLines, AReport.Places);
    for mNote in NotesOf(AReport) do
    begin
      mLines.Add(mNote);
    end;
    AddSteps(mLines, AReport);
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
  end;
end;

/// <summary>Stellen als JSON-Liste.</summary>
procedure AddPlacesJson(ARoot: TJSONObject; const APlaces: TArray<TBreakingChangePlace>);
var
  mList: TJSONArray;
  mItem: TJSONObject;
  mPlace: TBreakingChangePlace;
begin
  mList := TJSONArray.Create;
  ARoot.AddPair('cause', mList);
  for mPlace in APlaces do
  begin
    mItem := TJSONObject.Create;
    mList.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'file', mPlace.FileName);
    TJsonBuild.AddNumber(mItem, 'line', mPlace.Line);
    mItem.AddPair('old', TJsonBuild.Strings(mPlace.OldLines));
    mItem.AddPair('new', TJsonBuild.Strings(mPlace.NewLines));
    if mPlace.Whole then
    begin
      mItem.AddPair('wholeFile', TJSONBool.Create(True));
    end;
    TJsonBuild.AddFlag(mItem, 'formatChanged', mPlace.FormatChanged);
    TJsonBuild.AddText(mItem, 'oldFormat', mPlace.OldFormat);
    TJsonBuild.AddText(mItem, 'newFormat', mPlace.NewFormat);
  end;
end;

/// <summary>Läufe als JSON-Liste.</summary>
procedure AddStepsJson(ARoot: TJSONObject; const ASteps: TArray<TBreakingChangeStep>);
var
  mList: TJSONArray;
  mItem: TJSONObject;
  mStep: TBreakingChangeStep;
begin
  mList := TJSONArray.Create;
  ARoot.AddPair('runs', mList);
  for mStep in ASteps do
  begin
    mItem := TJSONObject.Create;
    mList.AddElement(mItem);
    TJsonBuild.AddNumber(mItem, 'reverted', mStep.Reverted);
    TJsonBuild.AddText(mItem, 'outcome', cOutcomeNames[mStep.Outcome]);
    TJsonBuild.AddText(mItem, 'detail', mStep.Detail);
    TJsonBuild.AddNumber(mItem, 'seconds', mStep.Seconds);
  end;
end;

class function TBreakingChanges.Json(const AReport: TBreakingChangeReport): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    TJsonBuild.AddText(mRoot, 'status', cStatusNames[AReport.Status]);
    mRoot.AddPair('tests', TJsonBuild.Strings(AReport.Tests));
    TJsonBuild.AddText(mRoot, 'base', AReport.Base);
    TJsonBuild.AddNumber(mRoot, 'files', AReport.Files);
    TJsonBuild.AddNumber(mRoot, 'blocks', AReport.Blocks);
    TJsonBuild.AddNumber(mRoot, 'candidates', AReport.Candidates);
    TJsonBuild.AddNumber(mRoot, 'groups', AReport.Groups);
    TJsonBuild.AddNumber(mRoot, 'estimatedRuns', AReport.EstimatedRuns);
    TJsonBuild.AddNumber(mRoot, 'estimatedSeconds', AReport.EstimatedSeconds);
    AddPlacesJson(mRoot, AReport.Places);
    TJsonBuild.AddNumber(mRoot, 'causeBlocks', AReport.CauseBlocks);
    AddStepsJson(mRoot, AReport.Steps);
    TJsonBuild.AddNumber(mRoot, 'seconds', AReport.Seconds);
    TJsonBuild.AddText(mRoot, 'message', MessageOf(AReport));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.BreakingChange', cTexts);

end.
