/// <summary>Was der Vertrag „Adresse eines Issues“ (Base) vom Tracker braucht.</summary>
/// <remarks>
/// Issue-Links in Begründungen (#1123): was der Vertrag Atlas.IDE.Base.Foundation.IssueLinks vom Tracker braucht.
/// Umgesetzt in Atlas.IDE.Tracker.Issues.Internals.IssueLinks, für Base erfüllt von
/// Atlas.IDE.Tracker.Adapters.IssueLinks.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.IssueLinks;

interface

type
  /// <summary>Adressen von Issues, wie das Feature Issues sie anbietet.</summary>
  IAtlasTrackerIssueLinks = interface
    ['{C2D94F16-0E7B-4A35-B8D3-61F5A9037E2C}']
    /// <summary>Adresse des Issues AKey im Tracker des aktuellen Projekts; '' ohne Tracker. Ohne Netz.</summary>
    function Url(const AKey: string): string;
  end;

implementation

end.
