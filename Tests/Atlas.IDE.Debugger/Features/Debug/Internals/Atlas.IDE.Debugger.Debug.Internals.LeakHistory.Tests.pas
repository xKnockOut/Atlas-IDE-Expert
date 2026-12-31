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
    procedure MarkingWritesToOwnFile;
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
  Atlas.Text.LeakReport,
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.IDE.Debugger.Debug.Internals.LeakCapture,
  Atlas.IDE.Debugger.Debug.Internals.LeakHistory;

/// <summary>Stand aus AText, der zur Datei AFileName gehört.</summary>
function HistoryIn(const AFileName, AText: string): TAtlasLeakHistory;
begin
  Result := TAtlasLeakCaptures.HistoryFromText(AText);
  Result.FileName := AFileName;
end;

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
  TAtlasLeakHistoryFile.Write(HistoryIn(mFile, 'count:TKunde=3'#13#10'known:TKunde'));
  mHistory := TAtlasLeakHistoryFile.Read(mFile);
  Assert.AreEqual(3, mHistory.CountOf('TKunde'));
  Assert.IsTrue(mHistory.IsKnown('TKunde'));
end;

procedure TAtlasLeakHistoryFileTests.MarkingWritesToOwnFile;
var
  mFileA, mFileB: string;
  mShown: TAtlasLeakHistory;
begin
  mFileA := TPath.Combine(FFolder, 'a.txt');
  mFileB := TPath.Combine(FFolder, 'b.txt');
  TAtlasLeakHistoryFile.Write(HistoryIn(mFileB, 'count:TAuftrag=7'));
  // Bericht von A ist offen, inzwischen gilt B: Die Markierung gehört trotzdem zu A.
  mShown := TAtlasLeakCaptures.NextHistory(Default(TLeakReport), TAtlasLeakHistoryFile.Read(mFileA));
  TAtlasLeakHistoryFile.Write(TAtlasLeakCaptures.MarkKnown(mShown, 'TKunde', True));
  Assert.IsTrue(TAtlasLeakHistoryFile.Read(mFileA).IsKnown('TKunde'), 'auch wenn A noch keine Datei hatte');
  Assert.AreEqual(7, TAtlasLeakHistoryFile.Read(mFileB).CountOf('TAuftrag'));
  Assert.IsFalse(TAtlasLeakHistoryFile.Read(mFileB).IsKnown('TKunde'));
end;

procedure TAtlasLeakHistoryFileTests.MissingFileIsEmpty;
begin
  Assert.AreEqual(0, TAtlasLeakHistoryFile.Read(TPath.Combine(FFolder, 'fehlt.txt')).CountOf('TKunde'));
  Assert.AreEqual(0, TAtlasLeakHistoryFile.Read('').CountOf('TKunde'));
  TAtlasLeakHistoryFile.Write(HistoryIn('', 'count:TKunde=3'));
end;

procedure TAtlasLeakHistoryFileTests.UnwritableFolderIsIgnored;
var
  mBlocker, mFile: string;
begin
  // Eine Datei mit dem Namen des Ordners verhindert ihn.
  mBlocker := TPath.Combine(FFolder, 'belegt');
  TFile.WriteAllText(mBlocker, 'x');
  mFile := TPath.Combine(mBlocker, 'leaks.txt');
  TAtlasLeakHistoryFile.Write(HistoryIn(mFile, 'count:TKunde=3'));
  Assert.IsFalse(TFile.Exists(mFile));
  Assert.AreEqual(0, TAtlasLeakHistoryFile.Read(mFile).CountOf('TKunde'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLeakHistoryFileTests);

end.
