/// <summary>Was der Vertrag Arbeitsstand je Issue (Base) vom Tracker braucht.</summary>
/// <remarks>
/// Arbeitsstand je Issue (#2052): was der Vertrag Atlas.IDE.Base.Foundation.IssueWork vom Tracker braucht.
/// Umgesetzt in Atlas.IDE.Tracker.Issues.Internals.IssueWorkStatus, für Base erfüllt von
/// Atlas.IDE.Tracker.Adapters.IssueWork.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.IssueWork;

interface

uses
  Atlas.IDE.Base.Foundation.IssueWork;

type
  IAtlasTrackerIssueWork = interface
    ['{B240D9B0-60FC-4289-9596-2402D3D60CF0}']
    /// <summary>Aktives Issue des Projekts bzw. der Projektgruppe AProject; False ohne.</summary>
    function ActiveIssue(const AProject: string; out AIssue: TAtlasIssueWorkIssue): Boolean;
    /// <summary>Zustand der Issues AKeys im Tracker von AProject, in derselben Reihenfolge.</summary>
    function Statuses(const AProject: string; const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>;
    /// <summary>Issue je Branch aus ABranches (#2586), in derselben Reihenfolge; leer ohne Kennung im Namen.</summary>
    function IssuesOf(const AProject: string; const ABranches: TArray<string>): TArray<TAtlasIssueWorkInfo>;
    /// <summary>Aktives Issue mit dem Präfix der Commit-Nachricht (#2587); False ohne.</summary>
    function CommitIssue(const AProject: string; out AIssue: TAtlasCommitIssue): Boolean;
  end;

implementation

end.
