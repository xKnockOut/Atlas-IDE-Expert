unit Atlas.IDE.VersionControl.LocalHistory.Providers.Store.Tests;

// Ablage des lokalen Verlaufs auf der Platte (#4005): Index lesen und schreiben, zwei IDEs zugleich, beschädigte
// Dateien, Ordner ohne Schreibrecht, Aufräumen und Zeiten bei langem Verlauf. Was festgehalten wird, steht in
// Atlas.IDE.VersionControl.LocalHistory.Internals.Capture.Tests.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryStoreTests = class
  private
    FFolder: TLocalHistoryFolder;
    /// <summary>Speichert A.pas zur Minute AMinute mit dem Text AText.</summary>
    procedure Save(AMinute: Integer; const AText: string);
    /// <summary>Der Index auf der Platte.</summary>
    function IndexFile: string;
    /// <summary>Setzt Regeln nur mit Alter und Größe.</summary>
    procedure Limit(ADays: Integer; AMaxBytes: Int64);
    /// <summary>Zahl der abgelegten Inhalte.</summary>
    function ContentCount: Integer;
    /// <summary>Beschädigt den einzigen abgelegten Inhalt.</summary>
    procedure DamageContent;
    /// <summary>Fehler beim Lesen der ältesten Version von A.pas.</summary>
    function ReadError: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadingCreatesNothing;
    /// <summary>Nach neuen Regeln gehört eine Datei nicht mehr dazu, auch wenn es Versionen von ihr gibt.</summary>
    [Test]
    procedure AcceptsFollowsTheRules;
    [Test]
    procedure AnotherInstanceSeesTheSame;
    [Test]
    procedure RevisionRisesOnlyWithChanges;
    [Test]
    procedure InstancesTakeTurns;
    [Test]
    procedure InstancesAtOnceLoseNothing;
    [Test]
    procedure BusyFolderIsAnError;
    /// <summary>Ein gelungenes Aufräumen verdeckt den Fehler der Aufzeichnung davor nicht.</summary>
    [Test]
    procedure CleanUpKeepsTheErrorOfTheRecording;
    [Test]
    procedure UnwritableFolderIsAnError;
    [Test]
    procedure ErrorIsInTheLanguageOfTheUser;
    [Test]
    procedure DamagedIndexStartsAgain;
    [Test]
    procedure DamagedIndexKeepsWhatIsInMemory;
    [Test]
    procedure DamagedIndexIsWrittenAgainWithoutAChange;
    [Test]
    procedure ReadingLeavesADamagedIndexAlone;
    /// <summary>Ein beschädigter Index wird erst wieder gelesen, wenn sich die Datei ändert (#4346).</summary>
    [Test]
    procedure DamagedIndexIsReadOnce;
    /// <summary>Was eine Marke nicht festhalten konnte, steht im Ergebnis (#4346).</summary>
    [Test]
    procedure MarkNamesMissedFiles;
    [Test]
    procedure AbsurdIndexRaisesNothing;
    [Test]
    procedure DeletedIndexStartsAgain;
    [Test]
    procedure DamagedContentIsReported;
    [Test]
    procedure DamagedContentIsStoredAgain;
    [Test]
    procedure DeletedVersionHasNoContent;
    [Test]
    procedure UnknownEntryHasNoFiles;
    [Test]
    procedure CleanUpRemovesOldEntries;
    [Test]
    procedure CleanUpKeepsMarksLonger;
    [Test]
    procedure CleanUpKeepsTheSizeLimit;
    [Test]
    procedure CleanUpRunsOncePerHour;
    [Test]
    procedure CleanUpWithoutHistoryCreatesNothing;
    [Test]
    procedure LeftoversGoOnlyWithAnOldIndex;
    [Test]
    [Category('Benchmark')]
    procedure LongHistoryStaysQuick;
    [Test]
    [Category('Benchmark')]
    procedure ManyFilesStayQuick;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Text.Hashes,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Model,
  Atlas.Tests.Benchmark,
  Atlas.Tests.LocalHistory;

const
  /// <summary>Minuten je Tag und je Stunde.</summary>
  cHour = 60;
  cDay = 24 * cHour;

type
  /// <summary>Setzt in einem eigenen Thread mehrere Marken, wie eine zweite IDE.</summary>
  TMarkingThread = class(TThread)
  public const
    /// <summary>Zahl der Marken.</summary>
    cMarks = 20;
  private
    FHistory: IAtlasLocalHistory;
    FErrors: string;
  protected
    procedure Execute; override;
  public
    /// <summary>Startet sofort.</summary>
    constructor Create(const AHistory: IAtlasLocalHistory);
    /// <summary>Alle Fehler hintereinander.</summary>
    property Errors: string read FErrors;
  end;

{ TMarkingThread }

constructor TMarkingThread.Create(const AHistory: IAtlasLocalHistory);
begin
  FHistory := AHistory;
  inherited Create(False);
end;

procedure TMarkingThread.Execute;
var
  mAt: Integer;
  mMark: TAtlasLocalHistoryMark;
begin
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.Own;
  for mAt := 1 to cMarks do
  begin
    FErrors := FErrors + FHistory.SetMark(mMark).Error;
  end;
end;

{ TAtlasLocalHistoryStoreTests }

procedure TAtlasLocalHistoryStoreTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistoryStoreTests.TearDown;
begin
  FreeAndNil(FFolder);
  TAtlasDataFile.ForgetReports;
end;

procedure TAtlasLocalHistoryStoreTests.Save(AMinute: Integer; const AText: string);
begin
  FFolder.Write('A.pas', AText, AMinute);
  FFolder.Minute := AMinute;
  Assert.AreEqual('', FFolder.Saved('A.pas').Error);
end;

function TAtlasLocalHistoryStoreTests.IndexFile: string;
begin
  Result := FFolder.StoredFiles('index.json')[0];
end;

procedure TAtlasLocalHistoryStoreTests.Limit(ADays: Integer; AMaxBytes: Int64);
var
  mRules: TAtlasLocalHistoryRules;
begin
  mRules := Default(TAtlasLocalHistoryRules);
  mRules.Days := ADays;
  mRules.MaxBytes := AMaxBytes;
  FFolder.History.UseRules(mRules);
end;

function TAtlasLocalHistoryStoreTests.ContentCount: Integer;
begin
  Result := Length(FFolder.StoredFiles('contents'));
end;

procedure TAtlasLocalHistoryStoreTests.DamageContent;
begin
  TFile.WriteAllBytes(FFolder.StoredFiles('contents')[0], TBytes.Create(1, 2, 3));
end;

function TAtlasLocalHistoryStoreTests.ReadError: string;
var
  mFile: TAtlasLocalHistoryFile;
begin
  mFile := FFolder.History.Index.Files[0];
  Result := FFolder.History.ReadContent(mFile.FileName, mFile.Versions[0]).Error;
end;

procedure TAtlasLocalHistoryStoreTests.ReadingCreatesNothing;
begin
  Assert.AreEqual(FFolder.Root, FFolder.History.Root);
  Assert.AreEqual(0, Integer(Length(FFolder.History.Index.Entries)));
  Assert.AreEqual(0, Integer(Length(FFolder.History.FilesAt(TLocalHistorySample.At(1)))));
  Assert.IsTrue(FFolder.History.SizeBytes = 0);
  Assert.AreEqual('', FFolder.History.LastError);
  Assert.IsFalse(TDirectory.Exists(FFolder.Base));
end;

procedure TAtlasLocalHistoryStoreTests.AcceptsFollowsTheRules;
var
  mRules: TAtlasLocalHistoryRules;
begin
  FFolder.Write('A.pas', 'eins', 1);
  Assert.AreEqual('', FFolder.Saved('A.pas').Error);
  Assert.IsTrue(FFolder.History.Accepts(FFolder.PathOf('A.pas')));
  Assert.IsFalse(FFolder.History.Accepts(FFolder.PathOf('__history/A.pas')));
  mRules := Default(TAtlasLocalHistoryRules);
  mRules.Exclude := TArray<string>.Create('A.*');
  mRules.OutputFolders := TArray<string>.Create(FFolder.PathOf('Bin'));
  FFolder.History.UseRules(mRules);
  Assert.IsFalse(FFolder.History.Accepts(FFolder.PathOf('A.pas')), 'Maske');
  Assert.IsFalse(FFolder.History.Accepts(FFolder.PathOf('Bin/B.pas')), 'Ausgabeordner');
  Assert.IsTrue(FFolder.History.Accepts(FFolder.PathOf('B.pas')));
end;

procedure TAtlasLocalHistoryStoreTests.AnotherInstanceSeesTheSame;
var
  mOther: IAtlasLocalHistory;
begin
  Save(1, 'eins');
  Save(2, 'zwei');
  mOther := FFolder.Another;
  Assert.AreEqual(TAtlasLocalHistoryModel.ToJson(FFolder.History.Index, FFolder.Root),
    TAtlasLocalHistoryModel.ToJson(mOther.Index, FFolder.Root));
  Assert.IsTrue(mOther.SizeBytes = FFolder.History.SizeBytes);
  Assert.AreEqual(1, mOther.Index.Entries[1].FileCount);
  Assert.AreEqual('eins',
    mOther.ReadContent(FFolder.PathOf('A.pas'), mOther.Index.Files[0].Versions[0]).Decoded.Text);
end;

procedure TAtlasLocalHistoryStoreTests.RevisionRisesOnlyWithChanges;
var
  mFirst, mSecond: Int64;
begin
  Save(1, 'eins');
  mFirst := FFolder.History.Index.Revision;
  Save(1, 'eins');
  Assert.IsTrue(mFirst = FFolder.History.Index.Revision, 'ohne Änderung');
  Save(2, 'zwei');
  mSecond := FFolder.History.Index.Revision;
  Assert.IsTrue(mSecond > mFirst, 'eigene Änderung');
  FFolder.Minute := 3;
  FFolder.Another.SetMark(Default(TAtlasLocalHistoryMark));
  Assert.IsTrue(FFolder.History.Index.Revision > mSecond, 'Änderung einer zweiten IDE');
end;

procedure TAtlasLocalHistoryStoreTests.InstancesTakeTurns;
var
  mOther: IAtlasLocalHistory;
  mMark: TAtlasLocalHistoryMark;
begin
  mOther := FFolder.Another;
  Save(1, 'eins');
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.BuildOk;
  FFolder.Minute := 2;
  Assert.AreEqual(2, mOther.SetMark(mMark).EntryId);
  Save(3, 'zwei');
  Assert.AreEqual('Saved:1(A.pas=eins) BuildOk:2(A.pas=eins) Saved:3(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryStoreTests.InstancesAtOnceLoseNothing;
const
  cWaitMs = 30000;
var
  mFirst, mSecond: TMarkingThread;
begin
  mSecond := nil;
  mFirst := TMarkingThread.Create(FFolder.Another(cWaitMs));
  try
    mSecond := TMarkingThread.Create(FFolder.Another(cWaitMs));
    mFirst.WaitFor;
    mSecond.WaitFor;
    Assert.AreEqual('', mFirst.Errors + mSecond.Errors);
  finally
    mFirst.Free;
    mSecond.Free;
  end;
  Assert.AreEqual(2 * TMarkingThread.cMarks, Integer(Length(FFolder.History.Index.Entries)));
  Assert.AreEqual(2 * TMarkingThread.cMarks + 1, FFolder.History.Index.NextId);
end;

procedure TAtlasLocalHistoryStoreTests.BusyFolderIsAnError;
var
  mLock: TStream;
  mSystemError: string;
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  Save(1, 'eins');
  Assert.IsTrue(TTextFiles.OpenExclusive(ExtractFilePath(IndexFile) + 'index.lock', True, mLock, mSystemError) =
    TTextExclusiveOpen.Opened);
  try
    mOutcome := FFolder.Mark(TAtlasLocalHistoryKind.Own);
    Assert.AreEqual(0, mOutcome.EntryId);
    Assert.AreNotEqual('', mOutcome.Error);
    Assert.AreEqual(mOutcome.Error, FFolder.History.LastError);
    Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Entries)), 'Lesen geht weiter');
  finally
    mLock.Free;
  end;
  Assert.AreEqual(2, FFolder.Mark(TAtlasLocalHistoryKind.Own).EntryId);
  Assert.AreEqual('', FFolder.History.LastError);
end;

procedure TAtlasLocalHistoryStoreTests.CleanUpKeepsTheErrorOfTheRecording;
var
  mLock: TStream;
  mSystemError, mError: string;
begin
  Save(1, 'eins');
  Assert.IsTrue(TTextFiles.OpenExclusive(ExtractFilePath(IndexFile) + 'index.lock', True, mLock, mSystemError) =
    TTextExclusiveOpen.Opened);
  try
    mError := FFolder.Mark(TAtlasLocalHistoryKind.Own).Error;
  finally
    mLock.Free;
  end;
  Assert.AreEqual('', FFolder.History.CleanUp(True).Error);
  Assert.AreNotEqual('', mError);
  Assert.AreEqual(mError, FFolder.History.LastError);
end;

procedure TAtlasLocalHistoryStoreTests.UnwritableFolderIsAnError;
var
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  // Statt des Ordners liegt dort eine Datei: Anlegen scheitert wie ohne Schreibrecht, auch für Administratoren.
  TFile.WriteAllText(FFolder.Base, 'im Weg');
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Minute := 1;
  mOutcome := FFolder.Saved('A.pas');
  Assert.AreEqual(0, mOutcome.EntryId);
  Assert.AreNotEqual('', mOutcome.Error);
  Assert.AreEqual(mOutcome.Error, FFolder.History.LastError);
  Assert.AreEqual(0, Integer(Length(FFolder.History.Index.Entries)));
  TFile.Delete(FFolder.Base);
  Assert.AreEqual(1, FFolder.Saved('A.pas').EntryId, 'gelingt, sobald es geht');
end;

procedure TAtlasLocalHistoryStoreTests.ErrorIsInTheLanguageOfTheUser;
var
  mLanguage: TAtlasLanguage;
begin
  Save(1, 'eins');
  DamageContent;
  mLanguage := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.German;
    Assert.Contains(ReadError, 'beschädigt');
    TAtlasTextLanguage.Current := TAtlasLanguage.English;
    Assert.Contains(ReadError, 'damaged');
  finally
    TAtlasTextLanguage.Current := mLanguage;
  end;
end;

procedure TAtlasLocalHistoryStoreTests.DamagedIndexStartsAgain;
var
  mOther: IAtlasLocalHistory;
  mIndex: string;
  mMark: TAtlasLocalHistoryMark;
begin
  Save(1, 'eins');
  mIndex := IndexFile;
  TFile.WriteAllText(mIndex, '{"entries":[{"id":1,"ti');
  mOther := FFolder.Another;
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.Own;
  Assert.AreEqual(1, mOther.SetMark(mMark).EntryId);
  Assert.AreEqual(1, Integer(Length(mOther.Index.Entries)));
  Assert.IsTrue(TFile.Exists(mIndex + TAtlasDataFile.cDefectExtension), 'beiseitegelegt');
  Assert.AreEqual(1, ContentCount, 'Inhalte bleiben');
end;

procedure TAtlasLocalHistoryStoreTests.DamagedIndexKeepsWhatIsInMemory;
begin
  Save(1, 'eins');
  TFile.WriteAllText(IndexFile, 'kaputt');
  Save(2, 'zwei');
  Assert.AreEqual('Saved:1(A.pas=eins) Saved:2(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryStoreTests.DamagedIndexIsWrittenAgainWithoutAChange;
begin
  Save(1, 'eins');
  TFile.WriteAllText(IndexFile, 'kaputt');
  Assert.AreEqual(0, FFolder.Saved('A.pas').EntryId, 'nichts Neues');
  Assert.AreEqual('Saved:1(A.pas=eins)', FFolder.Entries);
  Assert.AreEqual(1, Integer(Length(FFolder.Another.Index.Entries)), 'auch auf der Platte');
end;

procedure TAtlasLocalHistoryStoreTests.ReadingLeavesADamagedIndexAlone;
begin
  Save(1, 'eins');
  TFile.WriteAllText(IndexFile, 'kaputt');
  Assert.AreEqual(0, Integer(Length(FFolder.Another.Index.Entries)));
  Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Entries)), 'der letzte gelesene Stand');
  Assert.AreEqual('kaputt', TFile.ReadAllText(IndexFile));
end;

procedure TAtlasLocalHistoryStoreTests.DamagedIndexIsReadOnce;
var
  mGood: TBytes;
  mTime: TDateTime;
  mOther: IAtlasLocalHistory;
begin
  Save(1, 'eins');
  mGood := TFile.ReadAllBytes(IndexFile);
  mTime := TFile.GetLastWriteTime(IndexFile);
  TFile.WriteAllText(IndexFile, StringOfChar('x', Length(mGood)), TEncoding.ASCII);
  TFile.SetLastWriteTime(IndexFile, mTime);
  mOther := FFolder.Another;
  Assert.AreEqual(0, Integer(Length(mOther.Index.Entries)), 'beschädigt');
  TFile.WriteAllBytes(IndexFile, mGood);
  TFile.SetLastWriteTime(IndexFile, mTime);
  Assert.AreEqual(0, Integer(Length(mOther.Index.Entries)), 'nach dem Stempel dieselbe Datei');
  TFile.SetLastWriteTime(IndexFile, mTime + 1 / MinsPerDay);
  Assert.AreEqual(1, Integer(Length(mOther.Index.Entries)), 'geändert');
end;

procedure TAtlasLocalHistoryStoreTests.MarkNamesMissedFiles;
var
  mMark: TAtlasLocalHistoryMark;
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  Save(1, 'eins');
  FFolder.WriteBytes('A.pas', TBytes.Create(Ord('a'), 0, Ord('b')), 2);
  FFolder.Minute := 3;
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.Own;
  mOutcome := FFolder.History.SetMark(mMark);
  Assert.AreEqual('', mOutcome.Error);
  Assert.AreEqual(FFolder.PathOf('A.pas'), string.Join('|', mOutcome.Missed));
  FFolder.Write('A.pas', 'zwei', 4);
  FFolder.Minute := 5;
  Assert.AreEqual(0, Integer(Length(FFolder.History.SetMark(mMark).Missed)), 'wieder Text');
end;

procedure TAtlasLocalHistoryStoreTests.AbsurdIndexRaisesNothing;
const
  cHuge = '9999999999999999999999';
  cAbsurd = '{"started":-' + cHuge + ',"nextId":' + cHuge + ',"entries":[{"id":' + cHuge + ',"time":1e300,' +
    '"kind":"own"},{"id":2147483647,"time":9223372036854775807,"kind":"saved","since":-5},7,null],' +
    '"files":[{"name":"..","versions":[{"from":9223372036854775807,"hash":"../x","size":-1,"packed":' + cHuge +
    '}]},{"name":3},{}]}';
var
  mFile: TAtlasLocalHistoryFile;
begin
  Save(1, 'eins');
  TFile.WriteAllText(IndexFile, cAbsurd);
  for mFile in FFolder.Another.Index.Files do
  begin
    Assert.AreNotEqual('', FFolder.History.ReadContent(mFile.FileName, mFile.Versions[0]).Error);
  end;
  FFolder.Entries;
  FFolder.Minute := 2;
  FFolder.Mark(TAtlasLocalHistoryKind.Own);
  FFolder.History.CleanUp(True);
  FFolder.Entries;
end;

procedure TAtlasLocalHistoryStoreTests.DeletedIndexStartsAgain;
begin
  Save(1, 'eins');
  TFile.Delete(IndexFile);
  Assert.AreEqual(0, Integer(Length(FFolder.History.Index.Entries)));
  Save(2, 'zwei');
  Assert.AreEqual('Saved:2(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryStoreTests.DamagedContentIsReported;
var
  mContent: TAtlasLocalHistoryContent;
begin
  Save(1, 'eins');
  Assert.AreEqual('', ReadError);
  DamageContent;
  mContent := FFolder.History.ReadContent(FFolder.PathOf('A.pas'), FFolder.History.Index.Files[0].Versions[0]);
  Assert.AreNotEqual('', mContent.Error);
  Assert.AreEqual(0, Integer(Length(mContent.Bytes)));
  Assert.AreEqual('', mContent.Decoded.Text);
  TFile.Delete(FFolder.StoredFiles('contents')[0]);
  Assert.AreNotEqual('', ReadError, 'fehlt');
end;

procedure TAtlasLocalHistoryStoreTests.DamagedContentIsStoredAgain;
begin
  Save(1, 'eins');
  DamageContent;
  FFolder.Write('B.pas', 'eins', 2);
  FFolder.Minute := 2;
  FFolder.Saved('B.pas');
  Assert.AreEqual('Saved:1(A.pas=eins) Saved:2(B.pas=eins)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryStoreTests.DeletedVersionHasNoContent;
var
  mVersion: TAtlasLocalHistoryVersion;
begin
  mVersion := Default(TAtlasLocalHistoryVersion);
  mVersion.Deleted := True;
  Assert.AreNotEqual('', FFolder.History.ReadContent(FFolder.PathOf('A.pas'), mVersion).Error);
end;

procedure TAtlasLocalHistoryStoreTests.UnknownEntryHasNoFiles;
begin
  Save(1, 'eins');
  Assert.AreEqual(0, Integer(Length(FFolder.History.FilesOf(99))));
end;

procedure TAtlasLocalHistoryStoreTests.CleanUpRemovesOldEntries;
begin
  Save(1, 'eins');
  Save(cHour, 'zwei');
  Save(8 * cDay, 'drei');
  Limit(7, 0);
  Assert.AreEqual('', FFolder.History.CleanUp(True).Error);
  // „zwei“ ist erst seit heute ersetzt.
  Assert.AreEqual(Format('Saved:%d(A.pas=zwei) Saved:%d(A.pas=drei)', [cHour, 8 * cDay]), FFolder.Entries);
  Assert.AreEqual(2, ContentCount);
  Assert.AreEqual(2, Integer(Length(FFolder.Another.Index.Entries)), 'steht auf der Platte');
end;

procedure TAtlasLocalHistoryStoreTests.CleanUpKeepsMarksLonger;
begin
  Save(1, 'eins');
  FFolder.Minute := 2;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Save(20 * cDay, 'zwei');
  Limit(7, 0);
  FFolder.History.CleanUp(True);
  Assert.AreEqual(Format('BuildOk:2(A.pas=eins) Saved:%d(A.pas=zwei)', [20 * cDay]), FFolder.Entries);
  FFolder.Minute := 29 * cDay;
  FFolder.History.CleanUp(True);
  Assert.AreEqual('', FFolder.Entries);
  Assert.AreEqual('A.pas=zwei', FFolder.At(29 * cDay), 'die jüngste Version bleibt');
  Assert.AreEqual(1, ContentCount);
end;

procedure TAtlasLocalHistoryStoreTests.CleanUpKeepsTheSizeLimit;
var
  mOne: Int64;
begin
  Save(1, 'eins');
  mOne := FFolder.History.SizeBytes;
  Assert.IsTrue(mOne = TFile.GetSize(FFolder.StoredFiles('contents')[0]));
  Save(2, 'zwei');
  Save(3, 'drei');
  Limit(0, 2 * mOne);
  FFolder.History.CleanUp(True);
  Assert.IsTrue(FFolder.History.SizeBytes <= 2 * mOne);
  Assert.AreEqual('Saved:2(A.pas=zwei) Saved:3(A.pas=drei)', FFolder.Entries);
  Assert.AreEqual(2, ContentCount);
end;

procedure TAtlasLocalHistoryStoreTests.CleanUpRunsOncePerHour;
begin
  Save(1, 'eins');
  Limit(7, 0);
  FFolder.Minute := 2;
  FFolder.History.CleanUp(False);
  // Der erste Aufruf räumt immer auf, der zweite erst nach einer Stunde wieder.
  Limit(0, 1);
  Save(3, 'zwei');
  FFolder.Minute := cHour;
  FFolder.History.CleanUp(False);
  Assert.AreEqual(2, Integer(Length(FFolder.History.Index.Entries)));
  FFolder.Minute := cHour + 3;
  FFolder.History.CleanUp(False);
  Assert.AreEqual('Saved:3(A.pas=zwei)', FFolder.Entries);
end;

procedure TAtlasLocalHistoryStoreTests.CleanUpWithoutHistoryCreatesNothing;
begin
  Limit(7, 1);
  Assert.AreEqual('', FFolder.History.CleanUp(True).Error);
  Assert.IsFalse(TDirectory.Exists(FFolder.Base));
end;

procedure TAtlasLocalHistoryStoreTests.LeftoversGoOnlyWithAnOldIndex;
var
  mIndex: string;
begin
  Save(1, 'eins');
  mIndex := IndexFile;
  TFile.WriteAllText(mIndex, 'kaputt');
  // Eine frisch gestartete IDE kennt den alten Index nicht mehr.
  FFolder.Minute := 2;
  FFolder.Another.SetMark(Default(TAtlasLocalHistoryMark));
  FFolder.Minute := 20 * cDay;
  FFolder.History.CleanUp(True);
  Assert.AreEqual(1, ContentCount, 'noch zu retten');
  FFolder.Minute := 31 * cDay;
  FFolder.History.CleanUp(True);
  Assert.AreEqual(0, ContentCount);
  Assert.IsFalse(TFile.Exists(mIndex + TAtlasDataFile.cDefectExtension));
end;

procedure TAtlasLocalHistoryStoreTests.LongHistoryStaysQuick;
const
  cEntries = 5000;
  cFiles = 250;
  cBudgetMs = 1500;
  cRuns = 5;
var
  mIndex: TAtlasLocalHistoryIndex;
  mVersion: TAtlasLocalHistoryVersion;
  mAt: Integer;
  mResult: TTestBenchmark;
begin
  FFolder.Mark(TAtlasLocalHistoryKind.Own);
  mIndex := TAtlasLocalHistoryModel.NewIndex(TLocalHistorySample.At(0));
  mVersion := Default(TAtlasLocalHistoryVersion);
  mVersion.PackedSize := TLocalHistorySample.cPacked;
  for mAt := 0 to cFiles - 1 do
  begin
    TAtlasLocalHistoryModel.AddFile(mIndex, FFolder.PathOf(Format('U%d.pas', [mAt])));
  end;
  for mAt := 1 to cEntries do
  begin
    mVersion.ValidFrom := TLocalHistorySample.At(mAt);
    mVersion.SeenUtc := mVersion.ValidFrom;
    mVersion.Hash := TTextHashes.Sha256(TEncoding.UTF8.GetBytes(IntToStr(mAt)));
    TAtlasLocalHistoryModel.AddVersion(mIndex, mAt mod cFiles, mVersion);
    TAtlasLocalHistoryModel.AddEntry(mIndex, TAtlasLocalHistoryKind.Saved, '', mVersion.ValidFrom);
  end;
  TFile.WriteAllText(IndexFile, TAtlasLocalHistoryModel.ToJson(mIndex, FFolder.Root));
  // Alles, was beim Speichern, beim Build und beim Blick in das Fenster geschieht, und das größte Aufräumen.
  FFolder.Minute := cEntries + 1;
  mResult := TTestBenchmark.Measure(cBudgetMs, cRuns,
    procedure
    begin
      FFolder.Minute := FFolder.Minute + 1;
      FFolder.Write('Neu.pas', FloatToStr(FFolder.Minute), FFolder.Minute);
      FFolder.Saved('Neu.pas');
      FFolder.Minute := FFolder.Minute + 1;
      FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
      FFolder.History.FilesOf(FFolder.History.Index.NextId - 1);
      FFolder.Another.Index;
    end);
  Assert.IsTrue(mResult.Within(cBudgetMs), mResult.Describe('Speichern, Marke, Lesen', cBudgetMs));
  Assert.IsTrue(Length(FFolder.History.Index.Entries) > cEntries);
  Limit(0, cEntries div 2 * TLocalHistorySample.cPacked);
  mResult := TTestBenchmark.Measure(cBudgetMs, 1,
    procedure
    begin
      FFolder.History.CleanUp(True);
    end);
  Assert.IsTrue(mResult.Within(cBudgetMs), mResult.Describe('Aufräumen', cBudgetMs));
  Assert.IsTrue(Length(FFolder.History.Index.Entries) < cEntries);
end;

procedure TAtlasLocalHistoryStoreTests.ManyFilesStayQuick;
const
  cFiles = 3000;
  cSaveBudgetMs = 5000;
  cMarkBudgetMs = 1000;
  cRuns = 5;
var
  mFiles: TArray<string>;
  mAt: Integer;
  mResult: TTestBenchmark;
begin
  mFiles := nil;
  SetLength(mFiles, cFiles);
  for mAt := 0 to High(mFiles) do
  begin
    // Überall derselbe Inhalt: Gemessen wird das Vergleichen, nicht das Ablegen.
    FFolder.Write(Format('Src/U%d.pas', [mAt]), 'unit U;', 1);
    mFiles[mAt] := FFolder.PathOf(Format('Src/U%d.pas', [mAt]));
  end;
  FFolder.Minute := 1;
  mResult := TTestBenchmark.Measure(cSaveBudgetMs, 1,
    procedure
    begin
      FFolder.History.RecordSaved(mFiles);
    end);
  Assert.IsTrue(mResult.Within(cSaveBudgetMs), mResult.Describe('Alle Dateien gespeichert', cSaveBudgetMs));
  Assert.AreEqual(cFiles, FFolder.History.Index.Entries[0].FileCount);
  mResult := TTestBenchmark.Measure(cMarkBudgetMs, cRuns,
    procedure
    begin
      FFolder.Minute := FFolder.Minute + 1;
      FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
    end);
  Assert.IsTrue(mResult.Within(cMarkBudgetMs), mResult.Describe('Marke ohne Änderung', cMarkBudgetMs));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryStoreTests);

end.
