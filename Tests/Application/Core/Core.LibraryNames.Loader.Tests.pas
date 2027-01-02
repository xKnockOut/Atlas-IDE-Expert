/// <summary>Unit-Dateien und Namensindex der Bibliothek für die Anfragen des Editors (#4019, #4020): Der Aufbau beginnt
/// nach dem Index auch ohne Anfrage, vorher und bei abgeschalteter Einstellung nicht, und ein Laufwerk, das nicht
/// antwortet, hält keine Anfrage auf. Die Units liegen in einem Testordner, der Unit-Dateikatalog ist
/// gefälscht.</summary>
unit Core.LibraryNames.Loader.Tests;

interface

uses
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Common.Projects.Contract.UnitLookup,
  Core.LibraryNames.Loader;

type
  /// <summary>Aufbau und Abfrage über TCoreLibraryNameLoader mit gefälschtem Katalog.</summary>
  [TestFixture]
  TCoreLibraryNameLoaderTests = class
  private
    /// <summary>Testordner mit den Units.</summary>
    FFolder: string;
    /// <summary>Prüfling.</summary>
    FNames: TCoreLibraryNameLoader;
    /// <summary>Arbeitsbereich, den WorkspaceOf liefert.</summary>
    FWorkspace: TCoreLibraryWorkspace;
    /// <summary>Gibt das Lesen des Katalogs frei.</summary>
    FRelease: TEvent;
    /// <summary>FWorkspace für die Projektdatei und das aktive Projekt, sonst kein Arbeitsbereich.</summary>
    function WorkspaceOf(const AUri: string): TCoreLibraryWorkspace;
    /// <summary>Namen im fertigen Namensindex, mit Komma getrennt.</summary>
    function FoundNames(const AUri: string): string;
  public
    /// <summary>Legt Testordner, Units, Arbeitsbereich und Prüfling an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Prüfling frei und löscht den Testordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nach dem Symbolindex beginnt der Aufbau von selbst.</summary>
    [Test]
    procedure IndexFinishedBuildsWithoutRequest;
    /// <summary>#4338: Nach einem weiteren Indexaufbau stehen die neuen Namen einer aktualisierten Unit gleichen Namens
    /// im Namensindex.</summary>
    [Test]
    procedure IndexFinishedFollowsUpdatedUnits;
    /// <summary>Solange der Symbolindex lädt, startet auch eine Anfrage keinen Aufbau.</summary>
    [Test]
    procedure RequestBuildsOnlyAfterTheIndex;
    /// <summary>Mit index.libraryNames = false bleibt der Namensindex leer.</summary>
    [Test]
    procedure SwitchedOffStaysEmpty;
    /// <summary>Die Unit-Dateien der uses-Vervollständigung stammen aus dem Katalog.</summary>
    [Test]
    procedure UnitFilesComeFromTheCatalog;
    /// <summary>Antwortet ein Laufwerk nicht, kommt die Anfrage nach kurzer Wartezeit leer zurück.</summary>
    [Test]
    procedure SilentDriveBlocksNoRequest;
    /// <summary>Ohne Arbeitsbereich gibt es weder Unit-Dateien noch Namen.</summary>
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
    /// <inheritdoc/>
    function TryUnitFiles(out AFiles: TArray<TUnitFileEntry>): Boolean;
    /// <inheritdoc/>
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

{ TCoreLibraryNameLoaderTests }

procedure TCoreLibraryNameLoaderTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-shell-library-names-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Winapi.ShellAPI.pas'),
    'unit Winapi.ShellAPI; interface procedure ShellExecute; implementation end.');
  FRelease := TEvent.Create(nil, True, True, '');
  FWorkspace := Default(TCoreLibraryWorkspace);
  FWorkspace.Catalog := TFakeCatalog.Create(FFolder, FRelease);
  FWorkspace.CacheFile := TPath.Combine(FFolder, 'namen.atlasnames');
  FWorkspace.NamesEnabled := True;
  FWorkspace.IndexReady := True;
  FNames := TCoreLibraryNameLoader.Create(WorkspaceOf, nil);
end;

procedure TCoreLibraryNameLoaderTests.TearDown;
begin
  FreeAndNil(FNames);
  FWorkspace := Default(TCoreLibraryWorkspace);
  FreeAndNil(FRelease);
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TCoreLibraryNameLoaderTests.WorkspaceOf(const AUri: string): TCoreLibraryWorkspace;
begin
  Result := Default(TCoreLibraryWorkspace);
  if (AUri = cUri) or (AUri = '') then
  begin
    Result := FWorkspace;
  end;
end;

function TCoreLibraryNameLoaderTests.FoundNames(const AUri: string): string;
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

procedure TCoreLibraryNameLoaderTests.IndexFinishedBuildsWithoutRequest;
begin
  FNames.IndexFinished;
  FNames.WaitIdle;
  Assert.IsTrue(TFile.Exists(FWorkspace.CacheFile), 'aufgebaut und gespeichert');
  Assert.AreEqual('ShellExecute', FoundNames(cUri));
end;

procedure TCoreLibraryNameLoaderTests.IndexFinishedFollowsUpdatedUnits;
begin
  FNames.IndexFinished;
  Assert.AreEqual('ShellExecute', FoundNames(cUri));
  TFile.WriteAllText(TPath.Combine(FFolder, 'Winapi.ShellAPI.pas'),
    'unit Winapi.ShellAPI; interface procedure ShellExecute; procedure ShellNeu; implementation end.');
  FNames.IndexFinished;
  Assert.AreEqual('ShellExecute,ShellNeu', FoundNames(cUri));
end;

procedure TCoreLibraryNameLoaderTests.RequestBuildsOnlyAfterTheIndex;
begin
  FWorkspace.IndexReady := False;
  FNames.NamesFor(cUri);
  Assert.AreEqual('', FoundNames(cUri), 'Index noch im Aufbau');
  FWorkspace.IndexReady := True;
  FNames.NamesFor(cUri);
  Assert.AreEqual('ShellExecute', FoundNames(cUri));
end;

procedure TCoreLibraryNameLoaderTests.SwitchedOffStaysEmpty;
begin
  FWorkspace.NamesEnabled := False;
  FNames.IndexFinished;
  Assert.AreEqual('', FoundNames(cUri));
  Assert.IsFalse(TFile.Exists(FWorkspace.CacheFile));
end;

procedure TCoreLibraryNameLoaderTests.UnitFilesComeFromTheCatalog;
var
  mFiles: TArray<TUnitFileEntry>;
begin
  FNames.UnitFilesFor(cUri);
  FNames.WaitIdle;
  mFiles := FNames.UnitFilesFor(cUri);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('Winapi.ShellAPI', mFiles[1].UnitName);
end;

procedure TCoreLibraryNameLoaderTests.SilentDriveBlocksNoRequest;
begin
  FRelease.ResetEvent;
  FNames.IndexFinished;
  // Beide Anfragen kehren zurück, obwohl das Lesen noch steht.
  Assert.AreEqual(0, Integer(Length(FNames.UnitFilesFor(cUri))));
  Assert.AreEqual(0, Integer(Length(FNames.NamesFor(cUri).Entries)));
  FRelease.SetEvent;
  Assert.AreEqual('ShellExecute', FoundNames(cUri));
end;

procedure TCoreLibraryNameLoaderTests.WithoutWorkspaceNothing;
begin
  Assert.AreEqual(0, Integer(Length(FNames.UnitFilesFor('file:///C:/Fremd.pas'))));
  Assert.AreEqual(0, Integer(Length(FNames.NamesFor('file:///C:/Fremd.pas').Entries)));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreLibraryNameLoaderTests);

end.
