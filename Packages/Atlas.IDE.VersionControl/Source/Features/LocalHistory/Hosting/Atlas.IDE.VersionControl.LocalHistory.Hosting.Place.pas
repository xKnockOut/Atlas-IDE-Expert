/// <summary>Was der lokale Verlauf von der IDE wissen muss: Ordner und Regeln, ungespeicherte Texte und
/// Projektdateien.</summary>
/// <remarks>
/// #4005: Liest die geöffneten Projekte über die Open Tools API; was daraus folgt, rechnet IAtlasLocalHistoryPlaces,
/// das wie die Einstellungen vcs.localHistory.* von der Shell kommt. Den Ort neu zu bestimmen fragt jedes Projekt der
/// Gruppe nach seinen Optionen, deshalb sagt Key vorher billig, ob sich etwas geändert hat. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Place;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Places,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Recorder;

type
  /// <summary>Auskünfte der IDE für den lokalen Verlauf über die Open Tools API.</summary>
  TAtlasIdeLocalHistoryEnvironment = class(TInterfacedObject, IAtlasLocalHistoryEnvironment)
  private
    FVcs: IAtlasVcsService;
    FPlaces: IAtlasLocalHistoryPlaces;
    FSettings: TFunc<TAtlasLocalHistoryPlaceSettings>;
    /// <summary>Projektdatei, die es beim letzten Blick gab; so fragt der Takt den Datenträger nur einmal je Projekt.
    /// </summary>
    FSavedProject: string;
    /// <summary>Gespeicherte Projektdatei des aktiven Projekts; '' ohne: Ein neues Projekt hat schon einen Namen, aber
    /// noch keine Datei.</summary>
    function SavedProject: string;
    /// <summary>Wurzel der Arbeitskopie, in der AProject liegt; '' ohne.</summary>
    function WorkingCopyOf(const AProject: string): string;
  public
    /// <summary>Arbeitskopien kommen aus AVcs, die Rechnung aus APlaces, die Einstellungen aus ASettings.</summary>
    constructor Create(const AVcs: IAtlasVcsService; const APlaces: IAtlasLocalHistoryPlaces;
      const ASettings: TFunc<TAtlasLocalHistoryPlaceSettings>);
    /// <inheritdoc/>
    function Key: string;
    /// <inheritdoc/>
    function Current: TAtlasLocalHistoryPlace;
    /// <inheritdoc/>
    function Buffers(const ARoot: string; AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>;
    /// <inheritdoc/>
    function ProjectFiles: TArray<string>;
  end;

implementation

uses
  ToolsAPI,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Projects.Context;

const
  /// <summary>Optionen mit den Ausgabeordnern eines Projekts: .dcu und Programm.</summary>
  cOutputOptions: array[0..1] of string = ('DCC_DcuOutput', 'DCC_ExeOutput');
  /// <summary>Byte je Megabyte (vcs.localHistory.maxMB).</summary>
  cBytesPerMB: Int64 = 1024 * 1024;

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

{ TAtlasIdeLocalHistoryEnvironment }

constructor TAtlasIdeLocalHistoryEnvironment.Create(const AVcs: IAtlasVcsService;
  const APlaces: IAtlasLocalHistoryPlaces; const ASettings: TFunc<TAtlasLocalHistoryPlaceSettings>);
begin
  inherited Create;
  FVcs := AVcs;
  FPlaces := APlaces;
  FSettings := ASettings;
end;

function TAtlasIdeLocalHistoryEnvironment.SavedProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
  if Result = FSavedProject then
  begin
    Exit;
  end;
  if FileExists(Result) then
  begin
    FSavedProject := Result;
  end
  else
  begin
    Result := '';
  end;
end;

function TAtlasIdeLocalHistoryEnvironment.WorkingCopyOf(const AProject: string): string;
var
  mVcs: IAtlasVersionControl;
begin
  Result := '';
  mVcs := FVcs.ForFolder(ExtractFileDir(AProject), 0);
  if mVcs <> nil then
  begin
    Result := mVcs.WorkingCopy.Root;
  end;
end;

function TAtlasIdeLocalHistoryEnvironment.Key: string;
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

function TAtlasIdeLocalHistoryEnvironment.Current: TAtlasLocalHistoryPlace;
var
  mSettings: TAtlasLocalHistoryPlaceSettings;
  mProject: string;
begin
  Result := Default(TAtlasLocalHistoryPlace);
  mSettings := FSettings();
  Result.Enabled := mSettings.Enabled;
  if not Result.Enabled then
  begin
    Exit;
  end;
  mProject := SavedProject;
  if mProject <> '' then
  begin
    Result.Root := FPlaces.RootOf(mProject, TAtlasIdeFiles.GroupOfProject(mProject), WorkingCopyOf(mProject));
    Result.Rules.OutputFolders := FPlaces.OutputFolders(OpenProjects);
  end;
  Result.Rules.Exclude := FPlaces.Masks(mSettings.Exclude);
  Result.Rules.Days := mSettings.Days;
  Result.Rules.MaxBytes := mSettings.MaxMB * cBytesPerMB;
end;

function TAtlasIdeLocalHistoryEnvironment.Buffers(const ARoot: string;
  AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>;
var
  mOpen: TArray<IOTAEditBuffer>;
  mBuffer: IOTAEditBuffer;
  mText: TAtlasLocalHistoryBuffer;
begin
  Result := nil;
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
    if FPlaces.Contains(ARoot, mBuffer.FileName) then
    begin
      mText.FileName := mBuffer.FileName;
      mText.Text := TAtlasEditorBuffer.Text(mBuffer);
      Result := Result + [mText];
    end;
  end;
end;

function TAtlasIdeLocalHistoryEnvironment.ProjectFiles: TArray<string>;
begin
  Result := FPlaces.ProjectFiles(TAtlasIdeFiles.GroupOfProject(TAtlasIdeFiles.ActiveProjectFile),
    TAtlasIdeFiles.GroupProjectFiles);
end;

end.
