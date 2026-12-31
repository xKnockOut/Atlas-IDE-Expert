unit Atlas.IDE.Tracker.Issues.Internals.Files.Tests;

// Anmeldung von Platte und Shell des Trackers (#1455 Paket 2d): ohne
// Anmeldung leere Umsetzungen, angemeldete Umsetzung bis zum Abmelden,
// Join ohne Plattenzugriff.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerFilesTests = class
  strict private
    /// <summary>Prüfling; gehört FFilesRef.</summary>
    FFiles: TAtlasTrackerFiles;
    /// <summary>Hält FFiles.</summary>
    FFilesRef: IAtlasTrackerFiles;
    /// <summary>Prüfling; gehört FShellRef.</summary>
    FShell: TAtlasTrackerShell;
    /// <summary>Hält FShell.</summary>
    FShellRef: IAtlasTrackerShell;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Abnahme: Ohne Anmeldung liest, schreibt und öffnet nichts (Regel 3 nach dem Abmelden).</summary>
    [Test]
    procedure WithoutInstallNothingHappens;
    /// <summary>Ohne Anmeldung meldet jeder Zugriff Misserfolg: nichts gelöscht, angelegt, gefunden oder geöffnet.
    /// </summary>
    [Test]
    procedure WithoutInstallEveryCallFails;
    [Test]
    procedure InstalledUntilUninstall;
    [Test]
    procedure JoinWithAndWithoutFolder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles;

type
  /// <summary>Shell, die nur mitschreibt.</summary>
  TAtlasRecordingShell = class(TInterfacedObject, IAtlasTrackerShell)
  private
    FOpened: string;
  public
    function Open(const ATarget: string): Boolean;
    function OpenFile(const AFileName: string): Boolean;
    function Reveal(const AFileName: string): Boolean;
    property Opened: string read FOpened;
  end;

{ TAtlasRecordingShell }

function TAtlasRecordingShell.Open(const ATarget: string): Boolean;
begin
  FOpened := FOpened + 'open:' + ATarget + ';';
  Result := True;
end;

function TAtlasRecordingShell.OpenFile(const AFileName: string): Boolean;
begin
  FOpened := FOpened + 'file:' + AFileName + ';';
  Result := True;
end;

function TAtlasRecordingShell.Reveal(const AFileName: string): Boolean;
begin
  FOpened := FOpened + 'reveal:' + AFileName + ';';
  Result := True;
end;

{ TAtlasTrackerFilesTests }

procedure TAtlasTrackerFilesTests.Setup;
begin
  FFiles := TAtlasTrackerFiles.Create;
  FFilesRef := FFiles;
  FShell := TAtlasTrackerShell.Create;
  FShellRef := FShell;
end;

procedure TAtlasTrackerFilesTests.TearDown;
begin
  FFiles := nil;
  FFilesRef := nil;
  FShell := nil;
  FShellRef := nil;
end;

procedure TAtlasTrackerFilesTests.WithoutInstallNothingHappens;
var
  mFiles: IAtlasTrackerFiles;
  mText: string;
  mData: TBytes;
  mCut: Boolean;
begin
  mFiles := FFiles;
  Assert.IsNotNull(mFiles);
  Assert.IsFalse(mFiles.FileExists(ParamStr(0)), 'die Testanwendung gibt es, aber ohne Anmeldung nicht');
  Assert.IsFalse(mFiles.ReadText(ParamStr(0), mText));
  Assert.AreEqual('', mText);
  Assert.IsFalse(mFiles.ReadTail(ParamStr(0), 0, mData, mCut));
  Assert.AreEqual(Integer(0), Integer(Length(mData)));
  Assert.IsFalse(mFiles.WriteText('x.json', '{}'));
  Assert.IsNull(mFiles.Lock('x.lock', 0));
  Assert.AreEqual('', mFiles.TempFolder);
  Assert.IsFalse(FShell.Open('https://example.com'));
end;

procedure TAtlasTrackerFilesTests.WithoutInstallEveryCallFails;
var
  mFiles: IAtlasTrackerFiles;
  mShell: IAtlasTrackerShell;
  mData: TBytes;
  mFolder: string;
begin
  mFiles := FFiles;
  mFolder := ExtractFileDir(ParamStr(0));
  Assert.IsFalse(mFiles.FolderExists(mFolder));
  mData := TBytes.Create(1);
  Assert.IsFalse(mFiles.ReadHead(ParamStr(0), 10, mData));
  Assert.AreEqual(Integer(0), Integer(Length(mData)));
  Assert.IsFalse(mFiles.ReplaceText('x.json', '{}'));
  Assert.IsFalse(mFiles.WriteBytes('x.bin', TBytes.Create(1, 2)));
  Assert.IsFalse(mFiles.DeleteFile(ParamStr(0)));
  Assert.IsFalse(mFiles.DeleteFolder(mFolder));
  Assert.IsFalse(mFiles.RemoveEmptyFolder(mFolder));
  Assert.IsFalse(mFiles.ForceFolder(mFolder));
  Assert.AreEqual(Integer(0), Integer(Length(mFiles.Files(mFolder, '*'))));
  Assert.AreEqual(Integer(0), Integer(Length(mFiles.Folders(mFolder))));
  Assert.AreEqual(Double(0), Double(mFiles.WriteTime(ParamStr(0))));
  Assert.AreEqual('', mFiles.Environment('PATH'));
  mShell := FShell;
  Assert.IsNotNull(mShell);
  Assert.IsFalse(mShell.OpenFile(ParamStr(0)));
  Assert.IsFalse(mShell.Reveal(ParamStr(0)));
end;

procedure TAtlasTrackerFilesTests.InstalledUntilUninstall;
var
  mShell: TAtlasRecordingShell;
  mRef: IAtlasTrackerShell;
begin
  mShell := TAtlasRecordingShell.Create;
  mRef := mShell;
  FFiles.Use(TAtlasTrackerLocalFiles.Create);
  FShell.Use(mRef);
  Assert.IsTrue(FFiles.FileExists(ParamStr(0)));
  Assert.IsTrue(FShell.Open('https://example.com'));
  FShell.Reveal('a.txt');
  Assert.AreEqual('open:https://example.com;reveal:a.txt;', mShell.Opened);
  FFiles.Use(nil);
  FShell.Use(nil);
  Assert.IsFalse(FFiles.FileExists(ParamStr(0)));
  Assert.IsFalse(FShell.Open('https://example.com'));
  Assert.AreEqual('open:https://example.com;reveal:a.txt;', mShell.Opened, 'nach dem Abmelden nicht mehr erreicht');
end;

procedure TAtlasTrackerFilesTests.JoinWithAndWithoutFolder;
begin
  Assert.AreEqual('a' + PathDelim + 'b.json', TAtlasTrackerFiles.Join('a', 'b.json'));
  Assert.AreEqual('a' + PathDelim + 'b.json', TAtlasTrackerFiles.Join('a' + PathDelim, 'b.json'));
  Assert.AreEqual('b.json', TAtlasTrackerFiles.Join('', 'b.json'));
end;

end.
