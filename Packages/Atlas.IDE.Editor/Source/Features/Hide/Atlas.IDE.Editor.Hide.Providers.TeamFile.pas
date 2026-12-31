/// <summary>IAtlasHideTeamFile über die Rechnung in Atlas.IDE.Editor.Hide.Internals.TeamFile.</summary>
/// <remarks>
/// IAtlasHideTeamFile über Atlas.IDE.Editor.Hide.Internals.TeamFile; die Composition des Features reicht die Instanz
/// dem Hosting.</remarks>
unit Atlas.IDE.Editor.Hide.Providers.TeamFile;

interface

uses
  Atlas.IDE.Editor.Hide.Contract;

type
  TAtlasHideTeamFileProvider = class(TInterfacedObject, IAtlasHideTeamFile)
  private
    FProject: TAtlasHideProjectFile;
  public
    /// <summary>AProject ist die Teamdatei des aktiven Projekts.</summary>
    constructor Create(const AProject: TAtlasHideProjectFile);
    /// <inheritdoc/>
    function Folder(out AFileName: string): string;
    /// <inheritdoc/>
    function Add(const ASetting, APlaceFile, AAnchor: string; out AFileName: string;
      out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean;
    /// <inheritdoc/>
    function Remove(const AFileName, ASetting, APlaceFile, AAnchor: string): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Settings.HiddenPlaces,
  Atlas.IDE.Editor.Hide.Internals.TeamFile;

{ TAtlasHideTeamFileProvider }

constructor TAtlasHideTeamFileProvider.Create(const AProject: TAtlasHideProjectFile);
begin
  inherited Create;
  FProject := AProject;
end;

function TAtlasHideTeamFileProvider.Folder(out AFileName: string): string;
begin
  Result := TAtlasIdeHideTeamFile.Folder(FProject, AFileName);
end;

function TAtlasHideTeamFileProvider.Add(const ASetting, APlaceFile, AAnchor: string; out AFileName: string;
  out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean;
begin
  Result := TAtlasIdeHideTeamFile.Add(FProject, TAtlasHiddenPlace.Create(ASetting, APlaceFile, AAnchor), AFileName,
    AFailure, AError);
end;

function TAtlasHideTeamFileProvider.Remove(const AFileName, ASetting, APlaceFile, AAnchor: string): Boolean;
begin
  Result := TAtlasIdeHideTeamFile.Remove(FProject, AFileName,
    TAtlasHiddenPlace.Create(ASetting, APlaceFile, AAnchor));
end;

end.
