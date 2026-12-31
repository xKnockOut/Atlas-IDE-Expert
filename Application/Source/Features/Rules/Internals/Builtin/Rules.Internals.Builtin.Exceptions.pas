/// <summary>Regeln zum Auslösen, Fangen und Weitergeben von Ausnahmen.</summary>
/// <remarks>
/// Exception-Regeln (#277, abgetrennt aus #57):
///   generic-exception-raised    raise Exception.Create(…) statt einer eigenen Klasse
///   catch-all-without-raise     on E: Exception do bzw. except ohne on (nicht leer, das meldet empty-except)
///                               ohne raise; nur für Bibliothekscode und Code mit eigener Fehlermeldung,
///                               deshalb Standard aus und über Profile/Pfadregeln einzuschalten (#146);
///                               still im äußeren Handler von TThread.Execute und in Blöcken, die eine
///                               Routine aus der Option reporters aufrufen (TAtlasGuard.*, *Logger.Error)
///   exception-freed             Exception-Objekt nach raise bzw. im Handler zusätzlich freigegeben
///   exception-in-destructor     raise in einem Destruktor, das kein except im Destruktor abfängt (#927)
///   except-handler-order        on-Handler, der nie erreicht wird, weil ein früherer die Klasse schon fängt (#957)
///   reraise-exception-object    raise E im Handler statt raise; (#958)
///   reraise-outside-handler     raise; ohne Argument außerhalb eines except-Blocks (#985, wie E2145,
///                               Gruppe Compiler vorab). Routinen und anonyme Methoden beginnen neu; in einer
///                               anonymen Methode innerhalb eines except bleibt die Regel still, ebenso in
///                               Routinen, in denen der Parser einen Fehler meldet.
///   inherited-constructor-after-try  try im Konstruktor vor dem geerbten Konstruktor, Self noch nicht
///                               initialisiert (wie H2505, #1027); ergänzt missing-inherited. Zweige von
///                               {$IFDEF}, die sich ausschließen, zählen nicht gegeneinander
///   exception-rewrapped         raise X.Create(… E.Message …) im Handler verliert Klasse und Aufrufstapel von E
///                               (#3919); still bei RaiseOuterException, E als Argument oder Protokollaufruf.
///                               Ist X = Exception, nennt die Meldung beides und ersetzt die von
///                               generic-exception-raised
/// Der leere except-Block bleibt bei empty-except (#56).
/// </remarks>
unit Rules.Internals.Builtin.Exceptions;

interface

uses
  Rules.Internals.Registry;

/// <summary>Registriert die Exception-Regeln.</summary>
procedure RegisterExceptionRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin.Concurrency.ThreadExecute,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Exceptions.GenericExceptionRaised,
  Rules.Internals.Builtin.Exceptions.CatchAllWithoutRaise,
  Rules.Internals.Builtin.Exceptions.ExceptionInDestructor,
  Rules.Internals.Builtin.Exceptions.ExceptHandlerOrder,
  Rules.Internals.Builtin.Exceptions.ReraiseOutsideHandler,
  Rules.Internals.Builtin.Exceptions.InheritedConstructorAfterTry,
  Rules.Internals.Builtin.Exceptions.ExceptionObjects,
  Rules.Internals.Builtin.Exceptions.Rewrapped,
  Rules.Internals.Builtin.Exceptions.Shared;

procedure RegisterExceptionRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TGenericExceptionRaisedRule.Create);
  ARegistry.Register(TCatchAllWithoutRaiseRule.Create);
  ARegistry.Register(TExceptionFreedRule.Create);
  ARegistry.Register(TExceptionInDestructorRule.Create);
  ARegistry.Register(TExceptHandlerOrderRule.Create);
  ARegistry.Register(TReraiseExceptionObjectRule.Create);
  ARegistry.Register(TReraiseOutsideHandlerRule.Create);
  ARegistry.Register(TInheritedConstructorAfterTryRule.Create);
  ARegistry.Register(TExceptionRewrappedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Exceptions', cTexts);

end.
