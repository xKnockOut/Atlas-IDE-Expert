/// <summary>Änderungen auf Änderungslisten verteilen und zurücknehmen, Teil von TAtlasSvnVersionControl (#2589).
/// </summary>
/// <remarks>
/// SVN überträgt immer ganze Dateien. Jeder Commit des Plans wird deshalb eine Änderungsliste (svn changelist) mit dem
/// Namen "Atlas &lt;Nummer&gt;: &lt;erste Zeile der Nachricht&gt;"; eine Datei mit Blöcken für mehrere Commits kommt in
/// den ersten. Übertragen wird danach je Liste (svn commit --changelist). Befehle, alle ohne Server:
///   status --xml .                     Dateien und ihre Listen
///   changelist &lt;Name&gt; &lt;Pfad&gt;@ …        aufnehmen, je cBatch Pfade ein Aufruf
///   changelist --remove &lt;Pfad&gt;@ …      herausnehmen
/// Listen früherer Läufe löst Apply auf. Dateien in anderen Listen und nicht versionierte Dateien bleiben außen vor.
/// Ordner nimmt svn in keine Liste auf. Dateien aus neuen, verschobenen und gelöschten Ordnern und fehlende Dateien
/// ließen sich über eine Liste nicht übertragen: Sie kommen in keine, das Ergebnis nennt sie (NeedFolder).
/// </remarks>
unit Atlas.VersionControl.Repository.Providers.Svn.Internals.CommitSplit;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>IAtlasVcsCommitSplit für SVN, Teil des Ganzen, das auch die Referenzen zählt.</summary>
  TAtlasSvnCommitSplitPart = class(TAggregatedObject, IAtlasVcsCommitSplit)
  public const
    /// <summary>Höchstens so viele Zeichen der Nachricht stehen im Namen einer Liste.</summary>
    cMaxTitle = 80;
  private
    FRoot: string;
    /// <summary>Eigener Befehl mit langem Zeitlimit: status liest die ganze Arbeitskopie.</summary>
    FCommand: TAtlasVcsCommand;
  public
    /// <summary>Teil des Ganzen AController mit der Wurzel ARoot; svn AExecutable läuft über ARunner.</summary>
    constructor Create(const AController: IInterface; const ARoot: string; const ARunner: IAtlasVcsRunner;
      const AExecutable: string);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Apply(const APlan: TAtlasVcsSplitPlan; out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Undo(out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
    /// <summary>Name der Liste zum Commit ACommit (ab 0) mit der Nachricht AMessage.</summary>
    class function ListName(ACommit: Integer; const AMessage: string): string; static;
    /// <summary>Stammt die Liste AName vom Aufteilen?</summary>
    class function IsOwnList(const AName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Internals.SvnParser,
  Atlas.VersionControl.Repository.Internals.Text;

const
  /// <summary>Anfang und Trenner im Namen einer Liste: "Atlas 1: Titel".</summary>
  cListPrefix = 'Atlas ';
  cListSeparator = ': ';
  /// <summary>Höchstens so viele Dateien je Aufruf (Länge der Befehlszeile).</summary>
  cBatch = 50;

type
{$SCOPEDENUMS ON}
  /// <summary>Wohin eine Datei des Plans gehört. List: in ihre Änderungsliste. Folder: in keine, weil svn sie nur mit
  /// einem Ordner oder erst nach svn delete überträgt. Outside: nicht versioniert oder in einer fremden Liste.
  /// </summary>
  TFilePlace = (List, Folder, Outside);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Lauf von Apply oder Undo.</summary>
  TChangeListRun = class(TAtlasVcsSplitRun)
  private
    FCommand: TAtlasVcsCommand;
    FRoot: string;
    /// <summary>Einträge von svn status vor dem Lauf.</summary>
    FPaths: TArray<TAtlasSvnListedPath>;
    /// <summary>Stelle in FPaths je Pfad in Kleinschreibung.</summary>
    FIndex: TDictionary<string, Integer>;
    /// <summary>Schon in eine neue Liste aufgenommene Dateien.</summary>
    FAdded: TArray<string>;
    /// <summary>Commit, dessen Liste gerade entsteht; -1 vor der ersten.</summary>
    FCurrent: Integer;
    /// <summary>Nahm der Lauf einen gelöschten Eintrag auf? Er kann ein Ordner sein, den svn dabei übergeht; svn status
    /// nennt seine Art nicht.</summary>
    FTookDeleted: Boolean;
    /// <summary>Einträge von svn status.</summary>
    function Status: TArray<TAtlasSvnListedPath>;
    /// <summary>changelist mit AArguments für die Dateien APaths.</summary>
    procedure Change(const AArguments, APaths: TArray<string>);
    /// <summary>Eintrag zu APath, sonst zum nächsten Ordner darüber, der auch für seinen Inhalt gilt (svn nennt von
    /// neuen, gelöschten und verschobenen Ordnern nur den Ordner); False ohne.</summary>
    function Find(const APath: string; out AEntry: TAtlasSvnListedPath): Boolean;
    /// <summary>Ist ein Ordner über APath selbst neu, verschoben oder gelöscht?</summary>
    function IsBelowScheduled(const APath: string): Boolean;
    /// <summary>Wohin APath gehört; EAtlasVcsSplitStopped mit Changed, wenn svn dort nichts mehr meldet.</summary>
    function PlaceOf(const APath: string): TFilePlace;
    /// <summary>Nimmt AFile samt ihrem bisherigen Pfad in AFiles auf, sonst in AResult.</summary>
    procedure Take(const AFile: TAtlasVcsSplitFile; var AFiles: TArray<string>; var AResult: TAtlasVcsSplitResult);
    /// <summary>Nimmt gelöschte Ordner, die svn in keine Liste aufnahm, nach NeedFolder und leert die Namen von Listen,
    /// die es deshalb nicht gibt.</summary>
    procedure DropFolders(var AResult: TAtlasVcsSplitResult);
    /// <summary>Dateien der Listen vom Aufteilen; mit AName nur dieser Liste.</summary>
    function OwnPaths(const AName: string): TArray<string>;
    /// <summary>Namen der Listen vom Aufteilen.</summary>
    function OwnLists: TArray<string>;
  public
    /// <summary>Lauf in der Wurzel ARoot; ACommand gehört dem Aufrufer.</summary>
    constructor Create(ACommand: TAtlasVcsCommand; const ARoot: string);
    destructor Destroy; override;
    /// <summary>Liest den Stand der Arbeitskopie.</summary>
    procedure Read;
    /// <summary>Legt die Listen zu APlan an; Namen und ausgelassene Dateien stehen in AResult.</summary>
    procedure Execute(const APlan: TAtlasVcsSplitPlan; var AResult: TAtlasVcsSplitResult);
    /// <summary>Stellt die Listen von vorher wieder her.</summary>
    procedure Rollback(var AResult: TAtlasVcsSplitResult); override;
    /// <summary>Löst alle Listen vom Aufteilen auf.</summary>
    procedure RemoveOwn;
    /// <summary>Gibt es Listen vom Aufteilen?</summary>
    function HasOwn: Boolean;
    /// <inheritdoc/>
    function Current: Integer; override;
  end;

{ TChangeListRun }

constructor TChangeListRun.Create(ACommand: TAtlasVcsCommand; const ARoot: string);
begin
  inherited Create;
  FCommand := ACommand;
  FRoot := ARoot;
  FCurrent := -1;
  FIndex := TDictionary<string, Integer>.Create;
end;

destructor TChangeListRun.Destroy;
begin
  FIndex.Free;
  inherited;
end;

function TChangeListRun.Status: TArray<TAtlasSvnListedPath>;
var
  mAnswer: TAtlasVcsRunResult;
begin
  mAnswer := FCommand.Answer(['status', '--xml', '.', '--non-interactive']);
  EAtlasVcsSplitStopped.Check(mAnswer);
  Result := TAtlasSvnParser.ParseChangeLists(VcsUtf8(mAnswer.Output), FRoot);
end;

procedure TChangeListRun.Read;
var
  mIndex: Integer;
begin
  FPaths := Status;
  FIndex.Clear;
  for mIndex := 0 to High(FPaths) do
  begin
    FIndex.AddOrSetValue(TPathKeys.KeyOf(FPaths[mIndex].Path), mIndex);
  end;
end;

procedure TChangeListRun.Change(const AArguments, APaths: TArray<string>);
var
  mTargets: TArray<string>;
  mPath, mRelative: string;
  mFrom: Integer;
begin
  mTargets := nil;
  for mPath in APaths do
  begin
    if VcsRelativePath(FRoot, mPath, mRelative) then
    begin
      mTargets := mTargets + [VcsSvnTarget(mRelative)];
    end;
  end;
  mFrom := 0;
  while mFrom < Length(mTargets) do
  begin
    EAtlasVcsSplitStopped.Check(FCommand.Answer(TArray<string>.Create('changelist', '--quiet', '--non-interactive') +
      AArguments + Copy(mTargets, mFrom, cBatch)));
    Inc(mFrom, cBatch);
  end;
end;

function TChangeListRun.Find(const APath: string; out AEntry: TAtlasSvnListedPath): Boolean;
var
  mPath, mParent: string;
  mIndex: Integer;
begin
  mParent := APath;
  repeat
    mPath := mParent;
    Result := FIndex.TryGetValue(TPathKeys.KeyOf(mPath), mIndex) and ((mPath = APath) or FPaths[mIndex].Covers);
    mParent := ExtractFileDir(mPath);
  until Result or (mParent = mPath) or (Length(mParent) < Length(FRoot));
  AEntry := Default(TAtlasSvnListedPath);
  if Result then
  begin
    AEntry := FPaths[mIndex];
  end;
end;

function TChangeListRun.IsBelowScheduled(const APath: string): Boolean;
var
  mFolder: string;
  mIndex: Integer;
begin
  Result := False;
  mFolder := ExtractFileDir(APath);
  while not Result and (Length(mFolder) >= Length(FRoot)) and (mFolder <> ExtractFileDir(mFolder)) do
  begin
    Result := FIndex.TryGetValue(TPathKeys.KeyOf(mFolder), mIndex) and FPaths[mIndex].Scheduled;
    mFolder := ExtractFileDir(mFolder);
  end;
end;

function TChangeListRun.PlaceOf(const APath: string): TFilePlace;
var
  mEntry: TAtlasSvnListedPath;
begin
  if not Find(APath, mEntry) then
  begin
    raise EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Changed, APath);
  end;
  Result := TFilePlace.List;
  if not mEntry.Versioned or
    ((mEntry.ChangeList <> '') and not TAtlasSvnCommitSplitPart.IsOwnList(mEntry.ChangeList)) then
  begin
    Result := TFilePlace.Outside;
  end
  else if mEntry.Missing or IsBelowScheduled(APath) then
  begin
    Result := TFilePlace.Folder;
  end
  else if mEntry.Scheduled and not FileExists(APath) then
  begin
    FTookDeleted := True;
  end;
end;

procedure TChangeListRun.Take(const AFile: TAtlasVcsSplitFile; var AFiles: TArray<string>;
  var AResult: TAtlasVcsSplitResult);
var
  mPaths: TArray<string>;
  mPlace, mOldPlace: TFilePlace;
begin
  mPaths := [AFile.Path];
  mPlace := PlaceOf(AFile.Path);
  if AFile.OldPath <> '' then
  begin
    // svn überträgt beide Hälften einer Umbenennung nur zusammen.
    mPaths := mPaths + [AFile.OldPath];
    mOldPlace := PlaceOf(AFile.OldPath);
    if mOldPlace > mPlace then
    begin
      mPlace := mOldPlace;
    end;
  end;
  case mPlace of
    TFilePlace.List:
      AFiles := AFiles + mPaths;
    TFilePlace.Folder:
      AResult.NeedFolder := AResult.NeedFolder + mPaths;
  else
    AResult.Skipped := AResult.Skipped + mPaths;
  end;
end;

procedure TChangeListRun.DropFolders(var AResult: TAtlasVcsSplitResult);
var
  mPath: TAtlasSvnListedPath;
  mListed: TDictionary<string, Boolean>;
  mName: string;
  mIndex: Integer;
begin
  if not FTookDeleted then
  begin
    Exit;
  end;
  mListed := TDictionary<string, Boolean>.Create;
  try
    for mPath in Status do
    begin
      if TAtlasSvnCommitSplitPart.IsOwnList(mPath.ChangeList) then
      begin
        mListed.AddOrSetValue(TPathKeys.KeyOf(mPath.Path), True);
        mListed.AddOrSetValue(mPath.ChangeList, True);
      end;
    end;
    for mName in FAdded do
    begin
      if not mListed.ContainsKey(TPathKeys.KeyOf(mName)) then
      begin
        AResult.NeedFolder := AResult.NeedFolder + [mName];
      end;
    end;
    for mIndex := 0 to High(AResult.Commits) do
    begin
      if not mListed.ContainsKey(AResult.Commits[mIndex]) then
      begin
        AResult.Commits[mIndex] := '';
      end;
    end;
  finally
    mListed.Free;
  end;
end;

function TChangeListRun.OwnPaths(const AName: string): TArray<string>;
var
  mPath: TAtlasSvnListedPath;
begin
  Result := nil;
  for mPath in FPaths do
  begin
    if TAtlasSvnCommitSplitPart.IsOwnList(mPath.ChangeList) and ((AName = '') or (AName = mPath.ChangeList)) then
    begin
      Result := Result + [mPath.Path];
    end;
  end;
end;

function TChangeListRun.OwnLists: TArray<string>;
var
  mPath: TAtlasSvnListedPath;
  mLast: string;
begin
  Result := nil;
  mLast := '';
  // svn nennt die Einträge einer Liste hintereinander.
  for mPath in FPaths do
  begin
    if TAtlasSvnCommitSplitPart.IsOwnList(mPath.ChangeList) and (mPath.ChangeList <> mLast) then
    begin
      Result := Result + [mPath.ChangeList];
      mLast := mPath.ChangeList;
    end;
  end;
end;

function TChangeListRun.HasOwn: Boolean;
begin
  Result := OwnLists <> nil;
end;

function TChangeListRun.Current: Integer;
begin
  Result := FCurrent;
end;

procedure TChangeListRun.RemoveOwn;
begin
  Change(['--remove'], OwnPaths(''));
end;

procedure TChangeListRun.Execute(const APlan: TAtlasVcsSplitPlan; var AResult: TAtlasVcsSplitResult);
var
  mFiles: TArray<TArray<string>>;
  mFile: TAtlasVcsSplitFile;
  mCommit: Integer;
  mName: string;
begin
  Read;
  mFiles := nil;
  SetLength(mFiles, Length(APlan.Messages));
  for mFile in APlan.Files do
  begin
    mCommit := TAtlasVcsSplitContent.FirstCommit(mFile);
    if mCommit <> TAtlasVcsSplitBlock.cNoCommit then
    begin
      Take(mFile, mFiles[mCommit], AResult);
    end;
  end;
  RemoveOwn;
  for mCommit := 0 to High(mFiles) do
  begin
    FCurrent := mCommit;
    mName := '';
    if mFiles[mCommit] <> nil then
    begin
      mName := TAtlasSvnCommitSplitPart.ListName(mCommit, APlan.Messages[mCommit]);
      FAdded := FAdded + mFiles[mCommit];
      Change([mName], mFiles[mCommit]);
    end;
    AResult.Commits := AResult.Commits + [mName];
  end;
  DropFolders(AResult);
end;

procedure TChangeListRun.Rollback(var AResult: TAtlasVcsSplitResult);
var
  mName: string;
begin
  Change(['--remove'], FAdded);
  for mName in OwnLists do
  begin
    Change([mName], OwnPaths(mName));
  end;
end;

{ TAtlasSvnCommitSplitPart }

constructor TAtlasSvnCommitSplitPart.Create(const AController: IInterface; const ARoot: string;
  const ARunner: IAtlasVcsRunner; const AExecutable: string);
begin
  inherited Create(AController);
  FRoot := ARoot;
  FCommand := TAtlasVcsCommand.Create(ARunner, AExecutable, ARoot, TAtlasVcsBranchStep.cLongTimeoutMs);
end;

destructor TAtlasSvnCommitSplitPart.Destroy;
begin
  FCommand.Free;
  inherited;
end;

class function TAtlasSvnCommitSplitPart.ListName(ACommit: Integer; const AMessage: string): string;
var
  mTitle: string;
  mEnd: Integer;
begin
  // Erste Zeile der Nachricht; sie darf leer sein.
  mTitle := Trim(AMessage);
  mEnd := mTitle.IndexOf(#10);
  if mEnd >= 0 then
  begin
    mTitle := mTitle.Substring(0, mEnd);
  end;
  Result := cListPrefix + (ACommit + 1).ToString + cListSeparator + Trim(Copy(mTitle, 1, cMaxTitle));
end;

class function TAtlasSvnCommitSplitPart.IsOwnList(const AName: string): Boolean;
var
  mSeparator, mNumber: Integer;
begin
  mSeparator := AName.IndexOf(cListSeparator);
  Result := AName.StartsWith(cListPrefix) and (mSeparator > 0) and
    TryStrToInt(AName.Substring(Length(cListPrefix), mSeparator - Length(cListPrefix)), mNumber);
end;

function TAtlasSvnCommitSplitPart.Apply(const APlan: TAtlasVcsSplitPlan;
  out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
var
  mRun: TChangeListRun;
begin
  AResult := Default(TAtlasVcsSplitResult);
  AResult.FailedCommit := -1;
  Result := TAtlasVcsOutcome.Ok;
  mRun := TChangeListRun.Create(FCommand, FRoot);
  try
    try
      mRun.Execute(APlan, AResult);
    except
      on E: Exception do
      begin
        Result := mRun.Undo(E, AResult);
      end;
    end;
  finally
    mRun.Free;
  end;
end;

function TAtlasSvnCommitSplitPart.UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
var
  mRun: TChangeListRun;
begin
  Result := TAtlasVcsOutcome.Ok;
  AProblem := TAtlasVcsSplitProblem.Nothing;
  mRun := TChangeListRun.Create(FCommand, FRoot);
  try
    try
      mRun.Read;
      if mRun.HasOwn then
      begin
        AProblem := TAtlasVcsSplitProblem.None;
      end;
    except
      on E: EAtlasVcsSplitStopped do
      begin
        AProblem := E.Problem;
        Result := E.Outcome;
      end;
    end;
  finally
    mRun.Free;
  end;
end;

function TAtlasSvnCommitSplitPart.Undo(out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
var
  mRun: TChangeListRun;
begin
  AResult := Default(TAtlasVcsSplitResult);
  AResult.FailedCommit := -1;
  Result := UndoState(AResult.Problem);
  if (Result <> TAtlasVcsOutcome.Ok) or (AResult.Problem <> TAtlasVcsSplitProblem.None) then
  begin
    Exit;
  end;
  mRun := TChangeListRun.Create(FCommand, FRoot);
  try
    try
      mRun.Read;
      mRun.RemoveOwn;
    except
      on E: EAtlasVcsSplitStopped do
      begin
        AResult.Problem := E.Problem;
        Result := E.Outcome;
      end;
    end;
  finally
    mRun.Free;
  end;
end;

end.
