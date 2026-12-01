unit Atlas.IDE.Welcome.Page.Providers.Rules;

// Umsetzung der Regeln aus Atlas.IDE.Welcome.Page.Contract.Rules: reicht jede Frage der Ansichten an die Logik
// des Features weiter. Die Shell holt den Satz über TAtlasWelcomeRuleProviders.All.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  TAtlasWelcomeBoardRules = class(TInterfacedObject, IAtlasWelcomeBoardRules)
  public
    function Atlas: TAtlasWelcomeLayout;
    function Cells(const ALayout: TAtlasWelcomeLayout; const ASections: TArray<TAtlasWelcomeSection>;
      AColumns: Integer): TAtlasWelcomeCells;
    function MovedTo(const ALayout: TAtlasWelcomeLayout; const AId: string; AColumn: Integer;
      const ABeforeId: string): TAtlasWelcomeLayout;
    function MovedBy(const ALayout: TAtlasWelcomeLayout; const AId: string; ADirection: TAtlasWelcomeMove;
      const ASections: TArray<TAtlasWelcomeSection>; out AMoved: TAtlasWelcomeLayout): Boolean;
    function WithWidth(const ALayout: TAtlasWelcomeLayout; const AId: string; AWidth: Integer): TAtlasWelcomeLayout;
    function WidthOf(const ALayout: TAtlasWelcomeLayout; const AId: string): Integer;
    function WithColumns(const ALayout: TAtlasWelcomeLayout; AColumns: Integer): TAtlasWelcomeLayout;
    function Same(const ALeft, ARight: TAtlasWelcomeLayout): Boolean;
  end;

  TAtlasWelcomeContinueRules = class(TInterfacedObject, IAtlasWelcomeContinueRules)
  public
    function Age(AAtLocal, ANowLocal: TDateTime; out AValue: Integer): TAtlasContinueAge;
    function Place(const AItem: TAtlasSavedItem): string;
    function Filter(const AItems: TAtlasSavedItems; const APattern: string): TAtlasSavedItems;
  end;

  TAtlasWelcomeHeaderRules = class(TInterfacedObject, IAtlasWelcomeHeaderRules)
  public
    function DayTimeOf(AHour: Integer): TAtlasDayTime;
    function HelpEnabled(AButton: TAtlasHelpButton; AKeysAvailable: Boolean): Boolean;
    function TipImage(const AFileName: string; AShownWidth: Integer): string;
    function TipImageWidth: Integer;
    function TipImageHeight: Integer;
  end;

  TAtlasWelcomeProjectRules = class(TInterfacedObject, IAtlasWelcomeProjectRules)
  public
    function Pills(const AEntry: TAtlasProjectEntry): TArray<TAtlasProjectPill>;
    function Level(const APills: TArray<TAtlasProjectPill>): TAtlasProjectPillLevel;
    function ShortPath(const APath: string; AMaxLength: Integer): string;
  end;

  TAtlasWelcomeQuickActionRules = class(TInterfacedObject, IAtlasWelcomeQuickActionRules)
  public
    function ActionForKey(AShortCut, ABuildKey, ATestKey: Integer; AItems: TAtlasQuickActions;
      out AAction: TAtlasQuickAction): Boolean;
    function IndexOf(const AButtons: TAtlasQuickActionButtons; AAction: TAtlasQuickAction): Integer;
    function MoveButton(const AButtons: TAtlasQuickActionButtons; ACurrent, ADelta: Integer): Integer;
    function MoveRow(ARow, ADelta, ACount: Integer): Integer;
    function NormalizedConsole(const AText: string): string;
  end;

  TAtlasWelcomeSearchRules = class(TInterfacedObject, IAtlasWelcomeSearchRules)
  public
    function Flatten(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeHit>;
    function Rows(const AResults: TArray<TAtlasWelcomeSearchResult>): TArray<TAtlasWelcomeSearchRow>;
  end;

  TAtlasWelcomeSetupRules = class(TInterfacedObject, IAtlasWelcomeSetupRules)
  public
    function Elapsed(AStarted, ANow: UInt64): Integer;
    function Lines(const ASetup: TAtlasProjectSetup; AMax: Integer; out AMore: Integer): TArray<TAtlasSetupLine>;
    function MacroList(const AMacros: TArray<string>): string;
    function StepDone(const ACard: TAtlasSetupCard; AStep: TAtlasSetupStep): Boolean;
  end;

  TAtlasWelcomeStatusRules = class(TInterfacedObject, IAtlasWelcomeStatusRules)
  public
    function StateButtons(const ARows: TAtlasStateRows): TArray<TAtlasStateButton>;
    function NearestPoint(AX, ACount, ALeft, AWidth: Integer): Integer;
    function PointX(AIndex, ACount, ALeft, AWidth: Integer): Integer;
    function PointY(AValue, ALow, AHigh, ATop, AHeight: Integer): Integer;
    function ShortCommit(const ARevision: string): string;
    function ValueText(ASeries: TAtlasTrendSeries; ATenths: Integer; ADecimal: Char): string;
    procedure UnsavedAge(ASince, ANowUtc: TDateTime; out AValue: Integer; out AUnit: TAtlasUnsavedAgeUnit);
    function PlacesText(const AItem: TAtlasUnsavedItem; const AName: string): string;
    function NewsOrdered(const AItems: TArray<TAtlasWhatsNewItem>): TArray<TAtlasWhatsNewItem>;
    function NewsTitle(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
    function NewsText(const AItem: TAtlasWhatsNewItem; AEnglish: Boolean): string;
  end;

  TAtlasWelcomeRuleProviders = class
  public
    /// <summary>Alle Regeln der Willkommensseite.</summary>
    class function All: TAtlasWelcomeRuleSet; static;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Layout,
  Atlas.IDE.Welcome.Page.Continue,
  Atlas.IDE.Welcome.Page.Saved,
  Atlas.IDE.Welcome.Page.Greeting,
  Atlas.IDE.Welcome.Page.Help,
  Atlas.IDE.Welcome.Page.Discover,
  Atlas.IDE.Welcome.Page.Projects,
  Atlas.IDE.Welcome.Page.QuickActions,
  Atlas.IDE.Welcome.Page.Search,
  Atlas.IDE.Welcome.Page.Setup,
  Atlas.IDE.Welcome.Page.State,
  Atlas.IDE.Welcome.Page.Trends,
  Atlas.IDE.Welcome.Page.Unsaved,
  Atlas.IDE.Welcome.Page.WhatsNew;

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
  Result := TAtlasDiscover.ImageFor(AFileName, AShownWidth);
end;

function TAtlasWelcomeHeaderRules.TipImageWidth: Integer;
begin
  Result := TAtlasDiscover.cImageWidth;
end;

function TAtlasWelcomeHeaderRules.TipImageHeight: Integer;
begin
  Result := TAtlasDiscover.cImageHeight;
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
  Result := TAtlasWelcomeProjects.ShortPath(APath, AMaxLength);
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

{ TAtlasWelcomeSetupRules }

function TAtlasWelcomeSetupRules.Elapsed(AStarted, ANow: UInt64): Integer;
begin
  Result := TAtlasWelcomeSetup.Elapsed(AStarted, ANow);
end;

function TAtlasWelcomeSetupRules.Lines(const ASetup: TAtlasProjectSetup; AMax: Integer;
  out AMore: Integer): TArray<TAtlasSetupLine>;
begin
  Result := TAtlasWelcomeSetup.Lines(ASetup, AMax, AMore);
end;

function TAtlasWelcomeSetupRules.MacroList(const AMacros: TArray<string>): string;
begin
  Result := TAtlasWelcomeSetup.MacroList(AMacros);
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
end;

end.
