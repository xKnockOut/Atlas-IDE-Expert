/// <summary>Legt die Adapter der Teile des Moduls Tracker an und meldet sie über den Scope des Moduls an.</summary>
/// <remarks>
/// Adapter der Teile des Moduls Tracker (#1443): legt die Adapter
/// (Atlas.IDE.Tracker.Adapters.*) zu den Verträgen des Features Issues an, hört für die Testergebnisse auf
/// die Zusammenfassungen von Base und meldet sie über den Scope des Moduls an, damit
/// Atlas.IDE.Tracker.Shell.Parts nur die Teile startet und stoppt (Regel 4: alles über den Scope).
/// Die Kacheln baut Atlas.IDE.Tracker.Shell.Tiles. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.HostAdapters;

interface

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Providers.TestResults,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  TAtlasTrackerAdapters = class
  public
    /// <summary>Kacheln „Meine Issues“, „Sprint“ (#765, #1277) und „Versionen“ und „Issue anlegen“ (ANewIssue)
    /// für Base (#1355) über AScope; die Registrierungen gibt der Aufrufer rückwärts frei.</summary>
    class function ProvideIssues(const AScope: IAtlasModuleScope; const ATiles: IAtlasIssuesTiles;
      const ANewIssue: IAtlasNewIssueEntry): TArray<IAtlasRegistration>; static;
    /// <summary>„Prüfen“ (#2126) hört als IAtlasTestsListener auf das Ende der betroffenen Tests.</summary>
    class function ProvideReview(const AScope: IAtlasModuleScope;
      const AReview: IAtlasReviewTests): IAtlasRegistration; static;
    /// <summary>Kachel „Testergebnisse“ (#763) und Zuhörer der Zusammenfassungen von Base.</summary>
    class function ProvideTests(const AScope: IAtlasModuleScope;
      ATests: TAtlasIdeTestResults): TArray<IAtlasRegistration>; static;
    /// <summary>Issues in der Befehlspalette (#1270); nil ohne Suche.</summary>
    class function PaletteSource(const ASearch: IAtlasIssuePaletteSearch): IAtlasPaletteSource; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Projects,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Adapters.NewIssue,
  Atlas.IDE.Tracker.Adapters.PaletteSearch,
  Atlas.IDE.Tracker.Adapters.Review,
  Atlas.IDE.Tracker.Adapters.TestSummaries,
  Atlas.IDE.Tracker.Shell.Tiles;

/// <summary>Reicht geänderte Zusammenfassungen (Testlauf, Branch) an ATests weiter und hält die Kachel so lange.
/// </summary>
function SummaryChangedOf(ATests: TAtlasIdeTestResults): TProc<string>;
var
  mKeep: IInterface;
begin
  mKeep := ATests;
  Result :=
    procedure(AProject: string)
    begin
      if mKeep <> nil then
      begin
        ATests.SummaryChanged(AProject);
      end;
    end;
end;

{ TAtlasTrackerAdapters }

class function TAtlasTrackerAdapters.ProvideIssues(const AScope: IAtlasModuleScope; const ATiles: IAtlasIssuesTiles;
  const ANewIssue: IAtlasNewIssueEntry): TArray<IAtlasRegistration>;
begin
  Result := TAtlasTrackerShellTiles.Issues(AScope, ATiles);
  Result := Result + [AScope.Provide(IAtlasIssueCreation, TAtlasIdeIssueCreation.Create(ANewIssue) as
    IAtlasIssueCreation)];
end;

class function TAtlasTrackerAdapters.ProvideReview(const AScope: IAtlasModuleScope;
  const AReview: IAtlasReviewTests): IAtlasRegistration;
begin
  Result := AScope.Provide(IAtlasTestsListener, TAtlasReviewTestsListener.Create(AReview) as
    IAtlasTestsListener);
end;

class function TAtlasTrackerAdapters.ProvideTests(const AScope: IAtlasModuleScope;
  ATests: TAtlasIdeTestResults): TArray<IAtlasRegistration>;
begin
  Result := [TAtlasTrackerShellTiles.Tests(AScope, ATests),
    AScope.Provide(IAtlasProjectSummaryListener,
    TAtlasTestsSummaryListener.Create(SummaryChangedOf(ATests)) as IAtlasProjectSummaryListener)];
end;

class function TAtlasTrackerAdapters.PaletteSource(const ASearch: IAtlasIssuePaletteSearch): IAtlasPaletteSource;
begin
  Result := nil;
  if ASearch <> nil then
  begin
    Result := TAtlasIssuePaletteSourceAdapter.Create(ASearch);
  end;
end;

end.
