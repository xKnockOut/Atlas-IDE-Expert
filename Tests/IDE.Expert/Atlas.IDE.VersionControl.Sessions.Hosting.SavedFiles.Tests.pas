/// <summary>Tests: Welche offenen Dateien gehören zur Sitzung, auch während ein Checkout Dateien austauscht
/// (#513)?</summary>
unit Atlas.IDE.VersionControl.Sessions.Hosting.SavedFiles.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Sessions.Hosting.SavedFiles;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSavedFilesTests = class
  private
    FFiles: TAtlasBranchSavedFiles;
    FDisk: string;
    FLooks: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eine nie gespeicherte Datei gehört nicht dazu, bis sie auf der Platte liegt.</summary>
    [Test]
    procedure UnsavedFileJoinsWithItsFirstSave;
    /// <summary>Fehlt eine Datei mitten in einem Checkout, bleibt sie dabei: Der Branch steht noch nicht fest.</summary>
    [Test]
    procedure FileStaysWhileItIsMissing;
    /// <summary>Bekannte Dateien kosten im Takt keinen Plattenzugriff.</summary>
    [Test]
    procedure KnownFilesAreNotLookedUpAgain;
    /// <summary>Nach dem Wechsel gehört nicht mehr dazu, was er entfernt hat; gespeichert war es trotzdem.</summary>
    [Test]
    procedure ArrivalDropsWhatIsGone;
    /// <summary>Legt der Benutzer die Datei im neuen Branch wieder an, gehört sie wieder dazu.</summary>
    [Test]
    procedure FileComesBack;
    /// <summary>Was beim Wechsel nicht offen ist, wird vergessen.</summary>
    [Test]
    procedure ArrivalForgetsClosedFiles;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasBranchSavedFilesTests }

procedure TAtlasBranchSavedFilesTests.Setup;
begin
  FDisk := '';
  FLooks := 0;
  FFiles := TAtlasBranchSavedFiles.Create(
    function(AFileName: string): Boolean
    begin
      Inc(FLooks);
      Result := FDisk.Contains(AFileName);
    end);
end;

procedure TAtlasBranchSavedFilesTests.TearDown;
begin
  FreeAndNil(FFiles);
  FDisk := '';
end;

procedure TAtlasBranchSavedFilesTests.UnsavedFileJoinsWithItsFirstSave;
begin
  Assert.IsFalse(FFiles.Belongs('Neu.pas'));
  Assert.IsFalse(FFiles.WasSaved('Neu.pas'));
  FDisk := 'Neu.pas';
  Assert.IsTrue(FFiles.Belongs('Neu.pas'));
  Assert.IsTrue(FFiles.WasSaved('Neu.pas'));
end;

procedure TAtlasBranchSavedFilesTests.FileStaysWhileItIsMissing;
begin
  FDisk := 'A.pas,B.pas';
  FFiles.Belongs('A.pas');
  FFiles.Belongs('B.pas');
  FDisk := 'A.pas';
  Assert.IsTrue(FFiles.Belongs('b.PAS'), 'ohne Groß-/Kleinschreibung');
end;

procedure TAtlasBranchSavedFilesTests.KnownFilesAreNotLookedUpAgain;
begin
  FDisk := 'A.pas';
  FFiles.Belongs('A.pas');
  FFiles.Belongs('A.pas');
  Assert.IsTrue(FFiles.WasSaved('A.pas'));
  Assert.AreEqual(1, FLooks);
end;

procedure TAtlasBranchSavedFilesTests.ArrivalDropsWhatIsGone;
begin
  FDisk := 'A.pas,B.pas';
  FFiles.Belongs('A.pas');
  FFiles.Belongs('B.pas');
  FDisk := 'A.pas';
  FFiles.Arrived(['A.pas', 'B.pas', 'Neu.pas']);
  Assert.IsTrue(FFiles.Belongs('A.pas'));
  Assert.IsFalse(FFiles.Belongs('B.pas'));
  Assert.IsTrue(FFiles.WasSaved('B.pas'), 'darf das Wiederherstellen schließen');
  Assert.IsFalse(FFiles.WasSaved('Neu.pas'), 'nie gespeichert');
end;

procedure TAtlasBranchSavedFilesTests.FileComesBack;
begin
  FDisk := 'B.pas';
  FFiles.Belongs('B.pas');
  FDisk := '';
  FFiles.Arrived(['B.pas']);
  Assert.IsFalse(FFiles.Belongs('B.pas'));
  FDisk := 'B.pas';
  Assert.IsTrue(FFiles.Belongs('B.pas'));
end;

procedure TAtlasBranchSavedFilesTests.ArrivalForgetsClosedFiles;
begin
  FDisk := 'A.pas';
  FFiles.Belongs('A.pas');
  FFiles.Arrived(nil);
  FDisk := '';
  Assert.IsFalse(FFiles.WasSaved('A.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSavedFilesTests);

end.
