unit Atlas.IDE.Base.Adapters.RecentFiles.Tests;

// Zuletzt geöffnete Dateien aus dem Verlauf der Befehle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasIdeRecentFilesTests = class
  public
    /// <summary>Datei und Zeitpunkt stammen aus dem Verlauf, in dessen Reihenfolge.</summary>
    [Test]
    procedure EntriesFromHistory;
    /// <summary>Entfernen nimmt die Datei aus dem Verlauf.</summary>
    [Test]
    procedure RemoveForgets;
  end;

implementation

uses
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Base.Foundation.RecentFiles,
  Atlas.IDE.Base.Adapters.RecentFiles;

/// <summary>Verlauf mit AMax Einträgen: datei0 (Tag 100), datei1 (Tag 101) …</summary>
function HistoryOf(AMax: Integer): TArray<TAtlasHistoryItem>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, AMax);
  for mIndex := 0 to AMax - 1 do
  begin
    Result[mIndex].Id := 'datei' + Chr(Ord('0') + mIndex);
    Result[mIndex].Time := 100 + mIndex;
  end;
end;

{ TAtlasIdeRecentFilesTests }

procedure TAtlasIdeRecentFilesTests.EntriesFromHistory;
var
  mFiles: IAtlasRecentFiles;
  mEntries: TArray<TAtlasRecentFile>;
begin
  mFiles := TAtlasIdeRecentFiles.Create(HistoryOf, nil);
  mEntries := mFiles.Entries(2);
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.AreEqual('datei1', mEntries[1].FileName);
  Assert.AreEqual(101, Integer(Trunc(mEntries[1].Opened)));
end;

procedure TAtlasIdeRecentFilesTests.RemoveForgets;
var
  mFiles: IAtlasRecentFiles;
  mForgotten: string;
begin
  mFiles := TAtlasIdeRecentFiles.Create(HistoryOf,
    procedure(const AFileName: string)
    begin
      mForgotten := AFileName;
    end);
  mFiles.Remove('unit1.pas');
  Assert.AreEqual('unit1.pas', mForgotten);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeRecentFilesTests);

end.
