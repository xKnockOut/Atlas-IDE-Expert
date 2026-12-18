/// <summary>Anmeldung mit Besitzer für Base und Module: Wer etwas anmeldet, löst es über die zurückgegebene Anmeldung
/// wieder.</summary>
/// <remarks>
/// Anmeldung mit Besitzer für Base und Module (#1455, Regel 4): Wer etwas anmeldet (Hörer, Beitrag, Teil einer
/// Einstellungsseite), bekommt eine IAtlasRegistration zurück und löst die Anmeldung damit wieder. Umsetzung in
/// Atlas.Plugin.Registration.
/// </remarks>
unit Atlas.Plugin.Registration.Contract;

interface

type
  /// <summary>Eine Anmeldung mit Besitzer (Regel 4). Revoke löst sie; mehrfach aufrufbar, danach erreicht über
  /// diese Anmeldung kein Aufruf mehr den Besitzer.</summary>
  IAtlasRegistration = interface
    ['{955A70D5-92CA-4E1D-B41A-40BFCDFB9BB5}']
    /// <summary>Löst die Anmeldung; mehrfach aufrufbar, wirkt nur beim ersten Mal.</summary>
    procedure Revoke;
    /// <summary>Ist die Anmeldung gelöst?</summary>
    function IsRevoked: Boolean;
  end;

implementation

end.
