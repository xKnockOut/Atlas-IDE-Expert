unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Reader.Tests;

// Lesen für das Fenster „Atlas-Lokaler Verlauf“ (#4005): Stände, Dateien und Unterschiede kommen nacheinander aus dem
// Hintergrund, veraltete Antworten verfallen, Gemessenes bleibt. Ablage und Rechnung sind echt, der Hintergrund läuft
// auf Zuruf.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Reader,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View,
  Atlas.Tests.LocalHistoryAccess,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryReaderTests = class
  private
    FLanguage: TAtlasLanguage;
    FFolder: TLocalHistoryFolder;
    FOther: TLocalHistoryFolder;
    /// <summary>Hält FDouble am Leben.</summary>
    FAccess: IAtlasLocalHistoryAccess;
    FDouble: TLocalHistoryAccessDouble;
    FReader: IAtlasLocalHistoryReader;
    FBuffers: TArray<TAtlasLocalHistoryBuffer>;
    FChanges: Integer;
    /// <summary>Dienste für den Leser.</summary>
    function Services: TAtlasLocalHistoryWindowServices;
    /// <summary>Speichert AName zur Minute AMinute mit dem Text AText; liefert die Kennung des Stands.</summary>
    function Save(const AName, AText: string; AMinute: Integer): Integer;
    /// <summary>Kennungen der gezeigten Stände, mit Komma getrennt.</summary>
    function Entries: string;
    /// <summary>Gezeigte Dateien als „Name=Änderung“.</summary>
    function Files: string;
    /// <summary>Zeigt das Fenster und wartet, bis alles gelesen ist.</summary>
    procedure Open;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowingReadsEverything;
    [Test]
    procedure HiddenWindowReadsNothing;
    [Test]
    procedure FilesComeBeforeTheirNumbers;
    [Test]
    procedure WithoutHistoryThePhaseSaysWhy;
    [Test]
    procedure SwitchingOffForgetsTheEntries;
    [Test]
    procedure NewestEntryIsFollowed;
    [Test]
    procedure ChosenEntryStays;
    [Test]
    procedure RemovedEntryGivesWay;
    [Test]
    procedure OutdatedFilesAreDropped;
    [Test]
    procedure QueryFilters;
    [Test]
    procedure QuerySelectsTheFirstShown;
    [Test]
    procedure MeasuredFilesAreRemembered;
    [Test]
    procedure ChangedFileIsMeasuredAgain;
    /// <summary>Zwischen Liste und Messen geschrieben: Die Zahl gilt dem neuen Inhalt, und das Messen endet.
    /// </summary>
    [Test]
    procedure FileWrittenBeforeMeasuringEnds;
    [Test]
    procedure UnsavedBufferCounts;
    [Test]
    procedure OtherFolderReplacesEverything;
    [Test]
    procedure ErrorOfTheHistoryIsShown;
    [Test]
    procedure ExceptionBecomesAReadError;
    [Test]
    procedure MessageStaysUntilTheNextChoice;
    [Test]
    procedure ClosedReaderIsSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Plan;

type
  /// <summary>Ablage, deren Index sich nicht lesen lässt.</summary>
  TBrokenHistory = class(TInterfacedObject, IAtlasLocalHistory)
  private
    function Root: string;
    procedure UseRules(const ARules: TAtlasLocalHistoryRules);
    function RecordOpened(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    function Accepts(const AFileName: string): Boolean;
    function SecureBaseline(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    function RecordSaved(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    function SetMark(const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryOutcome;
    function Index: TAtlasLocalHistoryIndex;
    function FilesAt(const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
    function FilesOf(AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
    function ReadContent(const AFileName: string;
      const AVersion: TAtlasLocalHistoryVersion): TAtlasLocalHistoryContent;
    function CleanUp(AForced: Boolean): TAtlasLocalHistoryOutcome;
    function SizeBytes: Int64;
    function LastError: string;
  end;

{ TBrokenHistory }

function TBrokenHistory.Root: string;
begin
  Result := 'C:\Kaputt';
end;

function TBrokenHistory.Accepts(const AFileName: string): Boolean;
begin
  raise ENotSupportedException.Create('Accepts');
end;

procedure TBrokenHistory.UseRules(const ARules: TAtlasLocalHistoryRules);
begin
  raise ENotSupportedException.Create('UseRules');
end;

function TBrokenHistory.RecordOpened(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
end;

function TBrokenHistory.SecureBaseline(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
end;

function TBrokenHistory.RecordSaved(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
end;

function TBrokenHistory.SetMark(const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryOutcome;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
end;

function TBrokenHistory.Index: TAtlasLocalHistoryIndex;
begin
  raise EInOutError.Create('Laufwerk weg');
end;

function TBrokenHistory.FilesAt(const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
begin
  Result := nil;
end;

function TBrokenHistory.FilesOf(AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
begin
  Result := nil;
end;

function TBrokenHistory.ReadContent(const AFileName: string;
  const AVersion: TAtlasLocalHistoryVersion): TAtlasLocalHistoryContent;
begin
  Result := Default(TAtlasLocalHistoryContent);
end;

function TBrokenHistory.CleanUp(AForced: Boolean): TAtlasLocalHistoryOutcome;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
end;

function TBrokenHistory.SizeBytes: Int64;
begin
  Result := 0;
end;

function TBrokenHistory.LastError: string;
begin
  Result := '';
end;

{ TAtlasLocalHistoryReaderTests }

procedure TAtlasLocalHistoryReaderTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TLocalHistoryFolder.Create;
  FOther := TLocalHistoryFolder.Create;
  FDouble := TLocalHistoryAccessDouble.Create(FFolder.History);
  FAccess := FDouble;
  FChanges := 0;
  FReader := TAtlasLocalHistoryReader.Create(Services,
    procedure
    begin
      Inc(FChanges);
    end);
end;

procedure TAtlasLocalHistoryReaderTests.TearDown;
begin
  FReader.Close;
  FReader := nil;
  FAccess := nil;
  FDouble := nil;
  FBuffers := nil;
  FreeAndNil(FOther);
  FreeAndNil(FFolder);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasLocalHistoryReaderTests.Services: TAtlasLocalHistoryWindowServices;
begin
  Result := Default(TAtlasLocalHistoryWindowServices);
  Result.Access := FAccess;
  Result.Plan := TAtlasLocalHistoryPlanProvider.Create;
  Result.UtcNow :=
    function: TDateTime
    begin
      Result := Now;
    end;
  Result.Buffers :=
    function(const ARoot: string; AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>
    begin
      Assert.AreEqual(FAccess.Root, ARoot);
      Assert.IsTrue(AOnlyUnsaved, 'die Liste braucht nur ungespeicherte Puffer');
      Result := FBuffers;
    end;
end;

function TAtlasLocalHistoryReaderTests.Save(const AName, AText: string; AMinute: Integer): Integer;
begin
  FFolder.Write(AName, AText, AMinute);
  FFolder.Minute := AMinute;
  Result := FFolder.Saved(AName).EntryId;
end;

function TAtlasLocalHistoryReaderTests.Entries: string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := '';
  for mEntry in FReader.View.Entries do
  begin
    Result := Result + ',' + mEntry.Id.ToString;
  end;
  Result := Result.Substring(1);
end;

function TAtlasLocalHistoryReaderTests.Files: string;
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  Result := '';
  for mRow in FReader.View.Files do
  begin
    Result := Result + ',' + mRow.Relative + '=' + TAtlasLocalHistoryCells.Change(mRow);
  end;
  Result := Result.Substring(1);
end;

procedure TAtlasLocalHistoryReaderTests.Open;
begin
  FReader.SetVisible(True);
  FDouble.Drain;
end;

procedure TAtlasLocalHistoryReaderTests.ShowingReadsEverything;
begin
  Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Loading, FReader.View.Phase);
  FReader.SetVisible(True);
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Loading, FReader.View.Phase);
  FDouble.Drain;
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Ready, FReader.View.Phase);
  Assert.AreEqual('2,1', Entries);
  Assert.AreEqual(2, FReader.View.Selected);
  Assert.AreEqual(2, FReader.View.FilesOf);
  Assert.AreEqual('A.pas=unverändert', Files);
  Assert.AreEqual(2, FReader.View.Totals.Stands);
  Assert.IsTrue(FReader.View.Totals.Bytes > 0);
  Assert.AreEqual(FFolder.Root, FReader.View.Root);
  Assert.IsTrue(FChanges > 0);
end;

procedure TAtlasLocalHistoryReaderTests.HiddenWindowReadsNothing;
begin
  Save('A.pas', 'eins', 1);
  FDouble.Notify;
  Assert.AreEqual(0, FDouble.Runs);
  Open;
  Assert.AreEqual('1', Entries);
  FReader.SetVisible(False);
  Save('A.pas', 'zwei', 2);
  FDouble.Notify;
  FDouble.Drain;
  Assert.AreEqual('1', Entries, 'versteckt: später');
  Open;
  Assert.AreEqual('2,1', Entries);
end;

procedure TAtlasLocalHistoryReaderTests.FilesComeBeforeTheirNumbers;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Open;
  FReader.Select(mFirst);
  Assert.IsTrue(FReader.View.FilesOf <> mFirst, 'Dateien fehlen noch');
  Assert.IsTrue(FDouble.Step);
  Assert.AreEqual('A.pas=…', Files);
  Assert.IsTrue(FDouble.Step);
  Assert.AreEqual('A.pas=+1 −1', Files);
  Assert.IsFalse(FDouble.Step);
end;

procedure TAtlasLocalHistoryReaderTests.WithoutHistoryThePhaseSaysWhy;
begin
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.NoFolder);
  Open;
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.NoFolder, FReader.View.Phase);
  Assert.AreEqual('', FReader.View.Root);
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.Off);
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Off, FReader.View.Phase);
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.Ready);
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Loading, FReader.View.Phase);
end;

procedure TAtlasLocalHistoryReaderTests.SwitchingOffForgetsTheEntries;
begin
  Save('A.pas', 'eins', 1);
  Open;
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.Off);
  Assert.AreEqual('', Entries);
  Assert.AreEqual('', Files);
  Assert.AreEqual(0, FReader.View.Totals.Stands);
end;

procedure TAtlasLocalHistoryReaderTests.NewestEntryIsFollowed;
begin
  Save('A.pas', 'eins', 1);
  Open;
  Save('B.pas', 'eins', 2);
  FDouble.Notify;
  FDouble.Drain;
  Assert.AreEqual(2, FReader.View.Selected);
  Assert.AreEqual('B.pas=unverändert', Files);
end;

procedure TAtlasLocalHistoryReaderTests.ChosenEntryStays;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Open;
  FReader.Select(mFirst);
  FDouble.Drain;
  Save('B.pas', 'eins', 3);
  FDouble.Notify;
  Assert.AreEqual('A.pas=+1 −1', Files, 'bis zur neuen Antwort bleibt die alte stehen');
  FDouble.Drain;
  Assert.AreEqual(mFirst, FReader.View.Selected);
  Assert.AreEqual('A.pas=+1 −1,B.pas=neu', Files);
end;

procedure TAtlasLocalHistoryReaderTests.RemovedEntryGivesWay;
var
  mFirst: Integer;
  mRules: TAtlasLocalHistoryRules;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Open;
  FReader.Select(mFirst);
  FDouble.Drain;
  mRules := Default(TAtlasLocalHistoryRules);
  mRules.Days := 1;
  FFolder.History.UseRules(mRules);
  Save('A.pas', 'drei', 3 * MinsPerDay);
  FFolder.History.CleanUp(True);
  FDouble.Notify;
  FDouble.Drain;
  Assert.AreEqual(FReader.View.Entries[0].Id, FReader.View.Selected);
  Assert.AreNotEqual(mFirst, FReader.View.Selected);
end;

procedure TAtlasLocalHistoryReaderTests.OutdatedFilesAreDropped;
var
  mFirst, mSecond: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  mSecond := Save('B.pas', 'eins', 2);
  Save('C.pas', 'eins', 3);
  Open;
  FReader.Select(mFirst);
  FReader.Select(mSecond);
  Assert.IsTrue(FDouble.Step);
  Assert.IsTrue(FReader.View.FilesOf <> mFirst, 'die Antwort zum ersten zählt nicht mehr');
  FDouble.Drain;
  Assert.AreEqual(mSecond, FReader.View.FilesOf);
  Assert.AreEqual('B.pas=unverändert,C.pas=neu', Files);
end;

procedure TAtlasLocalHistoryReaderTests.QueryFilters;
var
  mQuery: TAtlasLocalHistoryQuery;
begin
  Save('A.pas', 'eins', 1);
  FFolder.Minute := 2;
  FFolder.Mark(TAtlasLocalHistoryKind.BuildOk);
  Save('B.pas', 'eins', 3);
  Open;
  mQuery.Show := TAtlasLocalHistoryShow.Marks;
  mQuery.Search := '';
  FReader.SetQuery(mQuery);
  Assert.AreEqual('2', Entries);
  Assert.AreEqual(3, FReader.View.Totals.Stands, 'die Statuszeile zählt alle');
  mQuery.Show := TAtlasLocalHistoryShow.All;
  mQuery.Search := 'build ok';
  FReader.SetQuery(mQuery);
  Assert.AreEqual('2', Entries, 'die Suche nimmt den gezeigten Text');
  mQuery.Search := 'B.pas';
  FReader.SetQuery(mQuery);
  Assert.AreEqual('3', Entries);
end;

procedure TAtlasLocalHistoryReaderTests.QuerySelectsTheFirstShown;
var
  mQuery: TAtlasLocalHistoryQuery;
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('B.pas', 'eins', 2);
  Open;
  mQuery := Default(TAtlasLocalHistoryQuery);
  mQuery.Search := 'A.pas';
  FReader.SetQuery(mQuery);
  FDouble.Drain;
  Assert.AreEqual(mFirst, FReader.View.Selected);
  Assert.AreEqual('A.pas=unverändert,B.pas=neu', Files);
  mQuery.Search := 'gibt es nicht';
  FReader.SetQuery(mQuery);
  FDouble.Drain;
  Assert.AreEqual(0, FReader.View.Selected);
  Assert.AreEqual('', Files);
  FReader.SetQuery(Default(TAtlasLocalHistoryQuery));
  FDouble.Drain;
  Assert.AreEqual(2, FReader.View.Selected);
end;

procedure TAtlasLocalHistoryReaderTests.MeasuredFilesAreRemembered;
var
  mRuns: Integer;
begin
  Save('A.pas', 'eins', 1);
  FFolder.Write('A.pas', 'zwei', 2);
  Open;
  Assert.AreEqual('A.pas=+1 −1', Files);
  mRuns := FDouble.Runs;
  FReader.Refresh;
  Assert.IsTrue(FDouble.Step);
  Assert.IsTrue(FDouble.Step);
  Assert.AreEqual('A.pas=+1 −1', Files);
  Assert.IsFalse(FDouble.Step, 'nichts mehr zu messen');
  Assert.AreEqual(mRuns + 2, FDouble.Runs);
end;

procedure TAtlasLocalHistoryReaderTests.ChangedFileIsMeasuredAgain;
begin
  Save('A.pas', 'eins', 1);
  FFolder.Write('A.pas', 'zwei', 2);
  Open;
  FFolder.Write('A.pas', 'eins'#10'zwei', 3);
  FReader.Refresh;
  FDouble.Drain;
  Assert.AreEqual('A.pas=+1', Files);
end;

procedure TAtlasLocalHistoryReaderTests.FileWrittenBeforeMeasuringEnds;
begin
  Save('A.pas', 'eins', 1);
  FReader.SetVisible(True);
  Assert.IsTrue(FDouble.Step, 'Index');
  Assert.IsTrue(FDouble.Step, 'Dateien');
  FFolder.Write('A.pas', 'eins'#10'zwei', 2);
  Assert.IsTrue(FDouble.Step, 'Messen');
  Assert.AreEqual('A.pas=+1', Files);
  Assert.IsFalse(FDouble.Step);
end;

procedure TAtlasLocalHistoryReaderTests.UnsavedBufferCounts;
begin
  Save('A.pas', 'eins', 1);
  SetLength(FBuffers, 1);
  FBuffers[0].FileName := FFolder.PathOf('A.pas');
  FBuffers[0].Text := 'eins'#13#10'zwei'#13#10'drei';
  Open;
  Assert.AreEqual('A.pas=+2', Files);
end;

procedure TAtlasLocalHistoryReaderTests.OtherFolderReplacesEverything;
begin
  Save('A.pas', 'eins', 1);
  FOther.Write('Z.pas', 'z', 1);
  FOther.Minute := 1;
  FOther.Saved('Z.pas');
  FReader.SetVisible(True);
  // Der Auftrag des alten Ordners fällt weg, seine Antwort kommt nie.
  FDouble.Switch(FOther.History, TAtlasLocalHistoryAvailability.Ready);
  FDouble.Drain;
  Assert.AreEqual(FOther.Root, FReader.View.Root);
  Assert.AreEqual('Z.pas=unverändert', Files);
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.Ready);
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Loading, FReader.View.Phase);
  Assert.AreEqual('', Files);
  FDouble.Drain;
  Assert.AreEqual('A.pas=unverändert', Files);
end;

procedure TAtlasLocalHistoryReaderTests.ErrorOfTheHistoryIsShown;
begin
  // Statt des Ordners der Ablage steht eine Datei da: Nichts lässt sich anlegen.
  TFile.WriteAllText(FFolder.Base, 'x');
  Save('A.pas', 'eins', 1);
  Assert.AreNotEqual('', FFolder.History.LastError);
  Open;
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Ready, FReader.View.Phase);
  Assert.AreEqual(FFolder.History.LastError, FReader.View.LastError);
end;

procedure TAtlasLocalHistoryReaderTests.ExceptionBecomesAReadError;
var
  mBroken: IAtlasLocalHistory;
begin
  mBroken := TBrokenHistory.Create;
  FDouble.Switch(mBroken, TAtlasLocalHistoryAvailability.Ready);
  Open;
  Assert.AreEqual<TAtlasLocalHistoryPhase>(TAtlasLocalHistoryPhase.Ready, FReader.View.Phase);
  Assert.AreEqual('Laufwerk weg', FReader.View.ReadError);
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.Ready);
  FDouble.Drain;
  Assert.AreEqual('', FReader.View.ReadError);
end;

procedure TAtlasLocalHistoryReaderTests.MessageStaysUntilTheNextChoice;
begin
  Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Open;
  FReader.ShowMessage('fertig', False);
  FDouble.Notify;
  FDouble.Drain;
  Assert.AreEqual('fertig', FReader.View.Message);
  FReader.Select(1);
  Assert.AreEqual('', FReader.View.Message);
  FReader.ShowMessage('Fehler', True);
  Assert.IsTrue(FReader.View.MessageIsBad);
  FReader.SetBusy(True);
  Assert.IsTrue(FReader.View.Busy);
end;

procedure TAtlasLocalHistoryReaderTests.ClosedReaderIsSilent;
begin
  Save('A.pas', 'eins', 1);
  FReader.SetVisible(True);
  FReader.Close;
  FChanges := 0;
  Assert.IsFalse(FDouble.Heard);
  FDouble.Drain;
  Assert.AreEqual(0, FChanges);
  Assert.AreEqual('', Entries);
  FReader.Refresh;
  Assert.IsFalse(FDouble.Step);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryReaderTests);

end.
