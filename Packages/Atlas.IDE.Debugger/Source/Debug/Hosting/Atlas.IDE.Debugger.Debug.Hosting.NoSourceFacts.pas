/// <summary>Fenster „Kein Quelltext“ (#869): sammelt in der IDE die Tatsachen (Ordner, Modul, Quelltext der Bibliothek)
/// für die Entscheidung.</summary>
/// <remarks>
/// Fenster „Kein Quelltext“ (#869): sammelt in der IDE die Tatsachen für
/// TAtlasDebugNoSourceSlot.Get.Decide.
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
  Atlas.IDE.Debugger.Debug.Contract.NoSource;

type
  TAtlasIdeNoSourceFacts = class
  public const
    cFolderFileName = 'debug-source-folders.json';
    cFoldersPerProject = 20;
  private class var
    FFolders: IAtlasExpressionHistory;
    FFoldersKept: Boolean;
    /// <summary>Gemerkte Ordner des Projekts für „Quelltext suchen …“; beim ersten Aufruf aus der Datei
    /// geladen.</summary>
    class function Folders: TArray<string>; static;
    /// <summary>Ordner lib der Delphi-Installation; leer ohne IDE-Dienste.</summary>
    class function LibraryFolder: string; static;
    /// <summary>Liegt das Modul AModule (ohne Endung) im Windows-Ordner?</summary>
    class function IsSystemModule(const AModule: string): Boolean; static;
    /// <summary>Pfad von AUnit.pas unter $(BDS)\source mit Unterordnern; leer, wenn nicht gefunden.</summary>
    class function FindLibrarySource(const AUnit: string): string; static;
  public
    /// <summary>Vergisst die gemerkten Ordner.</summary>
    class procedure Release; static;
    /// <summary>Tatsachen zur Kopfzeile AHeader des obersten Rahmens.</summary>
    class function Collect(const AHeader: string): TAtlasNoSourceFacts; static;
    /// <summary>Ordner AFolder für das aktuelle Projekt merken.</summary>
    class procedure RememberFolder(const AFolder: string); static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  System.IOUtils,
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.IDE.Debugger.Debug.Contract.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateStore,
  Atlas.Text.Files,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.Text.AppData;

const
  cFoldersWhat = 'debug source folders';
  cDebugDcusOption = 'DCC_DebugDCUs';
  /// <summary>Größe, bis zu der Atlas einen Quelltext nach {$D-} liest.</summary>
  cMaxSourceBytes = 4 * 1024 * 1024;
  cSystemFolders: array[0..1] of string = ('System32', 'SysWOW64');
  cModuleExtensions: array[0..2] of string = ('.dll', '.exe', '.drv');

function FolderFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasIdeNoSourceFacts.cFolderFileName);
end;

function FileExistsFunc: TFunc<string, Boolean>;
begin
  Result :=
    function(APath: string): Boolean
    begin
      Result := FileExists(APath);
    end;
end;

{ TAtlasIdeNoSourceFacts }

class function TAtlasIdeNoSourceFacts.Folders: TArray<string>;
var
  mProject: IOTAProject;
  mContext: TAtlasProjectContext;
  mMacros: TAtlasPathMacros;
  mVariable: TAtlasPathVariable;
  mSkipped: TArray<string>;
  mFolder: string;
begin
  if FFolders = nil then
  begin
    FFolders := TAtlasDebugDialogsSlot.Get.NewHistory(cFoldersPerProject);
    FFoldersKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(FolderFile, cFoldersWhat,
      function(const AText: string): Boolean
      begin
        Result := FFolders.LoadFromText(AText);
      end));
  end;
  Result := FFolders.Items(TAtlasIdeEvaluateStore.CurrentProject);
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    Exit;
  end;
  mContext := TAtlasDebugHostSlot.Get.ReadContext(mProject);
  if mContext.Project = '' then
  begin
    Exit;
  end;
  mMacros := TAtlasDebugHostSlot.Get.Macros(mContext);
  mVariable := mMacros.Variable();
  mSkipped := nil;
  mFolder := ExtractFileDir(mContext.Project);
  Result := Result + [mFolder] + TAtlasPathCheck.ExpandPaths(mContext.SearchPaths, mFolder, mVariable, mSkipped) +
    TAtlasPathCheck.ExpandPaths(mContext.LibraryPaths, mFolder, mVariable, mSkipped);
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

class function TAtlasIdeNoSourceFacts.IsSystemModule(const AModule: string): Boolean;
var
  mWindows, mFolder, mExt: string;
begin
  Result := False;
  if AModule = '' then
  begin
    Exit;
  end;
  mWindows := GetEnvironmentVariable('SystemRoot');
  if mWindows = '' then
  begin
    Exit;
  end;
  for mFolder in cSystemFolders do
  begin
    for mExt in cModuleExtensions do
    begin
      if FileExists(TPath.Combine(TPath.Combine(mWindows, mFolder), AModule + mExt)) then
      begin
        Exit(True);
      end;
    end;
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

class procedure TAtlasIdeNoSourceFacts.Release;
begin
  FFolders := nil;
  FFoldersKept := False;
end;

/// <summary>Schaltet der Quelltext AFileName die Debug-Informationen ab?</summary>
function SourceDebugInfoOff(const AFileName: string): Boolean;
var
  mText: string;
begin
  Result := False;
  try
    if TFile.GetSize(AFileName) <= cMaxSourceBytes then
    begin
      mText := TFile.ReadAllText(AFileName, TEncoding.UTF8);
      Result := TAtlasDebugNoSourceSlot.Get.DebugInfoOff(mText);
    end;
  except
    // Nicht lesbar: kein Befund.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

class function TAtlasIdeNoSourceFacts.Collect(const AHeader: string): TAtlasNoSourceFacts;
var
  mPlace: TAtlasNoSourcePlace;
  mLibrary: string;
begin
  Result := Default(TAtlasNoSourceFacts);
  mPlace := TAtlasDebugNoSourceSlot.Get.ParsePlace(AHeader);
  Result.Place := mPlace;
  Result.SystemModule := IsSystemModule(mPlace.Module);
  if Result.SystemModule then
  begin
    Exit;
  end;
  TAtlasDebugNoSourceSlot.Get.Locate(mPlace, Folders, FileExistsFunc(), Result);
  mLibrary := LibraryFolder;
  Result.LibraryUnit := (Result.DcuPath <> '') and (mLibrary <> '') and
    TAtlasDebugNoSourceSlot.Get.IsUnder(Result.DcuPath, [mLibrary]);
  if Result.LibraryUnit and (Result.PasPath = '') then
  begin
    Result.PasPath := FindLibrarySource(Result.UnitName);
  end;
  Result.DebugDcus := TAtlasDebugUnavailableSlot.Get.OptionOn(TAtlasIdeDebugSession.LaunchValue(cDebugDcusOption),
    False);
  if Result.PasPath <> '' then
  begin
    Result.DebugInfoOff := SourceDebugInfoOff(Result.PasPath);
  end;
end;

class procedure TAtlasIdeNoSourceFacts.RememberFolder(const AFolder: string);
begin
  Folders;
  if not FFolders.Add(TAtlasIdeEvaluateStore.CurrentProject, ExcludeTrailingPathDelimiter(AFolder)) or
    FFoldersKept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(FolderFile, FFolders.ToText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cFoldersWhat, E);
  end;
end;

end.
