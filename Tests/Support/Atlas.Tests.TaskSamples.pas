unit Atlas.Tests.TaskSamples;

// Musteraufgaben für Tests der Projektaufgaben.

interface

uses
  Atlas.IDE.Build.Tasks.Contract;

type
  TTaskSamples = class
  public
    /// <summary>Aufgabe „Lint“ mit Argument, Ordner und Umgebung, die beim Speichern startet, mit Befehl ACommand.
    /// </summary>
    class function Lint(const ACommand: string): TAtlasTaskDefinition; static;
  end;

implementation

class function TTaskSamples.Lint(const ACommand: string): TAtlasTaskDefinition;
begin
  Result := Default(TAtlasTaskDefinition);
  Result.Name := 'Lint';
  Result.Command := ACommand;
  Result.Args := TArray<string>.Create('--all');
  Result.Cwd := 'src';
  Result.EnvNames := TArray<string>.Create('MODE');
  Result.EnvValues := TArray<string>.Create('ci');
  Result.RunOn := TAtlasTaskRunOn.Save;
end;

end.
