/// <summary>Texte der Regel type-mismatch.</summary>
/// <remarks>
/// Texte der Regel type-mismatch aus Rules.Internals.Builtin.TypeMismatch (#3096).
/// </remarks>
unit Rules.Internals.Builtin.TypeMismatch.Texts;

interface

uses
  Rules.Internals.TypeCompatibility,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TTypeMismatchText = (Incompatible, MethodVsProc, ProcVsMethod, ParamList, IncStep, PtrArg, InvalidCast,
    VarParamTypes, IsNeedsClass, OperatorBinary, OperatorUnary, ReferenceParams, NotCalled, AddParens, Title,
    ReferenceTwins);

const
  cTexts: array[TTypeMismatchText] of TAtlasText = (
    (De: 'Inkompatible Typen: ''%s'' und ''%s'' (wie E2010).';
     En: 'Incompatible types: ''%s'' and ''%s'' (like E2010).'),
    (De: 'Inkompatible Typen: ''Methodenzeiger und reguläre Prozedur''; %s ist keine Methode eines Objekts (wie ' +
      'E2009).';
     En: 'Incompatible types: ''method pointer and regular procedure''; %s is not a method of an object (like E2009).'),
    (De: 'Inkompatible Typen: ''Reguläre Prozedur und Methodenzeiger''; %s ist eine Methode, der Typ hat kein of ' +
      'object (wie E2009).';
     En: 'Incompatible types: ''regular procedure and method pointer''; %s is a method, the type has no of object ' +
      '(like E2009).'),
    (De: 'Inkompatible Typen: ''Liste der Parameter ist unterschiedlich''; %s passt nicht zum prozeduralen Typ (wie ' +
      'E2009).';
     En: 'Incompatible types: ''parameter lists differ''; %s does not fit the procedural type (like E2009).'),
    (De: 'Inkompatible Typen: %s erwartet als Schrittweite eine Ganzzahl, %s ist %s (wie E2008).';
     En: 'Incompatible types: %s expects an integer as step, %s is %s (like E2008).'),
    (De: 'Inkompatible Typen: Ptr erwartet eine Adresse als Ganzzahl, %s ist %s (wie E2008).';
     En: 'Incompatible types: Ptr expects an address as integer, %s is %s (like E2008).'),
    (De: 'Ungültige Typumwandlung: %s nach %s (wie E2089).'; En: 'Invalid typecast: %s to %s (like E2089).'),
    (De: 'Die Typen der tatsächlichen und formalen var-Parameter müssen übereinstimmen: %s und %s (wie E2033).';
     En: 'Types of actual and formal var parameters must be identical: %s and %s (like E2033).'),
    (De: 'Der Operator is braucht rechts eine Klasse; %s ist keine (wie E2015).';
     En: 'The operator is needs a class on the right; %s is none (like E2015).'),
    (De: 'Der Operator %s ist auf %s und %s nicht anwendbar (wie E2015).';
     En: 'The operator %s is not applicable to %s and %s (like E2015).'),
    (De: 'Der Operator %s ist auf %s nicht anwendbar (wie E2015).';
     En: 'The operator %s is not applicable to %s (like E2015).'),
    (De: 'Inkompatible Typen: ''%s'' und ''Procedure''; die Parameter von %s passen nicht zur Methodenreferenz ' +
      '(Zahl, const/var/out oder Typ, wie E2010).';
     En: 'Incompatible types: ''%s'' and ''Procedure''; the parameters of %s do not fit the method reference ' +
      '(count, const/var/out or type, like E2010).'),
    (De: 'Inkompatible Typen: ''%s'' und ''Procedure''; %s liefert %s, ohne () steht der Name aber für die ' +
      'Funktion selbst (wie E2010).';
     En: 'Incompatible types: ''%s'' and ''Procedure''; %s returns %s, but without () the name stands for the ' +
      'function itself (like E2010).'),
    (De: '() ergänzen'; En: 'Add ()'),
    (De: 'Inkompatible Typen'; En: 'Incompatible types'),
    (De: 'Inkompatible Typen: ''%s'' und ''%s''; zwei Methodenreferenztypen sind unter Delphi 12 auch bei ' +
      'gleicher Signatur verschiedene Typen (wie E2010).';
     En: 'Incompatible types: ''%s'' and ''%s''; under Delphi 12 two method reference types are distinct types ' +
      'even with the same signature (like E2010).'));

{$SCOPEDENUMS OFF}

implementation

uses
  System.SysUtils;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.TypeMismatch.Texts', cTexts);

end.
