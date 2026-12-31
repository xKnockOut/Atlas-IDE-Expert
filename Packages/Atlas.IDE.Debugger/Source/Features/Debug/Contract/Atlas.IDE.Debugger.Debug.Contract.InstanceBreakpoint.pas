/// <summary>Haltepunkt nur für ein Objekt als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// Haltepunkt nur für dieses Objekt (#839) als Datentypen und Verträge für Logik und Hosting (#3093). Bedingungen
/// bauen und lesen rechnet Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint; das Hosting erreicht das über
/// IAtlasInstanceBreakpointLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

const
  /// <summary>Adresse des Objekts im angehaltenen Programm.</summary>
  cAtlasInstanceSelfAddressExpression = 'Pointer(Self)';
  /// <summary>Felder des Objekts im angehaltenen Programm (roh).</summary>
  cAtlasInstanceSelfExpression = 'Self,r';

type
  {$SCOPEDENUMS ON}
  /// <summary>Antwort auf „Durch Feldbedingung ersetzen“: keine gemerkten Felder zum Objekt, Feld gewählt,
  /// abgebrochen.</summary>
  TAtlasOrphanAnswer = (NoFields, Chosen, Cancelled);
  {$SCOPEDENUMS OFF}

  /// <summary>Logik von „Haltepunkt nur für dieses Objekt“ für das Hosting.</summary>
  IAtlasInstanceBreakpointLogic = interface
    ['{15405265-2177-44BC-B992-EB920A9D086C}']
    /// <summary>Adresse aus dem Ergebnis des Debuggers; False für nil, 0 und alles andere.</summary>
    function TryParseAddress(const AValue: string; out AAddress: UInt64): Boolean;
    /// <summary>„$0A3F1C20“: mindestens acht Stellen, groß.</summary>
    function AddressText(AAddress: UInt64): string;
    /// <summary>Feldbedingung „Nr = 4711“ aus Feld und Wert.</summary>
    function FieldCondition(const AField, AValue: string): string;
    /// <summary>Bedingungen mit „and“ verbinden, ohne Doppel.</summary>
    function Combine(const AExisting, AAdded: string): string;
    /// <summary>Bedingung AExisting auf das Objekt an AAddress einschränken.</summary>
    function RestrictToObject(const AExisting: string; AAddress: UInt64): string;
    /// <summary>Enthält die Bedingung einen Adressteil?</summary>
    function HasAddressCondition(const ACondition: string): Boolean;
    /// <summary>Adressen der Adressteile in ACondition.</summary>
    function Addresses(const ACondition: string): TArray<UInt64>;
    /// <summary>ACondition ohne Adressteile; '' wenn nichts übrig bleibt.</summary>
    function WithoutAddress(const ACondition: string): string;
    /// <summary>Adressteile der Bedingung durch die Feldbedingung ersetzen.</summary>
    function ReplaceAddress(const ACondition, AFieldCondition: string): string;
    /// <summary>Bedingung ACondition nach „Durch Feldbedingung ersetzen“ mit der Antwort AAnswer: Adressteile durch
    /// AFieldCondition ersetzt, ohne gemerkte Felder entfernt, nach Abbrechen unverändert.</summary>
    function ResolveAddress(const ACondition: string; AAnswer: TAtlasOrphanAnswer;
      const AFieldCondition: string): string;
    /// <summary>Hat die Routine um ALine (ab 0) ein Self?</summary>
    function RoutineHasSelf(const ALines: TArray<string>; ALine: Integer): Boolean;
    /// <summary>Felder mit einfachem Wert aus dem Ergebnis von cAtlasInstanceSelfExpression.</summary>
    function FieldChoices(const ASelfValue: string): TAtlasEvalParts;
  end;

implementation

end.
