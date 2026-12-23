/// <summary>Oberflächentexte des Dialogs „Atlas-Regellücken“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Dialogs „Atlas-Regellücken“ und des Minimalfalls dazu (#3933) auf Deutsch und Englisch. Die
/// Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.RuleGaps.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRuleGapTextId = (
    // Dialog.
    Title, Summary, Empty, Comparing, Loading, NotCompared, CompareFailed, NoServer, NoAnswer, ColumnCode, ColumnCount,
    ColumnLast, ColumnDelphi, ColumnExample, Sites, ColumnPlace, ColumnMessage, Place, MinimalCase, CopyDraft, Clear,
    Close, ClearQuestion, Copied, CaseBuilding, CaseFailed, CaseNone,
    // Minimalfall.
    CaseTitle, CaseNote, CaseReplaced, CaseKept, CaseKeptComments, CaseKeptStrings, CaseKeptNames, CaseLines, CaseCopy,
    CaseHeading, CaseUnchecked,
    // Meldungsansicht.
    Found);

  TAtlasRuleGapStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasRuleGapTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRuleGapTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRuleGapTextId] of string = (
    ('Atlas-Regellücken',
     'Meldungen ohne passenden Atlas-Befund: %d aus %d Delphi-Bauten, Codes: %d.',
     'Noch keine Regellücken. Nach jedem Delphi-Bau vergleicht Atlas die Compilermeldungen mit den Befunden des ' +
       'letzten Prüflaufs; Meldungen ohne passenden Befund erscheinen hier.',
     'Vergleiche die Meldungen des letzten Baus mit den Befunden …',
     'Lese die Regellücken …',
     'Die Meldungen des letzten Baus wurden nicht verglichen: Die Atlas-Prüfung, ihre Regel oder die Datei ist ' +
       'ausgeschaltet, oder der Index lud noch.',
     'Der letzte Bau wurde nicht verglichen: Der Atlas-Server lief nicht oder hat nicht geantwortet.',
     'Der Atlas-Server läuft nicht.',
     'Der Atlas-Server hat nicht geantwortet.',
     'Code',
     'Anzahl',
     'Zuletzt',
     'Delphi',
     'Beispiel',
     'Stellen',
     'Stelle',
     'Meldung',
     '%s, Zeile %d',
     'Minimalfall erzeugen …',
     'Als Issue-Entwurf kopieren',
     'Leeren',
     'Schließen',
     'Alle gespeicherten Regellücken löschen?',
     'Issue-Entwurf zu %s in die Zwischenablage kopiert.',
     'Der Minimalfall zu %s wird gebaut …',
     'Der Server hat keinen Minimalfall geliefert.',
     'Zu dieser Stelle gibt es keinen Minimalfall: Die Zeile steht nicht mehr in der Datei oder ist leer.',
     'Minimalfall zu %s',
     'Der Fall ist ungeprüft: Atlas kann den Delphi-Compiler nicht fragen. Bitte einmal mit Delphi bauen, ob %s ' +
       'noch erscheint. Nichts wurde gesendet.',
     'Namen, Zeichenketten und Kommentare des Projekts sind ersetzt; der Issue-Entwurf dazu nennt weder Dateien noch ' +
       'die ursprüngliche Meldung und Quellzeilen.',
     'Nicht alles ist ersetzt. Im Fall stehen noch aus dem Projekt: %s. Bitte vor dem Weitergeben prüfen und von ' +
       'Hand ersetzen.',
     'Kommentare',
     'Zeichenketten',
     'Namen',
     '%d von %d Zeilen',
     'Issue-Entwurf mit Fall kopieren',
     'Minimalfall',
     'Automatisch verkleinert, noch nicht mit Delphi gebaut.',
     'Compilermeldungen ohne passenden Atlas-Befund: %d (Atlas › Build › Regellücken …).'),
    ('Atlas rule gaps',
     'Messages without a matching Atlas finding: %d from %d Delphi builds, codes: %d.',
     'No rule gaps yet. After each Delphi build, Atlas compares the compiler messages with the findings of the last ' +
       'check; messages without a matching finding appear here.',
     'Comparing the messages of the last build with the findings …',
     'Reading the rule gaps …',
     'The messages of the last build were not compared: the Atlas check, their rule or the file is switched off, or ' +
       'the index was still loading.',
     'The last build was not compared: the Atlas server was not running or did not answer.',
     'The Atlas server is not running.',
     'The Atlas server did not answer.',
     'Code',
     'Count',
     'Last',
     'Delphi',
     'Example',
     'Places',
     'Place',
     'Message',
     '%s, line %d',
     'Create minimal case …',
     'Copy as issue draft',
     'Clear',
     'Close',
     'Delete all stored rule gaps?',
     'Issue draft for %s copied to the clipboard.',
     'Building the minimal case for %s …',
     'The server returned no minimal case.',
     'There is no minimal case for this place: the line is no longer in the file or is empty.',
     'Minimal case for %s',
     'The case is unchecked: Atlas cannot ask the Delphi compiler. Please build it once with Delphi to see whether ' +
       '%s still appears. Nothing was sent.',
     'Names, strings and comments of the project are replaced; the issue draft with it names neither files nor the ' +
       'original message and source lines.',
     'Not everything is replaced. The case still contains from the project: %s. Please check it and replace them by ' +
       'hand before passing it on.',
     'comments',
     'strings',
     'names',
     '%d of %d lines',
     'Copy issue draft with case',
     'Minimal case',
     'Reduced automatically, not built with Delphi yet.',
     'Compiler messages without a matching Atlas finding: %d (Atlas › Build › Rule gaps …).'));

{ TAtlasRuleGapStrings }

class function TAtlasRuleGapStrings.Text(AId: TAtlasRuleGapTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRuleGapStrings.Fmt(AId: TAtlasRuleGapTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
