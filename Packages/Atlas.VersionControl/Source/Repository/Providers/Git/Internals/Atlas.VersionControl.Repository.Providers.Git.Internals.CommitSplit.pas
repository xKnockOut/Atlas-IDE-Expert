/// <summary>Änderungen in mehrere Commits aufteilen und zurücknehmen, Teil von TAtlasGitVersionControl (#2589).
/// </summary>
/// <remarks>
/// Ablauf von Apply:
/// - write-tree hält den Index als Baum fest, WorkingTree das ganze Arbeitsverzeichnis, ohne den Index anzufassen.
/// - diff-tree nennt je geänderter Datei die Blobs beider Bäume. Die Blöcke des Plans müssen genau dazu passen und der
///   Inhalt auf der Platte zu dem, den der Benutzer gesehen hat (Stamp), sonst haben sich die Dateien geändert.
/// - Bevor sich etwas ändert, liegen der Index als Datei cSavedIndex im git-Ordner und die Sicherung unter BackupRef:
///   ein Commit mit HEAD und dem Index als Eltern. Seine Nachricht nennt, was git nicht aufnehmen konnte; Undo liest
///   es dort. Die Merkdatei nennt vor jedem Schritt, wo HEAD steht.
/// - Je Commit entsteht der Stand jeder Datei aus Zeilen beider Blobs (TAtlasVcsSplitContent), kommt mit hash-object
///   und update-index in den Index und wird mit "commit -F" übernommen, mit den Hooks des Repositorys. Ist eine Datei
///   vollständig, gilt der Blob der Sicherung selbst. Kein git apply: Es verschöbe Blöcke und stolperte über CR LF.
/// - Scheitert etwas, gehen erst der Index, dann HEAD zurück auf den Stand davor. Endet die IDE mittendrin, bleibt die
///   Merkdatei liegen, und Undo holt es nach (Interrupted). Steht HEAD inzwischen auf einem fremden Commit oder einem
///   anderen Branch, bleibt beides, wie es ist (HeadMoved): Das Zurücknehmen verwürfe fremde Arbeit.
/// - Eine Sicherung, auf die eine Meldung verwiesen hat, überschreibt der nächste Lauf nicht: Sie bekommt einen eigenen
///   Namen (BackupRef mit Zeitstempel) und bleibt, bis der Benutzer sie löscht.
/// - Bleibt für einen Commit nichts übrig, weil git beim Ersetzen einer Datei durch einen gleichnamigen Ordner die
///   Löschung schon mitnahm, entfällt er.
/// Dateien im Arbeitsverzeichnis fasst nichts davon an. Ein Hook oder der Benutzer kann es tun: Nach einem Fehler und
/// nach Undo vergleicht es das Arbeitsverzeichnis mit der Sicherung und lässt sie bei einem Unterschied stehen.
/// Der gesicherte Index ist eine Datei, kein Baum: read-tree verlöre die Vormerkungen (add -N) und Markierungen
/// (skip-worktree).</remarks>
unit Atlas.VersionControl.Repository.Providers.Git.Internals.CommitSplit;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Providers.Git.Internals.SplitCalls,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>IAtlasVcsCommitSplit für Git, Teil des Ganzen, das auch die Referenzen zählt.</summary>
  TAtlasGitCommitSplitPart = class(TAggregatedObject, IAtlasVcsCommitSplit)
  private
    FRoot: string;
    FGitDir: string;
    /// <summary>Eigener Befehl mit langem Zeitlimit: Hooks und große Arbeitskopien brauchen länger.</summary>
    FCommand: TAtlasVcsCommand;
    /// <summary>Warum sich das letzte Aufteilen nicht zurücknehmen lässt; None oder Interrupted, wenn es geht.
    /// </summary>
    function StateOfUndo(AGit: TAtlasGitSplitCalls): TAtlasVcsSplitProblem;
    /// <summary>Dateien und Ordner, die laut der Nachricht des Sicherungs-Commits ABackup darin fehlen.</summary>
    function MissingIn(AGit: TAtlasGitSplitCalls; const ABackup: string): TArray<string>;
    /// <summary>Nimmt das letzte Aufteilen zurück, nachdem StateOfUndo es erlaubt hat.</summary>
    procedure TakeBack(AGit: TAtlasGitSplitCalls; var AResult: TAtlasVcsSplitResult);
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
    function Undo(out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Internals.Text;

const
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
  /// <summary>Trennt in einem Commit-Objekt Kopf und Nachricht, in der Nachricht den Titel und die Liste der Pfade.
  /// </summary>
  cBlankLine = #10#10;
  /// <summary>So viele Zeichen ihres Hashs stehen im Namen einer Sicherung, die ein neuer Lauf behält.</summary>
  cKeptHash = 8;

type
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
    /// <summary>Inhalt im Index; nur mit NeedsContent.</summary>
    Old: TBytes;
    /// <summary>Inhalt in der Sicherung; nur mit NeedsContent.</summary>
    New: TBytes;
    /// <summary>Müssen die Inhalte beider Bäume gelesen und gegen die Blöcke geprüft werden? Nicht ohne Zeilen und
    /// nicht, wenn die Datei mit Kennung schon mit ihrem ersten Commit vollständig ist: Dann gilt der Blob der
    /// Sicherung, der bei einem Filter von Git (LFS) anders aussieht als die Datei auf der Platte.</summary>
    function NeedsContent: Boolean;
  end;

  /// <summary>Legt die Commits eines Plans mit git an, ohne Dateien im Arbeitsverzeichnis zu ändern.</summary>
  TSplitRun = class(TAtlasVcsSplitRun)
  private
    FGit: TAtlasGitSplitCalls;
    FRoot: string;
    FPlan: TAtlasVcsSplitPlan;
    /// <summary>Eigener Ordner für Nachrichten, Inhalte und den gesicherten Index des vorigen Laufs.</summary>
    FTemp: string;
    /// <summary>HEAD vor dem Aufteilen.</summary>
    FHead: string;
    /// <summary>Branch vor dem Aufteilen; '' bei losgelöstem HEAD.</summary>
    FBranch: string;
    /// <summary>Stand, auf den dieser Lauf HEAD zuletzt gebracht hat; anfangs FHead.</summary>
    FLast: string;
    /// <summary>Baum des Commits, den git gerade anlegt; '' davor und danach.</summary>
    FNextTree: string;
    /// <summary>Erste Zeile der Nachricht des Commits, der gerade entsteht.</summary>
    FNextTitle: string;
    /// <summary>Baum des Index vor dem Aufteilen.</summary>
    FIndexTree: string;
    /// <summary>Baum des Arbeitsverzeichnisses samt neuer Dateien.</summary>
    FBackupTree: string;
    /// <summary>Dateien und Ordner, die darin fehlen, weil git sie nicht aufnehmen konnte.</summary>
    FNotInBackup: TArray<string>;
    /// <summary>Sicherung eines früheren Laufs; '' ohne.</summary>
    FFormerBackup: string;
    /// <summary>Name, unter dem KeepFormer sie behalten hat; '' ohne.</summary>
    FKeptRef: string;
    /// <summary>Ist die Sicherung dieses Laufs angelegt? Erst danach ändert er etwas.</summary>
    FBackedUp: Boolean;
    FItems: TArray<TSplitItem>;
    /// <summary>Hashes der angelegten Commits, '' für entfallene.</summary>
    FCommits: TArray<string>;
    /// <summary>Prüft, dass nichts läuft und es einen Commit gibt; setzt FHead und FBranch.</summary>
    procedure CheckStart;
    /// <summary>Hält Index und Arbeitsverzeichnis als Bäume fest.</summary>
    procedure ReadTrees;
    /// <summary>Vollständige Pfade der Dateien des Plans, aus denen etwas in einen Commit kommt.</summary>
    function PlannedPaths: TArray<string>;
    /// <summary>Legt die Sicherung an: Index, Referenz und Merkdatei. Eine frühere, die niemand mehr zurücknehmen kann,
    /// behält unter eigenem Namen ihren Stand (KeepFormer).</summary>
    procedure Backup;
    /// <summary>Legt FFormerBackup unter FKeptRef ab, wenn sie zu keinem zurücknehmbaren Aufteilen gehört: Dann hat
    /// eine Meldung den Benutzer auf sie verwiesen.</summary>
    procedure KeepFormer;
    /// <summary>Hat dieser Lauf HEAD auf AHead gebracht? Auch ein Commit, den git noch anlegte, bevor es scheiterte
    /// oder beendet wurde: direkt nach FLast, mit dem angekündigten Baum und dem Titel aus dem Plan.</summary>
    function IsOwnHead(const AHead: string): Boolean;
    /// <summary>Setzt Sicherung und gesicherten Index des vorigen Laufs wieder ein.</summary>
    procedure RestoreFormer;
    /// <summary>Unterschiede beider Bäume je Pfad; der Aufrufer gibt sie frei.</summary>
    function Entries: TDictionary<string, TTreeEntry>;
    /// <summary>Setzt AItem.Entry aus den Unterschieden AEntries; False ohne Unterschied. EAtlasVcsSplitStopped mit der
    /// Meldung von git, wenn es die Datei nicht aufnehmen konnte.</summary>
    function HasEntry(AEntries: TDictionary<string, TTreeEntry>; var AItem: TSplitItem): Boolean;
    /// <summary>Setzt FItems aus dem Plan; EAtlasVcsSplitStopped mit Changed, wenn eine Datei keinen Unterschied oder
    /// inzwischen einen anderen Inhalt hat, mit Rejected, wenn git sie nicht aufnehmen konnte.</summary>
    procedure ReadItems;
    /// <summary>Liest die Inhalte aller Dateien mit NeedsContent und prüft die Blöcke dagegen.</summary>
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
    /// <summary>Übernimmt den Index mit der Nachricht des Commits ACommit; ohne Unterschied zu HEAD entfällt er.
    /// EAtlasVcsSplitStopped mit HeadMoved, wenn HEAD nicht mehr dort steht, wo der Lauf ihn ließ.</summary>
    procedure Commit(ACommit: Integer);
  public
    /// <summary>Lauf zu APlan in der Arbeitskopie ARoot; AGit gehört dem Aufrufer.</summary>
    constructor Create(AGit: TAtlasGitSplitCalls; const ARoot: string; const APlan: TAtlasVcsSplitPlan);
    destructor Destroy; override;
    /// <summary>Legt die Commits an; EAtlasVcsSplitStopped, wenn es nicht geht.</summary>
    procedure Execute;
    /// <summary>Stellt HEAD, Index und eine frühere Sicherung wieder her. Hat ein Hook Dateien geändert, bleibt die
    /// eigene Sicherung stehen, ebenso mit HeadMoved.</summary>
    procedure Rollback(var AResult: TAtlasVcsSplitResult); override;
    /// <inheritdoc/>
    function Current: Integer; override;
    /// <summary>Hashes der angelegten Commits, '' für entfallene.</summary>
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

{ TSplitItem }

function TSplitItem.NeedsContent: Boolean;
begin
  Result := (Length(Source.Blocks) > 0) and not TAtlasVcsSplitContent.IsWhole(Source.Blocks[0]) and
    ((Source.Stamp = '') or
    not TAtlasVcsSplitContent.IsComplete(Source, TAtlasVcsSplitContent.FirstCommit(Source)));
end;

{ TSplitRun }

constructor TSplitRun.Create(AGit: TAtlasGitSplitCalls; const ARoot: string; const APlan: TAtlasVcsSplitPlan);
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
  FBranch := FGit.Branch;
  FLast := FHead;
  FFormerBackup := FGit.Resolve(FGit.BackupRef);
  if (FFormerBackup <> '') and FGit.IsInterrupted(FHead, FGit.Resolve(FFormerBackup + '^1')) then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Interrupted, '');
  end;
end;

function TSplitRun.PlannedPaths: TArray<string>;
var
  mFile: TAtlasVcsSplitFile;
begin
  Result := nil;
  for mFile in FPlan.Files do
  begin
    if TAtlasVcsSplitContent.FirstCommit(mFile) <> TAtlasVcsSplitBlock.cNoCommit then
    begin
      Result := Result + [mFile.Path];
    end;
  end;
end;

procedure TSplitRun.ReadTrees;
begin
  FIndexTree := FGit.Line(['write-tree']);
  if ((FIndexTree <> FGit.Resolve('HEAD^{tree}')) <> FPlan.StagedFirst) or
    ((FPlan.StagedStamp <> '') and
    (TAtlasVcsSplitContent.Stamp(FGit.Run(TAtlasVcsSplitContent.StagedArguments)) <> FPlan.StagedStamp)) then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Changed, '');
  end;
  FBackupTree := FGit.WorkingTree(PlannedPaths);
  FNotInBackup := FGit.LeftOut;
end;

procedure TSplitRun.KeepFormer;
begin
  if (FFormerBackup = '') or (FGit.Resolve(FGit.ResultRef) <> '') then
  begin
    Exit;
  end;
  FKeptRef := FGit.BackupRef + '-' + FormatDateTime('yyyymmdd-hhnnss', Now, TFormatSettings.Invariant) + '-' +
    FFormerBackup.Substring(0, cKeptHash);
  FGit.Run(['update-ref', FKeptRef, FFormerBackup]);
end;

procedure TSplitRun.Backup;
var
  mIndex, mBackup, mMessage: string;
begin
  mMessage := TPath.Combine(FTemp, 'backup');
  TFile.WriteAllBytes(mMessage, TEncoding.UTF8.GetBytes(Trim(cTreeMessage + cBlankLine +
    string.Join(#10, FNotInBackup))));
  mIndex := FGit.Line(['commit-tree', FIndexTree, '-p', FHead, '-m', cIndexMessage]);
  mBackup := FGit.Line(['commit-tree', FBackupTree, '-p', FHead, '-p', mIndex, '-F', mMessage]);
  if FileExists(FGit.SavedIndex) then
  begin
    TFile.Copy(FGit.SavedIndex, TPath.Combine(FTemp, TAtlasGitSplitCalls.cSavedIndex));
  end;
  KeepFormer;
  FGit.SaveIndex;
  FBackedUp := True;
  FGit.Run(['update-ref', FGit.BackupRef, mBackup]);
  FGit.Announce(FHead, '');
  FGit.Writes := True;
end;

procedure TSplitRun.RestoreFormer;
var
  mSaved: string;
begin
  if FFormerBackup <> '' then
  begin
    FGit.Run(['update-ref', FGit.BackupRef, FFormerBackup]);
    if FKeptRef <> '' then
    begin
      FGit.Run(['update-ref', '-d', FKeptRef]);
    end;
  end
  else
  begin
    FGit.Run(['update-ref', '-d', FGit.BackupRef]);
  end;
  mSaved := TPath.Combine(FTemp, TAtlasGitSplitCalls.cSavedIndex);
  if FileExists(mSaved) then
  begin
    TFile.Copy(mSaved, FGit.SavedIndex, True);
  end
  else if FileExists(FGit.SavedIndex) then
  begin
    TFile.Delete(FGit.SavedIndex);
  end;
end;

/// <summary>Erste nicht leere Zeile der Nachricht AMessage; '' ohne.</summary>
function TitleOf(const AMessage: string): string;
var
  mEnd: Integer;
begin
  Result := Trim(AMessage);
  mEnd := Pos(#10, Result);
  if mEnd > 0 then
  begin
    Result := Trim(Copy(Result, 1, mEnd - 1));
  end;
end;

/// <summary>Hat AFile auf der Platte noch den Inhalt, aus dem der Plan entstand? Ohne Kennung immer.</summary>
function IsUnchanged(const AFile: TAtlasVcsSplitFile): Boolean;
begin
  Result := (AFile.Stamp = '') or (FileExists(AFile.Path) and
    (TAtlasVcsSplitContent.StampOfFile(AFile.Path) = AFile.Stamp));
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

function TSplitRun.HasEntry(AEntries: TDictionary<string, TTreeEntry>; var AItem: TSplitItem): Boolean;
begin
  Result := AEntries.TryGetValue(AItem.Path, AItem.Entry);
  if not Result and MatchStr(AItem.Source.Path, FGit.LeftOut) then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Rejected, FGit.AddMessage);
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
      if not VcsRelativePath(FRoot, mItem.Source.Path, mItem.Path) or not IsUnchanged(mItem.Source) or
        not HasEntry(mEntries, mItem) then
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
    if FItems[mFile].NeedsContent then
    begin
      Ask(FItems[mFile].Entry.OldMode, FItems[mFile].Entry.OldHash);
      Ask(FItems[mFile].Entry.NewMode, FItems[mFile].Entry.NewHash);
    end;
  end;
  mContents := Blobs(mHashes);
  mNext := 0;
  for mFile := 0 to High(FItems) do
  begin
    if not FItems[mFile].NeedsContent then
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

function TSplitRun.IsOwnHead(const AHead: string): Boolean;
begin
  Result := (AHead = FHead) or (AHead = FLast) or ((FNextTree <> '') and (FGit.Resolve(AHead + '^1') = FLast) and
    (FGit.Resolve(AHead + '^{tree}') = FNextTree) and
    (Pos(FNextTitle, FGit.Line(['log', '-1', '--format=%B', AHead])) > 0));
end;

procedure TSplitRun.Commit(ACommit: Integer);
var
  mTree, mHead, mMessage: string;
begin
  mTree := FGit.Line(['write-tree']);
  // Auf einem fremden Commit nähme der Index dessen Änderungen wieder zurück.
  if (FGit.Resolve('HEAD') <> FLast) or (FGit.Branch <> FBranch) then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.HeadMoved, '');
  end;
  FGit.Announce(FLast, mTree);
  if FGit.Resolve('HEAD^{tree}') = mTree then
  begin
    FCommits := FCommits + [''];
    Exit;
  end;
  mMessage := TPath.Combine(FTemp, 'message');
  TFile.WriteAllBytes(mMessage, TEncoding.UTF8.GetBytes(FPlan.Messages[ACommit]));
  FNextTree := mTree;
  FNextTitle := TitleOf(FPlan.Messages[ACommit]);
  // whitespace: Zeilen mit # bleiben stehen, auch wenn commit.cleanup anderes sagt.
  FGit.Run(['commit', '--quiet', '--cleanup=whitespace', '-F', mMessage]);
  mHead := FGit.Resolve('HEAD');
  if FGit.Resolve(mHead + '^1') <> FLast then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.HeadMoved, '');
  end;
  FLast := mHead;
  FNextTree := '';
  if FGit.Resolve('HEAD^{tree}') <> mTree then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.HookChanged, '');
  end;
  FCommits := FCommits + [FLast];
end;

procedure TSplitRun.Execute;
var
  mCommit: Integer;
begin
  CheckStart;
  ReadTrees;
  ReadItems;
  ReadContents;
  Backup;
  // Zwischen Prüfung und Sicherung kann anderswo git add gelaufen sein.
  if FGit.Line(['write-tree']) <> FIndexTree then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Changed, '');
  end;
  for mCommit := 0 to High(FPlan.Messages) do
  begin
    if (mCommit > 0) or not FPlan.StagedFirst then
    begin
      Stage(mCommit);
    end;
    Commit(mCommit);
  end;
  FGit.Run(['update-ref', FGit.ResultRef, FLast]);
  FGit.Finish;
end;

function TSplitRun.Current: Integer;
begin
  Result := -1;
  if FBackedUp then
  begin
    Result := Length(FCommits);
  end;
end;

procedure TSplitRun.Rollback(var AResult: TAtlasVcsSplitResult);
var
  mHead: string;
begin
  if not FBackedUp then
  begin
    Exit;
  end;
  AResult.Backup := FGit.BackupRef;
  AResult.NotInBackup := FNotInBackup;
  mHead := FGit.Resolve('HEAD');
  if (FGit.Branch <> FBranch) or not IsOwnHead(mHead) then
  begin
    AResult.Problem := TAtlasVcsSplitProblem.HeadMoved;
    FGit.Run(['update-ref', '-d', FGit.ResultRef]);
    FGit.Finish;
    Exit;
  end;
  // Scheitert ein Schritt, macht Undo später hier weiter.
  FGit.Announce(mHead, '');
  FGit.RestoreIndex(FGit.SavedIndex);
  FGit.MoveHead(FHead, mHead);
  FGit.Finish;
  if FGit.ChangedSince(FBackupTree, AResult.ChangedFiles) and (AResult.ChangedFiles = nil) then
  begin
    RestoreFormer;
    AResult.Backup := '';
    AResult.NotInBackup := nil;
  end
  else
  begin
    // Die Sicherung bleibt; ohne Ergebnis gilt sie nicht als Aufteilen, das sich zurücknehmen ließe.
    FGit.Run(['update-ref', '-d', FGit.ResultRef]);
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
  mGit: TAtlasGitSplitCalls;
  mRun: TSplitRun;
begin
  AResult := Default(TAtlasVcsSplitResult);
  AResult.FailedCommit := -1;
  Result := TAtlasVcsOutcome.Ok;
  mRun := nil;
  mGit := TAtlasGitSplitCalls.Create(FCommand, FRoot, FGitDir);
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

function TAtlasGitCommitSplitPart.StateOfUndo(AGit: TAtlasGitSplitCalls): TAtlasVcsSplitProblem;
var
  mStart, mResult, mHead, mNew: string;
  mCommits: TArray<string>;
  mInterrupted: Boolean;
begin
  mStart := AGit.Resolve(AGit.BackupRef + '^1');
  mResult := AGit.Resolve(AGit.ResultRef);
  mHead := AGit.Resolve('HEAD');
  mInterrupted := (mStart <> '') and AGit.IsInterrupted(mHead, mStart);
  if (mStart = '') or ((mResult = '') and not mInterrupted) then
  begin
    Exit(TAtlasVcsSplitProblem.Nothing);
  end;
  if AGit.IsBusy then
  begin
    Exit(TAtlasVcsSplitProblem.Busy);
  end;
  if (mHead <> mResult) and not mInterrupted then
  begin
    Exit(TAtlasVcsSplitProblem.NotLatest);
  end;
  // Der älteste der neuen Commits steht zuletzt; liegt er auf keinem Remote, liegt keiner dort.
  mNew := AGit.Line(['rev-list', '--first-parent', mStart + '..' + mHead]);
  if mNew <> '' then
  begin
    mCommits := mNew.Split([#10]);
    if AGit.Line(['branch', '-r', '--contains', Trim(mCommits[High(mCommits)])]) <> '' then
    begin
      Exit(TAtlasVcsSplitProblem.Published);
    end;
  end;
  Result := TAtlasVcsSplitProblem.None;
  if mInterrupted then
  begin
    Result := TAtlasVcsSplitProblem.Interrupted;
  end
  else if AGit.Line(['write-tree']) <> AGit.Resolve('HEAD^{tree}') then
  begin
    Result := TAtlasVcsSplitProblem.IndexChanged;
  end;
end;

function TAtlasGitCommitSplitPart.UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
var
  mGit: TAtlasGitSplitCalls;
begin
  Result := TAtlasVcsOutcome.Ok;
  mGit := TAtlasGitSplitCalls.Create(FCommand, FRoot, FGitDir);
  try
    try
      AProblem := StateOfUndo(mGit);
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

function TAtlasGitCommitSplitPart.MissingIn(AGit: TAtlasGitSplitCalls; const ABackup: string): TArray<string>;
var
  mText: string;
  mAt: Integer;
begin
  Result := nil;
  // Das Objekt selbst statt git log: log wandelte die Nachricht nach i18n.commitEncoding um.
  mText := VcsUtf8(AGit.Run(['cat-file', 'commit', ABackup]));
  mAt := mText.IndexOf(cBlankLine + cTreeMessage + cBlankLine);
  if mAt >= 0 then
  begin
    Result := mText.Substring(mAt + Length(cBlankLine + cTreeMessage + cBlankLine)).Split([#10],
      TStringSplitOptions.ExcludeEmpty);
  end;
end;

procedure TAtlasGitCommitSplitPart.TakeBack(AGit: TAtlasGitSplitCalls; var AResult: TAtlasVcsSplitResult);
var
  mHead, mBackup: string;
begin
  mHead := AGit.Resolve('HEAD');
  mBackup := AGit.Resolve(AGit.BackupRef);
  AResult.Backup := AGit.BackupRef;
  AResult.NotInBackup := MissingIn(AGit, mBackup);
  // Ab hier lässt sich ein Abbruch fortsetzen.
  AGit.Announce(mHead, '');
  AGit.Writes := True;
  if FileExists(AGit.SavedIndex) then
  begin
    AGit.RestoreIndex(AGit.SavedIndex);
  end
  else
  begin
    AGit.Run(['read-tree', mBackup + '^2']);
  end;
  AGit.MoveHead(mBackup + '^1', mHead);
  AGit.Run(['update-ref', '-d', AGit.ResultRef]);
  AGit.Finish;
  if AGit.ChangedSince(mBackup + '^{tree}', AResult.ChangedFiles) and (AResult.ChangedFiles = nil) then
  begin
    AGit.Run(['update-ref', '-d', AGit.BackupRef]);
    AResult.Backup := '';
    AResult.NotInBackup := nil;
  end;
  if FileExists(AGit.SavedIndex) then
  begin
    TFile.Delete(AGit.SavedIndex);
  end;
end;

function TAtlasGitCommitSplitPart.Undo(out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
var
  mGit: TAtlasGitSplitCalls;
begin
  AResult := Default(TAtlasVcsSplitResult);
  AResult.FailedCommit := -1;
  Result := UndoState(AResult.Problem);
  if (Result <> TAtlasVcsOutcome.Ok) or not (AResult.Problem in [TAtlasVcsSplitProblem.None,
    TAtlasVcsSplitProblem.Interrupted]) then
  begin
    Exit;
  end;
  AResult.Problem := TAtlasVcsSplitProblem.None;
  mGit := TAtlasGitSplitCalls.Create(FCommand, FRoot, FGitDir);
  TAtlasVcsCancellation.Block;
  try
    try
      TakeBack(mGit, AResult);
    except
      // Auch eine gesperrte Datei: Der nächste Versuch macht dort weiter.
      on E: Exception do
      begin
        AResult.Problem := TAtlasVcsSplitProblem.NotRestored;
        AResult.Details := E.Message;
      end;
    end;
  finally
    TAtlasVcsCancellation.Unblock;
    mGit.Free;
  end;
end;

end.
