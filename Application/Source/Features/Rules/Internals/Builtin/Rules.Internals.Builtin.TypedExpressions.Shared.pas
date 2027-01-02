/// <summary>Gemeinsame Teile der Regeln, die den Typ eines Ausdrucks brauchen.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.TypedExpressions (#3096).
/// </remarks>
unit Rules.Internals.Builtin.TypedExpressions.Shared;

interface

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract,
  Rules.Internals.TypedScope;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TTypedExpressionsText = (AlwaysTitle, NeverEnds, NeverRuns, NeverNegativeTrue, NeverNegativeFalse, AlwaysTrue,
    AlwaysFalse, OutOfRange, InitTitle, FieldOrder, SortFields, AddPlaceholders, CountMismatch, ValueOne, ValueMany,
    EntryOne, EntryMany, OrdinalTitle, ToCaseIndexStr, CaseOrdinal, ForOrdinal, AParameter, AVariable, AField,
    AProperty, ATypedConstant, NotConstant, CaseLabel, ArrayBound, PointerTitle, DeclareString, WideGarbage,
    AnsiFirstOnly, ConvertTo, UsePointerType, LikeE2072, MissingOne, MissingMany, MissingMore);

const
  cTexts: array[TTypedExpressionsText] of TAtlasText = (
    (De: 'Vergleich immer wahr oder immer falsch'; En: 'Comparison always true or always false'),
    (De: ', die Schleife endet nie'; En: ', the loop never ends'),
    (De: ', die Schleife läuft nie'; En: ', the loop never runs'),
    (De: '%s ist nie negativ; %s ist immer wahr%s (dcc meldet das nicht).';
     En: '%s is never negative; %s is always true%s (dcc does not report this).'),
    (De: '%s ist nie negativ; %s ist immer falsch%s (dcc meldet das nicht).';
     En: '%s is never negative; %s is always false%s (dcc does not report this).'),
    (De: '%s ist %s; %s ist immer wahr%s (wie W1022).'; En: '%s is %s; %s is always true%s (like W1022).'),
    (De: '%s ist %s; %s ist immer falsch%s (wie W1021).'; En: '%s is %s; %s is always false%s (like W1021).'),
    (De: '%s liegt außerhalb des Bereichs von %s; der Zweig wird nie ausgeführt (wie W1018).';
     En: '%s lies outside the range of %s; the branch is never executed (like W1018).'),
    (De: 'Initialisierung einer Konstanten passt nicht'; En: 'Initialization of a constant does not fit'),
    (De: '%s steht in %s vor %s; die Felder müssen in der Reihenfolge der Deklaration stehen (wie E2083).';
     En: '%s is in %s before %s; the fields must be in the order of declaration (like E2083).'),
    (De: 'Felder in die Reihenfolge der Deklaration bringen'; En: 'Put the fields in the order of declaration'),
    (De: 'Fehlende Einträge mit Platzhalter ergänzen'; En: 'Add missing entries with placeholder'),
    (De: '%s hat %s, die Konstante %s'; En: '%s has %s, the constant %s'),
    (De: 'Wert'; En: 'value'),
    (De: 'Werte'; En: 'values'),
    (De: 'Eintrag'; En: 'entry'),
    (De: 'Einträge'; En: 'entries'),
    (De: 'case oder for über einen nicht ordinalen Typ'; En: 'case or for over a non-ordinal type'),
    (De: 'In case IndexStr(…) of umwandeln'; En: 'Convert to case IndexStr(…) of'),
    (De: 'case braucht einen ordinalen Typ; %s ist %s (wie E2001).';
     En: 'case needs an ordinal type; %s is %s (like E2001).'),
    (De: 'for braucht eine ordinale Zählvariable; %s ist %s (wie E2032).';
     En: 'for needs an ordinal counter variable; %s is %s (like E2032).'),
    (De: 'ein Parameter'; En: 'a parameter'),
    (De: 'eine Variable'; En: 'a variable'),
    (De: 'ein Feld'; En: 'a field'),
    (De: 'eine Property'; En: 'a property'),
    (De: 'eine typisierte Konstante'; En: 'a typed constant'),
    (De: '%s %s ist %s, keine Konstante (wie E2026).'; En: '%s %s is %s, not a constant (like E2026).'),
    (De: 'Die case-Marke'; En: 'The case label'),
    (De: 'Die Arraygrenze'; En: 'The array bound'),
    (De: 'Zeiger und Zeichenbreite eines Strings passen nicht zusammen';
     En: 'Pointer and character width of a string do not match'),
    (De: '%s als string deklarieren'; En: 'Declare %s as string'),
    (De: '%s zeigt auf WideChar, %s ist %s; die API liest Datenmüll (wie W1044).';
     En: '%s points to WideChar, %s is %s; the API reads garbage (like W1044).'),
    (De: '%s zeigt auf AnsiChar, %s ist %s; die API liest nur das erste Zeichen (wie W1044).';
     En: '%s points to AnsiChar, %s is %s; the API reads only the first character (like W1044).'),
    (De: 'In %s umwandeln: %s(%s(…))'; En: 'Convert to %s: %s(%s(…))'),
    (De: 'Passenden Zeigertyp verwenden: %s'; En: 'Use matching pointer type: %s'),
    (De: ' (wie E2072).'; En: ' (like E2072).'),
    (De: '; %s fehlt'; En: '; %s is missing'),
    (De: '; %s fehlen'; En: '; %s are missing'),
    (De: '; %s … fehlen'; En: '; %s … are missing'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Ein Lauf einer Regel über eine Unit: Kontext, Bericht und der gemeinsame Zustand der Prüfschritte.
  /// </summary>
  TTypedTreeScan = class abstract
  protected
    FContext: TRuleContext;
    FReport: IRuleReport;
    /// <summary>Typen der Ausdrücke; nur während Visit belegt.</summary>
    FScope: TTypedScope;
    FTokens: TArray<TPascalToken>;
    /// <summary>Prüft den Baum ab ARoot.</summary>
    procedure Visit(ARoot: TSyntaxNode); virtual; abstract;
  public
    /// <summary>AReport nimmt die Treffer des Laufs auf.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft die ganze Unit; ohne Baum nichts.</summary>
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Trees;

{ TTypedTreeScan }

constructor TTypedTreeScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

procedure TTypedTreeScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FScope := TTypedScope.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FreeAndNil(FScope);
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.TypedExpressions.Shared', cTexts);

end.
