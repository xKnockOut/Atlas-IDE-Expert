/// <summary>Aufzählungen der Einstellungen, die Verträge anderer Features in ihren Typen führen.</summary>
/// <remarks>
/// Aufzählungen der Einstellungen, die Contracts anderer Features in ihren Typen führen (#3093): Contracts dürfen
/// fremde Features nur über deren Contract sehen. Die Root-Units der Einstellungen führen sie als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Settings.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Arten neu zugewiesener Variablen (highlight.reassigned.targets, #712).</summary>
  TAtlasReassignedTarget = (Locals, LoopVars, ValueParams, VarParams, Fields);
  /// <summary>Art der Linie unter neu zugewiesenen Variablen (highlight.reassigned.style).</summary>
  TAtlasReassignedStyle = (Dotted, Solid, Wavy);
{$SCOPEDENUMS OFF}
  TAtlasReassignedTargets = set of TAtlasReassignedTarget;

implementation

end.
