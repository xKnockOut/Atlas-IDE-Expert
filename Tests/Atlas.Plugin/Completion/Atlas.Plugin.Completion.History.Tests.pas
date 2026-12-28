unit Atlas.Plugin.Completion.History.Tests;

// Verlauf der lernenden Gewichtung: Die Datei liegt unter Atlas\usage.json im Benutzerordner;
// Speichern und Freigeben ohne geladenen Verlauf schreiben nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeHistoryTests = class
  public
    [Test]
    procedure FileNameLiesInAtlasFolder;
    [Test]
    procedure SaveWithoutInstanceWritesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Completion.History;

{ TAtlasIdeHistoryTests }

procedure TAtlasIdeHistoryTests.FileNameLiesInAtlasFolder;
var
  mName: string;
begin
  mName := TAtlasIdeHistory.FileName;
  Assert.AreEqual('usage.json', ExtractFileName(mName));
  Assert.AreEqual('Atlas', ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFileDir(mName))));
  Assert.AreEqual(TPath.GetHomePath, ExtractFileDir(ExtractFileDir(mName)));
end;

procedure TAtlasIdeHistoryTests.SaveWithoutInstanceWritesNothing;
var
  mExisted: Boolean;
begin
  TAtlasIdeHistory.Release;
  mExisted := FileExists(TAtlasIdeHistory.FileName);
  TAtlasIdeHistory.Save;
  TAtlasIdeHistory.Release;
  Assert.AreEqual(mExisted, FileExists(TAtlasIdeHistory.FileName));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeHistoryTests);

end.
