/// <summary>Unit-Dateien (#4019) und Namensindex der Bibliothek (#4020) für die Anfragen des Editors, beides im
/// Hintergrund gelesen.</summary>
/// <remarks>
/// Host-Rolle Core: verbindet den Unit-Dateikatalog des Arbeitsbereichs (TUnitFileLoader) mit dem Namensindex der
/// Bibliothek (TLibraryNameStore) und gibt beide an die Anfragen weiter.
/// - Kein Laufwerk hält eine Anfrage auf: Die uses-Vervollständigung wartet beim ersten Mal kurz auf den Katalog, der
///   Namensindex gar nicht.
/// - Nach dem Aufbau des Symbolindex (IndexFinished) liest er beides für das aktive Projekt vor.</remarks>
unit Core.LibraryNames.Loader;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Index.LibraryNameStore,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.UnitFileLoader;

type
  /// <summary>Was die Bibliothek vom Arbeitsbereich einer Datei braucht.</summary>
  TCoreLibraryWorkspace = record
    /// <summary>nil ohne Arbeitsbereich oder solange das Projekt nicht geladen ist.</summary>
    Catalog: IUnitFileCatalog;
    /// <summary>Symbole der Bibliothek nach Plattform und Delphi-Version des Projekts; sie bestimmen die bedingten
    /// Zweige.</summary>
    Defines: TArray<string>;
    /// <summary>Cache-Datei des Namensindex zu Defines; '' = ohne.</summary>
    CacheFile: string;
    /// <summary>index.libraryNames an und index.libraryPaths aus (sonst stehen alle Namen schon im Index).</summary>
    NamesEnabled: Boolean;
    /// <summary>Alle Stufen des Symbolindex sind durch.</summary>
    IndexReady: Boolean;
    /// <summary>Antwort auf Declared(X) in Direktiven; nil = unbekannt.</summary>
    Declared: TDeclaredFunc;
  end;

  /// <summary>Lage des Arbeitsbereichs der Datei AUri; '' = das aktive Projekt.</summary>
  TCoreLibraryWorkspaceFunc = reference to function(const AUri: string): TCoreLibraryWorkspace;

  /// <summary>Unit-Dateien und Namensindex der Bibliothek.</summary>
  TCoreLibraryNameLoader = class
  private const
    /// <summary>So lange wartet die uses-Vervollständigung höchstens auf den Katalog: Lokale Ordner sind in dieser
    /// Zeit gelesen.</summary>
    cUnitFilesWaitMs = 200;
  private
    FWorkspaceOf: TCoreLibraryWorkspaceFunc;
    FLoader: TUnitFileLoader;
    FStore: TLibraryNameStore;
    /// <summary>Schützt FEntries und FFiles.</summary>
    FLock: TObject;
    /// <summary>Zuletzt umgewandelter Unit-Dateikatalog und seine Bibliotheks-Units: Jede Anfrage bekommt dieselbe
    /// Liste, solange der Katalog gilt.</summary>
    FEntries: TArray<TUnitFileEntry>;
    FFiles: TArray<TLibraryNameFile>;
    /// <summary>Bibliotheks-Units aus dem Unit-Dateikatalog AEntries; dieselbe Liste für denselben Katalog.</summary>
    function LibraryFilesOf(const AEntries: TArray<TUnitFileEntry>): TArray<TLibraryNameFile>;
    /// <summary>Quelle des Namensindex: die Bibliotheks-Units aus AEntries, Symbole und Cache-Datei von AWorkspace.
    /// </summary>
    function SourceOf(const AWorkspace: TCoreLibraryWorkspace; const AEntries: TArray<TUnitFileEntry>):
      TLibraryNameSource;
  public
    /// <summary>ALogger darf nil sein.</summary>
    constructor Create(const AWorkspaceOf: TCoreLibraryWorkspaceFunc; const ALogger: ILogger);
    /// <summary>Bricht Lesen und Aufbau ab und wartet auf beide.</summary>
    destructor Destroy; override;
    /// <summary>Unit-Dateien für die uses-Vervollständigung in AUri; leer, solange die Ordner nicht gelesen sind.
    /// </summary>
    function UnitFilesFor(const AUri: string): TArray<TUnitFileEntry>;
    /// <summary>Namensindex der Bibliothek für AUri; leer, wenn abgeschaltet oder noch nicht aufgebaut. Startet den
    /// Aufbau nach allen Stufen des Symbolindex und wartet nie.</summary>
    function NamesFor(const AUri: string): TLibraryNames;
    /// <summary>Der Symbolindex ist aufgebaut: liest die Unit-Dateien des aktiven Projekts vor und baut dann den
    /// Namensindex auf; einen fertigen gleicht er mit geänderten Dateien ab. Wartet nicht.</summary>
    procedure IndexFinished;
    /// <summary>Die Cache-Dateien werden gleich gelöscht: Der nächste Aufbau liest alles neu, bis dahin gilt der alte
    /// Stand.</summary>
    procedure Forget;
    /// <summary>Wartet, bis Lesen und Aufbau fertig sind.</summary>
    procedure WaitIdle;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.AtomicFile,
  Core.Workspace.Listings;

/// <summary>Protokollzeile an ALogger; ohne ALogger nichts.</summary>
procedure Report(const ALogger: ILogger; const AMessage: string);
begin
  if ALogger <> nil then
  begin
    ALogger.Info(AMessage);
  end;
end;

/// <summary>Schreibt die Cache-Datei des Namensindex; False bei Fehler (Warnung an ALogger).</summary>
function WriteCache(const AFileName, AText: string; const ALogger: ILogger): Boolean;
begin
  // Ohne Cache-Datei bleibt der Namensindex im Speicher gültig; der nächste Start liest dann neu.
  try
    Result := ForceDirectories(ExtractFileDir(AFileName));
    if Result then
    begin
      TAtomicFile.WriteText(AFileName, AText, TEncoding.UTF8);
    end;
  except
    on E: Exception do
    begin
      Result := False;
      if ALogger <> nil then
      begin
        ALogger.Warning('index stage=libraryNames cache not written: ' + E.Message);
      end;
    end;
  end;
end;

/// <summary>Dateizugriff und Protokoll des Namensindex.</summary>
function StoreSetup(const ALogger: ILogger): TLibraryNameStoreSetup;
begin
  Result.Io.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      // Cache-Datei, die WriteCache als UTF-8 schreibt.
      Result := TCoreFileAccess.ReadText(AFileName, nil, AText);
    end;
  Result.Io.FileStat :=
    function(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean
    begin
      Result := TCoreFileAccess.Stat(AFileName, AStamp, ASize);
    end;
  Result.WriteText :=
    function(const AFileName, AText: string): Boolean
    begin
      Result := WriteCache(AFileName, AText, ALogger);
    end;
  Result.RetryMs := TLibraryNameStore.cRetryMs;
  Result.Log :=
    procedure(const AMessage: string)
    begin
      Report(ALogger, AMessage);
    end;
end;

{ TCoreLibraryNameLoader }

constructor TCoreLibraryNameLoader.Create(const AWorkspaceOf: TCoreLibraryWorkspaceFunc; const ALogger: ILogger);
begin
  inherited Create;
  FWorkspaceOf := AWorkspaceOf;
  FLock := TObject.Create;
  FStore := TLibraryNameStore.Create(StoreSetup(ALogger));
  FLoader := TUnitFileLoader.Create(
    procedure(const AMessage: string)
    begin
      Report(ALogger, AMessage);
    end);
end;

destructor TCoreLibraryNameLoader.Destroy;
begin
  // Zuerst der Katalog: Sein Ende startet sonst noch einen Aufbau.
  FreeAndNil(FLoader);
  FreeAndNil(FStore);
  FreeAndNil(FLock);
  inherited Destroy;
end;

function TCoreLibraryNameLoader.LibraryFilesOf(const AEntries: TArray<TUnitFileEntry>): TArray<TLibraryNameFile>;
begin
  System.TMonitor.Enter(FLock);
  try
    if (Pointer(AEntries) <> Pointer(FEntries)) or (FFiles = nil) then
    begin
      FEntries := AEntries;
      FFiles := TLibraryNameIndex.FilesOf(AEntries);
    end;
    Result := FFiles;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreLibraryNameLoader.SourceOf(const AWorkspace: TCoreLibraryWorkspace;
  const AEntries: TArray<TUnitFileEntry>): TLibraryNameSource;
begin
  Result.Files := LibraryFilesOf(AEntries);
  Result.Defines := AWorkspace.Defines;
  Result.Declared := AWorkspace.Declared;
  Result.CacheFile := AWorkspace.CacheFile;
end;

function TCoreLibraryNameLoader.UnitFilesFor(const AUri: string): TArray<TUnitFileEntry>;
begin
  Result := FLoader.Files(FWorkspaceOf(AUri).Catalog, cUnitFilesWaitMs);
end;

function TCoreLibraryNameLoader.NamesFor(const AUri: string): TLibraryNames;
var
  mWorkspace: TCoreLibraryWorkspace;
begin
  Result := Default(TLibraryNames);
  mWorkspace := FWorkspaceOf(AUri);
  if mWorkspace.NamesEnabled and (mWorkspace.Catalog <> nil) then
  begin
    // Ohne gelesenen Katalog und während des Indexaufbaus kommt der fertige Stand, falls es einen gibt.
    Result := FStore.Current(SourceOf(mWorkspace, FLoader.Files(mWorkspace.Catalog, 0)), mWorkspace.IndexReady);
  end;
end;

procedure TCoreLibraryNameLoader.IndexFinished;
var
  mWorkspace: TCoreLibraryWorkspace;
begin
  mWorkspace := FWorkspaceOf('');
  FLoader.Load(mWorkspace.Catalog,
    procedure(const AFiles: TArray<TUnitFileEntry>)
    begin
      if mWorkspace.NamesEnabled then
      begin
        // Auch ein fertiger Stand: Eine aktualisierte Komponente behält oft alle Dateinamen.
        FStore.Refresh(SourceOf(mWorkspace, AFiles));
      end;
    end);
end;

procedure TCoreLibraryNameLoader.Forget;
begin
  FStore.Forget;
end;

procedure TCoreLibraryNameLoader.WaitIdle;
begin
  FLoader.WaitIdle;
  FStore.WaitIdle;
end;

end.
