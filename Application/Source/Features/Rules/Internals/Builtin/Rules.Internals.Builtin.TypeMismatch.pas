/// <summary>Regel type-mismatch: inkompatible Typen schon beim Tippen.</summary>
/// <remarks>
/// Inkompatible Typen schon beim Tippen (#1369, Gruppe „Compiler vorab“, Stufe
/// T): Zuweisung, Argument, var-Parameter, Operator, Typumwandlung und
/// prozedurale Typen. Die Typen kommen aus TExpressionTypes (#689) und der
/// Namensauflösung über TTypedScope; gemeldet wird nur, wenn beide Seiten sicher
/// bekannt sind, ihre Deklarationen immer mit der Stelle übersetzt werden und
/// TTypeCompatibility die Kombination sicher ablehnt. Nicht strenger als dcc
/// (#1328): Records mit class operator, Variant, Zeiger, Teilbereiche,
/// Generics, überladene Routinen und with-Blöcke bleiben still.
///   type-mismatch
///                     - Zuweisung und Standardwert eines Parameters mit
///                       unverträglichem Typ: Integer := 'abc', TObject = 0,
///                       array[0..2] of Integer := nil, nil an einen Record
///                       ohne class operator (#3637, wie E2010); eine
///                       Prozedur ohne Ergebnis als Wert (wie E2010).
///                     - Argument eines Wertparameters bzw. Index einer
///                       Array-Property mit unverträglichem Typ (wie E2010),
///                       var-Argument mit anderem Typ als der Parameter (wie
///                       E2033); nur bei genau einer Routine ohne Überladungen.
///                     - Operator, der für einen Operanden nicht definiert ist:
///                       string - Char, Double div 2, not 'a', X is Integer,
///                       Record ohne class operator &lt;> nil (#3637, wie
///                       E2015); string + Integer und [1] + ['a'] (wie E2010).
///                     - Typumwandlung Byte(S) eines langen Strings in eine
///                       kleinere Ganzzahl und einer Gleitkommazahl in einen
///                       Ordinaltyp (wie E2089).
///                     - Inc/Dec mit einer Gleitkommazahl oder einem String als
///                       Schrittweite und Ptr(S) (wie E2008).
///                     - Routine an einen prozeduralen Typ mit anderer
///                       Parameterliste bzw. Methode an einen Typ ohne of object
///                       und umgekehrt (wie E2009); von Überladungen passt keine
///                       (wie E2010). Auch als Argument eines Parameters von
///                       prozeduralem Typ.
///                     - Routine an eine Methodenreferenz (reference to, auch
///                       generisch wie TFunc&lt;string, TArray&lt;string>>) mit anderer
///                       Zahl, Art (const, var, out) oder anderen Typen der
///                       Parameter (#1897, wie E2010), als Zuweisung und als
///                       Argument.
///                     - Parameterlose Funktion, deren Ergebnis genau den
///                       prozeduralen Typ des Ziels hat, ohne () zugewiesen oder
///                       übergeben (#1899, wie E2010): Delphi nimmt dann die
///                       Funktion selbst. Korrektur: () ergänzen. Auch als
///                       Argument einer Variablen, eines Felds oder einer
///                       Property von prozeduralem Typ (FOnTree(A, Refresh),
///                       #2309).
///                     - Variable, Parameter, Feld oder Property eines
///                       benannten Methodenreferenztyps an einen anderen
///                       benannten Methodenreferenztyp (TProc an
///                       TThreadProcedure): Delphi 12 nimmt das auch bei
///                       gleicher Signatur nicht an (wie E2010), Delphi 13 und
///                       FPC schon. Gemeldet wird nur bei verschiedenen
///                       Grundnamen; Aliase (TX = TProc) bleiben still.
///                     TProc, TFunc und TPredicate aus System.SysUtils und
///                     TThreadProcedure aus System.Classes gelten
///                     auch ohne RTL im Index (Cloud, CI; #2309), wenn die Unit
///                     des Typs dessen Unit einbindet und keine Unit
///                     dahinter einen gleichnamigen Typ deklarieren kann (jede
///                     ist im Index oder eine Unit von Embarcadero).
///                     Sonst keine Korrektur: Welche Seite falsch ist, weiß nur
///                     der Entwickler.
/// </remarks>
unit Rules.Internals.Builtin.TypeMismatch;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cTypeMismatchRuleId = 'type-mismatch';

type
  TTypeMismatchRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regel TTypeMismatchRule in ARegistry ein.</summary>
procedure RegisterTypeMismatchRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypeMismatch.Check,
  Rules.Internals.Builtin.TypeMismatch.Texts;

{ TTypeMismatchRule }
function TTypeMismatchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cTypeMismatchRuleId, TRuleSeverity.Error, cTexts[TTypeMismatchText.Title].Text);
end;

procedure TTypeMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TTypeMismatchCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mCheck := TTypeMismatchCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterTypeMismatchRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TTypeMismatchRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.TypeMismatch', cTexts);

end.
