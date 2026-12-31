/// <summary>Zusammengesetzte Schalter aus den wirksamen Einstellungen des Plugins.</summary>
/// <remarks>
/// Zusammengesetzte Schalter aus den wirksamen Einstellungen des Plugins (#1967), für Atlas.ToolsApi.Problems.*,
/// Atlas.IDE.Rules und Atlas.Plugin.Problems.Plan:
/// - Inline-Diagnosen: nur mit Hauptschalter und Problemen an, sonst Off; die Stufe aus der Einstellung
///   InlineDiagnostics.
/// - Zähler der Befunde in der Statusleiste der IDE: nur, wenn die eigene Statusleiste des Editors die Befunde nicht
///   schon zeigt (sonst stünden sie doppelt da).
/// - Befunde beim Debuggen (#2962): Solange ein Programm im Debugger läuft, blendet problems.hideWhileDebugging
///   Wellenlinien, Fehlertext am Zeilenende und Befunde im Hover aus, damit die Debug-Werte frei bleiben.
/// </remarks>
unit Atlas.Plugin.Problems.Switches;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Problems.InlineHints;

type
  TAtlasProblemSwitches = class
  public
    /// <summary>Stufe der Inline-Diagnosen; Off ohne Hauptschalter oder ohne Problemmarkierungen.</summary>
    class function InlineDiagnostics(const ASettings: TAtlasPluginSettings): TAtlasInlineDiagnosticsMode; static;
    /// <summary>Befundzähler in der Statusleiste der IDE zeigen?</summary>
    class function ProblemsStatusCounter(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Befunde im Editor ausblenden (#2962)? Nur, solange ADebugging (ein Programm läuft im Debugger) und
    /// die Einstellung an ist.</summary>
    class function HiddenWhileDebugging(const ASettings: TAtlasPluginSettings; ADebugging: Boolean): Boolean;
      static;
  end;

implementation

uses
  Atlas.Plugin.Settings.StatusBarItems;

{ TAtlasProblemSwitches }

class function TAtlasProblemSwitches.InlineDiagnostics(
  const ASettings: TAtlasPluginSettings): TAtlasInlineDiagnosticsMode;
begin
  Result := TAtlasInlineDiagnosticsMode.Off;
  if ASettings.Enabled and ASettings.Problems then
  begin
    Result := TAtlasInlineDiagnostics.ModeOf(ASettings.InlineDiagnostics);
  end;
end;

class function TAtlasProblemSwitches.ProblemsStatusCounter(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.Enabled and ASettings.Problems and ASettings.ProblemsStatusCounter and
    not (ASettings.EditorStatusBar and TAtlasStatusBarItems.Contains(
    TAtlasStatusBarItems.Parse(ASettings.EditorStatusBarItems), TAtlasStatusBarItems.cFindings));
end;

class function TAtlasProblemSwitches.HiddenWhileDebugging(const ASettings: TAtlasPluginSettings;
  ADebugging: Boolean): Boolean;
begin
  Result := ADebugging and ASettings.ProblemsHideWhileDebugging;
end;

end.
