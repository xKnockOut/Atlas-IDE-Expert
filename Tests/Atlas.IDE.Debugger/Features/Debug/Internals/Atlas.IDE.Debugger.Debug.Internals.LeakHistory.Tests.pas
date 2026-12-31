unit Atlas.IDE.Debugger.Debug.Internals.LeakHistory.Tests;

// Stand des letzten Laufs als Datei (#1875): Rundlauf mit neuem Ordner, fehlende und unerreichbare Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLeakHistoryFileTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Geschriebenes kommt zurück; der Ordner entsteht dabei.</summary>
    [Test]
    procedure WritesAndReadsBack;
    /// <summary>Ohne Datei oder Dateinamen gilt: kein letzter Lauf.</summary>
    [Test]
    procedure MissingFileIsEmpty;
    /// <summary>Lässt sich der Ordner nicht anlegen, geschieht nichts.</summary>
    [Test]
    procedure UnwritableFolderIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.IDE.Debugger.Debug.Internals.LeakCapture,
  Atlas.IDE.Debugger.Debug.Internals.LeakHistory;

{ TAtlasLeakHistoryFileTests }

procedure TAtlasLeakHistoryFileTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasLeakHistoryFileTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TAtlasLeakHistoryFileTests.WritesAndReadsBack;
var
  mFile: string;
  mHistory: TAtlasLeakHistory;
begin
  mFile := TPath.Combine(TPath.Combine(FFolder, '.atlas-local'), 'leaks.txt');
  TAtlasLeakHistoryFile.Write(mFile, TAtlasLeakCaptures.HistoryFromText('count:TKunde=3'#13#10'known:TKunde'));
  mHistory := TAtlasLeakHistoryFile.Read(mFile);
  Assert.AreEqual(3, mHistory.CountOf('TKunde'));
  Assert.IsTrue(mHistory.IsKnown('TKunde'));
end;

procedure TAtlasLeakHistoryFileTests.MissingFileIsEmpty;
begin
  Assert.AreEqual(0, TAtlasLeakHistoryFile.Read(TPath.Combine(FFolder, 'fehlt.txt')).CountOf('TKunde'));
  Assert.AreEqual(0, TAtlasLeakHistoryFile.Read('').CountOf('TKunde'));
  TAtlasLeakHistoryFile.Write('', TAtlasLeakCaptures.HistoryFromText('count:TKunde=3'));
end;

procedure TAtlasLeakHistoryFileTests.UnwritableFolderIsIgnored;
var
  mBlocker, mFile: string;
begin
  // Eine Datei mit dem Namen des Ordners verhindert ihn.
  mBlocker := TPath.Combine(FFolder, 'belegt');
  TFile.WriteAllText(mBlocker, 'x');
  mFile := TPath.Combine(mBlocker, 'leaks.txt');
  TAtlasLeakHistoryFile.Write(mFile, TAtlasLeakCaptures.HistoryFromText('count:TKunde=3'));
  Assert.IsFalse(TFile.Exists(mFile));
  Assert.AreEqual(0, TAtlasLeakHistoryFile.Read(mFile).CountOf('TKunde'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLeakHistoryFileTests);

end.
