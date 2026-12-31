/// <summary>Was der Tracker anderen Modulen anbietet: Arbeitsstand, Notizen, Abfragen, Fehler, Links.</summary>
/// <remarks>
/// Angebote der Sitzung „Meine Issues“ an andere Module, je ein Vertrag aus Atlas.IDE.Base.Foundation: Arbeitsstand je
/// Issue und Branch (#2052, #2586) und aktives Issue für die Commit-Nachricht (#2587), Notizen an Issues (#3336),
/// Abfragen für eigene Kacheln (#3807), bekannte Fehler (#2460), Entwürfe für Fehler-Issues (#2643) und
/// Adressen für Issue-Links in Begründungen (#1123). Alle Anmeldungen laufen über den Scope des Moduls
/// (Regel 4). Start und Stop ruft Atlas.IDE.Tracker.Shell.MyIssues. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueOffers;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract.Session;

type
  TAtlasTrackerShellIssueOffers = class
  public
    /// <summary>Meldet die Angebote der laufenden Sitzung über AScope an.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AOffers: IAtlasIssuesOffers); static;
    /// <summary>Meldet sie ab und löst sie von der Sitzung; danach kommt kein Rückruf mehr. Die Sitzung muss noch
    /// laufen.</summary>
    class procedure Stop; static;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Base.Foundation.IssueLinks,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Tracker.Adapters.IssueDrafts,
  Atlas.IDE.Tracker.Adapters.IssueHandoff,
  Atlas.IDE.Tracker.Adapters.IssueLinks,
  Atlas.IDE.Tracker.Adapters.IssueQueries,
  Atlas.IDE.Tracker.Adapters.IssueWork,
  Atlas.IDE.Tracker.Adapters.KnownErrors,
  Atlas.Plugin.Registration.Contract;

var
  /// <summary>Anmeldungen, solange die Sitzung läuft.</summary>
  GRegistrations: TArray<IAtlasRegistration>;
  /// <summary>Dienste der Sitzung hinter den Anmeldungen.</summary>
  GOffers: IAtlasIssuesOffers;

/// <summary>Arbeitsstand je Issue und Branch und das aktive Issue für die Versionsverwaltung.</summary>
procedure OfferIssueWork(const AScope: IAtlasModuleScope);
var
  mIssueWork: IInterface;
begin
  mIssueWork := TAtlasIssueWorkSourceAdapter.Create(GOffers.Work) as IAtlasIssueWorkSource;
  // Dasselbe je Branch (#2586) für das Fenster „Atlas-Branches“ und das aktive Issue für den Vorschlag der
  // Commit-Nachricht (#2587) der Versionsverwaltung.
  GRegistrations := GRegistrations + [AScope.Provide(IAtlasIssueWorkSource, mIssueWork),
    AScope.Provide(IAtlasBranchIssues, mIssueWork), AScope.Provide(IAtlasCommitIssue, mIssueWork)];
end;

/// <summary>Bekannte Fehler beim Exception-Halt (#2460) und Fehler-Issue aus Exceptions, Absturz- und Leckberichten
/// (#2643) für den Debugger.</summary>
procedure OfferErrors(const AScope: IAtlasModuleScope);
begin
  GRegistrations := GRegistrations + [AScope.Provide(IAtlasKnownErrors,
    TAtlasKnownErrorsAdapter.Create(GOffers.KnownErrors) as IAtlasKnownErrors)];
  GRegistrations := GRegistrations + [AScope.Provide(IAtlasIssueDrafts,
    TAtlasIssueDraftsAdapter.Create(GOffers.NewIssue) as IAtlasIssueDrafts)];
end;

{ TAtlasTrackerShellIssueOffers }

class procedure TAtlasTrackerShellIssueOffers.Start(const AScope: IAtlasModuleScope;
  const AOffers: IAtlasIssuesOffers);
begin
  GOffers := AOffers;
  OfferIssueWork(AScope);
  // Notizen an Issues weitergeben (#3336) für das Modul Lesezeichen.
  GRegistrations := GRegistrations + [AScope.Provide(IAtlasIssueHandoff,
    TAtlasIssueHandoffAdapter.Create(GOffers.Handoff) as IAtlasIssueHandoff)];
  // Abfragen für eigene Kacheln der Willkommensseite (#3807).
  GRegistrations := GRegistrations + [AScope.Provide(IAtlasIssueQueries,
    TAtlasIssueQueriesAdapter.Create(GOffers.Queries) as IAtlasIssueQueries)];
  // Issue-Links in Begründungen (#1123) für Hover, Vervollständigung und „Atlas-Doku“.
  GRegistrations := GRegistrations + [AScope.Provide(IAtlasIssueLinks,
    TAtlasIssueLinksAdapter.Create(GOffers.Links) as IAtlasIssueLinks)];
  OfferErrors(AScope);
end;

class procedure TAtlasTrackerShellIssueOffers.Stop;
var
  mIndex: Integer;
begin
  for mIndex := High(GRegistrations) downto 0 do
  begin
    GRegistrations[mIndex].Revoke;
  end;
  GRegistrations := nil;
  // Die Registry kann die Quellen noch halten: Danach antworten sie leer.
  if GOffers <> nil then
  begin
    GOffers.Detach;
  end;
  GOffers := nil;
end;

end.
