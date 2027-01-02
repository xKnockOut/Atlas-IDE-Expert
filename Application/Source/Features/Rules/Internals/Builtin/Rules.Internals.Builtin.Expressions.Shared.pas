/// <summary>Gemeinsame Teile der Ausdrucksregeln.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.Expressions (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Expressions.Shared;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TExpressionsText = (NotTitle, NotIn, NotBitwise, NotCompare, NotIs, AddParens, IndexTitle, DeleteZero, StartZero, StartOne,
    FixComparison, AlwaysTrue, NeverTrue, MissesFirst, FirstNotFound, NullTitle, NullField, NullVariant, ReplaceWith,
    SwappedTitle, SwappedText, SwappedPart, SwapArguments, DivTitle, DivLoses, ReplaceDiv, ConditionalTitle,
    ConditionalVersion);

const
  cTexts: array[TExpressionsText] of TAtlasText = (
    (De: 'Vorrang von not vor in, is und Vergleichen übersehen';
     En: 'Precedence of not over in, is and comparisons overlooked'),
    (De: '„not“ gilt nur für %s, nicht für den in-Ausdruck. Gemeint ist vermutlich not (%s).';
     En: '“not” applies only to %s, not to the in expression. Probably not (%s) is meant.'),
    (De: '„not“ kehrt die Ganzzahl %s bitweise um, nicht den Vergleich. Gemeint ist vermutlich not (%s).';
     En: '“not” inverts the integer %s bitwise, not the comparison. Probably not (%s) is meant.'),
    (De: '„not“ gilt nur für %s, nicht für den Vergleich. Gemeint ist vermutlich not (%s).';
     En: '“not” applies only to %s, not to the comparison. Probably not (%s) is meant.'),
    (De: '„not“ gilt nur für %s, „is“ prüft dann den Wahrheitswert: Delphi übersetzt das nicht (wie E2015). ' +
      'Gemeint ist not (%s).';
     En: '“not” applies only to %s, “is” then tests the Boolean result: Delphi does not compile this (like E2015). ' +
      'Meant is not (%s).'),
    (De: 'Klammern setzen: not (%s)'; En: 'Add parentheses: not (%s)'),
    (De: 'String-Index ab 0 oder Pos-Ergebnis mit -1 verglichen';
     En: 'String index from 0 or Pos result compared with -1'),
    (De: 'Delete zählt Zeichen ab 1; mit dem Startwert 0 löscht es nichts.';
     En: 'Delete counts characters from 1; with the start value 0 it deletes nothing.'),
    (De: '%s zählt Zeichen ab 1; der Startwert 0 wirkt nur zufällig wie 1.';
     En: '%s counts characters from 1; the start value 0 only works like 1 by chance.'),
    (De: 'Startwert 1'; En: 'Start value 1'),
    (De: 'Vergleich auf "%s" korrigieren'; En: 'Correct comparison to "%s"'),
    (De: '%s liefert 0 bei keinem Treffer; der Vergleich %s ist immer wahr.';
     En: '%s returns 0 for no match; the comparison %s is always true.'),
    (De: '%s liefert 0 bei keinem Treffer; der Vergleich %s ist nie wahr.';
     En: '%s returns 0 for no match; the comparison %s is never true.'),
    (De: '%s zählt ab 0 und liefert -1 bei keinem Treffer; der Vergleich %s übersieht den Treffer am Anfang.';
     En: '%s counts from 0 and returns -1 for no match; the comparison %s misses the match at the start.'),
    (De: '%s zählt ab 0 und liefert -1 bei keinem Treffer; der Vergleich %s zählt den Treffer am Anfang als nicht ' +
      'gefunden.';
     En: '%s counts from 0 and returns -1 for no match; the comparison %s counts the match at the start as not found.'),
    (De: 'Vergleich mit Null statt VarIsNull oder IsNull'; En: 'Comparison with Null instead of VarIsNull or IsNull'),
    (De: 'Der Vergleich mit Null hängt von NullEqualityRule ab (ncrStrict: nie wahr, ncrError: Exception); IsNull ' +
      'prüft das Feld unabhängig davon.';
     En: 'The comparison with Null depends on NullEqualityRule (ncrStrict: never true, ncrError: exception); IsNull ' +
      'checks the field regardless.'),
    (De: 'Der Vergleich mit Null hängt von NullEqualityRule ab (ncrStrict: nie wahr, ncrError: Exception); VarIsNull ' +
      'prüft den Wert unabhängig davon.';
     En: 'The comparison with Null depends on NullEqualityRule (ncrStrict: never true, ncrError: exception); ' +
      'VarIsNull checks the value regardless.'),
    (De: 'Durch "%s" ersetzen'; En: 'Replace with "%s"'),
    (De: 'Argumente von Pos, StartsText oder ContainsText vertauscht';
     En: 'Arguments of Pos, StartsText or ContainsText swapped'),
    (De: '%s(Text, Teil): vermutlich vertauscht, gesucht wird %s in %s.';
     En: '%s(Text, Part): probably swapped, %s is searched in %s.'),
    (De: '%s(Teil, Text): vermutlich vertauscht, gesucht wird %s in %s.';
     En: '%s(Part, Text): probably swapped, %s is searched in %s.'),
    (De: 'Argumente tauschen'; En: 'Swap arguments'),
    (De: 'Ganzzahldivision an Gleitkommazahl'; En: 'Integer division assigned to a floating-point number'),
    (De: 'div rechnet ganzzahlig; %s ist %s und verliert die Nachkommastellen.';
     En: 'div calculates as integer; %s is %s and loses the decimal places.'),
    (De: 'div durch / ersetzen'; En: 'Replace div with /'),
    (De: 'Bedingungsausdruck vor Delphi 13'; En: 'Conditional expression before Delphi 13'),
    (De: 'Bedingungsausdrücke gibt es erst ab %s (eingestellt: %s)';
     En: 'Conditional expressions exist only from %s on (set: %s)'));

{$SCOPEDENUMS OFF}

type
  TTokens = TArray<TPascalToken>;

implementation

uses
  System.SysUtils;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Expressions.Shared', cTexts);

end.
