unit Atlas.IDE.Debugger.Debug.Internals.UserFile.Tests;

// Tests für die Dateien des Benutzers im Debugger: lesen, schreiben, unbrauchbarer Inhalt und die Sperre, wenn sich
// die Datei beim Laden nicht lesen ließ.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugUserFileTests = class
  private
    FFolder: string;
    FRead: string;
    FFile: IAtlasDebugUserFile;
    /// <summary>Leser, der den Text in FRead merkt und AResult meldet.</summary>
    function Reader(AResult: Boolean): TAtlasDebugFileRead;
    /// <summary>Voller Name der Datei.</summary>
    function FileName: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NotWritableBeforeLoad;
    [Test]
    procedure WritesAndReads;
    [Test]
    procedure BrokenFileStartsAnew;
    [Test]
    procedure KeepsFileThatWasNotRead;
    [Test]
    procedure UserFolderIsAtlasFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.IDE.Debugger.Debug.Internals.UserFile;

const
  cFile = 'debug-test.json';
  cWhat = 'Test';

{ TAtlasDebugUserFileTests }

function TAtlasDebugUserFileTests.FileName: string;
begin
  Result := TPath.Combine(FFolder, cFile);
end;

function TAtlasDebugUserFileTests.Reader(AResult: Boolean): TAtlasDebugFileRead;
begin
  Result :=
    function(const AText: string): Boolean
    begin
      FRead := AText;
      Result := AResult;
    end;
end;

procedure TAtlasDebugUserFileTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FRead := '';
  FFile := TAtlasDebugUserFile.Create(FFolder, cFile);
end;

procedure TAtlasDebugUserFileTests.TearDown;
begin
  FFile := nil;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
  FRead := '';
end;

procedure TAtlasDebugUserFileTests.NotWritableBeforeLoad;
begin
  Assert.IsFalse(FFile.Writable);
  FFile.Save(cWhat, 'neu');
  Assert.IsFalse(TFile.Exists(FileName));
end;

procedure TAtlasDebugUserFileTests.WritesAndReads;
var
  mOther: IAtlasDebugUserFile;
begin
  FFile.Load(cWhat, Reader(True));
  Assert.AreEqual('', FRead, 'Ohne Datei fragt niemand den Leser');
  Assert.IsTrue(FFile.Writable);
  FFile.Save(cWhat, '{"a": "Ä"}');
  Assert.AreEqual('{"a": "Ä"}', TFile.ReadAllText(FileName, TEncoding.UTF8));
  mOther := TAtlasDebugUserFile.Create(FFolder, cFile);
  mOther.Load(cWhat, Reader(True));
  Assert.AreEqual('{"a": "Ä"}', FRead);
end;

procedure TAtlasDebugUserFileTests.BrokenFileStartsAnew;
begin
  TFile.WriteAllText(FileName, 'kaputt');
  FFile.Load(cWhat, Reader(False));
  Assert.AreEqual('kaputt', FRead);
  Assert.IsTrue(FFile.Writable, 'Als .defekt beiseitegelegt');
  Assert.IsTrue(TFile.Exists(FileName + '.defekt'));
end;

procedure TAtlasDebugUserFileTests.KeepsFileThatWasNotRead;
begin
  // Ein Fehler beim Lesen zählt wie eine gesperrte Datei.
  TFile.WriteAllText(FileName, 'wertvoll');
  FFile.Load(cWhat,
    function(const AText: string): Boolean
    begin
      raise EInOutError.Create('gesperrt');
    end);
  Assert.IsFalse(FFile.Writable);
  FFile.Save(cWhat, 'neu');
  Assert.AreEqual('wertvoll', TFile.ReadAllText(FileName, TEncoding.UTF8));
end;

procedure TAtlasDebugUserFileTests.UserFolderIsAtlasFolder;
begin
  Assert.AreEqual(TPath.Combine(TAppData.Local, 'Atlas'), TAtlasDebugUserFile.UserFolder);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugUserFileTests);

end.
