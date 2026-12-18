/// <summary>Suchordner für Laufzeitdateien aus der Umgebung des Rechners.</summary>
/// <remarks>
/// Host-Adapter: Suchordner für Laufzeitdateien (#573) aus der Umgebung des Rechners. Windows sucht eine DLL im
/// Ordner des Programms, im Systemordner und in den Ordnern aus PATH; hier stehen die beiden letzten. Ein
/// 32-Bit-Programm sieht auf einem 64-Bit-Windows SysWOW64 statt System32. Unter Linux gibt es keine; die Listen
/// sind dann leer.</remarks>
unit Adapters.RuntimeFiles.Environment;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract;

type
  TRuntimeFilesEnvironment = class
  public
    /// <summary>Systemordner und PATH für die Plattform APlatform (Win32, Win64) nach den Werten AWindowsDir und
    /// APath der Umgebung; AIsFolder prüft, ob ein Ordner existiert (SysWOW64).</summary>
    class function SearchOf(const APlatform, AWindowsDir, APath: string; const AIsFolder: TFunc<string, Boolean>):
      TRuntimeSearch; static;
    /// <summary>Wie SearchOf mit der Umgebung dieses Prozesses und der Platte.</summary>
    class function Search(const APlatform: string): TRuntimeSearch; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Projects.Paths;

const
  cWin32 = 'Win32';

/// <summary>Einträge von PATH ohne leere und ohne Anführungszeichen.</summary>
function FoldersOf(const APath: string): TArray<string>;
var
  mFolder: string;
begin
  Result := nil;
  for mFolder in APath.Split([';']) do
  begin
    if Trim(AnsiDequotedStr(Trim(mFolder), '"')) <> '' then
    begin
      Result := Result + [Trim(AnsiDequotedStr(Trim(mFolder), '"'))];
    end;
  end;
end;

{ TRuntimeFilesEnvironment }

class function TRuntimeFilesEnvironment.SearchOf(const APlatform, AWindowsDir, APath: string;
  const AIsFolder: TFunc<string, Boolean>): TRuntimeSearch;
var
  mWow64: string;
begin
  Result := Default(TRuntimeSearch);
  Result.PathFolders := FoldersOf(APath);
  if AWindowsDir = '' then
  begin
    Exit;
  end;
  mWow64 := TProjectPaths.Combine(AWindowsDir, 'SysWOW64');
  if SameText(APlatform, cWin32) and AIsFolder(mWow64) then
  begin
    Result.SystemFolders := [mWow64, AWindowsDir];
  end
  else
  begin
    Result.SystemFolders := [TProjectPaths.Combine(AWindowsDir, 'System32'), AWindowsDir];
  end;
end;

class function TRuntimeFilesEnvironment.Search(const APlatform: string): TRuntimeSearch;
begin
  Result := SearchOf(APlatform, GetEnvironmentVariable('windir'), GetEnvironmentVariable('PATH'),
    function(AFolder: string): Boolean
    begin
      Result := TDirectory.Exists(AFolder);
    end);
end;

end.
