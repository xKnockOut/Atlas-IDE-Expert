/// <summary>Haltepunkt nur für ein Objekt als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// Haltepunkt nur für dieses Objekt (#839) als Datentypen und Verträge für Logik und Hosting (#3093). Bedingungen
/// bauen und lesen rechnet Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint; das Hosting erreicht das über
/// TAtlasInstanceBreakpointLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

const
  /// <summary>Adresse des Objekts im angehaltenen Programm.</summary>
  cAtlasInstanceSelfAddressExpression = 'Pointer(Self)';
  /// <summary>Felder des Objekts im angehaltenen Programm (roh).</summary>
  cAtlasInstanceSelfExpression = 'Self,r';

type
  {$SCOPEDENUMS ON}
  /// <summary>Schreibweise der Adressbedingung. Pointer: Vorgabe; NativeUInt: falls ein Debugger den
  /// Zeigervergleich nicht auswertet.</summary>
  TAtlasInstanceStyle = (Pointer, NativeUInt);
  {$SCOPEDENUMS OFF}

  /// <summary>Adresse aus dem Ergebnis des Debuggers; False für nil, 0 und alles andere.</summary>
  TAtlasInstanceTryParseAddress = reference to function(const AValue: string; out AAddress: UInt64): Boolean;
  /// <summary>Bedingung AExisting auf das Objekt an AAddress einschränken.</summary>
  TAtlasInstanceRestrict = reference to function(const AExisting: string; AAddress: UInt64;
    AStyle: TAtlasInstanceStyle): string;
  /// <summary>Text aus zwei Texten (Bedingungen verbinden, Feldbedingung bauen, Adressteil ersetzen).</summary>
  TAtlasInstanceTextOf = reference to function(const AFirst, ASecond: string): string;
  /// <summary>Hat die Routine um ALine (ab 0) ein Self?</summary>
  TAtlasInstanceRoutineHasSelf = reference to function(const ALines: TArray<string>; ALine: Integer): Boolean;

  /// <summary>Logik von „Haltepunkt nur für dieses Objekt“ für das Hosting.</summary>
  TAtlasInstanceBreakpointLogic = record
    TryParseAddress: TAtlasInstanceTryParseAddress;
    /// <summary>„$0A3F1C20“: mindestens acht Stellen, groß.</summary>
    AddressText: TFunc<UInt64, string>;
    /// <summary>Feldbedingung „Nr = 4711“ aus Feld und Wert.</summary>
    FieldCondition: TAtlasInstanceTextOf;
    /// <summary>Bedingungen mit „and“ verbinden, ohne Doppel.</summary>
    Combine: TAtlasInstanceTextOf;
    RestrictToObject: TAtlasInstanceRestrict;
    HasAddressCondition: TFunc<string, Boolean>;
    Addresses: TFunc<string, TArray<UInt64>>;
    WithoutAddress: TFunc<string, string>;
    /// <summary>Adressteile der Bedingung durch die Feldbedingung ersetzen.</summary>
    ReplaceAddress: TAtlasInstanceTextOf;
    RoutineHasSelf: TAtlasInstanceRoutineHasSelf;
    /// <summary>Felder mit einfachem Wert aus dem Ergebnis von cAtlasInstanceSelfExpression.</summary>
    FieldChoices: TFunc<string, TAtlasEvalParts>;
  end;

implementation

end.
