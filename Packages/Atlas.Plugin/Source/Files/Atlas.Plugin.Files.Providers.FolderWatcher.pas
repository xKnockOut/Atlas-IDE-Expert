/// <summary>Beobachtet Ordner samt Unterordnern mit ReadDirectoryChangesW und meldet jedes Ereignis an
/// TAtlasWatchedChanges.</summary>
/// <remarks>
/// Beobachtet Ordner samt Unterordnern mit ReadDirectoryChangesW (#395) und
/// gibt jedes Ereignis an TAtlasWatchedChanges weiter. Je Wurzel ein Thread;
/// gelesen wird überlappend, damit Stop den Thread sofort beenden kann.
/// Läuft der Puffer über (sehr viele Änderungen auf einmal), gehen die
/// Ereignisse dieses Durchgangs verloren; der Server liest die Dateien dann
/// spätestens beim nächsten Öffnen oder Indexlauf.
/// </remarks>
unit Atlas.Plugin.Files.Providers.FolderWatcher;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Winapi.Windows,
  Atlas.Plugin.Files.WatchedChanges,
  Atlas.Plugin.Files.Contract;

type
  TAtlasFolderWatcher = class(TInterfacedObject, IAtlasFolderWatcher)
  private type
    TWatchThread = class(TThread)
    private
      FRoot: string;
      FChanges: TAtlasWatchedChanges;
      FStopEvent: THandle;
      /// <summary>Meldet die Einträge des Puffers ABuffer als rohe Ereignisse unter der Wurzel an die
      /// Änderungen.</summary>
      procedure Report(ABuffer: PByte);
      /// <summary>Liest Änderungen in ADirectory überlappend, bis Stop oder ein Fehler das Lesen beendet.</summary>
      procedure Watch(ADirectory: THandle);
    protected
      procedure Execute; override;
    public
      /// <summary>Thread für die Wurzel ARoot (in der Form von TAtlasWatchedChanges.FolderOf), der an AChanges
      /// meldet.</summary>
      constructor Create(const ARoot: string; AChanges: TAtlasWatchedChanges);
      destructor Destroy; override;
      /// <summary>Beendet den Thread und wartet auf ihn.</summary>
      procedure Stop;
      /// <summary>Beobachtete Wurzel.</summary>
      property Root: string read FRoot;
    end;
  private
    FChanges: TAtlasWatchedChanges;
    FThreads: TObjectList<TWatchThread>;
  public
    /// <summary>AChanges gehört weiter dem Aufrufer und muss den Beobachter überleben.</summary>
    constructor Create(AChanges: TAtlasWatchedChanges);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure SetRoots(const ARoots: TArray<string>);
    /// <inheritdoc/>
    function Roots: TArray<string>;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.Guard;

type
  // FILE_NOTIFY_INFORMATION; Winapi.Windows deklariert den Satz nicht.
  PFileNotifyInformation = ^TFileNotifyInformation;
  TFileNotifyInformation = record
    NextEntryOffset: DWORD;
    Action: DWORD;
    FileNameLength: DWORD;
    FileName: array[0..0] of WideChar;
  end;

const
  cBufferBytes = 65536;
  cNotifyFilter = FILE_NOTIFY_CHANGE_FILE_NAME or FILE_NOTIFY_CHANGE_LAST_WRITE or FILE_NOTIFY_CHANGE_SIZE;

{ TAtlasFolderWatcher.TWatchThread }

constructor TAtlasFolderWatcher.TWatchThread.Create(const ARoot: string; AChanges: TAtlasWatchedChanges);
begin
  FRoot := ARoot;
  FChanges := AChanges;
  FStopEvent := CreateEvent(nil, True, False, nil);
  inherited Create(False);
end;

destructor TAtlasFolderWatcher.TWatchThread.Destroy;
begin
  Stop;
  inherited;
  CloseHandle(FStopEvent);
end;

// Liest Änderungen des geöffneten Ordners, bis der Thread enden soll oder das Lesen scheitert.
procedure TAtlasFolderWatcher.TWatchThread.Watch(ADirectory: THandle);
var
  mOverlapped: TOverlapped;
  mBuffer: TBytes;
  mHandles: array[0..1] of THandle;
  mBytes: DWORD;
begin
  SetLength(mBuffer, cBufferBytes);
  FillChar(mOverlapped, SizeOf(mOverlapped), 0);
  mOverlapped.hEvent := CreateEvent(nil, True, False, nil);
  try
    mHandles[0] := mOverlapped.hEvent;
    mHandles[1] := FStopEvent;
    while not Terminated do
    begin
      ResetEvent(mOverlapped.hEvent);
      if not ReadDirectoryChangesW(ADirectory, @mBuffer[0], cBufferBytes, True, cNotifyFilter, nil,
        @mOverlapped, nil) then
      begin
        Break;
      end;
      if WaitForMultipleObjects(2, @mHandles[0], False, INFINITE) <> WAIT_OBJECT_0 then
      begin
        // Stop: laufendes Lesen abbrechen und dessen Ende abwarten, bevor der Puffer frei wird.
        CancelIo(ADirectory);
        GetOverlappedResult(ADirectory, mOverlapped, mBytes, True);
        Break;
      end;
      if GetOverlappedResult(ADirectory, mOverlapped, mBytes, False) and (mBytes > 0) then
      begin
        Report(@mBuffer[0]);
      end;
    end;
  finally
    CloseHandle(mOverlapped.hEvent);
  end;
end;

procedure TAtlasFolderWatcher.TWatchThread.Execute;
var
  mDirectory: THandle;
begin
  NameThreadForDebugging('Atlas.FolderWatcher');
  try
    mDirectory := CreateFile(PChar(FRoot), FILE_LIST_DIRECTORY,
      FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
      FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OVERLAPPED, 0);
    if mDirectory = INVALID_HANDLE_VALUE then
    begin
      Exit;
    end;
    try
      Watch(mDirectory);
    finally
      CloseHandle(mDirectory);
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Files, E);
    end;
  end;
end;

procedure TAtlasFolderWatcher.TWatchThread.Report(ABuffer: PByte);
var
  mEntry: PFileNotifyInformation;
  mName: string;
  mStamp: UInt64;
begin
  mStamp := TAtlasTicks.Now;
  mEntry := PFileNotifyInformation(ABuffer);
  while True do
  begin
    SetString(mName, PWideChar(@mEntry^.FileName[0]), mEntry^.FileNameLength div SizeOf(WideChar));
    FChanges.Add(IncludeTrailingPathDelimiter(FRoot) + mName, mEntry^.Action, mStamp);
    if mEntry^.NextEntryOffset = 0 then
    begin
      Break;
    end;
    mEntry := PFileNotifyInformation(PByte(mEntry) + mEntry^.NextEntryOffset);
  end;
end;

procedure TAtlasFolderWatcher.TWatchThread.Stop;
begin
  if Finished then
  begin
    Exit;
  end;
  Terminate;
  SetEvent(FStopEvent);
  WaitFor;
end;

{ TAtlasFolderWatcher }

constructor TAtlasFolderWatcher.Create(AChanges: TAtlasWatchedChanges);
begin
  inherited Create;
  FChanges := AChanges;
  FThreads := TObjectList<TWatchThread>.Create(True);
end;

destructor TAtlasFolderWatcher.Destroy;
begin
  // Freigeben hält jeden Thread an (Stop im Destruktor).
  FThreads.Free;
  inherited;
end;

procedure TAtlasFolderWatcher.SetRoots(const ARoots: TArray<string>);
var
  mIndex: Integer;
  mRoot, mFolder: string;
  mKnown: Boolean;

  function Wanted(const APath: string): Boolean;
  var
    mCandidate: string;
  begin
    for mCandidate in ARoots do
    begin
      if TPathKeys.Same(TAtlasWatchedChanges.FolderOf(mCandidate), APath) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

begin
  for mIndex := FThreads.Count - 1 downto 0 do
  begin
    // Beendet: Der Ordner war gelöscht oder umbenannt; gibt es ihn wieder, unten neu überwachen.
    if FThreads[mIndex].Finished or not Wanted(FThreads[mIndex].Root) then
    begin
      FThreads.Delete(mIndex);
    end;
  end;
  for mRoot in ARoots do
  begin
    mFolder := TAtlasWatchedChanges.FolderOf(mRoot);
    mKnown := False;
    for mIndex := 0 to FThreads.Count - 1 do
    begin
      if TPathKeys.Same(FThreads[mIndex].Root, mFolder) then
      begin
        mKnown := True;
        Break;
      end;
    end;
    if not mKnown and DirectoryExists(mFolder) then
    begin
      FThreads.Add(TWatchThread.Create(mFolder, FChanges));
    end;
  end;
end;

function TAtlasFolderWatcher.Roots: TArray<string>;
var
  mThread: TWatchThread;
begin
  Result := nil;
  for mThread in FThreads do
  begin
    Result := Result + [mThread.Root];
  end;
end;

end.
