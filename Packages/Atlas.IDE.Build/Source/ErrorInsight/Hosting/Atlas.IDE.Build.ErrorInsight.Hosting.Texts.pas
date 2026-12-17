/// <summary>Oberflächentexte des Vergleichs mit der Error Insight auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Vergleichs mit der Error Insight (#567) auf Deutsch und Englisch: Statusfeld, Liste, Angebot.
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ErrorInsight.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasInsightTextId = (
    Title, ColumnFile, ColumnLine, ColumnText, StatusText, StatusHint, Jump, Close, SwitchOff, SwitchOn, NoteList,
    NoteOffer, NoteUnreadable, NoteEmpty, NoteIsOff, SwitchedOff, SwitchedOn, SwitchFailed);

  TAtlasInsightStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasInsightTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasInsightTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasInsightTextId] of string = (
    ('Error Insight: Fehler, die der Compiler nicht bestätigt',
     'Datei',
     'Zeile',
     'Meldung der Error Insight',
     'Error Insight: %d unbestätigt',
     '%d Fehler der Error Insight bestätigt der Compiler nicht: Der Build lief ohne Fehler. Ein Klick zeigt die Liste.',
     'Zur Stelle',
     'Schließen',
     'Error Insight abschalten',
     'Error Insight wieder einschalten',
     'Der Compiler hat das Projekt ohne Fehler gebaut, die eingebaute Error Insight meldet an diesen Stellen trotzdem '
     + 'Fehler. Das sind meist Fehlalarme, etwa bei Generics. Du kannst die Error Insight abschalten: Der Editor zeigt '
     + 'dann nur noch die Markierungen von Atlas mit den Meldungen des Compilers und den eigenen Prüfungen von Atlas.',
     'Die eingebaute Error Insight meldet in diesem Projekt Fehler, die der Compiler nicht hat (siehe Liste). Sie '
     + 'verunsichern und lenken ab. Du kannst sie abschalten: Der Editor zeigt dann nur noch die Markierungen von '
     + 'Atlas, also die Meldungen des Compilers und die eigenen Prüfungen von Atlas. Das gilt ab dem nächsten Start '
     + 'der IDE und lässt sich hier jederzeit zurücknehmen.',
     'Atlas kann die Meldungen der Error Insight in dieser IDE nicht lesen und deshalb nicht sagen, welche der '
     + 'Compiler bestätigt. Du kannst sie trotzdem abschalten: Der Editor zeigt dann nur noch die Markierungen von '
     + 'Atlas, also die Meldungen des Compilers und die eigenen Prüfungen von Atlas. Das gilt ab dem nächsten Start '
     + 'der IDE und lässt sich hier jederzeit zurücknehmen.',
     'Zurzeit meldet die Error Insight keinen Fehler, den der Compiler nicht bestätigt. Geprüft wird nach jedem Build '
     + 'und jeder Prüfung im Hintergrund, die ohne Fehler enden.',
     'Die Error Insight der IDE ist abgeschaltet; der Editor zeigt nur die Markierungen von Atlas. Du kannst sie hier '
     + 'wieder einschalten.',
     'Error Insight ist abgeschaltet; das gilt ab dem nächsten Start der IDE.',
     'Error Insight ist wieder eingeschaltet; das gilt ab dem nächsten Start der IDE.',
     'Atlas konnte Error Insight nicht umschalten: Der Wert in der Registry ist nicht beschreibbar.'),
    ('Error Insight: errors the compiler does not confirm',
     'File',
     'Line',
     'Error Insight message',
     'Error Insight: %d unconfirmed',
     'The compiler does not confirm %d errors of Error Insight: the build ran without errors. Click to show the list.',
     'Go to place',
     'Close',
     'Turn off Error Insight',
     'Turn Error Insight back on',
     'The compiler built the project without errors, yet the built-in Error Insight reports errors at these places. '
     + 'They are mostly false alarms, for example with generics. You can turn Error Insight off: the editor then '
     + 'shows only the markers of Atlas with the compiler messages and the own checks of Atlas.',
     'The built-in Error Insight reports errors in this project that the compiler does not have (see list). They '
     + 'unsettle and distract. You can turn it off: the editor then shows only the markers of Atlas, that is the '
     + 'compiler messages and the own checks of Atlas. This takes effect after the next start of the IDE and can be '
     + 'undone here at any time.',
     'Atlas cannot read the messages of Error Insight in this IDE and so cannot say which of them the compiler '
     + 'confirms. You can turn it off anyway: the editor then shows only the markers of Atlas, that is the compiler '
     + 'messages and the own checks of Atlas. This takes effect after the next start of the IDE and can be undone '
     + 'here at any time.',
     'Error Insight currently reports no error that the compiler does not confirm. The check runs after every build '
     + 'and every background check that ends without errors.',
     'Error Insight of the IDE is turned off; the editor shows only the markers of Atlas. You can turn it back on '
     + 'here.',
     'Error Insight is turned off; this takes effect after the next start of the IDE.',
     'Error Insight is turned back on; this takes effect after the next start of the IDE.',
     'Atlas could not switch Error Insight: the value in the registry is not writable.'));

class function TAtlasInsightStrings.Text(AId: TAtlasInsightTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasInsightStrings.Fmt(AId: TAtlasInsightTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
