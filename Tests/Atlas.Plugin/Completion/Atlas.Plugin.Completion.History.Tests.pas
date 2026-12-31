unit Atlas.Plugin.Completion.History.Tests;

// Verlauf der lernenden Gewichtung: Ort der Datei, Lesen beim ersten Zugriff, Speichern nach zehn Übernahmen und
// Zurücksetzen. Geschrieben wird nur in einen Testordner, nie in die Datei des Benutzers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeHistoryTests = class
  private
    FFolder: string;
    /// <summary>usage.json im Testordner.</summary>
    function DataFile: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FileNameLiesInAtlasFolder;
    [Test]
    procedure SaveWithoutUseWritesNothing;
    [Test]
    procedure EveryTenthCommitSaves;
    [Test]
    procedure ResetEmptiesHistoryAndFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.History;

/// <summary>Eintrag TDataSet.Open.</summary>
function OpenItem: TAtlasCompletionItem;
begin
  Result := Default(TAtlasCompletionItem);
  Result.Name := 'Open';
  Result.DeclaringClass := 'TDataSet';
end;

{ TAtlasIdeHistoryTests }

function TAtlasIdeHistoryTests.DataFile: string;
begin
  Result := TPath.Combine(FFolder, 'usage.json');
end;

procedure TAtlasIdeHistoryTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasVerlauf_' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasIdeHistoryTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TAtlasIdeHistoryTests.FileNameLiesInAtlasFolder;
var
  mName: string;
begin
  mName := TAtlasIdeHistory.FileName;
  Assert.AreEqual('usage.json', ExtractFileName(mName));
  Assert.AreEqual('Atlas', ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFileDir(mName))));
  Assert.AreEqual(TPath.GetHomePath, ExtractFileDir(ExtractFileDir(mName)));
end;

procedure TAtlasIdeHistoryTests.SaveWithoutUseWritesNothing;
var
  mHistory: IAtlasIdeHistory;
begin
  mHistory := TAtlasIdeHistory.Create(DataFile);
  mHistory.Save;
  Assert.IsFalse(FileExists(DataFile), 'nie gelesen');
  Assert.AreEqual(0, mHistory.Usage.Count);
  mHistory.Save;
  Assert.IsFalse(FileExists(DataFile), 'nichts geändert');
end;

procedure TAtlasIdeHistoryTests.EveryTenthCommitSaves;
var
  mHistory: IAtlasIdeHistory;
  mCommit: Integer;
begin
  mHistory := TAtlasIdeHistory.Create(DataFile);
  mHistory.Usage.Record_(OpenItem);
  for mCommit := 1 to 9 do
  begin
    mHistory.Committed;
  end;
  Assert.IsFalse(FileExists(DataFile), 'neun Übernahmen');
  mHistory.Committed;
  Assert.IsTrue(FileExists(DataFile), 'zehnte Übernahme');
  mHistory := TAtlasIdeHistory.Create(DataFile);
  Assert.AreEqual(1, mHistory.Usage.Count, 'neu gelesen');
end;

procedure TAtlasIdeHistoryTests.ResetEmptiesHistoryAndFile;
var
  mHistory: IAtlasIdeHistory;
begin
  mHistory := TAtlasIdeHistory.Create(DataFile);
  mHistory.Usage.Record_(OpenItem);
  mHistory.Save;
  mHistory.Reset;
  Assert.AreEqual(0, mHistory.Usage.Count);
  mHistory := TAtlasIdeHistory.Create(DataFile);
  Assert.AreEqual(0, mHistory.Usage.Count, 'auch in der Datei');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeHistoryTests);

end.
