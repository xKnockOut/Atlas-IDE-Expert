/// <summary>Einstellungen des Plugins, Bereich Debuggen (debug.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Debuggen (debug.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Debug;

interface

uses
  Atlas.Plugin.Settings.KeyCodes,
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Treffer je Reihe des Logpunkt-Verlaufs (#2552, debug.logpoints.recordLimit).</summary>
  cMinLogpointRecordLimit = 10;
  cMaxLogpointRecordLimit = 1000000;
  cDefaultLogpointRecordLimit = 10000;
  cDefaultDataSetTablePageSize = 50;
  /// <summary>Werte von debug.evaluateWindow.dataSetTable.moveCursor (#3024); die Vorgabe ist „ask“.</summary>
  cDataSetTableMoveCursorValues: array[0..2] of string = ('never', 'ask', 'always');
  /// <summary>Vorgabe von debug.eventLogColors (#580): Muster=Farbe, durch „;“ getrennt.</summary>
  cDefaultEventLogColors = '[FEHLER]=#D13438; [ERROR]=#D13438; [WARN]=#C19C00';
  /// <summary>Vorgabe von debug.logpointPrefix (#583).</summary>
  cDefaultLogpointPrefix = '[LOG]';
  /// <summary>Werte von debug.closeOpenedFiles (#842) in der Reihenfolge von TAtlasCloseOpenedFiles; Vorgabe ask.
  /// </summary>
  cCloseOpenedFilesModes: array[0..2] of string = ('off', 'ask', 'auto');
  /// <summary>Vorgabe von debug.reattach.key (#2171): Umschalt+Alt+P.</summary>
  cDefaultReattachKey = cKeyShift + cKeyAlt + Ord('P');

type
  /// <summary>Plugin-Einstellungen: Debuggen.</summary>
  TAtlasPluginDebugSettings = record
    /// <summary>Variablenwerte im Hover beim Debuggen (#891, debug.hoverValues): Bei angehaltenem Prozess wertet
    /// Atlas den Ausdruck unter der Maus über den Debugger der IDE aus und zeigt den Wert oben im Tooltip (bzw.
    /// im Tooltip der IDE, wenn der eigene aus ist); aus = kein Wert.</summary>
    DebugHoverValues: Boolean;
    /// <summary>Visualisierer für häufige Typen (#835, debug.visualizers): Ersatztexte für Listen, Dictionaries,
    /// Datenmengen, Bytes und Streams, JSON, Farben, TGUID, Geometrie und Grafiken im Hover, in Überwachten
    /// Ausdrücken und Lokalen Variablen, dazu das Ansichtsfenster über die Lupe; aus = die IDE zeigt ihre Texte.
    /// </summary>
    DebugVisualizers: Boolean;
    /// <summary>Arten der Visualisierer (debug.visualizers.types), kommagetrennt, normalisiert.</summary>
    DebugVisualizerTypes: string;
    /// <summary>Höchstlänge des Ersatztexts (debug.visualizers.maxLength).</summary>
    DebugVisualizerMaxLength: Integer;
    /// <summary>Gezielt hineinspringen (#836, debug.stepIntoTarget): Befehl mit Tastenkürzel, Kontextmenü und
    /// Befehlspalette, der im angehaltenen Zustand die Aufrufe der Anweisung zur Wahl stellt; aus = Kürzel frei, kein
    /// Menüeintrag.</summary>
    DebugStepIntoTarget: Boolean;
    /// <summary>Tastenkürzel „Gezielt hineinspringen“ (debug.stepIntoTarget.key, 0 = keins).</summary>
    DebugStepIntoTargetKey: Integer;
    /// <summary>„Debug-Zustand festhalten“ (#582, debug.note): Befehl, der im angehaltenen Programm Ort, Aufrufstapel,
    /// lokale Variablen, überwachte Ausdrücke, letzte Exception und das Ende des Ereignisprotokolls als
    /// Markdown-Notiz in die Zwischenablage legt. Aus = kein Befehl.</summary>
    DebugNote: Boolean;
    /// <summary>Erneut anhängen (#2171, debug.reattach): Atlas merkt den Pfad angehängter Prozesse je
    /// Projektgruppe; Befehle „Erneut an … anhängen“ und „Anhängen, sobald gestartet …“ im Menü Start. Aus = keine
    /// Einträge, kein Merken, kein Warten.</summary>
    DebugReattach: Boolean;
    /// <summary>Tastenkürzel „Erneut anhängen“ (#2171, debug.reattach.key; 0 = keins).</summary>
    DebugReattachKey: Integer;
    /// <summary>Startprofile (#575, startProfiles.enabled): Befehl „Startprofil: …“ (Atlas.StartProfile) mit Tipp,
    /// Feld in der Statusleiste und Setzen der Startoptionen des Projekts; aus = Befehl, Tipp und Feld
    /// verschwinden, die Startoptionen der IDE bleiben, wie sie sind.</summary>
    StartProfiles: Boolean;
    /// <summary>Modul-Schalter debug.enabled (#1454): Debugger; aus = die wirksamen Werte aller Einstellungen des
    /// Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    DebugEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginDebugSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben ab debug.inlineValues (Werte, Halt, Protokoll, Neustart, Anhängen, Start); Teil von
    /// Defaults.</summary>
    procedure SetStopAndLaunchDefaults;
    /// <summary>Werte ab debug.inlineValues über AIo lesen bzw. schreiben; Teil von Exchange.</summary>
    procedure ExchangeStopAndLaunch(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Haltepunkte (Ereignis, Datenzugriff, Prüfung, Methoden, Fenster …); Teil von
    /// Defaults.</summary>
    procedure SetBreakpointDefaults;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Text.StepFilter;

{ TAtlasPluginDebugSettings }

class function TAtlasPluginDebugSettings.Defaults: TAtlasPluginDebugSettings;
begin
  Result.DebugHoverValues := True;
  Result.DebugVisualizers := True;
  Result.DebugVisualizerTypes := TAtlasVisualizerSettings.KindsText(TAtlasVisualizerSettings.cAllKinds);
  Result.DebugVisualizerMaxLength := TAtlasVisualizerSettings.cDefaultMaxLength;
  Result.DebugStepIntoTarget := True;
  Result.DebugStepIntoTargetKey := cKeyCtrl + cKeyAlt + cKeyF7; // Strg+Alt+F7
  Result.SetBreakpointDefaults;
  Result.SetStopAndLaunchDefaults;
end;

procedure TAtlasPluginDebugSettings.Normalize;
begin
  DebugStepIntoTargetKey := EnsureRange(DebugStepIntoTargetKey, 0, $FFFF);
  DebugReattachKey := EnsureRange(DebugReattachKey, 0, $FFFF);
  DebugVisualizerTypes := TAtlasVisualizerSettings.NormalizeKinds(DebugVisualizerTypes);
  DebugVisualizerMaxLength := EnsureRange(DebugVisualizerMaxLength, TAtlasVisualizerSettings.cMinMaxLength,
    TAtlasVisualizerSettings.cMaxMaxLength);
end;

procedure TAtlasPluginDebugSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DebugHoverValues', DebugHoverValues);
  AIo.Flag('DebugVisualizers', DebugVisualizers);
  AIo.Text('DebugVisualizerTypes', DebugVisualizerTypes);
  AIo.Number('DebugVisualizerMaxLength', DebugVisualizerMaxLength);
  AIo.Flag('DebugStepIntoTarget', DebugStepIntoTarget);
  AIo.Number('DebugStepIntoTargetKey', DebugStepIntoTargetKey);
  ExchangeStopAndLaunch(AIo);
end;

procedure TAtlasPluginDebugSettings.SetBreakpointDefaults;
begin
  // Ohne diese Zeilen hingen beide Werte vom Speicher ab (Vorgabe aus, #871; aufgefallen bei #3885/#3886).
end;

procedure TAtlasPluginDebugSettings.SetStopAndLaunchDefaults;
begin
  DebugNote := True;
  DebugReattach := True;
  DebugReattachKey := cDefaultReattachKey;
  StartProfiles := True;
  DebugEnabled := True;
end;

procedure TAtlasPluginDebugSettings.ExchangeStopAndLaunch(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DebugNote', DebugNote);
  AIo.Flag('DebugReattach', DebugReattach);
  AIo.Number('DebugReattachKey', DebugReattachKey);
  AIo.Flag('StartProfiles', StartProfiles);
  AIo.Flag('DebugEnabled', DebugEnabled);
end;

end.
