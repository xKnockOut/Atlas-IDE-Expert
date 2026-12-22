/// <summary>Adapter: erfüllt IAtlasIssueWorkSource der Willkommensseite und IAtlasBranchIssues der Branch-Übersicht
/// über den Arbeitsstand je Issue des Trackers.</summary>
/// <remarks>
/// Arbeitsstand je Issue (#2052), Rolle Adapters: TAtlasIssueWorkSourceAdapter erfüllt IAtlasIssueWorkSource aus
/// Atlas.IDE.Base.Foundation.IssueWork (Willkommensseite und Tracker kennen sich nicht), dazu IAtlasBranchIssues für
/// die Branch-Übersicht der Versionsverwaltung (#2586), und reicht an
/// IAtlasTrackerIssueWork (Atlas.IDE.Tracker.Issues.Contract.IssueWork) weiter. Anlegen nur in der Shell des
/// Moduls. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.IssueWork;

interface

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Tracker.Issues.Contract.IssueWork;

type
  TAtlasIssueWorkSourceAdapter = class(TInterfacedObject, IAtlasIssueWorkSource, IAtlasBranchIssues)
  private
    FWork: IAtlasTrackerIssueWork;
  public
    /// <summary>Adapter, der an AWork weiterreicht.</summary>
    constructor Create(const AWork: IAtlasTrackerIssueWork);
    /// <inheritdoc/>
    function ActiveIssue(const AProject: string; out AIssue: TAtlasIssueWorkIssue): Boolean;
    /// <inheritdoc/>
    function Statuses(const AProject: string; const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>;
    /// <inheritdoc/>
    function IssuesOf(const AProject: string; const ABranches: TArray<string>): TArray<TAtlasIssueWorkInfo>;
  end;

implementation

{ TAtlasIssueWorkSourceAdapter }

constructor TAtlasIssueWorkSourceAdapter.Create(const AWork: IAtlasTrackerIssueWork);
begin
  inherited Create;
  FWork := AWork;
end;

function TAtlasIssueWorkSourceAdapter.ActiveIssue(const AProject: string; out AIssue: TAtlasIssueWorkIssue): Boolean;
begin
  Result := FWork.ActiveIssue(AProject, AIssue);
end;

function TAtlasIssueWorkSourceAdapter.Statuses(const AProject: string;
  const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>;
begin
  Result := FWork.Statuses(AProject, AKeys);
end;

function TAtlasIssueWorkSourceAdapter.IssuesOf(const AProject: string;
  const ABranches: TArray<string>): TArray<TAtlasIssueWorkInfo>;
begin
  Result := FWork.IssuesOf(AProject, ABranches);
end;

end.
