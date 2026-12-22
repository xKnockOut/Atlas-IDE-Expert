/// <summary>Bremsen der Designer-Leiste und ihrer andockbaren Fenster als Vertrag des Features.</summary>
/// <remarks>
/// Takte des Designers für die Hänger-Sicherung (#4009): Die Shell des Moduls legt je Funktion eine Bremse an, meldet
/// sie bei Base an und reicht diesen Satz an die Leiste weiter. Leiste und Fenster stellen ihren Zeitgeber vor jedem
/// Durchgang auf den geltenden Takt.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Throttles;

interface

uses
  Atlas.IDE.Base.Foundation.Throttle;

type
  /// <summary>Bremsen je Funktion des Designers; alle belegt.</summary>
  TAtlasDesignerThrottles = record
    /// <summary>Designer-Leiste.</summary>
    Bar: IAtlasThrottle;
    /// <summary>Fenster „Atlas-Struktur“.</summary>
    Structure: IAtlasThrottle;
    /// <summary>Fenster „Ereignis-Karte“.</summary>
    EventMap: IAtlasThrottle;
  end;

implementation

end.
