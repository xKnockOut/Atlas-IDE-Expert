/// <summary>Branch-Übersicht mit Aufräumen gemergter Branches (Git und SVN) ohne Prozesse und ohne VCL: Stand je
/// Branch, sichere Auswahl, Löschplan und Wiederherstellungsliste (#2586).</summary>
/// <remarks>
/// Die Aufrufe zum Lesen baut diese Unit als Argumente, ausgeführt werden sie vom Aufrufer im Hintergrund; die
/// Ausgaben liest sie wieder ein. Git (lokal, ohne Server):
///   for-each-ref --format=&lt;cGitRefFormat&gt; refs/heads refs/remotes
///     Branch, Spitze, Zeit, aktueller Branch, Upstream samt Stand, Autor
///   worktree list --porcelain           Worktrees (nie still gelöscht)
///   rev-list --left-right --count &lt;Basis&gt;...&lt;Ref&gt; --   voraus/zurück
///   merge-tree --write-tree --no-messages &lt;Basis&gt; &lt;Ref&gt; und
///   rev-parse --verify --quiet &lt;Basis&gt;^{tree}
///     gleicher Baum = „gleichwertig enthalten“ (Squash- und Rebase-Merge)
///   diff --name-only &lt;Basis&gt;...&lt;Ref&gt; --
///     leer = der Branch hat seine Arbeit zurückgenommen, die Basis enthält sie nicht (#4304)
/// SVN (mit dem Server):
///   Ort der Branches aus vcs.branch.svn.location ohne das letzte Stück
///   {name} bzw. {kennung} (TAtlasSvnLayout), nicht fest ^/branches.
///   mergeinfo --show-revs eligible ^/&lt;Branch&gt;@ ^/&lt;Hauptbranch&gt;@
///     noch nicht übernommene Revisionen (voraus); umgekehrt (zurück).
///     Keine = gemergt. Ohne Merge-Tracking übernommene Branches bleiben
///     „nicht gemergt“; geraten wird nicht.
///   log -q --stop-on-copy -l 2 ^/&lt;Branch&gt;@
///     nur die Revision des Anlegens = Unused: Auch ein eben angelegter
///     Branch hat nichts Offenes, gemergt ist er deshalb nicht.
/// Aufräumen: gelöscht wird nur, was ganz in der Basis liegt; gesperrt sind der
/// aktuelle Branch, der Hauptbranch, die Basis, Branches in einem Worktree
/// (jeweils auch die entfernten gleichen Namens), nicht gemergte und
/// unbekannte. „Gleichwertig enthalten“ braucht eine eigene
/// Bestätigung (dann git branch -D), entfernte Git-Branches brauchen
/// „Entfernte auch“. Die Schritte (TAtlasVcsBranchStep)
/// laufen über IAtlasVcsBranching.RunStep und stehen vorher in der Vorschau;
/// die Wiederherstellungsliste nennt je Branch die letzte Spitze und den
/// Befehl, der ihn wiederherstellt, in Anführungszeichen für cmd, PowerShell
/// und Bash; Namen, die eine Shell auch darin auswertet, bekommen keinen.
/// git branch -D prüft die Spitze nicht: Wer Schritte ausführt, liest vorher
/// neu (TAtlasBranchOverviewPlan.Delete).</remarks>
unit Atlas.VersionControl.Repository.BranchCleanup;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches;

type
  /// <summary>Eintrag aus git worktree list --porcelain.</summary>
  TAtlasVcsWorktree = record
    Path: string;
    /// <summary>Kurzname des Branchs; '' bei losgelöstem HEAD.</summary>
    Branch: string;
  end;

  TAtlasVcsBranchCleanup = class
  public const
    /// <summary>Format für git for-each-ref: voller Name, Spitze, Zeit (Unix), Upstream-Stand, "*" für HEAD,
    /// Autor, Upstream, Ziel eines symbolischen Refs (origin/HEAD).</summary>
    cGitRefFormat = '%(refname)%00%(objectname)%00%(committerdate:unix)%00%(upstream:track,nobracket)%00%(HEAD)' +
      '%00%(authorname)%00%(upstream)%00%(symref)';
  public
    /// <summary>Voller Ref eines Git-Branchs ("refs/heads/x" bzw. "refs/remotes/origin/x").</summary>
    class function RefOf(const ABranch: TAtlasVcsBranchStatus): string; static;
    /// <summary>Argumente für git for-each-ref mit cGitRefFormat.</summary>
    class function GitRefsArguments: TArray<string>; static;
    /// <summary>Ausgabe von GitRefsArguments; Tags und unlesbare Zeilen entfallen. origin/HEAD steht nicht in der
    /// Liste, sondern setzt ServerDefault bei seinem Ziel.</summary>
    class function ParseGitRefs(const AText: string): TArray<TAtlasVcsBranchStatus>; static;
    /// <summary>Argumente für git worktree list --porcelain.</summary>
    class function GitWorktreeArguments: TArray<string>; static;
    /// <summary>Ausgabe von git worktree list --porcelain.</summary>
    class function ParseWorktrees(const AText: string): TArray<TAtlasVcsWorktree>; static;
    /// <summary>Lokale Branches, die in einem anderen Worktree als ARoot ausgecheckt sind, bekommen dessen Ordner.
    /// </summary>
    class procedure ApplyWorktrees(var ABranches: TArray<TAtlasVcsBranchStatus>;
      const AWorktrees: TArray<TAtlasVcsWorktree>; const ARoot: string); static;
    /// <summary>Lokale Branches, deren Commits alle im aktuellen liegen.</summary>
    class function GitInHeadArguments: TArray<string>; static;
    /// <summary>PlainDelete der lokalen Branches ohne verfolgten Branch nach AText setzen (Ausgabe zu
    /// GitInHeadArguments).</summary>
    class procedure ApplyInHead(var ABranches: TArray<TAtlasVcsBranchStatus>; const AText: string); static;
    /// <summary>Held der entfernten Branches setzen, deren lokales Gegenstück benutzt wird; nach ApplyWorktrees.
    /// </summary>
    class procedure ApplyHeld(var ABranches: TArray<TAtlasVcsBranchStatus>); static;
    /// <summary>Argumente für git ls-remote mit allen Branches auf ARemote; leer bei unsicherem Namen.</summary>
    class function GitServerArguments(const ARemote: string): TArray<string>; static;
    /// <summary>Gone der entfernten Branches von ARemote setzen, die in AText fehlen (Ausgabe zu GitServerArguments).
    /// </summary>
    class procedure ApplyServer(var ABranches: TArray<TAtlasVcsBranchStatus>; const ARemote, AText: string); static;
    /// <summary>SVN: Name des Branchs unter dem Ort AFolder, in dem APath liegt (beide ohne "^/"); '' außerhalb.
    /// </summary>
    class function SvnNameUnder(const AFolder, APath: string): string; static;
    /// <summary>Argumente für git rev-list --left-right --count ABase...&lt;Ref von ABranch&gt;; leer bei
    /// unsicheren Namen. Auswerten mit TAtlasGitParser.ParseDistance.</summary>
    class function GitDistanceArguments(const ABase: string; const ABranch: TAtlasVcsBranchStatus)
      : TArray<string>; static;
    /// <summary>Argumente für git merge-tree --write-tree (git 2.41); leer bei unsicheren Namen. ABaseTree, die Ausgabe
    /// zu GitBaseTreeArguments, zeigt das Hash-Format des Repositorys.</summary>
    class function GitMergeTreeArguments(const ABase: string; const ABranch: TAtlasVcsBranchStatus;
      const ABaseTree: string): TArray<string>; static;
    /// <summary>Argumente für den Baum der Basis (rev-parse); leer bei unsicherem Namen.</summary>
    class function GitBaseTreeArguments(const ABase: string): TArray<string>; static;
    /// <summary>Ausgabe von merge-tree ohne Konflikt mit demselben Baum wie die Basis: gleichwertig enthalten.
    /// </summary>
    class function EquivalentTree(const AMergeTree, ABaseTree: string): Boolean; static;
    /// <summary>Argumente für git diff mit den Dateien, die der Branch seit dem Abzweig von ABase ändert; leer bei
    /// unsicheren Namen. Ohne Ausgabe heben sich seine Commits auf.</summary>
    class function GitOwnFilesArguments(const ABase: string; const ABranch: TAtlasVcsBranchStatus): TArray<string>;
      static;
    /// <summary>Stand aus dem Vorsprung (-1 unbekannt) und der Gleichwertigkeit.</summary>
    class function StateOf(AAhead: Integer; AEquivalent: Boolean): TAtlasVcsBranchMergeState; static;
    /// <summary>SVN: Ort der Branches ohne "^/" aus dem Muster vcs.branch.svn.location (letztes Stück {name} bzw.
    /// {kennung}) und dem Pfad der Arbeitskopie; False ohne Layout, bei anderem Muster oder unsicherem Ort.
    /// </summary>
    class function SvnBranchesFolder(const APattern, ARelativeUrl: string; out AFolder: string): Boolean; static;
    /// <summary>Argumente für svn mergeinfo --show-revs eligible von ASource nach ATarget (Pfade ohne "^/"); leer
    /// bei unsicheren Pfaden.</summary>
    class function SvnEligibleArguments(const ASource, ATarget: string): TArray<string>; static;
    /// <summary>Wie SvnEligibleArguments mit den Revisionen, die ATarget schon übernommen hat.</summary>
    class function SvnMergedArguments(const ASource, ATarget: string): TArray<string>; static;
    /// <summary>Anzahl Revisionen aus der Ausgabe von svn mergeinfo --show-revs; -1 bei unlesbarer Ausgabe.
    /// </summary>
    class function ParseEligible(const AText: string): Integer; static;
    /// <summary>Argumente für svn log mit den höchstens zwei jüngsten Revisionen des Branchs APath (ohne "^/") bis zum
    /// Anlegen; leer bei unsicherem Pfad.</summary>
    class function SvnOwnArguments(const APath: string): TArray<string>; static;
    /// <summary>Hat der Branch nach AText (Ausgabe zu SvnOwnArguments) außer dem Anlegen eigene Revisionen?</summary>
    class function HasOwnRevisions(const AText: string): Boolean; static;
    /// <summary>Warum ABranch mit den Optionen aus ARequest nicht gelöscht wird; None = löschbar.</summary>
    class function Block(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest)
      : TAtlasVcsCleanupBlock; static;
    /// <summary>Schritte zum Löschen der löschbaren Branches aus ARequest, in deren Reihenfolge; gesperrte
    /// fehlen.</summary>
    class function DeleteSteps(const ARequest: TAtlasVcsCleanupRequest): TArray<TAtlasVcsBranchStep>; static;
    /// <summary>Wiederherstellungsliste je gelöschtem Branch: Name, Tab, Spitze, Tab, Befehl; der Befehl ist leer,
    /// wenn eine Shell den Namen auswerten würde.</summary>
    class function RestoreLines(const ARequest: TAtlasVcsCleanupRequest): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Text.Uris,
  Atlas.VersionControl.Repository.Internals.SvnLayout,
  Atlas.VersionControl.Repository.Internals.Text;

const
  cHeads = 'refs/heads/';
  cRemotes = 'refs/remotes/';
  /// <summary>Letztes Stück des symbolischen Refs auf den Standardbranch eines Remotes.</summary>
  cRemoteHead = '/HEAD';
  /// <summary>Felder je Zeile von cGitRefFormat, die ein Branch mindestens hat.</summary>
  cRefFields = 7;
  cFieldName = 0;
  cFieldTip = 1;
  cFieldDate = 2;
  cFieldTrack = 3;
  cFieldHead = 4;
  cFieldAuthor = 5;
  cFieldUpstream = 6;
  cFieldSymref = 7;
  /// <summary>Stand des verfolgten Branchs: auf dem Server gelöscht bzw. fehlende Commits; for-each-ref übersetzt
  /// beides nicht.</summary>
  cTrackGone = 'gone';
  cTrackAhead = 'ahead';
  /// <summary>Zeichen, die cmd, PowerShell oder Bash auch in Anführungszeichen auswerten.</summary>
  cShellActive = ['"', '%', '$', '`', '!', '\'];
  /// <summary>Anführungszeichen, die PowerShell wie das gerade behandelt.</summary>
  cShellQuotes: array [0 .. 2] of Char = (#$201C, #$201D, #$201E);
  /// <summary>Zeichen, die ohne Anführungszeichen stehen dürfen.</summary>
  cShellPlain = ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.', '/', ':'];
  cWorktree = 'worktree ';
  cWorktreeBranch = 'branch ';
  /// <summary>Leerer Baum als Quelle der Attribute: Ein Merge-Treiber aus .gitattributes (merge=ours) ließe den
  /// Inhalt des Branchs weg, und er sähe gleichwertig enthalten aus. Die Datei des Benutzers leert
  /// core.attributesFile, .git/info/attributes liest git immer.</summary>
  cNoAttributes = '--attr-source=';
  /// <summary>Hash des leeren Baums mit SHA-1 und mit SHA-256; git kennt nur den zum Format des Repositorys.</summary>
  cEmptyTreeSha1 = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';
  cEmptyTreeSha256 = '6ef19b41225c5369f1c104d45d8d85efa9b057b53b14b4b9b939dd74decc5321';
  /// <summary>Befehle der Wiederherstellungsliste: SVN Quelle, Ziel, Name; Git push Remote, Spitze, Name; Git
  /// branch Name, Spitze.</summary>
  cRestoreSvn = 'svn copy %s %s -m %s';
  cRestoreGitPush = 'git push %s %s';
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
  Result := ARef.StartsWith(cRemotes) and not ARef.EndsWith(cRemoteHead);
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
    ABranch.Gone := Trim(mFields[cFieldTrack]) = cTrackGone;
    ABranch.Tracked := not ABranch.Gone and (Trim(mFields[cFieldUpstream]) <> '');
    ABranch.PlainDelete := ABranch.Tracked and (Pos(cTrackAhead, mFields[cFieldTrack]) = 0);
    ABranch.Author := Trim(mFields[cFieldAuthor]);
  end;
end;

/// <summary>Standardbranch eines Remotes, wenn ALine dessen HEAD beschreibt: voller Ref wie
/// "refs/remotes/origin/main"; sonst ''.</summary>
function ServerDefaultOf(const ALine: string): string;
var
  mFields: TArray<string>;
begin
  Result := '';
  mFields := ALine.Split([#0]);
  if (Length(mFields) > cFieldSymref) and mFields[cFieldName].StartsWith(cRemotes) and
    mFields[cFieldName].EndsWith(cRemoteHead) then
  begin
    Result := Trim(mFields[cFieldSymref]);
  end;
end;

/// <summary>Setzt ServerDefault bei den Branches ADefaults (volle Refs) und den lokalen gleichen Namens.</summary>
procedure MarkServerDefaults(var ABranches: TArray<TAtlasVcsBranchStatus>; const ADefaults: TArray<string>);
var
  mDefault: string;
  mTarget: TAtlasVcsBranchStatus;
  mIndex: Integer;
begin
  for mDefault in ADefaults do
  begin
    mTarget := Default(TAtlasVcsBranchStatus);
    if not ReadRefName(mDefault, mTarget) then
    begin
      Continue;
    end;
    for mIndex := 0 to High(ABranches) do
    begin
      ABranches[mIndex].ServerDefault := ABranches[mIndex].ServerDefault or
        (ABranches[mIndex].LocalName = mTarget.LocalName) and
        (not ABranches[mIndex].Remote or (ABranches[mIndex].RemoteName = mTarget.RemoteName));
    end;
  end;
end;

/// <summary>Ist ABranch der Hauptbranch oder die Basis des Vergleichs? Die Basis liegt immer ganz in sich selbst
/// und sähe sonst löschbar aus.</summary>
function IsBase(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest): Boolean;
begin
  Result := SameText(ABranch.LocalName, ARequest.Main) or SameText(ABranch.Name, ARequest.Base) or
    ((ARequest.BaseLocal <> '') and SameText(ABranch.LocalName, ARequest.BaseLocal));
  if not Result and (ARequest.Kind = TAtlasVcsKind.Svn) then
  begin
    Result := ('/' + ARequest.Base).EndsWith('/' + ABranch.Name, True);
  end;
end;

/// <summary>Git: Löscht nur git branch -D diesen lokalen Branch? -d vergleicht mit dem verfolgten bzw. dem aktuellen
/// Branch; was dort fehlt, ist trotzdem gefahrlos, sobald es in der Basis steckt.</summary>
function NeedsForce(const ABranch: TAtlasVcsBranchStatus; AKind: TAtlasVcsKind): Boolean;
begin
  Result := (AKind = TAtlasVcsKind.Git) and not ABranch.Remote and not ABranch.PlainDelete and
    (ABranch.State in [TAtlasVcsBranchMergeState.Contained, TAtlasVcsBranchMergeState.Equivalent]);
end;

/// <summary>Sperre aus dem Stand gegenüber der Basis und den Optionen.</summary>
function StateBlock(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest)
  : TAtlasVcsCleanupBlock;
begin
  Result := TAtlasVcsCleanupBlock.None;
  if ABranch.State = TAtlasVcsBranchMergeState.Unknown then
  begin
    Result := TAtlasVcsCleanupBlock.Unknown;
  end
  else if ABranch.State = TAtlasVcsBranchMergeState.Unmerged then
  begin
    Result := TAtlasVcsCleanupBlock.Unmerged;
  end
  else if not ARequest.ConfirmEquivalent and ((ABranch.State = TAtlasVcsBranchMergeState.Equivalent) or
    NeedsForce(ABranch, ARequest.Kind)) then
  begin
    Result := TAtlasVcsCleanupBlock.Equivalent;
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
  else if ABranch.Remote and ABranch.Gone then
  begin
    // Der Server hat ihn nicht mehr, ein push scheiterte.
    Result := TAtlasVcsBranchStep.Make(['branch', '-d', '-r', ABranch.Name], False, False);
  end
  else if ABranch.Remote then
  begin
    // Liegen auf dem Server inzwischen neuere Commits, lehnt git das Löschen ab.
    Result := TAtlasVcsBranchStep.Make(['push', '--force-with-lease=' + cHeads + ABranch.LocalName + ':' + ABranch.Tip,
      ABranch.RemoteName, '--delete', cHeads + ABranch.LocalName], True, True);
  end
  else if NeedsForce(ABranch, ARequest.Kind) then
  begin
    // Nur mit eigener Bestätigung (ConfirmEquivalent): git branch -d lehnt ab, was im verfolgten Branch fehlt.
    Result := TAtlasVcsBranchStep.Make(['branch', '-D', ABranch.LocalName], False, False);
  end
  else
  begin
    Result := TAtlasVcsBranchStep.Make(['branch', '-d', ABranch.LocalName], False, False);
  end;
end;

/// <summary>Enthält AText nur Zeichen aus cShellPlain?</summary>
function ShellPlain(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := True;
  for mChar in AText do
  begin
    Result := Result and CharInSet(mChar, cShellPlain);
  end;
end;

/// <summary>Wertet cmd, PowerShell oder Bash ein Zeichen von AText auch in Anführungszeichen aus?</summary>
function ShellActive(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := False;
  for mChar in AText do
  begin
    Result := Result or CharInSet(mChar, cShellActive);
  end;
  for mChar in cShellQuotes do
  begin
    Result := Result or (Pos(mChar, AText) > 0);
  end;
end;

/// <summary>AText als ein Argument der Befehlszeile. Ohne Anführungszeichen beendet "&amp;" oder ";" im Namen den
/// Befehl, und cmd schluckt das "^" von "^/".</summary>
function Quoted(const AText: string): string;
begin
  Result := AText;
  if not ShellPlain(AText) then
  begin
    Result := '"' + AText + '"';
  end;
end;

/// <summary>Befehl, der einen gelöschten Branch wiederherstellt; '' bei Namen, die eine Shell auswerten würde.
/// </summary>
function RestoreCommand(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest): string;
var
  mPeg, mFolder: string;
begin
  // svn info nennt den Ort mit %XX; svn kodiert ihn auf der Befehlszeile selbst.
  mFolder := TTextUris.PercentDecode(ARequest.SvnFolder);
  mPeg := ABranch.Peg;
  if mPeg = '' then
  begin
    mPeg := ABranch.Tip;
  end;
  if ShellActive(mFolder + ABranch.Name) then
  begin
    Result := '';
  end
  else if ARequest.Kind = TAtlasVcsKind.Svn then
  begin
    Result := Format(cRestoreSvn, [Quoted(SvnUrl(mFolder, ABranch.Name, mPeg)),
      Quoted(SvnUrl(mFolder, ABranch.Name, '')), Quoted('Restore ' + ABranch.Name)]);
  end
  else if ABranch.Remote then
  begin
    Result := Format(cRestoreGitPush, [Quoted(ABranch.RemoteName),
      Quoted(ABranch.Tip + ':' + cHeads + ABranch.LocalName)]);
  end
  else
  begin
    Result := Format(cRestoreGitBranch, [Quoted(ABranch.LocalName), ABranch.Tip]);
  end;
end;

/// <summary>SVN dekodiert %XX in jeder URL: Ein Name mit "%" träfe einen anderen Branch.</summary>
function EscapesUrl(const ABranch: TAtlasVcsBranchStatus; AKind: TAtlasVcsKind): Boolean;
begin
  Result := (AKind = TAtlasVcsKind.Svn) and (Pos('%', ABranch.Name) > 0);
end;

/// <summary>Name eines Remotes, der als Argument mehr als einen Namen bedeuten könnte?</summary>
function UnsafeRemote(const ABranch: TAtlasVcsBranchStatus; AKind: TAtlasVcsKind): Boolean;
begin
  Result := ABranch.Remote and (AKind = TAtlasVcsKind.Git) and not SafeArgument(ABranch.RemoteName);
end;

/// <summary>Lässt sich der Branch mit einem seiner Namen nicht sicher ansprechen?</summary>
function UnsafeName(const ABranch: TAtlasVcsBranchStatus; AKind: TAtlasVcsKind): Boolean;
begin
  Result := not VcsSafeBranchName(ABranch.Name) or not VcsSafeBranchName(ABranch.LocalName) or
    EscapesUrl(ABranch, AKind) or UnsafeRemote(ABranch, AKind);
end;

{ TAtlasVcsBranchCleanup }

class function TAtlasVcsBranchCleanup.RefOf(const ABranch: TAtlasVcsBranchStatus): string;
begin
  Result := cHeads + ABranch.Name;
  if ABranch.Remote then
  begin
    Result := cRemotes + ABranch.Name;
  end;
end;

class function TAtlasVcsBranchCleanup.GitRefsArguments: TArray<string>;
begin
  Result := ['for-each-ref', '--format=' + cGitRefFormat, 'refs/heads', 'refs/remotes'];
end;

class function TAtlasVcsBranchCleanup.ParseGitRefs(const AText: string): TArray<TAtlasVcsBranchStatus>;
var
  mLine: string;
  mBranch: TAtlasVcsBranchStatus;
  mDefaults: TArray<string>;
begin
  Result := nil;
  mDefaults := nil;
  for mLine in NonEmptyLines(AText) do
  begin
    if ReadRefLine(mLine, mBranch) then
    begin
      Result := Result + [mBranch];
    end
    else if ServerDefaultOf(mLine) <> '' then
    begin
      mDefaults := mDefaults + [ServerDefaultOf(mLine)];
    end;
  end;
  MarkServerDefaults(Result, mDefaults);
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
      if (mWorktree.Branch = ABranches[mIndex].LocalName) and not TPathKeys.Same(mWorktree.Path, ARoot) then
      begin
        ABranches[mIndex].Worktree := mWorktree.Path;
      end;
    end;
  end;
end;

class function TAtlasVcsBranchCleanup.GitInHeadArguments: TArray<string>;
begin
  Result := ['for-each-ref', '--merged=HEAD', '--format=%(refname)', 'refs/heads'];
end;

class procedure TAtlasVcsBranchCleanup.ApplyInHead(var ABranches: TArray<TAtlasVcsBranchStatus>; const AText: string);
var
  mIndex: Integer;
  mRef: string;
begin
  for mRef in NonEmptyLines(AText) do
  begin
    for mIndex := 0 to High(ABranches) do
    begin
      if not ABranches[mIndex].Remote and not ABranches[mIndex].Tracked and
        (mRef = cHeads + ABranches[mIndex].LocalName) then
      begin
        ABranches[mIndex].PlainDelete := True;
      end;
    end;
  end;
end;

/// <summary>Womit der lokale Branch ALocal seine entfernten gleichen Namens sperrt; None, wenn ihn niemand benutzt.
/// </summary>
function HeldBy(const ALocal: TAtlasVcsBranchStatus): TAtlasVcsCleanupBlock;
begin
  Result := TAtlasVcsCleanupBlock.None;
  if ALocal.Remote then
  begin
    Exit;
  end;
  if ALocal.Current then
  begin
    Result := TAtlasVcsCleanupBlock.Current;
  end
  else if ALocal.Worktree <> '' then
  begin
    Result := TAtlasVcsCleanupBlock.Worktree;
  end;
end;

class procedure TAtlasVcsBranchCleanup.ApplyHeld(var ABranches: TArray<TAtlasVcsBranchStatus>);
var
  mLocal: TAtlasVcsBranchStatus;
  mIndex: Integer;
begin
  for mLocal in ABranches do
  begin
    if HeldBy(mLocal) = TAtlasVcsCleanupBlock.None then
    begin
      Continue;
    end;
    for mIndex := 0 to High(ABranches) do
    begin
      if ABranches[mIndex].Remote and (ABranches[mIndex].LocalName = mLocal.LocalName) then
      begin
        ABranches[mIndex].Held := HeldBy(mLocal);
      end;
    end;
  end;
end;

class function TAtlasVcsBranchCleanup.GitServerArguments(const ARemote: string): TArray<string>;
begin
  Result := nil;
  if SafeArgument(ARemote) then
  begin
    Result := ['ls-remote', '--heads', ARemote];
  end;
end;

class procedure TAtlasVcsBranchCleanup.ApplyServer(var ABranches: TArray<TAtlasVcsBranchStatus>;
  const ARemote, AText: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ABranches) do
  begin
    if ABranches[mIndex].Remote and (ABranches[mIndex].RemoteName = ARemote) then
    begin
      // Je Zeile Hash, Tab und voller Ref.
      ABranches[mIndex].Gone := Pos(#9 + cHeads + ABranches[mIndex].LocalName + #10, AdjustLineBreaks(AText,
        tlbsLF) + #10) = 0;
    end;
  end;
end;

class function TAtlasVcsBranchCleanup.SvnNameUnder(const AFolder, APath: string): string;
var
  mSlash: Integer;
begin
  Result := '';
  if SameText(Copy(APath, 1, Length(AFolder) + 1), AFolder + '/') then
  begin
    Result := Copy(APath, Length(AFolder) + 2, MaxInt);
    mSlash := Pos('/', Result);
    if mSlash > 0 then
    begin
      Result := Copy(Result, 1, mSlash - 1);
    end;
  end;
end;

class function TAtlasVcsBranchCleanup.GitDistanceArguments(const ABase: string;
  const ABranch: TAtlasVcsBranchStatus): TArray<string>;
begin
  Result := nil;
  if SafeArgument(ABase) and VcsSafeBranchName(ABranch.Name) then
  begin
    Result := ['rev-list', '--left-right', '--count', ABase + '...' + RefOf(ABranch), '--'];
  end;
end;

class function TAtlasVcsBranchCleanup.GitMergeTreeArguments(const ABase: string;
  const ABranch: TAtlasVcsBranchStatus; const ABaseTree: string): TArray<string>;
var
  mEmptyTree: string;
begin
  Result := nil;
  if SafeArgument(ABase) and VcsSafeBranchName(ABranch.Name) then
  begin
    mEmptyTree := cEmptyTreeSha1;
    if Length(Trim(ABaseTree)) = Length(cEmptyTreeSha256) then
    begin
      mEmptyTree := cEmptyTreeSha256;
    end;
    Result := ['-c', 'core.attributesFile=', cNoAttributes + mEmptyTree, 'merge-tree', '--write-tree', '--no-messages',
      ABase, RefOf(ABranch)];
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

class function TAtlasVcsBranchCleanup.GitOwnFilesArguments(const ABase: string;
  const ABranch: TAtlasVcsBranchStatus): TArray<string>;
begin
  Result := nil;
  if SafeArgument(ABase) and VcsSafeBranchName(ABranch.Name) then
  begin
    Result := ['diff', '--name-only', ABase + '...' + RefOf(ABranch), '--'];
  end;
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

/// <summary>svn mergeinfo mit den Revisionen AShow ("eligible" bzw. "merged") von ASource nach ATarget; leer bei
/// unsicheren Namen.</summary>
function MergeInfoArguments(const AShow, ASource, ATarget: string): TArray<string>;
begin
  Result := nil;
  if VcsSafeBranchName(ASource) and VcsSafeBranchName(ATarget) then
  begin
    Result := ['mergeinfo', '--show-revs', AShow, '^/' + ASource + '@', '^/' + ATarget + '@'];
  end;
end;

class function TAtlasVcsBranchCleanup.SvnEligibleArguments(const ASource, ATarget: string): TArray<string>;
begin
  Result := MergeInfoArguments('eligible', ASource, ATarget);
end;

class function TAtlasVcsBranchCleanup.SvnMergedArguments(const ASource, ATarget: string): TArray<string>;
begin
  Result := MergeInfoArguments('merged', ASource, ATarget);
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

class function TAtlasVcsBranchCleanup.SvnOwnArguments(const APath: string): TArray<string>;
begin
  Result := nil;
  if VcsSafeBranchName(APath) then
  begin
    Result := ['log', '-q', '--stop-on-copy', '-l', '2', '^/' + APath + '@'];
  end;
end;

class function TAtlasVcsBranchCleanup.HasOwnRevisions(const AText: string): Boolean;
var
  mLine: string;
  mCount: Integer;
begin
  // Mit -q je Revision eine Zeile "r57 | marco | …" zwischen Strichen.
  mCount := 0;
  for mLine in NonEmptyLines(AText) do
  begin
    Inc(mCount, Ord((Length(mLine) > 1) and (mLine[1] = 'r') and CharInSet(mLine[2], ['0'..'9'])));
  end;
  Result := mCount > 1;
end;

class function TAtlasVcsBranchCleanup.Block(const ABranch: TAtlasVcsBranchStatus;
  const ARequest: TAtlasVcsCleanupRequest): TAtlasVcsCleanupBlock;
begin
  if UnsafeName(ABranch, ARequest.Kind) then
  begin
    Result := TAtlasVcsCleanupBlock.UnsafeName;
  end
  else if ABranch.Current then
  begin
    Result := TAtlasVcsCleanupBlock.Current;
  end
  else if IsBase(ABranch, ARequest) then
  begin
    Result := TAtlasVcsCleanupBlock.Main;
  end
  else if ABranch.Held <> TAtlasVcsCleanupBlock.None then
  begin
    Result := ABranch.Held;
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
