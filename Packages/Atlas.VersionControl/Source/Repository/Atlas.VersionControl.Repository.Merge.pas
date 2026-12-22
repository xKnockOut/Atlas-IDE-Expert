/// <summary>Hauptbranch in einen Git-Branch zusammenführen, ohne VCL und IDE: Ziel bestimmen, prüfen, ausführen,
/// Abbruch zurücknehmen.</summary>
/// <remarks>
/// Hauptbranch in einen Git-Branch zusammenführen (#3637). TargetOf bestimmt Branch, Hauptbranch und beide Commits;
/// auf Wunsch holt es vorher den Stand vom Server. Run führt nur zusammen, wenn beide noch dort stehen und die
/// Arbeitskopie keine geänderten Dateien hat (unversionierte stören nicht):
///   merge --ff --no-edit --quiet -m &lt;Nachricht&gt; &lt;voller Ref&gt;
/// Lehnt Git ab, nimmt merge --abort den Versuch zurück; Atlas lässt nie einen halben Merge stehen, ohne es zu
/// melden. Einen Merge, den jemand anders begonnen hat, rührt Run nicht an. Startet Prozesse: nur im Hintergrund.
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

/// <summary>ABlocked: Die Arbeitskopie hat geänderte Dateien oder einen offenen Merge. Ergebnis der Abfrage; nur bei
/// Ok gilt ABlocked.</summary>
function Blocked(const AVcs: IAtlasVersionControl; out ABlocked: Boolean): TAtlasVcsOutcome;
var
  mChanges: TArray<TAtlasVcsChange>;
begin
  Result := AVcs.Changes(mChanges);
  // Ein schon aufgelöster Merge zeigt keine Änderung; merge --abort würde ihn verwerfen.
  ABlocked := TAtlasVcsPull.ChangesBlockPull(mChanges) or (RevisionOf(AVcs, cOpenMerge) <> '');
end;

/// <summary>Schritt merge; die Nachricht wie von Git, aber mit kurzem Namen zum vollen Ref.</summary>
function MergeStep(const ATarget: TAtlasVcsMergeTarget): TAtlasVcsBranchStep;
const
  cMessages: array[Boolean] of string = ('Merge branch ''%s'' into %s',
    'Merge remote-tracking branch ''%s'' into %s');
begin
  // --ff: gilt auch, wenn merge.ff in der Konfiguration etwas anderes sagt.
  Result := TAtlasVcsBranchStep.Make(TArray<string>.Create('merge', '--ff', '--no-edit', '--quiet', '-m',
    Format(cMessages[ATarget.Remote <> ''], [ATarget.Name, ATarget.Branch]), ATarget.Ref), False, False, True);
end;

/// <summary>Nach einem abgelehnten merge: offenen Versuch zurücknehmen und nachsehen, was gilt.</summary>
function TakeBack(const AVcs: IAtlasVersionControl; const ABranching: IAtlasVcsBranching;
  const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
var
  mHead: TAtlasVcsHead;
begin
  if (RevisionOf(AVcs, cOpenMerge) <> '') and (ABranching.RunStep(TAtlasVcsBranchStep.Make(
    TArray<string>.Create('merge', '--abort'), False, False)) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit(TAtlasVcsMergeOutcome.Unfinished);
  end;
  if (AVcs.Head(mHead) <> TAtlasVcsOutcome.Ok) or (RevisionOf(AVcs, cOpenMerge) <> '') then
  begin
    Result := TAtlasVcsMergeOutcome.Unfinished;
  end
  else if mHead.Revision = ATarget.Head then
  begin
    Result := TAtlasVcsMergeOutcome.Rejected;
  end
  else
  begin
    // Zeitlimit erst nach dem Commit: zusammengeführt ist trotzdem.
    Result := TAtlasVcsMergeOutcome.Merged;
  end;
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
  mBlocked: Boolean;
begin
  Result := TAtlasVcsMergeOutcome.Failed;
  if (ATarget.State <> TAtlasVcsMergeState.Ready) or not Supports(AVcs, IAtlasVcsBranching, mBranching) or
    (AVcs.Head(mHead) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  if not Unmoved(AVcs, ATarget, mHead) then
  begin
    Exit(TAtlasVcsMergeOutcome.Moved);
  end;
  if Blocked(AVcs, mBlocked) <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  if mBlocked then
  begin
    Result := TAtlasVcsMergeOutcome.LocalChanges;
  end
  else if mBranching.RunStep(MergeStep(ATarget)) <> TAtlasVcsOutcome.Ok then
  begin
    Result := TakeBack(AVcs, mBranching, ATarget);
  end
  else if (AVcs.Head(mHead) = TAtlasVcsOutcome.Ok) and (mHead.Revision = ATarget.Head) then
  begin
    Result := TAtlasVcsMergeOutcome.UpToDate;
  end
  else
  begin
    Result := TAtlasVcsMergeOutcome.Merged;
  end;
end;

end.
