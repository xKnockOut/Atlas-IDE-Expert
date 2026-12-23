/// <summary>Hauptbranch in einen Git-Branch zusammenführen, ohne VCL und IDE: Ziel bestimmen, prüfen, ausführen,
/// Abbruch zurücknehmen.</summary>
/// <remarks>
/// Hauptbranch in einen Git-Branch zusammenführen (#3637). TargetOf bestimmt Branch, Hauptbranch und beide Commits;
/// auf Wunsch holt es vorher den Stand vom Server. Run führt nur zusammen, wenn beide noch dort stehen und die
/// Arbeitskopie keine geänderten Dateien hat (unversionierte stören nicht):
///   merge --ff --commit --no-squash --no-edit --quiet -m &lt;Nachricht&gt; &lt;Commit&gt;
/// Zusammengeführt wird genau der Commit aus dem Ziel, also der geprüfte. Was danach gilt, liest Run immer aus dem
/// Repository, nie nur aus dem Exit-Code: Lehnt Git ab, nimmt merge --abort den Versuch zurück. Bleiben trotzdem
/// Änderungen zurück (Vorspulen an einer gesperrten Datei gescheitert), heißt das Ergebnis Unfinished, nie Rejected.
/// Merged gilt nur, wenn der neue Stand im selben Branch den Hauptbranch enthält. Einen Merge, den jemand anders
/// begonnen hat, rührt Run nicht an.
/// Startet Prozesse: nur im Hintergrund. Endet die IDE währenddessen, endet auch Git, wie bei Pull und
/// Branchwechsel: Seine Sperre des Index räumt der Anbieter weg, die halb geschriebenen Dateien zeigt erst git status.
/// </remarks>
unit Atlas.VersionControl.Repository.Merge;

interface

uses
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Zusammenführen über IAtlasVersionControl.</summary>
  TAtlasVcsMerge = class
  public
    /// <summary>Ziel für ABranch ('' = ausgecheckter Branch) und den ersten Hauptbranch aus ACandidates, den es gibt;
    /// der auf dem Server geht vor. AFetch holt ihn vorher; scheitert das, gilt der letzte Abruf (Stale).</summary>
    class function TargetOf(const AVcs: IAtlasVersionControl; const ABranch: string;
      const ACandidates: TArray<string>; AFetch: Boolean): TAtlasVcsMergeTarget; static;
    /// <summary>Führt den Hauptbranch von ATarget in den ausgecheckten Branch zusammen.</summary>
    class function Run(const AVcs: IAtlasVersionControl; const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.VersionControl.Repository.Pull;

const
  /// <summary>Gibt es nur, solange ein Merge offen ist.</summary>
  cOpenMerge = 'MERGE_HEAD';

/// <summary>Commit von ARef; '' ohne.</summary>
function RevisionOf(const AVcs: IAtlasVersionControl; const ARef: string): string;
var
  mIncoming: IAtlasVcsIncoming;
begin
  if not Supports(AVcs, IAtlasVcsIncoming, mIncoming) or
    (mIncoming.Resolve(ARef, Result) <> TAtlasVcsOutcome.Ok) then
  begin
    Result := '';
  end;
end;

/// <summary>Fakten zu den Kandidaten; mit AFetch vorher den Remote des Hauptbranchs abrufen, AStale = gescheitert.
/// </summary>
function FactsOf(const AVcs: IAtlasVersionControl; const ACandidates: TArray<string>; AFetch: Boolean;
  out AStale: Boolean): TAtlasVcsBranchFacts;
var
  mIncoming: IAtlasVcsIncoming;
begin
  AStale := False;
  Result := TAtlasVcsBranchPlan.Inspect(AVcs, ACandidates);
  // Nur ein lokaler Hauptbranch: Es gibt nichts abzurufen, was in das Ziel eingeht.
  if AFetch and (Result.Outcome = TAtlasVcsOutcome.Ok) and Result.RemoteMain and
    Supports(AVcs, IAtlasVcsIncoming, mIncoming) then
  begin
    AStale := mIncoming.Fetch(Result.Remote) <> TAtlasVcsOutcome.Ok;
  end;
end;

/// <summary>Zustand ohne Ziel zu einer gescheiterten Abfrage.</summary>
function StateOf(AOutcome: TAtlasVcsOutcome): TAtlasVcsMergeState;
begin
  case AOutcome of
    TAtlasVcsOutcome.Ok:
      Result := TAtlasVcsMergeState.Ready;
    TAtlasVcsOutcome.NoWorkingCopy, TAtlasVcsOutcome.Disabled:
      Result := TAtlasVcsMergeState.NoWorkingCopy;
  else
    Result := TAtlasVcsMergeState.Failed;
  end;
end;

/// <summary>Was dem Ziel noch fehlt; Ready, wenn nichts fehlt.</summary>
function Missing(const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeState;
begin
  if ATarget.Branch = '' then
  begin
    Result := TAtlasVcsMergeState.Detached;
  end
  else if ATarget.MainBranch = '' then
  begin
    Result := TAtlasVcsMergeState.NoMainBranch;
  end
  else if ATarget.Branch = ATarget.MainBranch then
  begin
    Result := TAtlasVcsMergeState.OnMainBranch;
  end
  else if (ATarget.Head = '') or (ATarget.Revision = '') then
  begin
    Result := TAtlasVcsMergeState.Failed;
  end
  else
  begin
    Result := TAtlasVcsMergeState.Ready;
  end;
end;

/// <summary>Stehen Branch und Hauptbranch noch auf den Commits von ATarget?</summary>
function Unmoved(const AVcs: IAtlasVersionControl; const ATarget: TAtlasVcsMergeTarget;
  const AHead: TAtlasVcsHead): Boolean;
begin
  Result := ATarget.CheckedOut and (AHead.Branch = ATarget.Branch) and (AHead.Revision = ATarget.Head) and
    (RevisionOf(AVcs, ATarget.Ref) = ATarget.Revision);
end;

/// <summary>Hält AChanges oder ein offener Merge das Zusammenführen auf?</summary>
function Blocked(const AVcs: IAtlasVersionControl; const AChanges: TArray<TAtlasVcsChange>): Boolean;
begin
  // Ein schon aufgelöster Merge zeigt keine Änderung; merge --abort würde ihn verwerfen.
  Result := TAtlasVcsPull.ChangesBlockPull(AChanges) or (RevisionOf(AVcs, cOpenMerge) <> '');
end;

/// <summary>Änderungen aus AAfter, die ABefore nicht hatte. Beide in der Reihenfolge von Git.</summary>
function NewChanges(const ABefore, AAfter: TArray<TAtlasVcsChange>): TArray<TAtlasVcsChange>;
var
  mChange: TAtlasVcsChange;
  mIndex: Integer;
  mNext: Integer;
begin
  Result := nil;
  mNext := 0;
  for mChange in AAfter do
  begin
    mIndex := mNext;
    while (mIndex <= High(ABefore)) and
      ((ABefore[mIndex].Path <> mChange.Path) or (ABefore[mIndex].Kind <> mChange.Kind)) do
    begin
      Inc(mIndex);
    end;
    if mIndex <= High(ABefore) then
    begin
      mNext := mIndex + 1;
    end
    else
    begin
      Result := Result + [mChange];
    end;
  end;
end;

/// <summary>Stammt AChange aus dem Versuch, ARevision zusammenzuführen? Eine unversionierte Datei nur, wenn es sie
/// dort gibt; andere legen Hooks und Programme nebenher an.</summary>
function IsLeftover(const AVcs: IAtlasVersionControl; const AChange: TAtlasVcsChange;
  const ARevision: string): Boolean;
var
  mContent: TBytes;
begin
  Result := (AChange.Kind <> TAtlasVcsChangeKind.Untracked) or
    (AVcs.FileAt(AChange.Path, ARevision, mContent) = TAtlasVcsOutcome.Ok);
end;

/// <summary>Hat der Versuch, ARevision zusammenzuführen, nichts hinterlassen? ABefore ist der Stand davor. Nicht
/// lesbar heißt nein.</summary>
function Untouched(const AVcs: IAtlasVersionControl; const ABefore: TArray<TAtlasVcsChange>;
  const ARevision: string): Boolean;
var
  mAfter: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
begin
  if AVcs.Changes(mAfter) <> TAtlasVcsOutcome.Ok then
  begin
    Exit(False);
  end;
  for mChange in NewChanges(ABefore, mAfter) do
  begin
    if IsLeftover(AVcs, mChange, ARevision) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Schritt merge mit dem Commit des Ziels; die Nachricht wie von Git zum Namen des Hauptbranchs. Der Ref
/// selbst könnte nach der Prüfung weitergerückt sein, etwa durch einen Abruf.</summary>
function MergeStep(const ATarget: TAtlasVcsMergeTarget): TAtlasVcsBranchStep;
const
  cMessages: array[Boolean] of string = ('Merge branch ''%s'' into %s',
    'Merge remote-tracking branch ''%s'' into %s');
begin
  // --ff, --commit und --no-squash gelten auch, wenn merge.ff oder branch.<Name>.mergeOptions etwas anderes sagen.
  Result := TAtlasVcsBranchStep.Make(TArray<string>.Create('merge', '--ff', '--commit', '--no-squash', '--no-edit',
    '--quiet', '-m', Format(cMessages[ATarget.Remote <> ''], [ATarget.Name, ATarget.Branch]), ATarget.Revision), False,
    False, True);
end;

/// <summary>Führt AArguments als kurzen Schritt aus; True bei Erfolg.</summary>
function Succeeds(const ABranching: IAtlasVcsBranching; const AArguments: TArray<string>): Boolean;
begin
  Result := ABranching.RunStep(TAtlasVcsBranchStep.Make(AArguments, False, False)) = TAtlasVcsOutcome.Ok;
end;

/// <summary>Was nach merge ohne offenen Merge gilt; ADone = Git meldet Erfolg.</summary>
function SettledOutcome(const AVcs: IAtlasVersionControl; const ABranching: IAtlasVcsBranching;
  const ATarget: TAtlasVcsMergeTarget; const ABefore: TArray<TAtlasVcsChange>; ADone: Boolean):
  TAtlasVcsMergeOutcome;
const
  cUnchanged: array[Boolean] of TAtlasVcsMergeOutcome = (TAtlasVcsMergeOutcome.Rejected,
    TAtlasVcsMergeOutcome.UpToDate);
var
  mHead: TAtlasVcsHead;
begin
  Result := TAtlasVcsMergeOutcome.Unfinished;
  if (AVcs.Head(mHead) <> TAtlasVcsOutcome.Ok) or (RevisionOf(AVcs, cOpenMerge) <> '') then
  begin
    Exit;
  end;
  if mHead.Branch <> ATarget.Branch then
  begin
    Exit(TAtlasVcsMergeOutcome.Moved);
  end;
  if mHead.Revision <> ATarget.Head then
  begin
    // Auch bei einem Fehler: Das Zeitlimit kann erst nach dem Commit gekommen sein. Ein Commit von jemand anderem
    // enthält den Hauptbranch dagegen nicht.
    Result := TAtlasVcsMergeOutcome.Moved;
    if Succeeds(ABranching, TArray<string>.Create('merge-base', '--is-ancestor', ATarget.Revision, 'HEAD')) then
    begin
      Result := TAtlasVcsMergeOutcome.Merged;
    end;
  end
  else if Untouched(AVcs, ABefore, ATarget.Revision) then
  begin
    Result := cUnchanged[ADone];
  end;
end;

/// <summary>Nach merge: einen eigenen offenen Versuch zurücknehmen und nachsehen, was gilt.</summary>
function Settle(const AVcs: IAtlasVersionControl; const ABranching: IAtlasVcsBranching;
  const ATarget: TAtlasVcsMergeTarget; const ABefore: TArray<TAtlasVcsChange>; ADone: Boolean):
  TAtlasVcsMergeOutcome;
var
  mOpen: string;
begin
  mOpen := RevisionOf(AVcs, cOpenMerge);
  if (mOpen <> '') and (mOpen <> ATarget.Revision) then
  begin
    // Jemand anders hat inzwischen einen Merge begonnen, Git hat unseren darum abgelehnt.
    Exit(TAtlasVcsMergeOutcome.LocalChanges);
  end;
  // Mit dem langen Zeitlimit: merge --abort schreibt so viele Dateien zurück, wie merge geschrieben hat.
  if (mOpen <> '') and (ABranching.RunStep(TAtlasVcsBranchStep.Make(TArray<string>.Create('merge', '--abort'), False,
    False, True)) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit(TAtlasVcsMergeOutcome.Unfinished);
  end;
  Result := SettledOutcome(AVcs, ABranching, ATarget, ABefore, ADone and (mOpen = ''));
end;

{ TAtlasVcsMerge }

class function TAtlasVcsMerge.TargetOf(const AVcs: IAtlasVersionControl; const ABranch: string;
  const ACandidates: TArray<string>; AFetch: Boolean): TAtlasVcsMergeTarget;
var
  mFacts: TAtlasVcsBranchFacts;
  mHead: TAtlasVcsHead;
begin
  Result := TAtlasVcsMergeTarget.Empty;
  if (AVcs = nil) or (AVcs.Kind <> TAtlasVcsKind.Git) then
  begin
    Exit;
  end;
  mFacts := FactsOf(AVcs, ACandidates, AFetch, Result.Stale);
  Result.Reason := mFacts.Outcome;
  if Result.Reason = TAtlasVcsOutcome.Ok then
  begin
    Result.Reason := AVcs.Head(mHead);
  end;
  Result.State := StateOf(Result.Reason);
  if Result.State <> TAtlasVcsMergeState.Ready then
  begin
    Exit;
  end;
  Result.Root := mFacts.Root;
  Result.CheckedOut := (ABranch = '') or (ABranch = mHead.Branch);
  Result.Branch := mHead.Branch;
  Result.Head := mHead.Revision;
  if not Result.CheckedOut then
  begin
    Result.Branch := ABranch;
    // Lokaler Branch vor gleichnamigem Tag; sonst ein Branch vom Server wie "origin/feature/x".
    Result.Head := RevisionOf(AVcs, 'refs/heads/' + ABranch);
    if Result.Head = '' then
    begin
      Result.Head := RevisionOf(AVcs, 'refs/remotes/' + ABranch);
    end;
  end;
  Result.MainBranch := mFacts.MainBranch;
  if mFacts.RemoteMain then
  begin
    Result.Remote := mFacts.Remote;
  end;
  if Result.MainBranch <> '' then
  begin
    Result.Revision := RevisionOf(AVcs, Result.Ref);
  end;
  Result.State := Missing(Result);
end;

class function TAtlasVcsMerge.Run(const AVcs: IAtlasVersionControl;
  const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
var
  mBranching: IAtlasVcsBranching;
  mHead: TAtlasVcsHead;
  mBefore: TArray<TAtlasVcsChange>;
begin
  Result := TAtlasVcsMergeOutcome.Failed;
  if (ATarget.State <> TAtlasVcsMergeState.Ready) or not Supports(AVcs, IAtlasVcsBranching, mBranching) or
    (AVcs.Changes(mBefore) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  if Blocked(AVcs, mBefore) then
  begin
    Exit(TAtlasVcsMergeOutcome.LocalChanges);
  end;
  // Zuletzt, damit zwischen dieser Frage und merge so wenig Zeit wie möglich vergeht.
  if AVcs.Head(mHead) <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  if not Unmoved(AVcs, ATarget, mHead) then
  begin
    Exit(TAtlasVcsMergeOutcome.Moved);
  end;
  Result := Settle(AVcs, mBranching, ATarget, mBefore,
    mBranching.RunStep(MergeStep(ATarget)) = TAtlasVcsOutcome.Ok);
end;

end.
