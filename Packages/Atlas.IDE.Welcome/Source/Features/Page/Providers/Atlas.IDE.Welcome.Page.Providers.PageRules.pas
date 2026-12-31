/// <summary>Umsetzung der Verträge für kleinere Karten, Projektverlauf und Suche.</summary>
/// <remarks>
/// Reicht die Aufrufe der Shell (Atlas.IDE.Welcome.Page.Contract.PageRules) an die Logik des Features weiter. Ohne
/// eigenen Zustand; die Aufrufe dürfen aus jedem Thread kommen, soweit der Vertrag nichts anderes sagt.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.PageRules;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Contract.PageRules;

type
  /// <summary>Umsetzung von IAtlasTrendRules.</summary>
  TAtlasTrendRules = class(TInterfacedObject, IAtlasTrendRules)
  public
    /// <inheritdoc/>
    function ParseSeries(const AText: string): TAtlasTrendSeriesList;
    /// <inheritdoc/>
    function SeriesText(const ASeries: TAtlasTrendSeriesList): string;
    /// <inheritdoc/>
    function NormalizeSeries(const AText: string): string;
    /// <inheritdoc/>
    function Choose(const AProjects: TArray<string>; const ASelected: string): string;
    /// <inheritdoc/>
    function View(const ASummary: TAtlasProjectSummary; const ASeries: TAtlasTrendSeriesList;
      ALimit: Integer): TAtlasTrendView;
  end;

  /// <summary>Umsetzung von IAtlasHitRules.</summary>
  TAtlasHitRules = class(TInterfacedObject, IAtlasHitRules)
  public
    /// <inheritdoc/>
    function Search(const APattern: string; const ACandidates: TArray<TAtlasWelcomeHit>;
      const ASymbolHint: string): TArray<TAtlasWelcomeSearchResult>;
    /// <inheritdoc/>
    function RecentProjects(const AValues: TArray<TPair<string, string>>): TArray<string>;
    /// <inheritdoc/>
    function IsProjectFile(const AFileName: string): Boolean;
  end;

  /// <summary>Umsetzung von IAtlasCardRules.</summary>
  TAtlasCardRules = class(TInterfacedObject, IAtlasCardRules)
  public
    /// <inheritdoc/>
    function StateRows(const AItems: TArray<IAtlasStatusItem>): TAtlasStateRows;
    /// <inheritdoc/>
    function StateSignature(const ARows: TAtlasStateRows): string;
    /// <inheritdoc/>
    function StateVisible(AEnabled, AOnlyProblems: Boolean; const ARows: TAtlasStateRows): Boolean;
    /// <inheritdoc/>
    function SetupFinished(ASucceeded: Boolean): TAtlasSetupRun;
    /// <inheritdoc/>
    function TipAge(ATracking: Boolean; ATotal: Integer; ALastUsed, ANow: TDateTime): TAtlasDiscoverAge;
    /// <inheritdoc/>
    function DocsTarget(const APluginDir: string; const AExists: TFunc<string, Boolean>): string;
    /// <inheritdoc/>
    function FirstName(const ADisplayName, AUserName: string): string;
    /// <inheritdoc/>
    function ProjectEntries(const ARecent: TArray<string>; const ALoad: TAtlasProjectSummaryLoader;
      AMax: Integer): TAtlasProjectEntries;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.Discover,
  Atlas.IDE.Welcome.Page.Internals.Greeting,
  Atlas.IDE.Welcome.Page.Internals.Help,
  Atlas.IDE.Welcome.Page.Internals.Projects,
  Atlas.IDE.Welcome.Page.Internals.Search,
  Atlas.IDE.Welcome.Page.Internals.Setup,
  Atlas.IDE.Welcome.Page.Internals.State,
  Atlas.IDE.Welcome.Page.Internals.Trends;

{ TAtlasTrendRules }

function TAtlasTrendRules.ParseSeries(const AText: string): TAtlasTrendSeriesList;
begin
  Result := TAtlasWelcomeTrends.ParseSeries(AText);
end;

function TAtlasTrendRules.SeriesText(const ASeries: TAtlasTrendSeriesList): string;
begin
  Result := TAtlasWelcomeTrends.SeriesText(ASeries);
end;

function TAtlasTrendRules.NormalizeSeries(const AText: string): string;
begin
  Result := TAtlasWelcomeTrends.NormalizeSeries(AText);
end;

function TAtlasTrendRules.Choose(const AProjects: TArray<string>; const ASelected: string): string;
begin
  Result := TAtlasWelcomeTrends.Choose(AProjects, ASelected);
end;

function TAtlasTrendRules.View(const ASummary: TAtlasProjectSummary; const ASeries: TAtlasTrendSeriesList;
  ALimit: Integer): TAtlasTrendView;
begin
  Result := TAtlasWelcomeTrends.View(ASummary, ASeries, ALimit);
end;

{ TAtlasHitRules }

function TAtlasHitRules.Search(const APattern: string; const ACandidates: TArray<TAtlasWelcomeHit>;
  const ASymbolHint: string): TArray<TAtlasWelcomeSearchResult>;
begin
  Result := TAtlasWelcomeSearch.Search(APattern, ACandidates, ASymbolHint);
end;

function TAtlasHitRules.RecentProjects(const AValues: TArray<TPair<string, string>>): TArray<string>;
begin
  Result := TAtlasWelcomeSearch.RecentProjects(AValues);
end;

function TAtlasHitRules.IsProjectFile(const AFileName: string): Boolean;
begin
  Result := TAtlasWelcomeSearch.IsProjectFile(AFileName);
end;

{ TAtlasCardRules }

function TAtlasCardRules.StateRows(const AItems: TArray<IAtlasStatusItem>): TAtlasStateRows;
begin
  Result := TAtlasWelcomeState.Rows(AItems);
end;

function TAtlasCardRules.StateSignature(const ARows: TAtlasStateRows): string;
begin
  Result := TAtlasWelcomeState.Signature(ARows);
end;

function TAtlasCardRules.StateVisible(AEnabled, AOnlyProblems: Boolean; const ARows: TAtlasStateRows): Boolean;
begin
  Result := TAtlasWelcomeState.Visible(AEnabled, AOnlyProblems, ARows);
end;

function TAtlasCardRules.SetupFinished(ASucceeded: Boolean): TAtlasSetupRun;
begin
  Result := TAtlasSetupCards.Finished(ASucceeded);
end;

function TAtlasCardRules.TipAge(ATracking: Boolean; ATotal: Integer; ALastUsed, ANow: TDateTime): TAtlasDiscoverAge;
begin
  Result := TAtlasDiscoverAges.UsageAge(ATracking, ATotal, ALastUsed, ANow);
end;

function TAtlasCardRules.DocsTarget(const APluginDir: string; const AExists: TFunc<string, Boolean>): string;
begin
  Result := TAtlasHelp.DocsTarget(APluginDir, AExists);
end;

function TAtlasCardRules.FirstName(const ADisplayName, AUserName: string): string;
begin
  Result := TAtlasWelcomeGreeting.FirstName(ADisplayName, AUserName);
end;

function TAtlasCardRules.ProjectEntries(const ARecent: TArray<string>; const ALoad: TAtlasProjectSummaryLoader;
  AMax: Integer): TAtlasProjectEntries;
begin
  Result := TAtlasWelcomeProjects.Entries(ARecent, ALoad, AMax);
end;

end.
