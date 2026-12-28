/// <summary>Dateien aus Sicht der IDE (#397, #121, #721): offener Puffer, geladenes Projekt, Kodierung auf der Platte.
/// Foundation des Plugins: importiert kein Atlas.IDE-Feature, nur Open Tools API und Atlas.Core.
/// Bis S-03b Teil von TAtlasIdeWorkspaceEdit. Nur im Hauptthread.</summary>
unit Atlas.ToolsApi.Files.Service;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Files.TextFile,
  Atlas.Text.Lines;

type
  TAtlasIdeFiles = class
  public
    /// <summary>Geladenes Modul zu einer Projektdatei (.dproj, .groupproj); nil, wenn keins.</summary>
    class function ProjectModule(const AFileName: string): IOTAModule; static;
    /// <summary>Hat das Projekt ungespeicherte Änderungen (Optionen oder Projektdateien)?</summary>
    class function ProjectModified(const AModule: IOTAModule): Boolean; static;
    /// <summary>Kodierung der Datei auf der Platte (Text leer); UTF-8 mit BOM, wenn sie fehlt oder nicht
    /// lesbar ist (#121).</summary>
    class function DiskEncoding(const AFileName: string): TAtlasTextFileContent; static;
    /// <summary>Puffer der IDE zu einer Datei, auch wenn sie nicht vorn liegt; nil, wenn sie nicht offen ist.</summary>
    class function BufferOf(const AFileName: string): IOTAEditBuffer; static;
    /// <summary>Alle Puffer mit ungespeicherten Änderungen. Für viele Dateien auf einmal: BufferOf geht je Datei alle
    /// offenen Module durch. Nur kurz halten, die IDE gibt Puffer beim Schließen frei.</summary>
    class function ModifiedBuffers: TArray<IOTAEditBuffer>; static;
    /// <summary>Puffer aller Dateien, deren Text der Editor offen hat, auch in anderen Reitern.</summary>
    class function OpenBuffers: TArray<IOTAEditBuffer>; static;
    /// <summary>Speichert die offene Datei AFileName samt ihren Änderungen aus dem Puffer; False, wenn sie nicht
    /// offen ist oder sich nicht speichern lässt.</summary>
    class function SaveFile(const AFileName: string): Boolean; static;
    /// <summary>Hält der Designer das Formular AFormFile (.dfm, .fmx) geladen? SaveFile seiner Unit schreibt es dann
    /// mit.</summary>
    class function IsFormLoaded(const AFormFile: string): Boolean; static;
    /// <summary>Datei des aktiven Projekts der IDE; '' ohne Projekt.</summary>
    class function ActiveProjectFile: string; static;
    /// <summary>file-URI der Datei des aktiven Projekts in AUri; False (AUri leer) ohne Projekt oder ohne Datei.
    /// </summary>
    class function ActiveProjectUri(out AUri: string): Boolean; static;
    /// <summary>Zeilen von AFileName: aus dem Editorpuffer, wenn die Datei offen ist, sonst von der Platte;
    /// False, wenn sie fehlt oder nicht lesbar ist.</summary>
    class function ReadLines(const AFileName: string; out ALines: TArray<string>): Boolean; static;
    /// <summary>ReadLines als Methodenreferenz für Module und Kernlogik (mit () aufrufen).</summary>
    class function LineReader: TTextReadLines; static;
    /// <summary>Text von AFileName: offener Puffer (auch ungespeichert), sonst die Datei; False, wenn sie sich nicht
    /// lesen lässt (ASource dann leer).</summary>
    class function SourceText(const AFileName: string; out ASource: string): Boolean; static;
    /// <summary>Projektdatei des Projekts der Projektgruppe, das AFileName enthält; '' wenn keins.</summary>
    class function ProjectOfFile(const AFileName: string): string; static;
    /// <summary>Projekt der Projektgruppe mit der Projektdatei AProjectFile (.dproj); nil, wenn keins.</summary>
    class function GroupProject(const AProjectFile: string): IOTAProject; static;
    /// <summary>Projektdateien (.dproj) der Projekte der Projektgruppe, das aktive Projekt zuerst; leer ohne Gruppe.
    /// </summary>
    class function GroupProjectFiles: TArray<string>; static;
    /// <summary>Gespeicherte .groupproj der geöffneten Projektgruppe, wenn sie AProjectFile (.dproj) enthält; sonst
    /// '' (auch für die ungespeicherte Vorgabegruppe der IDE).</summary>
    class function GroupOfProject(const AProjectFile: string): string; static;
    /// <summary>Datei der geöffneten Projektgruppe (auch die ungespeicherte Vorgabegruppe); '' ohne Gruppe.
    /// </summary>
    class function GroupFile: string; static;
    /// <summary>Aktives Projekt für eine neue Unit (.pas unter dessen Ordner); sonst ''.</summary>
    class function ProjectForNewFile(const AFileName: string): string; static;
    /// <summary>.dproj oder .groupproj?</summary>
    class function IsProjectFile(const AFileName: string): Boolean; static;
    /// <summary>.dpr oder .dpk?</summary>
    class function IsProjectSource(const AFileName: string): Boolean; static;
    /// <summary>.dfm oder .fmx?</summary>
    class function IsFormFile(const AFileName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.EncodingDefault,
  Atlas.Plugin.Lsp.Uris,
  Atlas.ToolsApi.Editor.Buffer;

{ TAtlasIdeFiles }

class function TAtlasIdeFiles.ProjectModule(const AFileName: string): IOTAModule;
var
  mServices: IOTAModuleServices;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    if TPathKeys.Same(mServices.Modules[mIndex].FileName, AFileName) then
    begin
      Exit(mServices.Modules[mIndex]);
    end;
  end;
end;

class function TAtlasIdeFiles.ProjectModified(const AModule: IOTAModule): Boolean;
var
  mProject: IOTAProject;
  mIndex: Integer;
begin
  Result := Supports(AModule, IOTAProject, mProject) and (mProject.ProjectOptions <> nil) and
    mProject.ProjectOptions.ModifiedState;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if AModule.ModuleFileEditors[mIndex].Modified then
    begin
      Result := True;
    end;
  end;
end;

class function TAtlasIdeFiles.DiskEncoding(const AFileName: string): TAtlasTextFileContent;
begin
  Result := Default(TAtlasTextFileContent);
  Result.Encoding := TAtlasTextEncoding.Utf8Bom;
  try
    if FileExists(AFileName) then
    begin
      Result := TAtlasTextFile.Load(AFileName, TAtlasEncodingDefault.CodePageFor(AFileName));
    end;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result.Encoding := TAtlasTextEncoding.Utf8Bom;
    end;
  end;
  Result.Text := '';
end;

class function TAtlasIdeFiles.BufferOf(const AFileName: string): IOTAEditBuffer;
var
  mServices: IOTAModuleServices;
  mIndex, mFileIndex: Integer;
  mModule: IOTAModule;
  mEditor: IOTAEditor;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  // Über die Editoren jedes Moduls: Die .dpr gehört zum Projektmodul (.dproj).
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mIndex];
    for mFileIndex := 0 to mModule.ModuleFileCount - 1 do
    begin
      mEditor := mModule.ModuleFileEditors[mFileIndex];
      if TPathKeys.Same(mEditor.FileName, AFileName) and Supports(mEditor, IOTAEditBuffer, Result) then
      begin
        Exit;
      end;
    end;
  end;
  Result := nil;
end;

/// <summary>Puffer aller Module; AOnlyModified: nur die mit ungespeicherten Änderungen.</summary>
function BuffersOf(AOnlyModified: Boolean): TArray<IOTAEditBuffer>;
var
  mServices: IOTAModuleServices;
  mIndex, mFileIndex: Integer;
  mModule: IOTAModule;
  mBuffer: IOTAEditBuffer;
  mBuffers: TList<IOTAEditBuffer>;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mBuffers := TList<IOTAEditBuffer>.Create;
  try
    for mIndex := 0 to mServices.ModuleCount - 1 do
    begin
      mModule := mServices.Modules[mIndex];
      for mFileIndex := 0 to mModule.ModuleFileCount - 1 do
      begin
        if Supports(mModule.ModuleFileEditors[mFileIndex], IOTAEditBuffer, mBuffer) and
          (not AOnlyModified or mBuffer.IsModified) then
        begin
          mBuffers.Add(mBuffer);
        end;
      end;
    end;
    Result := mBuffers.ToArray;
  finally
    mBuffers.Free;
  end;
end;

class function TAtlasIdeFiles.ModifiedBuffers: TArray<IOTAEditBuffer>;
begin
  Result := BuffersOf(True);
end;

class function TAtlasIdeFiles.OpenBuffers: TArray<IOTAEditBuffer>;
begin
  Result := BuffersOf(False);
end;

class function TAtlasIdeFiles.SaveFile(const AFileName: string): Boolean;
var
  mBuffer: IOTAEditBuffer;
begin
  mBuffer := BufferOf(AFileName);
  Result := (mBuffer <> nil) and (mBuffer.Module <> nil) and mBuffer.Module.Save(False, True);
end;

class function TAtlasIdeFiles.IsFormLoaded(const AFormFile: string): Boolean;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mEditor: IOTAFormEditor;
  mIndex: Integer;
begin
  Result := False;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mModule := mServices.FindModule(ChangeFileExt(AFormFile, '.pas'));
  if mModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mModule.ModuleFileCount - 1 do
  begin
    if Supports(mModule.ModuleFileEditors[mIndex], IOTAFormEditor, mEditor) and
      TPathKeys.Same(mEditor.FileName, AFormFile) and (mEditor.GetRootComponent <> nil) then
    begin
      Result := True;
    end;
  end;
end;

class function TAtlasIdeFiles.ActiveProjectFile: string;
var
  mServices: IOTAModuleServices;
  mProject: IOTAProject;
begin
  Result := '';
  // Über den Dienst statt GetActiveProject von ToolsAPI: ohne IDE (BorlandIDEServices = nil, Tests #3536) gibt es
  // dann kein Projekt, statt eine Zugriffsverletzung zu werfen.
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mProject := mServices.GetActiveProject;
  if mProject <> nil then
  begin
    Result := mProject.FileName;
  end;
end;

class function TAtlasIdeFiles.ActiveProjectUri(out AUri: string): Boolean;
var
  mFile: string;
begin
  AUri := '';
  mFile := ActiveProjectFile;
  Result := mFile <> '';
  if Result then
  begin
    AUri := TLspUris.FromPath(mFile);
  end;
end;

class function TAtlasIdeFiles.ReadLines(const AFileName: string; out ALines: TArray<string>): Boolean;
var
  mText: string;
begin
  ALines := nil;
  Result := SourceText(AFileName, mText);
  if Result then
  begin
    ALines := TTextLines.SplitLines(mText);
  end;
end;

class function TAtlasIdeFiles.LineReader: TTextReadLines;
begin
  Result :=
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      Result := ReadLines(AFileName, ALines);
    end;
end;

class function TAtlasIdeFiles.SourceText(const AFileName: string; out ASource: string): Boolean;
var
  mBuffer: IOTAEditBuffer;
begin
  Result := True;
  mBuffer := BufferOf(AFileName);
  if mBuffer <> nil then
  begin
    ASource := TAtlasEditorBuffer.Text(mBuffer);
    Exit;
  end;
  try
    ASource := TAtlasTextFile.LoadText(AFileName);
  except
    // Fehlt, gesperrt, unlesbar oder binäres Formular: kein Text.
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      ASource := '';
      Result := False;
    end;
  end;
end;

class function TAtlasIdeFiles.ProjectOfFile(const AFileName: string): string;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    if mGroup.Projects[mIndex].FindModuleInfo(AFileName) <> nil then
    begin
      Exit(mGroup.Projects[mIndex].FileName);
    end;
  end;
end;

class function TAtlasIdeFiles.GroupProject(const AProjectFile: string): IOTAProject;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := nil;
  if (AProjectFile = '') or not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    if TPathKeys.Same(mGroup.Projects[mIndex].FileName, AProjectFile) then
    begin
      Exit(mGroup.Projects[mIndex]);
    end;
  end;
end;

class function TAtlasIdeFiles.GroupProjectFiles: TArray<string>;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mActive: string;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  mActive := ActiveProjectFile;
  if mActive <> '' then
  begin
    Result := [mActive];
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    if (mGroup.Projects[mIndex].FileName <> '') and not TPathKeys.Same(mGroup.Projects[mIndex].FileName, mActive) then
    begin
      Result := Result + [mGroup.Projects[mIndex].FileName];
    end;
  end;
end;

class function TAtlasIdeFiles.GroupFile: string;
var
  mModules: IOTAModuleServices;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) and (mModules.MainProjectGroup <> nil) then
  begin
    Result := mModules.MainProjectGroup.FileName;
  end;
end;

class function TAtlasIdeFiles.GroupOfProject(const AProjectFile: string): string;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
begin
  Result := '';
  if (GroupProject(AProjectFile) = nil) or not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  // Die Vorgabegruppe „ProjectGroup1“ hat keinen Pfad und keine Datei: Eine Zeile kann nicht für sie gelten.
  if (mGroup <> nil) and SameText(ExtractFileExt(mGroup.FileName), '.groupproj') and FileExists(mGroup.FileName) then
  begin
    Result := mGroup.FileName;
  end;
end;

class function TAtlasIdeFiles.ProjectForNewFile(const AFileName: string): string;
var
  mServices: IOTAModuleServices;
  mProject: IOTAProject;
begin
  Result := '';
  if not SameText(ExtractFileExt(AFileName), '.pas') or
    not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mProject := mServices.GetActiveProject;
  if (mProject <> nil) and
    AFileName.StartsWith(IncludeTrailingPathDelimiter(ExtractFilePath(mProject.FileName)), True) then
  begin
    Result := mProject.FileName;
  end;
end;

class function TAtlasIdeFiles.IsProjectFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dproj') or SameText(ExtractFileExt(AFileName), '.groupproj');
end;

class function TAtlasIdeFiles.IsProjectSource(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dpr') or SameText(ExtractFileExt(AFileName), '.dpk');
end;

class function TAtlasIdeFiles.IsFormFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dfm') or SameText(ExtractFileExt(AFileName), '.fmx');
end;

end.
