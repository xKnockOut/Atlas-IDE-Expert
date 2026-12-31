unit Atlas.IDE.VersionControl.LocalHistory.Internals.Capture.Tests;

// Was der lokale Verlauf festhält (#4005): Ausgangsstand, Speichern, Marken, Puffertexte, Kodierungen und Auswahl der
// Dateien. Geprüft über die Ablage mit echten Dateien (TLocalHistoryFolder); Zeiten in Minuten.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistorySavedTests = class
  private
    FFolder: TLocalHistoryFolder;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstChangeKeepsTheOldContent;
    [Test]
    procedure BaselineCountsForOlderEntries;
    [Test]
    procedure SecuringAgainAddsNothing;
    [Test]
    procedure SecuringNoticesAnExternalChange;
    [Test]
    procedure SavingWithoutChangeAddsNoEntry;
    [Test]
    procedure SameContentIsStoredOnce;
    [Test]
    procedure ReturnToOlderContentIsAChange;
    [Test]
    procedure SavingWithoutBaselineIsTheFirstContent;
    [Test]
    procedure SeveralFilesAreOneEntry;
    [Test]
    procedure SavesAtTheSameMomentStayApart;
    [Test]
    procedure ClockOfTheFileMayBeAhead;
    /// <summary>Dateisysteme mit ganzen Sekunden melden ein Speichern kurz nach dem Ausgangsstand als davor.</summary>
    [Test]
    procedure CoarseWriteTimeStaysAfterTheBaseline;
    [Test]
    procedure ClockSetBackKeepsTheOrder;
    [Test]
    procedure ClockSetBackKeepsOlderEntries;
    [Test]
    procedure SecuringAfterClockSetBackKeepsOlderEntries;
    /// <summary>Nach dem Aufräumen hält kein Stand mehr die Zeit der jüngsten Version fest.</summary>
    [Test]
    procedure OldTimeAfterCleanUpIsStillTheNewest;
    [Test]
    procedure TouchedFileKeepsItsVersionWithTheNewTime;
    [Test]
    procedure FormBelongsToItsUnit;
    [Test]
    procedure UntouchedFormIsNoChange;
    [Test]
    procedure OldFormOfAnUnchangedUnitAddsNoEntry;
    [Test]
    procedure MissingFileIsIgnored;
    /// <summary>Öffnen allein ist kein Stand; der Inhalt ist aber da, sobald jemand ihn überschreibt.</summary>
    [Test]
    procedure OpenedFileGetsItsBaselineWithTheFirstSave;
    /// <summary>Beim Sichern vor der ersten Änderung bekommt die gemerkte Fassung ihren Stand.</summary>
    [Test]
    procedure OpenedFileGetsItsBaselineWhenSecured;
    /// <summary>Kommt das Sichern zu spät, ist die gemerkte Fassung trotzdem da.</summary>
    [Test]
    procedure LateSecuringKeepsTheOpenedContent;
  end;

  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryMarkTests = class
  private
    FFolder: TLocalHistoryFolder;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MarkWithoutChangeIsEmpty;
    [Test]
    procedure MarkShowsEverythingSinceThePreviousMark;
    [Test]
    procedure LateReportedSaveBelongsToTheMark;
    [Test]
    procedure LateReportedNewFileBelongsToTheMark;
    [Test]
    procedure SaveAfterTheMarkDoesNotBelong;
    [Test]
    procedure DeletedFileShowsAtTheNextMark;
    [Test]
    procedure RecreatedFileIsAChange;
    [Test]
    procedure MissingRootDeletesNothing;
    [Test]
    procedure ExternalChangeShowsAtTheMark;
    [Test]
    procedure ExternalChangeWithOldTimeKeepsOlderMarks;
    /// <summary>Zweimal in derselben Sekunde geschrieben, auf einem Dateisystem ohne Bruchteile.</summary>
    [Test]
    procedure SameTimeButOtherSizeIsAChange;
    [Test]
    procedure MarksAtTheSameMomentStayApart;
    [Test]
    procedure MarkTakesNewFiles;
    [Test]
    procedure BufferTextBelongsOnlyToItsMark;
    [Test]
    procedure BufferLikeTheFileAddsNothing;
    [Test]
    procedure BufferOfANeverSavedFile;
    [Test]
    procedure BufferOfADeletedFile;
    [Test]
    procedure FileNamesIgnoreCase;
  end;

  /// <summary>Marken, die erst nach ihrer Zeit verarbeitet werden: im Betrieb jede, meist um Millisekunden.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryLateMarkTests = class
  private
    FFolder: TLocalHistoryFolder;
    /// <summary>Marke zur Minute 10 mit dem alten Text der noch unbekannten A.pas, zur Minute 12 geschrieben, Build zur
    /// Minute 15. ALate: Die Marke kommt erst nach dem Schreiben an.</summary>
    procedure EditUnknownFile(ALate: Boolean);
    /// <summary>A.pas ist seit der Minute 2 bekannt, Marke zur Minute 10, gelöscht zur Minute 11, Build zur Minute 15.
    /// ALate: Die Marke kommt erst nach dem Löschen an.</summary>
    procedure DeleteKnownFile(ALate: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EditedUnknownFileShowsAtTheNextMark;
    [Test]
    procedure OnlyTouchedUnknownFileIsNoChange;
    /// <summary>Als Puffer bekannt, aber die Datei selbst ist älter als die Marke.</summary>
    [Test]
    procedure OlderFileIsStillABaseline;
    [Test]
    procedure WrittenAtTheTimeOfTheMarkIsLater;
    [Test]
    procedure WrittenAtTheTimeOfAMarkInTimeBelongs;
    [Test]
    procedure DeletedAfterTheMarkShowsAtTheNext;
    [Test]
    procedure DeletedBeforeTheMarkBelongs;
    [Test]
    procedure DeletedAtTheTimeOfTheMarkIsLater;
    [Test]
    procedure DeletedBeforeALaterEntryKeepsIt;
    [Test]
    procedure DeletedWithItsFolder;
    [Test]
    procedure ClockOfTheFolderMayBeAhead;
    [Test]
    procedure MarkAfterClockSetBackIsTheNewest;
    /// <summary>Stände im selben Augenblick liegen Millisekunden nach jetzt; das ist keine zurückgestellte Uhr.
    /// </summary>
    [Test]
    procedure SavesAtTheSameMomentDoNotMoveTheMark;
  end;

  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryContentTests = class
  private
    FFolder: TLocalHistoryFolder;
    /// <summary>Sichert ABytes als A.pas und prüft Bytes, Text und Kodierung der Rückgabe.</summary>
    procedure CheckBytes(const ABytes: TBytes; const AText, AEncoding: string);
    /// <summary>Kodierung des Puffertexts AText zu A.pas in der jüngsten Marke.</summary>
    function BufferEncoding(const AText: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BytesComeBackUnchanged;
    [Test]
    procedure AnsiFollowsTheSettings;
    [Test]
    procedure BufferIsEncodedLikeTheFile;
    [Test]
    procedure BufferBeyondAnsiBecomesUtf8;
    /// <summary>Delphi löst bei einem BOM vor ungültigem UTF-8 eine Ausnahme aus, FPC ersetzt die Zeichen.</summary>
    [Test]
    procedure InvalidUtf8KeepsItsBytes;
    [Test]
    procedure MaskedFilesStayOut;
    [Test]
    procedure FilesOutsideStayOut;
    [Test]
    procedure BinaryFilesStayOut;
    [Test]
    procedure LargeFilesStayOut;
  end;

implementation

uses
  // Winapi.Windows: Delphi expandiert RenameFile nur damit (H2443).
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.TypInfo,
  Atlas.Tests.LocalHistory,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Filter;

{ TAtlasLocalHistorySavedTests }

procedure TAtlasLocalHistorySavedTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistorySavedTests.TearDown;
begin
  FreeAndNil(FFolder);
end;

procedure TAtlasLocalHistorySavedTests.FirstChangeKeepsTheOldContent;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  Assert.AreEqual(1, FFolder.Secure('A.pas').EntryId);
  FFolder.Write('A.pas', 'zwei', 12);
  FFolder.Minute := 13;
  Assert.AreEqual(2, FFolder.Saved('A.pas').EntryId);
  Assert.AreEqual('Baseline:10(A.pas=eins) Saved:12(A.pas=zwei)', FFolder.Entries);
  Assert.AreEqual('A.pas=eins', FFolder.At(11));
  Assert.AreEqual('A.pas=zwei', FFolder.At(12));
end;

procedure TAtlasLocalHistorySavedTests.BaselineCountsForOlderEntries;
begin
  FFolder.Minute := 5;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  // Der Build zeigt den alten Inhalt schon; ein eigener Stand sagte nichts Neues.
  Assert.AreEqual(0, FFolder.Secure('A.pas').EntryId);
  Assert.AreEqual('BuildOk:5()', FFolder.Entries);
  Assert.AreEqual('A.pas=eins', FFolder.At(5));
end;

procedure TAtlasLocalHistorySavedTests.SecuringAgainAddsNothing;
var
  mRevision: Int64;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  FFolder.Secure('A.pas');
  mRevision := FFolder.History.Index.Revision;
  FFolder.Minute := 11;
  Assert.AreEqual(0, FFolder.Secure('A.pas').EntryId);
  Assert.IsTrue(mRevision = FFolder.History.Index.Revision, 'nichts geschrieben');
end;

procedure TAtlasLocalHistorySavedTests.SecuringNoticesAnExternalChange;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'fremd', 15);
  FFolder.Minute := 20;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'zwei', 21);
  FFolder.Minute := 21;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Baseline:10(A.pas=eins) Baseline:20(A.pas=fremd) Saved:21(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.SavingWithoutChangeAddsNoEntry;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'eins', 12);
  FFolder.Minute := 12;
  Assert.AreEqual(0, FFolder.Saved('A.pas').EntryId);
  Assert.AreEqual('Baseline:10(A.pas=eins)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.SameContentIsStoredOnce;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Write('B.pas', 'eins', 1);
  FFolder.Minute := 10;
  FFolder.Secure('A.pas');
  FFolder.Secure('B.pas');
  Assert.AreEqual(1, Integer(Length(FFolder.StoredFiles('contents'))));
  FFolder.Write('A.pas', 'zwei', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  Assert.AreEqual(2, Integer(Length(FFolder.StoredFiles('contents'))));
end;

procedure TAtlasLocalHistorySavedTests.ReturnToOlderContentIsAChange;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'zwei', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Write('A.pas', 'eins', 14);
  FFolder.Minute := 14;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Baseline:10(A.pas=eins) Saved:12(A.pas=zwei) Saved:14(A.pas=eins)', FFolder.Entries);
  Assert.AreEqual(2, Integer(Length(FFolder.StoredFiles('contents'))));
end;

procedure TAtlasLocalHistorySavedTests.SavingWithoutBaselineIsTheFirstContent;
begin
  FFolder.Write('A.pas', 'eins', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Saved:12(A.pas=eins)', FFolder.Entries);
  Assert.AreEqual('A.pas=?', FFolder.At(11));
end;

procedure TAtlasLocalHistorySavedTests.SeveralFilesAreOneEntry;
begin
  FFolder.Write('A.pas', 'a', 12);
  FFolder.Write('Src/B.pas', 'b', 12.2);
  FFolder.Minute := 14;
  FFolder.History.RecordSaved(TArray<string>.Create(FFolder.PathOf('Src/B.pas'), FFolder.PathOf('A.pas'),
    FFolder.PathOf('A.pas')));
  Assert.AreEqual('Saved:12(A.pas=a,B.pas=b)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.SavesAtTheSameMomentStayApart;
begin
  FFolder.Write('A.pas', 'a', 12);
  FFolder.Write('B.pas', 'b', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Saved('B.pas');
  Assert.AreEqual('Saved:12(A.pas=a) Saved:12(B.pas=b)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.ClockOfTheFileMayBeAhead;
begin
  FFolder.Write('A.pas', 'eins', 30);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Write('A.pas', 'zwei', 33);
  FFolder.Minute := 15;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('Saved:12(A.pas=eins) BuildOk:15(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.CoarseWriteTimeStaysAfterTheBaseline;
const
  cHalfSecond = 0.5 / 60;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10 + cHalfSecond;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'zwei', 10);
  FFolder.Minute := 10 + 2 * cHalfSecond;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Baseline:10(A.pas=eins) Saved:10(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.ClockSetBackKeepsTheOrder;
begin
  FFolder.Write('A.pas', 'eins', 10);
  FFolder.Minute := 10;
  FFolder.Saved('A.pas');
  FFolder.Write('A.pas', 'zwei', 5);
  FFolder.Minute := 5;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Saved:10(A.pas=eins) Saved:10(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.ClockSetBackKeepsOlderEntries;
begin
  FFolder.Write('A.pas', 'alt', 2);
  FFolder.Minute := 2;
  FFolder.Saved('A.pas');
  FFolder.Minute := 10;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.Write('A.pas', 'neu', 6);
  FFolder.Minute := 6;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Saved:2(A.pas=alt) BuildOk:10(A.pas=alt) Saved:10(A.pas=neu)', FFolder.Entries);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
end;

procedure TAtlasLocalHistorySavedTests.SecuringAfterClockSetBackKeepsOlderEntries;
begin
  FFolder.Write('A.pas', 'alt', 2);
  FFolder.Minute := 2;
  FFolder.Saved('A.pas');
  FFolder.Minute := 10;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.Write('A.pas', 'fremd', 6);
  FFolder.Minute := 6;
  FFolder.Secure('A.pas');
  Assert.AreEqual('Saved:2(A.pas=alt) BuildOk:10(A.pas=alt) Baseline:10(A.pas=fremd)', FFolder.Entries);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
end;

procedure TAtlasLocalHistorySavedTests.OldTimeAfterCleanUpIsStillTheNewest;
const
  cThreeDays = 3 * 24 * 60;
var
  mRules: TAtlasLocalHistoryRules;
begin
  FFolder.Write('A.pas', 'eins', 5);
  FFolder.Minute := 5;
  FFolder.Saved('A.pas');
  mRules := Default(TAtlasLocalHistoryRules);
  mRules.Days := 1;
  FFolder.History.UseRules(mRules);
  FFolder.Minute := cThreeDays;
  FFolder.History.CleanUp(True);
  Assert.AreEqual('', FFolder.Entries);
  FFolder.Write('A.pas', 'alt', 2);
  FFolder.Saved('A.pas');
  Assert.AreEqual('Baseline:4320(A.pas=eins) Saved:4320(A.pas=alt)', FFolder.Entries);
  Assert.AreEqual('A.pas=eins', FFolder.At(5));
end;

procedure TAtlasLocalHistorySavedTests.TouchedFileKeepsItsVersionWithTheNewTime;
var
  mFile: TAtlasLocalHistoryFile;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 1;
  FFolder.Saved('A.pas');
  FFolder.Write('A.pas', 'eins', 3);
  FFolder.Minute := 3;
  FFolder.Saved('A.pas');
  mFile := FFolder.Another.Index.Files[0];
  Assert.AreEqual(1, Integer(Length(mFile.Versions)));
  Assert.IsTrue(mFile.Versions[0].SeenUtc = TLocalHistorySample.At(3), 'erspart das nächste Lesen');
end;

procedure TAtlasLocalHistorySavedTests.FormBelongsToItsUnit;
begin
  FFolder.Write('A.pas', 'a1', 1);
  FFolder.Write('A.dfm', 'f1', 1);
  FFolder.Minute := 10;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'a2', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Write('A.pas', 'a3', 14);
  FFolder.Write('A.dfm', 'f3', 14);
  FFolder.Minute := 14;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Baseline:10(A.dfm=f1,A.pas=a1) Saved:12(A.pas=a2) Saved:14(A.dfm=f3,A.pas=a3)',
    FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.UntouchedFormIsNoChange;
begin
  FFolder.Write('A.pas', 'a2', 12);
  FFolder.Write('A.dfm', 'f1', 1);
  FFolder.Write('B.pas', 'b2', 14);
  FFolder.Write('B.dfm', 'f2', 14);
  FFolder.Minute := 14;
  FFolder.Saved('A.pas');
  FFolder.Saved('B.pas');
  Assert.AreEqual('Saved:12(A.pas=a2) Saved:14(B.dfm=f2,B.pas=b2)', FFolder.Entries);
  Assert.AreEqual('A.dfm=f1,A.pas=a2,B.dfm=?,B.pas=?', FFolder.At(12));
end;

procedure TAtlasLocalHistorySavedTests.OldFormOfAnUnchangedUnitAddsNoEntry;
begin
  FFolder.Write('A.pas', 'eins', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Write('A.dfm', 'f1', 1);
  Assert.AreEqual(0, FFolder.Saved('A.pas').EntryId);
  Assert.AreEqual('A.dfm=f1,A.pas=eins', FFolder.At(12));
end;

procedure TAtlasLocalHistorySavedTests.MissingFileIsIgnored;
var
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  FFolder.Minute := 10;
  mOutcome := FFolder.History.RecordSaved(TArray<string>.Create(FFolder.PathOf('A.pas'), '', 'nur ein Name'));
  Assert.AreEqual(0, mOutcome.EntryId);
  Assert.AreEqual('', mOutcome.Error);
  Assert.AreEqual(0, FFolder.Secure('A.pas').EntryId);
  Assert.AreEqual('', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.OpenedFileGetsItsBaselineWithTheFirstSave;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Write('A.dfm', 'f1', 1);
  FFolder.Minute := 10;
  FFolder.Opened('A.pas');
  Assert.AreEqual('', FFolder.Entries);
  FFolder.Write('A.pas', 'zwei', 12);
  FFolder.Minute := 13;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Baseline:12(A.dfm=f1,A.pas=eins) Saved:12(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.OpenedFileGetsItsBaselineWhenSecured;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  FFolder.Opened('A.pas');
  FFolder.Minute := 11;
  FFolder.Secure('A.pas');
  Assert.AreEqual('Baseline:11(A.pas=eins)', FFolder.Entries);
end;

procedure TAtlasLocalHistorySavedTests.LateSecuringKeepsTheOpenedContent;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 10;
  FFolder.Opened('A.pas');
  FFolder.Write('A.pas', 'zwei', 12);
  FFolder.Minute := 14;
  FFolder.Secure('A.pas');
  Assert.AreEqual('Baseline:12(A.pas=eins) Baseline:14(A.pas=zwei)', FFolder.Entries);
end;

{ TAtlasLocalHistoryMarkTests }

procedure TAtlasLocalHistoryMarkTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistoryMarkTests.TearDown;
begin
  FreeAndNil(FFolder);
end;

procedure TAtlasLocalHistoryMarkTests.MarkWithoutChangeIsEmpty;
begin
  FFolder.Write('A.pas', 'eins', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Minute := 13;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.Minute := 14;
  Assert.AreEqual(3, FFolder.Mark(TAtlasLocalHistoryKind.TestsGreen).EntryId);
  Assert.AreEqual('Saved:12(A.pas=eins) BuildOk:13(A.pas=eins) TestsGreen:14()', FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.MarkShowsEverythingSinceThePreviousMark;
begin
  FFolder.Minute := 10;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.Write('A.pas', 'a', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Write('B.pas', 'b', 13);
  FFolder.Minute := 13;
  FFolder.Saved('B.pas');
  FFolder.Minute := 14;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildFailed);
  Assert.AreEqual('BuildOk:10() Saved:12(A.pas=a) Saved:13(B.pas=b) BuildFailed:14(A.pas=a,B.pas=b)',
    FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.LateReportedSaveBelongsToTheMark;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'zwei', 5);
  FFolder.Minute := 8;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk, 6);
  FFolder.Minute := 9;
  Assert.AreEqual(0, FFolder.Saved('A.pas').EntryId, 'schon festgehalten');
  Assert.AreEqual('Baseline:2(A.pas=eins) BuildOk:6(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.LateReportedNewFileBelongsToTheMark;
begin
  FFolder.Write('A.pas', 'neu', 5);
  FFolder.Minute := 8;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk, 6);
  FFolder.Minute := 9;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Saved:5(A.pas=neu) BuildOk:6(A.pas=neu)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.SaveAfterTheMarkDoesNotBelong;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'zwei', 7);
  FFolder.Minute := 8;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk, 6);
  FFolder.Minute := 9;
  FFolder.Saved('A.pas');
  Assert.AreEqual('Baseline:2(A.pas=eins) BuildOk:6() Saved:7(A.pas=zwei)', FFolder.Entries);
  Assert.AreEqual('A.pas=eins', FFolder.At(6));
end;

procedure TAtlasLocalHistoryMarkTests.DeletedFileShowsAtTheNextMark;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Remove('A.pas');
  FFolder.Minute := 5;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildFailed);
  FFolder.Minute := 6;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildFailed);
  Assert.AreEqual('Baseline:2(A.pas=eins) BuildFailed:5(A.pas=-) BuildFailed:6()', FFolder.Entries);
  Assert.AreEqual('A.pas=eins', FFolder.At(4));
end;

procedure TAtlasLocalHistoryMarkTests.RecreatedFileIsAChange;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Remove('A.pas');
  FFolder.Minute := 5;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildFailed);
  // Aus einer Sicherung zurückgeholt: alter Inhalt, alte Schreibzeit.
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 7;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('Baseline:2(A.pas=eins) BuildFailed:5(A.pas=-) BuildOk:7(A.pas=eins)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.MissingRootDeletesNothing;
var
  mAway: string;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  mAway := FFolder.Root + '-weg';
  Assert.IsTrue(RenameFile(FFolder.Root, mAway));
  FFolder.Minute := 5;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildFailed);
  Assert.AreEqual('Baseline:2(A.pas=eins) BuildFailed:5()', FFolder.Entries);
  Assert.AreEqual('A.pas=eins', FFolder.At(5));
end;

procedure TAtlasLocalHistoryMarkTests.ExternalChangeShowsAtTheMark;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'fremd', 5);
  FFolder.Minute := 8;
  FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs);
  Assert.AreEqual('Baseline:2(A.pas=eins) BeforeVcs:8(A.pas=fremd)', FFolder.Entries);
  Assert.AreEqual('A.pas=fremd', FFolder.At(5), 'gilt ab der Schreibzeit');
end;

procedure TAtlasLocalHistoryMarkTests.ExternalChangeWithOldTimeKeepsOlderMarks;
begin
  FFolder.Write('A.pas', 'neu', 4);
  FFolder.Minute := 5;
  FFolder.Secure('A.pas');
  FFolder.Minute := 6;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  // Kopie einer älteren Fassung: Die Schreibzeit sagt nicht, seit wann sie hier liegt.
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 8;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.Write('A.pas', 'mittel', 5);
  FFolder.Minute := 9;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('Baseline:5(A.pas=neu) BuildOk:6() BuildOk:8(A.pas=alt) BuildOk:9(A.pas=mittel)',
    FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.SameTimeButOtherSizeIsAChange;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 1;
  FFolder.Saved('A.pas');
  FFolder.Write('A.pas', 'länger', 1);
  FFolder.Minute := 5;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('Saved:1(A.pas=eins) BuildOk:5(A.pas=länger)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.MarksAtTheSameMomentStayApart;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 5;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', 'Puffer');
  Assert.AreEqual('BuildOk:5() BeforeEdit:5(A.pas=Puffer)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryMarkTests.MarkTakesNewFiles;
var
  mMark: TAtlasLocalHistoryMark;
begin
  FFolder.Write('Kasse.dproj', '<Project/>', 1);
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.BuildOk;
  mMark.Text := 'Release';
  mMark.Files := TArray<string>.Create(FFolder.PathOf('Kasse.dproj'));
  FFolder.Minute := 5;
  FFolder.History.SetMark(mMark);
  Assert.AreEqual('BuildOk:5()', FFolder.Entries, 'erster Blick, keine Änderung');
  Assert.AreEqual('Kasse.dproj=<Project/>', FFolder.At(5));
  Assert.AreEqual('Release', FFolder.History.Index.Entries[0].Text);
end;

procedure TAtlasLocalHistoryMarkTests.BufferTextBelongsOnlyToItsMark;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 5;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', 'im Editor');
  Assert.AreEqual('BeforeEdit:5(A.pas=im Editor)', FFolder.Entries);
  Assert.AreEqual('A.pas=eins', FFolder.At(4));
  Assert.AreEqual('A.pas=eins', FFolder.At(6));
end;

procedure TAtlasLocalHistoryMarkTests.BufferLikeTheFileAddsNothing;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 5;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', 'eins');
  Assert.AreEqual('BeforeEdit:5()', FFolder.Entries);
  Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Files[0].Versions)));
end;

procedure TAtlasLocalHistoryMarkTests.BufferOfANeverSavedFile;
begin
  FFolder.Minute := 5;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.Own, 'Unit1.pas', 'unit Unit1;');
  FFolder.Minute := 6;
  FFolder.Mark(TAtlasLocalHistoryKind.Own);
  Assert.AreEqual('Own:5(Unit1.pas=unit Unit1;) Own:6()', FFolder.Entries);
  Assert.AreEqual('Unit1.pas=?', FFolder.At(6));
end;

procedure TAtlasLocalHistoryMarkTests.BufferOfADeletedFile;
begin
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Remove('A.pas');
  FFolder.Minute := 5;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.Own, 'A.pas', 'im Editor');
  Assert.AreEqual('Baseline:2(A.pas=eins) Own:5(A.pas=im Editor)', FFolder.Entries);
  Assert.AreEqual('A.pas=-', FFolder.At(6));
end;

procedure TAtlasLocalHistoryMarkTests.FileNamesIgnoreCase;
begin
  FFolder.Write('Kasse.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Secure('Kasse.pas');
  FFolder.Minute := 5;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.Own, 'KASSE.PAS', 'im Editor');
  Assert.AreEqual('Baseline:2(Kasse.pas=eins) Own:5(Kasse.pas=im Editor)', FFolder.Entries);
end;

{ TAtlasLocalHistoryLateMarkTests }

procedure TAtlasLocalHistoryLateMarkTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistoryLateMarkTests.TearDown;
begin
  FreeAndNil(FFolder);
end;

procedure TAtlasLocalHistoryLateMarkTests.EditUnknownFile(ALate: Boolean);
begin
  FFolder.Write('A.pas', 'alt', 1);
  if not ALate then
  begin
    FFolder.Minute := 11;
    FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', 'alt', 10);
  end;
  FFolder.Write('A.pas', 'neu', 12);
  if ALate then
  begin
    FFolder.Minute := 13;
    FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', 'alt', 10);
  end;
  FFolder.Minute := 15;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
end;

procedure TAtlasLocalHistoryLateMarkTests.EditedUnknownFileShowsAtTheNextMark;
begin
  EditUnknownFile(False);
  Assert.AreEqual('BeforeEdit:10() BuildOk:15(A.pas=neu)', FFolder.Entries);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
  FreeAndNil(FFolder);
  FFolder := TLocalHistoryFolder.Create;
  EditUnknownFile(True);
  // Was vor der Marke auf der Platte stand, weiß hier niemand mehr: Der Puffertext zählt zur Marke.
  Assert.AreEqual('BeforeEdit:10(A.pas=alt) BuildOk:15(A.pas=neu)', FFolder.Entries);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
end;

procedure TAtlasLocalHistoryLateMarkTests.OnlyTouchedUnknownFileIsNoChange;
begin
  FFolder.Write('A.pas', 'alt', 12);
  FFolder.Minute := 13;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', 'alt', 10);
  FFolder.Minute := 15;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('BeforeEdit:10(A.pas=alt) BuildOk:15()', FFolder.Entries);
end;

procedure TAtlasLocalHistoryLateMarkTests.OlderFileIsStillABaseline;
begin
  FFolder.Minute := 5;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  FFolder.Minute := 10;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', 'im Editor');
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 15;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('BuildOk:5() BeforeEdit:10(A.pas=im Editor) BuildOk:15()', FFolder.Entries);
end;

procedure TAtlasLocalHistoryLateMarkTests.WrittenAtTheTimeOfTheMarkIsLater;
begin
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'neu', 10);
  FFolder.Minute := 12;
  FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs, 10);
  FFolder.Minute := 15;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Assert.AreEqual('Baseline:2(A.pas=alt) BeforeVcs:10() BuildOk:15(A.pas=neu)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryLateMarkTests.WrittenAtTheTimeOfAMarkInTimeBelongs;
begin
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Write('A.pas', 'neu', 10);
  FFolder.Minute := 10;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk, 10);
  Assert.AreEqual('Baseline:2(A.pas=alt) BuildOk:10(A.pas=neu)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryLateMarkTests.DeleteKnownFile(ALate: Boolean);
begin
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  if not ALate then
  begin
    FFolder.Minute := 10;
    FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs, 10);
  end;
  FFolder.Remove('A.pas', 11);
  if ALate then
  begin
    FFolder.Minute := 12;
    FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs, 10);
  end;
  FFolder.Minute := 15;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
end;

procedure TAtlasLocalHistoryLateMarkTests.DeletedAfterTheMarkShowsAtTheNext;
const
  cExpected = 'Baseline:2(A.pas=alt) BeforeVcs:10() BuildOk:15(A.pas=-)';
begin
  DeleteKnownFile(False);
  Assert.AreEqual(cExpected, FFolder.Entries);
  FreeAndNil(FFolder);
  FFolder := TLocalHistoryFolder.Create;
  DeleteKnownFile(True);
  Assert.AreEqual(cExpected, FFolder.Entries);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
  Assert.AreEqual('A.pas=-', FFolder.At(11), 'so steht es am Ordner');
end;

procedure TAtlasLocalHistoryLateMarkTests.DeletedBeforeTheMarkBelongs;
begin
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Remove('A.pas', 8);
  FFolder.Minute := 12;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildFailed, 10);
  Assert.AreEqual('Baseline:2(A.pas=alt) BuildFailed:10(A.pas=-)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryLateMarkTests.DeletedAtTheTimeOfTheMarkIsLater;
begin
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Remove('A.pas', 10);
  FFolder.Minute := 12;
  FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs, 10);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
  Assert.AreEqual('A.pas=-', FFolder.At(11));
end;

procedure TAtlasLocalHistoryLateMarkTests.DeletedBeforeALaterEntryKeepsIt;
begin
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Write('B.pas', 'b', 12);
  FFolder.Minute := 12;
  FFolder.Saved('B.pas');
  FFolder.Remove('A.pas', 11);
  FFolder.Minute := 13;
  FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs, 10);
  Assert.AreEqual('Baseline:2(A.pas=alt) BeforeVcs:10() Saved:12(B.pas=b)', FFolder.Entries);
  Assert.AreEqual('A.pas=alt,B.pas=b', FFolder.At(12));
  Assert.AreEqual('A.pas=-,B.pas=b', FFolder.At(13));
end;

procedure TAtlasLocalHistoryLateMarkTests.DeletedWithItsFolder;
begin
  FFolder.Write('Src/Alt/A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('Src/Alt/A.pas');
  FFolder.RemoveFolder('Src/Alt', 11);
  FFolder.Minute := 12;
  FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs, 10);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
  Assert.AreEqual('A.pas=-', FFolder.At(11));
end;

procedure TAtlasLocalHistoryLateMarkTests.ClockOfTheFolderMayBeAhead;
begin
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 2;
  FFolder.Secure('A.pas');
  FFolder.Remove('A.pas', 30);
  FFolder.Minute := 12;
  FFolder.Mark(TAtlasLocalHistoryKind.BeforeVcs, 10);
  Assert.AreEqual('A.pas=alt', FFolder.At(11));
  Assert.AreEqual('A.pas=-', FFolder.At(12), 'spätestens jetzt');
end;

procedure TAtlasLocalHistoryLateMarkTests.MarkAfterClockSetBackIsTheNewest;
begin
  FFolder.Write('A.pas', 'alt', 2);
  FFolder.Minute := 2;
  FFolder.Saved('A.pas');
  FFolder.Minute := 10;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk, 10);
  FFolder.Write('A.pas', 'neu', 6);
  FFolder.Minute := 7;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildFailed, 7);
  Assert.AreEqual('Saved:2(A.pas=alt) BuildOk:10(A.pas=alt) BuildFailed:10(A.pas=neu)', FFolder.Entries);
  Assert.AreEqual('A.pas=alt', FFolder.At(10));
end;

procedure TAtlasLocalHistoryLateMarkTests.SavesAtTheSameMomentDoNotMoveTheMark;
begin
  FFolder.Write('A.pas', 'a', 12);
  FFolder.Write('B.pas', 'b', 12);
  FFolder.Minute := 12;
  FFolder.Saved('A.pas');
  FFolder.Saved('B.pas');
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk, 10);
  Assert.AreEqual('BuildOk:10() Saved:12(A.pas=a) Saved:12(B.pas=b)', FFolder.Entries);
end;

{ TAtlasLocalHistoryContentTests }

procedure TAtlasLocalHistoryContentTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistoryContentTests.TearDown;
begin
  FreeAndNil(FFolder);
end;

procedure TAtlasLocalHistoryContentTests.CheckBytes(const ABytes: TBytes; const AText, AEncoding: string);
var
  mContent: TAtlasLocalHistoryContent;
  mFile: TAtlasLocalHistoryFile;
begin
  FFolder.WriteBytes('A.pas', ABytes, FFolder.Minute);
  FFolder.Saved('A.pas');
  mFile := FFolder.History.Index.Files[0];
  mContent := FFolder.History.ReadContent(mFile.FileName, mFile.Versions[High(mFile.Versions)]);
  Assert.AreEqual('', mContent.Error);
  Assert.AreEqual(AText, mContent.Decoded.Text);
  Assert.AreEqual(AEncoding, GetEnumName(TypeInfo(TAtlasTextEncoding), Ord(mContent.Decoded.Encoding)));
  Assert.AreEqual(Integer(Length(ABytes)), Integer(Length(mContent.Bytes)));
  Assert.IsTrue(CompareMem(@ABytes[0], @mContent.Bytes[0], Length(ABytes)), AEncoding);
  FFolder.Minute := FFolder.Minute + 1;
end;

procedure TAtlasLocalHistoryContentTests.BytesComeBackUnchanged;
const
  cText = 'Größe: „Übermaß“'#13#10'€'#10;
begin
  FFolder.Minute := 5;
  CheckBytes(TEncoding.UTF8.GetBytes(cText), cText, 'Utf8');
  CheckBytes(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(cText), cText, 'Utf8Bom');
  CheckBytes(TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(cText), cText, 'Utf16LE');
  CheckBytes(TEncoding.BigEndianUnicode.GetPreamble + TEncoding.BigEndianUnicode.GetBytes(cText), cText, 'Utf16BE');
end;

procedure TAtlasLocalHistoryContentTests.AnsiFollowsTheSettings;
begin
  FFolder.Write('atlas.json', '{ "encoding": "windows-1252" }', 1);
  FFolder.Minute := 5;
  CheckBytes(TBytes.Create($47, $72, $F6, $DF, $65), 'Größe', 'Ansi');
end;

function TAtlasLocalHistoryContentTests.BufferEncoding(const AText: string): string;
var
  mFile: TAtlasLocalHistoryFile;
  mContent: TAtlasLocalHistoryContent;
begin
  FFolder.Minute := FFolder.Minute + 1;
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.BeforeEdit, 'A.pas', AText);
  mFile := FFolder.History.Index.Files[0];
  Assert.IsTrue(mFile.Versions[High(mFile.Versions)].FromBuffer);
  mContent := FFolder.History.ReadContent(mFile.FileName, mFile.Versions[High(mFile.Versions)]);
  Assert.AreEqual(AText, mContent.Decoded.Text);
  Result := GetEnumName(TypeInfo(TAtlasTextEncoding), Ord(mContent.Decoded.Encoding));
end;

procedure TAtlasLocalHistoryContentTests.BufferIsEncodedLikeTheFile;
begin
  FFolder.Minute := 5;
  FFolder.WriteBytes('A.pas', TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes('alt'), 1);
  Assert.AreEqual('Utf16LE', BufferEncoding('Größe'));
  FFolder.Write('A.pas', 'alt', 2);
  Assert.AreEqual('Utf8', BufferEncoding('Maß'));
  FFolder.Remove('A.pas');
  Assert.AreEqual('Utf8', BufferEncoding('Fuß'), 'wie zuletzt');
end;

procedure TAtlasLocalHistoryContentTests.BufferBeyondAnsiBecomesUtf8;
begin
  FFolder.Write('atlas.json', '{ "encoding": "windows-1252" }', 1);
  FFolder.Write('A.pas', 'alt', 1);
  FFolder.Minute := 5;
  Assert.AreEqual('Ansi', BufferEncoding('Größe'));
  Assert.AreEqual('Utf8Bom', BufferEncoding('Größe Ω'));
end;

procedure TAtlasLocalHistoryContentTests.InvalidUtf8KeepsItsBytes;
var
  mFile: TAtlasLocalHistoryFile;
begin
  FFolder.WriteBytes('A.pas', TBytes.Create($EF, $BB, $BF, $41, $FF, $42), 5);
  FFolder.Minute := 5;
  FFolder.Saved('A.pas');
  mFile := FFolder.History.Index.Files[0];
  Assert.AreEqual(6, Integer(Length(FFolder.History.ReadContent(mFile.FileName, mFile.Versions[0]).Bytes)));
  Assert.AreEqual(6, Integer(Length(FFolder.History.ReadContent('', mFile.Versions[0]).Bytes)), 'ohne Dateinamen');
  Assert.AreEqual('Utf8Bom', BufferEncoding('Größe'));
end;

procedure TAtlasLocalHistoryContentTests.MaskedFilesStayOut;
var
  mRules: TAtlasLocalHistoryRules;
begin
  mRules := Default(TAtlasLocalHistoryRules);
  mRules.Exclude := TArray<string>.Create('*.gen.pas', 'Extern/**');
  mRules.OutputFolders := TArray<string>.Create(FFolder.PathOf('Win32'));
  FFolder.History.UseRules(mRules);
  FFolder.Minute := 5;
  FFolder.Write('Src/A.gen.pas', 'a', 5);
  FFolder.Write('Extern/B.pas', 'b', 5);
  FFolder.Write('Win32/C.pas', 'c', 5);
  FFolder.Write('Src/D.pas', 'd', 5);
  FFolder.History.RecordSaved(TArray<string>.Create(FFolder.PathOf('Src/A.gen.pas'), FFolder.PathOf('Extern/B.pas'),
    FFolder.PathOf('Win32/C.pas'), FFolder.PathOf('Src/D.pas')));
  Assert.AreEqual('Saved:5(D.pas=d)', FFolder.Entries);
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.Own, 'Extern/B.pas', 'x');
  Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Files)));
end;

procedure TAtlasLocalHistoryContentTests.FilesOutsideStayOut;
begin
  FFolder.Minute := 5;
  FFolder.Write('../Fremd/A.pas', 'a', 5);
  FFolder.Write('__history/A.pas', 'b', 5);
  Assert.AreEqual(0, FFolder.Saved('../Fremd/A.pas').EntryId);
  Assert.AreEqual(0, FFolder.Saved('__history/A.pas').EntryId);
end;

procedure TAtlasLocalHistoryContentTests.BinaryFilesStayOut;
begin
  FFolder.Minute := 5;
  FFolder.WriteBytes('A.res', TBytes.Create(0, 1, 2, 3), 5);
  Assert.AreEqual(0, FFolder.Saved('A.res').EntryId);
  Assert.AreEqual(0, Integer(Length(FFolder.History.Index.Files)));
end;

procedure TAtlasLocalHistoryContentTests.LargeFilesStayOut;
var
  mBytes: TBytes;
begin
  FFolder.Minute := 5;
  SetLength(mBytes, TAtlasLocalHistoryFilter.cMaxFileBytes + 1);
  FillChar(mBytes[0], Length(mBytes), Ord('x'));
  FFolder.WriteBytes('A.txt', mBytes, 5);
  Assert.AreEqual(0, FFolder.Saved('A.txt').EntryId);
  FFolder.MarkWithBuffer(TAtlasLocalHistoryKind.Own, 'B.txt',
    StringOfChar('y', TAtlasLocalHistoryFilter.cMaxFileBytes + 1));
  Assert.AreEqual(0, Integer(Length(FFolder.History.Index.Files)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistorySavedTests);
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryMarkTests);
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryLateMarkTests);
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryContentTests);

end.
