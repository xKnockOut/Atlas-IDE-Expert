/// <summary>Regeln für den Besitz von Objekten.</summary>
/// <remarks>
/// Regeln für Besitz von Objekten:
///   owned-item-freed  Element einer besitzenden Liste zusätzlich freigegeben (#947): Liste[I].Free,
///                     FreeAndNil(Liste[I]) oder Element.Free für ein Element aus Liste[I], Liste.First/Last bzw.
///                     "for Element in Liste do", während TObjectList/TObjectList&lt;T> (OwnsObjects, Vorgabe True)
///                     bzw. TObjectDictionary mit doOwnsValues das Element selbst freigibt: bei Delete, Remove,
///                     Clear, einer Zuweisung an Liste[I] oder spätestens beim Freigeben der Liste. Besitzend ist
///                     eine Liste, wenn sie in der Unit so erzeugt wird (TObjectList ohne False, TObjectDictionary
///                     mit doOwnsValues) bzw. ohne Erzeugung als TObjectList deklariert ist (nicht als Parameter:
///                     dessen Liste erzeugt der Aufrufer, OwnsObjects ist unbekannt), und kein
///                     "OwnsObjects := False" folgt. Extract in derselben Routine lässt die Regel schweigen.
///                     Korrekturen: Free entfernen, Delete bzw. Remove statt Free, Extract statt Remove.
///   create-without-assignment  "TStringList.Create;" als eigene Anweisung (#948): Das Objekt wird erzeugt, aber
///                     nirgends gespeichert und nie freigegeben. Still bleiben Komponenten mit Owner (erstes Argument
///                     Self, Owner, AOwner, Application bzw. ein Nachfahr von TComponent mit Argument ungleich nil),
///                     Threads (geben sich mit FreeOnTerminate selbst frei), unbekannte Klassen mit Argumenten und
///                     Klassen aus "selfRegistering", Konstruktoren mit var- oder out-Parameter und Aufrufe in einer
///                     anonymen Methode für Assert.WillRaise…. Korrektur: Zuweisung an eine neue lokale Variable, die
///                     folgenden Anweisungen des Blocks in try/finally mit Free.
///   self-as-interface-in-constructor  Self als Interface weitergegeben, während die Referenzzählung das Objekt
///                     freigeben kann (#950). Nur zwei echte Fehlerfälle: (1) Klassen mit eigener Referenzzählung
///                     (_Release in der Kette gibt das Objekt frei, kein NewInstance-Schutz, Kette bis TObject
///                     bekannt) im Konstruktor oder in AfterConstruction; (2) Nachfahren von TInterfacedObject in
///                     AfterConstruction nach inherited, das den Schutzzähler aus NewInstance schon abgebaut hat.
///                     Im Konstruktor von TInterfacedObject-Nachfahren ist Self geschützt und bleibt still. Als
///                     Weitergabe zählen Self as IX, IX(Self), ein Argument, dessen Parameter in allen bekannten
///                     Überladungen ein Interface ist, und die Zuweisung an eine Interface-Variable. Korrektur in
///                     Fall 2: die Anweisung vor inherited verschieben.
/// </remarks>
unit Rules.Internals.Builtin.Ownership;

interface

uses
  System.SysUtils,
  Rules.Internals.Registry;

/// <summary>Trägt die Regeln TOwnedItemFreedRule, TCreateWithoutAssignmentRule und TSelfAsInterfaceInConstructorRule in
/// ARegistry ein.</summary>
procedure RegisterOwnershipRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Ownership.OwnedItemFreed,
  Rules.Internals.Builtin.Ownership.CreateWithoutAssignment,
  Rules.Internals.Builtin.Ownership.SelfAsInterfaceInConstructor,
  Rules.Internals.Builtin.Ownership.Shared;

procedure RegisterOwnershipRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TOwnedItemFreedRule.Create);
  ARegistry.Register(TCreateWithoutAssignmentRule.Create);
  ARegistry.Register(TSelfAsInterfaceInConstructorRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Ownership', cTexts);

end.
