unit Atlas.Windows.Documents.FileWatcher.Tests;

// Tests für den eigenen Dateibeobachter des Servers (#227) mit echten Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFileWatcherTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReportsChangedAndCreatedFiles;
    [Test]
    procedure StampChangesWithContent;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Windows.Documents.FileWatcher;

{ TFileWatcherTests }

procedure TFileWatcherTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasWatcher' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
end;

procedure TFileWatcherTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

// Bisher gemeldete Dateien unter der Sperre lesen und zurücksetzen.
function TakeSeen(ALock: TObject; var ASeen: string): string;
begin
  TMonitor.Enter(ALock);
  try
    Result := ASeen;
    ASeen := '';
  finally
    TMonitor.Exit(ALock);
  end;
end;

procedure TFileWatcherTests.ReportsChangedAndCreatedFiles;
var
  mWatcher: TFileWatcher;
  mLogger: ILogger;
  mSignal: TEvent;
  mSeen: string;
  mLock: TObject;
  mConfig, mOther: string;
begin
  mConfig := TPath.Combine(FFolder, 'atlas.json');
  mOther := TPath.Combine(FFolder, 'settings.json');
  TFile.WriteAllText(mConfig, '{}');
  mSignal := TEvent.Create(nil, False, False, '');
  mLock := TObject.Create;
  try
    mLogger := TLogger.Create;
    mWatcher := TFileWatcher.Create(
      procedure(const AFiles: TArray<string>)
      var
        FileName: string;
      begin
        TMonitor.Enter(mLock);
        try
          for FileName in AFiles do
          begin
            mSeen := mSeen + ExtractFileName(FileName) + ';';
          end;
        finally
          TMonitor.Exit(mLock);
        end;
        mSignal.SetEvent;
      end, mLogger);
    try
      mWatcher.SetFiles([mConfig, mOther]);
      // lsp-ignore: dunitx-fixed-sleep -- der Beobachter meldet nicht, wann er lauscht
      Sleep(200);
      TFile.WriteAllText(mConfig, '{"platform": "Win64"}');
      Assert.AreEqual<TWaitResult>(wrSignaled, mSignal.WaitFor(5000));
      Assert.AreEqual('atlas.json;', TakeSeen(mLock, mSeen));
      // Neu angelegte Datei wird ebenso gemeldet; andere Dateien im Ordner nicht.
      TFile.WriteAllText(TPath.Combine(FFolder, 'Unit1.pas'), 'unit Unit1;');
      TFile.WriteAllText(mOther, '{}');
      Assert.AreEqual<TWaitResult>(wrSignaled, mSignal.WaitFor(5000));
      // lsp-ignore: dunitx-fixed-sleep -- andere Dateien dürfen nicht gemeldet werden
      Sleep(300);
      Assert.AreEqual('settings.json;', TakeSeen(mLock, mSeen));
    finally
      mWatcher.Free;
    end;
  finally
    mLock.Free;
    mSignal.Free;
  end;
end;

procedure TFileWatcherTests.StampChangesWithContent;
var
  mFileName, mBefore: string;
begin
  mFileName := TPath.Combine(FFolder, 'atlas.json');
  Assert.AreEqual('', TFileWatcher.Stamp(mFileName));
  TFile.WriteAllText(mFileName, '{}');
  mBefore := TFileWatcher.Stamp(mFileName);
  Assert.AreNotEqual('', mBefore);
  TFile.WriteAllText(mFileName, '{"a": 1}');
  Assert.AreNotEqual(mBefore, TFileWatcher.Stamp(mFileName));
  Assert.AreEqual('', TFileWatcher.Stamp(FFolder));
end;

initialization
  TDUnitX.RegisterTestFixture(TFileWatcherTests);

end.
