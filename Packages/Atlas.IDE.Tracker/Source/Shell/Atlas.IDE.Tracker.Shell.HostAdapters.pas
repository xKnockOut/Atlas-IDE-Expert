/// <summary>Legt die Adapter der Teile des Moduls Tracker an und meldet sie über den Scope des Moduls an.</summary>
/// <remarks>
/// Adapter der Teile des Moduls Tracker (#1443): legt die Adapter
/// (Atlas.IDE.Tracker.Adapters.*) zu den Klassen der Wurzel an, hört für die Testergebnisse auf die
/// Zusammenfassungen von Base und meldet sie
/// über den Scope des Moduls an, damit Atlas.IDE.Tracker.Shell.Parts
/// nur die Teile startet und stoppt (Regel 4: alles über den Scope).
/// Die Kacheln baut Atlas.IDE.Tracker.Shell.Tiles. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.HostAdapters;

interface

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.IdeCommentAssist,
  Atlas.IDE.Tracker.Issues.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.IdeReview,
  Atlas.IDE.Tracker.Issues.IdeTestResults,
  Atlas.Plugin.Registration.Contract;

type
  TAtlasTrackerAdapters = class
  public
    /// <summary>Kacheln „Meine Issues“, „Sprint“ (#765, #1277) und „Versionen“ und „Issue anlegen“ für Base (#1355)
    /// über AScope; die Registrierungen gibt der Aufrufer rückwärts frei.</summary>
    class function ProvideIssues(const AScope: IAtlasModuleScope;
      AIssues: TAtlasIdeIssues): TArray<IAtlasRegistration>; static;
    /// <summary>„Prüfen“ (#2126) hört als IAtlasTestsListener auf das Ende der betroffenen Tests.</summary>
    class function ProvideReview(const AScope: IAtlasModuleScope;
      AReview: TAtlasIdeIssueReview): IAtlasRegistration; static;
    /// <summary>Kachel „Testergebnisse“ (#763) und Zuhörer der Zusammenfassungen von Base.</summary>
    class function ProvideTests(const AScope: IAtlasModuleScope;
      ATests: TAtlasIdeTestResults): TArray<IAtlasRegistration>; static;
    /// <summary>Issues in der Befehlspalette (#1270); nil ohne Suche.</summary>
    class function PaletteSource(AIssues: TAtlasIdeIssues): IAtlasPaletteSource; static;
    /// <summary>Hook für TAtlasIdeIssuesHooks.CommentAssist (#1278).</summary>
    class function CommentAssist: TAtlasCommentAssistAdapt; static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Tracker.Issues.IdeNewIssue,
  Atlas.IDE.Tracker.Adapters.NewIssue,
  Atlas.IDE.Tracker.Adapters.PaletteSearch,
  Atlas.IDE.Tracker.Adapters.Review,
  Atlas.IDE.Tracker.Shell.Tiles;

type
  /// <summary>Geänderte Zusammenfassungen von Base an ATests (Testlauf, Branch).</summary>
  TAtlasTestsSummaryListener = class(TInterfacedObject, IAtlasProjectSummaryListener)
  private
    FTests: TAtlasIdeTestResults;
    FTestsRef: IInterface;
  public
    constructor Create(ATests: TAtlasIdeTestResults);
    procedure SummaryChanged(const AProject: string);
  end;

{ TAtlasTestsSummaryListener }

constructor TAtlasTestsSummaryListener.Create(ATests: TAtlasIdeTestResults);
begin
  inherited Create;
  FTests := ATests;
  FTestsRef := ATests;
end;

procedure TAtlasTestsSummaryListener.SummaryChanged(const AProject: string);
begin
  FTests.SummaryChanged(AProject);
end;

function AdaptCommentAssist(AAssist: TAtlasIdeCommentAssist): IAtlasCommentAssist;
begin
  Result := AAssist;
end;

{ TAtlasTrackerAdapters }

class function TAtlasTrackerAdapters.ProvideIssues(const AScope: IAtlasModuleScope;
  AIssues: TAtlasIdeIssues): TArray<IAtlasRegistration>;
begin
  Result := TAtlasTrackerShellTiles.Issues(AScope, AIssues);
  Result := Result + [AScope.Provide(IAtlasIssueCreation, TAtlasIdeIssueCreation.Create(TAtlasNewIssueEntry.Create) as
    IAtlasIssueCreation)];
end;

class function TAtlasTrackerAdapters.ProvideReview(const AScope: IAtlasModuleScope;
  AReview: TAtlasIdeIssueReview): IAtlasRegistration;
begin
  Result := AScope.Provide(IAtlasTestsListener, TAtlasReviewTestsListener.Create(AReview as IAtlasReviewTests) as
    IAtlasTestsListener);
end;

class function TAtlasTrackerAdapters.ProvideTests(const AScope: IAtlasModuleScope;
  ATests: TAtlasIdeTestResults): TArray<IAtlasRegistration>;
begin
  Result := [TAtlasTrackerShellTiles.Tests(AScope, ATests),
    AScope.Provide(IAtlasProjectSummaryListener,
    TAtlasTestsSummaryListener.Create(ATests) as IAtlasProjectSummaryListener)];
end;

class function TAtlasTrackerAdapters.PaletteSource(AIssues: TAtlasIdeIssues): IAtlasPaletteSource;
begin
  Result := nil;
  if (AIssues <> nil) and (AIssues.Services.PaletteSearch <> nil) then
  begin
    Result := TAtlasIssuePaletteSourceAdapter.Create(AIssues.Services.PaletteSearch);
  end;
end;

class function TAtlasTrackerAdapters.CommentAssist: TAtlasCommentAssistAdapt;
begin
  Result := AdaptCommentAssist;
end;

end.
