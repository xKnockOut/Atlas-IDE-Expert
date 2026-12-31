/// <summary>Oberflächentexte des Dialogs „Fehlalarm melden …“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Dialog „Fehlalarm melden …“ (#2604).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`; Meldungen und der Text des Issues stehen in
/// `Atlas.IDE.Rules.FalseAlarm.Internals.Texts`.</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesFalseAlarmDialogTextId = (
    Title, Note, NoCase, Names, CaseLabel, ReasonLabel, Rebuilding, RebuildFailed, Copy, Save, Browser, Close, Copied,
    Saved, SaveFailed, Opened, NoUrl, PatternNote);

  TAtlasRulesFalseAlarmDialogStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesFalseAlarmDialogTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesFalseAlarmDialogTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesFalseAlarmDialogTextId] of string = (
    ('Fehlalarm melden: %s',
     'Der Fall wurde auf diesem Rechner gebaut. Nichts wird gesendet, bevor Sie eine der Schaltflächen drücken.',
     'Die Regel schlägt in einem kleineren Fall nicht mehr an, ihr Befund hängt von weiteren Units ab. ' +
       'Beschreiben Sie den Fall unten; der Text der Datei wird nicht angehängt.',
     'Namen ersetzen',
     'Minimalfall',
     'Warum ist das ein Fehlalarm?',
     'Der Fall wird neu gebaut …',
     'Der Fall ließ sich nicht neu bauen.',
     'Issue-Text kopieren',
     'Datei speichern …',
     'Im Browser öffnen',
     'Schließen',
     'Issue-Text in die Zwischenablage kopiert.',
     'Gespeichert: %s',
     'Datei nicht gespeichert: %s',
     'Issue-Seite im Browser geöffnet; der Text liegt in der Zwischenablage.',
     'Die Adresse der Issue-Seite ist keine Webadresse (welcomePage.help.reportUrl).',
     'Gemeldet wird ein Muster aus Unterdrückungen und Baseline, kein einzelner Fall. Die Merkmale stehen im Text; ' +
       'Pfade und Namen Ihres Projekts nicht. Ergänzen Sie, warum die Regel hier nichts melden sollte.'),
    ('Report false alarm: %s',
     'The case was built on this computer. Nothing is sent before you press one of the buttons.',
     'The rule no longer fires in a smaller case; its finding depends on other units. ' +
       'Describe the case below; the text of the file is not attached.',
     'Replace names',
     'Minimal case',
     'Why is this a false alarm?',
     'Rebuilding the case …',
     'The case could not be rebuilt.',
     'Copy issue text',
     'Save file …',
     'Open in browser',
     'Close',
     'Issue text copied to the clipboard.',
     'Saved: %s',
     'File not saved: %s',
     'Issue page opened in the browser; the text is on the clipboard.',
     'The address of the issue page is not a web address (welcomePage.help.reportUrl).',
     'A pattern from suppressions and baseline is reported, not a single case. The text lists the features, but no ' +
       'paths or names of your project. Add why the rule should not report here.'));

{ TAtlasRulesFalseAlarmDialogStrings }

class function TAtlasRulesFalseAlarmDialogStrings.Text(AId: TAtlasRulesFalseAlarmDialogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesFalseAlarmDialogStrings.Fmt(AId: TAtlasRulesFalseAlarmDialogTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
