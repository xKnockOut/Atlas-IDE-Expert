/// <summary>Dienste der laufenden Sitzung für andere Module hinter IAtlasIssuesOffers.</summary>
/// <remarks>
/// Legt Arbeitsstand (#2052), Notizen (#3336), Abfragen (#3807), bekannte Fehler (#2460) und Issue-Links
/// (#1123) an, dazu den Einstieg „Issue anlegen“. Die Registry kann sie noch halten, wenn die Sitzung endet: Nach
/// Detach antworten alle außer „Issue anlegen“ leer.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SessionOffers;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.IssueHandoff,
  Atlas.IDE.Tracker.Issues.Contract.IssueLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueQueries,
  Atlas.IDE.Tracker.Issues.Contract.IssueWork,
  Atlas.IDE.Tracker.Issues.Contract.KnownErrors,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue,
  Atlas.IDE.Tracker.Issues.Internals.IssueWorkStatus,
  Atlas.IDE.Tracker.Issues.Internals.IssueHandoff,
  Atlas.IDE.Tracker.Issues.Internals.IssueLinks,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueries,
  Atlas.IDE.Tracker.Issues.Internals.IdeKnownErrors;

type
  /// <summary>Dienste für andere Module; lösen sich mit Detach von der Sitzung.</summary>
  TAtlasIssuesSessionOffers = class(TInterfacedObject, IAtlasIssuesOffers)
  private
    FWork: TAtlasTrackerIssueWork;
    /// <summary>Hält FWork.</summary>
    FWorkRef: IAtlasTrackerIssueWork;
    FHandoff: TAtlasTrackerIssueHandoff;
    /// <summary>Hält FHandoff.</summary>
    FHandoffRef: IAtlasTrackerIssueHandoff;
    FQueries: TAtlasTrackerIssueQueries;
    /// <summary>Hält FQueries.</summary>
    FQueriesRef: IAtlasTrackerIssueQueries;
    FKnownErrors: TAtlasTrackerKnownErrors;
    /// <summary>Hält FKnownErrors.</summary>
    FKnownErrorsRef: IAtlasTrackerKnownErrors;
    FLinks: TAtlasTrackerIssueLinks;
    /// <summary>Hält FLinks.</summary>
    FLinksRef: IAtlasTrackerIssueLinks;
    /// <summary>„Issue anlegen“ der Sitzung.</summary>
    FNewIssue: IAtlasNewIssueEntry;
  public
    /// <summary>Teil der Sitzung AIssues; ANewIssue: ihr „Issue anlegen“.</summary>
    constructor Create(AIssues: TAtlasIdeIssues; ANewIssue: TAtlasIdeNewIssue);
    /// <inheritdoc/>
    function Work: IAtlasTrackerIssueWork;
    /// <inheritdoc/>
    function Handoff: IAtlasTrackerIssueHandoff;
    /// <inheritdoc/>
    function Queries: IAtlasTrackerIssueQueries;
    /// <inheritdoc/>
    function KnownErrors: IAtlasTrackerKnownErrors;
    /// <inheritdoc/>
    function Links: IAtlasTrackerIssueLinks;
    /// <inheritdoc/>
    function NewIssue: IAtlasNewIssueEntry;
    /// <inheritdoc/>
    procedure Detach;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.IdeIssueQueries;

{ TAtlasIssuesSessionOffers }

constructor TAtlasIssuesSessionOffers.Create(AIssues: TAtlasIdeIssues; ANewIssue: TAtlasIdeNewIssue);
var
  mSource: IAtlasIssueQuerySource;
begin
  inherited Create;
  FWork := TAtlasTrackerIssueWork.Create(AIssues.Context, AIssues.Services);
  FWorkRef := FWork;
  FHandoff := TAtlasTrackerIssueHandoff.Create(AIssues.Context, AIssues.Services, ANewIssue);
  FHandoffRef := FHandoff;
  mSource := TAtlasIdeIssueQuerySource.Create(AIssues.Context, AIssues.Services, AIssues.Commands);
  FQueries := TAtlasTrackerIssueQueries.Create(mSource);
  FQueriesRef := FQueries;
  FNewIssue := ANewIssue;
  FKnownErrors := TAtlasTrackerKnownErrors.Create(AIssues.Context, AIssues.Services, FNewIssue);
  FKnownErrorsRef := FKnownErrors;
  FLinks := TAtlasTrackerIssueLinks.Create(AIssues.Commands);
  FLinksRef := FLinks;
end;

function TAtlasIssuesSessionOffers.Work: IAtlasTrackerIssueWork;
begin
  Result := FWorkRef;
end;

function TAtlasIssuesSessionOffers.Handoff: IAtlasTrackerIssueHandoff;
begin
  Result := FHandoffRef;
end;

function TAtlasIssuesSessionOffers.Queries: IAtlasTrackerIssueQueries;
begin
  Result := FQueriesRef;
end;

function TAtlasIssuesSessionOffers.KnownErrors: IAtlasTrackerKnownErrors;
begin
  Result := FKnownErrorsRef;
end;

function TAtlasIssuesSessionOffers.Links: IAtlasTrackerIssueLinks;
begin
  Result := FLinksRef;
end;

function TAtlasIssuesSessionOffers.NewIssue: IAtlasNewIssueEntry;
begin
  Result := FNewIssue;
end;

procedure TAtlasIssuesSessionOffers.Detach;
begin
  FWork.Detach;
  FHandoff.Detach;
  FQueries.Detach;
  FKnownErrors.Detach;
  FLinks.Detach;
end;

end.
