/// <summary>Regeln für Konstanten: konstante Ausdrücke, Vorgabewerte und typisierte Konstanten.</summary>
/// <remarks>
/// Regeln für Konstanten (#909, Gruppe Compiler vorab):
///   constant-expression-error  Fehler in einem konstanten Ausdruck (#992):
///                              Division durch null mit bekannten Operanden
///                              (E2098), Überlauf über den Bereich von Int64
///                              und UInt64 hinaus (E2099), Untergrenze über
///                              der Obergrenze eines Bereichs (array[5..1],
///                              E2011), Konstante außerhalb eines ganzzahligen
///                              Typs fester Größe bzw. eines Teilbereichstyps
///                              (E1012; nur Werte, die als gleich breite Zahl
///                              mit anderem Vorzeichen passen, wie $FFFFFFFF
///                              für Integer, als Warnung W1012), Hex-, Binär-
///                              oder Oktalliterale über 64 Bit (E2102, an Int64
///                              zugewiesen zusätzlich W1012). Dazu (#1372):
///                              konstanter Index außerhalb eines statischen
///                              Arrays der Datei und case-Marke außerhalb des
///                              Typs des case-Ausdrucks (E1012), Überlauf über
///                              High(Int64) mit lauter Operanden mit Vorzeichen
///                              (E2099), Menge über mehr als 256 Werte (E2028)
///                              und Zahlen statt Sichtbarkeiten in {$RTTI}
///                              (E2572). Zahlen in asm-Blöcken prüft
///                              asm-invalid (dcc meldet dort E2113, #1375).
///   default-parameter-invalid  Unzulässiger Standardwert eines Parameters
///                              (#993): mehrere Namen mit einem Standardwert
///                              (A, B: Integer = 0, E2237), Parameter ohne
///                              Standardwert nach einem mit (E2238), var- und
///                              out-Parameter mit Standardwert (E2239), Records
///                              und statische Arrays mit Standardwert (E2268).
///                              Große Mengen mit Standardwert nimmt dcc an
///                              (E2146 kommt nicht), sie bleiben still.
///                              Korrekturen: Parameter einzeln deklarieren;
///                              Parameter mit Standardwert ans Ende verschieben,
///                              auch im zugehörigen Kopf derselben Datei
///                              (Deklaration bzw. Implementierung).
///   typed-constant-modified    Typisierte Konstante verändert (#1014):
///                              Zuweisung (W1017, auch an Element oder Feld)
///                              und Übergabe als var- oder out-Argument samt
///                              Inc, Dec, Include, Exclude … (W1016); steht
///                              vor der Deklaration in derselben Datei {$J-},
///                              ist es ein Fehler (E2064 bzw. E2197), mit
///                              {$J+} schweigt die Regel wie dcc; {$J±}
///                              aus einer mit {$I} eingebundenen Datei zählt
///                              mit (#1328), eine unlesbare macht den Stand
///                              unbekannt. Dazu 0
///                              als Wert einer Zeigerkonstante oder
///                              einer initialisierten Zeigervariable (W1013).
///                              Korrekturen: globale Konstante in eine
///                              Variable mit Initialwert umwandeln; nil
///                              statt 0.
///
/// Ausgewertet wird mit Semantics.ConstantValues (Literale, Konstanten auch aus
/// anderen Units, SizeOf/High/Low von Typen fester Größe). Konstanten aus einem
/// {$IF}-Zweig, den die Stelle nicht sicher mit übersetzt, gelten als unbekannt.
/// </remarks>
unit Rules.Internals.Builtin.Constants;

interface

uses
  System.SysUtils,
  Rules.Internals.Registry;

/// <summary>Trägt die Regeln TConstantExpressionErrorRule, TDefaultParameterInvalidRule und TTypedConstantModifiedRule
/// in ARegistry ein.</summary>
procedure RegisterConstantRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Constants.TypedConstants,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Constants.ConstantExpressionError,
  Rules.Internals.Builtin.Constants.DefaultParameterInvalid,
  Rules.Internals.Builtin.Constants.Shared;

procedure RegisterConstantRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TConstantExpressionErrorRule.Create);
  ARegistry.Register(TDefaultParameterInvalidRule.Create);
  ARegistry.Register(TTypedConstantModifiedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Constants', cTexts);

end.
