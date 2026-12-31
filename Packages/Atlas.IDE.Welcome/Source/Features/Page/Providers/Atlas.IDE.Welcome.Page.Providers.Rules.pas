/// <summary>Umsetzung der Regeln der Willkommensseite, die jede Frage an die Logik des Features weiterreicht.</summary>
/// <remarks>
/// Umsetzung der Regeln aus Atlas.IDE.Welcome.Page.Contract.Rules: reicht jede Frage der Ansichten an die Logik
/// des Features weiter. Die Shell holt den Satz über TAtlasWelcomeRuleProviders.All.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.Rules;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  TAtlasWelcomeBoardRules = class(TInterfacedObject, IAtlasWelcomeBoardRules)
  public
    /// <inheritdoc/>
    function Atlas: TAtlasWelcomeLayout;
    /// <inheritdoc/>
    function Cells(const ALayout: TAtlasWelcomeLayout; const ASections: TArray<TAtlasWelcomeSection>;
      AColumns: Integer): TAtlasWelcomeCells;
    /// <inheritdoc/>
    function MovedTo(const ALayout: TAtlasWelcomeLayout; const AId: string; AColumn: Integer;
      const ABeforeId: string): TAtlasWelcomeLayout;
    /// <inheritdoc/>
    function MovedBy(const ALayout: TAtlasWelcomeLayout; const AId: string; ADirection: TAtlasWelcomeMove;
      const ASections: TArray<TAtlasWelcomeSection>; out AMoved: TAtlasWelcomeLayout): Boolean;
    /// <inheritdoc/>
    function WithWidth(const ALayout: TAtlasWelcomeLayout; const AId: string; AWidth: Integer): TAtlasWelcomeLayout;
    /// <inheritdoc/>
    function WidthOf(const ALayout: TAtlasWelcomeLayout; const AId: string): Integer;
    /// <inheritdoc/>
    function WithColumns(const ALayout: TAtlasWelcomeLayout; AColumns: Integer): TAtlasWelcomeLayout;
    /// <inheritdoc/>
    function Same(const ALeft, ARight: TAtlasWelcomeLayout): Boolean;
  end;

  TAtlasWelcomeContinueRules = class(TInterfacedObject, IAtlasWelcomeContinueRules)
  public
    /// <inheritdoc/>
    function Age(AAtLocal, ANowLocal: TDateTime; out AValue: Integer): TAtlasContinueAge;
    /// <inheritdoc/>
    function Place(const AItem: TAtlasSavedItem): string;
    /// <inheritdoc/>
    function Filter(const AItems: TAtlasSavedItems; const APattern: string): TAtlasSavedItems;
  end;

  TAtlasWelcomeHeaderRules = class(TInterfacedObject, IAtlasWelcomeHeaderRules)
  public
    /// <inheritdoc/>
    function DayTimeOf(AHour: Integer): TAtlasDayTime;
    /// <inheritdoc/>
    function HelpEnabled(AButton: TAtlasHelpButton; AKeysAvailable: Boolean): Boolean;
    /// <inheritdoc/>
    function TipImage(const AFileName: string; AShownWidth: Integer): string;
    /// <inheritdoc/>
    function TipImageWidth: Integer;
    /// <inheritdoc/>
    function TipImageHeight: Integer;
  end;

  TAtlasWelcomeProjectRules = class(TInterfacedObject, IAtlasWelcomeProjectRules)
  public
    /// <inheritdoc/>
    function Pills(const AEntry: TAtlasProjectEntry): TArray<TAtlasProjectPill>;
    /// <inheritdoc/>
    function Level(const APills: TArray<TAtlasProjectPill>): TAtlasProjectPillLevel;
    /// <inheritdoc/>
    function ShortPath(const APath: string; AMaxLength: Integer): string;
  end;

  TAtlasWelcomeQuickActionRules = class(TInterfacedObject, IAtlasWelcomeQuickActionRules)
  public
    /// <inheritdoc/>
    function ActionForKey(AShortCut, ABuildKey, ATestKey: Integer; AItems: TAtlasQuickActions;
      out AAction: TAtlasQuickAction): Boolean;
    /// <inheritdoc/>
    function IndexOf(const AButtons: TAtlasQuickActionButtons; AAction: TAtlasQuickAction): Integer;
    /// <inheritdoc/>
    function MoveButton(const AButtons: TAtlasQuickActionButtons; ACurrent, ADelta: Integer): Integer;
    /// <inheritdoc/>
    function MoveRow(ARow, ADelta, ACount: Integer): Integer;
    /// <inheritdoc/>
    function NormalizedConsole(const AText: string): string;
  end;

  TAtlasWelcomeSearchRules = class(TInterfacedObject, IAtlasWelcomeSearchRules)
  public
    /// <inheritdoc/>
    function Flatten(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeHit>;
    /// <inheritdoc/>
    function Rows(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeSearchRow>;
    /// <inheritdoc/>
    function FirstRow(const ARows: TArray<TAtlasWelcomeSearchRow>; ASelected, AFirst, AVisible: Integer): Integer;
  end;

  TAtlasWelcomeSetupRules = class(TInterfacedObject, IAtlasWelcomeSetupRules)
  public
    /// <inheritdoc/>
    function Elapsed(AStarted, ANow: UInt64): Integer;
    /// <inheritdoc/>
    function Lines(const ASetup: TAtlasProjectSetup; AMax: Integer; out AMore: Integer): TArray<TAtlasSetupLine>;
    /// <inheritdoc/>
    function MacroList(const AMacros: TArray<string>): string;
    /// <inheritdoc/>
    function StepDone(const ACard: TAtlasSetupCard; AStep: TAtlasSetupStep): Boolean;
  end;

  TAtlasWelcomeStatusRules = class(TInterfacedObject, IAtlasWelcomeStatusRules)
  public
    /// <inheritdoc/>
    function StateButtons(const ARows: TAtlasStateRows): TArray<TAtlasStateButton>;
    /// <inheritdoc/>
    function NearestPoint(AX, ACount, ALeft, AWidth: Integer): Integer;
    /// <inheritdoc/>
    function PointX(AIndex, ACount, ALeft, AWidth: Integer): Integer;
    /// <inheritdoc/>
    function PointY(AValue, ALow, AHigh, ATop, AHeight: Integer): Integer;
    /// <inheritdoc/>
    function ShortCommit(const ARevision: string): string;
    /// <inheritdoc/>
    function ValueText(ASeries: TAtlasTrendSeries; ATenths: Integer; ADecimal: Char): string;
    /// <inheritdoc/>
    procedure UnsavedAge(ASince, ANowUtc: TDateTime; out AValue: Integer; out AUnit: TAtlasUnsavedAgeUnit);
    /// <inheritdoc/>
    function PlacesText(const AItem: TAtlasUnsavedItem; const AName: string): string;
    /// <inheritdoc/>
    function NewsOrdered(const AItems: TArray<TAtlasWhatsNewItem>): TArray<TAtlasWhatsNewItem>;
    /// <inheritdoc/>
    function NewsTitle(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
    /// <inheritdoc/>
    function NewsText(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
  end;

  TAtlasWelcomeScrollRules = class(TInterfacedObject, IAtlasWelcomeScrollRules)
  public
    /// <inheritdoc/>
    function MaxPosition(AContent, APage: Integer): Integer;
    /// <inheritdoc/>
    function Clamp(APosition, AMax: Integer): Integer;
    /// <inheritdoc/>
    function CanScroll(APosition, AMax, ADelta: Integer): Boolean;
    /// <inheritdoc/>
    function WheelPixels(var ARest: Integer; ADelta, ALines, ALineHeight, APage: Integer): Integer;
    /// <inheritdoc/>
    function WheelLines(var ARest: Integer; ADelta, ALines: Integer): Integer;
    /// <inheritdoc/>
    function KeyPosition(AKey: TAtlasWelcomeScrollKey; APosition, AMax, APage, ALineHeight: Integer): Integer;
    /// <inheritdoc/>
    function EdgeScroll(AY, AHeight, AEdge, AMaxStep: Integer): Integer;
  end;

  TAtlasOwnTileInputRules = class(TInterfacedObject, IAtlasOwnTileInputRules)
  public
    /// <inheritdoc/>
    function Missing(const ATile: TAtlasOwnTile): TAtlasOwnTileMissing;
    /// <inheritdoc/>
    function ForDialog(const ATile: TAtlasOwnTile): TAtlasOwnTile;
    /// <inheritdoc/>
    function Clean(const ATile: TAtlasOwnTile): TAtlasOwnTile;
    /// <inheritdoc/>
    function RefreshMinutes(ACurrent: Integer): TArray<Integer>;
    /// <inheritdoc/>
    function NewLinkList(const ALinks: TArray<TAtlasOwnTileLink>;
      const ACommands: TArray<TAtlasOwnTileCommand>): IAtlasOwnTileLinkList;
  end;

  TAtlasWelcomeRuleProviders = class
  public
    /// <summary>Alle Regeln der Willkommensseite.</summary>
    class function All: TAtlasWelcomeRuleSet; static;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.OwnTileInput,
  Atlas.IDE.Welcome.Page.Internals.Scroll,
  Atlas.Text.PortablePaths,
  Atlas.IDE.Welcome.Page.Internals.Continue,
  Atlas.IDE.Welcome.Page.Internals.Saved,
  Atlas.IDE.Welcome.Page.Internals.Greeting,
  Atlas.IDE.Welcome.Page.Internals.Help,
  Atlas.IDE.Welcome.Page.Internals.Projects,
  Atlas.IDE.Welcome.Page.Internals.QuickActions,
  Atlas.IDE.Welcome.Page.Internals.Search,
  Atlas.IDE.Welcome.Page.Internals.State,
  Atlas.IDE.Welcome.Page.Internals.Trends,
  Atlas.IDE.Welcome.Page.Internals.Unsaved,
  Atlas.IDE.Welcome.Page.Internals.WhatsNew,
  Atlas.IDE.Welcome.Page.Internals.Setup,
  Atlas.IDE.Welcome.Page.Internals.Layout,
  Atlas.Plugin.Commands.Tips;

{ TAtlasWelcomeBoardRules }

function TAtlasWelcomeBoardRules.Atlas: TAtlasWelcomeLayout;
begin
  Result := TAtlasWelcomeLayout.Atlas;
end;

function TAtlasWelcomeBoardRules.Cells(const ALayout: TAtlasWelcomeLayout;
  const ASections: TArray<TAtlasWelcomeSection>;
  AColumns: Integer): TAtlasWelcomeCells;
begin
  Result := ALayout.Cells(ASections, AColumns);
end;

function TAtlasWelcomeBoardRules.MovedTo(const ALayout: TAtlasWelcomeLayout; const AId: string; AColumn: Integer;
  const ABeforeId: string): TAtlasWelcomeLayout;
begin
  Result := ALayout.MovedTo(AId, AColumn, ABeforeId);
end;

function TAtlasWelcomeBoardRules.MovedBy(const ALayout: TAtlasWelcomeLayout; const AId: string;
  ADirection: TAtlasWelcomeMove;
  const ASections: TArray<TAtlasWelcomeSection>; out AMoved: TAtlasWelcomeLayout): Boolean;
begin
  Result := ALayout.MovedBy(AId, ADirection, ASections, AMoved);
end;

function TAtlasWelcomeBoardRules.WithWidth(const ALayout: TAtlasWelcomeLayout; const AId: string;
  AWidth: Integer): TAtlasWelcomeLayout;
begin
  Result := ALayout.WithWidth(AId, AWidth);
end;

function TAtlasWelcomeBoardRules.WidthOf(const ALayout: TAtlasWelcomeLayout; const AId: string): Integer;
begin
  Result := ALayout.WidthOf(AId);
end;

function TAtlasWelcomeBoardRules.WithColumns(const ALayout: TAtlasWelcomeLayout;
  AColumns: Integer): TAtlasWelcomeLayout;
begin
  Result := ALayout.WithColumns(AColumns);
end;

function TAtlasWelcomeBoardRules.Same(const ALeft, ARight: TAtlasWelcomeLayout): Boolean;
begin
  Result := TAtlasWelcomeLayout.Same(ALeft, ARight);
end;

{ TAtlasWelcomeContinueRules }

function TAtlasWelcomeContinueRules.Age(AAtLocal, ANowLocal: TDateTime; out AValue: Integer): TAtlasContinueAge;
begin
  Result := TAtlasWelcomeContinue.Age(AAtLocal, ANowLocal, AValue);
end;

function TAtlasWelcomeContinueRules.Place(const AItem: TAtlasSavedItem): string;
begin
  Result := AItem.Place;
end;

function TAtlasWelcomeContinueRules.Filter(const AItems: TAtlasSavedItems; const APattern: string): TAtlasSavedItems;
begin
  Result := TAtlasWelcomeSaved.Filter(AItems, APattern);
end;

{ TAtlasWelcomeHeaderRules }

function TAtlasWelcomeHeaderRules.DayTimeOf(AHour: Integer): TAtlasDayTime;
begin
  Result := TAtlasWelcomeGreeting.DayTimeOf(AHour);
end;

function TAtlasWelcomeHeaderRules.HelpEnabled(AButton: TAtlasHelpButton; AKeysAvailable: Boolean): Boolean;
begin
  Result := TAtlasHelp.Enabled(AButton, AKeysAvailable);
end;

function TAtlasWelcomeHeaderRules.TipImage(const AFileName: string; AShownWidth: Integer): string;
begin
  Result := TAtlasTipCatalog.ImageFor(AFileName, AShownWidth);
end;

function TAtlasWelcomeHeaderRules.TipImageWidth: Integer;
begin
  Result := TAtlasTipCatalog.cImageWidth;
end;

function TAtlasWelcomeHeaderRules.TipImageHeight: Integer;
begin
  Result := TAtlasTipCatalog.cImageHeight;
end;

{ TAtlasWelcomeProjectRules }

function TAtlasWelcomeProjectRules.Pills(const AEntry: TAtlasProjectEntry): TArray<TAtlasProjectPill>;
begin
  Result := TAtlasWelcomeProjects.Pills(AEntry);
end;

function TAtlasWelcomeProjectRules.Level(const APills: TArray<TAtlasProjectPill>): TAtlasProjectPillLevel;
begin
  Result := TAtlasWelcomeProjects.Level(APills);
end;

function TAtlasWelcomeProjectRules.ShortPath(const APath: string; AMaxLength: Integer): string;
begin
  Result := TPortablePaths.Shorten(APath, AMaxLength);
end;

{ TAtlasWelcomeQuickActionRules }

function TAtlasWelcomeQuickActionRules.ActionForKey(AShortCut, ABuildKey, ATestKey: Integer;
  AItems: TAtlasQuickActions; out AAction: TAtlasQuickAction): Boolean;
begin
  Result := TAtlasWelcomeQuickActions.ActionForKey(AShortCut, ABuildKey, ATestKey, AItems, AAction);
end;

function TAtlasWelcomeQuickActionRules.IndexOf(const AButtons: TAtlasQuickActionButtons;
  AAction: TAtlasQuickAction): Integer;
begin
  Result := TAtlasWelcomeQuickActions.IndexOf(AButtons, AAction);
end;

function TAtlasWelcomeQuickActionRules.MoveButton(const AButtons: TAtlasQuickActionButtons; ACurrent,
  ADelta: Integer): Integer;
begin
  Result := TAtlasWelcomeQuickActions.MoveButton(AButtons, ACurrent, ADelta);
end;

function TAtlasWelcomeQuickActionRules.MoveRow(ARow, ADelta, ACount: Integer): Integer;
begin
  Result := TAtlasWelcomeQuickActions.MoveRow(ARow, ADelta, ACount);
end;

function TAtlasWelcomeQuickActionRules.NormalizedConsole(const AText: string): string;
begin
  Result := TAtlasWelcomeQuickActions.NormalizedConsole(AText);
end;

{ TAtlasWelcomeSearchRules }

function TAtlasWelcomeSearchRules.Flatten(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeHit>;
begin
  Result := TAtlasWelcomeSearch.Flatten(AResults);
end;

function TAtlasWelcomeSearchRules.Rows(const AResults: TArray<TAtlasWelcomeSearchResult>):
  TArray<TAtlasWelcomeSearchRow>;
begin
  Result := TAtlasWelcomeSearch.Rows(AResults);
end;

function TAtlasWelcomeSearchRules.FirstRow(const ARows: TArray<TAtlasWelcomeSearchRow>;
  ASelected, AFirst, AVisible: Integer): Integer;
begin
  Result := TAtlasWelcomeSearch.FirstRow(ARows, ASelected, AFirst, AVisible);
end;

{ TAtlasWelcomeSetupRules }

function TAtlasWelcomeSetupRules.Elapsed(AStarted, ANow: UInt64): Integer;
begin
  Result := TAtlasSetupCards.Elapsed(AStarted, ANow);
end;

function TAtlasWelcomeSetupRules.Lines(const ASetup: TAtlasProjectSetup; AMax: Integer;
  out AMore: Integer): TArray<TAtlasSetupLine>;
begin
  Result := TAtlasSetupCards.Lines(ASetup, AMax, AMore);
end;

function TAtlasWelcomeSetupRules.MacroList(const AMacros: TArray<string>): string;
begin
  Result := TAtlasSetupCards.MacroList(AMacros);
end;

function TAtlasWelcomeSetupRules.StepDone(const ACard: TAtlasSetupCard; AStep: TAtlasSetupStep): Boolean;
begin
  Result := ACard.StepDone(AStep);
end;

{ TAtlasWelcomeStatusRules }

function TAtlasWelcomeStatusRules.StateButtons(const ARows: TAtlasStateRows): TArray<TAtlasStateButton>;
begin
  Result := TAtlasWelcomeState.Buttons(ARows);
end;

function TAtlasWelcomeStatusRules.NearestPoint(AX, ACount, ALeft, AWidth: Integer): Integer;
begin
  Result := TAtlasWelcomeTrends.NearestPoint(AX, ACount, ALeft, AWidth);
end;

function TAtlasWelcomeStatusRules.PointX(AIndex, ACount, ALeft, AWidth: Integer): Integer;
begin
  Result := TAtlasWelcomeTrends.PointX(AIndex, ACount, ALeft, AWidth);
end;

function TAtlasWelcomeStatusRules.PointY(AValue, ALow, AHigh, ATop, AHeight: Integer): Integer;
begin
  Result := TAtlasWelcomeTrends.PointY(AValue, ALow, AHigh, ATop, AHeight);
end;

function TAtlasWelcomeStatusRules.ShortCommit(const ARevision: string): string;
begin
  Result := TAtlasWelcomeTrends.ShortCommit(ARevision);
end;

function TAtlasWelcomeStatusRules.ValueText(ASeries: TAtlasTrendSeries; ATenths: Integer; ADecimal: Char): string;
begin
  Result := TAtlasWelcomeTrends.ValueText(ASeries, ATenths, ADecimal);
end;

procedure TAtlasWelcomeStatusRules.UnsavedAge(ASince, ANowUtc: TDateTime; out AValue: Integer;
  out AUnit: TAtlasUnsavedAgeUnit);
begin
  TAtlasWelcomeUnsaved.Age(ASince, ANowUtc, AValue, AUnit);
end;

function TAtlasWelcomeStatusRules.PlacesText(const AItem: TAtlasUnsavedItem; const AName: string): string;
begin
  Result := TAtlasWelcomeUnsaved.PlacesText(AItem, AName);
end;

function TAtlasWelcomeStatusRules.NewsOrdered(const AItems: TArray<TAtlasWhatsNewItem>): TArray<TAtlasWhatsNewItem>;
begin
  Result := TAtlasWhatsNew.Ordered(AItems);
end;

function TAtlasWelcomeStatusRules.NewsTitle(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
begin
  Result := AItem.TitleFor(AEnglish);
end;

function TAtlasWelcomeStatusRules.NewsText(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
begin
  Result := AItem.TextFor(AEnglish);
end;

{ TAtlasWelcomeScrollRules }

function TAtlasWelcomeScrollRules.MaxPosition(AContent, APage: Integer): Integer;
begin
  Result := TAtlasWelcomeScroll.MaxPosition(AContent, APage);
end;

function TAtlasWelcomeScrollRules.Clamp(APosition, AMax: Integer): Integer;
begin
  Result := TAtlasWelcomeScroll.Clamp(APosition, AMax);
end;

function TAtlasWelcomeScrollRules.CanScroll(APosition, AMax, ADelta: Integer): Boolean;
begin
  Result := TAtlasWelcomeScroll.CanScroll(APosition, AMax, ADelta);
end;

function TAtlasWelcomeScrollRules.WheelPixels(var ARest: Integer; ADelta, ALines, ALineHeight, APage: Integer): Integer;
begin
  Result := TAtlasWelcomeScroll.WheelPixels(ARest, ADelta, ALines, ALineHeight, APage);
end;

function TAtlasWelcomeScrollRules.WheelLines(var ARest: Integer; ADelta, ALines: Integer): Integer;
begin
  Result := TAtlasWelcomeScroll.WheelLines(ARest, ADelta, ALines);
end;

function TAtlasWelcomeScrollRules.KeyPosition(AKey: TAtlasWelcomeScrollKey;
  APosition, AMax, APage, ALineHeight: Integer): Integer;
begin
  Result := TAtlasWelcomeScroll.KeyPosition(AKey, APosition, AMax, APage, ALineHeight);
end;

function TAtlasWelcomeScrollRules.EdgeScroll(AY, AHeight, AEdge, AMaxStep: Integer): Integer;
begin
  Result := TAtlasWelcomeScroll.EdgeScroll(AY, AHeight, AEdge, AMaxStep);
end;

{ TAtlasOwnTileInputRules }

function TAtlasOwnTileInputRules.Missing(const ATile: TAtlasOwnTile): TAtlasOwnTileMissing;
begin
  Result := TAtlasOwnTileInput.Missing(ATile);
end;

function TAtlasOwnTileInputRules.ForDialog(const ATile: TAtlasOwnTile): TAtlasOwnTile;
begin
  Result := TAtlasOwnTileInput.ForDialog(ATile);
end;

function TAtlasOwnTileInputRules.Clean(const ATile: TAtlasOwnTile): TAtlasOwnTile;
begin
  Result := TAtlasOwnTileInput.Clean(ATile);
end;

function TAtlasOwnTileInputRules.RefreshMinutes(ACurrent: Integer): TArray<Integer>;
begin
  Result := TAtlasOwnTileInput.RefreshMinutes(ACurrent);
end;

function TAtlasOwnTileInputRules.NewLinkList(const ALinks: TArray<TAtlasOwnTileLink>;
  const ACommands: TArray<TAtlasOwnTileCommand>): IAtlasOwnTileLinkList;
begin
  Result := TAtlasOwnTileLinkList.Create(ALinks, ACommands);
end;

{ TAtlasWelcomeRuleProviders }

class function TAtlasWelcomeRuleProviders.All: TAtlasWelcomeRuleSet;
begin
  Result.Board := TAtlasWelcomeBoardRules.Create;
  Result.Work := TAtlasWelcomeContinueRules.Create;
  Result.Header := TAtlasWelcomeHeaderRules.Create;
  Result.Projects := TAtlasWelcomeProjectRules.Create;
  Result.QuickActions := TAtlasWelcomeQuickActionRules.Create;
  Result.Search := TAtlasWelcomeSearchRules.Create;
  Result.Setup := TAtlasWelcomeSetupRules.Create;
  Result.Status := TAtlasWelcomeStatusRules.Create;
  Result.Scroll := TAtlasWelcomeScrollRules.Create;
  Result.OwnTiles := TAtlasOwnTileInputRules.Create;
end;

end.
