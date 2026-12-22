/// <summary>Vertrag zwischen Base und den Modulen: eine Funktion mit eigenem Takt, die sich bremsen lässt.</summary>
/// <remarks>
/// Vertrag der Hänger-Sicherung (#4009, Modulregel 6): Steht die IDE wiederholt in derselben Funktion, bittet Base sie
/// zuerst, weniger zu tun, und schaltet sie erst beim dritten Hänger ab. Wer einen Takt hat (Zeitgeber, regelmäßiges
/// Neulesen), stellt dafür über seinen IAtlasModuleScope je Funktion ein IAtlasThrottle bereit und fragt vor jedem
/// Durchgang nach dem geltenden Takt. Ohne Vertrag zählt Base nur und schaltet beim dritten Hänger ab. Base hält keinen
/// Verweis über das Abmelden hinaus: Es sucht den Vertrag bei jedem Hänger neu in der Registry. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Base.Foundation.Throttle;

interface

uses
  Atlas.Plugin.Diagnostics.Contract;

type
  /// <summary>Takt einer Funktion, den Base verlängern darf.</summary>
  IAtlasThrottle = interface
    ['{B1F0C7A2-5D3E-4E8B-9A64-2C7F81D05E39}']
    /// <summary>Funktion, deren Takt sich bremsen lässt; dieselbe, unter der ihre Arbeit über TAtlasGuard.Run läuft.
    /// </summary>
    function Feature: TAtlasFeature;
    /// <summary>Normaler Takt in ms (für die Meldung an den Benutzer).</summary>
    function NormalMs: Integer;
    /// <summary>Geltender Takt in ms: NormalMs ohne Bremse, sonst länger. Darauf stellt die Funktion ihren Zeitgeber
    /// vor jedem Durchgang.</summary>
    function TickMs: Integer;
    /// <summary>Der Abstand AMs im geltenden Takt: ohne Bremse AMs, sonst länger; für weitere Abstände
    /// derselben Funktion.</summary>
    function Stretched(AMs: Integer): Integer;
    /// <summary>Weniger tun; ALevel zählt ab 1, eine höhere Stufe bremst stärker. 0 ist der normale Takt.</summary>
    procedure Slow(ALevel: Integer);
    /// <summary>Wieder im normalen Takt.</summary>
    procedure Normal;
  end;

implementation

end.
