unit Atlas.Windows.Documents.AtomicReplace.Tests;

// Tests für TWindowsAtomicReplace: Nach Install ersetzt TAtomicFile eine Datei auch, solange ein Leser sie offen
// hat und Löschen teilt (POSIX-Ersetzen); der Leser liest den alten Stand zu Ende.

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
    /// <summary>Install setzt den Ersetzer, Uninstall nimmt ihn heraus.</summary>
    [Test]
    procedure InstallSetsReplacer;
    /// <summary>Ersetzen gelingt, während ein Leser die Datei mit FILE_SHARE_DELETE offen hält.</summary>
    [Test]
    procedure ReplacesWhileReaderSharesDelete;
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
begin
  TWindowsAtomicReplace.Uninstall;
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TWindowsAtomicReplaceTests.InstallSetsReplacer;
begin
  TWindowsAtomicReplace.Install;
  Assert.IsTrue(Assigned(TAtomicFile.Replacer));
  TWindowsAtomicReplace.Uninstall;
  Assert.IsFalse(Assigned(TAtomicFile.Replacer));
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

end.
