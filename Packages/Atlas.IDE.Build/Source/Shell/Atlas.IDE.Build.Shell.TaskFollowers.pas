/// <summary>Was dem Lauf der Projektaufgaben folgt: Aufgaben nach dem Speichern und vor dem Start bzw. nach dem Ende
/// des Programms.</summary>
/// <remarks>
/// Was dem Lauf der Projektaufgaben folgt, in der IDE: Aufgaben nach dem Speichern (#2299,
/// Atlas.IDE.Build.Shell.TaskSaves) und Aufgaben vor dem Start und nach dem Ende des Programms (#2300,
/// Atlas.IDE.Build.Shell.StartTasks). Die Shell der Aufgaben (Atlas.IDE.Build.Shell.Tasks) meldet Anfang, Takt, fertige
/// Läufe und Ende hier an einer Stelle, statt jede Folge einzeln zu kennen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TaskFollowers;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Runner;

type
  TAtlasBuildShellTaskFollowers = class
  public
    /// <summary>Anlegen; AGetRunner liefert den Läufer (nil, solange der Teil Tasks nicht läuft), ASay eine leise
    /// Meldung in der Meldungsansicht.</summary>
    class procedure Start(const AGetRunner: TFunc<IAtlasTaskRunner>; const ASay: TProc<string>); static;
    /// <summary>Hält die Aufgaben vor dem Start und nach dem Speichern an.</summary>
    class procedure Stop; static;
    /// <summary>Takt (alle 500 ms): fällige Aufgaben nach dem Speichern starten, das Ende des Programms prüfen.
    /// </summary>
    class procedure Poll; static;
    /// <summary>Ein Lauf ist fertig (Runner.OnFinished).</summary>
    class procedure TaskFinished(const ARun: TAtlasTaskRun); static;
  end;

implementation

uses
  Atlas.IDE.Build.Shell.TaskSaves,
  Atlas.IDE.Build.Shell.StartTasks;

{ TAtlasBuildShellTaskFollowers }

class procedure TAtlasBuildShellTaskFollowers.Start(const AGetRunner: TFunc<IAtlasTaskRunner>;
  const ASay: TProc<string>);
begin
  TAtlasBuildShellTaskSaves.Start(AGetRunner, ASay);
  TAtlasBuildShellStartTasks.Start(AGetRunner, ASay);
end;

class procedure TAtlasBuildShellTaskFollowers.Stop;
begin
  TAtlasBuildShellStartTasks.Stop;
  TAtlasBuildShellTaskSaves.Stop;
end;

class procedure TAtlasBuildShellTaskFollowers.Poll;
begin
  TAtlasBuildShellTaskSaves.Poll;
  TAtlasBuildShellStartTasks.Poll;
end;

class procedure TAtlasBuildShellTaskFollowers.TaskFinished(const ARun: TAtlasTaskRun);
begin
  TAtlasBuildShellStartTasks.TaskFinished(ARun);
end;

end.
