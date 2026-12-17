unit Atlas.Linux.Documents.FileWatcher.Tests;

// Tests für den Dateibeobachter unter Linux (#3990): Stempel aus Änderungszeit und Größe, eine Datei in einem Ordner,
// der erst später entsteht (ohne inotify, über das regelmäßige Nachsehen), eine neue Dateiliste, und ein Fehler im
// Rückruf, der im Log landet. Die Tests laufen im FPC-Lauf (Tools/Linux/FpcTests.txt); unter Windows ist die Unit
// leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework,
  System.SyncObjs,
  Atlas.Common.Logging.Contract,
  Atlas.Linux.Documents.FileWatcher;

type
  /// <summary>Merkt sich die letzte Fehlermeldung und meldet sie über ein Ereignis.</summary>
  TErrorCatcher = class(TInterfacedObject, ILogger)
  private
    FText: string;
    FSignal: TEvent;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Log(ALevel: TLogLevel; const AText: string);
    procedure Debug(const AText: string);
    procedure Info(const AText: string);
    procedure Warning(const AText: string);
    procedure Error(const AText: string);
    property Text: string read FText;
    property Signal: TEvent read FSignal;
  end;

  [TestFixture]
  TLinuxFileWatcherTests = class
  private
    FFolder: string;
    FSeen: string;
    FChanged: TEvent;
    procedure Seen(const AFiles: TArray<string>);
    function TakeSeen: string;
    /// <summary>Beobachter, der an Seen meldet.</summary>
    function NewWatcher: TFileWatcher;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Stempel "mtime.nsec.size"; leer für fehlende Dateien und für Ordner.</summary>
    [Test]
    procedure StampHoldsSize;
    /// <summary>Den Ordner gab es beim Start nicht: Das Nachsehen findet die Datei trotzdem.</summary>
    [Test]
    procedure FolderCreatedLaterIsPolled;
    /// <summary>Nach SetFiles zählt nur die neue Liste.</summary>
    [Test]
    procedure SetFilesReplacesList;
    /// <summary>Wirft der Rückruf, steht die Meldung im Log, und der Beobachter endet.</summary>
    [Test]
    procedure CallbackErrorIsLogged;
    /// <summary>Lässt sich inotify nicht öffnen (kein freier Deskriptor), meldet das Nachsehen die Änderung
    /// trotzdem, ohne Fehler im Log.</summary>
    [Test]
    procedure WithoutInotifyChangesArePolled;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Linux.Tests.Descriptors;

const
  /// <summary>Großzügig: Nachsehen alle cPollMs, unter Valgrind deutlich langsamer.</summary>
  cWaitMs = 5 * TFileWatcher.cPollMs;

{ TErrorCatcher }

constructor TErrorCatcher.Create;
begin
  inherited Create;
  FSignal := TEvent.Create(nil, True, False, '');
end;

destructor TErrorCatcher.Destroy;
begin
  FSignal.Free;
  inherited;
end;

procedure TErrorCatcher.Log(ALevel: TLogLevel; const AText: string);
begin
  if ALevel = TLogLevel.Error then
  begin
    Error(AText);
  end;
end;

procedure TErrorCatcher.Debug(const AText: string);
begin
end;

procedure TErrorCatcher.Info(const AText: string);
begin
end;

procedure TErrorCatcher.Warning(const AText: string);
begin
end;

procedure TErrorCatcher.Error(const AText: string);
begin
  FText := AText;
  FSignal.SetEvent;
end;

{ TLinuxFileWatcherTests }

procedure TLinuxFileWatcherTests.Setup;
begin
  FFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath,
    'AtlasLinuxWatch' + IntToStr(Random(1000000))));
  ForceDirectories(FFolder);
  FSeen := '';
  FChanged := TEvent.Create(nil, False, False, '');
end;

procedure TLinuxFileWatcherTests.TearDown;
begin
  FreeAndNil(FChanged);
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TLinuxFileWatcherTests.Seen(const AFiles: TArray<string>);
var
  mFile: string;
begin
  TMonitor.Enter(Self);
  try
    for mFile in AFiles do
    begin
      FSeen := FSeen + ExtractFileName(mFile) + ';';
    end;
  finally
    TMonitor.Exit(Self);
  end;
  FChanged.SetEvent;
end;

function TLinuxFileWatcherTests.TakeSeen: string;
begin
  TMonitor.Enter(Self);
  try
    Result := FSeen;
    FSeen := '';
  finally
    TMonitor.Exit(Self);
  end;
end;

function TLinuxFileWatcherTests.NewWatcher: TFileWatcher;
var
  mLogger: ILogger;
begin
  mLogger := TErrorCatcher.Create;
  Result := TFileWatcher.Create(
    procedure(const AFiles: TArray<string>)
    begin
      Seen(AFiles);
    end, mLogger);
end;

procedure TLinuxFileWatcherTests.StampHoldsSize;
var
  mParts: TArray<string>;
begin
  Assert.AreEqual('', TFileWatcher.Stamp(FFolder + 'fehlt.pas'));
  Assert.AreEqual('', TFileWatcher.Stamp(FFolder));
  TFile.WriteAllText(FFolder + 'a.pas', 'zwoelf Bytes', TEncoding.ASCII);
  mParts := TFileWatcher.Stamp(FFolder + 'a.pas').Split(['.']);
  Assert.AreEqual(3, Integer(Length(mParts)));
  Assert.AreEqual('12', mParts[2]);
  Assert.IsTrue(StrToInt64(mParts[0]) > 0);
  Assert.IsTrue(StrToInt64(mParts[1]) < 1000000000);
end;

procedure TLinuxFileWatcherTests.FolderCreatedLaterIsPolled;
var
  mWatcher: TFileWatcher;
begin
  mWatcher := NewWatcher;
  try
    mWatcher.SetFiles([FFolder + 'Spaeter/atlas.json']);
    ForceDirectories(FFolder + 'Spaeter');
    TFile.WriteAllText(FFolder + 'Spaeter/atlas.json', '{}');
    Assert.AreEqual<TWaitResult>(wrSignaled, FChanged.WaitFor(cWaitMs));
    Assert.AreEqual('atlas.json;', TakeSeen);
  finally
    mWatcher.Free;
  end;
end;

procedure TLinuxFileWatcherTests.SetFilesReplacesList;
var
  mWatcher: TFileWatcher;
begin
  TFile.WriteAllText(FFolder + 'alt.json', '{}');
  TFile.WriteAllText(FFolder + 'neu.json', '{}');
  mWatcher := NewWatcher;
  try
    mWatcher.SetFiles([FFolder + 'alt.json']);
    mWatcher.SetFiles([FFolder + 'neu.json']);
    Sleep(2 * TFileWatcher.cSliceMs);
    TFile.WriteAllText(FFolder + 'alt.json', '{"alt": 1}');
    TFile.WriteAllText(FFolder + 'neu.json', '{"neu": 1}');
    Assert.AreEqual<TWaitResult>(wrSignaled, FChanged.WaitFor(cWaitMs));
    Assert.AreEqual('neu.json;', TakeSeen);
  finally
    mWatcher.Free;
  end;
end;

procedure TLinuxFileWatcherTests.CallbackErrorIsLogged;
var
  mLogger: TErrorCatcher;
  mKeep: ILogger;
  mWatcher: TFileWatcher;
begin
  mLogger := TErrorCatcher.Create;
  mKeep := mLogger;
  TFile.WriteAllText(FFolder + 'a.json', '{}');
  mWatcher := TFileWatcher.Create(
    procedure(const AFiles: TArray<string>)
    begin
      raise EArgumentException.Create('broken');
    end, mKeep);
  try
    mWatcher.SetFiles([FFolder + 'a.json']);
    Sleep(2 * TFileWatcher.cSliceMs);
    TFile.WriteAllText(FFolder + 'a.json', '{"a": 1}');
    Assert.AreEqual<TWaitResult>(wrSignaled, mLogger.Signal.WaitFor(cWaitMs));
    Assert.IsTrue(mLogger.Text.EndsWith('.Execute: broken'), mLogger.Text);
  finally
    mWatcher.Free;
  end;
end;

procedure TLinuxFileWatcherTests.WithoutInotifyChangesArePolled;
var
  mLogger: TErrorCatcher;
  mKeep: ILogger;
  mWatcher: TFileWatcher;
  mNoFds: TNoFreeDescriptors;
begin
  mLogger := TErrorCatcher.Create;
  mKeep := mLogger;
  TFile.WriteAllText(FFolder + 'a.json', '{}');
  mWatcher := nil;
  mNoFds := TNoFreeDescriptors.Take;
  try
    mWatcher := TFileWatcher.Create(
      procedure(const AFiles: TArray<string>)
      begin
        Seen(AFiles);
      end, mKeep);
    mWatcher.SetFiles([FFolder + 'a.json']);
    // Der Thread öffnet inotify nach der neuen Dateiliste; solange gibt es keinen Deskriptor.
    Sleep(5 * TFileWatcher.cSliceMs);
  finally
    mNoFds.Restore;
  end;
  try
    TFile.WriteAllText(FFolder + 'a.json', '{"a": 1}');
    Assert.AreEqual<TWaitResult>(wrSignaled, FChanged.WaitFor(cWaitMs));
    Assert.AreEqual('a.json;', TakeSeen);
    Assert.AreEqual('', mLogger.Text);
  finally
    mWatcher.Free;
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxFileWatcherTests);
{$ENDIF}

end.
