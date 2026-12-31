/// <summary>Regeln für Compilerdirektiven.</summary>
/// <remarks>
/// Regeln für Direktiven (#909):
///   compiler-warnings-disabled        (#972, Gruppe Robustheit und Muster)
///                                     {$WARNINGS OFF}, {$HINTS OFF}, {$WARN X
///                                     OFF}, {$R-}, {$Q-} und die langen Formen
///                                     ohne spätere Wiederherstellung (ON, +,
///                                     DEFAULT, ERROR oder {$POPOPT}); ein
///                                     Gegenstück im anderen Zweig desselben
///                                     {$IF} ist gewollt. Option allow.
/// Gruppe Compiler vorab:
///   conditional-directive-unbalanced  Bedingte Direktiven unvollständig oder
///                                     unbekannt (#989): {$IF…} ohne {$ENDIF}
///                                     (E2095, E2280), {$ELSE}/{$ENDIF} ohne
///                                     Gegenstück (E2279), fehlendes oder
///                                     ungültiges Symbol (E2173), unbekannte
///                                     Direktive oder {$WARN}-Bezeichner (E1030,
///                                     vor Delphi 13 W1030),
///                                     {$POPOPT}/{$PUSHOPT} ohne Gegenstück
///                                     (W1078, W1079), ungültiger Wert für
///                                     {$ALIGN} (E2573).
///   directive-typo                    Unbekanntes Wort an der Stelle einer
///                                     Direktive nach einem Routinenkopf
///                                     (overide;) bzw. nach einer Property
///                                     (defualt;), mit Vorschlag (E2070, #1068).
///   compiler-directive-invalid        Compileranweisungen, die dcc ablehnt oder
///                                     selbst meldet (#1379): {$MESSAGE WARN|HINT}
///                                     (W1054, H1054), {$WEAKPACKAGEUNIT ON} mit
///                                     {$DENYPACKAGEUNIT ON} (E2222),
///                                     {$DESIGNONLY}/{$RUNONLY} in einer Unit
///                                     (E2224), {$OBJTYPENAME} an einem Alias
///                                     (E2560), {$CODEPAGE} über 65535 (E1030),
///                                     fehlende Datei aus {$I} (F1026) bzw. {$R}
///                                     (E1026), Include-Datei, die sich über
///                                     unbedingte {$I} selbst einbindet (E2245).
///
/// Die Regel liest die Direktiven-Token des ganzen Textes, auch in inaktiven
/// Zweigen; dort zählt Delphi die Verschachtelung ebenfalls. Unbekannte Namen prüft sie nicht in Zweigen, deren
/// Bedingung FPC abfragt ({$IFDEF FPC}{$MODE DELPHI}{$ENDIF}), in Programmen mit {$MODE} außerhalb jedes bedingten
/// Zweigs (nur für Free Pascal) und in Zweigen, die unter den Defines des Projekts
/// nicht gelten (TRuleContext.InactiveRanges); dort prüft sie auch {$DEFINE}, {$UNDEF}, {$ALIGN}, {$WARN} und Schalter
/// nicht. In anderen bedingten Zweigen meldet sie sie mit niedriger Konfidenz, weil dcc sie in nicht geltenden Zweigen
/// überspringt. {$PUSHOPT}/{$POPOPT} prüft sie nur, wenn keines davon
/// in einem bedingten Zweig steht.
///
/// compiler-directive-invalid prüft nur Direktiven außerhalb bedingter Zweige:
/// Welcher Zweig gilt, weiß die Regel nicht, und dcc meldet nur aus geltenden.
/// Dateien sucht sie neben der Unit (TRuleContext.FileExists) und über die
/// Suchpfade des Projekts (IUnitLookup.FindFile); ohne sichere Aussage
/// schweigt sie. {$R Name.res Name.rc}, Formulare und Masken ({$R *.res}) prüft
/// sie nicht, ebenso keine .res, neben der eine .rc gleichen Namens liegt (die
/// IDE übersetzt sie vor dem Compiler). {$MESSAGE} ohne Art und mit ERROR/FATAL
/// ist noch nicht mit dcc abgeglichen und bleibt still.
///
/// directive-typo liest die Directive-Knoten des Syntaxbaums: Der Parser legt
/// sie auch für unbekannte Wörter mit ';' dahinter an. Methodenzuordnungen
/// (procedure IFoo.Bar = Baz;) übergeht sie (#1325). In Zweigen, deren
/// Bedingung FPC abfragt, bleibt sie still (FPC kennt weitere Direktiven wie
/// nostackframe).
/// </remarks>
unit Rules.Internals.Builtin.Directives;

interface

uses
  System.SysUtils,
  Rules.Internals.Registry;

/// <summary>Trägt die Regeln TConditionalDirectiveUnbalancedRule, TDirectiveTypoRule, TCompilerWarningsDisabledRule und
/// TCompilerDirectiveInvalidRule in ARegistry ein.</summary>
procedure RegisterDirectiveRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Directives.Unbalanced,
  Rules.Internals.Builtin.Directives.Typo,
  Rules.Internals.Builtin.Directives.WarningsDisabled,
  Rules.Internals.Builtin.Directives.Invalid,
  Rules.Internals.Builtin.Directives.Shared;

procedure RegisterDirectiveRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TConditionalDirectiveUnbalancedRule.Create);
  ARegistry.Register(TDirectiveTypoRule.Create);
  ARegistry.Register(TCompilerWarningsDisabledRule.Create);
  ARegistry.Register(TCompilerDirectiveInvalidRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Directives', cTexts);

end.
