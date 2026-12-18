/// <summary>IAtlasEditEnvironment über die Open Tools API: Dateien, offene Puffer und Projekte für den Planer der
/// Textänderungen.</summary>
/// <remarks>
/// IAtlasEditEnvironment über die Open Tools API (#397, #721): Dateien, offene Puffer und Projekte für den Planer
/// der Textänderungen des Servers (Atlas.Plugin.Editor.WorkspacePlan); gelesen wird über das Ziel des
/// Änderungsprotokolls. Erzeugt nur die Kompositionswurzel (TAtlasIdeWorkspaceEdit.EnvironmentFactory). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Base.Adapters.EditEnvironment;

interface

uses
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Dateien und Projekte für den Planer aus Sicht der IDE.</summary>
  TAtlasIdeEditEnvironment = class(TInterfacedObject, IAtlasEditEnvironment)
  private
    FTarget: IAtlasUndoTarget;
  public
    /// <summary>Umgebung, die Dateiinhalte über das Ziel ATarget des Änderungsprotokolls liest.</summary>
    constructor Create(const ATarget: IAtlasUndoTarget);
    /// <inheritdoc/>
    function Exists(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function IsDirectory(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Read(const AFileName: string; out AContent: TAtlasTextFileContent): Boolean;
    /// <inheritdoc/>
    function DiskEncoding(const AFileName: string): TAtlasTextFileContent;
    /// <inheritdoc/>
    function ProjectOfFile(const AFileName: string): string;
    /// <inheritdoc/>
    function ProjectForNewFile(const AFileName: string): string;
    /// <inheritdoc/>
    function ProjectLoaded(const AProjectFile: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.ToolsApi.Files.Service;

{ TAtlasIdeEditEnvironment }

constructor TAtlasIdeEditEnvironment.Create(const ATarget: IAtlasUndoTarget);
begin
  inherited Create;
  FTarget := ATarget;
end;

function TAtlasIdeEditEnvironment.Exists(const AFileName: string): Boolean;
begin
  Result := FileExists(AFileName) or (TAtlasIdeFiles.BufferOf(AFileName) <> nil);
end;

function TAtlasIdeEditEnvironment.IsDirectory(const AFileName: string): Boolean;
begin
  Result := DirectoryExists(AFileName);
end;

function TAtlasIdeEditEnvironment.Read(const AFileName: string; out AContent: TAtlasTextFileContent): Boolean;
begin
  Result := FTarget.Read(AFileName, AContent);
end;

function TAtlasIdeEditEnvironment.DiskEncoding(const AFileName: string): TAtlasTextFileContent;
begin
  Result := TAtlasIdeFiles.DiskEncoding(AFileName);
end;

function TAtlasIdeEditEnvironment.ProjectOfFile(const AFileName: string): string;
begin
  Result := TAtlasIdeFiles.ProjectOfFile(AFileName);
end;

function TAtlasIdeEditEnvironment.ProjectForNewFile(const AFileName: string): string;
begin
  Result := TAtlasIdeFiles.ProjectForNewFile(AFileName);
end;

function TAtlasIdeEditEnvironment.ProjectLoaded(const AProjectFile: string): Boolean;
begin
  Result := TAtlasIdeFiles.ProjectModule(AProjectFile) <> nil;
end;

end.
