/// <summary>Regeln für Property-Deklarationen.</summary>
/// <remarks>
/// Regeln für Property-Deklarationen (#909, Gruppe Compiler vorab):
///   property-accessor-invalid  Hinter read/write steht nichts Passendes
///                              (#1001): Name fehlt in der Klasse und ihren
///                              Vorfahren (E2168) oder ist eine Property
///                              (E2168), Getter oder Setter mit falscher
///                              Signatur (E2008, früher E2234), Setter mit
///                              var-Parameter (E2282), überladene Zugriffsmethode
///                              ohne passende Überladung (E2250, früher E2271),
///                              Klassen-Property mit Instanzmitglied bzw.
///                              nicht statischer Klassenmethode (E2355) und
///                              umgekehrt bei class var und statischer
///                              Klassenmethode (E2356), Feld hinter
///                              einer Array-Property (E2008; Doku: E2174),
///                              Feldselektor über ein Feld, das weder Record
///                              noch object ist
///                              (E2459), an einer Klassen-Property (E2459,
///                              #1380), auf ein Mitglied, das kein Feld ist
///                              (E2461), oder auf ein fehlendes Feld (E2562).
///                              Delphi 13 meldet falsche Signaturen und das Feld
///                              hinter einer Array-Property als E2008 (#1369).
///   default-property-invalid   default falsch (#1073): an einer Property ohne
///                              Index (E2132), zweite default-Property mit
///                              denselben Indextypen oder mit einem anderen
///                              Namen (E2131, #1380; überladene default-
///                              Properties gleichen Namens erlaubt dcc), Obj[I] auf einer
///                              Klasse ohne default-Property in ihrer ganzen
///                              Vorfahrenkette (E2149, Typ über TNameResolver).
///   property-redeclaration-invalid
///                              property Caption; ohne Property im Vorfahren
///                              (#1074, E2147, Korrektur: ähnlichster Name)
///                              oder dort nicht erreichbar (E2233).
///
/// Die Regel liest read/write aus den Token der Property und sucht die Namen
/// im Index der Datei und über TAncestry in den Vorfahren. Bricht die Kette der
/// Vorfahren ab, steht der Name nur in einem inaktiven Zweig oder sieht die
/// Klasse ihn nicht (private einer anderen Unit), bleibt sie still; ebenso in
/// Klassen, die Include-Dateien einbinden. Typen vergleicht sie nur, wenn beide
/// sicher für sich stehen (eingebaut oder als eigener Typ deklariert).
///
/// Nicht strenger als dcc (#1328, Minimalfälle PA1–PA6 in Tests/DccFaelle): Eine
/// index-Angabe verträgt ein Feld hinter read und write; der Indexparameter des
/// Getters bzw. Setters hat den Typ der Indexkonstante (auch eine Aufzählung);
/// eine Klassenmethode ohne static taugt als Getter einer Instanz-Property; von
/// überladenen Zugriffsmethoden genügt eine passende Überladung.
///
/// Korrektur: Folgt der fehlende Name der Konvention F&lt;Name>, Get&lt;Name> oder
/// Set&lt;Name>, legt "FName anlegen" bzw. "GetName anlegen" das Mitglied an
/// (Erzeuger der Vervollständigung #467, completion.accessorSection).
///
/// write-only-property (#978, Gruppe Stil und Metriken): Property mit write,
/// aber ohne read. Properties ohne Typ (neu veröffentlicht, read vom Vorfahren)
/// und mit einem Attribut aus allowAttributes bleiben außen vor. Korrektur
/// "read FName ergänzen", wenn der Typ ein Feld FName gleichen Typs hat.
/// </remarks>
unit Rules.Internals.Builtin.Properties;

interface

uses
  System.SysUtils,
  Rules.Internals.Registry;

/// <summary>Trägt die Regeln TPropertyAccessorInvalidRule, TDefaultPropertyInvalidRule,
/// TPropertyRedeclarationInvalidRule und TWriteOnlyPropertyRule in ARegistry ein.</summary>
procedure RegisterPropertyRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Properties.PropertyAccessorInvalid,
  Rules.Internals.Builtin.Properties.DefaultPropertyInvalid,
  Rules.Internals.Builtin.Properties.PropertyRedeclarationInvalid,
  Rules.Internals.Builtin.Properties.WriteOnlyProperty,
  Rules.Internals.Builtin.Properties.Shared;

procedure RegisterPropertyRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TPropertyAccessorInvalidRule.Create);
  ARegistry.Register(TDefaultPropertyInvalidRule.Create);
  ARegistry.Register(TPropertyRedeclarationInvalidRule.Create);
  ARegistry.Register(TWriteOnlyPropertyRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Properties', cTexts);

end.
