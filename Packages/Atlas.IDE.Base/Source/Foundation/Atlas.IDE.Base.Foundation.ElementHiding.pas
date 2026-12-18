/// <summary>Vertrag zwischen Base und den Editor-Funktionen: „Ausblenden …“ an einer Einstellung.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2935): „Ausblenden …“ an einer Einstellung
/// (#628). Die Editor-Funktionen stellen IAtlasElementHiding bereit, solange das Ausblenden läuft; Base und andere
/// Module (Willkommensseite) fragen über TAtlasIdeHost.HideSetting danach. Ohne Anmeldung bietet niemand das Menü an.
/// Nur Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.ElementHiding;

interface

uses
  System.Types;

type
  /// <summary>Stellen die Editor-Funktionen bereit: Menü „Ausblenden …“ für eine Einstellung. Nur im Hauptthread.
  /// </summary>
  IAtlasElementHiding = interface
    ['{FD1D0461-872A-4DAE-9348-4DD1B187661F}']
    /// <summary>Menü zum Ausblenden des Elements mit Einstellung AKey an APoint (Bildschirm) zeigen; False, wenn
    /// es kein solches Element gibt.</summary>
    function HideSetting(const AKey: string; const APoint: TPoint): Boolean;
  end;

implementation

end.
