/// <summary>Prüft die Ordner des Pfad-Editors (#781) auf der Platte.</summary>
/// <remarks>Gezählt wird über die Endung, denn die Suchmaske "*.pas" träfe unter Windows auch längere
/// Endungen.</remarks>
unit Atlas.IDE.Build.PathEditor.Providers.Folders;

interface

uses
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.PathEditor.Contract;

type
  /// <summary>Ordnerprüfung über das Dateisystem.</summary>
  TAtlasPathFolders = class(TInterfacedObject, IAtlasPathFolders)
  private
    /// <summary>Zählt AFile in AFacts, wenn die Endung passt.</summary>
    procedure CountFile(const AFile: string; var AFacts: TAtlasPathFolderFacts);
  public
    /// <inheritdoc/>
    function Probe(const AFolder: string): TAtlasPathFolderFacts;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.Files;

const
  cSourceExtension = '.pas';
  cUnitExtension = '.dcu';
  cPackageExtension = '.dcp';

{ TAtlasPathFolders }

procedure TAtlasPathFolders.CountFile(const AFile: string; var AFacts: TAtlasPathFolderFacts);
var
  mExtension: string;
begin
  mExtension := ExtractFileExt(AFile);
  if SameText(mExtension, cSourceExtension) then
  begin
    Inc(AFacts.Sources);
  end
  else if SameText(mExtension, cUnitExtension) or SameText(mExtension, cPackageExtension) then
  begin
    Inc(AFacts.Binaries);
  end;
end;

function TAtlasPathFolders.Probe(const AFolder: string): TAtlasPathFolderFacts;
var
  mFile: string;
begin
  Result := Default(TAtlasPathFolderFacts);
  Result.Exists := TDirectory.Exists(AFolder);
  if not Result.Exists then
  begin
    Exit;
  end;
  try
    for mFile in TDirectory.GetFiles(AFolder) do
    begin
      CountFile(mFile, Result);
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      // Ordner nicht lesbar (Rechte, Netzlaufwerk fort): gezählt wird, was bis dahin gefunden war.
    end;
  end;
end;

end.
