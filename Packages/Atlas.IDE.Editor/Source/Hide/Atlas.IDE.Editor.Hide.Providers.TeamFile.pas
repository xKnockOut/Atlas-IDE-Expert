unit Atlas.IDE.Editor.Hide.Providers.TeamFile;

// IAtlasHideTeamFile über Atlas.IDE.Editor.Hide.TeamFile; die Composition des Features reicht die Instanz dem
// Hosting.

interface

uses
  Atlas.Plugin.Settings.HiddenPlaces,
  Atlas.IDE.Editor.Hide.Contract;

type
  TAtlasHideTeamFileProvider = class(TInterfacedObject, IAtlasHideTeamFile)
  public
    function Folder(out AFileName: string): string;
    function Add(const APlace: TAtlasHiddenPlace; out AFileName: string; out AFailure: TAtlasHideTeamFileFailure;
      out AError: string): Boolean;
    function Remove(const AFileName: string; const APlace: TAtlasHiddenPlace): Boolean;
  end;

implementation

uses
  Atlas.IDE.Editor.Hide.TeamFile;

{ TAtlasHideTeamFileProvider }

function TAtlasHideTeamFileProvider.Folder(out AFileName: string): string;
begin
  Result := TAtlasIdeHideTeamFile.Folder(AFileName);
end;

function TAtlasHideTeamFileProvider.Add(const APlace: TAtlasHiddenPlace; out AFileName: string;
  out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean;
begin
  Result := TAtlasIdeHideTeamFile.Add(APlace, AFileName, AFailure, AError);
end;

function TAtlasHideTeamFileProvider.Remove(const AFileName: string; const APlace: TAtlasHiddenPlace): Boolean;
begin
  Result := TAtlasIdeHideTeamFile.Remove(AFileName, APlace);
end;

end.
