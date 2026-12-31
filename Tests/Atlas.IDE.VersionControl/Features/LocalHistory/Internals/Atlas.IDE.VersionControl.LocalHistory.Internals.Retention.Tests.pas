unit Atlas.IDE.VersionControl.LocalHistory.Internals.Retention.Tests;

// Aufräumen des lokalen Verlaufs (#4005): nach Alter, nach Größe, was dabei bleibt und welche Inhalte wegfallen. Alle
// Inhalte belegen gleich viel Platz (TLocalHistorySample.cPacked).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Tests.LocalHistory;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryRetentionTests = class
  private
    FSample: TLocalHistorySample;
    FRules: TAtlasLocalHistoryRules;
    /// <summary>Entfallene Inhalte des letzten Aufrufs von Tidy, sortiert und mit Komma getrennt.</summary>
    FDropped: string;
    /// <summary>Räumt zur Minute AMinute auf.</summary>
    procedure Tidy(AMinute: Integer);
    /// <summary>Verbleibende Stände als „Kennung:Zahl der Dateien“.</summary>
    function Entries: string;
    /// <summary>Verbleibende Inhalte je Datei als „Name=ab“.</summary>
    function Contents: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutRulesEverythingStays;
    [Test]
    procedure OldPlainEntriesGo;
    /// <summary>Nach einer Pause geändert: Der alte Stand ist der einzige mit dem Inhalt davor und bleibt so lange wie
    /// die Änderung.</summary>
    [Test]
    procedure ContentBeforeARecentChangeStays;
    /// <summary>Eine Maske nimmt die Datei mit allen Versionen heraus, ein Ausgabeordner nicht.</summary>
    [Test]
    procedure MaskedFileGoesCompletely;
    [Test]
    procedure MarksStayFourTimesLonger;
    [Test]
    procedure VersionsOfKeptEntriesStay;
    [Test]
    procedure NewestVersionAlwaysStays;
    [Test]
    procedure ContentUsedElsewhereIsNotDropped;
    [Test]
    procedure SizeDropsOldestPlainEntriesFirst;
    [Test]
    procedure SizeThenDropsOldestMarks;
    [Test]
    procedure NoMoreGoesThanNeeded;
    /// <summary>Reichen die jüngsten Versionen allein über die Grenze, bleiben die Stände, die nichts zusätzlich
    /// kosten.</summary>
    [Test]
    procedure UnreachableLimitKeepsWhatCostsNothing;
    [Test]
    procedure RemainingEntriesListOnlyTheirOwnFiles;
    [Test]
    procedure OnlyASuccessorKeepsTheTimeOfARemovedMark;
    [Test]
    procedure BufferTextGoesWithItsMark;
    [Test]
    procedure GoneFileDisappearsWithItsLastContent;
    [Test]
    procedure OriginalStaysUntouched;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Arrays,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Model,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Retention;

const
  /// <summary>Minuten je Tag.</summary>
  cDay = 24 * 60;

{ TAtlasLocalHistoryRetentionTests }

procedure TAtlasLocalHistoryRetentionTests.Setup;
begin
  FSample := TLocalHistorySample.New;
  FRules := Default(TAtlasLocalHistoryRules);
end;

procedure TAtlasLocalHistoryRetentionTests.TearDown;
begin
  FSample := Default(TLocalHistorySample);
  FRules := Default(TAtlasLocalHistoryRules);
  FDropped := '';
end;

procedure TAtlasLocalHistoryRetentionTests.Tidy(AMinute: Integer);
var
  mDropped: TArray<string>;
begin
  TAtlasLocalHistoryModel.CountFiles(FSample.Index);
  FSample.Index := TAtlasLocalHistoryRetention.Reduce(FSample.Index, 'C:\Projekt',
    TLocalHistorySample.At(AMinute), FRules, mDropped);
  TTextArrays.SortTexts(mDropped);
  FDropped := string.Join(',', mDropped);
end;

function TAtlasLocalHistoryRetentionTests.Entries: string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := '';
  for mEntry in FSample.Index.Entries do
  begin
    Result := Result + Format('%d:%d ', [mEntry.Id, mEntry.FileCount]);
  end;
  Result := Trim(Result);
end;

function TAtlasLocalHistoryRetentionTests.Contents: string;
var
  mFile: TAtlasLocalHistoryFile;
  mVersion: TAtlasLocalHistoryVersion;
begin
  Result := '';
  for mFile in FSample.Index.Files do
  begin
    Result := Result + ' ' + ExtractFileName(mFile.FileName) + '=';
    for mVersion in mFile.Versions do
    begin
      Result := Result + IfThen(mVersion.Deleted, '-', mVersion.Hash);
    end;
  end;
  Result := Trim(Result);
end;

procedure TAtlasLocalHistoryRetentionTests.WithoutRulesEverythingStays;
begin
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 2, 'b');
  FSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  Tidy(1000 * cDay);
  Assert.AreEqual('1:1 2:1', Entries);
  Assert.AreEqual('A.pas=ab', Contents);
  Assert.AreEqual('', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.OldPlainEntriesGo;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Entry(2, TAtlasLocalHistoryKind.Baseline);
  FSample.Version('A.pas', 2 * cDay, 'b');
  FSample.Entry(5 * cDay, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 8 * cDay, 'c');
  FSample.Entry(8 * cDay, TAtlasLocalHistoryKind.Saved);
  Tidy(10 * cDay);
  Assert.AreEqual('3:1 4:1', Entries);
  Assert.AreEqual('A.pas=bc', Contents);
  Assert.AreEqual('a', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.ContentBeforeARecentChangeStays;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Version('B.pas', 1, 'b');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 7 * cDay, 'c');
  FSample.Entry(7 * cDay, TAtlasLocalHistoryKind.Saved);
  Tidy(7 * cDay + 60);
  Assert.AreEqual('A.pas=ac B.pas=b', Contents);
  Assert.AreEqual(2, Integer(Length(FSample.Index.Entries)), 'der letzte Stand mit a und der neue');
  Tidy(14 * cDay + 1);
  Assert.AreEqual('A.pas=c B.pas=b', Contents);
end;

procedure TAtlasLocalHistoryRetentionTests.MaskedFileGoesCompletely;
begin
  FSample.Version('Zugang.ini', 1, 'a');
  FSample.Version('A.pas', 1, 'b');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Version('Zugang.ini', 2, 'c');
  FRules.OutputFolders := TArray<string>.Create('C:\Projekt\Win32');
  FRules.Exclude := TArray<string>.Create('zugang.*');
  Tidy(3);
  Assert.AreEqual('A.pas=b', Contents);
  Assert.AreEqual('a,c', FDropped);
  Assert.AreEqual('1:1', Entries);
end;

procedure TAtlasLocalHistoryRetentionTests.MarksStayFourTimesLonger;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('A.pas', 2, 'b');
  Tidy(28 * cDay);
  Assert.AreEqual('1:1', Entries);
  Assert.AreEqual('A.pas=ab', Contents);
  Tidy(28 * cDay + 2);
  Assert.AreEqual('', Entries);
  Assert.AreEqual('A.pas=b', Contents);
  Assert.AreEqual('a', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.VersionsOfKeptEntriesStay;
begin
  FRules.Days := 7;
  // Vor zehn Tagen geschrieben, aber zu den Ständen von heute gültig.
  FSample.Baseline('A.pas', 1, 'a');
  FSample.Version('B.pas', 2, 'b');
  FSample.Version('B.pas', 3, 'c');
  FSample.Entry(10 * cDay, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 10 * cDay + 1, 'd');
  FSample.Version('B.pas', 10 * cDay + 1, 'e');
  FSample.Entry(10 * cDay + 1, TAtlasLocalHistoryKind.Saved);
  Tidy(10 * cDay + 2);
  Assert.AreEqual('A.pas=ad B.pas=ce', Contents);
  Assert.AreEqual('b', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.NewestVersionAlwaysStays;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Version('A.pas', 2, 'b');
  FSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  Tidy(100 * cDay);
  Assert.AreEqual('', Entries);
  Assert.AreEqual('A.pas=b', Contents);
end;

procedure TAtlasLocalHistoryRetentionTests.ContentUsedElsewhereIsNotDropped;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Version('A.pas', 2, 'b');
  FSample.Version('B.pas', 1, 'a');
  Tidy(100 * cDay);
  Assert.AreEqual('A.pas=b B.pas=a', Contents);
  Assert.AreEqual('', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.SizeDropsOldestPlainEntriesFirst;
begin
  FRules.MaxBytes := 4 * TLocalHistorySample.cPacked;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('A.pas', 2, 'b');
  FSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 3, 'c');
  FSample.Entry(3, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 4, 'd');
  FSample.Entry(4, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 5, 'e');
  Tidy(6);
  Assert.AreEqual('1:1 3:1 4:1', Entries);
  Assert.AreEqual('A.pas=acde', Contents);
  Assert.AreEqual('b', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.SizeThenDropsOldestMarks;
begin
  FRules.MaxBytes := 2 * TLocalHistorySample.cPacked;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('A.pas', 2, 'b');
  FSample.Entry(2, TAtlasLocalHistoryKind.TestsGreen);
  FSample.Version('A.pas', 3, 'c');
  FSample.Entry(3, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 4, 'd');
  Tidy(5);
  Assert.AreEqual('2:1', Entries);
  Assert.AreEqual('A.pas=bd', Contents);
end;

procedure TAtlasLocalHistoryRetentionTests.NoMoreGoesThanNeeded;
begin
  FRules.MaxBytes := 3 * TLocalHistorySample.cPacked;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 2, 'b');
  FSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 3, 'c');
  FSample.Entry(3, TAtlasLocalHistoryKind.Saved);
  Tidy(4);
  Assert.AreEqual('1:1 2:1 3:1', Entries, 'genau an der Grenze');
end;

procedure TAtlasLocalHistoryRetentionTests.UnreachableLimitKeepsWhatCostsNothing;
begin
  FRules.MaxBytes := 1;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 2, 'b');
  FSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  FSample.Entry(3, TAtlasLocalHistoryKind.Own);
  Tidy(4);
  Assert.AreEqual('2:1 3:1', Entries);
  Assert.AreEqual('A.pas=b', Contents);
end;

procedure TAtlasLocalHistoryRetentionTests.RemainingEntriesListOnlyTheirOwnFiles;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Version('B.pas', 1, 'b');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Entry(2, TAtlasLocalHistoryKind.Saved);
  FSample.Version('C.pas', 9 * cDay, 'c');
  FSample.Entry(9 * cDay, TAtlasLocalHistoryKind.Saved);
  FSample.Entry(9 * cDay + 1, TAtlasLocalHistoryKind.BuildOk);
  Tidy(10 * cDay);
  // Ohne den weggefallenen Vorgänger gehörten A und B sonst zum ältesten verbliebenen Stand; die Marke hatte nie
  // eine Vorgängerin.
  Assert.AreEqual('3:1 4:3', Entries);
  Tidy(10 * cDay);
  Assert.AreEqual('3:1 4:3', Entries, 'zweites Aufräumen');
end;

procedure TAtlasLocalHistoryRetentionTests.OnlyASuccessorKeepsTheTimeOfARemovedMark;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.BuildOk);
  FSample.Version('B.pas', 29 * cDay, 'b');
  FSample.Entry(29 * cDay, TAtlasLocalHistoryKind.Own);
  FSample.Version('C.pas', 29 * cDay + 1, 'c');
  FSample.Entry(29 * cDay + 1, TAtlasLocalHistoryKind.BuildOk);
  FSample.Entry(29 * cDay + 2, TAtlasLocalHistoryKind.Saved);
  Tidy(30 * cDay);
  Assert.AreEqual('2:1 3:1 4:0', Entries, 'A gehörte zur entfernten Marke');
  Assert.IsTrue(FSample.Index.Entries[0].SinceUtc = TLocalHistorySample.At(1));
  Assert.IsTrue(FSample.Index.Entries[1].SinceUtc = 0, 'nächste Marke');
  Assert.IsTrue(FSample.Index.Entries[2].SinceUtc = 0, 'nächster einfacher Stand');
end;

procedure TAtlasLocalHistoryRetentionTests.BufferTextGoesWithItsMark;
begin
  FRules.Days := 1;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(2, TAtlasLocalHistoryKind.BeforeEdit);
  FSample.Buffer('A.pas', 2, 'b');
  FSample.Buffer('B.pas', 2, 'c');
  Tidy(3 * cDay);
  Assert.AreEqual('A.pas=ab B.pas=c', Contents);
  Tidy(9 * cDay);
  Assert.AreEqual('A.pas=a', Contents);
  Assert.AreEqual('b,c', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.GoneFileDisappearsWithItsLastContent;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 2, '');
  FSample.Entry(2, TAtlasLocalHistoryKind.BuildOk);
  Tidy(3);
  Assert.AreEqual('A.pas=a-', Contents);
  Tidy(9 * cDay);
  Assert.AreEqual('2:0', Entries, 'ohne Inhalt gibt es nichts zu zeigen');
  Assert.AreEqual('', Contents);
  Assert.AreEqual('a', FDropped);
end;

procedure TAtlasLocalHistoryRetentionTests.OriginalStaysUntouched;
var
  mOriginal: TAtlasLocalHistoryIndex;
begin
  FRules.Days := 7;
  FSample.Version('A.pas', 1, 'a');
  FSample.Entry(1, TAtlasLocalHistoryKind.Saved);
  FSample.Version('A.pas', 2 * cDay, 'b');
  FSample.Entry(9 * cDay, TAtlasLocalHistoryKind.Saved);
  mOriginal := FSample.Index;
  Tidy(10 * cDay);
  Assert.AreEqual(1, Integer(Length(FSample.Index.Entries)));
  Assert.AreEqual(2, Integer(Length(mOriginal.Entries)));
  Assert.AreEqual(2, Integer(Length(mOriginal.Files[0].Versions)));
  Assert.IsTrue(mOriginal.Entries[1].SinceUtc = 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryRetentionTests);

end.
