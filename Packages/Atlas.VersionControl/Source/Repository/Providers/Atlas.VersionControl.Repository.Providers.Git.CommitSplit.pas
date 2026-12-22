/// <summary>Änderungen in mehrere Commits aufteilen und zurücknehmen, Teil von TAtlasGitVersionControl (#2589).
/// </summary>
/// <remarks>
/// Ablauf von Apply:
/// - Der Index wird als Datei gesichert, sein Baum mit write-tree festgehalten. "add -A" nimmt danach das ganze
///   Arbeitsverzeichnis in den Index auf, write-tree ergibt den Baum der Sicherung, und der Index kommt Byte für Byte
///   zurück. Die Sicherung ist ein Commit mit HEAD und dem Index als Eltern unter cAtlasVcsSplitBackupRef.
/// - diff-tree nennt je geänderter Datei die Blobs beider Bäume. Die Blöcke des Plans müssen genau dazu passen, sonst
///   haben sich die Dateien inzwischen geändert.
/// - Je Commit entsteht der Stand jeder Datei aus Zeilen beider Blobs (TAtlasVcsSplitContent), kommt mit hash-object
///   und update-index in den Index und wird mit "commit -F" übernommen, mit den Hooks des Repositorys. Ist eine Datei
///   vollständig, gilt der Blob der Sicherung selbst. Kein git apply: Es verschöbe Blöcke und stolperte über CR LF.
/// - Scheitert etwas, gehen HEAD und Index zurück auf den Stand davor. Dateien im Arbeitsverzeichnis fasst nichts davon
///   an; nur ein Hook könnte es tun, dann steht der alte Stand noch in der Sicherung.
/// Der gesicherte Index bleibt für Undo als Datei cSavedIndex im git-Ordner liegen: read-tree verlöre die Vormerkungen
/// (add -N) und Markierungen (skip-worktree).</remarks>
unit Atlas.VersionControl.Repository.Providers.Git.CommitSplit;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>IAtlasVcsCommitSplit für Git, Teil des Ganzen, das auch die Referenzen zählt.</summary>
  TAtlasGitCommitSplitPart = class(TAggregatedObject, IAtlasVcsCommitSplit)
  public const
    /// <summary>Gesicherter Index im git-Ordner, bis das Aufteilen zurückgenommen oder wiederholt ist.</summary>
    cSavedIndex = 'atlas-split-index';
  private
    FRoot: string;
    FGitDir: string;
    /// <summary>Eigener Befehl mit langem Zeitlimit: Hooks und große Arbeitskopien brauchen länger.</summary>
    FCommand: TAtlasVcsCommand;
    /// <summary>Warum sich das letzte Aufteilen nicht zurücknehmen lässt; None, wenn es geht.</summary>
    function StateOfUndo: TAtlasVcsSplitProblem;
  public
    /// <summary>Teil des Ganzen AController mit der Wurzel ARoot und ihrem git-Ordner AGitDir; git AExecutable läuft
    /// über ARunner.</summary>
    constructor Create(const AController: IInterface; const ARoot, AGitDir: string; const ARunner: IAtlasVcsRunner;
      const AExecutable: string);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Apply(const APlan: TAtlasVcsSplitPlan; out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Undo(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Internals.Text;

const
  /// <summary>Datei des Index und ihre Sperre im git-Ordner.</summary>
  cIndexFile = 'index';
  cIndexLock = 'index.lock';
  /// <summary>So oft und so lange (ms) wartet RestoreIndex auf die Sperre eines anderen Aufrufs von git.</summary>
  cLockTries = 40;
  cLockWaitMs = 50;
  /// <summary>Dateien bzw. Ordner im git-Ordner, solange Merge, Rebase und Ähnliches laufen, und die Sperre.</summary>
  cBusyMarks: array[0..5] of string = ('MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'rebase-merge',
    'rebase-apply', cIndexLock);
  /// <summary>Modus einer Datei, die es in einem Baum nicht gibt.</summary>
  cNoMode = '000000';
  /// <summary>Höchstens so viele Dateien je Aufruf (Länge der Befehlszeile).</summary>
  cBatch = 50;
  /// <summary>Felder vor dem Pfad in der Ausgabe von diff-tree --raw.</summary>
  cRawFields = 5;
  /// <summary>Feld einer solchen Zeile mit dem neuen Blob (ab 0).</summary>
  cNewHashField = 3;
  /// <summary>Nachrichten der beiden Commits, die den Stand vor dem Aufteilen sichern; sie stehen nur in der Sicherung.
  /// </summary>
  cIndexMessage = 'Atlas: index before splitting commits';
  cTreeMessage = 'Atlas: working tree before splitting commits';

type
  /// <summary>Aufrufe von git, die bei einem Fehler EAtlasVcsSplitStopped auslösen.</summary>
  TGitCalls = class
  private
    FCommand: TAtlasVcsCommand;
    FGitDir: string;
  public
    /// <summary>Aufrufe über ACommand; AGitDir ist der git-Ordner.</summary>
    constructor Create(ACommand: TAtlasVcsCommand; const AGitDir: string);
    /// <summary>Antwort auf AArguments; EAtlasVcsSplitStopped, wenn git nicht läuft oder am Zeitlimit beendet wurde.
    /// </summary>
    function Answer(const AArguments: TArray<string>): TAtlasVcsRunResult;
    /// <summary>Ausgabe zu AArguments; EAtlasVcsSplitStopped mit Rejected bei Exit-Code ungleich 0.</summary>
    function Run(const AArguments: TArray<string>): TBytes;
    /// <summary>Wie Run, die Ausgabe als eine Zeile.</summary>
    function Line(const AArguments: TArray<string>): string;
    /// <summary>Hash zu ARevision; '' ohne.</summary>
    function Resolve(const ARevision: string): string;
    /// <summary>Läuft gerade ein Merge, ein Rebase oder ein anderer Aufruf von git?</summary>
    function IsBusy: Boolean;
    /// <summary>Setzt den Index auf die Datei ASource zurück, unter der Sperre von git; fehlt ASource, gab es keinen.
    /// </summary>
    procedure RestoreIndex(const ASource: string);
    /// <summary>Ordner mit den Verwaltungsdaten.</summary>
    property GitDir: string read FGitDir;
  end;

  /// <summary>Eine Datei in den Bäumen von Index und Sicherung.</summary>
  TTreeEntry = record
    /// <summary>Modus im Index; cNoMode ohne.</summary>
    OldMode: string;
    /// <summary>Blob im Index.</summary>
    OldHash: string;
    /// <summary>Modus in der Sicherung; cNoMode ohne.</summary>
    NewMode: string;
    /// <summary>Blob in der Sicherung.</summary>
    NewHash: string;
  end;

  /// <summary>Eine Datei des Plans mit ihren Blobs.</summary>
  TSplitItem = record
    /// <summary>Datei und Blöcke aus dem Plan.</summary>
    Source: TAtlasVcsSplitFile;
    /// <summary>Pfad relativ zur Wurzel.</summary>
    Path: string;
    /// <summary>Bisheriger Pfad relativ zur Wurzel, sonst ''.</summary>
    OldPath: string;
    /// <summary>Modi und Blobs; bei umbenannten der alte unter OldPath.</summary>
    Entry: TTreeEntry;
    /// <summary>Inhalt im Index; nur für Dateien mit Zeilen.</summary>
    Old: TBytes;
    /// <summary>Inhalt in der Sicherung; nur für Dateien mit Zeilen.</summary>
    New: TBytes;
    /// <summary>Hat die Datei Zeilen, oder zählt sie nur als Ganzes?</summary>
    function HasLines: Boolean;
  end;

  /// <summary>Legt die Commits eines Plans mit git an, ohne Dateien im Arbeitsverzeichnis zu ändern.</summary>
  TSplitRun = class(TAtlasVcsSplitRun)
  private
    FGit: TGitCalls;
    FRoot: string;
    FPlan: TAtlasVcsSplitPlan;
    /// <summary>Eigener Ordner für Nachrichten, Inhalte und den gesicherten Index.</summary>
    FTemp: string;
    /// <summary>HEAD vor dem Aufteilen.</summary>
    FHead: string;
    /// <summary>Baum des Index vor dem Aufteilen.</summary>
    FIndexTree: string;
    /// <summary>Baum des Arbeitsverzeichnisses samt neuer Dateien.</summary>
    FBackupTree: string;
    /// <summary>Sicherung eines früheren Laufs; '' ohne.</summary>
    FFormerBackup: string;
    /// <summary>Liegt der Index von vorher in FTemp? Erst danach gibt es etwas zurückzunehmen.</summary>
    FSaved: Boolean;
    /// <summary>Ist die Sicherung dieses Laufs angelegt?</summary>
    FBackedUp: Boolean;
    FItems: TArray<TSplitItem>;
    /// <summary>Hashes der angelegten Commits.</summary>
    FCommits: TArray<string>;
    /// <summary>Prüft, dass nichts läuft und es einen Commit gibt; setzt FHead.</summary>
    procedure CheckStart;
    /// <summary>Hält Index und Arbeitsverzeichnis als Bäume fest; der Index ist danach wie vorher.</summary>
    procedure ReadTrees;
    /// <summary>Legt die Sicherung an.</summary>
    procedure Backup;
    /// <summary>Unterschiede beider Bäume je Pfad; der Aufrufer gibt sie frei.</summary>
    function Entries: TDictionary<string, TTreeEntry>;
    /// <summary>Setzt FItems aus dem Plan; EAtlasVcsSplitStopped mit Changed, wenn eine Datei keinen Unterschied hat.
    /// </summary>
    procedure ReadItems;
    /// <summary>Liest die Inhalte aller Dateien mit Zeilen und prüft die Blöcke dagegen.</summary>
    procedure ReadContents;
    /// <summary>Inhalte der Blobs AHashes in ihrer Reihenfolge, mit wenigen Aufrufen.</summary>
    function Blobs(const AHashes: TArray<string>): TArray<TBytes>;
    /// <summary>Schreibt AContents als Blobs; ihre Hashes in derselben Reihenfolge.</summary>
    function WriteBlobs(const AContents: TArray<TBytes>): TArray<string>;
    /// <summary>Was der Commit ACommit am Index ändert: AGone sind entfallende Pfade, AReady Einträge für --cacheinfo.
    /// Zwischenstände von Dateien, die ein späterer Commit fertigstellt, schreibt es dafür in die Ablage.</summary>
    procedure Collect(ACommit: Integer; out AGone, AReady: TArray<string>);
    /// <summary>Bringt den Index auf den Stand nach dem Commit ACommit.</summary>
    procedure Stage(ACommit: Integer);
    /// <summary>Übernimmt den Index mit der Nachricht des Commits ACommit.</summary>
    procedure Commit(ACommit: Integer);
  public
    /// <summary>Lauf zu APlan in der Arbeitskopie ARoot; AGit gehört dem Aufrufer.</summary>
    constructor Create(AGit: TGitCalls; const ARoot: string; const APlan: TAtlasVcsSplitPlan);
    destructor Destroy; override;
    /// <summary>Legt die Commits an; EAtlasVcsSplitStopped, wenn es nicht geht.</summary>
    procedure Execute;
    /// <summary>Stellt HEAD, Index und eine frühere Sicherung wieder her.</summary>
    procedure Rollback; override;
    /// <inheritdoc/>
    function Current: Integer; override;
    /// <summary>Hashes der angelegten Commits.</summary>
    property Commits: TArray<string> read FCommits;
  end;

/// <summary>AItems ab AFrom, höchstens ACount.</summary>
function Part(const AItems: TArray<string>; AFrom, ACount: Integer): TArray<string>;
begin
  Result := Copy(AItems, AFrom, ACount);
end;

/// <summary>Stelle von ASearch in ABytes ab AFrom; -1 ohne.</summary>
function IndexOfBytes(const ASearch, ABytes: TBytes; AFrom: Integer): Integer;
begin
  Result := AFrom;
  while Result <= Length(ABytes) - Length(ASearch) do
  begin
    if (ABytes[Result] = ASearch[0]) and CompareMem(@ABytes[Result], @ASearch[0], Length(ASearch)) then
    begin
      Exit;
    end;
    Inc(Result);
  end;
  Result := -1;
end;

{ TGitCalls }

constructor TGitCalls.Create(ACommand: TAtlasVcsCommand; const AGitDir: string);
begin
  inherited Create;
  FCommand := ACommand;
  FGitDir := AGitDir;
end;

function TGitCalls.Answer(const AArguments: TArray<string>): TAtlasVcsRunResult;
begin
  Result := FCommand.Answer(['--no-optional-locks', '-c', 'core.quotepath=off', '-c', 'color.ui=false', '-c',
    'i18n.commitEncoding=utf-8'] + AArguments);
  if Result.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    // Vor dem Lauf gab es keine Sperre; die eines beendeten git bleibt sonst für immer liegen.
    if (Result.Outcome in [TAtlasVcsOutcome.TimedOut, TAtlasVcsOutcome.Cancelled]) and
      FileExists(TPath.Combine(FGitDir, cIndexLock)) then
    begin
      TFile.Delete(TPath.Combine(FGitDir, cIndexLock));
    end;
    EAtlasVcsSplitStopped.Check(Result);
  end;
end;

function TGitCalls.Run(const AArguments: TArray<string>): TBytes;
var
  mAnswer: TAtlasVcsRunResult;
begin
  mAnswer := Answer(AArguments);
  EAtlasVcsSplitStopped.Check(mAnswer);
  Result := mAnswer.Output;
end;

function TGitCalls.Line(const AArguments: TArray<string>): string;
begin
  Result := Trim(VcsUtf8(Run(AArguments)));
end;

function TGitCalls.Resolve(const ARevision: string): string;
var
  mAnswer: TAtlasVcsRunResult;
begin
  Result := '';
  mAnswer := Answer(['rev-parse', '--verify', '--quiet', ARevision]);
  if mAnswer.ExitCode = 0 then
  begin
    Result := Trim(VcsUtf8(mAnswer.Output));
  end;
end;

function TGitCalls.IsBusy: Boolean;
var
  mMark, mPath: string;
begin
  Result := False;
  for mMark in cBusyMarks do
  begin
    mPath := TPath.Combine(FGitDir, mMark);
    if FileExists(mPath) or DirectoryExists(mPath) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Legt die Sperrdatei ALock an; False, wenn ein anderer Lauf von git sie hält.</summary>
function TryLock(const ALock: string): Boolean;
begin
  Result := not FileExists(ALock);
  if Result then
  begin
    TFile.WriteAllBytes(ALock, nil);
  end;
end;

procedure TGitCalls.RestoreIndex(const ASource: string);
var
  mIndex, mLock: string;
  mTry: Integer;
begin
  mIndex := TPath.Combine(FGitDir, cIndexFile);
  mLock := TPath.Combine(FGitDir, cIndexLock);
  mTry := 0;
  while not TryLock(mLock) do
  begin
    Inc(mTry);
    if mTry > cLockTries then
    begin
      raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Busy, cIndexLock);
    end;
    Sleep(cLockWaitMs);
  end;
  try
    if FileExists(ASource) then
    begin
      TFile.Copy(ASource, mIndex, True);
    end
    else if FileExists(mIndex) then
    begin
      TFile.Delete(mIndex);
    end;
  finally
    TFile.Delete(mLock);
  end;
end;

{ TSplitItem }

function TSplitItem.HasLines: Boolean;
begin
  Result := (Length(Source.Blocks) > 0) and not TAtlasVcsSplitContent.IsWhole(Source.Blocks[0]);
end;

{ TSplitRun }

constructor TSplitRun.Create(AGit: TGitCalls; const ARoot: string; const APlan: TAtlasVcsSplitPlan);
begin
  inherited Create;
  FGit := AGit;
  FRoot := ARoot;
  FPlan := APlan;
  FTemp := TPath.Combine(TPath.GetTempPath, 'Atlas-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  ForceDirectories(FTemp);
end;

destructor TSplitRun.Destroy;
begin
  if DirectoryExists(FTemp) then
  begin
    TDirectory.Delete(FTemp, True);
  end;
  inherited;
end;

procedure TSplitRun.CheckStart;
begin
  if FGit.IsBusy then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Busy, '');
  end;
  FHead := FGit.Resolve('HEAD^{commit}');
  if FHead = '' then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.NoCommit, '');
  end;
  FFormerBackup := FGit.Resolve(cAtlasVcsSplitBackupRef);
end;

procedure TSplitRun.ReadTrees;
var
  mIndex, mSaved: string;
begin
  mIndex := TPath.Combine(FGit.GitDir, cIndexFile);
  mSaved := TPath.Combine(FTemp, cIndexFile);
  if FileExists(mIndex) then
  begin
    TFile.Copy(mIndex, mSaved);
  end;
  FSaved := True;
  FIndexTree := FGit.Line(['write-tree']);
  if (FIndexTree <> FGit.Resolve('HEAD^{tree}')) <> FPlan.StagedFirst then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Changed, '');
  end;
  FGit.Run(['add', '-A', '--', ':/']);
  FBackupTree := FGit.Line(['write-tree']);
  FGit.RestoreIndex(mSaved);
end;

procedure TSplitRun.Backup;
var
  mIndex, mBackup: string;
begin
  mIndex := FGit.Line(['commit-tree', FIndexTree, '-p', FHead, '-m', cIndexMessage]);
  mBackup := FGit.Line(['commit-tree', FBackupTree, '-p', FHead, '-p', mIndex, '-m',
    cTreeMessage]);
  FGit.Run(['update-ref', cAtlasVcsSplitBackupRef, mBackup]);
  FBackedUp := True;
end;

function TSplitRun.Entries: TDictionary<string, TTreeEntry>;
var
  mParts, mFields: TArray<string>;
  mIndex: Integer;
  mEntry: TTreeEntry;
begin
  Result := TDictionary<string, TTreeEntry>.Create;
  try
    // ":<Modus> <Modus> <Blob> <Blob> <Art>" und Pfad, jeweils mit einem Nullzeichen am Ende.
    mParts := VcsUtf8(FGit.Run(['diff-tree', '-r', '-z', '--raw', '--no-renames', '--no-abbrev', FIndexTree,
      FBackupTree])).Split([#0]);
    mIndex := 0;
    while mIndex < High(mParts) do
    begin
      mFields := mParts[mIndex].TrimLeft([':']).Split([' ']);
      if Length(mFields) >= cRawFields then
      begin
        mEntry.OldMode := mFields[0];
        mEntry.NewMode := mFields[1];
        mEntry.OldHash := mFields[2];
        mEntry.NewHash := mFields[cNewHashField];
        Result.AddOrSetValue(mParts[mIndex + 1], mEntry);
      end;
      Inc(mIndex, 2);
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure TSplitRun.ReadItems;
var
  mEntries: TDictionary<string, TTreeEntry>;
  mFile: Integer;
  mItem: TSplitItem;
  mOld: TTreeEntry;
begin
  FItems := nil;
  SetLength(FItems, Length(FPlan.Files));
  mEntries := Entries;
  try
    for mFile := 0 to High(FPlan.Files) do
    begin
      mItem := Default(TSplitItem);
      mItem.Source := FPlan.Files[mFile];
      if not VcsRelativePath(FRoot, mItem.Source.Path, mItem.Path) or
        not mEntries.TryGetValue(mItem.Path, mItem.Entry) then
      begin
        raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Changed, mItem.Source.Path);
      end;
      if (mItem.Source.OldPath <> '') and VcsRelativePath(FRoot, mItem.Source.OldPath, mItem.OldPath) and
        mEntries.TryGetValue(mItem.OldPath, mOld) then
      begin
        mItem.Entry.OldMode := mOld.OldMode;
        mItem.Entry.OldHash := mOld.OldHash;
      end;
      FItems[mFile] := mItem;
    end;
  finally
    mEntries.Free;
  end;
end;

function TSplitRun.WriteBlobs(const AContents: TArray<TBytes>): TArray<string>;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(mNames, Length(AContents));
  for mIndex := 0 to High(AContents) do
  begin
    mNames[mIndex] := TPath.Combine(FTemp, 'blob' + mIndex.ToString);
    TFile.WriteAllBytes(mNames[mIndex], AContents[mIndex]);
  end;
  mIndex := 0;
  while mIndex < Length(mNames) do
  begin
    Result := Result + FGit.Line(['hash-object', '-w', '--no-filters', '--'] + Part(mNames, mIndex, cBatch))
      .Split([#10]);
    Inc(mIndex, cBatch);
  end;
end;

function TSplitRun.Blobs(const AHashes: TArray<string>): TArray<TBytes>;
var
  mMark, mOutput: TBytes;
  mMarkHash, mHash: string;
  mArguments: TArray<string>;
  mFrom, mStart, mEnd: Integer;
begin
  Result := nil;
  if AHashes = nil then
  begin
    Exit;
  end;
  // git show gibt Blobs unverändert hintereinander aus; ein eigener Blob dazwischen trennt sie.
  mMark := TEncoding.ASCII.GetBytes(#10 + TGUID.NewGuid.ToString + #10);
  mMarkHash := WriteBlobs([mMark])[0];
  mFrom := 0;
  while mFrom < Length(AHashes) do
  begin
    mArguments := ['show', '--no-textconv'];
    for mHash in Part(AHashes, mFrom, cBatch) do
    begin
      mArguments := mArguments + [mHash, mMarkHash];
    end;
    mOutput := FGit.Run(mArguments);
    mStart := 0;
    mEnd := IndexOfBytes(mMark, mOutput, 0);
    while mEnd >= 0 do
    begin
      Result := Result + [Copy(mOutput, mStart, mEnd - mStart)];
      mStart := mEnd + Length(mMark);
      mEnd := IndexOfBytes(mMark, mOutput, mStart);
    end;
    Inc(mFrom, cBatch);
  end;
  if Length(Result) <> Length(AHashes) then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Rejected, '');
  end;
end;

procedure TSplitRun.ReadContents;
var
  mHashes: TArray<string>;
  mContents: TArray<TBytes>;
  mFile, mNext: Integer;

  /// <summary>Merkt AHash zum Lesen vor, wenn es die Datei mit AMode gibt.</summary>
  procedure Ask(const AMode, AHash: string);
  begin
    if AMode <> cNoMode then
    begin
      mHashes := mHashes + [AHash];
    end;
  end;

  /// <summary>Nächster gelesener Inhalt; leer, wenn es die Datei mit AMode nicht gibt.</summary>
  function Take(const AMode: string): TBytes;
  begin
    Result := nil;
    if AMode <> cNoMode then
    begin
      Result := mContents[mNext];
      Inc(mNext);
    end;
  end;

begin
  mHashes := nil;
  for mFile := 0 to High(FItems) do
  begin
    if FItems[mFile].HasLines then
    begin
      Ask(FItems[mFile].Entry.OldMode, FItems[mFile].Entry.OldHash);
      Ask(FItems[mFile].Entry.NewMode, FItems[mFile].Entry.NewHash);
    end;
  end;
  mContents := Blobs(mHashes);
  mNext := 0;
  for mFile := 0 to High(FItems) do
  begin
    if not FItems[mFile].HasLines then
    begin
      Continue;
    end;
    FItems[mFile].Old := Take(FItems[mFile].Entry.OldMode);
    FItems[mFile].New := Take(FItems[mFile].Entry.NewMode);
    if not TAtlasVcsSplitContent.Fits(FItems[mFile].Old, FItems[mFile].New, FItems[mFile].Source.Blocks) then
    begin
      raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Changed, FItems[mFile].Source.Path);
    end;
  end;
end;

procedure TSplitRun.Collect(ACommit: Integer; out AGone, AReady: TArray<string>);
var
  mItem: TSplitItem;
  mPartial, mHashes: TArray<string>;
  mContents: TArray<TBytes>;
  mIndex: Integer;
  mMode: string;
begin
  AGone := nil;
  AReady := nil;
  mPartial := nil;
  mContents := nil;
  for mItem in FItems do
  begin
    if not TAtlasVcsSplitContent.Touches(mItem.Source, ACommit) then
    begin
      Continue;
    end;
    if (mItem.OldPath <> '') and (TAtlasVcsSplitContent.FirstCommit(mItem.Source) = ACommit) then
    begin
      AGone := AGone + [mItem.OldPath];
    end;
    if not TAtlasVcsSplitContent.IsComplete(mItem.Source, ACommit) then
    begin
      mMode := mItem.Entry.OldMode;
      if mMode = cNoMode then
      begin
        mMode := mItem.Entry.NewMode;
      end;
      mPartial := mPartial + [mMode + ',%s,' + mItem.Path];
      mContents := mContents + [TAtlasVcsSplitContent.Compose(mItem.Old, mItem.New, mItem.Source.Blocks, ACommit)];
    end
    else if mItem.Entry.NewMode = cNoMode then
    begin
      AGone := AGone + [mItem.Path];
    end
    else
    begin
      AReady := AReady + [mItem.Entry.NewMode + ',' + mItem.Entry.NewHash + ',' + mItem.Path];
    end;
  end;
  mHashes := WriteBlobs(mContents);
  for mIndex := 0 to High(mPartial) do
  begin
    AReady := AReady + [mPartial[mIndex].Replace('%s', mHashes[mIndex], [])];
  end;
end;

procedure TSplitRun.Stage(ACommit: Integer);
var
  mGone, mReady, mCacheInfo: TArray<string>;
  mIndex: Integer;
begin
  Collect(ACommit, mGone, mReady);
  mIndex := 0;
  while mIndex < Length(mGone) do
  begin
    FGit.Run(['update-index', '--force-remove', '--'] + Part(mGone, mIndex, cBatch));
    Inc(mIndex, cBatch);
  end;
  mCacheInfo := nil;
  for mIndex := 0 to High(mReady) do
  begin
    mCacheInfo := mCacheInfo + ['--cacheinfo', mReady[mIndex]];
    if (Length(mCacheInfo) >= 2 * cBatch) or (mIndex = High(mReady)) then
    begin
      FGit.Run(['update-index', '--add', '--replace'] + mCacheInfo);
      mCacheInfo := nil;
    end;
  end;
end;

procedure TSplitRun.Commit(ACommit: Integer);
var
  mMessage, mTree: string;
begin
  mTree := FGit.Line(['write-tree']);
  mMessage := TPath.Combine(FTemp, 'message');
  TFile.WriteAllBytes(mMessage, TEncoding.UTF8.GetBytes(FPlan.Messages[ACommit]));
  // whitespace: Zeilen mit # bleiben stehen, auch wenn commit.cleanup anderes sagt.
  FGit.Run(['commit', '--quiet', '--cleanup=whitespace', '-F', mMessage]);
  if FGit.Resolve('HEAD^{tree}') <> mTree then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.HookChanged, '');
  end;
  FCommits := FCommits + [FGit.Resolve('HEAD')];
end;

procedure TSplitRun.Execute;
var
  mCommit: Integer;
  mSaved: string;
begin
  CheckStart;
  ReadTrees;
  ReadItems;
  ReadContents;
  Backup;
  for mCommit := 0 to High(FPlan.Messages) do
  begin
    if (mCommit > 0) or not FPlan.StagedFirst then
    begin
      Stage(mCommit);
    end;
    Commit(mCommit);
  end;
  mSaved := TPath.Combine(FTemp, cIndexFile);
  if FileExists(mSaved) then
  begin
    TFile.Copy(mSaved, TPath.Combine(FGit.GitDir, TAtlasGitCommitSplitPart.cSavedIndex), True);
  end;
  FGit.Run(['update-ref', cAtlasVcsSplitResultRef, 'HEAD']);
end;

function TSplitRun.Current: Integer;
begin
  Result := -1;
  if FBackedUp then
  begin
    Result := Length(FCommits);
  end;
end;

procedure TSplitRun.Rollback;
begin
  if FSaved then
  begin
    FGit.Run(['reset', '--quiet', '--soft', FHead]);
    FGit.RestoreIndex(TPath.Combine(FTemp, cIndexFile));
  end;
  if not FBackedUp then
  begin
    Exit;
  end;
  if FFormerBackup <> '' then
  begin
    FGit.Run(['update-ref', cAtlasVcsSplitBackupRef, FFormerBackup]);
  end
  else
  begin
    FGit.Run(['update-ref', '-d', cAtlasVcsSplitBackupRef]);
  end;
end;

{ TAtlasGitCommitSplitPart }

constructor TAtlasGitCommitSplitPart.Create(const AController: IInterface; const ARoot, AGitDir: string;
  const ARunner: IAtlasVcsRunner; const AExecutable: string);
begin
  inherited Create(AController);
  FRoot := ARoot;
  FGitDir := AGitDir;
  FCommand := TAtlasVcsCommand.Create(ARunner, AExecutable, ARoot, TAtlasVcsBranchStep.cLongTimeoutMs);
end;

destructor TAtlasGitCommitSplitPart.Destroy;
begin
  FCommand.Free;
  inherited;
end;

function TAtlasGitCommitSplitPart.Apply(const APlan: TAtlasVcsSplitPlan;
  out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
var
  mGit: TGitCalls;
  mRun: TSplitRun;
begin
  AResult := Default(TAtlasVcsSplitResult);
  AResult.FailedCommit := -1;
  Result := TAtlasVcsOutcome.Ok;
  mRun := nil;
  mGit := TGitCalls.Create(FCommand, FGitDir);
  try
    mRun := TSplitRun.Create(mGit, FRoot, APlan);
    try
      mRun.Execute;
      AResult.Commits := mRun.Commits;
    except
      // Auch eine Datei, die sich nicht lesen oder schreiben lässt, lässt HEAD und Index nicht halb fertig zurück.
      on E: Exception do
      begin
        Result := mRun.Undo(E, AResult);
      end;
    end;
  finally
    mRun.Free;
    mGit.Free;
  end;
end;

function TAtlasGitCommitSplitPart.StateOfUndo: TAtlasVcsSplitProblem;
var
  mGit: TGitCalls;
  mResult: string;
  mCommits: TArray<string>;
begin
  mGit := TGitCalls.Create(FCommand, FGitDir);
  try
    mResult := mGit.Resolve(cAtlasVcsSplitResultRef);
    if (mResult = '') or (mGit.Resolve(cAtlasVcsSplitBackupRef) = '') then
    begin
      Exit(TAtlasVcsSplitProblem.Nothing);
    end;
    if mGit.IsBusy then
    begin
      Exit(TAtlasVcsSplitProblem.Busy);
    end;
    if mGit.Resolve('HEAD') <> mResult then
    begin
      Exit(TAtlasVcsSplitProblem.NotLatest);
    end;
    // Der älteste der neuen Commits steht zuletzt; liegt er auf keinem Remote, liegt keiner dort.
    mCommits := mGit.Line(['rev-list', '--first-parent', cAtlasVcsSplitBackupRef + '^1..HEAD']).Split([#10]);
    if mGit.Line(['branch', '-r', '--contains', Trim(mCommits[High(mCommits)])]) <> '' then
    begin
      Exit(TAtlasVcsSplitProblem.Published);
    end;
    Result := TAtlasVcsSplitProblem.None;
    if mGit.Line(['write-tree']) <> mGit.Resolve('HEAD^{tree}') then
    begin
      Result := TAtlasVcsSplitProblem.IndexChanged;
    end;
  finally
    mGit.Free;
  end;
end;

function TAtlasGitCommitSplitPart.UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Ok;
  try
    AProblem := StateOfUndo;
  except
    on E: EAtlasVcsSplitStopped do
    begin
      AProblem := E.Problem;
      Result := E.Outcome;
    end;
  end;
end;

function TAtlasGitCommitSplitPart.Undo(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
var
  mGit: TGitCalls;
  mSaved: string;
begin
  Result := UndoState(AProblem);
  if (Result <> TAtlasVcsOutcome.Ok) or (AProblem <> TAtlasVcsSplitProblem.None) then
  begin
    Exit;
  end;
  mSaved := TPath.Combine(FGitDir, cSavedIndex);
  mGit := TGitCalls.Create(FCommand, FGitDir);
  try
    try
      mGit.Run(['reset', '--quiet', '--soft', cAtlasVcsSplitBackupRef + '^1']);
      if FileExists(mSaved) then
      begin
        mGit.RestoreIndex(mSaved);
        TFile.Delete(mSaved);
      end
      else
      begin
        mGit.Run(['read-tree', cAtlasVcsSplitBackupRef + '^2']);
      end;
      mGit.Run(['update-ref', '-d', cAtlasVcsSplitResultRef]);
      mGit.Run(['update-ref', '-d', cAtlasVcsSplitBackupRef]);
    except
      on E: EAtlasVcsSplitStopped do
      begin
        AProblem := E.Problem;
        Result := E.Outcome;
      end;
    end;
  finally
    mGit.Free;
  end;
end;

end.
