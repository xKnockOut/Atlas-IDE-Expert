/// <summary>Aufrufe von git für das Aufteilen in Commits (#2589): Sperre, Index, Sicherung und Merkdatei eines Laufs.
/// </summary>
/// <remarks>
/// - WorkingTree liest das Arbeitsverzeichnis in einem eigenen git-Ordner mit einer Kopie des Index (commondir zeigt
///   auf das Repository): Der Index des Benutzers bleibt unberührt, auch wenn die IDE mittendrin endet.
///   Eine Datei, die git nicht aufnehmen kann (Ordner mit eigenem Repository ohne Commit, nicht lesbar), hält die
///   übrigen nicht auf; LeftOut nennt sie, AddMessage den Grund.
/// - RestoreIndex schreibt den Index unter der Sperre von git daneben und ersetzt ihn in einem Schritt.
/// - Die Merkdatei cRunFile steht im git-Ordner, solange HEAD und Index nicht zusammenpassen müssen. Liegt sie beim
///   nächsten Mal noch da und passt HEAD zu ihr, brach ein Lauf ab (IsInterrupted).
/// - Die Referenzen heißen je Arbeitsverzeichnis anders und liegen im gemeinsamen Teil des Repositorys: refs/worktree
///   eines verknüpften Arbeitsverzeichnisses schützt git gc aus dem Haupt-Arbeitsverzeichnis nicht.</remarks>
unit Atlas.VersionControl.Repository.Providers.Git.Internals.SplitCalls;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>Aufrufe von git, die bei einem Fehler EAtlasVcsSplitStopped auslösen.</summary>
  TAtlasGitSplitCalls = class
  public const
    /// <summary>Gesicherter Index im git-Ordner, bis das Aufteilen zurückgenommen oder wiederholt ist.</summary>
    cSavedIndex = 'atlas-split-index';
    /// <summary>Merkdatei im git-Ordner: "HEAD vor dem Schritt" und "Baum des nächsten Commits".</summary>
    cRunFile = 'atlas-split-running';
    /// <summary>Neue Merkdatei, bevor sie an die Stelle der alten tritt.</summary>
    cNewRunFile = 'atlas-split-running-new';
  private
    FCommand: TAtlasVcsCommand;
    FRoot: string;
    FGitDir: string;
    FWrites: Boolean;
    /// <summary>Letzte Meldung von git add, das Dateien ausließ.</summary>
    FAddMessage: string;
    /// <summary>Dateien, die im letzten Baum fehlen.</summary>
    FLeftOut: TArray<string>;
    /// <summary>Ordner mit Objekten und Referenzen; bei verknüpften Arbeitsverzeichnissen nicht FGitDir.</summary>
    function CommonDir: string;
    /// <summary>Name der Referenz für AKind in diesem Arbeitsverzeichnis.</summary>
    function RefOf(const AKind: string): string;
    /// <summary>Legt in AFolder einen git-Ordner mit dem Index und den Einstellungen dieses Arbeitsverzeichnisses an.
    /// </summary>
    procedure CopyGitDir(const AFolder: string);
    /// <summary>Voller Pfad der Datei AName im git-Ordner.</summary>
    function InGitDir(const AName: string): string;
    /// <summary>Nimmt die Dateien AFiles (vollständige Pfade) mit der Einstellung core.safecrlf des Benutzers in den
    /// Index des git-Ordners aus APlace auf, wenn sie Dateien ablehnen kann; EAtlasVcsSplitStopped mit der Meldung von
    /// git, wenn eine nicht geht.</summary>
    procedure AddStrictly(const APlace, AFiles: TArray<string>);
    /// <summary>Pfade aus der Ausgabe AOutput (mit Nullzeichen getrennt), vollständig.</summary>
    function FullPaths(const AOutput: TBytes): TArray<string>;
  public
    /// <summary>Aufrufe über ACommand für die Arbeitskopie ARoot mit dem git-Ordner AGitDir.</summary>
    constructor Create(ACommand: TAtlasVcsCommand; const ARoot, AGitDir: string);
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
    /// <summary>Voller Name des Branchs, auf dem HEAD steht; '' bei losgelöstem HEAD.</summary>
    function Branch: string;
    /// <summary>Baum des Arbeitsverzeichnisses samt neuer Dateien; setzt AddMessage und LeftOut. AStrict nennt Dateien,
    /// die git mit den Einstellungen des Benutzers annehmen muss, sonst EAtlasVcsSplitStopped mit seiner Meldung.
    /// </summary>
    function WorkingTree(const AStrict: TArray<string>): string;
    /// <summary>Dateien, die im Arbeitsverzeichnis anders sind als im Baum ATree, als vollständige Pfade. False, wenn
    /// git es nicht sagen konnte.</summary>
    function ChangedSince(const ATree: string; out AFiles: TArray<string>): Boolean;
    /// <summary>Setzt HEAD bzw. den Branch darin auf ATarget; mit AExpected nur, solange er dort steht.</summary>
    procedure MoveHead(const ATarget, AExpected: string);
    /// <summary>Kopiert den Index nach SavedIndex, in einem Schritt; fehlt er, gibt es danach auch die Kopie nicht.
    /// </summary>
    procedure SaveIndex;
    /// <summary>Setzt den Index auf die Datei ASource zurück, unter der Sperre von git; fehlt ASource, gab es keinen.
    /// </summary>
    procedure RestoreIndex(const ASource: string);
    /// <summary>Schreibt die Merkdatei in einem Schritt: HEAD steht auf AParent, der nächste Commit bekommt den Baum
    /// ATree.</summary>
    procedure Announce(const AParent, ATree: string);
    /// <summary>Entfernt die Merkdatei.</summary>
    procedure Finish;
    /// <summary>Brach ein Lauf ab, und steht HEAD (AHead) noch dort, wo er ihn ließ? AStart: HEAD vor dem Lauf.
    /// </summary>
    function IsInterrupted(const AHead, AStart: string): Boolean;
    /// <summary>Voller Pfad des gesicherten Index.</summary>
    function SavedIndex: string;
    /// <summary>Referenz auf die Sicherung: Commit mit dem Arbeitsverzeichnis samt neuer Dateien, Eltern sind HEAD und
    /// der Index von vorher.</summary>
    function BackupRef: string;
    /// <summary>Referenz auf den letzten Commit des Aufteilens.</summary>
    function ResultRef: string;
    /// <summary>Schreibt der Lauf gerade? Dann stammt eine Sperre, die ein beendetes git liegen lässt, von ihm und wird
    /// gelöscht.</summary>
    property Writes: Boolean read FWrites write FWrites;
    /// <summary>Meldung von git beim letzten WorkingTree, wenn es nicht alles aufnehmen konnte, sonst ''.</summary>
    property AddMessage: string read FAddMessage;
    /// <summary>Dateien und Ordner, die im letzten WorkingTree fehlen oder darin alt sind; vollständige Pfade.
    /// </summary>
    property LeftOut: TArray<string> read FLeftOut;
  end;

implementation

uses
  System.IOUtils,
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  Atlas.WinBase.Files,
  {$ELSE}
  System.DateUtils,
  {$ENDIF}
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Internals.Text;

const
  /// <summary>Datei des Index und ihre Sperre im git-Ordner.</summary>
  cIndexFile = 'index';
  cIndexLock = 'index.lock';
  /// <summary>Neuer Index, bevor er zur Sperre und dann zum Index wird.</summary>
  cNewIndex = 'atlas-split-new';
  /// <summary>Verweis eines verknüpften Arbeitsverzeichnisses auf den gemeinsamen git-Ordner.</summary>
  cCommonFile = 'commondir';
  /// <summary>Geteilter Index (core.splitIndex): Der Index verweist auf eine dieser Dateien neben sich.</summary>
  cSharedIndexes = 'sharedindex.*';
  /// <summary>Einstellungen, die nur für ein Arbeitsverzeichnis gelten.</summary>
  cOwnFiles: array[0..1] of string = ('config.worktree', 'info/sparse-checkout');
  /// <summary>Gemeinsamer Anfang der Referenzen.</summary>
  cRefs = 'refs/atlas/';
  cBackupKind = 'split-backup';
  cResultKind = 'split-result';
  /// <summary>So oft und so lange (ms) wartet RestoreIndex auf die Sperre eines anderen Aufrufs von git.</summary>
  cLockTries = 40;
  cLockWaitMs = 50;
  /// <summary>Dateien bzw. Ordner im git-Ordner, solange Merge, Rebase und Ähnliches laufen, und die Sperre.</summary>
  cBusyMarks: array[0..5] of string = ('MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'rebase-merge',
    'rebase-apply', cIndexLock);
  /// <summary>Eintrag im Reflog, wenn HEAD zurückgeht.</summary>
  cReflog = 'atlas: undo split commits';
  /// <summary>Exit-Code von git add --ignore-errors, wenn einzelne Dateien fehlen.</summary>
  cSomeLeftOut = 1;
  /// <summary>Höchstens so viele Dateien je Aufruf (Länge der Befehlszeile).</summary>
  cBatch = 50;

/// <summary>Kopiert ASource nach ATarget, wenn es die Datei gibt, und legt den Ordner dafür an.</summary>
procedure CopyIfExists(const ASource, ATarget: string);
begin
  if FileExists(ASource) then
  begin
    ForceDirectories(ExtractFileDir(ATarget));
    TFile.Copy(ASource, ATarget, True);
  end;
end;

/// <summary>Kopiert den Index ASource nach ATarget. git vertraut den gemerkten Zeiten nur bei Dateien, die älter sind
/// als der Index selbst; eine Kopie mit neuerer Zeit übersähe eine Änderung aus derselben Zeitscheibe. Windows behält
/// die Zeit beim Kopieren, sonst gilt die Kopie als eine Sekunde älter.</summary>
procedure CopyIndex(const ASource, ATarget: string);
begin
  TFile.Copy(ASource, ATarget, True);
  {$IFNDEF MSWINDOWS}
  TFile.SetLastWriteTime(ATarget, IncSecond(TFile.GetLastWriteTime(ASource), -1));
  {$ENDIF}
end;

/// <summary>AName als Teil einer Referenz: Jedes Zeichen, das darin stören könnte, und der Strich selbst stehen als
/// Strich mit vier Hexziffern da, damit verschiedene Namen verschieden bleiben.</summary>
function RefName(const AName: string): string;
const
  cHexDigits = 4;
var
  mIndex: Integer;
  mParts: TArray<string>;
begin
  mParts := nil;
  SetLength(mParts, Length(AName));
  for mIndex := 1 to Length(AName) do
  begin
    mParts[mIndex - 1] := AName[mIndex];
    if not CharInSet(AName[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
    begin
      mParts[mIndex - 1] := '-' + IntToHex(Ord(AName[mIndex]), cHexDigits);
    end;
  end;
  Result := string.Join('', mParts);
end;

/// <summary>Macht die Datei ANew zur Sperre ALock; False, wenn ein anderer Lauf von git sie hält. Unter Windows ist das
/// Umbenennen selbst die Prüfung: Es scheitert, wenn es ALock schon gibt.</summary>
function TakeLock(const ANew, ALock: string): Boolean;
begin
  Result := not FileExists(ALock) and RenameFile(ANew, ALock);
end;

/// <summary>Ersetzt ATarget in einem Schritt durch ASource.</summary>
function ReplaceFile(const ASource, ATarget: string): Boolean;
{$IFDEF MSWINDOWS}
var
  mError: Cardinal;
begin
  Result := TAtlasAtomicReplace.Replace(ASource, ATarget, mError);
end;
{$ELSE}
begin
  Result := RenameFile(ASource, ATarget);
end;
{$ENDIF}

{ TAtlasGitSplitCalls }

constructor TAtlasGitSplitCalls.Create(ACommand: TAtlasVcsCommand; const ARoot, AGitDir: string);
begin
  inherited Create;
  FCommand := ACommand;
  FRoot := ARoot;
  FGitDir := AGitDir;
end;

function TAtlasGitSplitCalls.InGitDir(const AName: string): string;
begin
  Result := TPath.Combine(FGitDir, AName);
end;

function TAtlasGitSplitCalls.Answer(const AArguments: TArray<string>): TAtlasVcsRunResult;
begin
  Result := FCommand.Answer(['--no-optional-locks', '-c', 'core.quotepath=off', '-c', 'color.ui=false', '-c',
    'i18n.commitEncoding=utf-8'] + AArguments);
  if Result.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    // Vor dem Lauf gab es keine Sperre; die eines beendeten git bleibt sonst für immer liegen.
    if FWrites and (Result.Outcome in [TAtlasVcsOutcome.TimedOut, TAtlasVcsOutcome.Cancelled]) and
      FileExists(InGitDir(cIndexLock)) then
    begin
      TFile.Delete(InGitDir(cIndexLock));
    end;
    EAtlasVcsSplitStopped.Check(Result);
  end;
end;

function TAtlasGitSplitCalls.Run(const AArguments: TArray<string>): TBytes;
var
  mAnswer: TAtlasVcsRunResult;
begin
  mAnswer := Answer(AArguments);
  EAtlasVcsSplitStopped.Check(mAnswer);
  Result := mAnswer.Output;
end;

function TAtlasGitSplitCalls.Line(const AArguments: TArray<string>): string;
begin
  Result := Trim(VcsUtf8(Run(AArguments)));
end;

function TAtlasGitSplitCalls.Resolve(const ARevision: string): string;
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

function TAtlasGitSplitCalls.Branch: string;
var
  mAnswer: TAtlasVcsRunResult;
begin
  Result := '';
  mAnswer := Answer(['symbolic-ref', '-q', 'HEAD']);
  if mAnswer.ExitCode = 0 then
  begin
    Result := Trim(VcsUtf8(mAnswer.Output));
  end;
end;

function TAtlasGitSplitCalls.IsBusy: Boolean;
var
  mMark: string;
begin
  Result := False;
  for mMark in cBusyMarks do
  begin
    if FileExists(InGitDir(mMark)) or DirectoryExists(InGitDir(mMark)) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasGitSplitCalls.CommonDir: string;
begin
  Result := FGitDir;
  if FileExists(InGitDir(cCommonFile)) then
  begin
    Result := ExpandFileName(InGitDir(Trim(TFile.ReadAllText(InGitDir(cCommonFile), TEncoding.UTF8))
      .Replace('/', PathDelim)));
  end;
end;

procedure TAtlasGitSplitCalls.CopyGitDir(const AFolder: string);
var
  mName: string;
begin
  TFile.WriteAllBytes(TPath.Combine(AFolder, 'HEAD'), TEncoding.ASCII.GetBytes(Resolve('HEAD') + #10));
  TFile.WriteAllBytes(TPath.Combine(AFolder, cCommonFile), TEncoding.UTF8.GetBytes(CommonDir + #10));
  if FileExists(InGitDir(cIndexFile)) then
  begin
    CopyIndex(InGitDir(cIndexFile), TPath.Combine(AFolder, cIndexFile));
  end;
  for mName in cOwnFiles do
  begin
    CopyIfExists(InGitDir(mName.Replace('/', PathDelim)), TPath.Combine(AFolder, mName.Replace('/', PathDelim)));
  end;
  for mName in TDirectory.GetFiles(FGitDir, cSharedIndexes) do
  begin
    CopyIfExists(mName, TPath.Combine(AFolder, ExtractFileName(mName)));
  end;
end;

function TAtlasGitSplitCalls.FullPaths(const AOutput: TBytes): TArray<string>;
var
  mPath: string;
begin
  Result := nil;
  for mPath in VcsUtf8(AOutput).Split([#0]) do
  begin
    if mPath <> '' then
    begin
      Result := Result + [IncludeTrailingPathDelimiter(FRoot) + mPath.Replace('/', PathDelim)];
    end;
  end;
end;

procedure TAtlasGitSplitCalls.AddStrictly(const APlace, AFiles: TArray<string>);
var
  mPaths: TArray<string>;
  mFile, mPath: string;
  mFrom: Integer;
  mSetting: TAtlasVcsRunResult;
begin
  // Nur mit "true" lehnt git Dateien ab; "warn" ist kein Wahrheitswert und endet mit einem Fehler.
  mSetting := Answer(['config', '--type=bool', '--get', 'core.safecrlf']);
  if (mSetting.ExitCode <> 0) or (Trim(VcsUtf8(mSetting.Output)) <> 'true') then
  begin
    Exit;
  end;
  mPaths := nil;
  for mFile in AFiles do
  begin
    if FileExists(mFile) and VcsRelativePath(FRoot, mFile, mPath) then
    begin
      mPaths := mPaths + [mPath];
    end;
  end;
  mFrom := 0;
  while mFrom < Length(mPaths) do
  begin
    Run(TArray<string>.Create('--literal-pathspecs') + APlace + TArray<string>.Create('add', '--') +
      Copy(mPaths, mFrom, cBatch));
    Inc(mFrom, cBatch);
  end;
end;

function TAtlasGitSplitCalls.WorkingTree(const AStrict: TArray<string>): string;
var
  mFolder: string;
  mPlace: TArray<string>;
  mAnswer: TAtlasVcsRunResult;
begin
  FAddMessage := '';
  FLeftOut := nil;
  mFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  ForceDirectories(mFolder);
  try
    CopyGitDir(mFolder);
    mPlace := ['--git-dir=' + mFolder, '--work-tree=' + FRoot];
    AddStrictly(mPlace, AStrict);
    // Eine Datei, die nicht zum Plan gehört, darf das Aufteilen nicht verhindern: safecrlf bräche alles ab.
    mAnswer := Answer(TArray<string>.Create('-c', 'core.safecrlf=false') + mPlace +
      TArray<string>.Create('add', '-A', '--ignore-errors', '--', ':/'));
    if mAnswer.ExitCode = cSomeLeftOut then
    begin
      FAddMessage := Trim(mAnswer.ErrorText);
      FLeftOut := FullPaths(Run(mPlace + ['diff', '--name-only', '-z', '--no-renames', '--no-ext-diff'])) +
        FullPaths(Run(mPlace + ['ls-files', '--others', '--exclude-standard', '-z', '--', ':/']));
    end
    else
    begin
      EAtlasVcsSplitStopped.Check(mAnswer);
    end;
    Result := Line(mPlace + ['write-tree']);
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

function TAtlasGitSplitCalls.ChangedSince(const ATree: string; out AFiles: TArray<string>): Boolean;
begin
  AFiles := nil;
  try
    AFiles := FullPaths(Run(['diff-tree', '-r', '-z', '--name-only', '--no-renames', ATree, WorkingTree(nil)]));
    Result := True;
  except
    on E: EAtlasVcsSplitStopped do
    begin
      Result := False;
    end;
  end;
end;

procedure TAtlasGitSplitCalls.MoveHead(const ATarget, AExpected: string);
var
  mArguments: TArray<string>;
begin
  mArguments := ['update-ref', '-m', cReflog, 'HEAD', ATarget];
  if AExpected <> '' then
  begin
    mArguments := mArguments + [AExpected];
  end;
  Run(mArguments);
end;

procedure TAtlasGitSplitCalls.SaveIndex;
begin
  if FileExists(InGitDir(cIndexFile)) then
  begin
    CopyIndex(InGitDir(cIndexFile), InGitDir(cNewIndex));
    if not ReplaceFile(InGitDir(cNewIndex), SavedIndex) then
    begin
      TFile.Delete(InGitDir(cNewIndex));
      raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Busy, cSavedIndex);
    end;
  end
  else if FileExists(SavedIndex) then
  begin
    TFile.Delete(SavedIndex);
  end;
end;

procedure TAtlasGitSplitCalls.RestoreIndex(const ASource: string);
var
  mLock, mNew: string;
  mTry: Integer;
begin
  mLock := InGitDir(cIndexLock);
  mNew := InGitDir(cNewIndex);
  if FileExists(ASource) then
  begin
    CopyIndex(ASource, mNew);
  end
  else
  begin
    TFile.WriteAllBytes(mNew, nil);
  end;
  mTry := 0;
  while not TakeLock(mNew, mLock) do
  begin
    Inc(mTry);
    if mTry > cLockTries then
    begin
      TFile.Delete(mNew);
      raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Busy, cIndexLock);
    end;
    Sleep(cLockWaitMs);
  end;
  if not FileExists(ASource) then
  begin
    TFile.Delete(InGitDir(cIndexFile));
    TFile.Delete(mLock);
  end
  else if not ReplaceFile(mLock, InGitDir(cIndexFile)) then
  begin
    TFile.Delete(mLock);
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Busy, cIndexFile);
  end;
end;

procedure TAtlasGitSplitCalls.Announce(const AParent, ATree: string);
begin
  TFile.WriteAllBytes(InGitDir(cNewRunFile), TEncoding.ASCII.GetBytes(AParent + ' ' + ATree));
  if not ReplaceFile(InGitDir(cNewRunFile), InGitDir(cRunFile)) then
  begin
    TFile.Delete(InGitDir(cNewRunFile));
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Busy, cRunFile);
  end;
end;

procedure TAtlasGitSplitCalls.Finish;
begin
  if FileExists(InGitDir(cRunFile)) then
  begin
    TFile.Delete(InGitDir(cRunFile));
  end;
end;

function TAtlasGitSplitCalls.IsInterrupted(const AHead, AStart: string): Boolean;
var
  mParts: TArray<string>;
begin
  Result := False;
  if not FileExists(InGitDir(cRunFile)) then
  begin
    Exit;
  end;
  mParts := TFile.ReadAllText(InGitDir(cRunFile), TEncoding.ASCII).Split([' ']);
  if Length(mParts) = 2 then
  begin
    // Der Commit kann noch entstanden sein, bevor die Merkdatei den nächsten nannte.
    Result := (AHead = AStart) or (AHead = mParts[0]) or
      ((Resolve(AHead + '^1') = mParts[0]) and (Resolve(AHead + '^{tree}') = mParts[1]));
  end;
end;

function TAtlasGitSplitCalls.SavedIndex: string;
begin
  Result := InGitDir(cSavedIndex);
end;

function TAtlasGitSplitCalls.RefOf(const AKind: string): string;
begin
  Result := cRefs + AKind + '/main';
  if FileExists(InGitDir(cCommonFile)) then
  begin
    Result := cRefs + AKind + '/worktrees/' + RefName(ExtractFileName(ExcludeTrailingPathDelimiter(FGitDir)));
  end;
end;

function TAtlasGitSplitCalls.BackupRef: string;
begin
  Result := RefOf(cBackupKind);
end;

function TAtlasGitSplitCalls.ResultRef: string;
begin
  Result := RefOf(cResultKind);
end;

end.
