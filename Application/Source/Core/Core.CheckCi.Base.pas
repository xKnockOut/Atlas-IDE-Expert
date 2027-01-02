/// <summary>Vergleichsstand von check_ci und get_generated_files: der Commit, gegen den der aktuelle Branch zählt.
/// </summary>
/// <remarks>
/// Host-Rolle Core: Ein genannter Stand (since) kommt vom Benutzer oder von einer KI. Er wird hier einmal geprüft und
/// zum Commit aufgelöst; danach sieht git nur noch dessen Hash. Sonst läse git einen Wert wie --output=Datei als
/// Option und überschriebe die Datei, und ein Tippfehler sähe aus wie „nichts geändert“.
/// Es zählt immer der Abzweig, nicht die Spitze eines Branchs: Commits, die der Zielbranch seitdem bekommen hat, sind
/// keine eigenen Änderungen, und die CI vergleicht ebenso. Ohne since ist es der nächste Abzweig von einem der
/// Branches unter Prepare/v*, von main-merging oder von main; Pull Requests gehen meist nach Prepare. Die höchste
/// Version zählt nur bei gleichem Abstand: Auf einem Branch von Prepare/v2.6.0 gälten sonst fremde Änderungen als
/// eigene, sobald es Prepare/v2.7.0 gibt (#4353).
///   git rev-parse --verify --quiet --end-of-options &lt;Stand&gt;^{commit}   Commit des genannten Stands
///   git for-each-ref &lt;Integrationsbranches&gt;                            vorhandene Integrationsbranches
///   git rev-list --count &lt;Branch&gt;..HEAD                                eigene Commits gegenüber dem Branch
///   git merge-base HEAD &lt;Branch&gt;                                       Abzweig
/// </remarks>
unit Core.CheckCi.Base;

interface

uses
  Core.GitCall;

type
  /// <summary>Aufgelöster Vergleichsstand.</summary>
  TCheckCiBase = record
    /// <summary>Hash des Commits; '' ohne Vergleichsstand.</summary>
    Commit: string;
    /// <summary>Woher er kommt: genannter Stand bzw. Integrationsbranch, für die Anzeige.</summary>
    Origin: string;
    /// <summary>Gehört der Stand zu einem Prepare-Branch? Nur dort schreibt die CI die erzeugten Dateien selbst; in
    /// einen Pull Request nach main-merging gehören sie hinein.</summary>
    FromPrepare: Boolean;
    /// <summary>Commit mit Herkunft für die Anzeige, "abc123 (origin/main-merging)".</summary>
    function Caption: string;
  end;

  /// <summary>Bestimmt den Vergleichsstand.</summary>
  TCheckCiBases = class
  public
    /// <summary>Kann AText ein Stand sein? Mit "-" am Anfang läse git ihn als Option (--output=… schriebe eine
    /// Datei).</summary>
    class function IsRef(const AText: string): Boolean; static;
    /// <summary>Ausgabe von git mit AArgs; False mit Befehl und Grund in AError, auch wenn git keinen nennt.</summary>
    class function TryGit(const AGit: TGitCall; const ARoot: string; const AArgs: TArray<string>;
      out AOutput, AError: string): Boolean; static;
    /// <summary>Abzweig von ASince (Branch, Tag, Commit), ohne ASince vom nächsten Integrationsbranch; False mit dem
    /// Grund in AError.</summary>
    class function Resolve(const AGit: TGitCall; const ARoot, ASince: string; out ABase: TCheckCiBase;
      out AError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Meldungen der Suche.</summary>
  TCheckCiBaseText = (NoBase, UnknownRef, GitFailed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCheckCiBaseText] of TAtlasText = (
    (De: 'Kein Vergleichsstand: weder Prepare/v* noch main-merging noch main; --since angeben';
    En: 'No base to compare with: neither Prepare/v* nor main-merging nor main; pass --since'),
    (De: 'Unbekannter Vergleichsstand "%s": Branch, Tag oder Commit erwartet';
    En: 'Unknown base "%s": branch, tag or commit expected'),
    (De: 'git %s: %s'; En: 'git %s: %s'));

  /// <summary>Branches auf dem Server; sie gehen lokalen gleichen Namens vor, die oft veraltet sind.</summary>
  cRemote = 'refs/remotes/origin/';
  /// <summary>Lokale Branches.</summary>
  cLocal = 'refs/heads/';
  /// <summary>Ordner der Prepare-Branches.</summary>
  cPrepare = 'Prepare/';
  /// <summary>Integrationsbranches nach Vorrang; Prepare/v steht für alle Versionen.</summary>
  cBranches: array[0..2] of string = (cPrepare + 'v', 'main-merging', 'main');

{ TCheckCiBase }

function TCheckCiBase.Caption: string;
begin
  Result := Commit;
  if (Origin <> '') and (Origin <> Commit) then
  begin
    Result := Format('%s (%s)', [Commit, Origin]);
  end;
end;

/// <summary>Branch ohne Namensraum: refs/remotes/origin/main, refs/heads/main und origin/main sind main.</summary>
function BranchName(const ARef: string): string;
var
  mStart: string;
begin
  Result := ARef;
  for mStart in [cRemote, cLocal, 'origin/'] do
  begin
    if Result.StartsWith(mStart) then
    begin
      Result := Result.Substring(Length(mStart));
    end;
  end;
end;

/// <summary>Name von ARef, wie git ihn annimmt und anzeigt: origin/main bzw. main.</summary>
function ShortRef(const ARef: string): string;
begin
  Result := BranchName(ARef);
  if ARef.StartsWith(cRemote) then
  begin
    Result := 'origin/' + Result;
  end;
end;

/// <summary>Ist ARef der Branch ABranch im Namensraum ASpace, bei Prepare/v eine seiner Versionen?</summary>
function IsBranch(const ARef, ASpace, ABranch: string): Boolean;
begin
  Result := (ARef = ASpace + ABranch) or (ABranch.StartsWith(cPrepare) and ARef.StartsWith(ASpace + ABranch));
end;

/// <summary>Nennt ARefs den Branch ABranch schon, gleich in welchem Namensraum?</summary>
function HasBranch(const ARefs: TArray<string>; const ABranch: string): Boolean;
var
  mRef: string;
begin
  Result := False;
  for mRef in ARefs do
  begin
    Result := Result or (BranchName(mRef) = ABranch);
  end;
end;

/// <summary>Vorhandene Integrationsbranches nach Vorrang, je Name höchstens einer; von Prepare alle Versionen, die
/// höchste zuerst.</summary>
function IntegrationRefs(const AGit: TGitCall; const ARoot: string): TArray<string>;
var
  mBranch, mSpace, mRef, mOutput: string;
  mRefs: TArray<string>;
begin
  Result := nil;
  // Muster passen nur auf ganze Namen bis zum "/": Prepare statt Prepare/v. Sortiert nach Version, höchste zuerst.
  if not AGit(ARoot, ['for-each-ref', '--sort=-version:refname', '--format=%(refname)', cRemote + 'Prepare',
    cRemote + 'main-merging', cRemote + 'main', cLocal + 'Prepare', cLocal + 'main-merging', cLocal + 'main']).Ok(
    mOutput) then
  begin
    Exit;
  end;
  mRefs := mOutput.Replace(#13, '').Split([#10], TStringSplitOptions.ExcludeEmpty);
  for mBranch in cBranches do
  begin
    for mSpace in [cRemote, cLocal] do
    begin
      for mRef in mRefs do
      begin
        if IsBranch(mRef, mSpace, mBranch) and not HasBranch(Result, BranchName(mRef)) then
        begin
          Result := Result + [mRef];
        end;
      end;
    end;
  end;
end;

/// <summary>Gemeinsamer Vorfahr von HEAD und AStand; False ohne einen.</summary>
function ForkFrom(const AGit: TGitCall; const ARoot, AStand: string; out ACommit: string): Boolean;
begin
  Result := AGit(ARoot, ['merge-base', 'HEAD', AStand]).Ok(ACommit);
  ACommit := Trim(ACommit);
  Result := Result and (ACommit <> '');
end;

/// <summary>Abzweig vom nächsten Integrationsbranch, also dem, dem gegenüber HEAD die wenigsten eigenen Commits hat;
/// bei gleicher Zahl geht der Vorrang vor. False ohne Integrationsbranch.</summary>
function FindFork(const AGit: TGitCall; const ARoot: string; out ABase: TCheckCiBase): Boolean;
var
  mRef, mNearest, mOutput: string;
  mCount, mLeast: Integer;
begin
  ABase := Default(TCheckCiBase);
  mNearest := '';
  mLeast := High(Integer);
  for mRef in IntegrationRefs(AGit, ARoot) do
  begin
    if AGit(ARoot, ['rev-list', '--count', mRef + '..HEAD']).Ok(mOutput) and TryStrToInt(Trim(mOutput), mCount) and
      (mCount < mLeast) then
    begin
      mLeast := mCount;
      mNearest := mRef;
    end;
  end;
  Result := (mNearest <> '') and ForkFrom(AGit, ARoot, mNearest, ABase.Commit);
  ABase.Origin := ShortRef(mNearest);
  ABase.FromPrepare := BranchName(mNearest).StartsWith(cPrepare);
end;

/// <summary>Gehört der genannte Stand ASince mit dem Commit ACommit zu einem Prepare-Branch? Bei einem Branch sagt es
/// der Name. Ein Commit oder Tag zählt nur ab dem Abzweig des aktuellen Branchs: Ein älterer Stand enthielte die
/// Dateien, die die CI auf Prepare erzeugt hat.</summary>
function NamedFromPrepare(const AGit: TGitCall; const ARoot, ASince, ACommit: string): Boolean;
var
  mBranch: string;
  mFork: TCheckCiBase;
begin
  mBranch := BranchName(ASince);
  Result := mBranch.StartsWith(cPrepare);
  if not Result and (IndexStr(mBranch, cBranches) < 0) then
  begin
    Result := FindFork(AGit, ARoot, mFork) and mFork.FromPrepare and
      AGit(ARoot, ['merge-base', '--is-ancestor', mFork.Commit, ACommit]).Ok;
  end;
end;

/// <summary>Abzweig vom genannten Stand ASince; False, wenn es ihn nicht gibt.</summary>
function FindNamed(const AGit: TGitCall; const ARoot, ASince: string; out ABase: TCheckCiBase): Boolean;
var
  mTip: string;
begin
  ABase := Default(TCheckCiBase);
  Result := TCheckCiBases.IsRef(ASince) and AGit(ARoot, ['rev-parse', '--verify', '--quiet', '--end-of-options',
    ASince + '^{commit}']).Ok(mTip) and (Trim(mTip) <> '');
  if not Result then
  begin
    Exit;
  end;
  if not ForkFrom(AGit, ARoot, Trim(mTip), ABase.Commit) then
  begin
    // Ohne gemeinsamen Vorfahren bleibt nur der Stand selbst.
    ABase.Commit := Trim(mTip);
  end;
  ABase.Origin := ASince;
  ABase.FromPrepare := NamedFromPrepare(AGit, ARoot, ASince, ABase.Commit);
end;

{ TCheckCiBases }

class function TCheckCiBases.IsRef(const AText: string): Boolean;
begin
  Result := not AText.StartsWith('-');
end;

class function TCheckCiBases.TryGit(const AGit: TGitCall; const ARoot: string; const AArgs: TArray<string>;
  out AOutput, AError: string): Boolean;
begin
  AError := '';
  Result := AGit(ARoot, AArgs).Ok(AOutput);
  if not Result then
  begin
    AError := cTexts[TCheckCiBaseText.GitFailed].Fmt([AArgs[0], Trim(AOutput)]);
  end;
end;

class function TCheckCiBases.Resolve(const AGit: TGitCall; const ARoot, ASince: string; out ABase: TCheckCiBase;
  out AError: string): Boolean;
var
  mSince: string;
begin
  AError := '';
  mSince := Trim(ASince);
  if mSince = '' then
  begin
    Result := FindFork(AGit, ARoot, ABase);
    AError := cTexts[TCheckCiBaseText.NoBase].Text;
  end
  else
  begin
    Result := FindNamed(AGit, ARoot, mSince, ABase);
    AError := cTexts[TCheckCiBaseText.UnknownRef].Fmt([mSince]);
  end;
  if Result then
  begin
    AError := '';
  end
  else
  begin
    ABase := Default(TCheckCiBase);
  end;
end;

initialization
  TAtlasTextTables.Add('Core.CheckCi.Base', cTexts);

end.
