/// <summary>Findet Units, die nur als .dcu im Bibliothekspfad liegen (#3613), und ordnet sie einer Komponente
/// zu.</summary>
/// <remarks>
/// Units, von denen nur das Compilat vorliegt (#3613): Viele Komponenten kommen ohne Quelltext, nur als .dcu im
/// Bibliothekspfad. Die uses-Hülle findet sie dort wie der Compiler (Name, dann mit den Namensräumen des Projekts) und
/// ordnet sie nach dem Ordner einer Komponente zu; ihre uses-Klauseln lassen sich ohne Quelltext nicht lesen.</remarks>
unit Atlas.Common.Sbom.Compiled;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Sbom.Contract;

type
  TSbomCompiledUnits = class
  private
    FFiles: ISbomFiles;
    FFolders: TArray<string>;
    FNamespaces: TArray<string>;
    FIndex: TDictionary<string, string>;
    FBuilt: Boolean;
    /// <summary>Baut beim ersten Bedarf den Index Unit-Name zu .dcu-Pfad über alle Ordner in Suchreihenfolge; doppelte
    /// Ordner zählen einmal, bei gleichem Namen gewinnt der erste Fund.</summary>
    procedure Build;
  public
    /// <summary>AFolders sind die Ordner in Suchreihenfolge (Suchpfade des Projekts, dann die der Bibliothek),
    /// ANamespaces die Namensräume des Projekts.</summary>
    constructor Create(const AFiles: ISbomFiles; const AFolders, ANamespaces: TArray<string>);
    destructor Destroy; override;
    /// <summary>Pfad der .dcu zu AUnitName (auch mit einem Namensraum davor); '' ohne.</summary>
    function Find(const AUnitName: string): string;
    /// <summary>Ist AFileName ein Compilat (.dcu) statt eines Quelltexts?</summary>
    class function IsCompiled(const AFileName: string): Boolean; static;
  end;

implementation

uses
  Atlas.Common.Projects.Paths;

const
  cCompiledMask = '*.dcu';
  cCompiledExtension = '.dcu';

{ TSbomCompiledUnits }

constructor TSbomCompiledUnits.Create(const AFiles: ISbomFiles; const AFolders, ANamespaces: TArray<string>);
begin
  inherited Create;
  FFiles := AFiles;
  FFolders := AFolders;
  FNamespaces := ANamespaces;
  FIndex := TDictionary<string, string>.Create;
end;

destructor TSbomCompiledUnits.Destroy;
begin
  FIndex.Free;
  inherited;
end;

class function TSbomCompiledUnits.IsCompiled(const AFileName: string): Boolean;
begin
  Result := SameText(TProjectPaths.Extension(AFileName), cCompiledExtension);
end;

/// <summary>Listet jeden Ordner einmal; der erste Fund gilt wie die Suchreihenfolge des Compilers.</summary>
procedure TSbomCompiledUnits.Build;
var
  mFolders: TDictionary<string, Boolean>;
  mFolder, mFile, mKey: string;
begin
  FBuilt := True;
  mFolders := TDictionary<string, Boolean>.Create;
  try
    for mFolder in FFolders do
    begin
      mKey := LowerCase(TProjectPaths.Normalize(mFolder));
      if (mKey = '') or mFolders.ContainsKey(mKey) then
      begin
        Continue;
      end;
      mFolders.Add(mKey, True);
      for mFile in FFiles.ListFiles(mFolder, cCompiledMask) do
      begin
        mKey := LowerCase(TProjectPaths.BaseName(mFile));
        if not FIndex.ContainsKey(mKey) then
        begin
          FIndex.Add(mKey, mFile);
        end;
      end;
    end;
  finally
    mFolders.Free;
  end;
end;

function TSbomCompiledUnits.Find(const AUnitName: string): string;
var
  mNamespace: string;
begin
  if not FBuilt then
  begin
    Build;
  end;
  if FIndex.TryGetValue(LowerCase(AUnitName), Result) then
  begin
    Exit;
  end;
  for mNamespace in FNamespaces do
  begin
    if FIndex.TryGetValue(LowerCase(mNamespace + '.' + AUnitName), Result) then
    begin
      Exit;
    end;
  end;
  Result := '';
end;

end.
