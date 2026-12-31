/// <summary>Haltepunkt nur für ein Objekt als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// Haltepunkt nur für dieses Objekt (#839) als Datentypen und Verträge für Logik und Hosting (#3093). Bedingungen
/// bauen und lesen rechnet Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint; das Hosting erreicht das über
/// IAtlasInstanceBreakpointLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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

  /// <summary>Logik von „Haltepunkt nur für dieses Objekt“ für das Hosting.</summary>
  IAtlasInstanceBreakpointLogic = interface
    ['{15405265-2177-44BC-B992-EB920A9D086C}']
    /// <summary>Adresse aus dem Ergebnis des Debuggers; False für nil, 0 und alles andere.</summary>
    function TryParseAddress(const AValue: string; out AAddress: UInt64): Boolean;
    /// <summary>„$0A3F1C20“: mindestens acht Stellen, groß.</summary>
    function AddressText(AValue: UInt64): string;
    /// <summary>Feldbedingung „Nr = 4711“ aus Feld und Wert.</summary>
    function FieldCondition(const AFirst, ASecond: string): string;
    /// <summary>Bedingungen mit „and“ verbinden, ohne Doppel.</summary>
    function Combine(const AFirst, ASecond: string): string;
    /// <summary>Bedingung AExisting auf das Objekt an AAddress einschränken.</summary>
    function RestrictToObject(const AExisting: string; AAddress: UInt64; AStyle: TAtlasInstanceStyle): string;
    /// <summary>Enthält die Bedingung einen Adressteil?</summary>
    function HasAddressCondition(AValue: string): Boolean;
    /// <summary>Adressen der Adressteile in ACondition.</summary>
    function Addresses(AValue: string): TArray<UInt64>;
    /// <summary>ACondition ohne Adressteile; '' wenn nichts übrig bleibt.</summary>
    function WithoutAddress(AValue: string): string;
    /// <summary>Adressteile der Bedingung durch die Feldbedingung ersetzen.</summary>
    function ReplaceAddress(const AFirst, ASecond: string): string;
    /// <summary>Hat die Routine um ALine (ab 0) ein Self?</summary>
    function RoutineHasSelf(const ALines: TArray<string>; ALine: Integer): Boolean;
    /// <summary>Felder mit einfachem Wert aus dem Ergebnis von cAtlasInstanceSelfExpression.</summary>
    function FieldChoices(AValue: string): TAtlasEvalParts;
  end;

implementation

end.
