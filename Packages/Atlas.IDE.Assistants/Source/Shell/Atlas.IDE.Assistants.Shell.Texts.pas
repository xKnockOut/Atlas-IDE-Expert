/// <summary>Texte der Shell (Optionsseite, Befehlsnamen, Meldungen) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Shell (Optionsseite, Befehlsnamen, Meldungen der Komposition) auf Deutsch und Englisch (#1888, #3093).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAssistantsShellTextId = (
    SettingsEdit, SettingsMcpBuild, SettingsDebugMcp, SettingsDebugSideEffects, SettingsDebugModify,
    SettingsDebugAttach, SettingsDebugBanner, SettingsBanner, PauseOn, PauseOff, PauseCommandOn, PauseCommandOff,
    PauseCommandHint, SettingsContext, SettingsContextSelection, SettingsContextSelectionMax, SettingsInline,
    SettingsProvider, ProviderNone, SettingsModel, SettingsContextLines, SettingsExclude, SettingsDailyLimit,
    SettingsPrivacy, KeyStore, KeyDelete, KeyPresent, KeyMissing, KeyPromptTitle, KeyPromptLabel, SettingsOpenAiUrl,
    SettingsOpenAiModel, SettingsOpenAiTimeout, ModelsButton, ModelsRunning, ProbeButton, ProbeRunning,
    SettingsInstructionsHint, SettingsLink, SettingsLinkShareSelection, SettingsLinkDiffPreview,
    SettingsLinkMentionKey, LinkMentionCommand, LinkMentionHint, SettingsEditHold, SettingsQuestions, SettingsLog,
    SettingsLogMax, LogCommandHint, LogRevertDone, UndoActionRevert, LogOff, SettingsTextSource, TextSourceIde,
    TextSourceOwn, TextSourceNone, SettingsIdeProvider, SettingsIdeProviderName, IdeProvidersButton,
    IdeOptionsButton, IdeProvidersNone, IdeProviderLine, IdeProviderActive, IdeProviderOff, FeatureChat,
    FeatureInstruction, FeatureModels, SettingsRegisterInIde, IdeRefused, TextExcluded, BridgeNoModels, BridgeLimit,
    IdeOptionsMissing, MarkTipTitle, MarkTipText, MarkTipRemoved, SettingsEditMarks, ActivityAssistant, ModuleName,
    SettingsFinishCheck, ProviderAnthropic, ProviderOpenAi, KeyNoProvider);

  TAtlasAssistantsShellStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAssistantsShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAssistantsShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAssistantsShellTextId] of string = (
    ('KI-Assistenten dürfen in offene Dateien schreiben (über den Editorpuffer)',
     'Builds für KI-Assistenten (MCP) über diese IDE erlauben (build_project)',
     'Debuggen durch KI-Assistenten (MCP) erlauben (debug_start, debug_step, debug_evaluate …)',
     'Ausdrücke mit Aufrufen (Getter, Funktionen) erlauben',
     'Werte ändern erlauben (Zuweisungen in debug_evaluate)',
     'Laufende Sitzung des Benutzers übernehmen',
     'Leiste zeigen, solange ein KI-Assistent den Debugger steuert',
     'Anzeige „KI-Assistent aktiv“ im Statusfeld mit Pause für KI-Assistenten',
     'Atlas: Pause für KI-Assistenten. Neue Aufträge lehnt die IDE ab, bis die Pause aufgehoben ist.',
     'Atlas: Pause für KI-Assistenten aufgehoben.',
     'Pause für KI-Assistenten',
     'Pause für KI-Assistenten aufheben',
     'Hält KI-Assistenten (MCP-Clients) an: Neue Builds und Änderungen an offenen Dateien lehnt die IDE mit Grund ' +
     'ab, bis die Pause aufgehoben ist.',
     'IDE-Zustand für KI-Assistenten bereitstellen (Datei, Cursor, Methode, Projekt, Build; get_ide_context)',
     'Markierten Text mitgeben',
     'Höchstens Zeichen der Auswahl',
     'KI-Schattentext: nach Enter Vorschläge vom KI-Anbieter, wenn kein gelernter passt',
     'KI-Anbieter',
     'Keiner',
     'Modell (Name beim Anbieter)',
     'Zeilen vor der Schreibmarke, die mitgehen',
     'Nie senden für Dateien (Masken mit * und ?, getrennt durch ;)',
     'Höchstens Anfragen je Tag',
     'Atlas schickt den Ausschnitt um die Schreibmarke und die Köpfe der Klasse an den gewählten Anbieter. ' +
     'Der Schlüssel liegt nur im Anmeldespeicher von Windows.',
     'Schlüssel hinterlegen …',
     'Schlüssel entfernen',
     'Schlüssel für %s hinterlegt',
     'Kein Schlüssel für %s hinterlegt',
     'Schlüssel für %s',
     'API-Schlüssel (wird verdeckt eingegeben)',
     'Adresse des OpenAI-kompatiblen Servers (bis /v1)',
     'Modell beim OpenAI-kompatiblen Server',
     'Zeitlimit je Anfrage in ms (OpenAI-kompatibel)',
     'Modelle abrufen',
     'Modelle werden abgerufen …',
     'Verbindung testen',
     'Verbindung wird getestet …',
     'Hinweis, wenn die Anweisungen für KI-Assistenten nach einer Änderung an atlas.json veraltet sind',
     'Mit Kommandozeilen-Assistenten verbinden (Auswahl, Vergleich, Befunde)',
     'Auswahl laufend teilen',
     'Vorschläge als Vergleich zeigen',
     'Auswahl an den Assistenten',
     'Auswahl an den Assistenten',
     'Datei und Zeilen der Auswahl an den verbundenen Kommandozeilen-Assistenten schicken',
     'Änderungen an ungespeicherten Dateien zurückhalten, bis ich entscheide (statt ablehnen)',
     'Fragen von KI-Assistenten in der IDE zeigen (ask_user)',
     'KI-Protokoll führen (Fenster „Atlas-KI-Protokoll“)',
     'Höchstens Einträge im KI-Protokoll',
     'Aufträge von KI-Assistenten in dieser Sitzung: Änderungen mit Unterschied und Zurücknehmen, ' +
     'Builds, Ablehnungen, Fragen',
     'Atlas: KI-Änderung an %s zurückgenommen (Strg+Z macht es rückgängig).',
     'KI-Änderung zurückgenommen',
     'Das KI-Protokoll ist ausgeschaltet (assistants.log).',
     'Quelle für einfache Aufgaben (z. B. Issue zusammenfassen)',
     'Anbieter der IDE, sonst der eigene',
     'Eigener Anbieter, sonst der der IDE',
     'Keine',
     'KI-Anbieter der IDE (Smart CodeInsight) für einfache Aufgaben mitbenutzen',
     'Anbieter der IDE (leer = erster aktive)',
     'Anbieter der IDE …',
     'Smart CodeInsight öffnen',
     'Die IDE meldet keine KI-Anbieter (Smart CodeInsight gibt es ab Delphi 12.2).',
     '%s: %s, %s',
     'aktiv',
     'aus',
     'Chat',
     'Anweisung',
     'Modelle',
     'Eigenen Anbieter bei Smart CodeInsight der IDE anmelden („Atlas (…)“)',
     'Der Anbieter %s der IDE hat die Anfrage nicht angenommen',
     'Die Datei ist von KI-Anfragen ausgeschlossen (assistants.exclude)',
     'Atlas: Der eigene KI-Anbieter liefert keine Modellliste.',
     'Atlas: Tagesgrenze von %d Anfragen erreicht (assistants.dailyLimit).',
     'Die Optionen der IDE ließen sich nicht öffnen; Tools › Optionen › Smart CodeInsight von Hand wählen.',
     'Von %s geändert',
     'Um %s geändert; die Marke verschwindet, sobald die Datei gespeichert ist.',
     'Um %s: %d Zeilen davor entfernt; die Marke verschwindet, sobald die Datei gespeichert ist.',
     'Von KI-Assistenten geänderte Zeilen am Rand markieren, bis die Datei gespeichert ist',
     'Assistent (KI-Protokoll)',
     'KI-Assistenten',
     'Checkliste beim Beenden eines Issues einschätzen (Punkte und geänderte Zeilen gehen an den KI-Anbieter)',
     'Anthropic-API',
     'OpenAI-kompatibel (lokal oder eigener Server)',
     'Erst einen KI-Anbieter wählen'),
    ('AI assistants may write to open files (through the editor buffer)',
     'Allow builds for AI assistants (MCP) in this IDE (build_project)',
     'Allow debugging by AI assistants (MCP) (debug_start, debug_step, debug_evaluate …)',
     'Allow expressions with calls (getters, functions)',
     'Allow changing values (assignments in debug_evaluate)',
     'Take over the user''s running session',
     'Show the bar while an AI assistant controls the debugger',
     '“AI assistant active” display in the status field with pause for AI assistants',
     'Atlas: AI assistants paused. The IDE refuses new requests until the pause ends.',
     'Atlas: pause for AI assistants ended.',
     'Pause AI assistants',
     'End pause for AI assistants',
     'Pauses AI assistants (MCP clients): the IDE refuses new builds and changes to open files with a reason ' +
     'until the pause ends.',
     'Provide the IDE state to AI assistants (file, cursor, method, project, build; get_ide_context)',
     'Include the selected text',
     'At most characters of the selection',
     'AI ghost text: suggestions from the AI provider after Enter when no learned one fits',
     'AI provider',
     'None',
     'Model (name at the provider)',
     'Lines before the cursor that are sent',
     'Never send for files (masks with * and ?, separated by ;)',
     'At most requests per day',
     'Atlas sends the code around the cursor and the declarations of the class to the chosen provider. ' +
     'The key is kept only in the Windows credential store.',
     'Store key …',
     'Remove key',
     'Key for %s stored',
     'No key stored for %s',
     'Key for %s',
     'API key (entered hidden)',
     'Address of the OpenAI-compatible server (up to /v1)',
     'Model at the OpenAI-compatible server',
     'Time limit per request in ms (OpenAI-compatible)',
     'Fetch models',
     'Fetching models …',
     'Test connection',
     'Testing connection …',
     'Hint when the instructions for AI assistants are out of date after a change to atlas.json',
     'Connect with command line assistants (selection, comparison, findings)',
     'Share the selection live',
     'Show proposals as a comparison',
     'Selection to the assistant',
     'Selection to the assistant',
     'Send file and lines of the selection to the connected command line assistant',
     'Hold changes to unsaved files until I decide (instead of refusing)',
     'Show questions of AI assistants in the IDE (ask_user)',
     'Keep the AI log (window “Atlas AI log”)',
     'At most entries in the AI log',
     'Orders of AI assistants in this session: changes with diff and revert, builds, refusals, questions',
     'Atlas: AI change to %s reverted (Ctrl+Z undoes it).',
     'AI change reverted',
     'The AI log is switched off (assistants.log).',
     'Source for simple tasks (e.g. summarize an issue)',
     'IDE provider, otherwise the own one',
     'Own provider, otherwise the IDE one',
     'None',
     'Use the IDE''s AI provider (Smart CodeInsight) for simple tasks',
     'IDE provider (empty = first active one)',
     'IDE providers …',
     'Open Smart CodeInsight',
     'The IDE reports no AI providers (Smart CodeInsight needs Delphi 12.2 or later).',
     '%s: %s, %s',
     'active',
     'off',
     'Chat',
     'Instruction',
     'Models',
     'Register own provider with the IDE''s Smart CodeInsight ("Atlas (…)")',
     'The IDE provider %s did not accept the request',
     'The file is excluded from AI requests (assistants.exclude)',
     'Atlas: the own AI provider offers no model list.',
     'Atlas: daily limit of %d requests reached (assistants.dailyLimit).',
     'The IDE options could not be opened; choose Tools › Options › Smart CodeInsight by hand.',
     'Changed by %s',
     'Changed at %s; the mark disappears once the file is saved.',
     'At %s: %d lines removed above; the mark disappears once the file is saved.',
     'Mark lines changed by AI assistants in the gutter until the file is saved',
     'Assistant (AI Log)',
     'AI assistants',
     'Assess the checklist when ending an issue (items and changed lines go to the AI provider)',
     'Anthropic API',
     'OpenAI-compatible (local or own server)',
     'Choose an AI provider first'));

{ TAtlasAssistantsShellStrings }

class function TAtlasAssistantsShellStrings.Text(AId: TAtlasAssistantsShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAssistantsShellStrings.Fmt(AId: TAtlasAssistantsShellTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
