/// <summary>Verträge des Starters der Projektaufgaben: was er von der IDE über Projekt und Edition braucht.</summary>
/// <remarks>
/// Die Shell füllt TAtlasTaskLauncherHost aus der Open Tools API; der Starter
/// (Atlas.IDE.Build.Tasks.Providers.Launcher) setzt damit die Variablen einer Aufgabe ein und ordnet Fundstellen den
/// Dateien des Projekts zu.</remarks>
unit Atlas.IDE.Build.Tasks.Contract.Launcher;

interface

uses
  System.SysUtils;

type
  /// <summary>Werte der Variablen ${…}.</summary>
  TAtlasTaskVariables = record
    ProjectDir: string;
    GroupDir: string;
    FileName: string;
    Config: string;
    Platform: string;
    Bds: string;
    /// <summary>Text mit eingesetzten Variablen; unbekannte bleiben stehen.</summary>
    function Expand(const AText: string): string;
  end;

  /// <summary>Dateien des geladenen Projekts AProject und sein Suchpfad, wie er in den
  /// Projektoptionen steht (der Starter löst relative Einträge auf).</summary>
  TAtlasTaskProjectFiles = reference to function(const AProject: string; out ASearchPath: TArray<string>):
    TArray<string>;

  /// <summary>Was der Starter von der IDE braucht; setzt die Shell.</summary>
  TAtlasTaskLauncherHost = record
    /// <summary>Variablen ${…} des Projekts.</summary>
    VariablesOf: TFunc<string, TAtlasTaskVariables>;
    ProjectFilesOf: TAtlasTaskProjectFiles;
    /// <summary>Fehlt dieser Edition der Kommandozeilen-Compiler (#1822)?</summary>
    CommandLineMissing: TFunc<Boolean>;
  end;

implementation

{ TAtlasTaskVariables }

function TAtlasTaskVariables.Expand(const AText: string): string;
begin
  Result := AText;
  if Pos('${', Result) = 0 then
  begin
    Exit;
  end;
  Result := StringReplace(Result, '${projectDir}', ProjectDir, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${groupDir}', GroupDir, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${fileDir}', ExtractFileDir(FileName), [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${file}', FileName, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${config}', Config, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${platform}', Platform, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${BDS}', Bds, [rfReplaceAll, rfIgnoreCase]);
end;

end.
