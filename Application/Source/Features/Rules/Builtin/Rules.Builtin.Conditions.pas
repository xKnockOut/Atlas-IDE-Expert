unit Rules.Builtin.Conditions;

// Bedingungen und Schleifen (#909, Gruppe Fehler finden):
//   constant-condition  Bedingung von if, while oder until steht fest (#1041):
//                       True, False, Vergleiche von Zahlen und untypisierte
//                       Konstanten der Datei, auch über and, or, xor und not;
//                       "X or True" ist immer wahr, "X and False" immer falsch.
//                       while True do und repeat … until False sind gewollte
//                       Endlosschleifen und bleiben still (dafür infinite-loop).
//                       Konstanten aus der Option switchConstants, Konstanten in
//                       einem Zweig von {$IF…} und solche aus anderen Units gelten
//                       als unbekannt. Korrektur bei if: toten Zweig entfernen
//                       bzw. die Bedingung entfernen (Zweig bleibt).
//   infinite-loop       while mit immer wahrer bzw. repeat mit immer falscher
//                       Bedingung ohne Ausgang im Rumpf (#1042): kein Break (in
//                       verschachtelten Schleifen zählt es nicht), Exit, raise,
//                       goto, Halt, Abort oder RunError, kein Aufruf einer
//                       Routine der Datei, die eine Ausnahme auslöst bzw. das
//                       Programm beendet, und keine Prüfung von Terminated (dafür
//                       thread-loop-without-terminated). Anonyme Methoden im
//                       Rumpf zählen nicht. Steht die Schleife im try-Teil eines
//                       try … except derselben Routine, endet sie gewollt über
//                       eine Ausnahme (lesen bis EJsonRpcTransportClosed) und
//                       bleibt still. Aktion: Sprung zum Schleifenkopf.
//   loop-condition-unchanged
//                       Keine Variable der while- bzw. until-Bedingung ändert sich
//                       im Rumpf (#1043): typisch das vergessene Inc(I). Gemeldet
//                       nur, wenn jede Variable der Bedingung eine lokale Variable
//                       bzw. ein Wertparameter der Routine ist und mindestens eine
//                       direkt (nicht nur über X.Eigenschaft) vorkommt. Still bei
//                       Aufrufen in der Bedingung, Feldern, globalen Variablen,
//                       var-/out-Parametern, Terminated, with im Rumpf, Ausgängen
//                       (wie infinite-loop), Warteschleifen (Sleep, ProcessMessages
//                       …), Aufrufen lokaler Routinen und Variablen, die eine
//                       anonyme Methode erfasst. Als Änderung gilt: Zuweisung,
//                       Argument eines Aufrufs (var möglich), X.Methode bzw. jeder
//                       Zugriff X.Name im Rumpf, @X und for X; über X[…] nur, wenn
//                       die Bedingung X[…] liest.
//   redundant-jump      Exit als letzte Anweisung einer Routine bzw. anonymen
//                       Methode und Continue als letzte Anweisung eines
//                       Schleifenrumpfs (#1141, Stil): Sie ändern den Ablauf nicht.
//                       Continue zählt auch im letzten Zweig eines if am Ende des
//                       Rumpfs (then nur ohne else; then Continue else … ist ein
//                       Wächter der Kette) und in begin … end. Still: Exit(Wert), Exit in
//                       inneren Blöcken (if, try, case), Sprünge in try … finally
//                       bzw. try … except, Anweisungen mit Marke und Rümpfe mit
//                       bedingten Direktiven. Korrektur „Anweisung entfernen“,
//                       wenn die Anweisung in einem begin … end steht.
//   loop-runs-at-most-once
//                       Jeder Weg durch den Rumpf einer for-, for-in-, while- oder
//                       repeat-Schleife endet mit Exit, Break, raise, Halt, Abort,
//                       RunError, ExitProcess oder dem Aufruf einer Routine der
//                       Datei, die auf jedem Weg eine Ausnahme auslöst (#1131):
//                       Die Schleife läuft höchstens einmal. Ein Weg zählt als
//                       Sprung bei if mit else und beiden Zweigen, case mit else
//                       und allen Zweigen, try … finally mit try- oder
//                       finally-Teil, try … except mit try-Teil und jedem
//                       Behandler. Still bei
//                       Continue dieser Schleife, goto bzw. Marken und bedingten
//                       Direktiven im Rumpf (der Baum enthält alle Zweige); ein
//                       Break innerer Schleifen zählt nicht, TMonitor.Exit(…)
//                       ist kein Sprung. Option allowFirstElement: for-in, in
//                       dem keine Bedingung die Schleifenvariable liest („erstes
//                       Element holen“), bleibt still. Keine Korrektur, die Absicht ist unklar; steht der
//                       Sprung direkt hinter einem if ohne else, fragt die
//                       Meldung, ob er in den if-Zweig gehört.

interface

uses
  Rules.Registry;

procedure RegisterConditionRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Contract,
  Rules.Derived,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Rules.Builtin.Conditions.Values,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.Conditions.ConstantCondition,
  Rules.Builtin.Conditions.InfiniteLoop,
  Rules.Builtin.Conditions.LoopConditionUnchanged,
  Rules.Builtin.Conditions.RedundantJump,
  Rules.Builtin.Conditions.LoopRunsAtMostOnce,
  Rules.Builtin.Conditions.Shared;

procedure RegisterConditionRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TConstantConditionRule.Create);
  ARegistry.Register(TInfiniteLoopRule.Create);
  ARegistry.Register(TLoopConditionUnchangedRule.Create);
  ARegistry.Register(TRedundantJumpRule.Create);
  ARegistry.Register(TLoopRunsAtMostOnceRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Conditions', cTexts);

end.
