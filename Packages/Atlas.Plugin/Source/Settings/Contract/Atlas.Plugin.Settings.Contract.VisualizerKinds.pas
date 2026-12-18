/// <summary>Werttypen der Visualisierer für Verträge: Arten und Auswertungsstufe.</summary>
/// <remarks>
/// Werttypen der Visualisierer (#835) für Verträge (#3093): Arten und Auswertungsstufe. Grenzen, Namen und Lesen der
/// Einstellungen stehen in Atlas.Plugin.Settings.VisualizerKinds, das die Typen unter denselben Namen weiterreicht.
/// </remarks>
unit Atlas.Plugin.Settings.Contract.VisualizerKinds;

interface

type
  {$SCOPEDENUMS ON}
  TAtlasVisualizerKind = (Lists, Dictionaries, DataSets, Bytes, Json, Colors, Guid, Geometry, Graphics);
  /// <summary>Wie weit Atlas für einen Wert auswerten darf (debug.visualizers.evaluation): nur Felder, auch Getter
  /// von Eigenschaften, auch Funktionsaufrufe.</summary>
  TAtlasVisualizerEvaluation = (Fields, Properties, Calls);
  {$SCOPEDENUMS OFF}

  TAtlasVisualizerKinds = set of TAtlasVisualizerKind;

implementation

end.
