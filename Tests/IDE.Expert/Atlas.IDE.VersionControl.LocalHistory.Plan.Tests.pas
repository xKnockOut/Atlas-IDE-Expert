unit Atlas.IDE.VersionControl.LocalHistory.Plan.Tests;

// Rechnung hinter dem Fenster „Atlas-Lokaler Verlauf“ (#4005): Zeitleiste mit Auswahl und Suche, Zahlen der
// Statuszeile, Dateien eines Stands und ihr Unterschied zu jetzt. Die Rücknahme steht in
// Atlas.IDE.VersionControl.LocalHistory.Restore.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.Tests.LocalHistory,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryPlanTests = class
  private
    FFolder: TLocalHistoryFolder;
    FBuffers: TArray<TAtlasLocalHistoryBuffer>;
    /// <summary>Kennungen der gezeigten Stände von ASample, mit Komma getrennt.</summary>
    class function Shown(const ASample: TLocalHistorySample; AShow: TAtlasLocalHistoryShow;
      const ASearch: string = ''): string; static;
    /// <summary>Speichert AName zur Minute AMinute mit dem Text AText; liefert die Kennung des Stands.</summary>
    function Save(const AName, AText: string; AMinute: Integer): Integer;
    /// <summary>Ungespeicherter Puffer von AName.</summary>
    procedure AddBuffer(const AName, AText: string);
    /// <summary>Gemessene Dateien des Stands AEntryId.</summary>
    function Rows(AEntryId: Integer): TArray<TAtlasLocalHistoryFileRow>;
    /// <summary>Dateien des Stands AEntryId als „Name=Unterschied“; „*“ hinter dem Namen: erst danach geändert.
    /// </summary>
    function Files(AEntryId: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NewestEntryComesFirst;
    [Test]
    procedure ShowPicksKinds;
    [Test]
    procedure SearchFindsTheCaption;
    [Test]
    procedure SearchFindsFiles;
    [Test]
    procedure SearchKeepsTheFileCount;
    [Test]
    procedure TotalsCountEverything;
    [Test]
    procedure TotalsWithoutEntries;
    [Test]
    procedure FilesOfTheEntryComeFirst;
    [Test]
    procedure RowNamesThePathInTheFolder;
    [Test]
    procedure UnknownEntryHasNoFiles;
    [Test]
    procedure UnsavedBufferIsListed;
    [Test]
    procedure FileChangedOutsideIsListed;
    [Test]
    procedure LaterFileIsNew;
    [Test]
    procedure FileSeenLaterIsUnknown;
    [Test]
    procedure RemovedFileIsMissing;
    [Test]
    procedure FileGoneThenAndNow;
    [Test]
    procedure FileThatCameAndWentStaysOut;
    [Test]
    procedure MeasureCountsLines;
    [Test]
    procedure MeasureTakesTheBuffer;
    [Test]
    procedure EncodingAndLineBreaksAreNoDifference;
    [Test]
    procedure MissingLastLineBreakIsADifference;
    [Test]
    procedure DamagedContentIsUnreadable;
    [Test]
    procedure KeyFollowsTheContent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.TypInfo,
  Atlas.IDE.VersionControl.LocalHistory.Plan;

const
  cMinutesPerDay = 24 * 60;

/// <summary>Text eines Stands für die Suche: Name der Art und Zusatz.</summary>
function CaptionOf: TAtlasLocalHistoryCaption;
begin
  Result :=
    function(const AEntry: TAtlasLocalHistoryEntry): string
    begin
      Result := GetEnumName(TypeInfo(TAtlasLocalHistoryKind), Ord(AEntry.Kind)) + ' ' + AEntry.Text;
    end;
end;

{ TAtlasLocalHistoryPlanTests }

procedure TAtlasLocalHistoryPlanTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistoryPlanTests.TearDown;
begin
  FBuffers := nil;
  FreeAndNil(FFolder);
end;

class function TAtlasLocalHistoryPlanTests.Shown(const ASample: TLocalHistorySample; AShow: TAtlasLocalHistoryShow;
  const ASearch: string): string;
var
  mQuery: TAtlasLocalHistoryQuery;
  mEntry: TAtlasLocalHistoryEntry;
begin
  mQuery.Show := AShow;
  mQuery.Search := ASearch;
  Result := '';
  for mEntry in TAtlasLocalHistoryPlan.Entries(ASample.Index, mQuery, ExtractFileDir(ASample.PathOf('A.pas')),
    CaptionOf) do
  begin
    Result := Result + ',' + mEntry.Id.ToString;
  end;
  Result := Result.Substring(1);
end;

function TAtlasLocalHistoryPlanTests.Save(const AName, AText: string; AMinute: Integer): Integer;
var
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  FFolder.Write(AName, AText, AMinute);
  FFolder.Minute := AMinute;
  mOutcome := FFolder.Saved(AName);
  Assert.AreEqual('', mOutcome.Error);
  Result := mOutcome.EntryId;
end;

procedure TAtlasLocalHistoryPlanTests.AddBuffer(const AName, AText: string);
var
  mBuffer: TAtlasLocalHistoryBuffer;
begin
  mBuffer.FileName := FFolder.PathOf(AName);
  mBuffer.Text := AText;
  FBuffers := FBuffers + [mBuffer];
end;

function TAtlasLocalHistoryPlanTests.Rows(AEntryId: Integer): TArray<TAtlasLocalHistoryFileRow>;
var
  mAt: Integer;
begin
  Result := TAtlasLocalHistoryPlan.Files(FFolder.History.Index, FFolder.Root, AEntryId, FBuffers);
  for mAt := 0 to High(Result) do
  begin
    Assert.AreEqual<TAtlasLocalHistoryDifference>(TAtlasLocalHistoryDifference.Waiting,
      Result[mAt].Measure.Difference);
    Result[mAt] := TAtlasLocalHistoryPlan.Measure(FFolder.History, Result[mAt], FBuffers);
  end;
end;

function TAtlasLocalHistoryPlanTests.Files(AEntryId: Integer): string;
var
  mRow: TAtlasLocalHistoryFileRow;
  mLater: string;
begin
  Result := '';
  for mRow in Rows(AEntryId) do
  begin
    mLater := '*';
    if mRow.OfEntry then
    begin
      mLater := '';
    end;
    Result := Result + Format(',%s%s=%s', [ExtractFileName(mRow.FileName), mLater,
      GetEnumName(TypeInfo(TAtlasLocalHistoryDifference), Ord(mRow.Measure.Difference))]);
    if mRow.Measure.Difference = TAtlasLocalHistoryDifference.Changed then
    begin
      Result := Result + Format('+%d-%d', [mRow.Measure.Added, mRow.Measure.Removed]);
    end;
  end;
  Result := Result.Substring(1);
end;

procedure TAtlasLocalHistoryPlanTests.NewestEntryComesFirst;
var
  mSample: TLocalHistorySample;
begin
  mSample := TLocalHistorySample.New;
  mSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  mSample.Entry(5, TAtlasLocalHistoryKind.Own);
  mSample.Entry(3, TAtlasLocalHistoryKind.Saved);
  Assert.AreEqual('2,3,1', Shown(mSample, TAtlasLocalHistoryShow.All));
end;

procedure TAtlasLocalHistoryPlanTests.ShowPicksKinds;
var
  mSample: TLocalHistorySample;
  mKind: TAtlasLocalHistoryKind;
begin
  // Kennungen ab 1 in der Reihenfolge der Arten.
  mSample := TLocalHistorySample.New;
  for mKind := Low(TAtlasLocalHistoryKind) to High(TAtlasLocalHistoryKind) do
  begin
    mSample.Entry(Ord(mKind), mKind);
  end;
  Assert.AreEqual('10,9,8,7,6,5,4,3,2,1', Shown(mSample, TAtlasLocalHistoryShow.All));
  Assert.AreEqual('10,9,8,7,6,5,4,3', Shown(mSample, TAtlasLocalHistoryShow.Marks));
  Assert.AreEqual('4,3', Shown(mSample, TAtlasLocalHistoryShow.Build));
  Assert.AreEqual('6,5', Shown(mSample, TAtlasLocalHistoryShow.Tests));
  Assert.AreEqual('9,8,7', Shown(mSample, TAtlasLocalHistoryShow.Edits));
  Assert.AreEqual('10', Shown(mSample, TAtlasLocalHistoryShow.Own));
end;

procedure TAtlasLocalHistoryPlanTests.SearchFindsTheCaption;
var
  mSample: TLocalHistorySample;
begin
  mSample := TLocalHistorySample.New;
  mSample.Entry(1, TAtlasLocalHistoryKind.Own);
  mSample.Entry(2, TAtlasLocalHistoryKind.Own);
  mSample.Entry(3, TAtlasLocalHistoryKind.TestsRed);
  mSample.Index.Entries[1].Text := 'vor EventJump';
  Assert.AreEqual('2', Shown(mSample, TAtlasLocalHistoryShow.All, 'eventjump'));
  Assert.AreEqual('3', Shown(mSample, TAtlasLocalHistoryShow.All, ' testsred '), 'Ränder zählen nicht');
  Assert.AreEqual('', Shown(mSample, TAtlasLocalHistoryShow.Tests, 'EventJump'), 'Auswahl und Suche zugleich');
end;

procedure TAtlasLocalHistoryPlanTests.SearchFindsFiles;
var
  mSample: TLocalHistorySample;
begin
  mSample := TLocalHistorySample.New;
  mSample.Version('Src/A.pas', 1, 'a');
  mSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  mSample.Version('B.pas', 2, 'b');
  mSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  mSample.Entry(3, TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('3,1', Shown(mSample, TAtlasLocalHistoryShow.All, 'a.PAS'), 'zur Marke gehört die Datei auch');
  Assert.AreEqual('3,1', Shown(mSample, TAtlasLocalHistoryShow.All, 'src\a'));
  Assert.AreEqual('3,1', Shown(mSample, TAtlasLocalHistoryShow.All, 'src/a'));
  Assert.AreEqual('', Shown(mSample, TAtlasLocalHistoryShow.All, 'Projekt'), 'der Ordner selbst zählt nicht');
end;

procedure TAtlasLocalHistoryPlanTests.SearchKeepsTheFileCount;
var
  mQuery: TAtlasLocalHistoryQuery;
  mFound: TArray<TAtlasLocalHistoryEntry>;
begin
  FFolder.Write('A.pas', 'a', 1);
  FFolder.Write('B.pas', 'b', 1);
  FFolder.Minute := 1;
  FFolder.History.RecordSaved(TArray<string>.Create(FFolder.PathOf('A.pas'), FFolder.PathOf('B.pas')));
  mQuery.Show := TAtlasLocalHistoryShow.All;
  mQuery.Search := 'B.pas';
  mFound := TAtlasLocalHistoryPlan.Entries(FFolder.History.Index, mQuery, FFolder.Root, CaptionOf);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(2, mFound[0].FileCount);
  Assert.AreEqual(2, FFolder.History.Index.Entries[0].FileCount, 'der Index der Ablage bleibt unberührt');
end;

procedure TAtlasLocalHistoryPlanTests.TotalsCountEverything;
const
  // Mittags, damit die Zeitzone des Rechners den Tag nicht verschiebt.
  cNoon = cMinutesPerDay div 2;
  cBytes = 4711;
var
  mSample: TLocalHistorySample;
  mTotals: TAtlasLocalHistoryTotals;
begin
  mSample := TLocalHistorySample.New;
  mSample.Entry(cNoon, TAtlasLocalHistoryKind.Baseline);
  mSample.Entry(cNoon + 1, TAtlasLocalHistoryKind.Saved);
  mSample.Entry(cNoon + 2 * cMinutesPerDay, TAtlasLocalHistoryKind.BuildOk);
  mTotals := TAtlasLocalHistoryPlan.Totals(mSample.Index, cBytes, mSample.At(cNoon + 2 * cMinutesPerDay + 1));
  Assert.AreEqual(3, mTotals.Stands);
  Assert.AreEqual(1, mTotals.Marks);
  Assert.AreEqual(3, mTotals.Days);
  Assert.IsTrue(mTotals.Bytes = cBytes);
  mTotals := TAtlasLocalHistoryPlan.Totals(mSample.Index, cBytes, mSample.At(cNoon));
  Assert.AreEqual(1, mTotals.Days, 'auch wenn die Uhr zurückgestellt wurde');
end;

procedure TAtlasLocalHistoryPlanTests.TotalsWithoutEntries;
var
  mTotals: TAtlasLocalHistoryTotals;
begin
  mTotals := TAtlasLocalHistoryPlan.Totals(TLocalHistorySample.New.Index, 0, TLocalHistorySample.At(1));
  Assert.AreEqual(0, mTotals.Stands);
  Assert.AreEqual(0, mTotals.Marks);
  Assert.AreEqual(0, mTotals.Days);
end;

procedure TAtlasLocalHistoryPlanTests.FilesOfTheEntryComeFirst;
var
  mSecond: Integer;
begin
  Save('A.pas', 'eins', 1);
  Save('C.pas', 'eins', 2);
  FFolder.Write('Z.pas', 'eins', 3);
  FFolder.Write('B.pas', 'eins', 3);
  FFolder.Minute := 3;
  mSecond := FFolder.History.RecordSaved(TArray<string>.Create(FFolder.PathOf('Z.pas'),
    FFolder.PathOf('B.pas'))).EntryId;
  Save('A.pas', 'zwei', 4);
  Assert.AreEqual('B.pas=Same,Z.pas=Same,A.pas*=Changed+1-1', Files(mSecond));
end;

procedure TAtlasLocalHistoryPlanTests.RowNamesThePathInTheFolder;
var
  mRows: TArray<TAtlasLocalHistoryFileRow>;
begin
  mRows := Rows(Save('Src/A.pas', 'eins', 1));
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(FFolder.PathOf('Src/A.pas'), mRows[0].FileName);
  Assert.AreEqual('Src' + PathDelim + 'A.pas', mRows[0].Relative);
  Assert.IsTrue(mRows[0].Known);
end;

procedure TAtlasLocalHistoryPlanTests.UnknownEntryHasNoFiles;
begin
  Save('A.pas', 'eins', 1);
  Assert.AreEqual('', Files(99));
end;

procedure TAtlasLocalHistoryPlanTests.UnsavedBufferIsListed;
var
  mSecond: Integer;
begin
  Save('A.pas', 'eins', 1);
  mSecond := Save('B.pas', 'eins', 2);
  Assert.AreEqual('B.pas=Same', Files(mSecond));
  AddBuffer('A.pas', 'eins' + sLineBreak + 'zwei');
  Assert.AreEqual('B.pas=Same,A.pas*=Changed+1-0', Files(mSecond));
end;

procedure TAtlasLocalHistoryPlanTests.FileChangedOutsideIsListed;
var
  mSecond: Integer;
begin
  Save('A.pas', 'eins', 1);
  mSecond := Save('B.pas', 'eins', 2);
  FFolder.Write('A.pas', 'zwei', 3);
  Assert.AreEqual('B.pas=Same,A.pas*=Changed+1-1', Files(mSecond));
  FFolder.Remove('A.pas');
  Assert.AreEqual('B.pas=Same,A.pas*=Missing', Files(mSecond));
end;

procedure TAtlasLocalHistoryPlanTests.LaterFileIsNew;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('B.pas', 'eins', 2);
  Assert.AreEqual('A.pas=Same,B.pas*=Created', Files(mFirst));
end;

procedure TAtlasLocalHistoryPlanTests.FileSeenLaterIsUnknown;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  FFolder.Write('B.pas', 'zwei', 5);
  FFolder.Minute := 6;
  Assert.AreEqual('', FFolder.Secure('B.pas').Error);
  Assert.AreEqual('A.pas=Same,B.pas*=Unknown', Files(mFirst));
end;

procedure TAtlasLocalHistoryPlanTests.RemovedFileIsMissing;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  FFolder.Remove('A.pas');
  FFolder.Minute := 2;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('A.pas=Missing', Files(mFirst));
end;

procedure TAtlasLocalHistoryPlanTests.FileGoneThenAndNow;
var
  mMark: Integer;
begin
  Save('A.pas', 'eins', 1);
  FFolder.Remove('A.pas');
  FFolder.Minute := 2;
  mMark := FFolder.Mark(TAtlasLocalHistoryKind.BuildOk).EntryId;
  Save('B.pas', 'eins', 3);
  Assert.AreEqual('A.pas=Gone,B.pas*=Created', Files(mMark));
  FFolder.Write('A.pas', 'neu', 4);
  Assert.AreEqual('A.pas=Created,B.pas*=Created', Files(mMark), 'seitdem wieder da');
end;

procedure TAtlasLocalHistoryPlanTests.FileThatCameAndWentStaysOut;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('B.pas', 'eins', 2);
  FFolder.Remove('B.pas');
  Assert.AreEqual('A.pas=Same', Files(mFirst));
end;

procedure TAtlasLocalHistoryPlanTests.MeasureCountsLines;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'a'#10'b'#10'c'#10'd'#10, 1);
  Save('A.pas', 'a'#10'x'#10'c'#10'd'#10'e'#10'f'#10, 2);
  Assert.AreEqual('A.pas=Changed+3-1', Files(mFirst));
end;

procedure TAtlasLocalHistoryPlanTests.MeasureTakesTheBuffer;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'a'#10'b'#10, 1);
  Save('A.pas', 'a'#10, 2);
  AddBuffer('A.pas', 'a'#13#10'b'#13#10);
  Assert.AreEqual('A.pas=Same', Files(mFirst), 'der Puffer entspricht wieder dem Stand');
end;

procedure TAtlasLocalHistoryPlanTests.EncodingAndLineBreaksAreNoDifference;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'grün'#13#10'rot'#13#10, 1);
  FFolder.WriteBytes('A.pas', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('grün'#10'rot'#10), 2);
  Assert.AreEqual('A.pas=Same', Files(mFirst));
end;

procedure TAtlasLocalHistoryPlanTests.MissingLastLineBreakIsADifference;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'a'#10'b'#10, 1);
  FFolder.Write('A.pas', 'a'#10'b', 2);
  Assert.AreEqual('A.pas=Changed+1-1', Files(mFirst));
end;

procedure TAtlasLocalHistoryPlanTests.DamagedContentIsUnreadable;
var
  mFirst: Integer;
  mRows: TArray<TAtlasLocalHistoryFileRow>;
begin
  mFirst := Save('A.pas', 'eins', 1);
  TFile.WriteAllBytes(FFolder.StoredFiles('contents')[0], TBytes.Create(1, 2, 3));
  Assert.AreEqual('A.pas=Same', Files(mFirst), 'gleiche Bytes: kein Entpacken');
  FFolder.Write('A.pas', 'zwei', 2);
  mRows := Rows(mFirst);
  Assert.AreEqual<TAtlasLocalHistoryDifference>(TAtlasLocalHistoryDifference.Unreadable,
    mRows[0].Measure.Difference);
  Assert.AreNotEqual('', mRows[0].Measure.Error);
end;

procedure TAtlasLocalHistoryPlanTests.KeyFollowsTheContent;
var
  mFirst: Integer;
  mBefore, mWritten, mTyped: string;
begin
  mFirst := Save('A.pas', 'eins', 1);
  mBefore := Rows(mFirst)[0].NowKey;
  Assert.AreEqual(mBefore, Rows(mFirst)[0].NowKey);
  Assert.AreEqual(mBefore, TAtlasLocalHistoryPlan.Files(FFolder.History.Index, FFolder.Root, mFirst,
    FBuffers)[0].NowKey, 'die Liste nennt dasselbe Kennzeichen wie das Messen');
  FFolder.Write('A.pas', 'zwei', 2);
  mWritten := Rows(mFirst)[0].NowKey;
  Assert.AreNotEqual(mBefore, mWritten);
  AddBuffer('A.pas', 'drei');
  mTyped := Rows(mFirst)[0].NowKey;
  Assert.AreNotEqual(mWritten, mTyped);
  FBuffers[0].Text := 'vier';
  Assert.AreNotEqual(mTyped, Rows(mFirst)[0].NowKey);
  FFolder.Remove('A.pas');
  FBuffers := nil;
  Assert.AreNotEqual('', Rows(mFirst)[0].NowKey);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryPlanTests);

end.
