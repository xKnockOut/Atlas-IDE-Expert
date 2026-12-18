/// <summary>Branch-Übersicht mit Aufräumen gemergter Branches (Git und SVN) ohne Prozesse und ohne VCL: Stand je
/// Branch, sichere Auswahl, Löschplan und Wiederherstellungsliste.</summary>
/// <remarks>
/// Branch-Übersicht (#2586), ohne Prozesse und ohne VCL. Die Aufrufe zum Lesen
/// baut diese Unit als Argumente, ausgeführt werden sie vom Aufrufer im
/// Hintergrund; die Ausgaben liest sie wieder ein.
/// Git (lokal, ohne Server):
///   for-each-ref --format=&lt;cGitRefFormat&gt; refs/heads refs/remotes
///     Branch, Spitze, Zeit, aktueller Branch, Upstream „gone“
///   worktree list --porcelain           Worktrees (nie still gelöscht)
///   rev-list --left-right --count &lt;Basis&gt;...&lt;Ref&gt; --   voraus/zurück
///   merge-tree --write-tree --no-messages &lt;Basis&gt; &lt;Ref&gt; und
///   rev-parse --verify --quiet &lt;Basis&gt;^{tree}
///     gleicher Baum = „gleichwertig enthalten“ (Squash- und Rebase-Merge)
/// SVN (mit dem Server):
///   Ort der Branches aus vcs.branch.svn.location ohne das letzte Stück
///   {name} bzw. {kennung} (TAtlasSvnLayout), nicht fest ^/branches.
///   mergeinfo --show-revs eligible ^/&lt;Branch&gt;@ ^/&lt;Hauptbranch&gt;@
///     noch nicht übernommene Revisionen (voraus); umgekehrt (zurück).
///     Keine = gemergt. Ohne Merge-Tracking übernommene Branches bleiben
///     „nicht gemergt“; geraten wird nicht.
/// Aufräumen: gelöscht wird nur, was ganz in der Basis liegt; gesperrt sind der
/// aktuelle Branch, der Hauptbranch, Branches in einem Worktree, nicht
/// gemergte und unbekannte. „Gleichwertig enthalten“ braucht eine eigene
/// Bestätigung (dann git branch -D) und wird nie vorausgewählt; entfernte
/// Git-Branches nur mit „Entfernte auch“. Die Schritte (TAtlasVcsBranchStep)
/// laufen über IAtlasVcsBranching.RunStep und stehen vorher in der Vorschau;
/// die Wiederherstellungsliste nennt je Branch die letzte Spitze und den
/// Befehl, der ihn wiederherstellt.</remarks>
unit Atlas.VersionControl.Repository.BranchCleanup;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

{$SCOPEDENUMS ON}
type
  /// <summary>Stand eines Branchs gegenüber der Basis. Contained: alle Commits liegen in der Basis. Equivalent: die
  /// Commits fehlen, ihr Inhalt steckt aber in der Basis (Squash- oder Rebase-Merge). Unmerged: Commits fehlen.
  /// Unknown: nicht ermittelt.</summary>
  TAtlasVcsBranchMergeState = (Unknown, Contained, Equivalent, Unmerged);

  /// <summary>Warum ein Branch nicht gelöscht wird; None = löschbar.</summary>
  TAtlasVcsCleanupBlock = (None, Current, Main, Worktree, Unmerged, Unknown, Equivalent, RemoteNotIncluded,
    UnsafeName);
{$SCOPEDENUMS OFF}

type

  /// <summary>Ein Branch der Übersicht.</summary>
  TAtlasVcsBranchStatus = record
    /// <summary>Git: Kurzname ("feature/x" bzw. "origin/feature/x"). SVN: Name unter dem Ort der Branches.
    /// </summary>
    Name: string;
    /// <summary>Git: Name ohne Remote. SVN: wie Name.</summary>
    LocalName: string;
    /// <summary>Git: Remote-Branch (refs/remotes). SVN: immer True (liegt auf dem Server).</summary>
    Remote: Boolean;
    /// <summary>Git: Remote eines entfernten Branchs ("origin"); sonst ''.</summary>
    RemoteName: string;
    /// <summary>Die Arbeitskopie steht auf diesem Branch.</summary>
    Current: Boolean;
    /// <summary>Git: der verfolgte Branch ist auf dem Server gelöscht (nur ein Hinweis, nie Grund zum Löschen).
    /// </summary>
    Gone: Boolean;
    /// <summary>Ordner eines anderen Worktrees bzw. einer Arbeitskopie auf diesem Branch; '' ohne.</summary>
    Worktree: string;
    /// <summary>Git: Hash der Spitze. SVN: letzte Revision.</summary>
    Tip: string;
    /// <summary>Zeitpunkt des letzten Commits (UTC); 0 unbekannt.</summary>
    TipDate: TDateTime;
    /// <summary>Commits bzw. Revisionen voraus und zurück gegenüber der Basis; -1 unbekannt.</summary>
    Ahead: Integer;
    Behind: Integer;
    State: TAtlasVcsBranchMergeState;
  end;

  /// <summary>Eintrag aus git worktree list --porcelain.</summary>
  TAtlasVcsWorktree = record
    Path: string;
    /// <summary>Kurzname des Branchs; '' bei losgelöstem HEAD.</summary>
    Branch: string;
  end;

  /// <summary>Auswahl zum Löschen samt Optionen.</summary>
  TAtlasVcsCleanupRequest = record
    Kind: TAtlasVcsKind;
    /// <summary>Gewählte Branches.</summary>
    Branches: TArray<TAtlasVcsBranchStatus>;
    /// <summary>Hauptbranch (Git: Kurzname ohne Remote, SVN: Name des Hauptbranchs), nie löschbar.</summary>
    Main: string;
    /// <summary>Git: „Entfernte auch“.</summary>
    IncludeRemote: Boolean;
    /// <summary>Git: eigene Bestätigung für gleichwertig enthaltene Branches (git branch -D).</summary>
    ConfirmEquivalent: Boolean;
    /// <summary>SVN: Ort der Branches ohne "^/" (SvnBranchesFolder).</summary>
    SvnFolder: string;
    /// <summary>SVN: Nachricht für svn delete mit {name}; '' = "Branch &lt;Name&gt;".</summary>
    Message: string;
  end;

  TAtlasVcsBranchCleanup = class
  public const
    /// <summary>Format für git for-each-ref: voller Name, Spitze, Zeit (Unix), Upstream-Stand, "*" für HEAD.</summary>
    cGitRefFormat = '%(refname)%00%(objectname)%00%(committerdate:unix)%00%(upstream:track,nobracket)%00%(HEAD)';
  public
    /// <summary>Argumente für git for-each-ref mit cGitRefFormat.</summary>
    class function GitRefsArguments: TArray<string>; static;
    /// <summary>Ausgabe von GitRefsArguments; origin/HEAD, Tags und unlesbare Zeilen entfallen.</summary>
    class function ParseGitRefs(const AText: string): TArray<TAtlasVcsBranchStatus>; static;
    /// <summary>Argumente für git worktree list --porcelain.</summary>
    class function GitWorktreeArguments: TArray<string>; static;
    /// <summary>Ausgabe von git worktree list --porcelain.</summary>
    class function ParseWorktrees(const AText: string): TArray<TAtlasVcsWorktree>; static;
    /// <summary>Lokale Branches, die in einem anderen Worktree als ARoot ausgecheckt sind, bekommen dessen Ordner.
    /// </summary>
    class procedure ApplyWorktrees(var ABranches: TArray<TAtlasVcsBranchStatus>;
      const AWorktrees: TArray<TAtlasVcsWorktree>; const ARoot: string); static;
    /// <summary>Argumente für git rev-list --left-right --count ABase...&lt;Ref von ABranch&gt;; leer bei
    /// unsicheren Namen. Auswerten mit TAtlasGitParser.ParseDistance.</summary>
    class function GitDistanceArguments(const ABase: string; const ABranch: TAtlasVcsBranchStatus)
      : TArray<string>; static;
    /// <summary>Argumente für git merge-tree --write-tree (git 2.38); leer bei unsicheren Namen.</summary>
    class function GitMergeTreeArguments(const ABase: string; const ABranch: TAtlasVcsBranchStatus)
      : TArray<string>; static;
    /// <summary>Argumente für den Baum der Basis (rev-parse); leer bei unsicherem Namen.</summary>
    class function GitBaseTreeArguments(const ABase: string): TArray<string>; static;
    /// <summary>Ausgabe von merge-tree ohne Konflikt mit demselben Baum wie die Basis: gleichwertig enthalten.
    /// </summary>
    class function EquivalentTree(const AMergeTree, ABaseTree: string): Boolean; static;
    /// <summary>Stand aus dem Vorsprung (-1 unbekannt) und der Gleichwertigkeit.</summary>
    class function StateOf(AAhead: Integer; AEquivalent: Boolean): TAtlasVcsBranchMergeState; static;
    /// <summary>SVN: Ort der Branches ohne "^/" aus dem Muster vcs.branch.svn.location (letztes Stück {name} bzw.
    /// {kennung}) und dem Pfad der Arbeitskopie; False ohne Layout, bei anderem Muster oder unsicherem Ort.
    /// </summary>
    class function SvnBranchesFolder(const APattern, ARelativeUrl: string; out AFolder: string): Boolean; static;
    /// <summary>Argumente für svn mergeinfo --show-revs eligible von ASource nach ATarget (Pfade ohne "^/"); leer
    /// bei unsicheren Pfaden.</summary>
    class function SvnEligibleArguments(const ASource, ATarget: string): TArray<string>; static;
    /// <summary>Anzahl Revisionen aus der Ausgabe von svn mergeinfo --show-revs; -1 bei unlesbarer Ausgabe.
    /// </summary>
    class function ParseEligible(const AText: string): Integer; static;
    /// <summary>Warum ABranch mit den Optionen aus ARequest nicht gelöscht wird; None = löschbar.</summary>
    class function Block(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest)
      : TAtlasVcsCleanupBlock; static;
    /// <summary>Vorauswahl für „Gemergte löschen“: nur ganz enthaltene, löschbare Branches.</summary>
    class function Preselected(const ABranch: TAtlasVcsBranchStatus;
      const ARequest: TAtlasVcsCleanupRequest): Boolean; static;
    /// <summary>Schritte zum Löschen der löschbaren Branches aus ARequest, in deren Reihenfolge; gesperrte
    /// fehlen.</summary>
    class function DeleteSteps(const ARequest: TAtlasVcsCleanupRequest): TArray<TAtlasVcsBranchStep>; static;
    /// <summary>Wiederherstellungsliste je gelöschtem Branch: Name, Tab, Spitze, Tab, Befehl.</summary>
    class function RestoreLines(const ARequest: TAtlasVcsCleanupRequest): TArray<string>; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Internals.SvnLayout,
  Atlas.VersionControl.Repository.Internals.Text;

const
  cHeads = 'refs/heads/';
  cRemotes = 'refs/remotes/';
  /// <summary>Felder je Zeile von cGitRefFormat.</summary>
  cRefFields = 5;
  cFieldName = 0;
  cFieldTip = 1;
  cFieldDate = 2;
  cFieldTrack = 3;
  cFieldHead = 4;
  cWorktree = 'worktree ';
  cWorktreeBranch = 'branch ';
  /// <summary>Befehle der Wiederherstellungsliste: SVN Quelle, Ziel, Name; Git push Remote, Spitze, Name; Git
  /// branch Name, Spitze.</summary>
  cRestoreSvn = 'svn copy %s %s -m "Restore %s"';
  cRestoreGitPush = 'git push %s %s:' + cHeads + '%s';
  cRestoreGitBranch = 'git branch %s %s';

/// <summary>Zeilen ohne Zeilenende (LF bzw. CRLF), leere entfallen. Sonst bleibt jede Zeile, wie sie ist: Felder
/// am Ende dürfen leer bzw. ein Leerzeichen sein.</summary>
function NonEmptyLines(const AText: string): TArray<string>;
var
  mLine: string;
begin
  Result := nil;
  for mLine in AText.Split([#10]) do
  begin
    if Trim(mLine) <> '' then
    begin
      Result := Result + [mLine.TrimRight([#13])];
    end;
  end;
end;

/// <summary>Name, der nicht als Option gelesen wird und keine Leer- oder Steuerzeichen hat (Basis wie "main" oder
/// "origin/main").</summary>
function SafeArgument(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := (AText <> '') and (AText[1] <> '-');
  for mChar in AText do
  begin
    if mChar <= ' ' then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Voller Ref eines Git-Branchs.</summary>
function GitRef(const ABranch: TAtlasVcsBranchStatus): string;
begin
  if ABranch.Remote then
  begin
    Result := cRemotes + ABranch.Name;
  end
  else
  begin
    Result := cHeads + ABranch.Name;
  end;
end;

/// <summary>Name, Kurzname und Remote aus dem vollen Ref; False für Tags, origin/HEAD und Unlesbares.</summary>
function ReadRefName(const ARef: string; var ABranch: TAtlasVcsBranchStatus): Boolean;
var
  mSlash: Integer;
begin
  if ARef.StartsWith(cHeads) then
  begin
    ABranch.Name := Copy(ARef, Length(cHeads) + 1, MaxInt);
    ABranch.LocalName := ABranch.Name;
    Exit(ABranch.Name <> '');
  end;
  Result := ARef.StartsWith(cRemotes) and not ARef.EndsWith('/HEAD');
  if Result then
  begin
    ABranch.Name := Copy(ARef, Length(cRemotes) + 1, MaxInt);
    mSlash := Pos('/', ABranch.Name);
    Result := mSlash > 1;
    ABranch.Remote := True;
    ABranch.RemoteName := Copy(ABranch.Name, 1, mSlash - 1);
    ABranch.LocalName := Copy(ABranch.Name, mSlash + 1, MaxInt);
    Result := Result and (ABranch.LocalName <> '');
  end;
end;

/// <summary>Eine Zeile von for-each-ref mit cGitRefFormat; False zum Überspringen.</summary>
function ReadRefLine(const ALine: string; out ABranch: TAtlasVcsBranchStatus): Boolean;
var
  mFields: TArray<string>;
  mSeconds: Int64;
begin
  ABranch := Default(TAtlasVcsBranchStatus);
  ABranch.Ahead := -1;
  ABranch.Behind := -1;
  mFields := ALine.Split([#0]);
  Result := (Length(mFields) >= cRefFields) and ReadRefName(mFields[cFieldName], ABranch);
  if Result then
  begin
    ABranch.Tip := Trim(mFields[cFieldTip]);
    mSeconds := StrToInt64Def(Trim(mFields[cFieldDate]), 0);
    if mSeconds > 0 then
    begin
      ABranch.TipDate := VcsUnixToDate(mSeconds);
    end;
    ABranch.Current := Trim(mFields[cFieldHead]) = '*';
    ABranch.Gone := Trim(mFields[cFieldTrack]) = 'gone';
  end;
end;

function SameFolder(const A, B: string): Boolean;
begin
  Result := SameFileName(VcsNormalizeDir(A), VcsNormalizeDir(B));
end;

/// <summary>Sperre aus dem Stand gegenüber der Basis und den Optionen.</summary>
function StateBlock(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest)
  : TAtlasVcsCleanupBlock;
begin
  Result := TAtlasVcsCleanupBlock.None;
  case ABranch.State of
    TAtlasVcsBranchMergeState.Contained:
      Result := TAtlasVcsCleanupBlock.None;
    TAtlasVcsBranchMergeState.Unknown:
      Result := TAtlasVcsCleanupBlock.Unknown;
    TAtlasVcsBranchMergeState.Unmerged:
      Result := TAtlasVcsCleanupBlock.Unmerged;
    TAtlasVcsBranchMergeState.Equivalent:
      if not ARequest.ConfirmEquivalent then
      begin
        Result := TAtlasVcsCleanupBlock.Equivalent;
      end;
  end;
  if (Result = TAtlasVcsCleanupBlock.None) and (ARequest.Kind = TAtlasVcsKind.Git) and ABranch.Remote and
    not ARequest.IncludeRemote then
  begin
    Result := TAtlasVcsCleanupBlock.RemoteNotIncluded;
  end;
end;

/// <summary>Löschbare Branches aus ARequest; SVN ohne Ort keine.</summary>
function Deletable(const ARequest: TAtlasVcsCleanupRequest): TArray<TAtlasVcsBranchStatus>;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := nil;
  if (ARequest.Kind = TAtlasVcsKind.None) or
    ((ARequest.Kind = TAtlasVcsKind.Svn) and not VcsSafeBranchName(ARequest.SvnFolder)) then
  begin
    Exit;
  end;
  for mBranch in ARequest.Branches do
  begin
    if TAtlasVcsBranchCleanup.Block(mBranch, ARequest) = TAtlasVcsCleanupBlock.None then
    begin
      Result := Result + [mBranch];
    end;
  end;
end;

/// <summary>SVN: Pfad des Branchs im Repository mit "^/" und leerer Peg-Revision bzw. ARevision.</summary>
function SvnUrl(const AFolder, AName, ARevision: string): string;
begin
  Result := '^/' + AFolder + '/' + AName + '@' + ARevision;
end;

function SvnMessage(const APattern, AName: string): string;
begin
  Result := Trim(StringReplace(APattern, '{name}', AName, [rfReplaceAll, rfIgnoreCase]));
  if Result = '' then
  begin
    Result := 'Branch ' + AName;
  end;
end;

/// <summary>Schritt zum Löschen eines Branchs.</summary>
function DeleteStep(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest)
  : TAtlasVcsBranchStep;
begin
  if ARequest.Kind = TAtlasVcsKind.Svn then
  begin
    Result := TAtlasVcsBranchStep.Make(['delete', SvnUrl(ARequest.SvnFolder, ABranch.Name, ''), '-m',
      SvnMessage(ARequest.Message, ABranch.Name)], True, True);
  end
  else if ABranch.Remote then
  begin
    Result := TAtlasVcsBranchStep.Make(['push', ABranch.RemoteName, '--delete', cHeads + ABranch.LocalName], True,
      True);
  end
  else if ABranch.State = TAtlasVcsBranchMergeState.Equivalent then
  begin
    // Nur mit eigener Bestätigung (ConfirmEquivalent): git branch -d lehnt nicht ganz enthaltene ab.
    Result := TAtlasVcsBranchStep.Make(['branch', '-D', ABranch.LocalName], False, False);
  end
  else
  begin
    Result := TAtlasVcsBranchStep.Make(['branch', '-d', ABranch.LocalName], False, False);
  end;
end;

/// <summary>Befehl, der einen gelöschten Branch wiederherstellt.</summary>
function RestoreCommand(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest): string;
begin
  if ARequest.Kind = TAtlasVcsKind.Svn then
  begin
    Result := Format(cRestoreSvn, [SvnUrl(ARequest.SvnFolder, ABranch.Name, ABranch.Tip),
      SvnUrl(ARequest.SvnFolder, ABranch.Name, ''), ABranch.Name]);
  end
  else if ABranch.Remote then
  begin
    Result := Format(cRestoreGitPush, [ABranch.RemoteName, ABranch.Tip, ABranch.LocalName]);
  end
  else
  begin
    Result := Format(cRestoreGitBranch, [ABranch.LocalName, ABranch.Tip]);
  end;
end;

{ TAtlasVcsBranchCleanup }

class function TAtlasVcsBranchCleanup.GitRefsArguments: TArray<string>;
begin
  Result := ['for-each-ref', '--format=' + cGitRefFormat, 'refs/heads', 'refs/remotes'];
end;

class function TAtlasVcsBranchCleanup.ParseGitRefs(const AText: string): TArray<TAtlasVcsBranchStatus>;
var
  mLine: string;
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := nil;
  for mLine in NonEmptyLines(AText) do
  begin
    if ReadRefLine(mLine, mBranch) then
    begin
      Result := Result + [mBranch];
    end;
  end;
end;

class function TAtlasVcsBranchCleanup.GitWorktreeArguments: TArray<string>;
begin
  Result := ['worktree', 'list', '--porcelain'];
end;

class function TAtlasVcsBranchCleanup.ParseWorktrees(const AText: string): TArray<TAtlasVcsWorktree>;
var
  mLine, mRef: string;
  mEntry: TAtlasVcsWorktree;
begin
  Result := nil;
  for mLine in NonEmptyLines(AText) do
  begin
    if mLine.StartsWith(cWorktree) then
    begin
      mEntry := Default(TAtlasVcsWorktree);
      mEntry.Path := Copy(mLine, Length(cWorktree) + 1, MaxInt);
      Result := Result + [mEntry];
    end
    else if mLine.StartsWith(cWorktreeBranch) and (Result <> nil) then
    begin
      mRef := Copy(mLine, Length(cWorktreeBranch) + 1, MaxInt);
      if mRef.StartsWith(cHeads) then
      begin
        Result[High(Result)].Branch := Copy(mRef, Length(cHeads) + 1, MaxInt);
      end;
    end;
  end;
end;

class procedure TAtlasVcsBranchCleanup.ApplyWorktrees(var ABranches: TArray<TAtlasVcsBranchStatus>;
  const AWorktrees: TArray<TAtlasVcsWorktree>; const ARoot: string);
var
  mIndex: Integer;
  mWorktree: TAtlasVcsWorktree;
begin
  for mIndex := 0 to High(ABranches) do
  begin
    if ABranches[mIndex].Remote then
    begin
      Continue;
    end;
    for mWorktree in AWorktrees do
    begin
      if (mWorktree.Branch = ABranches[mIndex].LocalName) and not SameFolder(mWorktree.Path, ARoot) then
      begin
        ABranches[mIndex].Worktree := mWorktree.Path;
      end;
    end;
  end;
end;

class function TAtlasVcsBranchCleanup.GitDistanceArguments(const ABase: string;
  const ABranch: TAtlasVcsBranchStatus): TArray<string>;
begin
  Result := nil;
  if SafeArgument(ABase) and VcsSafeBranchName(ABranch.Name) then
  begin
    Result := ['rev-list', '--left-right', '--count', ABase + '...' + GitRef(ABranch), '--'];
  end;
end;

class function TAtlasVcsBranchCleanup.GitMergeTreeArguments(const ABase: string;
  const ABranch: TAtlasVcsBranchStatus): TArray<string>;
begin
  Result := nil;
  if SafeArgument(ABase) and VcsSafeBranchName(ABranch.Name) then
  begin
    Result := ['merge-tree', '--write-tree', '--no-messages', ABase, GitRef(ABranch)];
  end;
end;

class function TAtlasVcsBranchCleanup.GitBaseTreeArguments(const ABase: string): TArray<string>;
begin
  Result := nil;
  if SafeArgument(ABase) then
  begin
    Result := ['rev-parse', '--verify', '--quiet', ABase + '^{tree}'];
  end;
end;

class function TAtlasVcsBranchCleanup.EquivalentTree(const AMergeTree, ABaseTree: string): Boolean;
var
  mLines, mBase: TArray<string>;
begin
  // Ohne Konflikt schreibt merge-tree mit --no-messages nur den Baum; jede weitere Zeile nennt Konflikte.
  mLines := NonEmptyLines(AMergeTree);
  mBase := NonEmptyLines(ABaseTree);
  Result := (Length(mLines) = 1) and (Length(mBase) = 1) and (Trim(mLines[0]) = Trim(mBase[0]));
end;

class function TAtlasVcsBranchCleanup.StateOf(AAhead: Integer; AEquivalent: Boolean): TAtlasVcsBranchMergeState;
begin
  if AAhead < 0 then
  begin
    Result := TAtlasVcsBranchMergeState.Unknown;
  end
  else if AAhead = 0 then
  begin
    Result := TAtlasVcsBranchMergeState.Contained;
  end
  else if AEquivalent then
  begin
    Result := TAtlasVcsBranchMergeState.Equivalent;
  end
  else
  begin
    Result := TAtlasVcsBranchMergeState.Unmerged;
  end;
end;

class function TAtlasVcsBranchCleanup.SvnBranchesFolder(const APattern, ARelativeUrl: string;
  out AFolder: string): Boolean;
var
  mPattern, mTail, mRoot: string;
  mSlash: Integer;
  mLayout: Boolean;
begin
  AFolder := '';
  mPattern := Trim(APattern);
  mSlash := mPattern.LastIndexOf('/') + 1;
  mTail := Copy(mPattern, mSlash + 1, MaxInt);
  if (mSlash = 0) or not (SameText(mTail, '{name}') or SameText(mTail, '{kennung}')) then
  begin
    Exit(False);
  end;
  mLayout := TAtlasSvnLayout.ProjectRoot(ARelativeUrl, mRoot);
  // Der Name ist nur Platzhalter für die Prüfung; das Muster ohne letztes Stück enthält ihn nicht mehr.
  Result := TAtlasSvnLayout.Resolve(Copy(mPattern, 1, mSlash - 1), mLayout, mRoot, 'x', '', AFolder);
end;

class function TAtlasVcsBranchCleanup.SvnEligibleArguments(const ASource, ATarget: string): TArray<string>;
begin
  Result := nil;
  if VcsSafeBranchName(ASource) and VcsSafeBranchName(ATarget) then
  begin
    Result := ['mergeinfo', '--show-revs', 'eligible', '^/' + ASource + '@', '^/' + ATarget + '@'];
  end;
end;

class function TAtlasVcsBranchCleanup.ParseEligible(const AText: string): Integer;
var
  mLine, mNumber: string;
  mRevision: Integer;
begin
  Result := 0;
  for mLine in NonEmptyLines(AText) do
  begin
    // "r48231", nicht vererbbare mit "*" dahinter.
    mNumber := Copy(Trim(mLine), 2, MaxInt);
    if mNumber.EndsWith('*') then
    begin
      SetLength(mNumber, Length(mNumber) - 1);
    end;
    if (Trim(mLine)[1] <> 'r') or not TryStrToInt(mNumber, mRevision) or (mRevision <= 0) then
    begin
      Exit(-1);
    end;
    Inc(Result);
  end;
end;

class function TAtlasVcsBranchCleanup.Block(const ABranch: TAtlasVcsBranchStatus;
  const ARequest: TAtlasVcsCleanupRequest): TAtlasVcsCleanupBlock;
begin
  if not VcsSafeBranchName(ABranch.Name) or not VcsSafeBranchName(ABranch.LocalName) or
    (ABranch.Remote and (ARequest.Kind = TAtlasVcsKind.Git) and not SafeArgument(ABranch.RemoteName)) then
  begin
    Result := TAtlasVcsCleanupBlock.UnsafeName;
  end
  else if ABranch.Current then
  begin
    Result := TAtlasVcsCleanupBlock.Current;
  end
  else if SameText(ABranch.LocalName, ARequest.Main) then
  begin
    Result := TAtlasVcsCleanupBlock.Main;
  end
  else if ABranch.Worktree <> '' then
  begin
    Result := TAtlasVcsCleanupBlock.Worktree;
  end
  else
  begin
    Result := StateBlock(ABranch, ARequest);
  end;
end;

class function TAtlasVcsBranchCleanup.Preselected(const ABranch: TAtlasVcsBranchStatus;
  const ARequest: TAtlasVcsCleanupRequest): Boolean;
begin
  Result := (ABranch.State = TAtlasVcsBranchMergeState.Contained) and
    (Block(ABranch, ARequest) = TAtlasVcsCleanupBlock.None);
end;

class function TAtlasVcsBranchCleanup.DeleteSteps(const ARequest: TAtlasVcsCleanupRequest)
  : TArray<TAtlasVcsBranchStep>;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := nil;
  for mBranch in Deletable(ARequest) do
  begin
    Result := Result + [DeleteStep(mBranch, ARequest)];
  end;
end;

class function TAtlasVcsBranchCleanup.RestoreLines(const ARequest: TAtlasVcsCleanupRequest): TArray<string>;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := nil;
  for mBranch in Deletable(ARequest) do
  begin
    Result := Result + [mBranch.Name + #9 + mBranch.Tip + #9 + RestoreCommand(mBranch, ARequest)];
  end;
end;

end.
