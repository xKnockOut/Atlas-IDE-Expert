unit Shell.Composition.LibraryNames.Tests;

// Unit-Dateien und Namensindex der Bibliothek für die Anfragen des Editors (#4019, #4020): Der Aufbau beginnt nach
// dem Index auch ohne Anfrage, vorher und bei abgeschalteter Einstellung nicht, und ein Laufwerk, das nicht
// antwortet, hält keine Anfrage auf. Die Units liegen in einem Testordner, der Unit-Dateikatalog ist gefälscht.

interface

uses
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Common.Projects.Contract.UnitLookup,
  Shell.Composition.LibraryNames;

type
  [TestFixture]
  TShellLibraryNamesTests = class
  private
    FFolder: string;
    FNames: TShellLibraryNames;
    FWorkspace: TShellLibraryWorkspace;
    /// <summary>Gibt das Lesen des Katalogs frei.</summary>
    FRelease: TEvent;
    /// <summary>FWorkspace für die Projektdatei und das aktive Projekt, sonst kein Arbeitsbereich.</summary>
    function WorkspaceOf(const AUri: string): TShellLibraryWorkspace;
    /// <summary>Namen im fertigen Namensindex, mit Komma getrennt.</summary>
    function FoundNames(const AUri: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IndexFinishedBuildsWithoutRequest;
    [Test]
    procedure RequestBuildsOnlyAfterTheIndex;
    [Test]
    procedure SwitchedOffStaysEmpty;
    [Test]
    procedure UnitFilesComeFromTheCatalog;
    [Test]
    procedure SilentDriveBlocksNoRequest;
    [Test]
    procedure WithoutWorkspaceNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Contract;

const
  cUri = 'file:///C:/Projekt/Haupt.pas';

type
  /// <summary>Katalog mit einer Projekt- und einer Bibliotheks-Unit; das Lesen wartet auf ein Ereignis.</summary>
  TFakeCatalog = class(TInterfacedObject, IUnitFileCatalog)
  private
    FFolder: string;
    FRelease: TEvent;
    FReady: Boolean;
  public
    /// <summary>Units in AFolder; ARelease gibt das Lesen frei.</summary>
    constructor Create(const AFolder: string; ARelease: TEvent);
    function TryUnitFiles(out AFiles: TArray<TUnitFileEntry>): Boolean;
    procedure ReadUnitFiles(const ACancelled: TUnitFilesCancelled);
  end;

{ TFakeCatalog }

constructor TFakeCatalog.Create(const AFolder: string; ARelease: TEvent);
begin
  inherited Create;
  FFolder := AFolder;
  FRelease := ARelease;
end;

function TFakeCatalog.TryUnitFiles(out AFiles: TArray<TUnitFileEntry>): Boolean;
begin
  AFiles := nil;
  Result := FReady;
  if not Result then
  begin
    Exit;
  end;
  SetLength(AFiles, 2);
  AFiles[0].UnitName := 'Haupt';
  AFiles[0].FileName := TPath.Combine(FFolder, 'Haupt.pas');
  AFiles[1].UnitName := 'Winapi.ShellAPI';
  AFiles[1].FileName := TPath.Combine(FFolder, 'Winapi.ShellAPI.pas');
  AFiles[1].Library_ := True;
end;

procedure TFakeCatalog.ReadUnitFiles(const ACancelled: TUnitFilesCancelled);
var
  mCancelled: Boolean;
begin
  mCancelled := False;
  while (FRelease.WaitFor(5) <> wrSignaled) and not mCancelled do
  begin
    mCancelled := ACancelled();
  end;
  FReady := not mCancelled;
end;

{ TShellLibraryNamesTests }

procedure TShellLibraryNamesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-shell-library-names-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Winapi.ShellAPI.pas'),
    'unit Winapi.ShellAPI; interface procedure ShellExecute; implementation end.');
  FRelease := TEvent.Create(nil, True, True, '');
  FWorkspace := Default(TShellLibraryWorkspace);
  FWorkspace.Catalog := TFakeCatalog.Create(FFolder, FRelease);
  FWorkspace.CacheFile := TPath.Combine(FFolder, 'namen.atlasnames');
  FWorkspace.NamesEnabled := True;
  FWorkspace.IndexReady := True;
  FNames := TShellLibraryNames.Create(WorkspaceOf, nil);
end;

procedure TShellLibraryNamesTests.TearDown;
begin
  FreeAndNil(FNames);
  FWorkspace := Default(TShellLibraryWorkspace);
  FreeAndNil(FRelease);
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TShellLibraryNamesTests.WorkspaceOf(const AUri: string): TShellLibraryWorkspace;
begin
  Result := Default(TShellLibraryWorkspace);
  if (AUri = cUri) or (AUri = '') then
  begin
    Result := FWorkspace;
  end;
end;

function TShellLibraryNamesTests.FoundNames(const AUri: string): string;
var
  mNames: TLibraryNames;
  mEntry: TLibraryNameEntry;
begin
  Result := '';
  FNames.WaitIdle;
  mNames := FNames.NamesFor(AUri);
  for mEntry in mNames.Entries do
  begin
    Result := Result + ',' + mNames.Units[mEntry.UnitPos].Names[mEntry.NamePos].Name;
  end;
  Delete(Result, 1, 1);
end;

procedure TShellLibraryNamesTests.IndexFinishedBuildsWithoutRequest;
begin
  FNames.IndexFinished;
  FNames.WaitIdle;
  Assert.IsTrue(TFile.Exists(FWorkspace.CacheFile), 'aufgebaut und gespeichert');
  Assert.AreEqual('ShellExecute', FoundNames(cUri));
end;

procedure TShellLibraryNamesTests.RequestBuildsOnlyAfterTheIndex;
begin
  FWorkspace.IndexReady := False;
  FNames.NamesFor(cUri);
  Assert.AreEqual('', FoundNames(cUri), 'Index noch im Aufbau');
  FWorkspace.IndexReady := True;
  FNames.NamesFor(cUri);
  Assert.AreEqual('ShellExecute', FoundNames(cUri));
end;

procedure TShellLibraryNamesTests.SwitchedOffStaysEmpty;
begin
  FWorkspace.NamesEnabled := False;
  FNames.IndexFinished;
  Assert.AreEqual('', FoundNames(cUri));
  Assert.IsFalse(TFile.Exists(FWorkspace.CacheFile));
end;

procedure TShellLibraryNamesTests.UnitFilesComeFromTheCatalog;
var
  mFiles: TArray<TUnitFileEntry>;
begin
  FNames.UnitFilesFor(cUri);
  FNames.WaitIdle;
  mFiles := FNames.UnitFilesFor(cUri);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('Winapi.ShellAPI', mFiles[1].UnitName);
end;

procedure TShellLibraryNamesTests.SilentDriveBlocksNoRequest;
begin
  FRelease.ResetEvent;
  FNames.IndexFinished;
  // Beide Anfragen kehren zurück, obwohl das Lesen noch steht.
  Assert.AreEqual(0, Integer(Length(FNames.UnitFilesFor(cUri))));
  Assert.AreEqual(0, Integer(Length(FNames.NamesFor(cUri).Entries)));
  FRelease.SetEvent;
  Assert.AreEqual('ShellExecute', FoundNames(cUri));
end;

procedure TShellLibraryNamesTests.WithoutWorkspaceNothing;
begin
  Assert.AreEqual(0, Integer(Length(FNames.UnitFilesFor('file:///C:/Fremd.pas'))));
  Assert.AreEqual(0, Integer(Length(FNames.NamesFor('file:///C:/Fremd.pas').Entries)));
end;

initialization
  TDUnitX.RegisterTestFixture(TShellLibraryNamesTests);

end.
