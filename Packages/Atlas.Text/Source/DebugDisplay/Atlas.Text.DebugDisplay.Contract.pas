/// <summary>Werttypen der eigenen Wertdarstellung beim Debuggen (#854) für Verträge (#3093): woher eine Regel stammt.
/// Die Logik steht in Atlas.Text.DebugDisplay, das den Typ unter demselben Namen weiterreicht.</summary>
unit Atlas.Text.DebugDisplay.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Woher eine Regel stammt: Kommentar, Attribut oder Projektdatei .atlas.</summary>
  TDebugDisplayOrigin = (Comment, Attribute, Project);
{$SCOPEDENUMS OFF}

implementation

end.
