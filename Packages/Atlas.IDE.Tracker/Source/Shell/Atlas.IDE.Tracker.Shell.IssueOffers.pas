/// <summary>Was der Tracker anderen Modulen anbietet: Arbeitsstand, Notizen, Abfragen, bekannte Fehler.</summary>
/// <remarks>
/// Angebote der Sitzung „Meine Issues“ an andere Module, je ein Vertrag aus Atlas.IDE.Base.Foundation: Arbeitsstand je
/// Issue und Branch (#2052, #2586) und aktives Issue für die Commit-Nachricht (#2587), Notizen an Issues (#3336),
/// Abfragen für eigene Kacheln (#3807), bekannte Fehler (#2460) und Entwürfe für Fehler-Issues (#2643). Alle
/// Anmeldungen laufen über den Scope des Moduls (Regel 4). Start und Stop ruft Atlas.IDE.Tracker.Shell.MyIssues.
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueOffers;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.IdeMyIssues;

type
  TAtlasTrackerShellIssueOffers = class
  public
    /// <summary>Meldet die Angebote der laufenden Sitzung AIssues über AScope an.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; AIssues: TAtlasIdeIssues); static;
    /// <summary>Meldet sie ab und löst sie von der Sitzung; danach kommt kein Rückruf mehr. Die Sitzung muss noch
    /// laufen.</summary>
    class procedure Stop; static;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Tracker.Adapters.IssueDrafts,
  Atlas.IDE.Tracker.Adapters.IssueHandoff,
  Atlas.IDE.Tracker.Adapters.IssueQueries,
  Atlas.IDE.Tracker.Adapters.IssueWork,
  Atlas.IDE.Tracker.Adapters.KnownErrors,
  Atlas.IDE.Tracker.Issues.IdeIssueQueries,
  Atlas.IDE.Tracker.Issues.IdeNewIssue,
  Atlas.IDE.Tracker.Issues.IssueHandoff,
  Atlas.IDE.Tracker.Issues.IssueQueries,
  Atlas.IDE.Tracker.Issues.IssueWorkStatus,
  Atlas.IDE.Tracker.Issues.KnownErrorSearch,
  Atlas.Plugin.Registration.Contract;

var
  /// <summary>Anmeldungen, solange die Sitzung läuft.</summary>
  GOffers: TArray<IAtlasRegistration>;
  /// <summary>Aktives Issue und Zustand für den Arbeitsstand je Issue (#2052); GIssueWorkRef hält das Objekt.</summary>
  GIssueWork: TAtlasTrackerIssueWork;
  /// <summary>Hält GIssueWork am Leben.</summary>
  GIssueWorkRef: IInterface;
  /// <summary>Notizen an Issues weitergeben (#3336); GIssueHandoffRef hält das Objekt.</summary>
  GIssueHandoff: TAtlasTrackerIssueHandoff;
  /// <summary>Hält GIssueHandoff am Leben.</summary>
  GIssueHandoffRef: IInterface;
  /// <summary>Abfragen für eigene Kacheln (#3807); GIssueQueriesRef hält das Objekt.</summary>
  GIssueQueries: TAtlasTrackerIssueQueries;
  /// <summary>Hält GIssueQueries am Leben.</summary>
  GIssueQueriesRef: IInterface;
  /// <summary>Bekannte Fehler beim Exception-Halt (#2460); GKnownErrorsRef hält das Objekt.</summary>
  GKnownErrors: TAtlasTrackerKnownErrors;
  /// <summary>Hält GKnownErrors am Leben.</summary>
  GKnownErrorsRef: IInterface;

/// <summary>Arbeitsstand je Issue und Branch und das aktive Issue für die Versionsverwaltung.</summary>
procedure OfferIssueWork(const AScope: IAtlasModuleScope; AIssues: TAtlasIdeIssues);
var
  mIssueWork: IInterface;
begin
  GIssueWork := TAtlasTrackerIssueWork.Create(AIssues.Context, AIssues.Services);
  GIssueWorkRef := GIssueWork as IInterface;
  mIssueWork := TAtlasIssueWorkSourceAdapter.Create(GIssueWork) as IAtlasIssueWorkSource;
  // Dasselbe je Branch (#2586) für das Fenster „Atlas-Branches“ und das aktive Issue für den Vorschlag der
  // Commit-Nachricht (#2587) der Versionsverwaltung.
  GOffers := GOffers + [AScope.Provide(IAtlasIssueWorkSource, mIssueWork),
    AScope.Provide(IAtlasBranchIssues, mIssueWork), AScope.Provide(IAtlasCommitIssue, mIssueWork)];
end;

/// <summary>Abfragen für eigene Kacheln der Willkommensseite (#3807).</summary>
procedure OfferIssueQueries(const AScope: IAtlasModuleScope; AIssues: TAtlasIdeIssues);
var
  mSource: IAtlasIssueQuerySource;
begin
  mSource := TAtlasIdeIssueQuerySource.Create(AIssues.Context, AIssues.Commands);
  GIssueQueries := TAtlasTrackerIssueQueries.Create(mSource);
  GIssueQueriesRef := GIssueQueries as IInterface;
  GOffers := GOffers + [AScope.Provide(IAtlasIssueQueries,
    TAtlasIssueQueriesAdapter.Create(GIssueQueries) as IAtlasIssueQueries)];
end;

/// <summary>Bekannte Fehler beim Exception-Halt (#2460) und Fehler-Issue aus Exceptions, Absturz- und Leckberichten
/// (#2643) für den Debugger.</summary>
procedure OfferErrors(const AScope: IAtlasModuleScope; AIssues: TAtlasIdeIssues);
begin
  GKnownErrors := TAtlasTrackerKnownErrors.Create(AIssues.Context, AIssues.Services, TAtlasNewIssueEntry.Create);
  GKnownErrorsRef := GKnownErrors as IInterface;
  GOffers := GOffers + [AScope.Provide(IAtlasKnownErrors,
    TAtlasKnownErrorsAdapter.Create(GKnownErrors) as IAtlasKnownErrors)];
  GOffers := GOffers + [AScope.Provide(IAtlasIssueDrafts,
    TAtlasIssueDraftsAdapter.Create(TAtlasNewIssueEntry.Create) as IAtlasIssueDrafts)];
end;

{ TAtlasTrackerShellIssueOffers }

class procedure TAtlasTrackerShellIssueOffers.Start(const AScope: IAtlasModuleScope; AIssues: TAtlasIdeIssues);
begin
  OfferIssueWork(AScope, AIssues);
  // Notizen an Issues weitergeben (#3336) für das Modul Lesezeichen.
  GIssueHandoff := TAtlasTrackerIssueHandoff.Create(AIssues.Context, AIssues.Services);
  GIssueHandoffRef := GIssueHandoff as IInterface;
  GOffers := GOffers + [AScope.Provide(IAtlasIssueHandoff,
    TAtlasIssueHandoffAdapter.Create(GIssueHandoff) as IAtlasIssueHandoff)];
  OfferIssueQueries(AScope, AIssues);
  OfferErrors(AScope, AIssues);
end;

class procedure TAtlasTrackerShellIssueOffers.Stop;
var
  mIndex: Integer;
begin
  for mIndex := High(GOffers) downto 0 do
  begin
    GOffers[mIndex].Revoke;
  end;
  GOffers := nil;
  // Die Registry kann die Quellen noch halten: Danach antworten sie leer.
  if GIssueWork <> nil then
  begin
    GIssueWork.Detach;
  end;
  GIssueWork := nil;
  GIssueWorkRef := nil;
  if GIssueHandoff <> nil then
  begin
    GIssueHandoff.Detach;
  end;
  GIssueHandoff := nil;
  GIssueHandoffRef := nil;
  if GIssueQueries <> nil then
  begin
    GIssueQueries.Detach;
  end;
  GIssueQueries := nil;
  GIssueQueriesRef := nil;
  if GKnownErrors <> nil then
  begin
    GKnownErrors.Detach;
  end;
  GKnownErrors := nil;
  GKnownErrorsRef := nil;
end;

end.
