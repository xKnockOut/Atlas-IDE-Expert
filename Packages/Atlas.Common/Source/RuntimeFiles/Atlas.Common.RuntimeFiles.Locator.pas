/// <summary>Fundort einer Laufzeitdatei auf diesem Rechner in der Suchreihenfolge von Windows plus Delphi-Ordner
/// (#573).</summary>
/// <remarks>
/// Fundort einer Laufzeitdatei auf diesem Rechner (#573): Windows sucht eine DLL im Ordner des Programms, im
/// Systemordner und dann in den Ordnern aus PATH. Atlas sucht ebenso und nennt zusätzlich die Ordner der
/// Delphi-Installation (bin, bin64): Eine Datei, die nur dort liegt, hat der Kunde nicht ("läuft bei mir").</remarks>
unit Atlas.Common.RuntimeFiles.Locator;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract;

type
  TRuntimeLocator = class
  public
    /// <summary>Wo liegt AFileName in Bezug auf ASearch? NotFound bei leerem Pfad.</summary>
    class function Classify(const AFileName: string; const ASearch: TRuntimeSearch): TRuntimeLocation; static;
    /// <summary>Sucht AName (Art AKind) in der Reihenfolge Programmordner, Systemordner, PATH, Ordner der
    /// Installation; APath bekommt den Fundort, '' ohne.</summary>
    class function Locate(const AFiles: IRuntimeFileSystem; const AName: string; AKind: TRuntimeFileKind;
      const ASearch: TRuntimeSearch; out APath: string): TRuntimeLocation; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Projects.Paths,
  Atlas.Common.RuntimeFiles.Finder;

function Folded(const AFolder: string): string;
begin
  Result := LowerCase(ExcludeTrailingPathDelimiter(TProjectPaths.Normalize(AFolder)));
  Result := ReplaceStr(Result, '/', '\');
end;

function SameFolder(const AFolder, AOther: string): Boolean;
begin
  Result := (AFolder <> '') and (AOther <> '') and (Folded(AFolder) = Folded(AOther));
end;

function InFolders(const AFolder: string; const AFolders: TArray<string>): Boolean;
var
  mFolder: string;
begin
  Result := False;
  for mFolder in AFolders do
  begin
    Result := Result or SameFolder(AFolder, mFolder);
  end;
end;

function UnderRoot(const AFolder, ARoot: string): Boolean;
begin
  Result := (ARoot <> '') and (AFolder <> '') and
    (SameFolder(AFolder, ARoot) or StartsText(Folded(ARoot) + '\', Folded(AFolder) + '\'));
end;

/// <summary>Datei in AFolder: bei einem Package mit der Versionsnummer im Namen.</summary>
function FileIn(const AFiles: IRuntimeFileSystem; const AFolder, AName: string; AKind: TRuntimeFileKind): string;
begin
  Result := '';
  if AFolder = '' then
  begin
    Exit;
  end;
  if AKind = TRuntimeFileKind.Package then
  begin
    Result := TRuntimeFileFinder.PackageFile(AFiles, AFolder, ChangeFileExt(AName, ''));
  end
  else if AFiles.FileExists(TProjectPaths.Combine(AFolder, AName)) then
  begin
    Result := TProjectPaths.Combine(AFolder, AName);
  end;
end;

{ TRuntimeLocator }

class function TRuntimeLocator.Classify(const AFileName: string; const ASearch: TRuntimeSearch): TRuntimeLocation;
var
  mFolder: string;
begin
  Result := TRuntimeLocation.NotFound;
  if AFileName = '' then
  begin
    Exit;
  end;
  mFolder := TProjectPaths.DirectoryOf(AFileName);
  if SameFolder(mFolder, ASearch.ProgramFolder) then
  begin
    Result := TRuntimeLocation.ProgramFolder;
  end
  else if InFolders(mFolder, ASearch.SystemFolders) then
  begin
    Result := TRuntimeLocation.SystemFolder;
  end
  else if UnderRoot(mFolder, ASearch.InstallationRoot) then
  begin
    Result := TRuntimeLocation.Installation;
  end
  else
  begin
    Result := TRuntimeLocation.SearchPath;
  end;
end;

class function TRuntimeLocator.Locate(const AFiles: IRuntimeFileSystem; const AName: string; AKind: TRuntimeFileKind;
  const ASearch: TRuntimeSearch; out APath: string): TRuntimeLocation;
var
  mFolders: TArray<string>;
  mFolder: string;
begin
  APath := '';
  mFolders := [ASearch.ProgramFolder] + ASearch.SystemFolders + ASearch.PathFolders + ASearch.InstallationFolders;
  for mFolder in mFolders do
  begin
    if APath = '' then
    begin
      APath := FileIn(AFiles, mFolder, AName, AKind);
    end;
  end;
  Result := Classify(APath, ASearch);
end;

end.
