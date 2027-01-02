/// <summary>Einstellungen des Plugins, Bereich Prüfregeln (problems.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Prüfregeln (problems.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.Values)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Rules;

interface

uses
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Kleinster Wert von problems.newCode.days (#2405).</summary>
  cMinNewCodeDays = 1;
  /// <summary>Größter Wert von problems.newCode.days.</summary>
  cMaxNewCodeDays = 365;

type
  /// <summary>Plugin-Einstellungen: Prüfregeln und Problemliste.</summary>
  TAtlasPluginRulesSettings = record
    /// <summary>Fenster „Atlas-Prüfung“ (#909): verfügbar (aus = kein Menüeintrag, kein Fenster); nur mit Problems.
    /// </summary>
    ProblemsWindow: Boolean;
    /// <summary>Bereich des Fensters: 'file', 'project', 'group' (Vorgabe).</summary>
    ProblemsWindowScope: string;
    /// <summary>Einzelne Projekte der Gruppe in der Bereichsliste des Fensters (#1843).</summary>
    ProblemsWindowScopeProjects: Boolean;
    /// <summary>Gewähltes Einzelprojekt (Name ohne Endung) bei Bereich 'project' (#1843); '' = aktives Projekt.
    /// </summary>
    ProblemsWindowScopeProject: string;
    /// <summary>Gruppierung: 'none', 'file' (Vorgabe), 'rule', 'category'.</summary>
    ProblemsWindowGroupBy: string;
    /// <summary>Spalten mit Reihenfolge, Breite und Sichtbarkeit ("kind:70,-rule,…", TAtlasFindings.ParseColumns); '' =
    /// alle in der Vorgabe-Reihenfolge.</summary>
    ProblemsWindowColumns: string;
    /// <summary>Ausgeblendete Elemente der Werkzeugleiste und Statuszeile (#3541, TAtlasProblemsBar); '' = alle
    /// sichtbar.</summary>
    ProblemsWindowHiddenControls: string;
    /// <summary>Compilermeldungen (dcc) im Fenster mit anzeigen.</summary>
    ProblemsWindowCompiler: Boolean;
    /// <summary>Eintrag zur Cursorzeile im Fenster markieren.</summary>
    ProblemsWindowFollowCursor: Boolean;
    /// <summary>Offene Units zuerst (#1108): aktive Unit oben angepinnt, geöffnete darunter, nicht geöffnete danach;
    /// Hauptschalter von ProblemsWindowClosedUnits und ProblemsWindowShowCleanActive.</summary>
    ProblemsWindowOpenFirst: Boolean;
    /// <summary>Nicht geöffnete Units: 'dimmed' (Vorgabe, ausgegraut), 'normal' (nur einsortiert), 'hidden'.</summary>
    ProblemsWindowClosedUnits: string;
    /// <summary>Aktive Unit auch ohne Befunde oben zeigen („Keine Befunde“ bzw. „wird geprüft …“).</summary>
    ProblemsWindowShowCleanActive: Boolean;
    /// <summary>Hinweise, die der Editor nur abblendet (ungenutzte uses, uses nur für die implementation), auch im
    /// Fenster „Atlas-Prüfung“ auflisten (problems.window.hints); Vorgabe an.</summary>
    ProblemsWindowHints: Boolean;
    /// <summary>Schalter „Nur neu“ im Fenster (#2374, problems.newCode): nur Befunde in geänderten Zeilen gegenüber
    /// problems.newCode.base; Vorgabe aus, wird gemerkt.</summary>
    ProblemsNewCode: Boolean;
    /// <summary>Was als neuer Code gilt (#2405, problems.newCode.base): branch (Abzweig vom Hauptzweig, Vorgabe),
    /// uncommitted (nicht übertragen) oder days (letzte ProblemsNewCodeDays Tage). Gemeinsame Wahl für „Nur neuer
    /// Code“ und „Geänderter Code ohne Test“.</summary>
    ProblemsNewCodeBase: string;
    /// <summary>Tage für die Basis days (#2405, problems.newCode.days, 1 bis 365).</summary>
    ProblemsNewCodeDays: Integer;
    /// <summary>Bestätigt der Build einen Atlas-Befund (gleiche Zeile, gleicher Code, #1024): 'merge' (Vorgabe)
    /// zeigt nur den Atlas-Befund mit Marke „Atlas + dcc“, 'both' beide Meldungen.</summary>
    ProblemsCompilerMerge: string;
    /// <summary>Compilercode (E2035 …) in Meldung, Spalte „Compiler“ und Hover zeigen (#1024).</summary>
    ProblemsShowCompilerCode: Boolean;
    /// <summary>Weg eines Datenflussbefunds zeigen (#2574, problems.findingPath): Marken ①②③ und Leiste im Editor,
    /// Unterzeilen im Fenster, „Pfad zeigen“ im Hover.</summary>
    ProblemsFindingPath: Boolean;
    /// <summary>Leiste mit den Befundzahlen je Unit oben im Editor (#2571, problems.unitSummary).</summary>
    ProblemsUnitSummary: Boolean;
    /// <summary>Ab so vielen Befunden einer Unit (Hinweise zählen mit) erscheint die Leiste (#2571,
    /// problems.unitSummaryMin, 1 bis 9999).</summary>
    ProblemsUnitSummaryMin: Integer;
    /// <summary>So lange (ms ohne Änderung) werden neue Hinweise und Warnungen in der getippten Routine
    /// zurückgehalten (#2573, problems.typingHoldMs, 0 = aus, bis 30000).</summary>
    ProblemsTypingHoldMs: Integer;
    /// <summary>Was zurückgehalten wird (#2573, problems.typingHoldSeverity): hints oder hintsAndWarnings.</summary>
    ProblemsTypingHoldSeverity: string;
    /// <summary>Fehler der IDE (Error Insight) nach jeder Prüfung abfragen und im Fenster „Atlas-Prüfung“ neben die
    /// Atlas-Befunde stellen (#1819, problems.ideErrors); Vorgabe aus.</summary>
    ProblemsIdeErrors: Boolean;
    /// <summary>Delphi-Version (CompilerVersion), in der ein Abruf von Error Insight zu lange dauerte; dort fragt Atlas
    /// nicht mehr nach, bis problems.ideErrors wieder eingeschaltet wird ('' = nie zu lange).</summary>
    ProblemsIdeErrorsSlowIn: string;
    /// <summary>Wann die offene Datei geprüft wird (problems.update): 'live' (beim Tippen, Vorgabe), 'save' (beim
    /// Speichern), 'manual' (nur auf Anforderung). Ersetzt ProblemsLive (#909).</summary>
    ProblemsUpdate: string;
    /// <summary>Verzögerung der Live-Prüfung nach der letzten Änderung in ms (problems.liveDelayMs, 100 bis
    /// 10000).</summary>
    ProblemsLiveDelayMs: Integer;
    /// <summary>Probleme zusätzlich im Meldungsfenster auflisten (Gruppe „Atlas-Probleme“); nur mit Problems. Seit
    /// Fenster „Atlas-Prüfung“ (#909) Vorgabe aus. Registry-Name ProblemsMessageList: Der frühere Name ProblemsList
    /// trug bei fast allen Installationen die alte Vorgabe „an“, weil Save alle Werte schreibt; er gilt bewusst nicht
    /// mehr (kein x-renamedFrom).
    /// </summary>
    ProblemsMessageList: Boolean;
    /// <summary>Modul-Schalter ruleChecks.enabled (#1454): Prüfregeln; aus = die wirksamen Werte aller Einstellungen
    /// des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    RuleChecksEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginRulesSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Settings.ProblemsBar,
  Atlas.Plugin.Settings.ProblemsTypingHold,
  Atlas.Plugin.Settings.ProblemsUpdate;

const
  /// <summary>Grenzen und Vorgabe von problems.unitSummaryMin (#2571).</summary>
  cUnitSummaryMinLow = 1;
  cUnitSummaryMinHigh = 9999;
  cUnitSummaryMinDefault = 1;
  /// <summary>Vorgabe von problems.newCode.days (#2405).</summary>
  cDefaultNewCodeDays = 30;

{ TAtlasPluginRulesSettings }

class function TAtlasPluginRulesSettings.Defaults: TAtlasPluginRulesSettings;
begin
  Result.ProblemsWindow := True;
  Result.ProblemsWindowScope := 'group';
  Result.ProblemsWindowScopeProjects := True;
  Result.ProblemsWindowScopeProject := '';
  Result.ProblemsWindowGroupBy := 'file';
  Result.ProblemsWindowColumns := '';
  Result.ProblemsWindowHiddenControls := '';
  Result.ProblemsWindowCompiler := False;
  Result.ProblemsWindowFollowCursor := True;
  Result.ProblemsWindowOpenFirst := True;
  Result.ProblemsWindowClosedUnits := 'dimmed';
  Result.ProblemsWindowShowCleanActive := True;
  Result.ProblemsWindowHints := True;
  Result.ProblemsNewCode := False;
  Result.ProblemsNewCodeBase := 'branch';
  Result.ProblemsNewCodeDays := cDefaultNewCodeDays;
  Result.ProblemsCompilerMerge := 'merge';
  Result.ProblemsShowCompilerCode := True;
  Result.ProblemsFindingPath := True;
  Result.ProblemsUnitSummary := True;
  Result.ProblemsUnitSummaryMin := cUnitSummaryMinDefault;
  Result.ProblemsTypingHoldMs := TAtlasTypingHoldSetting.cDefaultMs;
  Result.ProblemsTypingHoldSeverity := TAtlasTypingHoldSetting.cValues[TAtlasTypingHoldSeverity.HintsAndWarnings];
  Result.ProblemsIdeErrors := False;
  Result.ProblemsIdeErrorsSlowIn := '';
  Result.ProblemsUpdate := TAtlasProblemsUpdateSetting.Name(TAtlasProblemsUpdate.Live);
  Result.ProblemsLiveDelayMs := TAtlasProblemsUpdateSetting.cDefaultDelayMs;
  Result.ProblemsMessageList := False;
  Result.RuleChecksEnabled := True;
end;

procedure TAtlasPluginRulesSettings.Normalize;
begin
  ProblemsWindowScope := Choice(ProblemsWindowScope, ['group', 'file', 'project']);
  ProblemsWindowScopeProject := Trim(ProblemsWindowScopeProject);
  ProblemsWindowGroupBy := Choice(ProblemsWindowGroupBy, ['file', 'none', 'rule', 'category']);
  ProblemsWindowHiddenControls := TAtlasProblemsBar.Normalize(ProblemsWindowHiddenControls);
  ProblemsWindowClosedUnits := Choice(ProblemsWindowClosedUnits, ['dimmed', 'normal', 'hidden']);
  ProblemsNewCodeBase := Choice(ProblemsNewCodeBase, ['branch', 'uncommitted', 'days']);
  ProblemsNewCodeDays := EnsureRange(ProblemsNewCodeDays, cMinNewCodeDays, cMaxNewCodeDays);
  ProblemsCompilerMerge := Choice(ProblemsCompilerMerge, ['merge', 'both']);
  ProblemsUpdate := TAtlasProblemsUpdateSetting.Normalize(ProblemsUpdate);
  ProblemsLiveDelayMs := TAtlasProblemsUpdateSetting.ClampDelay(ProblemsLiveDelayMs);
  ProblemsUnitSummaryMin := EnsureRange(ProblemsUnitSummaryMin, cUnitSummaryMinLow, cUnitSummaryMinHigh);
  ProblemsTypingHoldMs := TAtlasTypingHoldSetting.ClampMs(ProblemsTypingHoldMs);
  ProblemsTypingHoldSeverity := TAtlasTypingHoldSetting.Normalize(ProblemsTypingHoldSeverity);
end;

procedure TAtlasPluginRulesSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('ProblemsWindow', ProblemsWindow);
  AIo.Text('ProblemsWindowScope', ProblemsWindowScope);
  AIo.Flag('ProblemsWindowScopeProjects', ProblemsWindowScopeProjects);
  AIo.Text('ProblemsWindowScopeProject', ProblemsWindowScopeProject);
  AIo.Text('ProblemsWindowGroupBy', ProblemsWindowGroupBy);
  AIo.Text('ProblemsWindowColumns', ProblemsWindowColumns);
  AIo.Text('ProblemsWindowHiddenControls', ProblemsWindowHiddenControls);
  AIo.Flag('ProblemsWindowCompiler', ProblemsWindowCompiler);
  AIo.Flag('ProblemsWindowFollowCursor', ProblemsWindowFollowCursor);
  AIo.Flag('ProblemsWindowOpenFirst', ProblemsWindowOpenFirst);
  AIo.Text('ProblemsWindowClosedUnits', ProblemsWindowClosedUnits);
  AIo.Flag('ProblemsWindowShowCleanActive', ProblemsWindowShowCleanActive);
  AIo.Flag('ProblemsWindowHints', ProblemsWindowHints);
  AIo.Flag('ProblemsNewCode', ProblemsNewCode);
  AIo.Text('ProblemsNewCodeBase', ProblemsNewCodeBase);
  AIo.Number('ProblemsNewCodeDays', ProblemsNewCodeDays);
  AIo.Text('ProblemsCompilerMerge', ProblemsCompilerMerge);
  AIo.Flag('ProblemsShowCompilerCode', ProblemsShowCompilerCode);
  AIo.Flag('ProblemsFindingPath', ProblemsFindingPath);
  AIo.Flag('ProblemsUnitSummary', ProblemsUnitSummary);
  AIo.Number('ProblemsUnitSummaryMin', ProblemsUnitSummaryMin);
  AIo.Number('ProblemsTypingHoldMs', ProblemsTypingHoldMs);
  AIo.Text('ProblemsTypingHoldSeverity', ProblemsTypingHoldSeverity);
  AIo.Flag('ProblemsIdeErrors', ProblemsIdeErrors);
  AIo.Text('ProblemsIdeErrorsSlowIn', ProblemsIdeErrorsSlowIn);
  // Vor problems.update: problems.live (#909) übernehmen, an = live, aus = beim Speichern.
  if not AIo.Writing and (AIo.Store.ReadString('ProblemsUpdate', '') = '') then
  begin
    ProblemsUpdate := TAtlasProblemsUpdateSetting.FromLive(AIo.Store.ReadInteger('ProblemsLive', 1) <> 0);
  end
  else
  begin
    AIo.Text('ProblemsUpdate', ProblemsUpdate);
  end;
  AIo.Number('ProblemsLiveDelayMs', ProblemsLiveDelayMs);
  AIo.Flag('ProblemsMessageList', ProblemsMessageList);
  AIo.Flag('RuleChecksEnabled', RuleChecksEnabled);
end;

end.
