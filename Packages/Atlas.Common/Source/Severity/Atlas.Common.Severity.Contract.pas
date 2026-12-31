/// <summary>Schweregrad und Beweislage: gemeinsame Begriffe von Konfiguration, Befunden und Prüfregeln.</summary>
/// <remarks>
/// Contract des Framework-Features Severity. Die Konfiguration nennt den Schweregrad einer Regel, Befunde tragen ihn;
/// weil beide Features einander sonst brauchten, stehen die Begriffe in keinem von beiden.</remarks>
unit Atlas.Common.Severity.Contract;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Schweregrad einer Prüfregel; Default = Vorgabe der Regel.</summary>
  TRuleSeverity = (Default, Off, Hint, Information, Warning, Error);

  /// <summary>Beweislage eines Regeltreffers; begrenzt den Schweregrad.</summary>
  TRuleConfidence = (Low, Medium, High);

implementation

end.
