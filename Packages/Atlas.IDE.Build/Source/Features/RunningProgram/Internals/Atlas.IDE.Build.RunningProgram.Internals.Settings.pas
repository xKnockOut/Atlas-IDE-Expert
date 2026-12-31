/// <summary>Einstellung zum laufenden Programm vor dem Build, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Build.RunningProgram.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: laufendes Programm.</summary>
  TAtlasRunningProgramValues = record
    /// <summary>Laufendes Programm vor dem Build beenden (build.stopRunningProgram, #551): ask (Rückfrage), always
    /// (ohne Rückfrage beenden) oder never (nichts tun). Programme im Debugger der IDE bleiben unberührt.</summary>
    BuildStopRunningProgram: string;
  end;

  /// <summary>Zugang zu TAtlasRunningProgramValues.</summary>
  TAtlasRunningProgramSettings = class(TAtlasModuleSettings<TAtlasRunningProgramValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasRunningProgramValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasRunningProgramValues); override;
  end;

implementation

{ TAtlasRunningProgramSettings }

class procedure TAtlasRunningProgramSettings.Exchange(
  var AValues: TAtlasRunningProgramValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('BuildStopRunningProgram', AValues.BuildStopRunningProgram);
end;

class procedure TAtlasRunningProgramSettings.Normalize(var AValues: TAtlasRunningProgramValues);
begin
  AValues.BuildStopRunningProgram := Choice(AValues.BuildStopRunningProgram, cStopRunningProgramNames);
end;

end.
