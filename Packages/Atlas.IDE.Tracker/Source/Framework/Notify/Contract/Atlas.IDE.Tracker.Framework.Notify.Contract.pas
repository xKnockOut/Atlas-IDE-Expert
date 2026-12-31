/// <summary>Wovon Atlas bei Issues meldet: die Teile von issues.notify.scope.</summary>
/// <remarks>
/// Nur Werttypen (#2435, #2461), damit der Vertrag des Issue-Trackers sie kennt; die Namen in der Einstellung liest und
/// schreibt Atlas.IDE.Tracker.Framework.Notify.Names.
/// </remarks>
unit Atlas.IDE.Tracker.Framework.Notify.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Ein Grund, ein Issue zu melden.</summary>
  TAtlasIssueNotifyPart = (
    /// <summary>Mir zugewiesen.</summary>
    Assigned,
    /// <summary>Von mir erstellt.</summary>
    Created,
    /// <summary>Von mir beobachtet (YouTrack Stern, GitHub „subscribed“).</summary>
    Starred,
    /// <summary>In einem Kommentar oder der Beschreibung mit @ erwähnt.</summary>
    Mentioned);
{$SCOPEDENUMS OFF}

  /// <summary>Gewählte Gründe; leer = nichts melden.</summary>
  TAtlasIssueNotifyParts = set of TAtlasIssueNotifyPart;

implementation

end.
