/// <summary>Dateien, die ein Befehl über ein Projekt liest: Ist die Angabe ein Projekt, und welche Units gehören
/// dazu?</summary>
unit Lsp.Internals.ProjectSources;

interface

uses
  Atlas.Common.Index.Contract;

type
  TProjectSources = class
  public
    /// <summary>Nennt AFileName ein Projekt (.dproj, .dpr, .dpk, .groupproj oder leer) statt einer Unit?</summary>
    class function IsProject(const AFileName: string): Boolean; static;
    /// <summary>Die .pas-Dateien aus AFiles, ohne Angabe die Projekt-Units von AIndex (auch für
    /// atlas.server.dataAccessSites, #870).</summary>
    class function SourceFiles(const AIndex: ISymbolIndex; const AFiles: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils;

{ TProjectSources }

class function TProjectSources.IsProject(const AFileName: string): Boolean;
var
  mExtension: string;
begin
  mExtension := LowerCase(ExtractFileExt(AFileName));
  Result := (AFileName = '') or (mExtension = '') or (mExtension = '.dproj') or (mExtension = '.dpr') or
    (mExtension = '.dpk') or (mExtension = '.groupproj');
end;

class function TProjectSources.SourceFiles(const AIndex: ISymbolIndex;
  const AFiles: TArray<string>): TArray<string>;
var
  mFileName: string;
  mUnit: TUnitIndex;
begin
  Result := nil;
  if Length(AFiles) > 0 then
  begin
    for mFileName in AFiles do
    begin
      if SameText(ExtractFileExt(mFileName), '.pas') then
      begin
        Result := Result + [mFileName];
      end;
    end;
    Exit;
  end;
  if AIndex = nil then
  begin
    Exit;
  end;
  for mUnit in AIndex.Units do
  begin
    if not mUnit.Library_ then
    begin
      Result := Result + [mUnit.FileName];
    end;
  end;
end;

end.
