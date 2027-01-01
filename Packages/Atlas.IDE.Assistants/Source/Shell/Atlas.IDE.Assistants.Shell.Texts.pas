/// <summary>Texte der Shell (Befehlsnamen, Meldungen) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Shell (Befehlsnamen, Meldungen der Komposition) auf Deutsch und Englisch (#1888, #3093). Die Texte der
/// Einstellungsseite liegen in den Hosting-Texten der Features Access und Ai.
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAssistantsShellTextId = (
    PauseOn, PauseOff, PauseCommandOn, PauseCommandOff, PauseCommandHint, LinkMentionCommand, LinkMentionHint,
    LogCommandHint, LogRevertDone, UndoActionRevert, LogOff, IdeRefused, TextExcluded, BridgeNoModels, BridgeLimit,
    MarkTipTitle, MarkTipText, MarkTipRemoved, ActivityAssistant, ModuleName);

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
    ('Atlas: Pause für KI-Assistenten. Neue Aufträge lehnt die IDE ab, bis die Pause aufgehoben ist.',
     'Atlas: Pause für KI-Assistenten aufgehoben.',
     'Pause für KI-Assistenten',
     'Pause für KI-Assistenten aufheben',
     'Hält KI-Assistenten (MCP-Clients) an: Neue Builds und Änderungen an offenen Dateien lehnt die IDE mit Grund ' +
     'ab, bis die Pause aufgehoben ist.',
     'Auswahl an den Assistenten',
     'Datei und Zeilen der Auswahl an den verbundenen Kommandozeilen-Assistenten schicken',
     'Aufträge von KI-Assistenten in dieser Sitzung: Änderungen mit Unterschied und Zurücknehmen, ' +
     'Builds, Ablehnungen, Fragen',
     'Atlas: KI-Änderung an %s zurückgenommen (Strg+Z macht es rückgängig).',
     'KI-Änderung zurückgenommen',
     'Das KI-Protokoll ist ausgeschaltet (assistants.log).',
     'Der Anbieter %s der IDE hat die Anfrage nicht angenommen',
     'Die Datei ist von KI-Anfragen ausgeschlossen (assistants.exclude)',
     'Atlas: Der eigene KI-Anbieter liefert keine Modellliste.',
     'Atlas: Tagesgrenze von %d Anfragen erreicht (assistants.dailyLimit).',
     'Von %s geändert',
     'Um %s geändert; die Marke verschwindet, sobald die Datei gespeichert ist.',
     'Um %s: %d Zeilen davor entfernt; die Marke verschwindet, sobald die Datei gespeichert ist.',
     'Assistent (KI-Protokoll)',
     'KI-Assistenten'),
    ('Atlas: AI assistants paused. The IDE refuses new requests until the pause ends.',
     'Atlas: pause for AI assistants ended.',
     'Pause AI assistants',
     'End pause for AI assistants',
     'Pauses AI assistants (MCP clients): the IDE refuses new builds and changes to open files with a reason ' +
     'until the pause ends.',
     'Selection to the assistant',
     'Send file and lines of the selection to the connected command line assistant',
     'Orders of AI assistants in this session: changes with diff and revert, builds, refusals, questions',
     'Atlas: AI change to %s reverted (Ctrl+Z undoes it).',
     'AI change reverted',
     'The AI log is switched off (assistants.log).',
     'The IDE provider %s did not accept the request',
     'The file is excluded from AI requests (assistants.exclude)',
     'Atlas: the own AI provider offers no model list.',
     'Atlas: daily limit of %d requests reached (assistants.dailyLimit).',
     'Changed by %s',
     'Changed at %s; the mark disappears once the file is saved.',
     'At %s: %d lines removed above; the mark disappears once the file is saved.',
     'Assistant (AI Log)',
     'AI assistants'));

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
