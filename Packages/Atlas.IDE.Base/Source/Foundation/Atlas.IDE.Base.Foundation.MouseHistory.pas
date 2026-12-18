/// <summary>Vertrag zwischen Modulen: Atlas-Fenster mit eigenem Verlauf für die Zurück- und Vor-Taste der
/// Maus.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#1889, Modulregeln 4 und 6): Atlas-Fenster mit
/// eigenem Verlauf (etwa die Issue-Vorschau) melden sich bei TAtlasMouseHistory
/// (Atlas.IDE.Base.Core.MouseHistory) an, damit die Zurück-/Vor-Taste der Maus in
/// ihnen deren Verlauf blättert statt im Code. Nur der Typ des Haken liegt hier.</remarks>
unit Atlas.IDE.Base.Foundation.MouseHistory;

interface

type
  /// <summary>AWindow liegt im eigenen Fenster: Verlauf vor (AForward) bzw. zurück blättern und True; sonst False.
  /// </summary>
  TAtlasMouseHistoryHandler = reference to function(AWindow: THandle; AForward: Boolean): Boolean;

implementation

end.
