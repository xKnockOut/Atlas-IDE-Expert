/// <summary>Einstellungen der Compilerschalter, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Build.CompilerSwitches.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Compilerschalter.</summary>
  TAtlasCompilerSwitchesValues = record
    /// <summary>Fenster „Compiler-Schalter“ (#558, build.compilerSwitches, Befehl Atlas.CompilerSwitches): wirksame
    /// Schalter R, Q, O, C, I, A, HINTS, WARNINGS, abgeschaltete Warnungen und aktive Symbole an der Cursorposition
    /// mit Herkunft (Projektoption, Include-Datei, Direktive mit Zeile); Abweichungen von der .dproj hervorgehoben.
    /// Aus = kein Fenster, kein Befehl, keine Anfrage.</summary>
    BuildCompilerSwitches: Boolean;
    /// <summary>Feld in der Statusleiste mit den Schaltern, die an der Cursorposition von der .dproj abweichen („R−
    /// Q− HINTS OFF“; #558, build.showSwitchesInStatusBar); ohne Abweichung kein Feld. Ein Klick öffnet das Fenster
    /// „Compiler-Schalter“.</summary>
    BuildSwitchesInStatusBar: Boolean;
  end;

  /// <summary>Zugang zu TAtlasCompilerSwitchesValues.</summary>
  TAtlasCompilerSwitchesSettings = class(TAtlasModuleSettings<TAtlasCompilerSwitchesValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasCompilerSwitchesValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasCompilerSwitchesSettings }

class procedure TAtlasCompilerSwitchesSettings.Exchange(
  var AValues: TAtlasCompilerSwitchesValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BuildCompilerSwitches', AValues.BuildCompilerSwitches);
  AIo.Flag('BuildSwitchesInStatusBar', AValues.BuildSwitchesInStatusBar);
end;

end.
