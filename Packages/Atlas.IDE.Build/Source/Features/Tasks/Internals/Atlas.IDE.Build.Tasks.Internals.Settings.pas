/// <summary>Einstellungen der Aufgaben (tasks.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Build.Tasks.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Aufgaben.</summary>
  TAtlasTasksValues = record
    /// <summary>Fundstellen der Ausgabe als Befunde in Problemliste und Editor (tasks.problemsFromOutput); aus = nur
    /// die Ausgabe im Register „Atlas-Aufgaben“.</summary>
    TasksProblemsFromOutput: Boolean;
    /// <summary>Aufgaben der Gruppe „check“ vor jedem Compile/Build (tasks.beforeBuild): off, warn (Build läuft,
    /// Befunde erscheinen) oder block (Exit-Code ungleich 0 oder Fehler brechen den Build ab). „beforeBuild“ einer
    /// Aufgabe überschreibt den Wert.</summary>
    TasksBeforeBuild: string;
    /// <summary>Geänderte Dateien vor dem Start einer Aufgabe speichern (tasks.saveBeforeRun).</summary>
    TasksSaveBeforeRun: Boolean;
    /// <summary>„Alle Prüfungen ausführen“ und der Lauf vor dem Build starten die check-Aufgaben gleichzeitig
    /// (tasks.runChecksParallel); aus = nacheinander.</summary>
    TasksRunChecksParallel: Boolean;
    /// <summary>Register „Atlas-Aufgaben“ zeigt nur die erkannten Fundstellen (tasks.onlyFindings); aus = die ganze
    /// Ausgabe. Umschaltbar über den Befehl „Aufgaben: nur Befunde / ganze Ausgabe“.</summary>
    TasksOnlyFindings: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTasksValues.</summary>
  TAtlasTasksSettings = class(TAtlasModuleSettings<TAtlasTasksValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTasksValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasTasksValues); override;
  end;

implementation

{ TAtlasTasksSettings }

class procedure TAtlasTasksSettings.Exchange(var AValues: TAtlasTasksValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TasksProblemsFromOutput', AValues.TasksProblemsFromOutput);
  AIo.Text('TasksBeforeBuild', AValues.TasksBeforeBuild);
  AIo.Flag('TasksSaveBeforeRun', AValues.TasksSaveBeforeRun);
  AIo.Flag('TasksRunChecksParallel', AValues.TasksRunChecksParallel);
  AIo.Flag('TasksOnlyFindings', AValues.TasksOnlyFindings);
end;

class procedure TAtlasTasksSettings.Normalize(var AValues: TAtlasTasksValues);
begin
  AValues.TasksBeforeBuild := Choice(AValues.TasksBeforeBuild, cTasksBeforeBuildNames);
end;

end.
