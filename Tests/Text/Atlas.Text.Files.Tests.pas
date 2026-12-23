unit Atlas.Text.Files.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextFilesTests = class
  private
    FDir: string;
    function PathOf(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DeleteQuietlyRemovesFile;
    [Test]
    procedure DeleteQuietlyIgnoresMissingFile;
    [Test]
    procedure DeleteFolderRemovesContent;
    [Test]
    procedure DeleteFolderIgnoresMissingFolder;
    /// <summary>Eine Verknüpfung im Ordner verschwindet, ihr Ziel bleibt mit Inhalt.</summary>
    [Test]
    procedure DeleteFolderKeepsTheTargetOfALink;
    /// <summary>Ist der übergebene Ordner selbst eine Verknüpfung, verschwindet nur sie.</summary>
    [Test]
    procedure DeleteFolderOnALinkRemovesOnlyTheLink;
    [Test]
    procedure LastWriteUtcOfFileAndFolder;
    [Test]
    procedure OpenExclusiveCreatesAndReopens;
    [Test]
    procedure OpenExclusiveWithoutCreateReportsMissing;
    [Test]
    procedure OpenExclusiveHeldByOtherIsLocked;
    [Test]
    procedure OpenExclusiveWaitsOnlyWhileLocked;
    [Test]
    procedure OpenExclusiveFolderFailsAtOnce;
    [Test]
    procedure OpenExclusiveMissingFolderFails;
    [Test]
    procedure IsFileErrorOnlyForFileSystem;
    [Test]
    procedure ReadQuietlyGivesEmptyWithoutFile;
    /// <summary>Ohne Verknüpfung die Datei selbst; mit Verknüpfungen (auch relativ und hintereinander) das Ziel
    /// als voller Pfad.</summary>
    [Test]
    procedure FinalTargetFollowsSymlinks;
    /// <summary>Überschreibt und kürzt; fehlt die Datei, EFOpenError ohne AStarted.</summary>
    [Test]
    procedure WriteInPlaceOverwritesAndTruncates;
    /// <summary>Alte Reste mit einer der Endungen verschwinden; frische Reste, andere Dateien und Unterordner
    /// bleiben.</summary>
    [Test]
    procedure DeleteLeftoversRemovesOnlyOldOnes;
    /// <summary>Ohne Ordner oder ohne Endungen geschieht nichts.</summary>
    [Test]
    procedure DeleteLeftoversWithoutFolderOrExtensions;
    /// <summary>Räumt den Ordner der geschriebenen Datei beim ersten Mal auf, gleich danach nicht noch einmal.
    /// </summary>
    [Test]
    procedure TidyLeftoversOncePerFolder;
    /// <summary>Nach einer Stunde (an der Zeit der geschriebenen Datei gemessen) ist der Ordner wieder fällig.
    /// </summary>
    [Test]
    procedure TidyLeftoversAgainAfterAnHour;
    /// <summary>Die Nachbardatei trägt danach die Endung RecoverExtension; das Aufräumen mit den Endungen der
    /// Schreiber lässt sie auch nach Stunden liegen.</summary>
    [Test]
    procedure KeepRecoverCopyIsNotTidied;
    /// <summary>Ersetzbares Ziel: Ersetzer ruft; gelingt es, ist die Nachbardatei fort und das Ziel neu; gelingt es
    /// nicht, bleibt das Ziel und die Nachbardatei verschwindet.</summary>
    [Test]
    procedure WriteReplacingReplaces;
    /// <summary>Verknüpftes Ziel: an Ort und Stelle geschrieben, kein Ersetzer, keine Nachbardatei danach.</summary>
    [Test]
    procedure WriteReplacingWritesLinkedInPlace;
    /// <summary>Schreibgeschütztes Ziel bleibt, die Nachbardatei verschwindet.</summary>
    [Test]
    procedure WriteReplacingLeavesReadOnlyTarget;
  end;

implementation

uses
  // Winapi.Windows: Delphi expandiert RenameFile nur damit (H2443).
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Text.Files;

{ TTextFilesTests }

function TTextFilesTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FDir, AName);
end;

procedure TTextFilesTests.Setup;
begin
  FDir := TPath.Combine(TPath.GetTempPath, 'atlas-text-files-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FDir);
end;

procedure TTextFilesTests.TearDown;
begin
  TTextFiles.DeleteFolder(FDir);
  FDir := '';
end;

procedure TTextFilesTests.DeleteQuietlyRemovesFile;
var
  mFile: string;
begin
  mFile := TPath.Combine(TPath.GetTempPath, 'atlas-text-files-' + IntToStr(Random(1000000)) + '.tmp');
  TFile.WriteAllText(mFile, 'x');
  TTextFiles.DeleteQuietly(mFile);
  Assert.IsFalse(TFile.Exists(mFile));
  mFile := '';
end;

procedure TTextFilesTests.DeleteQuietlyIgnoresMissingFile;
var
  mFile: string;
begin
  mFile := TPath.Combine(TPath.GetTempPath, 'atlas-text-files-fehlt.tmp');
  TTextFiles.DeleteQuietly(mFile);
  Assert.IsFalse(TFile.Exists(mFile));
  mFile := '';
end;

procedure TTextFilesTests.DeleteFolderRemovesContent;
var
  mFolder: string;
begin
  mFolder := PathOf('unter');
  TDirectory.CreateDirectory(TPath.Combine(mFolder, 'tief'));
  TFile.WriteAllText(TPath.Combine(TPath.Combine(mFolder, 'tief'), 'x.txt'), 'x');
  Assert.IsTrue(TTextFiles.DeleteFolder(mFolder));
  Assert.IsFalse(TDirectory.Exists(mFolder));
  mFolder := '';
end;

procedure TTextFilesTests.DeleteFolderKeepsTheTargetOfALink;
var
  mFolder, mReal: string;
begin
  mFolder := PathOf('unter');
  mReal := PathOf('echt');
  TDirectory.CreateDirectory(TPath.Combine(mFolder, 'tief'));
  TDirectory.CreateDirectory(mReal);
  TFile.WriteAllText(TPath.Combine(mReal, 'x.txt'), 'x');
  // Ohne das Recht, Verknüpfungen anzulegen (Windows ohne Entwicklermodus), bleibt nur der Ordner zu löschen.
  FileCreateSymLink(TPath.Combine(TPath.Combine(mFolder, 'tief'), 'link'), mReal);
  Assert.IsTrue(TTextFiles.DeleteFolder(mFolder));
  Assert.IsFalse(TDirectory.Exists(mFolder));
  Assert.IsTrue(TFile.Exists(TPath.Combine(mReal, 'x.txt')), 'das Ziel der Verknüpfung bleibt');
end;

procedure TTextFilesTests.DeleteFolderOnALinkRemovesOnlyTheLink;
var
  mLink, mReal: string;
begin
  mLink := PathOf('link');
  mReal := PathOf('echt');
  TDirectory.CreateDirectory(mReal);
  TFile.WriteAllText(TPath.Combine(mReal, 'x.txt'), 'x');
  // Ohne das Recht, Verknüpfungen anzulegen (Windows ohne Entwicklermodus), gibt es nichts zu löschen.
  FileCreateSymLink(mLink, mReal);
  Assert.IsTrue(TTextFiles.DeleteFolder(IncludeTrailingPathDelimiter(mLink)));
  Assert.IsFalse(TDirectory.Exists(mLink), 'die Verknüpfung ist fort');
  Assert.IsTrue(TFile.Exists(TPath.Combine(mReal, 'x.txt')), 'das Ziel bleibt');
end;

procedure TTextFilesTests.DeleteFolderIgnoresMissingFolder;
begin
  Assert.IsTrue(TTextFiles.DeleteFolder(PathOf('fehlt')), 'nichts zu löschen ist kein Fehler');
end;

procedure TTextFilesTests.LastWriteUtcOfFileAndFolder;
var
  mUtc: TDateTime;
begin
  TFile.WriteAllText(PathOf('z.txt'), 'x');
  Assert.IsTrue(TTextFiles.LastWriteUtc(PathOf('z.txt'), mUtc));
  Assert.IsTrue(mUtc > 0, 'Datei hat einen Zeitpunkt');
  Assert.IsTrue(TTextFiles.LastWriteUtc(FDir, mUtc));
  Assert.IsTrue(mUtc > 0, 'Ordner hat einen Zeitpunkt');
  Assert.IsFalse(TTextFiles.LastWriteUtc(PathOf('fehlt'), mUtc));
  Assert.AreEqual(Double(0), Double(mUtc));
end;

procedure TTextFilesTests.OpenExclusiveCreatesAndReopens;
var
  mStream: TStream;
  mError: string;
  mByte: Byte;
begin
  mByte := 1;
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(TTextFiles.OpenExclusive(PathOf('a.lock'), True, mStream,
    mError)));
  try
    Assert.IsTrue(TFile.Exists(PathOf('a.lock')));
    mStream.WriteBuffer(mByte, SizeOf(mByte));
  finally
    mStream.Free;
  end;
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(TTextFiles.OpenExclusive(PathOf('a.lock'), False, mStream,
    mError)));
  try
    Assert.AreEqual(Int64(SizeOf(mByte)), mStream.Size, 'vorhandene Datei bleibt beim Öffnen erhalten');
  finally
    mStream.Free;
  end;
  Assert.AreEqual('', mError);
  mError := '';
end;

procedure TTextFilesTests.OpenExclusiveWithoutCreateReportsMissing;
var
  mStream: TStream;
  mError: string;
begin
  Assert.AreEqual(Ord(TTextExclusiveOpen.Missing), Ord(TTextFiles.OpenExclusive(PathOf('fehlt.lock'), False, mStream,
    mError)));
  Assert.IsNull(mStream);
  Assert.IsFalse(TFile.Exists(PathOf('fehlt.lock')));
  mError := '';
end;

procedure TTextFilesTests.OpenExclusiveHeldByOtherIsLocked;
var
  mFirst, mSecond: TStream;
  mError: string;
begin
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(TTextFiles.OpenExclusive(PathOf('b.lock'), True, mFirst,
    mError)));
  try
    Assert.AreEqual(Ord(TTextExclusiveOpen.Locked), Ord(TTextFiles.OpenExclusive(PathOf('b.lock'), True, mSecond,
      mError)));
    Assert.IsNull(mSecond);
    Assert.AreEqual('', mError, 'gesperrt ist kein Fehler');
  finally
    mFirst.Free;
  end;
  mError := '';
end;

procedure TTextFilesTests.OpenExclusiveWaitsOnlyWhileLocked;
const
  cWaitMs = 200;
var
  mFirst, mSecond: TStream;
  mError: string;
  mWatch: TStopwatch;
begin
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(TTextFiles.OpenExclusive(PathOf('c.lock'), True, mFirst,
    mError)));
  try
    mWatch := TStopwatch.StartNew;
    Assert.AreEqual(Ord(TTextExclusiveOpen.Locked), Ord(TTextFiles.OpenExclusive(PathOf('c.lock'), True, cWaitMs, 20,
      mSecond, mError)));
    Assert.IsTrue(mWatch.ElapsedMilliseconds >= cWaitMs div 2, 'wartet, solange ein anderer die Datei hält');
  finally
    mFirst.Free;
  end;
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(TTextFiles.OpenExclusive(PathOf('c.lock'), True, cWaitMs, 20,
    mSecond, mError)), 'nach der Freigabe wieder frei');
  mSecond.Free;
  mError := '';
end;

procedure TTextFilesTests.OpenExclusiveFolderFailsAtOnce;
const
  cWaitMs = 3000;
var
  mStream: TStream;
  mError: string;
  mWatch: TStopwatch;
begin
  // Ein Ordner unter dem Namen lässt sich nie als Datei öffnen (wie fehlendes Schreibrecht): kein Warten.
  TDirectory.CreateDirectory(PathOf('d.lock'));
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(Ord(TTextExclusiveOpen.Failed), Ord(TTextFiles.OpenExclusive(PathOf('d.lock'), True, cWaitMs, 20,
    mStream, mError)));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cWaitMs div 2, 'keine Wartezeit, wenn das Öffnen nie gelingt');
  Assert.IsNull(mStream);
  Assert.AreNotEqual('', mError, 'Grund des Betriebssystems');
  mError := '';
end;

procedure TTextFilesTests.OpenExclusiveMissingFolderFails;
var
  mStream: TStream;
  mError: string;
begin
  Assert.AreEqual(Ord(TTextExclusiveOpen.Failed), Ord(TTextFiles.OpenExclusive(TPath.Combine(PathOf('fehlt'),
    'e.lock'), True, mStream, mError)));
  Assert.IsNull(mStream);
  mError := '';
end;

procedure TTextFilesTests.IsFileErrorOnlyForFileSystem;

  procedure Check(AE: Exception; AExpected: Boolean);
  begin
    try
      Assert.AreEqual(AExpected, TTextFiles.IsFileError(AE), AE.ClassName);
    finally
      AE.Free;
    end;
  end;

begin
  Check(EInOutError.Create('x'), True);
  Check(EFOpenError.CreateFmt('x', []), True);
  Check(EFCreateError.CreateFmt('x', []), True);
  Check(EOSError.Create('x'), True);
  Check(EEncodingError.Create('x'), True);
  Check(EArgumentException.Create('x'), True);
  Check(EArgumentOutOfRangeException.Create('x'), False);
  Check(EAccessViolation.Create('x'), False);
  Check(EConvertError.Create('x'), False);
end;

procedure TTextFilesTests.ReadQuietlyGivesEmptyWithoutFile;
var
  mFile: string;
begin
  mFile := PathOf('a.txt');
  Assert.AreEqual('', TTextFiles.ReadQuietly(mFile));
  Assert.AreEqual('', TTextFiles.ReadQuietly(''));
  TFile.WriteAllText(mFile, 'Grüße', TEncoding.UTF8);
  Assert.AreEqual('Grüße', TTextFiles.ReadQuietly(mFile));
end;

procedure TTextFilesTests.FinalTargetFollowsSymlinks;
var
  mReal: string;
begin
  TDirectory.CreateDirectory(PathOf('echt'));
  mReal := TPath.Combine(PathOf('echt'), 'a.pas');
  TFile.WriteAllText(mReal, 'x');
  Assert.AreEqual(mReal, TTextFiles.FinalTarget(mReal), 'gewöhnliche Datei');
  Assert.AreEqual(PathOf('fehlt.pas'), TTextFiles.FinalTarget(PathOf('fehlt.pas')), 'fehlende Datei');
  if not FileCreateSymLink(PathOf('a.pas'), mReal) or not FileCreateSymLink(PathOf('b.pas'), 'a.pas') then
  begin
    // Ohne das Recht, Verknüpfungen anzulegen (Windows ohne Entwicklermodus), gibt es hier nichts zu prüfen.
    Assert.IsFalse(TFile.Exists(PathOf('b.pas')), 'keine Verknüpfung angelegt');
    Exit;
  end;
  Assert.IsTrue(SameFileName(mReal, TTextFiles.FinalTarget(PathOf('a.pas'))), 'absolute Verknüpfung');
  Assert.IsTrue(SameFileName(mReal, TTextFiles.FinalTarget(PathOf('b.pas'))), 'relative Verknüpfung auf eine weitere');
end;

procedure TTextFilesTests.WriteInPlaceOverwritesAndTruncates;
var
  mStarted: Boolean;
begin
  TFile.WriteAllText(PathOf('a.txt'), 'ein langer alter Inhalt', TEncoding.ASCII);
  mStarted := False;
  TTextFiles.WriteInPlace(PathOf('a.txt'), TEncoding.ASCII.GetBytes('neu'), mStarted);
  Assert.IsTrue(mStarted);
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.txt'), TEncoding.ASCII));
  TTextFiles.WriteInPlace(PathOf('a.txt'), nil, mStarted);
  Assert.AreEqual(Int64(0), TFile.GetSize(PathOf('a.txt')), 'leer');
  mStarted := False;
  Assert.WillRaise(
    procedure
    begin
      TTextFiles.WriteInPlace(PathOf('fehlt.txt'), TEncoding.ASCII.GetBytes('x'), mStarted);
    end, EFOpenError);
  Assert.IsFalse(mStarted, 'nicht geöffnet');
end;

procedure TTextFilesTests.DeleteLeftoversRemovesOnlyOldOnes;
const
  cThreeHours = 3 / 24;
var
  mNow: TDateTime;
  mName: string;
begin
  for mName in TArray<string>.Create('a.pas', 'a.pas.7.atlas-tmp', 'b.pas.atlas-tmp', 'c.pas.9.atlas-bak',
    'frisch.pas.3.atlas-tmp', 'alt.txt') do
  begin
    TFile.WriteAllText(PathOf(mName), 'x');
  end;
  TDirectory.CreateDirectory(PathOf('ordner.atlas-tmp'));
  Assert.IsTrue(TTextFiles.LastWriteUtc(PathOf('a.pas'), mNow));
  for mName in TArray<string>.Create('a.pas.7.atlas-tmp', 'b.pas.atlas-tmp', 'c.pas.9.atlas-bak', 'alt.txt') do
  begin
    FileSetDate(PathOf(mName), DateTimeToFileDate(Now - cThreeHours));
  end;
  Assert.AreEqual(3, TTextFiles.DeleteLeftovers(FDir, ['.atlas-tmp', '.atlas-bak'], mNow, 60));
  Assert.IsFalse(TFile.Exists(PathOf('a.pas.7.atlas-tmp')), 'alter Rest mit Thread-Nummer');
  Assert.IsFalse(TFile.Exists(PathOf('b.pas.atlas-tmp')), 'alter Rest des Plugins');
  Assert.IsFalse(TFile.Exists(PathOf('c.pas.9.atlas-bak')), 'alte Sicherung');
  Assert.IsTrue(TFile.Exists(PathOf('frisch.pas.3.atlas-tmp')), 'ein laufender Schreiber bleibt unberührt');
  Assert.IsTrue(TFile.Exists(PathOf('a.pas')), 'Quelldatei');
  Assert.IsTrue(TFile.Exists(PathOf('alt.txt')), 'andere Endung, auch wenn alt');
  Assert.IsTrue(TDirectory.Exists(PathOf('ordner.atlas-tmp')), 'Ordner zählen nicht');
end;

procedure TTextFilesTests.DeleteLeftoversWithoutFolderOrExtensions;
begin
  TFile.WriteAllText(PathOf('a.pas.7.atlas-tmp'), 'x');
  FileSetDate(PathOf('a.pas.7.atlas-tmp'), DateTimeToFileDate(Now - 2));
  Assert.AreEqual(0, TTextFiles.DeleteLeftovers(PathOf('fehlt'), ['.atlas-tmp'], Now + 1, 60), 'Ordner fehlt');
  Assert.AreEqual(0, TTextFiles.DeleteLeftovers(FDir, [], Now + 1, 60), 'keine Endung');
  Assert.IsTrue(TFile.Exists(PathOf('a.pas.7.atlas-tmp')));
end;

procedure TTextFilesTests.TidyLeftoversOncePerFolder;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'x');
  TFile.WriteAllText(PathOf('b.pas.1.atlas-tmp'), 'x');
  FileSetDate(PathOf('b.pas.1.atlas-tmp'), DateTimeToFileDate(Now - 1));
  Assert.AreEqual(1, TTextFiles.TidyLeftovers(PathOf('a.pas'), ['.atlas-tmp'], 60), 'erstes Schreiben räumt auf');
  TFile.WriteAllText(PathOf('c.pas.1.atlas-tmp'), 'x');
  FileSetDate(PathOf('c.pas.1.atlas-tmp'), DateTimeToFileDate(Now - 1));
  Assert.AreEqual(0, TTextFiles.TidyLeftovers(PathOf('a.pas'), ['.atlas-tmp'], 60), 'gleich danach nicht erneut');
  Assert.IsTrue(TFile.Exists(PathOf('c.pas.1.atlas-tmp')));
end;

procedure TTextFilesTests.TidyLeftoversAgainAfterAnHour;
const
  cTwoHours = 2 / 24;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'x');
  Assert.AreEqual(0, TTextFiles.TidyLeftovers(PathOf('a.pas'), ['.atlas-tmp'], 60), 'erstes Durchsehen');
  TFile.WriteAllText(PathOf('c.pas.1.atlas-tmp'), 'x');
  FileSetDate(PathOf('c.pas.1.atlas-tmp'), DateTimeToFileDate(Now - 1));
  Assert.AreEqual(0, TTextFiles.TidyLeftovers(PathOf('a.pas'), ['.atlas-tmp'], 60), 'gleich danach nicht');
  FileSetDate(PathOf('a.pas'), DateTimeToFileDate(Now + cTwoHours));
  Assert.AreEqual(1, TTextFiles.TidyLeftovers(PathOf('a.pas'), ['.atlas-tmp'], 60), 'nach zwei Stunden wieder');
  Assert.IsFalse(TFile.Exists(PathOf('c.pas.1.atlas-tmp')));
end;

procedure TTextFilesTests.KeepRecoverCopyIsNotTidied;
var
  mRecover: string;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'x');
  TFile.WriteAllText(PathOf('a.pas.7.atlas-tmp'), 'neu');
  mRecover := TTextFiles.KeepRecoverCopy(PathOf('a.pas.7.atlas-tmp'));
  Assert.AreEqual(PathOf('a.pas.7') + TTextFiles.RecoverExtension, mRecover);
  Assert.IsTrue(TFile.Exists(mRecover), 'neue Fassung liegt unter der neuen Endung');
  Assert.IsFalse(TFile.Exists(PathOf('a.pas.7.atlas-tmp')), 'alter Name ist fort');
  FileSetDate(mRecover, DateTimeToFileDate(Now - 1));
  Assert.AreEqual(0, TTextFiles.DeleteLeftovers(FDir, ['.atlas-tmp', '.atlas-bak'], Now + 1, 60));
  Assert.IsTrue(TFile.Exists(mRecover), 'das Aufräumen lässt sie liegen');
end;

function KindOfFixed(AKind: TTextTargetKind): TTextTargetKindOf;
begin
  Result :=
    function(const ATemporary, ATarget: string): TTextTargetKind
    begin
      Result := AKind;
    end;
end;

function ReplaceCounting(var ACalls: Integer; ASucceeds: Boolean): TTextReplace;
var
  mCalls: PInteger;
begin
  mCalls := @ACalls;
  Result :=
    function(const ATemporary, ATarget: string): Boolean
    begin
      Inc(mCalls^);
      // RenameFile überschreibt unter Windows kein vorhandenes Ziel (unter Linux schon): das Ziel erst entfernen.
      Result := ASucceeds and (not FileExists(ATarget) or DeleteFile(ATarget)) and RenameFile(ATemporary, ATarget);
    end;
end;

procedure TTextFilesTests.WriteReplacingReplaces;
var
  mCalls: Integer;
  mInPlace: Boolean;
begin
  mCalls := 0;
  TFile.WriteAllText(PathOf('a.txt'), 'alt');
  Assert.AreEqual(Ord(TTextWriteOutcome.Replaced), Ord(TTextFiles.WriteReplacing(PathOf('a.txt'), PathOf('a.txt.t'),
    TEncoding.ASCII.GetBytes('neu'), KindOfFixed(TTextTargetKind.Replaceable), ReplaceCounting(mCalls, True),
    mInPlace)));
  Assert.AreEqual(1, mCalls);
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.txt'), TEncoding.ASCII));
  Assert.IsFalse(TFile.Exists(PathOf('a.txt.t')), 'Nachbardatei ist an die Stelle getreten');
  Assert.AreEqual(Ord(TTextWriteOutcome.NotReplaced), Ord(TTextFiles.WriteReplacing(PathOf('a.txt'),
    PathOf('a.txt.t'), TEncoding.ASCII.GetBytes('x'), KindOfFixed(TTextTargetKind.Replaceable),
    ReplaceCounting(mCalls, False), mInPlace)));
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.txt'), TEncoding.ASCII), 'Ziel unverändert');
  Assert.IsFalse(TFile.Exists(PathOf('a.txt.t')), 'keine Nachbardatei');
  Assert.IsFalse(mInPlace);
end;

procedure TTextFilesTests.WriteReplacingWritesLinkedInPlace;
var
  mCalls: Integer;
  mInPlace: Boolean;
begin
  mCalls := 0;
  TFile.WriteAllText(PathOf('a.txt'), 'ein langer alter Inhalt');
  Assert.AreEqual(Ord(TTextWriteOutcome.WrittenInPlace), Ord(TTextFiles.WriteReplacing(PathOf('a.txt'),
    PathOf('a.txt.t'), TEncoding.ASCII.GetBytes('neu'), KindOfFixed(TTextTargetKind.Linked),
    ReplaceCounting(mCalls, True), mInPlace)));
  Assert.AreEqual(0, mCalls, 'nicht ersetzt');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.txt'), TEncoding.ASCII));
  Assert.IsFalse(mInPlace);
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(FDir))), 'weder Nachbardatei noch *.atlas-recover');
end;

procedure TTextFilesTests.WriteReplacingLeavesReadOnlyTarget;
var
  mCalls: Integer;
  mInPlace: Boolean;
begin
  mCalls := 0;
  TFile.WriteAllText(PathOf('a.txt'), 'alt');
  Assert.AreEqual(Ord(TTextWriteOutcome.ReadOnly), Ord(TTextFiles.WriteReplacing(PathOf('a.txt'), PathOf('a.txt.t'),
    TEncoding.ASCII.GetBytes('neu'), KindOfFixed(TTextTargetKind.ReadOnly), ReplaceCounting(mCalls, True),
    mInPlace)));
  Assert.AreEqual(0, mCalls);
  Assert.AreEqual('alt', TFile.ReadAllText(PathOf('a.txt'), TEncoding.ASCII));
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(FDir))), 'keine Nachbardatei');
end;

initialization
  TDUnitX.RegisterTestFixture(TTextFilesTests);

end.
