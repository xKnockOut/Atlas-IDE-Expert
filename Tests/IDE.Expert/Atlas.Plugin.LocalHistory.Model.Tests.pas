unit Atlas.Plugin.LocalHistory.Model.Tests;

// Rechnen mit dem Index des lokalen Verlaufs (#4005): Version zu einer Zeit, Dateien eines Stands, JSON hin und zurück.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.Tests.LocalHistory;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasLocalHistoryModelTests = class
  private
    FSample: TLocalHistorySample;
    /// <summary>Dateien des Stands AEntryId in Kurzform.</summary>
    function FilesOf(AEntryId: Integer): string;
    /// <summary>Alle Dateien zur Minute AMinute in Kurzform.</summary>
    function FilesAt(AMinute: Integer): string;
    /// <summary>Kennungen der Stände in ihrer Reihenfolge.</summary>
    function EntryIds: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TimesAreWholeMilliseconds;
    [Test]
    procedure ContentIsTheLastVersionUpToTheTime;
    [Test]
    procedure BaselineHoldsForOlderEntries;
    [Test]
    procedure BufferTextHoldsOnlyForItsMark;
    [Test]
    procedure DeletedFileIsKnownAsGone;
    [Test]
    procedure PlainEntryListsFilesSinceThePreviousEntry;
    [Test]
    procedure MarkListsFilesSinceThePreviousMark;
    [Test]
    procedure BaselineIsNoChangeOfAnEntry;
    [Test]
    procedure ContentThatCameBackIsNoChange;
    [Test]
    procedure RemovedPredecessorStillBounds;
    [Test]
    procedure BufferAndSavedChangeCountOnce;
    [Test]
    procedure UnknownEntryHasNoFiles;
    [Test]
    procedure CountsAgreeWithTheLists;
    [Test]
    procedure EntriesAreOrderedByTime;
    [Test]
    procedure FreeTimeSkipsTakenOnes;
    [Test]
    procedure FileNamesIgnoreCase;
    [Test]
    procedure NewestIgnoresBuffers;
    [Test]
    procedure DetachedIndexLeavesTheOriginal;
    [Test]
    procedure SharedContentCountsOnce;
    [Test]
    procedure JsonKeepsEverything;
    [Test]
    procedure JsonHoldsNamesBelowTheRoot;
    [Test]
    procedure InvalidJsonIsRejected;
    [Test]
    procedure BrokenPartsAreSkipped;
    /// <summary>Mit ihnen liefen spätere Rechnungen über.</summary>
    [Test]
    procedure AbsurdNumbersAreSkipped;
    [Test]
    procedure UnorderedJsonIsSorted;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.LocalHistory.Model;

{ TAtlasLocalHistoryModelTests }

procedure TAtlasLocalHistoryModelTests.Setup;
begin
  FSample := TLocalHistorySample.New;
end;

procedure TAtlasLocalHistoryModelTests.TearDown;
begin
  FSample := Default(TLocalHistorySample);
end;

function TAtlasLocalHistoryModelTests.FilesOf(AEntryId: Integer): string;
begin
  Result := TLocalHistorySample.Describe(TAtlasLocalHistoryModel.FilesOf(FSample.Index, AEntryId));
end;

function TAtlasLocalHistoryModelTests.FilesAt(AMinute: Integer): string;
begin
  Result := TLocalHistorySample.Describe(TAtlasLocalHistoryModel.FilesAt(FSample.Index,
    TLocalHistorySample.At(AMinute)));
end;

function TAtlasLocalHistoryModelTests.EntryIds: string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := '';
  for mEntry in FSample.Index.Entries do
  begin
    Result := Result + IntToStr(mEntry.Id) + ' ';
  end;
end;

procedure TAtlasLocalHistoryModelTests.TimesAreWholeMilliseconds;
var
  mTime: TDateTime;
begin
  mTime := EncodeDateTime(2026, 12, 22, 14, 52, 7, 123);
  Assert.IsTrue(TAtlasLocalHistoryModel.Normalized(mTime + 0.2 / MSecsPerDay) =
    TAtlasLocalHistoryModel.Normalized(mTime));
  Assert.AreEqual('14:52:07.123', FormatDateTime('hh:nn:ss.zzz', TAtlasLocalHistoryModel.Normalized(mTime)));
  Assert.IsTrue(TAtlasLocalHistoryModel.Normalized(0) = 0);
end;

procedure TAtlasLocalHistoryModelTests.ContentIsTheLastVersionUpToTheTime;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Version('A.pas', 20, 'b');
  Assert.AreEqual('A.pas=?*', FilesAt(9));
  Assert.AreEqual('A.pas=a*', FilesAt(10));
  Assert.AreEqual('A.pas=a*', FilesAt(19));
  Assert.AreEqual('A.pas=b', FilesAt(20));
end;

procedure TAtlasLocalHistoryModelTests.BaselineHoldsForOlderEntries;
begin
  FSample.Entry(60, TAtlasLocalHistoryKind.BuildOk);
  // Erst nach der Marke kennengelernt, geschrieben davor.
  FSample.Baseline('A.pas', 5, 'a');
  FSample.Version('A.pas', 70, 'b');
  Assert.AreEqual('A.pas=a*', FilesAt(60));
end;

procedure TAtlasLocalHistoryModelTests.BufferTextHoldsOnlyForItsMark;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Buffer('A.pas', 20, 'b');
  Assert.AreEqual('A.pas=a', FilesAt(19));
  Assert.AreEqual('A.pas=b*', FilesAt(20));
  Assert.AreEqual('A.pas=a', FilesAt(21));
end;

procedure TAtlasLocalHistoryModelTests.DeletedFileIsKnownAsGone;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Version('A.pas', 20, '');
  Assert.AreEqual('A.pas=a*', FilesAt(10));
  Assert.AreEqual('A.pas=-', FilesAt(20));
end;

procedure TAtlasLocalHistoryModelTests.PlainEntryListsFilesSinceThePreviousEntry;
var
  mFirst, mSecond: Integer;
begin
  FSample.Version('A.pas', 10, 'a');
  mFirst := FSample.Entry(10, TAtlasLocalHistoryKind.Saved);
  FSample.Entry(15, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('A.pas', 20, 'b');
  FSample.Version('B.pas', 19, 'c');
  mSecond := FSample.Entry(20, TAtlasLocalHistoryKind.Saved);
  Assert.AreEqual('A.pas=a*', FilesOf(mFirst));
  Assert.AreEqual('A.pas=b,B.pas=c', FilesOf(mSecond));
end;

procedure TAtlasLocalHistoryModelTests.MarkListsFilesSinceThePreviousMark;
var
  mFirst, mSecond, mThird: Integer;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Entry(10, TAtlasLocalHistoryKind.Saved);
  mFirst := FSample.Entry(11, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('B.pas', 20, 'b');
  FSample.Entry(20, TAtlasLocalHistoryKind.Saved);
  FSample.Version('C.pas', 30, 'c');
  FSample.Entry(30, TAtlasLocalHistoryKind.Saved);
  mSecond := FSample.Entry(31, TAtlasLocalHistoryKind.TestsGreen);
  mThird := FSample.Entry(32, TAtlasLocalHistoryKind.Own);
  Assert.AreEqual('A.pas=a', FilesOf(mFirst));
  Assert.AreEqual('B.pas=b,C.pas=c', FilesOf(mSecond));
  Assert.AreEqual('', FilesOf(mThird));
end;

procedure TAtlasLocalHistoryModelTests.BaselineIsNoChangeOfAnEntry;
var
  mSaved, mBaseline: Integer;
begin
  FSample.Baseline('A.pas', 1, 'a');
  FSample.Baseline('B.pas', 2, 'b');
  mBaseline := FSample.Entry(10, TAtlasLocalHistoryKind.Baseline);
  FSample.Version('A.pas', 20, 'c');
  mSaved := FSample.Entry(20, TAtlasLocalHistoryKind.Saved);
  FSample.Baseline('C.pas', 15, 'd');
  Assert.AreEqual('A.pas=a*,B.pas=b', FilesOf(mBaseline));
  Assert.AreEqual('A.pas=c', FilesOf(mSaved));
end;

procedure TAtlasLocalHistoryModelTests.ContentThatCameBackIsNoChange;
var
  mMark: Integer;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Entry(11, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('A.pas', 20, 'b');
  FSample.Version('A.pas', 21, 'a');
  mMark := FSample.Entry(22, TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('', FilesOf(mMark));
end;

procedure TAtlasLocalHistoryModelTests.RemovedPredecessorStillBounds;
var
  mMark: Integer;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Version('B.pas', 20, 'b');
  mMark := FSample.Entry(22, TAtlasLocalHistoryKind.BuildOk);
  FSample.Index.Entries[0].SinceUtc := TLocalHistorySample.At(15);
  Assert.AreEqual('B.pas=b', FilesOf(mMark));
end;

procedure TAtlasLocalHistoryModelTests.BufferAndSavedChangeCountOnce;
var
  mMark: Integer;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Entry(11, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('A.pas', 20, 'b');
  mMark := FSample.Entry(22, TAtlasLocalHistoryKind.BeforeEdit);
  FSample.Buffer('A.pas', 22, 'c');
  TAtlasLocalHistoryModel.CountFiles(FSample.Index);
  Assert.AreEqual('A.pas=c*', FilesOf(mMark));
  Assert.AreEqual(1, FSample.Index.Entries[1].FileCount);
end;

procedure TAtlasLocalHistoryModelTests.UnknownEntryHasNoFiles;
begin
  FSample.Version('A.pas', 10, 'a');
  Assert.IsTrue(TAtlasLocalHistoryModel.FilesOf(FSample.Index, 7) = nil);
end;

procedure TAtlasLocalHistoryModelTests.CountsAgreeWithTheLists;
const
  cSteps = 300;
  cHashes = 'abc';
var
  mStep: Integer;
  mName: string;
  mEntry: TAtlasLocalHistoryEntry;
begin
  // Fest verdrahtete Folge aus Speichern, Marken, Löschen und Puffern über fünf Dateien.
  for mStep := 1 to cSteps do
  begin
    mName := Format('U%d.pas', [mStep * mStep mod 5]);
    case mStep mod 7 of
      0: FSample.Entry(mStep, TAtlasLocalHistoryKind.BuildOk);
      2: FSample.Version(mName, mStep, '');
      3:
        begin
          FSample.Entry(mStep, TAtlasLocalHistoryKind.BeforeEdit);
          FSample.Buffer(mName, mStep, 'x');
        end;
      5: FSample.Entry(mStep, TAtlasLocalHistoryKind.Saved);
    else
      FSample.Version(mName, mStep, cHashes.Substring(mStep mod 3, 1));
    end;
  end;
  TAtlasLocalHistoryModel.CountFiles(FSample.Index);
  for mEntry in FSample.Index.Entries do
  begin
    Assert.AreEqual(Integer(Length(TAtlasLocalHistoryModel.FilesOf(FSample.Index, mEntry.Id))), mEntry.FileCount,
      IntToStr(mEntry.Id));
  end;
end;

procedure TAtlasLocalHistoryModelTests.EntriesAreOrderedByTime;
begin
  FSample.Entry(30, TAtlasLocalHistoryKind.BuildOk);
  // Vor der Marke geschrieben, danach gemeldet.
  FSample.Entry(20, TAtlasLocalHistoryKind.Saved);
  FSample.Entry(40, TAtlasLocalHistoryKind.Saved);
  Assert.AreEqual('2 1 3 ', EntryIds);
  Assert.AreEqual(4, FSample.Index.NextId);
end;

procedure TAtlasLocalHistoryModelTests.FreeTimeSkipsTakenOnes;
var
  mTime: TDateTime;
begin
  mTime := TLocalHistorySample.At(10);
  Assert.IsTrue(TAtlasLocalHistoryModel.FreeTime(FSample.Index, mTime) = mTime);
  FSample.Entry(10, TAtlasLocalHistoryKind.Saved);
  mTime := TAtlasLocalHistoryModel.FreeTime(FSample.Index, mTime);
  Assert.AreEqual<Int64>(1, MilliSecondsBetween(TLocalHistorySample.At(10), mTime));
  TAtlasLocalHistoryModel.AddEntry(FSample.Index, TAtlasLocalHistoryKind.Saved, '', mTime);
  Assert.AreEqual<Int64>(2, MilliSecondsBetween(TLocalHistorySample.At(10),
    TAtlasLocalHistoryModel.FreeTime(FSample.Index, TLocalHistorySample.At(10))));
end;

procedure TAtlasLocalHistoryModelTests.FileNamesIgnoreCase;
begin
  FSample.Version('Kasse.pas', 10, 'a');
  FSample.Version('KASSE.pas', 20, 'b');
  Assert.AreEqual(1, Integer(Length(FSample.Index.Files)));
  Assert.AreEqual(0, TAtlasLocalHistoryModel.FindFile(FSample.Index, TLocalHistorySample.PathOf('kasse.PAS')));
  Assert.AreEqual(-1, TAtlasLocalHistoryModel.FindFile(FSample.Index, TLocalHistorySample.PathOf('Lager.pas')));
end;

procedure TAtlasLocalHistoryModelTests.NewestIgnoresBuffers;
var
  mNewest: TAtlasLocalHistoryVersion;
begin
  FSample.Buffer('A.pas', 30, 'b');
  Assert.IsFalse(TAtlasLocalHistoryModel.TryNewest(FSample.Index.Files[0], mNewest));
  FSample.Version('A.pas', 10, 'a');
  Assert.IsTrue(TAtlasLocalHistoryModel.TryNewest(FSample.Index.Files[0], mNewest));
  Assert.AreEqual('a', mNewest.Hash);
end;

procedure TAtlasLocalHistoryModelTests.DetachedIndexLeavesTheOriginal;
var
  mOriginal: TAtlasLocalHistoryIndex;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Entry(10, TAtlasLocalHistoryKind.Saved);
  mOriginal := FSample.Index;
  FSample.Index := TAtlasLocalHistoryModel.Detached(mOriginal);
  FSample.Version('A.pas', 20, 'b');
  FSample.Entry(5, TAtlasLocalHistoryKind.Saved);
  TAtlasLocalHistoryModel.SetSeen(FSample.Index, 0, TLocalHistorySample.At(77));
  TAtlasLocalHistoryModel.CountFiles(FSample.Index);
  Assert.AreEqual(1, Integer(Length(mOriginal.Files[0].Versions)));
  Assert.IsTrue(mOriginal.Files[0].Versions[0].SeenUtc = TLocalHistorySample.At(10));
  Assert.AreEqual(1, Integer(Length(mOriginal.Entries)));
  Assert.AreEqual(0, mOriginal.Entries[0].FileCount);
  Assert.IsTrue(FSample.Index.Files[0].Versions[1].SeenUtc = TLocalHistorySample.At(77));
end;

procedure TAtlasLocalHistoryModelTests.SharedContentCountsOnce;
begin
  FSample.Version('A.pas', 10, 'a');
  FSample.Version('A.pas', 20, 'b');
  FSample.Version('A.pas', 30, 'a');
  FSample.Version('B.pas', 10, 'a');
  FSample.Version('B.pas', 20, '');
  Assert.AreEqual<Int64>(2 * TLocalHistorySample.cPacked, TAtlasLocalHistoryModel.TotalBytes(FSample.Index));
end;

procedure TAtlasLocalHistoryModelTests.JsonKeepsEverything;
var
  mRead: TAtlasLocalHistoryIndex;
  mText: string;
begin
  TAtlasLocalHistoryModel.AddEntry(FSample.Index, TAtlasLocalHistoryKind.Own, 'vor Umstellung „Straße“',
    TLocalHistorySample.At(3));
  FSample.Index.Entries[0].SinceUtc := TLocalHistorySample.At(1);
  FSample.Baseline('Quellen/Straße.pas', 1, 'a');
  FSample.Version('Quellen/Straße.pas', 2, 'b');
  FSample.Buffer('Quellen/Straße.pas', 3, 'c');
  FSample.Version('Quellen/Straße.pas', 4, '');
  TAtlasLocalHistoryModel.CountFiles(FSample.Index);
  mText := TAtlasLocalHistoryModel.ToJson(FSample.Index, TLocalHistorySample.cRoot.Replace('/', PathDelim));
  Assert.IsTrue(TAtlasLocalHistoryModel.TryParse(mText, TLocalHistorySample.cRoot.Replace('/', PathDelim), mRead));
  Assert.AreEqual(mText, TAtlasLocalHistoryModel.ToJson(mRead, TLocalHistorySample.cRoot.Replace('/', PathDelim)));
  Assert.AreEqual('vor Umstellung „Straße“', mRead.Entries[0].Text);
  Assert.IsTrue(mRead.Entries[0].Kind = TAtlasLocalHistoryKind.Own);
  Assert.IsTrue(mRead.Entries[0].TimeUtc = TLocalHistorySample.At(3));
  Assert.IsTrue(mRead.Entries[0].SinceUtc = TLocalHistorySample.At(1));
  Assert.AreEqual(1, mRead.Entries[0].FileCount);
  Assert.IsTrue(mRead.StartedUtc = TLocalHistorySample.At(0));
  Assert.AreEqual(2, mRead.NextId);
  Assert.AreEqual(TLocalHistorySample.PathOf('Quellen/Straße.pas'), mRead.Files[0].FileName);
  Assert.AreEqual(4, Integer(Length(mRead.Files[0].Versions)));
  Assert.IsTrue(mRead.Files[0].Versions[0].Baseline);
  Assert.AreEqual<Int64>(TLocalHistorySample.cPacked, mRead.Files[0].Versions[1].PackedSize);
  Assert.IsTrue(mRead.Files[0].Versions[1].SeenUtc = TLocalHistorySample.At(2));
  Assert.IsTrue(mRead.Files[0].Versions[2].FromBuffer);
  Assert.IsTrue(mRead.Files[0].Versions[3].Deleted);
end;

procedure TAtlasLocalHistoryModelTests.JsonHoldsNamesBelowTheRoot;
var
  mText: string;
begin
  FSample.Version('Quellen/A.pas', 1, 'a');
  mText := TAtlasLocalHistoryModel.ToJson(FSample.Index, TLocalHistorySample.cRoot.Replace('/', PathDelim));
  Assert.IsFalse(mText.Contains('Projekt'), mText);
  Assert.IsTrue(mText.Replace('\/', '/').Contains('"Quellen/A.pas"'), mText);
end;

procedure TAtlasLocalHistoryModelTests.InvalidJsonIsRejected;
var
  mIndex: TAtlasLocalHistoryIndex;
begin
  Assert.IsFalse(TAtlasLocalHistoryModel.TryParse('', TLocalHistorySample.cRoot, mIndex), 'leer');
  Assert.IsFalse(TAtlasLocalHistoryModel.TryParse('{"entries":[', TLocalHistorySample.cRoot, mIndex), 'halb');
  Assert.IsFalse(TAtlasLocalHistoryModel.TryParse('[]', TLocalHistorySample.cRoot, mIndex), 'Liste');
  Assert.IsFalse(TAtlasLocalHistoryModel.TryParse('{"entries":1}', TLocalHistorySample.cRoot, mIndex), 'Form');
  Assert.IsTrue(mIndex.Entries = nil);
end;

procedure TAtlasLocalHistoryModelTests.BrokenPartsAreSkipped;
var
  mIndex: TAtlasLocalHistoryIndex;
begin
  Assert.IsTrue(TAtlasLocalHistoryModel.TryParse('{"nextId":2,"entries":[7,{"id":5,"time":1000,"kind":"unbekannt"},' +
    '{"id":6,"kind":"saved"},{"id":9,"time":2000,"kind":"saved"}],"files":[{"versions":[]},' +
    '{"name":"A.pas","versions":[{"from":1000},{"from":2000,"hash":"a","size":3}]},{"name":"B.pas"}]}',
    TLocalHistorySample.cRoot, mIndex));
  Assert.AreEqual(1, Integer(Length(mIndex.Entries)));
  Assert.AreEqual(9, mIndex.Entries[0].Id);
  Assert.AreEqual(10, mIndex.NextId, 'Kennungen nie doppelt');
  Assert.AreEqual(1, Integer(Length(mIndex.Files)));
  Assert.AreEqual(1, Integer(Length(mIndex.Files[0].Versions)));
  Assert.AreEqual('a', mIndex.Files[0].Versions[0].Hash);
end;

procedure TAtlasLocalHistoryModelTests.AbsurdNumbersAreSkipped;
const
  cHuge = '9223372036854775807';
var
  mIndex: TAtlasLocalHistoryIndex;
begin
  Assert.IsTrue(TAtlasLocalHistoryModel.TryParse('{"started":-' + cHuge + ',"entries":[{"id":1,"time":' + cHuge +
    ',"kind":"own"},{"id":2,"time":-' + cHuge + ',"kind":"own"},{"id":3,"time":1000,"kind":"own","since":' + cHuge +
    '}],"files":[{"name":"A.pas","versions":[{"from":' + cHuge + ',"hash":"a"},{"from":1000,"hash":"b","packed":' +
    cHuge + '},{"from":1000,"hash":"c","size":-1},{"from":1000,"hash":"d","seen":' + cHuge + '}]}]}',
    TLocalHistorySample.cRoot, mIndex));
  Assert.IsTrue(mIndex.StartedUtc = 0);
  Assert.AreEqual(1, Integer(Length(mIndex.Entries)));
  Assert.AreEqual(3, mIndex.Entries[0].Id);
  Assert.IsTrue(mIndex.Entries[0].SinceUtc = 0);
  Assert.AreEqual(1, Integer(Length(mIndex.Files[0].Versions)));
  Assert.AreEqual('d', mIndex.Files[0].Versions[0].Hash);
  Assert.IsTrue(mIndex.Files[0].Versions[0].SeenUtc = 0);
end;

procedure TAtlasLocalHistoryModelTests.UnorderedJsonIsSorted;
var
  mIndex: TAtlasLocalHistoryIndex;
begin
  Assert.IsTrue(TAtlasLocalHistoryModel.TryParse('{"entries":[{"id":2,"time":2000,"kind":"saved"},' +
    '{"id":1,"time":1000,"kind":"own"}],"files":[{"name":"A.pas","versions":[{"from":2000,"hash":"b"},' +
    '{"from":1000,"hash":"a"}]}]}', TLocalHistorySample.cRoot, mIndex));
  Assert.AreEqual(1, mIndex.Entries[0].Id);
  Assert.AreEqual('a', mIndex.Files[0].Versions[0].Hash);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryModelTests);

end.
