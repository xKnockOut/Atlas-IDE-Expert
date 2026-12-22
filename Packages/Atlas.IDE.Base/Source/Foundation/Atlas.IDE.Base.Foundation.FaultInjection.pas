/// <summary>Vertrag, über den der Selbsttest Störungen in die laufende IDE gibt.</summary>
/// <remarks>
/// Nur das Modul Atlas.IDE.SelfTest stellt IAtlasFaultInjection bereit (#4013), und das liegt keinem Release bei. Base
/// hört auf die Registry und fragt den Vertrag nur, solange es ihn gibt; ohne ihn kosten die Einhängepunkte
/// (Atlas.Plugin.Diagnostics.FaultPoints) einen Vergleich und lösen nichts aus.
/// IAtlasServerFault geht den umgekehrten Weg: Base bietet an, den eigenen Serverprozess hart zu beenden, und lehnt das
/// ab, solange niemand Störungen auslöst.</remarks>
unit Atlas.IDE.Base.Foundation.FaultInjection;

interface

uses
  Atlas.Plugin.Diagnostics.Contract.Faults;

type
  /// <summary>Vorrat an Störungen (stellt der Selbsttest).</summary>
  IAtlasFaultInjection = interface
    ['{3F4FE182-2E07-423F-BA70-F2076825E731}']
    /// <summary>Nimmt die nächste fällige Störung der Art AKind für AName (Funktion oder Quelle, '' beim Server);
    /// False ohne. Aus jedem Thread; kehrt sofort zurück und wirft nie.</summary>
    function Take(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean;
  end;

  /// <summary>Den Server hart beenden (stellt Base).</summary>
  IAtlasServerFault = interface
    ['{F4329634-D3D6-4337-8885-8F6C3AECD976}']
    /// <summary>Beendet den Prozess des Servers, den diese IDE gestartet hat, ohne Vorwarnung. False und der Grund in
    /// AError, wenn keiner läuft oder kein IAtlasFaultInjection angemeldet ist. Nur im Hauptthread.</summary>
    function KillServer(out AError: string): Boolean;
    /// <summary>Hat Atlas den Server seit dem letzten KillServer neu gestartet? False, solange er nie beendet wurde.
    /// </summary>
    function Restarted: Boolean;
  end;

implementation

end.
