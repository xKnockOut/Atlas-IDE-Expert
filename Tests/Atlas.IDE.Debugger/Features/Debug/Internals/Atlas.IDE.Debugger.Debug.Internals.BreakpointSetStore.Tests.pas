unit Atlas.IDE.Debugger.Debug.Internals.BreakpointSetStore.Tests;

// Ablage der Haltepunkt-Sätze (#586): laden in fester Reihenfolge, unbrauchbare Dateien nennen, speichern und löschen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBreakpointSetStoreTests = class
  private
    FFolder: string;
    FStore: IAtlasBreakpointSetStore;
    /// <summary>Speichert einen Satz ohne Einträge.</summary>
    procedure SaveNamed(const AName, ABranch: string);
    /// <summary>Pfad der Satzdatei AFileName im Testordner.</summary>
    function SetFile(const AFileName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadWithoutFolderIsEmpty;
    [Test]
    procedure SaveAndLoadSortedByFile;
    [Test]
    procedure EntriesKeepTheirFile;
    [Test]
    procedure UnusableFilesAreNamed;
    [Test]
    procedure DeleteRemovesFile;
    [Test]
    procedure DeleteTouchesOnlyTheReadFile;
    [Test]
    procedure DeleteFindsRenamedFile;
    [Test]
    procedure SaveReportsReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSetStore,
  Atlas.Tests.TempFolder;

{ TAtlasBreakpointSetStoreTests }

procedure TAtlasBreakpointSetStoreTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSetStore' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
  FStore := TAtlasBreakpointSetStore.Create(FFolder);
end;

procedure TAtlasBreakpointSetStoreTests.TearDown;
begin
  FStore := nil;
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasBreakpointSetStoreTests.SaveNamed(const AName, ABranch: string);
var
  mSet: TAtlasBreakpointSet;
  mError: string;
begin
  mSet := Default(TAtlasBreakpointSet);
  mSet.Name := AName;
  mSet.Branch := ABranch;
  Assert.IsTrue(FStore.Save(mSet, mError), mError);
  Assert.AreEqual('', mError);
end;

function TAtlasBreakpointSetStoreTests.SetFile(const AFileName: string): string;
begin
  Result := TPath.Combine(FFolder, '.atlas' + PathDelim + 'breakpoints' + PathDelim + AFileName);
end;

procedure TAtlasBreakpointSetStoreTests.LoadWithoutFolderIsEmpty;
var
  mUnusable: TArray<string>;
begin
  Assert.AreEqual(0, Integer(Length(FStore.Load(mUnusable))));
  Assert.AreEqual(0, Integer(Length(mUnusable)));
end;

procedure TAtlasBreakpointSetStoreTests.SaveAndLoadSortedByFile;
var
  mSets: TAtlasBreakpointSetList;
  mUnusable: TArray<string>;
begin
  SaveNamed('Import', 'main');
  SaveNamed('Export', '');
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, '.atlas' + PathDelim + 'breakpoints' + PathDelim +
    'Import.json')));
  mSets := FStore.Load(mUnusable);
  Assert.AreEqual(2, Integer(Length(mSets)));
  Assert.AreEqual('Export', mSets[0].Name);
  Assert.AreEqual('Import', mSets[1].Name);
  Assert.AreEqual('main', mSets[1].Branch);
end;

procedure TAtlasBreakpointSetStoreTests.EntriesKeepTheirFile;
var
  mSet: TAtlasBreakpointSet;
  mSets: TAtlasBreakpointSetList;
  mUnusable: TArray<string>;
  mError: string;
begin
  mSet := Default(TAtlasBreakpointSet);
  mSet.Name := 'Import';
  mSet.Entries := [TAtlasBreakpointSets.Capture(TPath.Combine(FFolder, 'Kunden.pas'), 'unit Kunden;', 0,
    TAtlasBreakpointProps.Default)];
  Assert.IsTrue(FStore.Save(mSet, mError), mError);
  mSets := FStore.Load(mUnusable);
  Assert.AreEqual(1, Integer(Length(mSets[0].Entries)));
  Assert.AreEqual(mSet.Entries[0].FileName, mSets[0].Entries[0].FileName);
end;

procedure TAtlasBreakpointSetStoreTests.UnusableFilesAreNamed;
var
  mSets: TAtlasBreakpointSetList;
  mUnusable: TArray<string>;
begin
  SaveNamed('Import', '');
  TFile.WriteAllText(TPath.Combine(FFolder, '.atlas' + PathDelim + 'breakpoints' + PathDelim + 'Alt.json'),
    'kein JSON');
  mSets := FStore.Load(mUnusable);
  Assert.AreEqual(1, Integer(Length(mSets)));
  Assert.AreEqual(1, Integer(Length(mUnusable)));
  Assert.AreEqual('Alt', mUnusable[0]);
end;

procedure TAtlasBreakpointSetStoreTests.DeleteRemovesFile;
var
  mSets: TAtlasBreakpointSetList;
  mUnusable: TArray<string>;
  mError: string;
begin
  SaveNamed('Import', '');
  mSets := FStore.Load(mUnusable);
  Assert.IsTrue(FStore.Delete(mSets[0], mError), mError);
  Assert.AreEqual(0, Integer(Length(FStore.Load(mUnusable))));
end;

procedure TAtlasBreakpointSetStoreTests.DeleteTouchesOnlyTheReadFile;
var
  mSets: TAtlasBreakpointSetList;
  mUnusable: TArray<string>;
  mForeign, mError: string;
begin
  mForeign := TPath.Combine(FFolder, 'package.json');
  TFile.WriteAllText(mForeign, '{}');
  SaveNamed('Import', '');
  TFile.WriteAllText(SetFile('Fremd.json'), '{"format": 1, "name": "../../package"}');
  mSets := FStore.Load(mUnusable);
  Assert.AreEqual(2, Integer(Length(mSets)));
  Assert.AreEqual('Fremd', mSets[0].Name, 'untauglicher Name: Name der Datei');
  Assert.IsTrue(FStore.Delete(mSets[0], mError), mError);
  Assert.IsTrue(TFile.Exists(mForeign), 'Datei außerhalb des Ordners bleibt');
  Assert.IsFalse(TFile.Exists(SetFile('Fremd.json')));
  Assert.IsTrue(TFile.Exists(SetFile('Import.json')));
end;

procedure TAtlasBreakpointSetStoreTests.DeleteFindsRenamedFile;
var
  mSets: TAtlasBreakpointSetList;
  mUnusable: TArray<string>;
  mError: string;
begin
  SaveNamed('Import', '');
  TFile.Move(SetFile('Import.json'), SetFile('Umbenannt.json'));
  mSets := FStore.Load(mUnusable);
  Assert.AreEqual('Import', mSets[0].Name);
  Assert.IsTrue(FStore.Delete(mSets[0], mError), mError);
  Assert.IsFalse(TFile.Exists(SetFile('Umbenannt.json')));
end;

procedure TAtlasBreakpointSetStoreTests.SaveReportsReason;
var
  mStore: IAtlasBreakpointSetStore;
  mSet: TAtlasBreakpointSet;
  mFile, mError: string;
begin
  // Eine Datei steht dort, wo der Projektordner sein müsste.
  mFile := TPath.Combine(FFolder, 'belegt');
  TFile.WriteAllText(mFile, '');
  mStore := TAtlasBreakpointSetStore.Create(mFile);
  mSet := Default(TAtlasBreakpointSet);
  mSet.Name := 'Import';
  Assert.IsFalse(mStore.Save(mSet, mError));
  Assert.AreNotEqual('', mError);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakpointSetStoreTests);

end.
