/// <summary>Anmeldung der Migrationsregeln.</summary>
/// <remarks>
/// Anmeldung der Migrationsregeln (Gruppe „Migration“, "group:migration"):
///   Win64 (#112)          pointer-integer-cast, handle-as-integer, window-long-ptr, asm-without-win64
///                         (Rules.Internals.Builtin.Migration.Win64)
///   Unicode/ANSI (#117)   char-count-as-bytes, ansi-api-call (Rules.Internals.Builtin.Migration.Unicode)
///   Codepage (#4192)      codepage-char-constant (Rules.Internals.Builtin.Migration.CodePageChar)
/// Gemeinsames (inaktive Zweige, Plattformzweige, Typlisten) in Rules.Internals.Builtin.Migration.Shared.
/// </remarks>
unit Rules.Internals.Builtin.Migration;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Migrationsregeln in ARegistry an.</summary>
procedure RegisterMigrationRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Migration.Win64,
  Rules.Internals.Builtin.Migration.Unicode,
  Rules.Internals.Builtin.Migration.CodePageChar;

procedure RegisterMigrationRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TPointerIntegerCastRule.Create);
  ARegistry.Register(THandleAsIntegerRule.Create);
  ARegistry.Register(TWindowLongPtrRule.Create);
  ARegistry.Register(TAsmWithoutWin64Rule.Create);
  ARegistry.Register(TCharCountAsBytesRule.Create);
  ARegistry.Register(TAnsiApiCallRule.Create);
  ARegistry.Register(TCodePageCharConstantRule.Create);
end;

end.
