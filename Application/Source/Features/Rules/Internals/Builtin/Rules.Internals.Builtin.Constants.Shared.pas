/// <summary>Gemeinsame Teile der Regeln für Konstanten.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.Constants (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Constants.Shared;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.OrdinalConstants,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConstantsText = (Title, MoreThan, DivZeroOperand, DivZero, Overflow, LowAboveHigh, OutOfRangeE, OutOfRangeW,
    Truncated64, IndexOut, SetTooLarge, IntTooLarge, RttiSet, DefaultTitle, MoveDefaults, NoDefaultType,
    SingleDecl, DeclareSingle, VarDefault, NeedsDefault);

const
  cTexts: array[TConstantsText] of TAtlasText = (
    (De: 'Fehler in einem konstanten Ausdruck'; En: 'Error in a constant expression'),
    (De: 'mehr als 4294967296'; En: 'more than 4294967296'),
    (De: 'Division durch null in einem konstanten Ausdruck (%s = 0, wie E2098).';
     En: 'Division by zero in a constant expression (%s = 0, like E2098).'),
    (De: 'Division durch null in einem konstanten Ausdruck (wie E2098).';
     En: 'Division by zero in a constant expression (like E2098).'),
    (De: 'Überlauf in einem konstanten Ausdruck: Das Ergebnis passt in keinen Ganzzahltyp (wie E2099).';
     En: 'Overflow in a constant expression: the result fits into no integer type (like E2099).'),
    (De: 'Die Untergrenze %d liegt über der Obergrenze %d (wie E2011).';
     En: 'The lower bound %d is above the upper bound %d (like E2011).'),
    (De: '%d liegt außerhalb des Bereichs von %s (%d..%d, wie E1012).';
     En: '%d is out of the range of %s (%d..%d, like E1012).'),
    (De: '%d liegt außerhalb des Bereichs von %s (%d..%d, wie W1012).';
     En: '%d is out of the range of %s (%d..%d, like W1012).'),
    (De: '%s passt auf 64 Bit gekürzt nicht in %s (wie W1012).';
     En: '%s truncated to 64 bits does not fit into %s (like W1012).'),
    (De: 'Index %d liegt außerhalb der Grenzen von %s (%d..%d, wie E1012).';
     En: 'Index %d is out of the bounds of %s (%d..%d, like E1012).'),
    (De: '%s hat %s Werte; eine Menge darf höchstens 256 Elemente haben (wie E2028).';
     En: '%s has %s values; a set may have at most 256 elements (like E2028).'),
    (De: 'Ganzzahlkonstante zu groß: %s passt nicht in 64 Bit (wie E2102).';
     En: 'Integer constant too large: %s does not fit into 64 bits (like E2102).'),
    (De: '%s in {$RTTI} ist keine Menge aus vcPrivate, vcProtected, vcPublic und vcPublished (wie E2572).';
     En: '%s in {$RTTI} is not a set of vcPrivate, vcProtected, vcPublic and vcPublished (like E2572).'),
    (De: 'Unzulässiger Standardwert eines Parameters'; En: 'Invalid default value of a parameter'),
    (De: 'Parameter mit Standardwert ans Ende verschieben'; En: 'Move parameters with default value to the end'),
    (De: 'Parameter vom Typ %s können keinen Standardwert haben (wie E2268).';
     En: 'Parameters of type %s cannot have a default value (like E2268).'),
    (De: '%s: Standardwerte gibt es nur für einzeln deklarierte Parameter (wie E2237).';
     En: '%s: default values exist only for individually declared parameters (like E2237).'),
    (De: 'Parameter einzeln deklarieren'; En: 'Declare parameters individually'),
    (De: '%s ist ein %s-Parameter und kann keinen Standardwert haben (wie E2239).';
     En: '%s is a %s parameter and cannot have a default value (like E2239).'),
    (De: '%s braucht einen Standardwert, weil ein vorheriger Parameter einen hat (wie E2238).';
     En: '%s needs a default value because a previous parameter has one (like E2238).'));

{$SCOPEDENUMS OFF}

implementation

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Constants.Shared', cTexts);

end.
