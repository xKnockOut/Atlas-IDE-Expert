/// <summary>get_merge_risks und --merge-risks: Fehler, die erst beim Zusammenführen zweier Branches
/// entstehen.</summary>
/// <remarks>
/// Host-Rolle Core: MCP-Werkzeug get_merge_risks und Kommandozeile --merge-risks (#3637). Findet Fehler, die erst beim
/// Zusammenführen zweier Branches entstehen, ohne Textkonflikt: Probe-Zusammenführung mit git merge-tree --write-tree
/// (Git ab 2.38), ohne Arbeitskopie, Index oder Branches anzufassen. Geprüft werden die Units, die eine der beiden
/// Seiten seit dem Abzweig geändert oder gelöscht hat, und ihre Nutzer bis zur Tiefe depth, je auf beiden Spitzen und
/// im zusammengeführten Stand; gemeldet wird nur, was auf keiner Spitze allein auftritt, mit dem jüngsten Commit der
/// Gegenseite, der den Namen geändert hat. Units mit Textkonflikt werden genannt und nicht geprüft, ihre Nutzer auch
/// nicht (ohne die Unit sagt die Prüfung nichts).
/// Die Prüfung je Stand übernimmt der Host (TMergeRiskCheck). Git über denselben Runner wie check_ci (TCheckCiGit,
/// ProcessGit nimmt auch Exit-Code 1 an), nur lesende Befehle:
///   git version                                                Version (ab 2.38)
///   git rev-parse --show-toplevel                              Wurzel
///   git rev-parse --show-prefix                                Lage des Ordners darin
///   git rev-parse --verify --quiet &lt;Stand&gt;^{commit}            Branch und Ziel
///   git merge-base &lt;Branch&gt; &lt;Ziel&gt;                             Abzweig
///   git merge-tree --write-tree --name-only --no-messages &lt;Branch&gt; &lt;Ziel&gt;   Baum und Textkonflikte
///   git diff --name-only --no-renames &lt;Abzweig&gt; &lt;Seite&gt; -- :(icase)*.pas   geänderte und gelöschte Units
///   git grep --no-color -l -i -w -F -e &lt;Unit&gt; … &lt;Baum&gt; -- :(icase)*.pas   Nutzer
///   git show &lt;Stand&gt;:&lt;Pfad&gt;                                    Text einer Unit
///   git rev-parse --verify --quiet &lt;Stand&gt;:&lt;Pfad&gt;              gibt es die Unit, die show nicht lesen
///   konnte? Dann ist der Lauf gescheitert; sonst geht sie als fehlend an die Prüfung
///   git diff -M --name-status --diff-filter=R &lt;Seite&gt; &lt;Baum&gt; -- :(icase)*.pas   auf der Gegenseite
///   umbenannte Units: Ihre Befunde sind im zusammengeführten Stand dieselben unter neuem Pfad
///   git log -n 1 --no-renames --format=%h%x09%s --pickaxe-regex -S\b&lt;Name&gt;\b &lt;Abzweig&gt;..&lt;Seite&gt; --
///   :(icase)*.pas                                              Commit der Gegenseite
///   git log -n 1 --no-renames --format=%h%x09%s -G\b&lt;Name&gt;\b &lt;Abzweig&gt;..&lt;Seite&gt; -- :(icase)*.pas
///   dasselbe, wenn sich die Zahl der Vorkommen nicht ändert (neue Signatur in derselben Zeile)
/// (Wortsuche wie search_history, TTextHistory.WordArguments und ChangedLineArguments)
/// ProcessGit ergänzt vorn --no-optional-locks und core.quotepath=off (Pfade mit Umlauten unverändert) und liest
/// Quelltexte in Windows-1252 wie UTF-8.</remarks>
unit Core.MergeRisks;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Core.CheckCi;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang: geprüft, Git zu alt, Fehler (kein Repository, unbekannter Stand).</summary>
  TMergeRiskStatus = (Done, OldGit, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Unit eines Stands: Pfad relativ zur Wurzel mit "/", vollständiger Dateiname und Text ohne BOM; eine im
  /// Stand fehlende Unit ist mit Missing dabei.</summary>
  TMergeRiskUnit = record
    /// <summary>Pfad relativ zur Wurzel mit „/“.</summary>
    Path: string;
    /// <summary>Vollständiger Dateiname in der Arbeitskopie.</summary>
    FileName: string;
    /// <summary>Text im Stand, ohne BOM.</summary>
    Text: string;
    /// <summary>Die Unit gibt es in diesem Stand nicht (gelöscht, umbenannt oder erst auf der anderen Seite neu).
    /// </summary>
    Missing: Boolean;
  end;

  /// <summary>Befund einer Prüfung; Commit und CommitTitle nur bei neuen Befunden mit gefundenem Commit.</summary>
  TMergeRiskFinding = record
    /// <summary>Pfad wie in TMergeRiskUnit.Path.</summary>
    Path: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>Kennung der Prüfregel.</summary>
    Rule: string;
    /// <summary>Betroffener Name (für den Abgleich, ohne Related auch für die Suche nach dem Commit).</summary>
    Name: string;
    /// <summary>Meldung der Regel.</summary>
    Message: string;
    /// <summary>Namen für die Suche nach dem Commit in dieser Reihenfolge; leer = Name.</summary>
    Related: TArray<string>;
    /// <summary>Kurzer Commit der Gegenseite; leer = nicht gefunden.</summary>
    Commit: string;
    /// <summary>Erste Zeile seiner Nachricht.</summary>
    CommitTitle: string;
  end;

  /// <summary>Prüft die Units eines Stands zusammen; fehlende (Missing) gelten dabei als nicht vorhanden. False, wenn
  /// die Prüfung nicht aussagekräftig ist (ohne RTL).</summary>
  TMergeRiskCheck = reference to function(const AUnits: TArray<TMergeRiskUnit>;
    out AFindings: TArray<TMergeRiskFinding>): Boolean;

  /// <summary>Was die Suche von außen braucht.</summary>
  TMergeRiskHost = record
    /// <summary>Startet Git im Ordner des Repositorys.</summary>
    Git: TCheckCiGit;
    /// <summary>Prüft die Units eines Stands zusammen; nil = nur Textkonflikte.</summary>
    Check: TMergeRiskCheck;
  end;

  /// <summary>Was geprüft wird: Repository, Branch, Ziel und Tiefe.</summary>
  TMergeRiskRequest = record
    /// <summary>Ordner im Repository.</summary>
    Folder: string;
    /// <summary>Eigener Branch; '' = aktueller (HEAD).</summary>
    Branch: string;
    /// <summary>Ziel; '' = MainBranch, sonst der erste vorhandene von origin/HEAD, origin/main, origin/master, main,
    /// master.</summary>
    Target: string;
    /// <summary>Hauptbranch des Projekts (vcs.projects) als Vorgabe für das Ziel, origin/&lt;MainBranch&gt; vor dem
    /// lokalen Branch; '' = unbekannt.</summary>
    MainBranch: string;
    /// <summary>Ebenen der Nutzer geänderter Units (0 bis 3).</summary>
    Depth: Integer;
  end;

  /// <summary>Ergebnis eines Laufs für Text und JSON.</summary>
  TMergeRiskResult = record
    /// <summary>Ist die Prüfung gelaufen?</summary>
    Status: TMergeRiskStatus;
    /// <summary>Name des eigenen Branches; ohne Branch der kurze Commit.</summary>
    Branch: string;
    /// <summary>Name des Ziels, wie Git ihn gefunden hat.</summary>
    Target: string;
    /// <summary>Commit des Abzweigs (merge-base).</summary>
    Base: string;
    /// <summary>Verwendete Ebenen der Nutzer.</summary>
    Depth: Integer;
    /// <summary>Commits des Branches seit dem Abzweig.</summary>
    BranchCommits: Integer;
    /// <summary>Commits des Ziels seit dem Abzweig.</summary>
    TargetCommits: Integer;
    /// <summary>Dateien mit Textkonflikt (alle Arten).</summary>
    Conflicts: TArray<string>;
    /// <summary>Geprüfte Units, sortiert.</summary>
    Checked: TArray<string>;
    /// <summary>Weitere Units, die der Lauf wegen TMergeRisks.cMaxUnits nicht geprüft hat; deren eigene Nutzer sind
    /// nicht mitgezählt.</summary>
    Omitted: Integer;
    /// <summary>Befunde nur im zusammengeführten Stand.</summary>
    Findings: TArray<TMergeRiskFinding>;
    /// <summary>False, wenn nur Textkonflikte geprüft sind (Index ohne die Unit System).</summary>
    CheckAvailable: Boolean;
    /// <summary>Dauer des Laufs.</summary>
    Milliseconds: Int64;
    /// <summary>Ausgabe von git version bei OldGit.</summary>
    GitVersion: string;
    /// <summary>Meldung bei Failed.</summary>
    Error: string;
  end;

  /// <summary>Prüfung auf Merge-Risiken und ihr Bericht.</summary>
  TMergeRisks = class
  public const
    /// <summary>Größte Zahl der Ebenen.</summary>
    cMaxDepth = 3;
    /// <summary>So viele Units prüft ein Lauf höchstens.</summary>
    cMaxUnits = 200;
  public
    /// <summary>Prüft nach ARequest; Fehler stehen im Ergebnis (Status Failed), nie als Ausnahme.</summary>
    class function Run(const ARequest: TMergeRiskRequest; const AHost: TMergeRiskHost): TMergeRiskResult; static;
    /// <summary>Kann diese Ausgabe von git version merge-tree --write-tree (ab 2.38)?</summary>
    class function GitSupported(const AVersionText: string): Boolean; static;
    /// <summary>Bericht als Text in der aktuellen Sprache.</summary>
    class function Text(const AResult: TMergeRiskResult): string; static;
    /// <summary>Bericht als JSON mit denselben Angaben.</summary>
    class function Json(const AResult: TMergeRiskResult): string; static;
    /// <summary>Git über ARunner: True bei Exit-Code 0 und 1 (merge-tree mit Konflikt, grep ohne Treffer) mit
    /// stdout, sonst False mit stderr.</summary>
    class function ProcessGit(const ARunner: IAtlasVcsRunner; const AGit: string): TCheckCiGit; static;
  end;

implementation

uses
  Atlas.Text.Encoding,
  Atlas.Text.Json,
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,
  System.Math,
  Atlas.Text.Lines,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.History.TextSearch,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte des Berichts.</summary>
  TMergeRiskText = (Header, NoConflicts, Conflicts, NoFindings, Findings, Commit, Checked, Omitted, NoCheck, OldGit,
    NoRepository, UnknownRef, NoTarget, NoBase, GitFailed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMergeRiskText] of TAtlasText = (
    (De: '%s (%d Commits) gegen %s (%d Commits seit dem Abzweig)';
    En: '%s (%d commits) against %s (%d commits since the branch point)'),
    (De: 'Textkonflikte: keine'; En: 'Text conflicts: none'),
    (De: 'Textkonflikte in %d Dateien (nicht geprüft): %s'; En: 'Text conflicts in %d files (not checked): %s'),
    (De: 'Keine neuen Fehler nach dem Zusammenführen.'; En: 'No new errors after the merge.'),
    (De: 'Neue Fehler erst nach dem Zusammenführen: %d'; En: 'New errors only after the merge: %d'),
    (De: '    Commit %s „%s“'; En: '    Commit %s "%s"'),
    (De: 'Geprüft: %d Units (geänderte beider Seiten und Nutzer bis Tiefe %d), %d ms';
    En: 'Checked: %d units (changed on either side and users up to depth %d), %d ms'),
    (De: 'Nicht geprüft: weitere %d Units (höchstens %d je Lauf); dort kann es neue Fehler geben.';
    En: 'Not checked: another %d units (at most %d per run); they may contain new errors.'),
    (De: 'Namensprüfung nicht möglich: Der Index kennt die Unit System (RTL) nicht. Gemeldet sind nur die ' +
    'Textkonflikte.';
    En: 'Name check not possible: the index does not know the unit System (RTL). Only the text conflicts are ' +
    'reported.'),
    (De: 'get_merge_risks braucht Git ab 2.38 (git merge-tree --write-tree); vorhanden: %s. Git aktualisieren.';
    En: 'get_merge_risks needs Git 2.38 or later (git merge-tree --write-tree); found: %s. Update Git.'),
    (De: 'Kein Git-Repository: %s'; En: 'Not a Git repository: %s'),
    (De: 'Unbekannter Stand: %s'; En: 'Unknown revision: %s'),
    (De: 'Kein Ziel gefunden (%s); das Ziel angeben.'; En: 'No target found (%s); pass the target.'),
    (De: '%s und %s haben keinen gemeinsamen Abzweig.'; En: '%s and %s have no common branch point.'),
    (De: 'git %s gescheitert: %s'; En: 'git %s failed: %s'));

  cStatusNames: array[TMergeRiskStatus] of string = ('done', 'oldGit', 'failed');
  cMinMajor = 2;
  cMinMinor = 38;
  cGitTimeoutMs = 2 * 60 * 1000;
  /// <summary>Pfadangabe für Git: Units in jeder Schreibweise der Endung (.pas, .PAS).</summary>
  cPascalFiles = ':(icase)*.pas';
  cByteOrderMark = #$FEFF;
  /// <summary>Hauptversion und Nebenversion in der Ausgabe von git version.</summary>
  cVersionParts = 2;

/// <summary>Nicht leere Zeilen von AText ohne Zeilenende.</summary>
function LinesOf(const AText: string): TArray<string>;
var
  mLine: string;
begin
  Result := nil;
  for mLine in TTextLines.SplitAtLineFeed(AText) do
  begin
    if Trim(mLine) <> '' then
    begin
      Result := Result + [TTextLines.StripTrailingCr(mLine)];
    end;
  end;
end;

/// <summary>Stände, die ohne angegebenes Ziel der Reihe nach versucht werden.</summary>
function TargetCandidates(const AMainBranch: string): TArray<string>;
begin
  Result := nil;
  if AMainBranch <> '' then
  begin
    Result := ['origin/' + AMainBranch, AMainBranch];
  end;
  // Server vor lokal: Der lokale Hauptbranch kann hinter dem Server liegen, in den zusammengeführt wird.
  Result := Result + ['origin/HEAD', 'origin/main', 'origin/master', 'main', 'master'];
end;

/// <summary>Unit-Name aus einem Pfad mit "/": Dateiname ohne .pas.</summary>
function UnitNameOf(const APath: string): string;
begin
  Result := ChangeFileExt(APath.Substring(APath.LastIndexOf('/') + 1), '');
end;

/// <summary>Schlüssel für den Abgleich der Befunde zwischen den Ständen: APath ist der Pfad im zusammengeführten Stand;
/// ohne Zeile, die sich verschieben kann.</summary>
function KeyOf(const AFinding: TMergeRiskFinding; const APath: string): string;
begin
  Result := LowerCase(APath + #9 + AFinding.Rule + #9 + AFinding.Name + #9 + AFinding.Message);
end;

/// <summary>Steht AItem in AItems (Groß-/Kleinschreibung zählt)?</summary>
function Contains(const AItems: TArray<string>; const AItem: string): Boolean;
var
  mItem: string;
begin
  for mItem in AItems do
  begin
    if mItem = AItem then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>AFolder ohne den Unterordner APrefix ("Src/" laut git rev-parse --show-prefix), in der Schreibweise von
/// AFolder; '', wenn AFolder nicht damit endet (Verknüpfung in einen Unterordner).</summary>
function WithoutPrefix(const AFolder, APrefix: string): string;
var
  mFolder: string;
begin
  mFolder := AFolder.Replace('\', '/').TrimRight(['/']) + '/';
  if not SameFileName(Copy(mFolder, Length(mFolder) - Length(APrefix), MaxInt), '/' + APrefix) then
  begin
    Exit('');
  end;
  Result := Copy(mFolder, 1, Length(mFolder) - Length(APrefix) - 1);
end;

type
  /// <summary>Commit der Gegenseite zu einem Namen; Hash '' = keiner gefunden.</summary>
  TMergeRiskCommit = record
    /// <summary>Kurzer Hash.</summary>
    Hash: string;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Title: string;
  end;

  /// <summary>Ein Lauf von get_merge_risks mit Zwischenständen.</summary>
  TMergeRiskRun = class
  private
    FRequest: TMergeRiskRequest;
    FHost: TMergeRiskHost;
    FRoot: string;
    /// <summary>Wurzel der Arbeitskopie in der Schreibweise von TMergeRiskRequest.Folder, wie die Dateinamen im Index;
    /// ohne sie die von Git.</summary>
    FWorkingRoot: string;
    FBranchRev: string;
    FTargetRev: string;
    FTree: string;
    FBranchChanged: TArray<string>;
    FTargetChanged: TArray<string>;
    /// <summary>Units, die im zusammengeführten Stand anders heißen als auf einer Seite, je Seite.</summary>
    FBranchRenames, FTargetRenames: TArray<TChangedFile>;
    /// <summary>Seite, Tabulator und Name → gefundener Commit, auch „keiner“.</summary>
    FCommits: TDictionary<string, TMergeRiskCommit>;
    FResult: TMergeRiskResult;
    /// <summary>Erste Zeile der Ausgabe; '' bei einem Fehler.</summary>
    function FirstLine(const AArgs: TArray<string>): string;
    /// <summary>Status Failed mit der Meldung AText; immer False.</summary>
    function Fail(AText: TMergeRiskText; const AArgs: array of const): Boolean;
    /// <summary>Kann Git merge-tree --write-tree? Sonst Status OldGit.</summary>
    function CheckVersion: Boolean;
    /// <summary>Wurzel des Repositorys, Name und Commit des Branches.</summary>
    function ResolveBranch: Boolean;
    /// <summary>Name und Commit des Ziels, ohne Angabe nach den Vorgaben.</summary>
    function ResolveTarget: Boolean;
    /// <summary>Abzweig und Zahl der Commits je Seite.</summary>
    function ResolveBase: Boolean;
    /// <summary>Probe-Zusammenführung: Baum und Textkonflikte.</summary>
    function ProbeMerge: Boolean;
    /// <summary>Dateien, die ARev seit dem Abzweig geändert hat.</summary>
    function ChangedOn(const ARev: string; out AChanged: TArray<string>): Boolean;
    /// <summary>Nimmt APath in ASet auf, ist dort schon alles belegt (TMergeRisks.cMaxUnits), in AOmitted; False, wenn
    /// APath nicht neu in ASet steht.</summary>
    function AddUnit(ASet, AOmitted: TList<string>; const APath: string): Boolean;
    /// <summary>Ergänzt ASet um die Units, die seine Units im zusammengeführten Baum verwenden; False, wenn die Suche
    /// scheitert.</summary>
    function AddUsers(ASet, AOmitted: TList<string>): Boolean;
    /// <summary>Units für die Prüfung: geänderte beider Seiten und ihre Nutzer, ohne die mit Textkonflikt.</summary>
    function CollectUnits: Boolean;
    /// <summary>Texte der zu prüfenden Units im Stand ARev; dort fehlende mit Missing, False bei einer nicht lesbaren.
    /// </summary>
    function UnitsAt(const ARev: string; out AUnits: TArray<TMergeRiskUnit>): Boolean;
    /// <summary>Befunde im Stand ARev; False, wenn die Prüfung nicht aussagekräftig oder eine Unit nicht lesbar ist.
    /// </summary>
    function FindingsAt(const ARev: string; out AFindings: TArray<TMergeRiskFinding>): Boolean;
    /// <summary>Units, die der zusammengeführte Stand gegenüber ASide umbenannt hat; False bei einem Fehler.</summary>
    function RenamesFrom(const ASide: string; out ARenames: TArray<TChangedFile>): Boolean;
    /// <summary>Jüngster Commit von ASide seit dem Abzweig nach der Auswahl APickaxe; False ohne Treffer.</summary>
    function TakeCommit(const ASide: string; const APickaxe: TArray<string>; out ACommit: TMergeRiskCommit): Boolean;
    /// <summary>Jüngster Commit von ASide seit dem Abzweig, der AName geändert hat; je Seite und Name nur einmal
    /// gesucht.</summary>
    function CommitOf(const ASide, AName: string): TMergeRiskCommit;
    /// <summary>Seiten, auf denen der Commit zu einem Befund in APath (zusammengeführter Stand) zu suchen ist, in
    /// dieser Reihenfolge.</summary>
    function SidesOf(const APath: string): TArray<string>;
    /// <summary>Sucht den Commit der Gegenseite, der den ersten der Namen aus AFinding.Related (ohne: Name) geändert
    /// hat.</summary>
    procedure FindCommit(var AFinding: TMergeRiskFinding);
    /// <summary>Behält die Befunde, die nur der zusammengeführte Stand hat, und sucht ihre Commits.</summary>
    procedure Compare;
  public
    /// <summary>Lauf nach ARequest mit Git und Prüfung aus AHost.</summary>
    constructor Create(const ARequest: TMergeRiskRequest; const AHost: TMergeRiskHost);
    /// <summary>Gibt die gemerkten Commits frei.</summary>
    destructor Destroy; override;
    /// <summary>Führt alle Schritte aus, bis einer scheitert.</summary>
    function Execute: TMergeRiskResult;
  end;

constructor TMergeRiskRun.Create(const ARequest: TMergeRiskRequest; const AHost: TMergeRiskHost);
begin
  inherited Create;
  FRequest := ARequest;
  FHost := AHost;
  FResult := Default(TMergeRiskResult);
  FResult.Depth := ARequest.Depth;
  FCommits := TDictionary<string, TMergeRiskCommit>.Create;
end;

destructor TMergeRiskRun.Destroy;
begin
  FCommits.Free;
  inherited;
end;

function TMergeRiskRun.FirstLine(const AArgs: TArray<string>): string;
var
  mOutput: string;
  mLines: TArray<string>;
begin
  Result := '';
  if FHost.Git(FRoot, AArgs, mOutput) then
  begin
    mLines := LinesOf(mOutput);
    if mLines <> nil then
    begin
      Result := Trim(mLines[0]);
    end;
  end;
end;

function TMergeRiskRun.Fail(AText: TMergeRiskText; const AArgs: array of const): Boolean;
begin
  FResult.Status := TMergeRiskStatus.Failed;
  FResult.Error := cTexts[AText].Fmt(AArgs);
  Result := False;
end;

function TMergeRiskRun.CheckVersion: Boolean;
var
  mReason, mPrefix: string;
begin
  if not FHost.Git(FRequest.Folder, ['rev-parse', '--show-toplevel'], FRoot) or (Trim(FRoot) = '') then
  begin
    mReason := '';
    if Trim(FRoot) <> '' then
    begin
      mReason := ' (' + Trim(TTextLines.SplitAtLineFeed(Trim(FRoot))[0]) + ')';
    end;
    Exit(Fail(TMergeRiskText.NoRepository, [FRequest.Folder + mReason]));
  end;
  FRoot := Trim(FRoot);
  FWorkingRoot := '';
  if FHost.Git(FRequest.Folder, ['rev-parse', '--show-prefix'], mPrefix) then
  begin
    FWorkingRoot := WithoutPrefix(FRequest.Folder, Trim(mPrefix));
  end;
  if FWorkingRoot = '' then
  begin
    FWorkingRoot := FRoot;
  end;
  FResult.GitVersion := FirstLine(['version']);
  Result := TMergeRisks.GitSupported(FResult.GitVersion);
  if not Result then
  begin
    FResult.Status := TMergeRiskStatus.OldGit;
  end;
end;

function TMergeRiskRun.ResolveBranch: Boolean;
var
  mSpec: string;
begin
  mSpec := Trim(FRequest.Branch);
  FResult.Branch := mSpec;
  if mSpec = '' then
  begin
    mSpec := 'HEAD';
    FResult.Branch := FirstLine(['rev-parse', '--abbrev-ref', 'HEAD']);
    if FResult.Branch = 'HEAD' then
    begin
      // Kein Branch ausgecheckt: Der Commit sagt mehr als HEAD.
      FResult.Branch := FirstLine(['rev-parse', '--short', 'HEAD']);
    end;
  end;
  FBranchRev := FirstLine(['rev-parse', '--verify', '--quiet', mSpec + '^{commit}']);
  Result := (FBranchRev <> '') or Fail(TMergeRiskText.UnknownRef, [mSpec]);
end;

function TMergeRiskRun.ResolveTarget: Boolean;
var
  mCandidates: TArray<string>;
  mCandidate: string;
begin
  FResult.Target := Trim(FRequest.Target);
  if FResult.Target <> '' then
  begin
    FTargetRev := FirstLine(['rev-parse', '--verify', '--quiet', FResult.Target + '^{commit}']);
    Exit((FTargetRev <> '') or Fail(TMergeRiskText.UnknownRef, [FResult.Target]));
  end;
  mCandidates := TargetCandidates(Trim(FRequest.MainBranch));
  for mCandidate in mCandidates do
  begin
    FTargetRev := FirstLine(['rev-parse', '--verify', '--quiet', mCandidate + '^{commit}']);
    if FTargetRev <> '' then
    begin
      FResult.Target := mCandidate;
      Exit(True);
    end;
  end;
  Result := Fail(TMergeRiskText.NoTarget, [string.Join(', ', mCandidates)]);
end;

function TMergeRiskRun.ResolveBase: Boolean;
begin
  FResult.Base := FirstLine(['merge-base', FBranchRev, FTargetRev]);
  if FResult.Base = '' then
  begin
    Exit(Fail(TMergeRiskText.NoBase, [FResult.Branch, FResult.Target]));
  end;
  FResult.BranchCommits := StrToIntDef(FirstLine(['rev-list', '--count', FResult.Base + '..' + FBranchRev]), 0);
  FResult.TargetCommits := StrToIntDef(FirstLine(['rev-list', '--count', FResult.Base + '..' + FTargetRev]), 0);
  Result := True;
end;

function TMergeRiskRun.ProbeMerge: Boolean;
var
  mArgs, mLines: TArray<string>;
  mOutput: string;
begin
  mArgs := ['merge-tree', '--write-tree', '--name-only', '--no-messages', FBranchRev, FTargetRev];
  if not FHost.Git(FRoot, mArgs, mOutput) or (LinesOf(mOutput) = nil) then
  begin
    Exit(Fail(TMergeRiskText.GitFailed, [string.Join(' ', mArgs), Trim(mOutput)]));
  end;
  mLines := LinesOf(mOutput);
  FTree := Trim(mLines[0]);
  FResult.Conflicts := Copy(mLines, 1, Length(mLines) - 1);
  Result := True;
end;

function TMergeRiskRun.ChangedOn(const ARev: string; out AChanged: TArray<string>): Boolean;
var
  mArgs: TArray<string>;
  mOutput: string;
begin
  mArgs := ['diff', '--name-only', '--no-renames', FResult.Base, ARev, '--', cPascalFiles];
  Result := FHost.Git(FRoot, mArgs, mOutput) or Fail(TMergeRiskText.GitFailed, [string.Join(' ', mArgs),
    Trim(mOutput)]);
  AChanged := LinesOf(mOutput);
end;

function TMergeRiskRun.AddUnit(ASet, AOmitted: TList<string>; const APath: string): Boolean;
begin
  Result := False;
  if ASet.Contains(APath) or AOmitted.Contains(APath) or Contains(FResult.Conflicts, APath) then
  begin
    Exit;
  end;
  Result := ASet.Count < TMergeRisks.cMaxUnits;
  if Result then
  begin
    ASet.Add(APath);
  end
  else
  begin
    AOmitted.Add(APath);
  end;
end;

function TMergeRiskRun.AddUsers(ASet, AOmitted: TList<string>): Boolean;
var
  mFrontier, mFound: TArray<string>;
  mArgs: TArray<string>;
  mLevel: Integer;
  mPath, mLine, mOutput: string;
begin
  Result := True;
  mFrontier := ASet.ToArray;
  for mLevel := 1 to Min(FRequest.Depth, TMergeRisks.cMaxDepth) do
  begin
    mArgs := ['grep', '--no-color', '-l', '-i', '-w', '-F'];
    for mPath in mFrontier do
    begin
      mArgs := mArgs + ['-e', UnitNameOf(mPath)];
    end;
    if mFrontier = nil then
    begin
      Exit;
    end;
    if not FHost.Git(FRoot, mArgs + [FTree, '--', cPascalFiles], mOutput) then
    begin
      Exit(Fail(TMergeRiskText.GitFailed, ['grep', Trim(mOutput)]));
    end;
    mFound := nil;
    for mLine in LinesOf(mOutput) do
    begin
      mPath := mLine.Substring(Length(FTree) + 1);
      if AddUnit(ASet, AOmitted, mPath) then
      begin
        mFound := mFound + [mPath];
      end;
    end;
    mFrontier := mFound;
  end;
end;

function TMergeRiskRun.CollectUnits: Boolean;
var
  mSet, mOmitted: TList<string>;
  mPath: string;
begin
  mOmitted := nil;
  mSet := TList<string>.Create;
  try
    mOmitted := TList<string>.Create;
    for mPath in FBranchChanged + FTargetChanged do
    begin
      AddUnit(mSet, mOmitted, mPath);
    end;
    Result := AddUsers(mSet, mOmitted);
    mSet.Sort(TComparer<string>.Construct(
      function(const ALeft, ARight: string): Integer
      begin
        Result := CompareStr(ALeft, ARight);
      end));
    FResult.Checked := mSet.ToArray;
    FResult.Omitted := mOmitted.Count;
  finally
    mOmitted.Free;
    mSet.Free;
  end;
end;

function TMergeRiskRun.UnitsAt(const ARev: string; out AUnits: TArray<TMergeRiskUnit>): Boolean;
var
  mPath, mText: string;
  mUnit: TMergeRiskUnit;
begin
  Result := True;
  AUnits := nil;
  for mPath in FResult.Checked do
  begin
    mUnit := Default(TMergeRiskUnit);
    mUnit.Path := mPath;
    mUnit.FileName := (FWorkingRoot + '/' + mPath).Replace('/', PathDelim);
    if FHost.Git(FRoot, ['show', ARev + ':' + mPath], mText) then
    begin
      if mText.StartsWith(cByteOrderMark) then
      begin
        mText := mText.Substring(1);
      end;
      mUnit.Text := mText;
    end
    // In einem Stand darf die Unit fehlen (gelöscht, dort noch nicht neu); gibt es sie, wäre der Bericht ohne sie
    // falsch.
    else if FirstLine(['rev-parse', '--verify', '--quiet', ARev + ':' + mPath]) <> '' then
    begin
      Exit(Fail(TMergeRiskText.GitFailed, ['show ' + ARev + ':' + mPath, Trim(mText)]));
    end
    else
    begin
      mUnit.Missing := True;
    end;
    AUnits := AUnits + [mUnit];
  end;
end;

function TMergeRiskRun.FindingsAt(const ARev: string; out AFindings: TArray<TMergeRiskFinding>): Boolean;
var
  mUnits: TArray<TMergeRiskUnit>;
begin
  AFindings := nil;
  Result := Assigned(FHost.Check) and UnitsAt(ARev, mUnits) and FHost.Check(mUnits, AFindings);
end;

/// <summary>Pfad im zusammengeführten Stand zum Pfad APath einer Seite mit den Umbenennungen ARenames.</summary>
function MergedPath(const ARenames: TArray<TChangedFile>; const APath: string): string;
var
  mFile: TChangedFile;
begin
  for mFile in ARenames do
  begin
    if mFile.OldPath = APath then
    begin
      Exit(mFile.Path);
    end;
  end;
  Result := APath;
end;

/// <summary>Pfad auf einer Seite mit den Umbenennungen ARenames zum Pfad APath im zusammengeführten Stand.</summary>
function PathOnSide(const ARenames: TArray<TChangedFile>; const APath: string): string;
var
  mFile: TChangedFile;
begin
  for mFile in ARenames do
  begin
    if mFile.Path = APath then
    begin
      Exit(mFile.OldPath);
    end;
  end;
  Result := APath;
end;

function TMergeRiskRun.RenamesFrom(const ASide: string; out ARenames: TArray<TChangedFile>): Boolean;
var
  mArgs: TArray<string>;
  mOutput: string;
begin
  mArgs := ['diff', '-M', '--name-status', '--diff-filter=R', ASide, FTree, '--', cPascalFiles];
  Result := FHost.Git(FRoot, mArgs, mOutput) or Fail(TMergeRiskText.GitFailed, [string.Join(' ', mArgs),
    Trim(mOutput)]);
  ARenames := nil;
  if Result then
  begin
    ARenames := TChangedFiles.ParseChanges(LinesOf(mOutput));
  end;
end;

function TMergeRiskRun.TakeCommit(const ASide: string; const APickaxe: TArray<string>;
  out ACommit: TMergeRiskCommit): Boolean;
var
  mLine: string;
  mTab: Integer;
begin
  ACommit := Default(TMergeRiskCommit);
  mLine := FirstLine(TArray<string>.Create('log', '-n', '1', '--no-renames', '--format=%h%x09%s') + APickaxe +
    [FResult.Base + '..' + ASide, '--', cPascalFiles]);
  mTab := mLine.IndexOf(#9);
  Result := mTab > 0;
  if Result then
  begin
    ACommit.Hash := mLine.Substring(0, mTab);
    ACommit.Title := mLine.Substring(mTab + 1);
  end;
end;

function TMergeRiskRun.CommitOf(const ASide, AName: string): TMergeRiskCommit;
var
  mKey: string;
begin
  // Git sucht den Namen mit Groß-/Kleinschreibung, also gehört sie zum Schlüssel.
  mKey := ASide + #9 + AName;
  if FCommits.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  if not TakeCommit(ASide, TTextHistory.WordArguments(AName), Result) then
  begin
    TakeCommit(ASide, TTextHistory.ChangedLineArguments(AName), Result);
  end;
  FCommits.Add(mKey, Result);
end;

function TMergeRiskRun.SidesOf(const APath: string): TArray<string>;
var
  mOnBranch, mOnTarget: Boolean;
begin
  mOnBranch := Contains(FBranchChanged, PathOnSide(FBranchRenames, APath));
  mOnTarget := Contains(FTargetChanged, PathOnSide(FTargetRenames, APath));
  if mOnBranch and not mOnTarget then
  begin
    Result := [FTargetRev];
  end
  else if mOnTarget and not mOnBranch then
  begin
    Result := [FBranchRev];
  end
  else
  begin
    Result := [FTargetRev, FBranchRev];
  end;
end;

procedure TMergeRiskRun.FindCommit(var AFinding: TMergeRiskFinding);
var
  mNames: TArray<string>;
  mSide, mName: string;
  mCommit: TMergeRiskCommit;
begin
  mNames := AFinding.Related;
  if (mNames = nil) and (AFinding.Name <> '') then
  begin
    mNames := [AFinding.Name];
  end;
  for mSide in SidesOf(AFinding.Path) do
  begin
    for mName in mNames do
    begin
      mCommit := CommitOf(mSide, mName);
      if mCommit.Hash <> '' then
      begin
        AFinding.Commit := mCommit.Hash;
        AFinding.CommitTitle := mCommit.Title;
        Exit;
      end;
    end;
  end;
end;

procedure TMergeRiskRun.Compare;
var
  mBranch, mTarget, mMerged: TArray<TMergeRiskFinding>;
  mKnown: TDictionary<string, Boolean>;
  mFinding: TMergeRiskFinding;
begin
  FResult.CheckAvailable := FindingsAt(FTree, mMerged) and FindingsAt(FBranchRev, mBranch) and
    FindingsAt(FTargetRev, mTarget) and
    ((mMerged = nil) or RenamesFrom(FBranchRev, FBranchRenames) and RenamesFrom(FTargetRev, FTargetRenames));
  if not FResult.CheckAvailable then
  begin
    Exit;
  end;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mFinding in mBranch do
    begin
      mKnown.AddOrSetValue(KeyOf(mFinding, MergedPath(FBranchRenames, mFinding.Path)), True);
    end;
    for mFinding in mTarget do
    begin
      mKnown.AddOrSetValue(KeyOf(mFinding, MergedPath(FTargetRenames, mFinding.Path)), True);
    end;
    for mFinding in mMerged do
    begin
      if not mKnown.ContainsKey(KeyOf(mFinding, mFinding.Path)) then
      begin
        FResult.Findings := FResult.Findings + [mFinding];
        FindCommit(FResult.Findings[High(FResult.Findings)]);
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

function TMergeRiskRun.Execute: TMergeRiskResult;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  if CheckVersion and ResolveBranch and ResolveTarget and ResolveBase and ProbeMerge and
    ChangedOn(FBranchRev, FBranchChanged) and ChangedOn(FTargetRev, FTargetChanged) and CollectUnits then
  begin
    Compare;
  end;
  FResult.Milliseconds := mWatch.ElapsedMilliseconds;
  Result := FResult;
end;

{ TMergeRisks }

class function TMergeRisks.Run(const ARequest: TMergeRiskRequest; const AHost: TMergeRiskHost): TMergeRiskResult;
var
  mRun: TMergeRiskRun;
begin
  mRun := TMergeRiskRun.Create(ARequest, AHost);
  try
    Result := mRun.Execute;
  finally
    mRun.Free;
  end;
end;

class function TMergeRisks.GitSupported(const AVersionText: string): Boolean;
var
  mParts: TArray<string>;
  mMajor, mMinor: Integer;
begin
  mParts := AVersionText.Substring(AVersionText.LastIndexOf(' ') + 1).Split(['.']);
  if (Length(mParts) < cVersionParts) or not TryStrToInt(mParts[0], mMajor) or not TryStrToInt(mParts[1], mMinor) then
  begin
    Exit(False);
  end;
  Result := (mMajor > cMinMajor) or ((mMajor = cMinMajor) and (mMinor >= cMinMinor));
end;

/// <summary>Zeilen der Befunde: Datei:Zeile, Regel, Meldung und der Commit der Gegenseite.</summary>
procedure AddFindingLines(ALines: TStrings; const AResult: TMergeRiskResult);
var
  mFinding: TMergeRiskFinding;
begin
  if AResult.Findings = nil then
  begin
    ALines.Add(cTexts[TMergeRiskText.NoFindings].Text);
    Exit;
  end;
  ALines.Add(cTexts[TMergeRiskText.Findings].Fmt([Length(AResult.Findings)]));
  for mFinding in AResult.Findings do
  begin
    ALines.Add(Format('  %s:%d  %s  %s', [mFinding.Path, mFinding.Line, mFinding.Rule, mFinding.Message]));
    if mFinding.Commit <> '' then
    begin
      ALines.Add(cTexts[TMergeRiskText.Commit].Fmt([mFinding.Commit, mFinding.CommitTitle]));
    end;
  end;
end;

class function TMergeRisks.Text(const AResult: TMergeRiskResult): string;
var
  mLines: TStringList;
begin
  if AResult.Status = TMergeRiskStatus.OldGit then
  begin
    Exit(cTexts[TMergeRiskText.OldGit].Fmt([AResult.GitVersion]));
  end;
  if AResult.Status = TMergeRiskStatus.Failed then
  begin
    Exit(AResult.Error);
  end;
  mLines := TStringList.Create;
  try
    mLines.Add(cTexts[TMergeRiskText.Header].Fmt([AResult.Branch, AResult.BranchCommits, AResult.Target,
      AResult.TargetCommits]));
    if AResult.Conflicts = nil then
    begin
      mLines.Add(cTexts[TMergeRiskText.NoConflicts].Text);
    end
    else
    begin
      mLines.Add(cTexts[TMergeRiskText.Conflicts].Fmt([Length(AResult.Conflicts),
        string.Join(', ', AResult.Conflicts)]));
    end;
    if AResult.CheckAvailable then
    begin
      AddFindingLines(mLines, AResult);
    end
    else
    begin
      mLines.Add(cTexts[TMergeRiskText.NoCheck].Text);
    end;
    mLines.Add(cTexts[TMergeRiskText.Checked].Fmt([Length(AResult.Checked), AResult.Depth, AResult.Milliseconds]));
    if AResult.Omitted > 0 then
    begin
      mLines.Add(cTexts[TMergeRiskText.Omitted].Fmt([AResult.Omitted, cMaxUnits]));
    end;
    Result := TrimRight(mLines.Text);
  finally
    mLines.Free;
  end;
end;

/// <summary>Befunde als JSON-Liste.</summary>
function FindingsJson(const AFindings: TArray<TMergeRiskFinding>): TJSONArray;
var
  mFinding: TMergeRiskFinding;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mFinding in AFindings do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'path', mFinding.Path);
    TJsonBuild.AddNumber(mItem, 'line', mFinding.Line);
    TJsonBuild.AddText(mItem, 'rule', mFinding.Rule);
    TJsonBuild.AddText(mItem, 'name', mFinding.Name);
    TJsonBuild.AddText(mItem, 'message', mFinding.Message);
    TJsonBuild.AddText(mItem, 'commit', mFinding.Commit);
    TJsonBuild.AddText(mItem, 'commitTitle', mFinding.CommitTitle);
  end;
end;

class function TMergeRisks.Json(const AResult: TMergeRiskResult): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    TJsonBuild.AddText(mRoot, 'status', cStatusNames[AResult.Status]);
    TJsonBuild.AddText(mRoot, 'branch', AResult.Branch);
    TJsonBuild.AddText(mRoot, 'target', AResult.Target);
    TJsonBuild.AddText(mRoot, 'base', AResult.Base);
    // AddNumber und AddFlag lassen 0 und false weg; hier sind sie Auskünfte (nichts geändert, nicht geprüft).
    mRoot.AddPair('branchCommits', TJSONNumber.Create(AResult.BranchCommits));
    mRoot.AddPair('targetCommits', TJSONNumber.Create(AResult.TargetCommits));
    mRoot.AddPair('conflicts', TJsonBuild.Strings(AResult.Conflicts));
    mRoot.AddPair('checked', TJsonBuild.Strings(AResult.Checked));
    mRoot.AddPair('omitted', TJSONNumber.Create(AResult.Omitted));
    mRoot.AddPair('checkAvailable', TJSONBool.Create(AResult.CheckAvailable));
    mRoot.AddPair('findings', FindingsJson(AResult.Findings));
    TJsonBuild.AddNumber(mRoot, 'milliseconds', AResult.Milliseconds);
    if AResult.Status <> TMergeRiskStatus.Done then
    begin
      TJsonBuild.AddText(mRoot, 'message', Text(AResult));
    end
    else if not AResult.CheckAvailable then
    begin
      TJsonBuild.AddText(mRoot, 'message', cTexts[TMergeRiskText.NoCheck].Text);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TMergeRisks.ProcessGit(const ARunner: IAtlasVcsRunner; const AGit: string): TCheckCiGit;
begin
  Result :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mRun: TAtlasVcsRunResult;
    begin
      // Pfade mit Umlauten unverändert (UTF-8), keine Sperren im Repository, Commit-Texte in UTF-8.
      mRun := ARunner.Run(AGit, TArray<string>.Create('--no-optional-locks', '-c', 'core.quotepath=off', '-c',
        'i18n.logOutputEncoding=UTF-8') + AArgs, ARoot, cGitTimeoutMs);
      Result := (mRun.Outcome = TAtlasVcsOutcome.Ok) and (mRun.ExitCode in [0, 1]);
      // Nicht TEncoding.UTF8: Das wirft in Delphi bei Quelltexten in Windows-1252 (EEncodingError).
      AOutput := TTextEncodingProbe.DecodeMixedLines(mRun.Output);
      if not Result then
      begin
        AOutput := TCheckCi.FailureOf(mRun, AGit, cGitTimeoutMs);
      end;
    end;
end;

initialization
  TAtlasTextTables.Add('Core.MergeRisks', cTexts);

end.
