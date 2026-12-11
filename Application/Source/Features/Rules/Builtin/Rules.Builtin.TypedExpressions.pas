unit Rules.Builtin.TypedExpressions;

// Regeln der Gruppe „Compiler vorab“, die den Typ eines Ausdrucks brauchen
// (Stufe T in #1024). Den Typ liefert TNameResolver.NodeType; gemeldet wird nur,
// wenn er sicher bekannt ist und seine Deklaration immer mit der Stelle
// übersetzt wird (Pascal.ConditionalBranches bzw. Condition im Index):
//   comparison-always-constant
//                     Vergleich einer Variablen, eines Feldes, einer Property oder
//                     eines Funktionsergebnisses vom eingebauten Ganzzahltyp mit
//                     einer Konstanten außerhalb bzw. am Rand des Wertebereichs
//                     (#1011): Cardinal >= 0 ist immer wahr (wie W1022), Byte > 255
//                     immer falsch (wie W1021); case-Marken außerhalb des Bereichs
//                     des Ausdrucks (wie W1018; einzelne Marken, die dcc als
//                     Fehler E1012 meldet, meldet constant-expression-error,
//                     #1372). Die Konstante rechnet
//                     Semantics.ConstantValues aus. NativeInt, LongInt und ihre
//                     vorzeichenlosen Gegenstücke gelten mit dem weitesten Bereich
//                     aller Plattformen; Teilbereichstypen meldet die Regel nicht.
//                     Length(…) < 0 und Length(…) >= 0 meldet sie auch, obwohl dcc
//                     dort nicht warnt (Wunsch aus #1011: offensichtlich falsch);
//                     die Meldung sagt das dazu.
//   constant-initializer-mismatch
//                     Typisierte Konstante bzw. initialisierte Variable vom
//                     statischen Array-Typ mit mehr oder weniger Elementen als der
//                     Indexbereich (#1015, wie E2072), auch je Dimension und in
//                     benannten Array-Typen der Datei; Record-Konstanten mit
//                     Feldern in anderer Reihenfolge als deklariert (wie E2083).
//                     Indexbereiche: Teilbereiche über Semantics.ConstantValues,
//                     Aufzählungen (ohne eigene Werte und bedingte Werte), Boolean,
//                     Byte, Char usw. Deklarationen mit bedingten Direktiven gelten
//                     als unsicher. Korrekturen: fehlende Einträge mit Platzhalter
//                     ergänzen (Name des Aufzählungswerts als Kommentar), Felder in
//                     die Reihenfolge der Deklaration bringen.
//   case-selector-not-ordinal
//                     case über einen nicht ordinalen Ausdruck (#1067, wie E2001):
//                     Strings, Gleitkommazahlen, Klassen und Interfaces; for-Schleife
//                     mit nicht ordinaler Zählvariable (wie E2032); case-Marken und
//                     Array-Grenzen, die Variablen, Felder, Properties, Parameter oder
//                     typisierte Konstanten sind (wie E2026). Korrektur bei Strings
//                     mit lauter String-Marken: case IndexStr(S, […]) of mit den
//                     Positionen als Marken, System.StrUtils in uses.
//   suspicious-string-pointer-cast
//                     PChar bzw. PWideChar auf einen AnsiString, RawByteString oder
//                     UTF8String und PAnsiChar auf einen string, UnicodeString oder
//                     WideString (#1080, wie W1044): Zeiger und Zeichenbreite passen
//                     nicht zusammen. string(PAnsiChar) wandelt korrekt um, ein
//                     Zeiger auf TBytes kann gewollt sein; beides meldet die Regel
//                     nicht. Korrekturen: eigene Variable mit passendem Stringtyp
//                     deklarieren, string(…) bzw. AnsiString(…) um das Argument,
//                     passenden Zeigertyp verwenden.

interface

uses
  Rules.Registry;

procedure RegisterTypedExpressionRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Contract,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ConstantValues,
  Rules.TypedScope,
  Atlas.Common.Pascal.EnumTables,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.TypedExpressions.ComparisonAlwaysConstant,
  Rules.Builtin.TypedExpressions.SuspiciousStringPointerCast,
  Rules.Builtin.TypedExpressions.TypedConstants,
  Rules.Builtin.TypedExpressions.Shared;

procedure RegisterTypedExpressionRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TComparisonAlwaysConstantRule.Create);
  ARegistry.Register(TConstantInitializerMismatchRule.Create);
  ARegistry.Register(TCaseSelectorNotOrdinalRule.Create);
  ARegistry.Register(TSuspiciousStringPointerCastRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.TypedExpressions', cTexts);

end.
