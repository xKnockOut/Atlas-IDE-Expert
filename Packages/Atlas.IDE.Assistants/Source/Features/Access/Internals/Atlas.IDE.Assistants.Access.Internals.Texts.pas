/// <summary>Texte der Abläufe des Features Access (Eingänge, Protokoll, Kopplung) auf Deutsch und Englisch (#1888,
/// #3093).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.Texts;

interface

uses
  Atlas.Text.AssistantOrigin.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasAssistantsTextId = (
    BuildStarted, BuildFinished, BuildRefused, RequestUnreadable, RequestNoProject, RequestUnknownMode,
    NoBuildPipeline, McpEditApplied, UndoActionMcp, DebugUnknownCommand, DebugRefusedPaused, DebugRefusedUserSession,
    DebugRefusedRunning, DebugRefusedNoProgram, DebugRefusedNotStopped, DebugRefusedSideEffects, DebugRefusedModify,
    DebugNoDebugger, DebugSwitchedOff, DebugTakenOver, DebugNeedsSideEffects, DebugNoBreakpoint, DebugStarted,
    DebugFailed, DebugStartAborted, DebugBusy, DebugBarText, DebugBarPausedText, DebugBarClient, DebugBarPause,
    DebugBarResume, DebugBarTakeOver, DebugBarPauseHint, DebugBarResumeHint, DebugBarTakeOverHint, BannerBuilding,
    BannerEdited, BannerPaused, BannerHintActive, BannerHintPaused, RefusedPaused, ContextKind, LinkStatus,
    LinkStatusSharing, LinkStatusHint, LinkMentionNone, LinkMentionSent, LinkNoPort, LinkLockFailed, LinkConnected,
    LinkDisconnected, LinkDiffAccepted, LinkDiffRejected, LinkDiffFailed, LinkDiffChanged, UndoActionLink,
    LinkDiffNotSaved, HeldTitle, HeldText, HeldSaveApply, HeldCompare, HeldDiscard, HeldStatusOne, HeldStatusMany,
    HeldStatusHint, HeldApplied, HeldOverlaps, HeldNotOpen, HeldDiscarded, HeldCompareTitle, HeldFailed,
    QuestionCaption, QuestionCaptionClient, QuestionStatusOne, QuestionStatusMany, QuestionStatusHint,
    QuestionUnreadable, QuestionNoText, LogAnswered, LogDeclined, LogTimedOut, LogBuildResult, AssistantUnknown,
    BuildsStopped);

  TAtlasAssistantsStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAssistantsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAssistantsTextId; const AArgs: array of const): string; static;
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
  cTexts: array[TAtlasLanguage, TAtlasAssistantsTextId] of string = (
    ('KI-Assistent %s baut %s in der IDE …',
     'Build für %s beendet: %s, %d Fehler',
     'Build für %s abgelehnt: %s (%s)',
     'Auftrag nicht lesbar',
     'Auftrag ohne Projekt',
     'Unbekannte Art "%s"; erlaubt sind make, build und check',
     'Das Modul Build-Pipeline ist nicht geladen oder abgeschaltet',
     'Atlas: KI (%s): %s geändert (Strg+Z macht es rückgängig).',
     'Änderung über MCP',
     'Unbekannter Debug-Auftrag "%s"',
     'Der Benutzer hat „Pause für KI“ gedrückt; Aufträge werden abgelehnt, bis er „Fortsetzen“ wählt.',
     'Der Benutzer debuggt selbst. Ein KI-Assistent übernimmt seine Sitzung nur, wenn die Einstellung ' +
     '„Laufende Sitzung des Benutzers übernehmen“ an ist.',
     'Es läuft schon ein Programm im Debugger; mit debug_state lesen oder mit debug_stop beenden.',
     'Kein Programm im Debugger; zuerst debug_start.',
     'Das Programm läuft; erst bei einem Halt (debug_continue oder debug_state abwarten).',
     'Ausdrücke mit Aufrufen hat der Benutzer nicht erlaubt (Einstellung „Ausdrücke mit Aufrufen“); ohne ' +
     'sideEffects auswerten oder den Benutzer fragen.',
     'Werte ändern hat der Benutzer nicht erlaubt (Einstellung „Werte ändern“); den Benutzer fragen.',
     'Das Modul Debugger ist nicht geladen oder abgeschaltet.',
     'Debuggen durch KI-Assistenten wurde in der IDE abgeschaltet.',
     'Der Benutzer hat die Debug-Sitzung übernommen.',
     'Ohne sideEffects wertet der Debugger keine Aufrufe aus.',
     'Einen Haltepunkt %d des KI-Assistenten gibt es nicht.',
     'Ein KI-Assistent debuggt %s …',
     'Der Debug-Auftrag ist in der IDE gescheitert: %s',
     'Der Start wurde in der IDE abgebrochen (vom Benutzer oder von einer Prüfung vor dem Start).',
     'Die IDE bearbeitet gerade einen anderen Debug-Auftrag (etwa einen Start, der noch baut). Kurz warten und ' +
     'erneut senden.',
     '%s debuggt · %d Aufträge · zuletzt %s',
     'Pause für KI: Aufträge von KI-Assistenten werden abgelehnt.',
     'Ein KI-Assistent',
     'Pause für KI',
     'Fortsetzen',
     'Übernehmen',
     'Aufträge von KI-Assistenten ablehnen, bis „Fortsetzen“ gedrückt wird',
     'Aufträge von KI-Assistenten wieder annehmen',
     'Sitzung selbst weiterführen; der KI-Assistent ist getrennt, seine Haltepunkte bleiben',
     'KI-Assistent aktiv%s · baut %s',
     'KI-Assistent aktiv%s · %s geändert',
     'KI-Assistenten pausiert',
     'Klick: Pause für KI-Assistenten. Neue Builds und Änderungen an offenen Dateien lehnt die IDE dann ab; ' +
     'ein laufender Build läuft zu Ende. Rechtsklick: Atlas-KI-Protokoll.',
     'Klick: Pause aufheben. KI-Assistenten dürfen wieder über die IDE bauen und offene Dateien ändern. ' +
     'Rechtsklick: Atlas-KI-Protokoll.',
     'Pause für KI: Der Benutzer hat KI-Assistenten in der IDE angehalten. Nicht erneut senden, sondern warten ' +
     'oder nachfragen.',
     'IDE-Zustand für KI-Assistenten',
     'Assistent verbunden%s',
     ' · Auswahl wird geteilt',
     'Ein Kommandozeilen-Assistent ist mit dieser IDE verbunden. Klick: Trennen',
     'Atlas: Kein Assistent verbunden oder keine Datei im Editor.',
     'Atlas: %s, Zeilen %d–%d an den Assistenten geschickt.',
     'Atlas: Kein freier Port für die Verbindung mit Kommandozeilen-Assistenten.',
     'Atlas: Lock-Datei für Kommandozeilen-Assistenten nicht geschrieben (%s).',
     'Atlas: Assistent verbunden%s.',
     'Atlas: Assistent getrennt%s.',
     'Atlas: Vorschlag des Assistenten für %s angenommen.',
     'Atlas: Vorschlag des Assistenten für %s abgelehnt.',
     'Atlas: Vorschlag für %s nicht angewendet (%s).',
     'Atlas: %s hat sich inzwischen geändert; der Vergleich zeigt jetzt den neuen Stand.',
     'Vorschlag des Assistenten',
     'Datei nicht gespeichert',
     'KI möchte %s ändern',
     '%s hat ungespeicherte Änderungen. Der KI-Assistent%s möchte die Zeilen %d–%d ändern.',
     'Speichern und übernehmen',
     'Als Vergleich öffnen',
     'Verwerfen',
     'KI: 1 Änderung wartet',
     'KI: %d Änderungen warten',
     'Klicken: wartende Änderung des KI-Assistenten zeigen',
     'Atlas: KI-Änderung an %s übernommen und gespeichert (Strg+Z macht sie rückgängig).',
     'Atlas: Die KI-Änderung an %s überschneidet sich mit Ihren Änderungen; übernehmen Sie Teile aus dem ' +
     'Vergleich von Hand.',
     'Atlas: %s ist nicht mehr offen; die wartende KI-Änderung ist verworfen.',
     'Atlas: KI-Änderung an %s verworfen.',
     'Vorschlag des KI-Assistenten für %s (- jetzt im Editor, + Vorschlag)',
     'Atlas: KI-Änderung an %s nicht übernommen: %s',
     'KI-Assistent fragt',
     'KI-Assistent fragt (%s)',
     'KI: 1 Frage offen',
     'KI: %d Fragen offen',
     'Klicken: Frage des KI-Assistenten zeigen',
     'Frage nicht lesbar',
     'Frage ohne Text',
     '%s → %s',
     '%s → abgelehnt',
     '%s → Zeit abgelaufen',
     '%s: %d Fehler, %d Warnungen',
     'unbekannter Assistent',
     'Die IDE nimmt keine Build-Aufträge mehr an (abgeschaltet oder Modul beendet), bevor das Ergebnis da war'),
    ('AI assistant %s is building %s in the IDE …',
     'Build for %s finished: %s, %d errors',
     'Build for %s refused: %s (%s)',
     'Request not readable',
     'Request without project',
     'Unknown mode "%s"; allowed are make, build and check',
     'The build pipeline module is not loaded or switched off',
     'Atlas: AI (%s): %s changed (Ctrl+Z undoes it).',
     'Change through MCP',
     'Unknown debug request "%s"',
     'The user pressed "Pause for AI"; requests are refused until they choose "Resume".',
     'The user is debugging. An AI assistant takes over their session only if the setting "Take over the user''s ' +
     'running session" is on.',
     'A program is already running in the debugger; read it with debug_state or end it with debug_stop.',
     'No program in the debugger; call debug_start first.',
     'The program is running; only when it stops (wait with debug_continue or debug_state).',
     'The user has not allowed expressions with calls (setting "Expressions with calls"); evaluate without ' +
     'sideEffects or ask the user.',
     'The user has not allowed changing values (setting "Change values"); ask the user.',
     'The debugger module is not loaded or switched off.',
     'Debugging by AI assistants was switched off in the IDE.',
     'The user has taken over the debug session.',
     'Without sideEffects the debugger does not evaluate calls.',
     'There is no breakpoint %d of the AI assistant.',
     'An AI assistant is debugging %s …',
     'The debug request failed in the IDE: %s',
     'The start was cancelled in the IDE (by the user or by a check before the start).',
     'The IDE is handling another debug request right now (for example a start that is still building). Wait a ' +
     'moment and send again.',
     '%s is debugging · %d requests · last %s',
     'Pause for AI: requests from AI assistants are refused.',
     'An AI assistant',
     'Pause for AI',
     'Resume',
     'Take over',
     'Refuse requests from AI assistants until "Resume" is pressed',
     'Accept requests from AI assistants again',
     'Continue the session yourself; the AI assistant is disconnected, its breakpoints stay',
     'AI assistant active%s · building %s',
     'AI assistant active%s · changed %s',
     'AI assistants paused',
     'Click: pause AI assistants. The IDE then refuses new builds and changes to open files; a running build ' +
     'finishes. Right-click: Atlas AI log.',
     'Click: end the pause. AI assistants may build through the IDE and change open files again. ' +
     'Right-click: Atlas AI log.',
     'Paused for AI: the user has paused AI assistants in the IDE. Do not send again; wait or ask.',
     'IDE state for AI assistants',
     'Assistant connected%s',
     ' · selection is shared',
     'A command line assistant is connected to this IDE. Click: disconnect',
     'Atlas: no assistant connected or no file in the editor.',
     'Atlas: %s, lines %d–%d sent to the assistant.',
     'Atlas: no free port for the connection with command line assistants.',
     'Atlas: lock file for command line assistants not written (%s).',
     'Atlas: assistant connected%s.',
     'Atlas: assistant disconnected%s.',
     'Atlas: proposal of the assistant for %s accepted.',
     'Atlas: proposal of the assistant for %s rejected.',
     'Atlas: proposal for %s not applied (%s).',
     'Atlas: %s has changed in the meantime; the comparison now shows the new state.',
     'Proposal of the assistant',
     'file not saved',
     'AI wants to change %s',
     '%s has unsaved changes. The AI assistant%s wants to change lines %d–%d.',
     'Save and apply',
     'Open as comparison',
     'Discard',
     'AI: 1 change waiting',
     'AI: %d changes waiting',
     'Click: show the waiting change of the AI assistant',
     'Atlas: AI change to %s applied and saved (Ctrl+Z undoes it).',
     'Atlas: the AI change to %s overlaps your changes; take parts from the comparison by hand.',
     'Atlas: %s is no longer open; the waiting AI change is discarded.',
     'Atlas: AI change to %s discarded.',
     'Proposal of the AI assistant for %s (- now in the editor, + proposal)',
     'Atlas: AI change to %s not applied: %s',
     'AI assistant asks',
     'AI assistant asks (%s)',
     'AI: 1 question open',
     'AI: %d questions open',
     'Click: show the question of the AI assistant',
     'Question not readable',
     'Question without text',
     '%s → %s',
     '%s → declined',
     '%s → time ran out',
     '%s: %d errors, %d warnings',
     'unknown assistant',
     'The IDE stopped accepting build requests (switched off or module closed) before the result was there'));

{ TAtlasAssistantsStrings }

class function TAtlasAssistantsStrings.Text(AId: TAtlasAssistantsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAssistantsStrings.Fmt(AId: TAtlasAssistantsTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasAssistantsStrings.Assistant(const AOrigin: TAtlasAssistantOrigin): string;
begin
  Result := AOrigin.Caption(Text(TAtlasAssistantsTextId.AssistantUnknown));
end;

class function TAtlasAssistantsStrings.Display(const AOrigin: TAtlasAssistantOrigin): string;
begin
  Result := AOrigin.Display(Text(TAtlasAssistantsTextId.AssistantUnknown));
end;

end.
