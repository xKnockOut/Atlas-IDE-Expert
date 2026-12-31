/// <summary>Suche nach Build-Ide.ps1 für den Bau-Zwilling in einer zweiten IDE.</summary>
/// <remarks>Die Einstellung build.twin.script (#2303) geht vor, wenn es ihre Datei gibt; sonst zählt das Skript unter
/// dem Projektordner oder einem der Ordner darüber.</remarks>
unit Atlas.IDE.Build.Twin.Providers.Script;

interface

uses
  Atlas.IDE.Build.Twin.Contract.Process;

type
  /// <summary>Sucht das Skript auf der Platte.</summary>
  TAtlasTwinScript = class(TInterfacedObject, IAtlasTwinScript)
  public const
    /// <summary>So viele Ordner ab dem Projekt aufwärts sucht Find.</summary>
    cMaxFolderLevels = 8;
  public
    /// <inheritdoc/>
    function Find(const ASetting, AProject: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  /// <summary>Ort des Skripts unter dem Projektordner oder einem Ordner darüber.</summary>
  cScriptRelative = 'Tools' + PathDelim + 'Build-Ide.ps1';

{ TAtlasTwinScript }

function TAtlasTwinScript.Find(const ASetting, AProject: string): string;
var
  mFolder, mCandidate: string;
  mLevel: Integer;
begin
  Result := ASetting;
  if (Result <> '') and FileExists(Result) then
  begin
    Exit;
  end;
  Result := '';
  mFolder := ExtractFilePath(AProject);
  for mLevel := 1 to cMaxFolderLevels do
  begin
    if mFolder = '' then
    begin
      Exit;
    end;
    mCandidate := TPath.Combine(mFolder, cScriptRelative);
    if FileExists(mCandidate) then
    begin
      Result := mCandidate;
      Exit;
    end;
    mFolder := ExtractFilePath(ExcludeTrailingPathDelimiter(mFolder));
  end;
end;

end.
