unit Atlas.IDE.Build.Tasks.Providers.SetupDisk.Tests;

// Dateizugriff von „Projektaufgaben einrichten“ (#2298) in einem Ordner im Temp-Verzeichnis.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupDiskTests = class
  private
    FFolder: string;
    FDisk: IAtlasTaskSetupDisk;
    FFiles: TAtlasTaskSetupFiles;
    /// <summary>Pfad von AName im Testordner.</summary>
    function PathOf(const AName: string): string;
    /// <summary>Die ersten ACount Bytes der Datei AName als Hexziffern.</summary>
    function HeadOf(const AName: string; ACount: Integer): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsNamesThatMatchTheMask;
    [Test]
    procedure MissingFolderIsEmpty;
    [Test]
    procedure MissingFileCannotBeRead;
    [Test]
    procedure ReadFileKeepsItsEncoding;
    [Test]
    procedure NewFileIsUtf8WithoutBom;
    [Test]
    procedure FailedWriteNamesTheReason;
  end;

implementation

uses
  System.IOUtils,
  Atlas.IDE.Build.Tasks.Providers.SetupDisk,
  Atlas.Tests.TempFolder;

{ TAtlasTaskSetupDiskTests }

procedure TAtlasTaskSetupDiskTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-setupdisk-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
  FDisk := TAtlasTaskSetupDisk.Create;
  FFiles := FDisk.Files;
end;

procedure TAtlasTaskSetupDiskTests.TearDown;
begin
  FFiles := Default(TAtlasTaskSetupFiles);
  FDisk := nil;
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasTaskSetupDiskTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

function TAtlasTaskSetupDiskTests.HeadOf(const AName: string; ACount: Integer): string;
var
  mBytes: TBytes;
  mIndex: Integer;
begin
  Result := '';
  mBytes := TFile.ReadAllBytes(PathOf(AName));
  for mIndex := 0 to ACount - 1 do
  begin
    Result := Result + IntToHex(mBytes[mIndex], 2);
  end;
end;

procedure TAtlasTaskSetupDiskTests.ListsNamesThatMatchTheMask;
var
  mNames: TArray<string>;
begin
  TFile.WriteAllText(PathOf('Check.ps1'), '#');
  TFile.WriteAllText(PathOf('Liesmich.txt'), '#');
  mNames := FFiles.ListFiles(FFolder, '*.ps1');
  Assert.AreEqual(1, Integer(Length(mNames)));
  Assert.AreEqual('Check.ps1', mNames[0], 'ohne Pfad');
end;

procedure TAtlasTaskSetupDiskTests.MissingFolderIsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(FFiles.ListFiles(PathOf('fehlt'), '*.ps1'))));
  Assert.AreEqual(0, Integer(Length(FFiles.ListFiles('', '*.ps1'))));
end;

procedure TAtlasTaskSetupDiskTests.MissingFileCannotBeRead;
var
  mText: string;
begin
  Assert.IsFalse(FFiles.FileExists(PathOf('atlas.json')));
  Assert.IsFalse(FFiles.ReadText(PathOf('atlas.json'), mText));
  Assert.AreEqual('', mText);
end;

procedure TAtlasTaskSetupDiskTests.ReadFileKeepsItsEncoding;
var
  mText, mError: string;
begin
  TFile.WriteAllText(PathOf('atlas.json'), '{"a": "ä"}', TEncoding.Unicode);
  Assert.IsTrue(FFiles.FileExists(PathOf('atlas.json')));
  Assert.IsTrue(FFiles.ReadText(PathOf('atlas.json'), mText));
  Assert.AreEqual('{"a": "ä"}', mText);
  Assert.IsTrue(FFiles.WriteText(PathOf('atlas.json'), '{"b": "ö"}', mError), mError);
  Assert.AreEqual('FFFE7B00', HeadOf('atlas.json', 4), 'weiter UTF-16 mit BOM');
  Assert.IsTrue(FFiles.ReadText(PathOf('atlas.json'), mText));
  Assert.AreEqual('{"b": "ö"}', mText);
end;

procedure TAtlasTaskSetupDiskTests.NewFileIsUtf8WithoutBom;
var
  mError: string;
begin
  Assert.IsTrue(FFiles.WriteText(PathOf('atlas.json'), 'ä', mError), mError);
  Assert.AreEqual('C3A4', HeadOf('atlas.json', 2));
end;

procedure TAtlasTaskSetupDiskTests.FailedWriteNamesTheReason;
var
  mError: string;
begin
  Assert.IsFalse(FFiles.WriteText(TPath.Combine(PathOf('fehlt'), 'atlas.json'), '{}', mError));
  Assert.AreNotEqual('', mError);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskSetupDiskTests);

end.
