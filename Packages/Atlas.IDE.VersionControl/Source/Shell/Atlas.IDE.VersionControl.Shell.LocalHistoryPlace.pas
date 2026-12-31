/// <summary>Was der lokale Verlauf von der IDE wissen muss: Ordner und Regeln, ungespeicherte Texte und
/// Projektdateien.</summary>
/// <remarks>
/// #4005: Liest die geöffneten Projekte über die Open Tools API und die Einstellungen vcs.localHistory.*; was daraus
/// folgt, rechnet LocalHistory.Places. Den Ort neu zu bestimmen fragt jedes Projekt der Gruppe nach seinen Optionen,
/// deshalb sagt Key vorher billig, ob sich etwas geändert hat. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.LocalHistoryPlace;

interface

uses
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Recorder;

type
  /// <summary>Auskünfte der IDE für den lokalen Verlauf.</summary>
  TAtlasVcsShellLocalHistoryPlace = class
  public
    /// <summary>Kennung der Umgebung, von der Ordner und Regeln abhängen: aktives Projekt, Gruppe, Plattform und
    /// Konfiguration. Ändert sie sich nicht, gilt der bisherige Ort.</summary>
    class function Key: string; static;
    /// <summary>Ordner und Regeln nach dem aktiven Projekt, seiner Arbeitskopie (AVcs) und den Einstellungen.
    /// </summary>
    class function Current(const AVcs: IAtlasVcsService): TAtlasLocalHistoryPlace; static;
    /// <summary>Texte der im Editor offenen Dateien im Ordner ARoot; AOnlyUnsaved: nur ungespeicherte.</summary>
    class function Buffers(const ARoot: string; AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>; static;
    /// <summary>Projektdateien der geöffneten Projekte.</summary>
    class function ProjectFiles: TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Projects.Context,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Places,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Places,
  Atlas.IDE.VersionControl.Shell.Settings;

const
  /// <summary>Optionen mit den Ausgabeordnern eines Projekts: .dcu und Programm.</summary>
  cOutputOptions: array[0..1] of string = ('DCC_DcuOutput', 'DCC_ExeOutput');
  /// <summary>Byte je Megabyte (vcs.localHistory.maxMB).</summary>
  cBytesPerMB: Int64 = 1024 * 1024;

var
  /// <summary>Projektdatei, die es beim letzten Blick gab; so fragt der Takt den Datenträger nur einmal je Projekt.
  /// </summary>
  GSavedProject: string;

/// <summary>Rechnung zum Ort des Verlaufs.</summary>
function Places: IAtlasLocalHistoryPlaces;
begin
  Result := TAtlasLocalHistoryPlaces.Create;
end;

/// <summary>Gespeicherte Projektdatei des aktiven Projekts; '' ohne: Ein neues Projekt hat schon einen Namen, aber
/// noch keine Datei.</summary>
function SavedProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
  if Result = GSavedProject then
  begin
    Exit;
  end;
  if FileExists(Result) then
  begin
    GSavedProject := Result;
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>Wurzel der Arbeitskopie, in der AProject liegt; '' ohne.</summary>
function WorkingCopyOf(const AVcs: IAtlasVcsService; const AProject: string): string;
var
  mVcs: IAtlasVersionControl;
begin
  Result := '';
  mVcs := AVcs.ForFolder(ExtractFileDir(AProject), 0);
  if mVcs <> nil then
  begin
    Result := mVcs.WorkingCopy.Root;
  end;
end;

/// <summary>Plattform, Konfiguration und Ausgabeordner des geöffneten Projekts AFileName.</summary>
function ProjectOf(const AFileName: string): TAtlasLocalHistoryProject;
var
  mProject: IOTAProject;
  mOption: string;
begin
  Result := Default(TAtlasLocalHistoryProject);
  Result.FileName := AFileName;
  mProject := TAtlasIdeFiles.GroupProject(AFileName);
  if mProject = nil then
  begin
    Exit;
  end;
  Result.Platform := mProject.CurrentPlatform;
  Result.Configuration := mProject.CurrentConfiguration;
  for mOption in cOutputOptions do
  begin
    Result.Outputs := Result.Outputs +
      [TAtlasIdeProjectContext.ConfigurationValue(mProject, '', mProject.CurrentPlatform, mOption)];
  end;
end;

/// <summary>Alle geöffneten Projekte.</summary>
function OpenProjects: TArray<TAtlasLocalHistoryProject>;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  mFiles := TAtlasIdeFiles.GroupProjectFiles;
  Result := nil;
  SetLength(Result, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    Result[mIndex] := ProjectOf(mFiles[mIndex]);
  end;
end;

{ TAtlasVcsShellLocalHistoryPlace }

class function TAtlasVcsShellLocalHistoryPlace.Key: string;
var
  mFile: string;
  mProject: IOTAProject;
begin
  mFile := SavedProject;
  Result := mFile;
  if mFile = '' then
  begin
    Exit;
  end;
  mProject := TAtlasIdeFiles.GroupProject(mFile);
  if mProject <> nil then
  begin
    Result := string.Join(sLineBreak, TArray<string>.Create(mFile, TAtlasIdeFiles.GroupOfProject(mFile),
      mProject.CurrentPlatform, mProject.CurrentConfiguration, IntToStr(Length(TAtlasIdeFiles.GroupProjectFiles))));
  end;
end;

class function TAtlasVcsShellLocalHistoryPlace.Current(const AVcs: IAtlasVcsService): TAtlasLocalHistoryPlace;
var
  mSettings: TAtlasVersionControlShellValues;
  mProject: string;
begin
  Result := Default(TAtlasLocalHistoryPlace);
  mSettings := TAtlasVersionControlShellSettings.Current;
  Result.Enabled := mSettings.VcsLocalHistory;
  if not Result.Enabled then
  begin
    Exit;
  end;
  mProject := SavedProject;
  if mProject <> '' then
  begin
    Result.Root := Places.RootOf(mProject, TAtlasIdeFiles.GroupOfProject(mProject),
      WorkingCopyOf(AVcs, mProject));
    Result.Rules.OutputFolders := Places.OutputFolders(OpenProjects);
  end;
  Result.Rules.Exclude := Places.Masks(mSettings.VcsLocalHistoryExclude);
  Result.Rules.Days := mSettings.VcsLocalHistoryDays;
  Result.Rules.MaxBytes := mSettings.VcsLocalHistoryMaxMB * cBytesPerMB;
end;

class function TAtlasVcsShellLocalHistoryPlace.Buffers(const ARoot: string;
  AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>;
var
  mPlaces: IAtlasLocalHistoryPlaces;
  mOpen: TArray<IOTAEditBuffer>;
  mBuffer: IOTAEditBuffer;
  mText: TAtlasLocalHistoryBuffer;
begin
  Result := nil;
  mPlaces := Places();
  if AOnlyUnsaved then
  begin
    mOpen := TAtlasIdeFiles.ModifiedBuffers;
  end
  else
  begin
    mOpen := TAtlasIdeFiles.OpenBuffers;
  end;
  for mBuffer in mOpen do
  begin
    if mPlaces.Contains(ARoot, mBuffer.FileName) then
    begin
      mText.FileName := mBuffer.FileName;
      mText.Text := TAtlasEditorBuffer.Text(mBuffer);
      Result := Result + [mText];
    end;
  end;
end;

class function TAtlasVcsShellLocalHistoryPlace.ProjectFiles: TArray<string>;
begin
  Result := Places.ProjectFiles(TAtlasIdeFiles.GroupOfProject(TAtlasIdeFiles.ActiveProjectFile),
    TAtlasIdeFiles.GroupProjectFiles);
end;

end.
