/// <summary>Ansichtstexte des Features Access (Einstellungen, Fenster, Menü, Protokoll, Vergleich) auf Deutsch und
/// Englisch (#1888, #3093).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.Texts;

interface

uses
  Atlas.Text.AssistantOrigin.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasAssistantsViewTextId = (
    LinkDisconnect, LinkDiffTitle, LinkDiffAccept, LinkDiffReject, LinkDiffEdit, LinkDiffSame, QuestionAnswer,
    QuestionLater, QuestionCancel, QuestionOwnAnswer, QuestionMore, LogCaption, LogColumnTime, LogColumnKind,
    LogColumnPlace, LogColumnResult, LogKindEdited, LogKindRefused, LogKindHeld, LogKindDiscarded, LogKindBuild,
    LogKindQuestion, LogKindReverted, LogDiff, LogRevert, LogSession, LogClear, LogHeader, LogEmpty, LogLines,
    LogLine, LogPlusMinus, LogRevertChanged, LogRevertTooLarge, LogRevertAlready, LogDiffTitle, LogSessionTitle,
    AssistantUnknown, LogColumnAssistant, LogFilterAll, LogFilterHint, SettingsEdit, SettingsMcpBuild,
    SettingsDebugMcp, SettingsDebugSideEffects, SettingsDebugModify, SettingsDebugAttach, SettingsDebugBanner,
    SettingsBanner, SettingsContext, SettingsContextSelection, SettingsContextSelectionMax,
    SettingsInstructionsHint, SettingsLink, SettingsLinkShareSelection, SettingsLinkDiffPreview,
    SettingsLinkMentionKey, SettingsEditHold, SettingsQuestions, SettingsLog, SettingsLogMax, SettingsEditMarks);

  TAtlasAssistantsViewStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAssistantsViewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAssistantsViewTextId; const AArgs: array of const): string; static;
    /// <summary>Assistent für Meldungen: „Name · Sitzung“, ohne Angaben „unbekannter Assistent“ (#2616).</summary>
    class function Assistant(const AOrigin: TAtlasAssistantOrigin): string; static;
    /// <summary>Assistent für Anzeigen, die ohne Angaben nichts zeigen (Statusfeld, Spalte); '' unbekannt.</summary>
    class function Display(const AOrigin: TAtlasAssistantOrigin): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAssistantsViewTextId] of string = (
    ('Trennen',
     'Vorschlag des Assistenten: %s',
     'Annehmen',
     'Ablehnen',
     'Annehmen und öffnen',
     '(kein Unterschied zum jetzigen Stand)',
     'Antworten',
     'Später',
     'Abbrechen',
     'Eigene Antwort:',
     'Danach warten noch %d Fragen.',
     'Atlas-KI-Protokoll',
     'Zeit',
     'Art',
     'Datei · Stelle',
     'Ergebnis',
     'Geändert',
     'Abgelehnt',
     'Wartet',
     'Verworfen',
     'Build',
     'Frage',
     'Zurückgenommen',
     'Unterschied',
     'Zurücknehmen',
     'Alle dieser Sitzung',
     'Leeren',
     'seit %s · %d Änderungen · %d Build · %d abgelehnt',
     'Noch keine Aufträge von KI-Assistenten in dieser Sitzung.',
     'Z. %d–%d',
     'Z. %d',
     '+%d / −%d',
     'Stelle wurde seither geändert',
     'Änderung zu groß zum Zurücknehmen',
     'Schon zurückgenommen',
     'Unterschied: %s',
     'Alle KI-Änderungen dieser Sitzung',
     'unbekannter Assistent',
     'Assistent',
     'Alle Assistenten',
     'Nur Einträge dieses Assistenten zeigen',
     'KI-Assistenten dürfen in offene Dateien schreiben (über den Editorpuffer)',
     'Builds für KI-Assistenten (MCP) über diese IDE erlauben (build_project)',
     'Debuggen durch KI-Assistenten (MCP) erlauben (debug_start, debug_step, debug_evaluate …)',
     'Ausdrücke mit Aufrufen (Getter, Funktionen) erlauben',
     'Werte ändern erlauben (Zuweisungen in debug_evaluate)',
     'Laufende Sitzung des Benutzers übernehmen',
     'Leiste zeigen, solange ein KI-Assistent den Debugger steuert',
     'Anzeige „KI-Assistent aktiv“ im Statusfeld mit Pause für KI-Assistenten',
     'IDE-Zustand für KI-Assistenten bereitstellen (Datei, Cursor, Methode, Projekt, Build; get_ide_context)',
     'Markierten Text mitgeben',
     'Höchstens Zeichen der Auswahl',
     'Hinweis, wenn die Anweisungen für KI-Assistenten nach einer Änderung an atlas.json veraltet sind',
     'Mit Kommandozeilen-Assistenten verbinden (Auswahl, Vergleich, Befunde)',
     'Auswahl laufend teilen',
     'Vorschläge als Vergleich zeigen',
     'Auswahl an den Assistenten',
     'Änderungen an ungespeicherten Dateien zurückhalten, bis ich entscheide (statt ablehnen)',
     'Fragen von KI-Assistenten in der IDE zeigen (ask_user)',
     'KI-Protokoll führen (Fenster „Atlas-KI-Protokoll“)',
     'Höchstens Einträge im KI-Protokoll',
     'Von KI-Assistenten geänderte Zeilen am Rand markieren, bis die Datei gespeichert ist'),
    ('Disconnect',
     'Proposal of the assistant: %s',
     'Accept',
     'Reject',
     'Accept and open',
     '(no difference to the current state)',
     'Answer',
     'Later',
     'Cancel',
     'Own answer:',
     '%d more questions are waiting.',
     'Atlas AI log',
     'Time',
     'Kind',
     'File · place',
     'Result',
     'Changed',
     'Refused',
     'Waiting',
     'Discarded',
     'Build',
     'Question',
     'Reverted',
     'Diff',
     'Revert',
     'All of this session',
     'Clear',
     'since %s · %d changes · %d builds · %d refused',
     'No orders of AI assistants in this session yet.',
     'l. %d–%d',
     'l. %d',
     '+%d / −%d',
     'The place has changed since',
     'Change too large to revert',
     'Already reverted',
     'Diff: %s',
     'All AI changes of this session',
     'unknown assistant',
     'Assistant',
     'All assistants',
     'Show only the entries of this assistant',
     'AI assistants may write to open files (through the editor buffer)',
     'Allow builds for AI assistants (MCP) in this IDE (build_project)',
     'Allow debugging by AI assistants (MCP) (debug_start, debug_step, debug_evaluate …)',
     'Allow expressions with calls (getters, functions)',
     'Allow changing values (assignments in debug_evaluate)',
     'Take over the user''s running session',
     'Show the bar while an AI assistant controls the debugger',
     '“AI assistant active” display in the status field with pause for AI assistants',
     'Provide the IDE state to AI assistants (file, cursor, method, project, build; get_ide_context)',
     'Include the selected text',
     'At most characters of the selection',
     'Hint when the instructions for AI assistants are out of date after a change to atlas.json',
     'Connect with command line assistants (selection, comparison, findings)',
     'Share the selection live',
     'Show proposals as a comparison',
     'Selection to the assistant',
     'Hold changes to unsaved files until I decide (instead of refusing)',
     'Show questions of AI assistants in the IDE (ask_user)',
     'Keep the AI log (window “Atlas AI log”)',
     'At most entries in the AI log',
     'Mark lines changed by AI assistants in the gutter until the file is saved'));

{ TAtlasAssistantsViewStrings }

class function TAtlasAssistantsViewStrings.Text(AId: TAtlasAssistantsViewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAssistantsViewStrings.Fmt(AId: TAtlasAssistantsViewTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasAssistantsViewStrings.Assistant(const AOrigin: TAtlasAssistantOrigin): string;
begin
  Result := AOrigin.Caption(Text(TAtlasAssistantsViewTextId.AssistantUnknown));
end;

class function TAtlasAssistantsViewStrings.Display(const AOrigin: TAtlasAssistantOrigin): string;
begin
  Result := AOrigin.Display(Text(TAtlasAssistantsViewTextId.AssistantUnknown));
end;

end.
