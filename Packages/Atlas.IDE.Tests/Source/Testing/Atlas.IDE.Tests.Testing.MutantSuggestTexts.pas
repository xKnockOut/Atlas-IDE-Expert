/// <summary>Texte von „Test für überlebende Mutante vorschlagen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Test für überlebende Mutante vorschlagen“ (#2406) auf Deutsch und Englisch: Befehl, Einstellung,
/// Meldungen und Titel des Fensters. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie
/// neu.</remarks>
unit Atlas.IDE.Tests.Testing.MutantSuggestTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasMutantSuggestTextId = (
    // Befehl: Name und Hinweis; Einstellung tests.mutation.suggest.
    CommandCaption, CommandHint, SettingSuggest,
    // Meldungen: keine überlebende Mutante in der Zeile, kein Server, die Stelle gibt es nicht mehr.
    NoMutant, NoServer, Gone,
    // Titel des Fensters; nach dem Anlegen: erneute Prüfung läuft, läuft nicht (Lauf aktiv), Unit nicht gespeichert.
    DialogTitle, Rechecking, RecheckBusy, NotSaved);

  TAtlasMutantSuggestStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasMutantSuggestTextId): string; static;
    /// <summary>Text AId in der aktuellen Sprache, mit AArgs formatiert.</summary>
    class function Fmt(AId: TAtlasMutantSuggestTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMutantSuggestTextId] of string = (
    ('Test für überlebende Mutante vorschlagen …',
     'Bestimmt zur überlebenden Mutante der Zeile die Werte, bei denen Original und Mutante verschieden ' +
       'entscheiden, und legt sie als [TestCase] in der Testunit an.',
     'Tests zu überlebenden Mutanten vorschlagen',
     'Mutation: In Zeile %d hat keine Mutante überlebt. Erst „Mutationen der Methode prüfen“, dann die Zeile mit ' +
       'dem roten Symbol wählen.',
     'Mutation: Der Atlas-Server antwortet nicht; kein Testvorschlag.',
     'Mutation: Zur Mutante in Zeile %d findet Atlas keine Stelle mehr. Die Unit hat sich seit dem Lauf geändert; ' +
       'bitte den Mutationslauf wiederholen.',
     'Test für überlebende Mutante: %s',
     'Mutation: Test eingefügt und %s gespeichert; Atlas prüft die Routine ab Zeile %d jetzt erneut.',
     'Mutation: Test eingefügt. Die Routine wird nicht erneut geprüft, weil gerade ein Lauf läuft; danach ' +
       '„Mutationen der Methode prüfen“ wählen.',
     'Mutation: Test eingefügt, aber %s ließ sich nicht speichern; nach dem Speichern „Mutationen der Methode ' +
       'prüfen“ wählen.'),
    ('Suggest a test for the surviving mutant …',
     'Determines the values for which the original and the mutant on the line decide differently and adds them ' +
       'as a [TestCase] to the test unit.',
     'Suggest tests for surviving mutants',
     'Mutation: No mutant survived on line %d. First run "Check mutations of the method", then choose the line ' +
       'with the red mark.',
     'Mutation: The Atlas server does not answer; no test suggestion.',
     'Mutation: Atlas finds no place for the mutant on line %d any more. The unit has changed since the run; ' +
       'please repeat the mutation run.',
     'Test for the surviving mutant: %s',
     'Mutation: Test added and %s saved; Atlas now checks the routine from line %d again.',
     'Mutation: Test added. The routine is not checked again because a run is active; afterwards choose "Check ' +
       'mutations of the method".',
     'Mutation: Test added, but %s could not be saved; after saving choose "Check mutations of the method".'));

{ TAtlasMutantSuggestStrings }

class function TAtlasMutantSuggestStrings.Text(AId: TAtlasMutantSuggestTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMutantSuggestStrings.Fmt(AId: TAtlasMutantSuggestTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
