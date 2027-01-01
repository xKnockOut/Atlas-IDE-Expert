/// <summary>Fenster „Kein Quelltext“ (#869): sammelt in der IDE die Tatsachen (Ordner, Modul, Quelltext der Bibliothek)
/// für die Entscheidung.</summary>
/// <remarks>
/// Fenster „Kein Quelltext“ (#869): sammelt in der IDE die Tatsachen für TAtlasDebugLogic.StopLogic.NoSource.Decide.
/// - Ordner: gemerkte Ordner des Projekts (Quelltext suchen …), Suchpfad des
///   Projekts, Bibliothekspfad der IDE (mit $(…) wie die IDE), dazu
///   $(BDS)\source mit Unterordnern für die PAS der Bibliothek.
/// - Modul im Windows-Ordner: &lt;Modul&gt;.dll bzw. .exe in System32/SysWOW64.
/// - DCU aus der Bibliothek: unter $(BDSLIB).
/// - Debug-DCUs: DCC_DebugDCUs der Konfiguration beim Start.
/// - {$D-}: aus dem gefundenen Quelltext.
/// Gemerkte Ordner je Projekt in %LOCALAPPDATA%\Atlas\debug-source-folders.json.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.NoSourceFacts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Contract.NoSource,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeNoSourceFacts = class
  private
    FDebug: TAtlasDebugContext;
  public const
    cFolderFileName = 'debug-source-folders.json';
    cFoldersPerProject = 20;
  private
    /// <summary>Gemerkte Ordner je Projekt; nil vor dem ersten Zugriff.</summary>
    FFolders: IAtlasExpressionStore;
    /// <summary>Ablage der gemerkten Ordner, gelesen; beim ersten Aufruf angelegt.</summary>
    function FolderStore: IAtlasExpressionStore;
    /// <summary>Ordner, in denen Atlas den Quelltext sucht: gemerkte des Projekts, Projektordner, Suchpfad und
    /// Bibliothekspfad.</summary>
    function Folders: TArray<string>;
    /// <summary>Ordner lib der Delphi-Installation; leer ohne IDE-Dienste.</summary>
    class function LibraryFolder: string; static;
    /// <summary>Pfad von AUnit.pas unter $(BDS)\source mit Unterordnern; leer, wenn nicht gefunden.</summary>
    class function FindLibrarySource(const AUnit: string): string; static;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Vergisst die gemerkten Ordner.</summary>
    procedure Release;
    /// <summary>Tatsachen zur Kopfzeile AHeader des obersten Rahmens.</summary>
    function Collect(const AHeader: string): TAtlasNoSourceFacts;
    /// <summary>Ordner AFolder für das aktuelle Projekt merken.</summary>
    procedure RememberFolder(const AFolder: string);
  end;

implementation

uses
  System.IOUtils,
  ToolsAPI,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.IDE.Debugger.Debug.Contract.Unavailable,
  Atlas.Text.Files;

const
  cFoldersWhat = 'debug source folders';
  cDebugDcusOption = 'DCC_DebugDCUs';

function FileExistsFunc: TFunc<string, Boolean>;
begin
  Result :=
    function(APath: string): Boolean
    begin
      Result := FileExists(APath);
    end;
end;

{ TAtlasIdeNoSourceFacts }

constructor TAtlasIdeNoSourceFacts.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeNoSourceFacts.FolderStore: IAtlasExpressionStore;
begin
  if FFolders = nil then
  begin
    FFolders := FDebug.ValueLogic.Dialogs.NewStore(cFolderFileName, cFoldersWhat, cFoldersPerProject);
    FFolders.Load;
  end;
  Result := FFolders;
end;

function TAtlasIdeNoSourceFacts.Folders: TArray<string>;
var
  mProject: IOTAProject;
  mContext: TAtlasProjectContext;
  mMacros: TAtlasPathMacros;
  mVariable: TAtlasPathVariable;
  mSkipped: TArray<string>;
  mFolder: string;
begin
  Result := FolderStore.Items(FDebug.CurrentProject.FileName);
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    Exit;
  end;
  mContext := FDebug.Host.ReadContext(mProject);
  if mContext.Project = '' then
  begin
    Exit;
  end;
  mMacros := FDebug.Host.Macros(mContext);
  mVariable := mMacros.Variable();
  mSkipped := nil;
  mFolder := ExtractFileDir(mContext.Project);
  Result := Result + [mFolder] + TAtlasPathExpansion.ExpandPaths(mContext.SearchPaths, mFolder, mVariable, mSkipped) +
    TAtlasPathExpansion.ExpandPaths(mContext.LibraryPaths, mFolder, mVariable, mSkipped);
end;

class function TAtlasIdeNoSourceFacts.LibraryFolder: string;
var
  mServices: IOTAServices;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result := TPath.Combine(mServices.GetRootDirectory, 'lib');
  end;
end;

class function TAtlasIdeNoSourceFacts.FindLibrarySource(const AUnit: string): string;
var
  mServices: IOTAServices;
  mFiles: TArray<string>;
begin
  Result := '';
  if (AUnit = '') or not Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Exit;
  end;
  try
    mFiles := TDirectory.GetFiles(TPath.Combine(mServices.GetRootDirectory, 'source'), AUnit + '.pas',
      TSearchOption.soAllDirectories);
  except
    // Ordner fehlt oder ist nicht lesbar: ohne Quelltext der Bibliothek.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      mFiles := nil;
    end;
  end;
  if Length(mFiles) > 0 then
  begin
    Result := mFiles[0];
  end;
end;

procedure TAtlasIdeNoSourceFacts.Release;
begin
  FFolders := nil;
end;

function TAtlasIdeNoSourceFacts.Collect(const AHeader: string): TAtlasNoSourceFacts;
var
  mPlace: TAtlasNoSourcePlace;
  mLibrary: string;
begin
  Result := Default(TAtlasNoSourceFacts);
  mPlace := FDebug.StopLogic.NoSource.ParsePlace(AHeader);
  Result.Place := mPlace;
  Result.SystemModule := FDebug.StopLogic.NoSource.IsSystemModule(mPlace.Module);
  if Result.SystemModule then
  begin
    Exit;
  end;
  FDebug.StopLogic.NoSource.Locate(mPlace, Folders, FileExistsFunc(), Result);
  mLibrary := LibraryFolder;
  Result.LibraryUnit := (Result.DcuPath <> '') and (mLibrary <> '') and
    FDebug.StopLogic.NoSource.IsUnder(Result.DcuPath, [mLibrary]);
  if Result.LibraryUnit and (Result.PasPath = '') then
  begin
    Result.PasPath := FindLibrarySource(Result.UnitName);
  end;
  Result.DebugDcus := FDebug.ValueLogic.Unavailable.OptionOn(FDebug.Session.Launch.Value(cDebugDcusOption),
    False);
  if Result.PasPath <> '' then
  begin
    Result.DebugInfoOff := FDebug.StopLogic.NoSource.SourceDebugInfoOff(Result.PasPath);
  end;
end;

procedure TAtlasIdeNoSourceFacts.RememberFolder(const AFolder: string);
begin
  FolderStore.Add(FDebug.CurrentProject.FileName, ExcludeTrailingPathDelimiter(AFolder));
end;

end.
