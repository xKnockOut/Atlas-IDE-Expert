/// <summary>Komposition von --build: was Core.BackgroundBuild von außen braucht.</summary>
/// <remarks>
/// Komposition des Baus im Hintergrund (#2303): installierte Delphi-Versionen, Prozessläufer, Kommandoprozessor,
/// PowerShell und Ordner. Programme stehen mit vollem Pfad da: Windows sucht einen Programmnamen beim Start eines
/// Prozesses nicht über PATH, und im aktuellen Ordner soll nichts gefunden werden.</remarks>
unit Shell.Composition.BackgroundBuild;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Logging.Contract,
  Core.BackgroundBuild,
  Core.Workspace.Setup;

type
  /// <summary>Setzt den Host von --build zusammen.</summary>
  TShellBackgroundBuild = class
  public
    /// <summary>Host mit den Installationen aus AFactories, Prozessen aus ANewProcess und dem Protokoll
    /// ALogger.</summary>
    class function Host(const AFactories: TCoreWorkspaceFactories; const ANewProcess: TFunc<ICompilerProcess>;
      const ALogger: ILogger): TCoreBuildHost; static;
    /// <summary>PowerShell 7 (pwsh) aus dem Suchpfad APath, sonst die Windows PowerShell unter ASystemRoot; leer, wenn
    /// es keine gibt.</summary>
    class function PowerShellIn(const APath, ASystemRoot: string): string; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.VersionControl.Repository.Tools,
  Core.Compiler;

/// <summary>Programm AName im Suchpfad APath, sonst in AFolders; leer, wenn es nirgends liegt.</summary>
function ProgramIn(const AName, APath: string; const AFolders: TArray<string>): string;
begin
  Result := TAtlasVcsTools.Locate(AName, APath, AFolders,
    function(const AFileName: string): Boolean
    begin
      Result := FileExists(AFileName);
    end);
end;

{ TShellBackgroundBuild }

class function TShellBackgroundBuild.Host(const AFactories: TCoreWorkspaceFactories;
  const ANewProcess: TFunc<ICompilerProcess>; const ALogger: ILogger): TCoreBuildHost;
begin
  Result := Default(TCoreBuildHost);
  Result.Factories := AFactories;
  Result.NewProcess := ANewProcess;
  Result.Logger := ALogger;
  Result.CommandShell := GetEnvironmentVariable('ComSpec');
  Result.PowerShell := PowerShellIn(GetEnvironmentVariable('PATH'), GetEnvironmentVariable('SystemRoot'));
  Result.TempFolder := TPath.GetTempPath;
  Result.EditionsFile := TCoreCompilerEditions.DefaultFile;
end;

class function TShellBackgroundBuild.PowerShellIn(const APath, ASystemRoot: string): string;
var
  mFolder: string;
begin
  Result := ProgramIn('pwsh', APath, nil);
  if (Result = '') and (ASystemRoot <> '') then
  begin
    mFolder := TPath.Combine(TPath.Combine(ASystemRoot, 'System32'), 'WindowsPowerShell');
    Result := ProgramIn('powershell', '', [TPath.Combine(mFolder, 'v1.0')]);
  end;
end;

end.
