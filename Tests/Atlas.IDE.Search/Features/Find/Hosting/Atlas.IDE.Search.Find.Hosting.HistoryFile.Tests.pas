unit Atlas.IDE.Search.Find.Hosting.HistoryFile.Tests;

// Verläufe der Atlas-Suche in search-history.json mit einem eigenen Ordner für %APPDATA%: speichern und laden, vor dem
// Laden nie schreiben, eine unbrauchbare Datei bleibt als .defekt erhalten.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.Find.Hosting.HistoryFile;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TSearchHistoryFileTests = class
  private
    FAppData: string;
    FFolder: string;
    FHistories: TAtlasIdeSearchHistories;
    /// <summary>search-history.json im Ordner des Tests.</summary>
    function HistoryFile: string;
    /// <summary>Legt HistoryFile mit ABytes an.</summary>
    procedure WriteFile(const ABytes: TArray<Byte>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SavedHistoriesAreLoadedAgain;
    /// <summary>Scheitert etwas vor dem Laden, speichert der Abbau die leeren Verläufe nicht über die Datei (#4696).
    /// </summary>
    [Test]
    procedure SaveBeforeLoadKeepsTheFile;
    /// <summary>Kein gültiges UTF-8: Laden ohne Ausnahme, die Datei liegt als .defekt daneben (#4696).</summary>
    [Test]
    procedure InvalidUtf8StartsEmptyAndKeepsACopy;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData;

const
  cCapacity = 10;

{ TSearchHistoryFileTests }

function TSearchHistoryFileTests.HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, 'Atlas'), 'search-history.json');
end;

procedure TSearchHistoryFileTests.WriteFile(const ABytes: TArray<Byte>);
begin
  ForceDirectories(ExtractFileDir(HistoryFile));
  TFile.WriteAllBytes(HistoryFile, TBytes(ABytes));
end;

procedure TSearchHistoryFileTests.Setup;
begin
  FAppData := TAppData.Roaming;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSearchHistoryTests-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FFolder));
  FHistories := TAtlasIdeSearchHistories.Create(cCapacity);
end;

procedure TSearchHistoryFileTests.TearDown;
begin
  FreeAndNil(FHistories);
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FAppData));
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FAppData := '';
end;

procedure TSearchHistoryFileTests.SavedHistoriesAreLoadedAgain;
var
  mAgain: TAtlasIdeSearchHistories;
begin
  FHistories.Load;
  FHistories.Search.Remember('Begriff');
  FHistories.Save;
  mAgain := TAtlasIdeSearchHistories.Create(cCapacity);
  try
    mAgain.Load;
    Assert.AreEqual(1, Integer(Length(mAgain.Search.Items)));
    Assert.AreEqual('Begriff', mAgain.Search.Items[0]);
  finally
    mAgain.Free;
  end;
end;

procedure TSearchHistoryFileTests.SaveBeforeLoadKeepsTheFile;
begin
  WriteFile([Ord('{'), Ord('}')]);
  FHistories.Save;
  Assert.AreEqual('{}', TFile.ReadAllText(HistoryFile, TEncoding.UTF8));
end;

procedure TSearchHistoryFileTests.InvalidUtf8StartsEmptyAndKeepsACopy;
begin
  WriteFile([Ord('{'), $E4, Ord('}')]);
  FHistories.Load;
  Assert.AreEqual(0, Integer(Length(FHistories.Search.Items)));
  Assert.IsTrue(TFile.Exists(HistoryFile + '.defekt'));
  FHistories.Save;
  Assert.IsTrue(TFile.Exists(HistoryFile), 'danach darf geschrieben werden');
end;

initialization
  TDUnitX.RegisterTestFixture(TSearchHistoryFileTests);

end.
