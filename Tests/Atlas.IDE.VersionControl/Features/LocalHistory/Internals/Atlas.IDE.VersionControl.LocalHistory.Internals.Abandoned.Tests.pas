unit Atlas.IDE.VersionControl.LocalHistory.Internals.Abandoned.Tests;

// Verläufe von Ordnern, die es nicht mehr gibt: Welche Ablagen neben der eigenen weggeräumt werden und welche bleiben.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.LocalHistoryFolder;

type
  /// <summary>Tests zu TAtlasLocalHistoryAbandoned.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryAbandonedTests = class
  private const
    /// <summary>Aufbewahrung in Tagen.</summary>
    cDays = 7;
    /// <summary>Älter, als bei cDays selbst Marken bleiben.</summary>
    cOldDays = 29;
  private
    FFolder: TLocalHistoryFolder;
    /// <summary>Legt den Verlauf zum Ordner AName an, zuletzt vor AAgeDays Tagen geschrieben. Ergebnis: seine Ablage.
    /// </summary>
    function Prepare(const AName: string; AAgeDays: Integer): string;
    /// <summary>Wie Prepare; danach ist der Ordner gelöscht.</summary>
    function PrepareGone(const AName: string; AAgeDays: Integer): string;
    /// <summary>Räumt mit ADays Tagen Aufbewahrung auf und liefert die Zahl der gelöschten Ablagen.</summary>
    function DeleteOld(ADays: Integer = cDays): Integer;
  public
    /// <summary>Legt den Ordner der Ablagen an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht alles.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Verlauf eines gelöschten Ordners geht, der eines vorhandenen bleibt.</summary>
    [Test]
    procedure GoneFolderLosesItsHistory;
    /// <summary>Solange Marken bleiben dürften, bleibt auch die Ablage.</summary>
    [Test]
    procedure YoungHistoryStays;
    /// <summary>Hält eine andere IDE die Sperrdatei, bleibt die Ablage ganz.</summary>
    [Test]
    procedure LockedHistoryStays;
    /// <summary>Ohne Aufbewahrungsgrenze wird nichts gelöscht.</summary>
    [Test]
    procedure WithoutDaysEverythingStays;
    /// <summary>Weiß niemand, wozu die Ablage gehört, bleibt sie.</summary>
    [Test]
    procedure UnknownRootStays;
    /// <summary>Unter demselben Buchstaben hängt ein anderer Datenträger (#4346).</summary>
    [Test]
    procedure OtherVolumeStays;
    /// <summary>Das Aufräumen einer Ablage nimmt die verlassenen daneben mit.</summary>
    [Test]
    procedure CleanUpOfAnotherFolderDropsIt;
    /// <summary>Ohne den Ordner aller Ablagen passiert nichts.</summary>
    [Test]
    procedure MissingBaseIsNoError;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  Atlas.Text.Files,
  Atlas.Tests.LocalHistory,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Abandoned;

{ TAtlasLocalHistoryAbandonedTests }

procedure TAtlasLocalHistoryAbandonedTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistoryAbandonedTests.TearDown;
begin
  FreeAndNil(FFolder);
end;

function TAtlasLocalHistoryAbandonedTests.Prepare(const AName: string; AAgeDays: Integer): string;
var
  mBefore: TArray<string>;
  mFolder: string;
begin
  mBefore := nil;
  if TDirectory.Exists(FFolder.Base) then
  begin
    mBefore := TDirectory.GetDirectories(FFolder.Base);
  end;
  Assert.AreEqual('', FFolder.Neighbour(AName).LastError);
  Result := '';
  for mFolder in TDirectory.GetDirectories(FFolder.Base) do
  begin
    if not string.Join('|', mBefore).Contains(mFolder) then
    begin
      Result := mFolder;
    end;
  end;
  Assert.AreNotEqual('', Result, 'Ablage angelegt');
  TFile.SetLastWriteTime(TPath.Combine(Result, TAtlasLocalHistoryAbandoned.cIndexName),
    TTimeZone.Local.ToLocalTime(TLocalHistorySample.At(0) - AAgeDays));
end;

function TAtlasLocalHistoryAbandonedTests.PrepareGone(const AName: string; AAgeDays: Integer): string;
begin
  Result := Prepare(AName, AAgeDays);
  TDirectory.Delete(TPath.Combine(ExtractFileDir(FFolder.Root), AName), True);
end;

function TAtlasLocalHistoryAbandonedTests.DeleteOld(ADays: Integer): Integer;
begin
  Result := TAtlasLocalHistoryAbandoned.DeleteOld(FFolder.Base, TLocalHistorySample.At(0), ADays);
end;

procedure TAtlasLocalHistoryAbandonedTests.GoneFolderLosesItsHistory;
var
  mThere, mGone: string;
begin
  mThere := Prepare('Da', cOldDays);
  mGone := PrepareGone('Weg', cOldDays);
  Assert.AreEqual(1, DeleteOld);
  Assert.IsTrue(TDirectory.Exists(mThere), 'Ordner gibt es noch');
  Assert.IsFalse(TDirectory.Exists(mGone), 'Ordner gibt es nicht mehr');
  Assert.AreEqual(0, DeleteOld);
end;

procedure TAtlasLocalHistoryAbandonedTests.YoungHistoryStays;
var
  mGone: string;
begin
  mGone := PrepareGone('Weg', cOldDays - 2);
  Assert.AreEqual(0, DeleteOld);
  Assert.IsTrue(TDirectory.Exists(mGone));
end;

procedure TAtlasLocalHistoryAbandonedTests.LockedHistoryStays;
var
  mGone, mError: string;
  mFiles: Integer;
  mLock: TStream;
begin
  mGone := PrepareGone('Weg', cOldDays);
  mFiles := Length(FFolder.StoredFiles(ExtractFileName(mGone)));
  Assert.IsTrue(TTextFiles.OpenExclusive(TPath.Combine(mGone, TAtlasLocalHistoryAbandoned.cLockName), True, mLock,
    mError) = TTextExclusiveOpen.Opened);
  try
    Assert.AreEqual(0, DeleteOld);
    Assert.AreEqual(mFiles, Integer(Length(FFolder.StoredFiles(ExtractFileName(mGone)))));
  finally
    mLock.Free;
  end;
  Assert.AreEqual(1, DeleteOld);
end;

procedure TAtlasLocalHistoryAbandonedTests.WithoutDaysEverythingStays;
var
  mGone: string;
begin
  mGone := PrepareGone('Weg', cOldDays);
  Assert.AreEqual(0, DeleteOld(0));
  Assert.IsTrue(TDirectory.Exists(mGone));
end;

procedure TAtlasLocalHistoryAbandonedTests.UnknownRootStays;
var
  mGone: string;
begin
  mGone := PrepareGone('Weg', cOldDays);
  TFile.Delete(TPath.Combine(mGone, TAtlasLocalHistoryAbandoned.cRootName));
  Assert.AreEqual(0, DeleteOld);
  Assert.IsTrue(TDirectory.Exists(mGone));
end;

procedure TAtlasLocalHistoryAbandonedTests.OtherVolumeStays;
var
  mGone, mFile: string;
  mLines: TArray<string>;
begin
  mGone := PrepareGone('Weg', cOldDays);
  mFile := TPath.Combine(mGone, TAtlasLocalHistoryAbandoned.cRootName);
  mLines := TFile.ReadAllLines(mFile);
  TFile.WriteAllText(mFile, mLines[0] + sLineBreak + 'anderer');
  Assert.AreEqual(0, DeleteOld);
  Assert.IsTrue(TDirectory.Exists(mGone));
  TFile.WriteAllText(mFile, mLines[0]);
  Assert.AreEqual(1, DeleteOld, 'ohne Seriennummer zählt das Laufwerk');
end;

procedure TAtlasLocalHistoryAbandonedTests.CleanUpOfAnotherFolderDropsIt;
var
  mGone: string;
  mRules: TAtlasLocalHistoryRules;
begin
  mGone := PrepareGone('Weg', cOldDays);
  mRules := Default(TAtlasLocalHistoryRules);
  mRules.Days := cDays;
  FFolder.History.UseRules(mRules);
  FFolder.Write('A.pas', 'eins', 0);
  Assert.AreEqual('', FFolder.Saved('A.pas').Error);
  Assert.AreEqual('', FFolder.History.CleanUp(False).Error);
  Assert.IsFalse(TDirectory.Exists(mGone));
  Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Entries)), 'Der eigene Verlauf bleibt');
end;

procedure TAtlasLocalHistoryAbandonedTests.MissingBaseIsNoError;
begin
  Assert.AreEqual(0, DeleteOld);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryAbandonedTests);

end.
