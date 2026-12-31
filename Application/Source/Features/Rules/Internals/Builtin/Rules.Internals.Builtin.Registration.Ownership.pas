/// <summary>Anmeldung der eingebauten Prüfregeln für Besitz, Freigabe und Lecks.</summary>
/// <remarks>
/// Anmeldung der eingebauten Prüfregeln für Besitz, Freigabe und Lecks (Felder, rohe Speicherblöcke, Objekte in
/// Stringlisten, Komponenten hinter Interfaces, lokale Objekte und Fabrikergebnisse, mehrere Objekte an einem try,
/// Methodenreferenzen und Ereignisse, Referenzzählung von Interfaces, Leser und Schreiber ohne Besitz am Strom).
/// Rules.Internals.Builtin ruft die Registration-Units nacheinander auf; nach Themen aufgeteilt, damit keine Unit zu viele
/// Units einbindet (metric-uses-count).
/// </remarks>
unit Rules.Internals.Builtin.Registration.Ownership;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Regeln für Besitz, Freigabe und Lecks in ARegistry an.</summary>
procedure RegisterBuiltinOwnershipRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Ownership,
  Rules.Internals.Builtin.Ownership.RawMemory,
  Rules.Internals.Builtin.Ownership.StringListObjects,
  Rules.Internals.Builtin.Ownership.ContainerItems,
  Rules.Internals.Builtin.Ownership.ComponentInterface,
  Rules.Internals.Builtin.Ownership.LocalObjects,
  Rules.Internals.Builtin.Ownership.CreateOrder,
  Rules.Internals.Builtin.Ownership.MethodReferences,
  Rules.Internals.Builtin.Ownership.Interfaces,
  Rules.Internals.Builtin.Ownership.ConstInterfaceArgs,
  Rules.Internals.Builtin.Ownership.CreateResult,
  Rules.Internals.Builtin.Ownership.StreamWrappers;

procedure RegisterBuiltinOwnershipRules(const ARegistry: TRuleRegistry);
begin
  RegisterOwnershipRules(ARegistry);
  RegisterOwnershipRawMemoryRules(ARegistry);
  RegisterOwnershipStringListObjectsRules(ARegistry);
  RegisterOwnershipContainerItemsRules(ARegistry);
  RegisterOwnershipComponentInterfaceRules(ARegistry);
  RegisterOwnershipLocalObjectRules(ARegistry);
  RegisterOwnershipCreateOrderRules(ARegistry);
  RegisterOwnershipMethodReferenceRules(ARegistry);
  RegisterOwnershipInterfaceRules(ARegistry);
  RegisterOwnershipConstInterfaceRules(ARegistry);
  RegisterOwnershipCreateResultRules(ARegistry);
  RegisterOwnershipStreamWrapperRules(ARegistry);
end;

end.
