/// <summary>Regeln für nicht auflösbare Bezeichner beim Tippen, wie E2003 ohne Compiler.</summary>
/// <remarks>
/// unresolved-identifier (#178): nicht auflösbare Bezeichner beim Tippen, wie Compilerfehler E2003,
/// aber ohne Compiler (Community Edition, Prüfung in der IDE aus). Nutzt die
/// vorsichtige Prüfung aus TUnresolvedNames: nur der erste Name einer Kette in
/// Anweisungen, with/asm/anonyme Methoden übersprungen, ohne Unit System im
/// Index keine Aussage. Ohne Index (Linter) schweigt die Regel. Alte
/// object-Syntax: fehlender Konstruktor in New(P, Init) wie E2601, fehlender
/// Destruktor in Dispose(P, Done) wie E2602, Fail außerhalb eines Konstruktors
/// wie E2078 (#1382).
/// Mitglied ohne Objekt in einer freien Routine (#2309, wie E2003): "List.OnSelectItem := ListSelectItem;" in
/// "procedure CreateList(AFrame: TFrame)" meint AFrame.ListSelectItem (Atlas.Common.Semantics.FreeRoutineMembers).
/// Das prüft die Regel auch ohne System im Index, dann aber nur für Methoden, die als Wert stehen; Korrektur: den
/// Parameter vom Typ der Klasse davorsetzen.
///
/// uses-unit-not-found (#1016, wie F2613, F1026, F1027, E2202, F2092): Units in
/// uses und contains, die der Compiler nicht findet (TRuleContext.Units, die
/// Suche steht in Atlas.Common.Projects.Providers.UnitLookup), Dateien aus "in '…'",
/// Packages aus requires und Units, die sich selbst einbinden. Fehlt die Datei
/// aus "in '…'", meldet die Regel das auch ohne Projekt (#1379). Findet die
/// Suche nicht einmal System, fehlt der Bibliothekspfad: eine Meldung F1027
/// statt einer je Unit. Einträge in {$IF…}-Blöcken bleiben still, ebenso alles, worüber
/// die Suche keine sichere Aussage trifft (Installation unbekannt, Makro im
/// Pfad). Korrekturen: Namen mit Namespace bzw. ähnlich geschriebene Units
/// einsetzen, Ordner außerhalb der Suchpfade in DCC_UnitSearchPath der .dproj
/// aufnehmen.
///
/// unresolved-attribute (#1019, wie W1074, E2289): Ein Attribut [Name] lässt
/// sich weder als Klasse NameAttribute noch als Name auflösen; Delphi warnt nur
/// und übergeht es (DUnitX-Tests laufen dann nicht). Nach {$WARN
/// UNKNOWN_CUSTOM_ATTRIBUTE ERROR} meldet Delphi 13 E1074 (#1379). Vorgeschlagen wird die Unit,
/// die den Typ im Index deklariert; Fassaden-Units, die ihn aus einer anderen
/// Kandidaten-Unit weiterreichen (DUnitX.TestFramework), gehen vor. Ohne System
/// im Index, wenn eine Unit aus uses nicht im Index steht (sie könnte das
/// Attribut deklarieren), in {$IF…}-Blöcken und bei unbekannten Vorfahren bleibt
/// die Regel still; Attribute des Compilers (Weak, Unsafe, Ref …) zählen immer.
///
/// unresolved-type (#1031, wie E2003, E2564, E2005): Ein Typname in einer
/// Deklaration (Feld, Parameter, Ergebnis, Vorfahr, Interface-Liste, Variable,
/// Typargument) lässt sich nicht auflösen bzw. bezeichnet keinen Typ. Der Code
/// folgt Delphi 13 (#1382): Mitglied hinter einem Punkt (TObject.Create) und
/// Variable wie E2005, Routine wie E2007, Konstante wie E2029 (dcc liest sie als
/// Anfang eines Teilbereichs und erwartet '..'). Dieselben
/// Vorbedingungen wie bei unresolved-attribute (System im Index, alle Units aus
/// uses bekannt, nicht in {$IF…}); außerdem still bei Typparametern, Namen, die
/// die Datei irgendwo als Typ deklariert (auch verschachtelt), und Namen, die der
/// Index als verschachtelten Typ kennt (geerbte innere Typen). Korrektur: die
/// Unit, die den Typ im Index deklariert, in uses aufnehmen.
///
/// Typen der IDE (atlas/ideTypes, TRuleContext.IdeTypes): Kennt die laufende
/// IDE einen Typ aus ihren Packages (auch ohne oder mit abweichendem
/// Quelltext) in einer Unit, die im uses steht (bzw. vor dem Punkt), schweigen
/// unresolved-type und unresolved-identifier für ihn. Steht keine solche Unit im
/// uses, schlägt unresolved-type ihre Units zusätzlich zu denen des Index vor.
/// </remarks>
unit Rules.Internals.Builtin.Unresolved;

interface

uses
  Rules.Internals.Registry;

/// <summary>Trägt die Regeln TUnresolvedIdentifierRule, TUsesUnitNotFoundRule, TUnresolvedAttributeRule und
/// TUnresolvedTypeRule in ARegistry ein.</summary>
procedure RegisterUnresolvedRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Unresolved.UnresolvedIdentifier,
  Rules.Internals.Builtin.Unresolved.UnresolvedAttribute,
  Rules.Internals.Builtin.Unresolved.UsesUnitNotFound,
  Rules.Internals.Builtin.Unresolved.UnresolvedType,
  Rules.Internals.Builtin.Unresolved.Shared;

procedure RegisterUnresolvedRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TUnresolvedIdentifierRule.Create);
  ARegistry.Register(TUsesUnitNotFoundRule.Create);
  ARegistry.Register(TUnresolvedAttributeRule.Create);
  ARegistry.Register(TUnresolvedTypeRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Unresolved', cTexts);

end.
