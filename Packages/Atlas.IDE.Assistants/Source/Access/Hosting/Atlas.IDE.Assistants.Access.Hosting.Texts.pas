/// <summary>Ansichtstexte des Features Access (Fenster, Leisten, Protokoll, Vergleich) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Ansichtstexte des Features Access (Fenster, Leisten, Protokoll, Vergleich) auf Deutsch und Englisch (#1888, #3093).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.Texts;

interface

uses
  Atlas.Text.AssistantOrigin;

{$SCOPEDENUMS ON}

type
  TAtlasAssistantsViewTextId = (
    LinkDisconnect, LinkDiffTitle, LinkDiffAccept, LinkDiffReject, LinkDiffEdit, LinkDiffSame, QuestionAnswer,
    QuestionLater, QuestionCancel, QuestionOwnAnswer, QuestionMore, LogCaption, LogColumnTime, LogColumnKind,
    LogColumnPlace, LogColumnResult, LogKindEdited, LogKindRefused, LogKindHeld, LogKindDiscarded, LogKindBuild,
    LogKindQuestion, LogKindReverted, LogDiff, LogRevert, LogSession, LogClear, LogHeader, LogEmpty, LogLines,
    LogLine, LogPlusMinus, LogRevertChanged, LogRevertTooLarge, LogRevertAlready, LogDiffTitle, LogSessionTitle,
    AssistantUnknown, LogColumnAssistant, LogFilterAll, LogFilterHint);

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
     'Nur Einträge dieses Assistenten zeigen'),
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
     'Show only the entries of this assistant'));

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
