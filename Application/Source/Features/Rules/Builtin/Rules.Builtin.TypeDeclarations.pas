unit Rules.Builtin.TypeDeclarations;

// Regeln zur Deklaration von Klassen- und Interface-Mitgliedern (#909, Gruppe
// Compiler vorab):
//   message-method-invalid
//                        message-Methode einer Klasse (#1070): nicht genau ein
//                        var-Parameter (wie E2138), Nachrichtennummer kleiner
//                        als 1 (wie E2139) oder dieselbe Nummer wie eine
//                        frühere message-Methode derselben Klasse (wie E2140).
//                        Gleich heißt: gleicher Wert über die Konstantenwerte
//                        (Semantics.ConstantValues) oder gleicher Ausdruck.
//                        Methoden in sich ausschließenden {$IF}-Zweigen
//                        (Pascal.ConditionalBranches) gelten nicht als doppelt.
//                        Korrektur für E2138: einen einzelnen Parameter zu
//                        var machen, sonst die Liste durch (var Msg: TMessage)
//                        ersetzen; der Rumpf in derselben Datei wird mit
//                        angepasst.
//   interface-declaration-invalid
//                        unzulässige Deklarationen in Interfaces (#1075):
//                        Felder (wie E2209), Sichtbarkeitsabschnitte und
//                        Direktiven wie virtual (wie E2210), Klauseln stored,
//                        default mit Wert und nodefault an Properties (wie
//                        E2207), Properties, die ein Vorfahr-Interface schon
//                        deklariert und hier ohne Typ nur neu aufführen (wie
//                        E2206; mit Typ übersetzt dcc die Neudeklaration, so
//                        in DUnitX, JCL und Spring4D, #1328), Klassen,
//                        Records und Aufzählungen als Vorfahr eines Interfaces
//                        oder in der Interface-Liste einer Klasse (wie E2205)
//                        und doppelte Einträge dieser Liste (wie E2208).
//                        Typen löst TNameResolver über die uses-Klauseln auf;
//                        Aliase, unbekannte Typen, dispinterface und
//                        Deklarationen in bedingten Zweigen bleiben still.
//   implements-clause-invalid
//                        Delegation mit implements (#1076): nur in Klassen
//                        (wie E2258), nur an Properties mit Klassen- oder
//                        Interface-Typ (wie E2259), nicht mit index (wie
//                        E2260), nur mit read (wie E2261), Getter ohne
//                        Aufrufkonvention außer register (wie E2262) und ohne
//                        dynamic oder message (wie E2263, dazu E2148), jedes Interface nur
//                        einmal (wie E2257) und keine Methodenzuordnung für
//                        ein so umgesetztes Interface (wie E2264).
//   calling-convention-required
//                        Aufrufkonventionen, die der Compiler vorschreibt
//                        (#1078): Konstruktoren und Destruktoren einer Klasse
//                        nur mit register (wie E2236), Getter und Setter
//                        von published-Properties ebenso (wie E2270), varargs
//                        bei external nur mit cdecl (wie E2277). varargs
//                        ohne external meldet dcc nur unter Win32, mit jeder
//                        Konvention (wie E2277, Cm.E2277, #1380); unter Win64
//                        übersetzt es, die Regel richtet sich nach der
//                        Plattform des Baums (TSyntaxTree.Platform).
//                        Korrektur: die Konvention in Deklaration und Rumpf
//                        der Datei entfernen bzw. cdecl setzen.
//   dispinterface-invalid
//                        unzulässige dispinterface-Deklarationen (#1374): ein
//                        Vorfahr in Klammern (wie E2228), keine GUID (wie
//                        E2229), Direktiven an Methoden außer dispid und den
//                        Hinweisen deprecated, platform, library und
//                        experimental (wie E2230; gemeldet werden nur
//                        Aufrufkonventionen und Bindungsdirektiven wie
//                        virtual, overload bleibt still) und read oder write an
//                        Properties (wie E2231). Vorwärtsdeklarationen und
//                        Deklarationen in bedingten Zweigen bleiben still.
//                        Korrekturen: Vorfahren entfernen, GUID einfügen,
//                        Direktive entfernen.

interface

uses
  Rules.Registry;

procedure RegisterTypeDeclarationRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Derived,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ConstantValues,
  Rules.Builtin.TypeDeclarations.Scan,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.TypeDeclarations.MessageMethodInvalid,
  Rules.Builtin.TypeDeclarations.CallingConventionRequired,
  Rules.Builtin.TypeDeclarations.DispinterfaceInvalid,
  Rules.Builtin.TypeDeclarations.Interfaces;

procedure RegisterTypeDeclarationRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TMessageMethodInvalidRule.Create);
  ARegistry.Register(TInterfaceDeclarationInvalidRule.Create);
  ARegistry.Register(TImplementsClauseInvalidRule.Create);
  ARegistry.Register(TCallingConventionRequiredRule.Create);
  ARegistry.Register(TDispinterfaceInvalidRule.Create);
end;

end.
