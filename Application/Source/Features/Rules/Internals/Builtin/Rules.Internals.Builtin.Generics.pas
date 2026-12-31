/// <summary>Regeln für Generics: verletzte Einschränkungen und nicht ableitbare Typargumente.</summary>
/// <remarks>
/// Regeln für Generics (#909, Gruppe Compiler vorab):
///   generic-constraint-violated  Ein Typargument erfüllt die Einschränkung
///                                seines Typparameters nicht (#1028): class
///                                (E2511), record (E2512), constructor (E2513),
///                                Interface (E2514) oder Basisklasse (E2515);
///                                außerdem T.Create ohne constructor-Einschränkung
///                                (E2568) und Methodenaufrufe auf Werten eines
///                                Typparameters ohne jede Einschränkung (E2571).
///   generic-inference-failed     Ein Aufruf einer generischen Methode ohne
///                                Typargumente, deren Typparameter sich aus den
///                                Argumenten nicht ableiten lassen (#1376):
///                                Typparameter in keinem Parameter (E2531) oder
///                                Argumente verschiedener Art (Zahl,
///                                Zeichenkette, Boolean) für Parameter vom Typ
///                                desselben Typparameters (E2532).
///
/// Typargumente stehen im Baum als GenericArgs unter einer TypeReference oder
/// einem MemberAccess (TFabrik&lt;Integer>.Create). Den generischen Typ löst
/// TNameResolver.ResolveTypeTextFrom samt Zahl der Typparameter auf, die
/// Einschränkungen liest die Regel aus seiner Signatur ("TFabrik&lt;T: class> =
/// class"). Gemeldet wird nur, was sicher feststeht: Argumente, die selbst
/// Typparameter sind, Aliase und Typen mit abgebrochener Vorfahrenkette bleiben
/// still. Rümpfe der Methoden generischer Typen dieser Datei prüft die Regel auf
/// T.Create und V.Methode mit V vom Typ T.
///
/// Korrektur bei E2568 und E2571 für Typparameter dieser Datei, die allein in
/// ihrer Gruppe stehen: die Einschränkung ergänzen (T: class, constructor bzw.
/// T: class).
///
/// generic-inference-failed löst den Aufruf mit TNameResolver.CallCandidates
/// auf und liest die eigenen Typparameter und Parameter aus dem Kopf der
/// Deklaration. E2531 nur, wenn jede Überladung einen Typparameter hat, der in
/// keinem Parametertyp vorkommt; als Anweisung, Aufruf mit Klammern oder rechte
/// Seite einer Zuweisung an einen Wert bekannten, nicht prozeduralen Typs.
/// E2532 nur bei genau einer Routine ohne overload und Parametern, deren Typ
/// genau der Typparameter ist; Argumente unbekannten Typs (Variant, Klassen,
/// Ausdrücke) und Zahlen verschiedener Breite halten die Regel still. Wie
/// argument-count-mismatch schweigt sie bei bedingten Deklarationen und Namen,
/// die ein unbekannter Vorfahr verdecken kann.
/// </remarks>
unit Rules.Internals.Builtin.Generics;

interface

uses
  System.SysUtils,
  Rules.Internals.Registry;

/// <summary>Trägt die Regeln TGenericConstraintViolatedRule und TGenericInferenceFailedRule in ARegistry ein.</summary>
procedure RegisterGenericRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Generics.GenericConstraintViolated,
  Rules.Internals.Builtin.Generics.GenericInferenceFailed,
  Rules.Internals.Builtin.Generics.Shared;

procedure RegisterGenericRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TGenericConstraintViolatedRule.Create);
  ARegistry.Register(TGenericInferenceFailedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Generics', cTexts);

end.
