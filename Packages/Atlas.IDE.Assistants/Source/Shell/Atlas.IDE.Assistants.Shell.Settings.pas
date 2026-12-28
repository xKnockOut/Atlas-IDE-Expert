/// <summary>Einstellungen der Assistenten, gelesen in der Shell, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Assistants.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

const
  /// <summary>Werte für assistants.textSource (#2744); der erste ist die Vorgabe.</summary>
  cAssistantsTextSources: array[0..2] of string = ('ide', 'own', 'none');

type
  /// <summary>Einstellungen: Assistenten, gelesen in der Shell.</summary>
  TAtlasAssistantsShellValues = record
    /// <summary>Wer einfache Aufgaben übernimmt (assistants.textSource, #2744), einer aus cAssistantsTextSources.
    /// </summary>
    AssistantsTextSource: string;
    /// <summary>Anbieter der IDE (Smart CodeInsight) für einfache Aufgaben nutzen (assistants.ideProvider, #2744).
    /// </summary>
    AssistantsIdeProvider: Boolean;
    /// <summary>Name des Anbieters der IDE (assistants.ideProvider.name); leer = erster aktive.</summary>
    AssistantsIdeProviderName: string;
    /// <summary>Eigenen Anbieter bei Smart CodeInsight der IDE anmelden (assistants.registerInIde, #2745).</summary>
    AssistantsRegisterInIde: Boolean;
    /// <summary>Ein KI-Assistent darf über das MCP-Werkzeug build_project offene Projekte in dieser IDE bauen (#261),
    /// z. B. in der Starter Edition ohne Kommandozeilen-Compiler.</summary>
    McpBuild: Boolean;
    /// <summary>assistants.edit (#1888, #397): KI-Assistenten schreiben in offene Dateien über den Eingang des
    /// Plugins; aus = der MCP-Server bekommt „nicht angenommen“ und fasst offene Dateien nicht an.</summary>
    AssistantsEdit: Boolean;
    /// <summary>debug.mcp (#1874): KI-Assistenten debuggen über die MCP-Werkzeuge debug_* in dieser IDE; aus = der
    /// Eingang läuft nicht, die Werkzeuge melden „nicht angenommen“.</summary>
    DebugMcp: Boolean;
    /// <summary>debug.mcp.sideEffects: debug_evaluate darf Aufrufe auswerten.</summary>
    DebugMcpSideEffects: Boolean;
    /// <summary>debug.mcp.modify: debug_evaluate darf Werte ändern (Zuweisungen).</summary>
    DebugMcpModify: Boolean;
    /// <summary>debug.mcp.attach: eine Sitzung übernehmen, die der Benutzer gestartet hat.</summary>
    DebugMcpAttach: Boolean;
    /// <summary>debug.mcp.banner: Leiste, solange ein KI-Assistent den Debugger steuert.</summary>
    DebugMcpBanner: Boolean;
    /// <summary>assistants.banner (#1906): Feld „KI-Assistent aktiv“ im Statusfeld mit „Pause für KI“.</summary>
    AssistantsBanner: Boolean;
    /// <summary>assistants.context (#2050): Das Modul KI-Assistenten legt den Zustand der IDE (Datei, Cursor,
    /// Methode, Auswahl, Projekt, letzter Build, Reiter) für get_ide_context ab; aus = keine Datei.</summary>
    AssistantsContext: Boolean;
    /// <summary>assistants.context.selection (#2050): markierten Text mitgeben; aus = nur der Bereich.</summary>
    AssistantsContextSelection: Boolean;
    /// <summary>assistants.context.selectionMax (#2050): höchstens so viele Zeichen der Auswahl,
    /// cMinAssistantsContextSelectionMax bis cMaxAssistantsContextSelectionMax.</summary>
    AssistantsContextSelectionMax: Integer;
    /// <summary>assistants.editMarks (#2616): von KI-Assistenten geänderte Zeilen in der Rinne markieren, bis die
    /// Datei gespeichert ist.</summary>
    AssistantsEditMarks: Boolean;
    /// <summary>assistants.questionsInIde (#2620): Rückfragen von KI-Assistenten (ask_user) als Fenster in der IDE;
    /// aus = das Werkzeug sagt, der Assistent soll im Client fragen.</summary>
    AssistantsQuestionsInIde: Boolean;
    /// <summary>assistants.log (#2049): Aufträge von KI-Assistenten in dieser Sitzung im Fenster
    /// „Atlas-KI-Protokoll“ festhalten; aus = nichts festhalten.</summary>
    AssistantsLog: Boolean;
    /// <summary>assistants.log.max (#2049): höchstens so viele Einträge, cMinAssistantsLogMax bis
    /// cMaxAssistantsLogMax.</summary>
    AssistantsLogMax: Integer;
  end;

  /// <summary>Zugang zu TAtlasAssistantsShellValues.</summary>
  TAtlasAssistantsShellSettings = class(TAtlasModuleSettings<TAtlasAssistantsShellValues>)
  public const
    /// <summary>Höchstwert für assistants.context.selectionMax (#2050), in Zeichen.</summary>
    cMaxAssistantsContextSelectionMax = 50000;
    /// <summary>Mindestwert für assistants.log.max (#2049).</summary>
    cMinAssistantsLogMax = 50;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasAssistantsShellValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasAssistantsShellValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

const
  /// <summary>Mindestwert für assistants.context.selectionMax (#2050), in Zeichen.</summary>
  cMinAssistantsContextSelectionMax = 0;
  /// <summary>Höchstwert für assistants.log.max (#2049).</summary>
  cMaxAssistantsLogMax = 5000;

{ TAtlasAssistantsShellSettings }

class procedure TAtlasAssistantsShellSettings.Exchange(
  var AValues: TAtlasAssistantsShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('AssistantsTextSource', AValues.AssistantsTextSource);
  AIo.Flag('AssistantsIdeProvider', AValues.AssistantsIdeProvider);
  AIo.Text('AssistantsIdeProviderName', AValues.AssistantsIdeProviderName);
  AIo.Flag('AssistantsRegisterInIde', AValues.AssistantsRegisterInIde);
  AIo.Flag('McpBuild', AValues.McpBuild);
  AIo.Flag('AssistantsEdit', AValues.AssistantsEdit);
  AIo.Flag('DebugMcp', AValues.DebugMcp);
  AIo.Flag('DebugMcpSideEffects', AValues.DebugMcpSideEffects);
  AIo.Flag('DebugMcpModify', AValues.DebugMcpModify);
  AIo.Flag('DebugMcpAttach', AValues.DebugMcpAttach);
  AIo.Flag('DebugMcpBanner', AValues.DebugMcpBanner);
  AIo.Flag('AssistantsBanner', AValues.AssistantsBanner);
  AIo.Flag('AssistantsContext', AValues.AssistantsContext);
  AIo.Flag('AssistantsContextSelection', AValues.AssistantsContextSelection);
  AIo.Number('AssistantsContextSelectionMax', AValues.AssistantsContextSelectionMax);
  AIo.Flag('AssistantsEditMarks', AValues.AssistantsEditMarks);
  AIo.Flag('AssistantsQuestionsInIde', AValues.AssistantsQuestionsInIde);
  AIo.Flag('AssistantsLog', AValues.AssistantsLog);
  AIo.Number('AssistantsLogMax', AValues.AssistantsLogMax);
end;

class procedure TAtlasAssistantsShellSettings.Normalize(var AValues: TAtlasAssistantsShellValues);
begin
  AValues.AssistantsTextSource := Choice(AValues.AssistantsTextSource, cAssistantsTextSources);
  AValues.AssistantsIdeProviderName := Trim(AValues.AssistantsIdeProviderName);
  AValues.AssistantsContextSelectionMax := EnsureRange(AValues.AssistantsContextSelectionMax,
    cMinAssistantsContextSelectionMax, cMaxAssistantsContextSelectionMax);
  AValues.AssistantsLogMax := EnsureRange(AValues.AssistantsLogMax, cMinAssistantsLogMax, cMaxAssistantsLogMax);
end;

end.
