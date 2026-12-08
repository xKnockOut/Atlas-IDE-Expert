unit Atlas.Windows.Documents.AtomicReplace.Tests;

// Tests für TWindowsAtomicReplace: Nach Install ersetzt TAtomicFile eine Datei auch, solange ein Leser sie offen
// hat und Löschen teilt (POSIX-Ersetzen); der Leser liest den alten Stand zu Ende. Was der alten Datei gehört,
// bleibt (TAtlasAtomicReplace.Keep als Bewahrer): Attribute gehen mit, eine schreibgeschützte Datei bleibt
// unverändert, Hardlinks bleiben zusammen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TWindowsAtomicReplaceTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Install setzt Ersetzer und Bewahrer, Uninstall nimmt beide heraus.</summary>
    [Test]
    procedure InstallSetsReplacer;
    /// <summary>Ersetzen gelingt, während ein Leser die Datei mit FILE_SHARE_DELETE offen hält.</summary>
    [Test]
    procedure ReplacesWhileReaderSharesDelete;
    /// <summary>Schreibgeschützte Datei: Fehler, Inhalt unverändert, keine Nachbardatei.</summary>
    [Test]
    procedure ReadOnlyFileStaysUnchanged;
    /// <summary>Zwei Namen derselben Datei zeigen nach dem Schreiben beide den neuen Inhalt.</summary>
    [Test]
    procedure HardLinksStayTogether;
    /// <summary>Eine versteckte Datei ist nach dem Schreiben weiter versteckt.</summary>
    [Test]
    procedure HiddenFileStaysHidden;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Windows.Documents.AtomicReplace;

{ TWindowsAtomicReplaceTests }

procedure TWindowsAtomicReplaceTests.Setup;
begin
  FFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath,
    'AtlasAtomicReplace' + IntToStr(Random(1000000))));
  ForceDirectories(FFolder);
end;

procedure TWindowsAtomicReplaceTests.TearDown;
var
  mFile: string;
begin
  TWindowsAtomicReplace.Uninstall;
  if DirectoryExists(FFolder) then
  begin
    // Schreibgeschützte und versteckte Dateien ließen sich sonst nicht löschen.
    for mFile in TDirectory.GetFiles(FFolder) do
    begin
      SetFileAttributes(PChar(mFile), FILE_ATTRIBUTE_NORMAL);
    end;
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TWindowsAtomicReplaceTests.InstallSetsReplacer;
begin
  TWindowsAtomicReplace.Install;
  Assert.IsTrue(Assigned(TAtomicFile.Replacer));
  Assert.IsTrue(Assigned(TAtomicFile.Keeper));
  TWindowsAtomicReplace.Uninstall;
  Assert.IsFalse(Assigned(TAtomicFile.Replacer));
  Assert.IsFalse(Assigned(TAtomicFile.Keeper));
end;

procedure TWindowsAtomicReplaceTests.ReplacesWhileReaderSharesDelete;
var
  mFileName: string;
  mReader: THandle;
begin
  mFileName := FFolder + 'a.pas';
  TFile.WriteAllText(mFileName, 'alt', TEncoding.ASCII);
  TWindowsAtomicReplace.Install;
  mReader := CreateFile(PChar(mFileName), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Assert.AreNotEqual(INVALID_HANDLE_VALUE, mReader);
  try
    TAtomicFile.WriteBytes(mFileName, TEncoding.ASCII.GetBytes('neu'));
  finally
    CloseHandle(mReader);
  end;
  Assert.AreEqual('neu', TFile.ReadAllText(mFileName, TEncoding.ASCII));
  Assert.AreEqual<NativeInt>(1, Length(TDirectory.GetFiles(FFolder)), 'keine Nachbardatei');
end;

procedure TWindowsAtomicReplaceTests.ReadOnlyFileStaysUnchanged;
var
  mFileName, mError: string;
begin
  mFileName := FFolder + 'a.pas';
  TFile.WriteAllText(mFileName, 'alt', TEncoding.ASCII);
  Assert.IsTrue(SetFileAttributes(PChar(mFileName), FILE_ATTRIBUTE_READONLY));
  TWindowsAtomicReplace.Install;
  Assert.IsFalse(TAtomicFile.TryWriteBytes(mFileName, TEncoding.ASCII.GetBytes('neu'), mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual('alt', TFile.ReadAllText(mFileName, TEncoding.ASCII), 'unverändert');
  Assert.AreEqual<NativeInt>(1, Length(TDirectory.GetFiles(FFolder)), 'keine Nachbardatei');
  mError := '';
end;

procedure TWindowsAtomicReplaceTests.HardLinksStayTogether;
var
  mFileName, mSecond: string;
begin
  mFileName := FFolder + 'a.pas';
  mSecond := FFolder + 'b.pas';
  TFile.WriteAllText(mFileName, 'ein langer alter Inhalt', TEncoding.ASCII);
  Assert.IsTrue(CreateHardLink(PChar(mSecond), PChar(mFileName), nil), SysErrorMessage(GetLastError));
  TWindowsAtomicReplace.Install;
  TAtomicFile.WriteBytes(mFileName, TEncoding.ASCII.GetBytes('neu'));
  Assert.AreEqual('neu', TFile.ReadAllText(mFileName, TEncoding.ASCII));
  Assert.AreEqual('neu', TFile.ReadAllText(mSecond, TEncoding.ASCII), 'der zweite Name sieht den neuen Inhalt');
  Assert.AreEqual<NativeInt>(2, Length(TDirectory.GetFiles(FFolder)), 'keine Nachbardatei');
end;

procedure TWindowsAtomicReplaceTests.HiddenFileStaysHidden;
var
  mFileName: string;
begin
  mFileName := FFolder + 'a.pas';
  TFile.WriteAllText(mFileName, 'alt', TEncoding.ASCII);
  Assert.IsTrue(SetFileAttributes(PChar(mFileName), FILE_ATTRIBUTE_HIDDEN));
  TWindowsAtomicReplace.Install;
  TAtomicFile.WriteBytes(mFileName, TEncoding.ASCII.GetBytes('neu'));
  Assert.AreEqual('neu', TFile.ReadAllText(mFileName, TEncoding.ASCII));
  Assert.AreNotEqual<DWORD>(0, GetFileAttributes(PChar(mFileName)) and FILE_ATTRIBUTE_HIDDEN, 'versteckt');
end;

end.
