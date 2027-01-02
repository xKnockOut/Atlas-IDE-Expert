/// <summary>Gemeinsame Teile der Regeln für Generics.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.Generics (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Generics.Shared;

interface

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Ein Typparameter mit seinen Einschränkungen aus "&lt;T: class, constructor; U&gt;".</summary>
  TGenericParam = record
    Name: string;
    /// <summary>class, record, constructor in Kleinschreibung oder Typnamen wie geschrieben.</summary>
    Constraints: TArray<string>;
    /// <summary>Steht allein in seiner Gruppe (nicht "K, V: class").</summary>
    Single: Boolean;
    /// <summary>Offset (ab 0, relativ zum Anfang des gelesenen Texts) hinter dem letzten Zeichen der Gruppe.
    /// </summary>
    GroupEnd: Integer;
    /// <summary>Hat der Typparameter die Einschränkung AConstraint (Groß- und Kleinschreibung egal)?</summary>
    function Has(const AConstraint: string): Boolean;
    /// <summary>Einschränkungen, die Typen nennen (weder class noch record noch constructor).</summary>
    function TypeConstraints: TArray<string>;
  end;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TGenericsText = (ConstraintTitle, NoClassType, NoValueType, NoDefaultConstructor, NotSupported, NotCompatible,
    AddConstraint, NoConstructorConstraint, NoClassConstraint, InferTitle, ExplicitTypeArgs, MixedKinds, Number,
    StringFamily, UnknownFamily, LogicalFamily);

const
  cTexts: array[TGenericsText] of TAtlasText = (
    (De: 'Typargument verletzt eine Einschränkung'; En: 'Type argument violates a constraint'),
    (De: '%s ist kein Klassentyp; %s von %s verlangt class (wie E2511).';
     En: '%s is not a class type; %s of %s requires class (like E2511).'),
    (De: '%s ist kein Werttyp; %s von %s verlangt record (wie E2512).';
     En: '%s is not a value type; %s of %s requires record (like E2512).'),
    (De: '%s hat keinen parameterlosen Konstruktor; %s von %s verlangt constructor (wie E2513).';
     En: '%s has no parameterless constructor; %s of %s requires constructor (like E2513).'),
    (De: '%s unterstützt %s nicht; %s von %s verlangt %s (wie E2514).';
     En: '%s does not support %s; %s of %s requires %s (like E2514).'),
    (De: '%s ist nicht mit %s kompatibel; %s von %s verlangt %s (wie E2515).';
     En: '%s is not compatible with %s; %s of %s requires %s (like E2515).'),
    (De: 'Einschränkung ergänzen'; En: 'Add constraint'),
    (De: '%s hat keine constructor-Einschränkung; %s.Create ist nicht erlaubt (wie E2568).';
     En: '%s has no constructor constraint; %s.Create is not allowed (like E2568).'),
    (De: '%s hat keine class- oder Interface-Einschränkung; %s.%s ist nicht erlaubt (wie E2571).';
     En: '%s has no class or interface constraint; %s.%s is not allowed (like E2571).'),
    (De: 'Typargumente lassen sich nicht ableiten'; En: 'Type arguments cannot be inferred'),
    (De: '%s braucht ausdrückliche Typargumente (%s<…>): %s kommt in keinem Parameter vor und lässt sich nicht ' +
      'ableiten (wie E2531).';
     En: '%s needs explicit type arguments (%s<…>): %s occurs in no parameter and cannot be inferred (like E2531).'),
    (De: '%s von %s lässt sich nicht ableiten: Die Argumente sind verschiedener Art (%s und %s); Typargument ' +
      'ausdrücklich angeben, z. B. %s<…> (wie E2532).';
     En: '%s of %s cannot be inferred: the arguments are of different kinds (%s and %s); specify the type argument ' +
      'explicitly, e.g. %s<…> (like E2532).'),
    (De: 'Zahl'; En: 'number'),
    (De: 'Zeichenkette'; En: 'string'),
    (De: '?'; En: '?'),
    (De: 'Boolean'; En: 'Boolean'));

{$SCOPEDENUMS OFF}

const
  cKeywords: array[0..2] of string = ('class', 'record', 'constructor');

implementation

uses
  System.StrUtils;

{ TGenericParam }
function TGenericParam.Has(const AConstraint: string): Boolean;
begin
  Result := MatchText(AConstraint, Constraints);
end;

function TGenericParam.TypeConstraints: TArray<string>;
var
  mConstraint: string;
begin
  Result := nil;
  for mConstraint in Constraints do
  begin
    if not MatchText(mConstraint, cKeywords) then
    begin
      Result := Result + [mConstraint];
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Generics.Shared', cTexts);

end.
