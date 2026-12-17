/// <summary>Arten des Schrittfilters (#850) als Werttypen für Verträge (#3093): Contracts des Debuggers führen sie in
/// ihren Records. Namen, Muster und Prüfungen bleiben in Atlas.Text.StepFilter (dort auch als Alias).</summary>
unit Atlas.Text.StepFilter.Contract;

interface

type
  {$SCOPEDENUMS ON}
  TStepFilterKind = (Getters, Setters, Trivial, Operators, EmptyConstructors);
  {$SCOPEDENUMS OFF}

  TStepFilterKinds = set of TStepFilterKind;

implementation

end.
