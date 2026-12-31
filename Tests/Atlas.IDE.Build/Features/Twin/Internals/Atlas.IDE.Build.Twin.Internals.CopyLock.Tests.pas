unit Atlas.IDE.Build.Twin.Internals.CopyLock.Tests;

// Tests der Sperre einer Kopie für den Bau-Zwilling (#2303) auf echten Dateien im Temp-Ordner.

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.Files,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.IDE.Build.Twin.Internals.CopyLock;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinCopyLocksTests = class
  private
    FBase: string;
    FCopy: string;
    FLock: IAtlasTwinCopyLock;
    FError: string;
    /// <summary>Versucht, die Kopie zu sperren; Sperre und Grund stehen in FLock und FError.</summary>
    function Take: TTextExclusiveOpen;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SecondRunIsRefusedUntilRelease;
    /// <summary>Wie nach einem Absturz: Die Datei liegt noch da, aber niemand hat sie offen.</summary>
    [Test]
    procedure LeftoverFileLocksNothing;
    [Test]
    procedure LastReferenceFreesTheCopy;
    [Test]
    procedure CopyFolderStaysUntouched;
    [Test]
    procedure DiscardRemovesTheFile;
    [Test]
    procedure ImpossibleFolderNamesTheReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files;

procedure TAtlasTwinCopyLocksTests.SetUp;
begin
  FBase := TPath.Combine(TPath.GetTempPath, 'atlas-twinlock-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FCopy := TPath.Combine(TPath.Combine(FBase, 'twin'), 'App-1234');
end;

procedure TAtlasTwinCopyLocksTests.TearDown;
begin
  FLock := nil;
  TTestData.DeleteFolder(FBase);
  FBase := '';
  FCopy := '';
  FError := '';
end;

function TAtlasTwinCopyLocksTests.Take: TTextExclusiveOpen;
begin
  Result := TAtlasTwinCopyLocks.Take(FCopy, FLock, FError);
end;

procedure TAtlasTwinCopyLocksTests.SecondRunIsRefusedUntilRelease;
var
  mFirst: IAtlasTwinCopyLock;
begin
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(Take), FError);
  mFirst := FLock;
  Assert.AreEqual(Ord(TTextExclusiveOpen.Locked), Ord(Take));
  Assert.IsTrue(FLock = nil);
  Assert.AreEqual('', FError);
  mFirst.Release;
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(Take), 'der erste Lauf ist zu Ende');
end;

procedure TAtlasTwinCopyLocksTests.LeftoverFileLocksNothing;
begin
  ForceDirectories(ExtractFileDir(FCopy));
  TFile.WriteAllText(FCopy + TAtlasTwinCopyLocks.cExtension, 'x');
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(Take), FError);
end;

procedure TAtlasTwinCopyLocksTests.LastReferenceFreesTheCopy;
begin
  Take;
  FLock := nil;
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(Take), 'niemand hält die Sperre mehr');
end;

procedure TAtlasTwinCopyLocksTests.CopyFolderStaysUntouched;
begin
  FCopy := IncludeTrailingPathDelimiter(FCopy);
  Take;
  Assert.IsFalse(TDirectory.Exists(FCopy), 'die Sperre liegt neben der Kopie');
  Assert.IsTrue(FileExists(ExcludeTrailingPathDelimiter(FCopy) + TAtlasTwinCopyLocks.cExtension));
end;

procedure TAtlasTwinCopyLocksTests.DiscardRemovesTheFile;
begin
  Take;
  TAtlasTwinCopyLocks.Discard(FCopy, FLock);
  Assert.IsFalse(FileExists(FCopy + TAtlasTwinCopyLocks.cExtension));
end;

procedure TAtlasTwinCopyLocksTests.ImpossibleFolderNamesTheReason;
begin
  // Eine Datei an der Stelle des Ordners: Darunter lässt sich auf keinem System etwas anlegen.
  ForceDirectories(FBase);
  TFile.WriteAllText(TPath.Combine(FBase, 'twin'), 'x');
  Assert.AreEqual(Ord(TTextExclusiveOpen.Failed), Ord(Take));
  Assert.Contains(FError, 'App-1234');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinCopyLocksTests);

end.
