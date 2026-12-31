/// <summary>Umsetzung der Verträge von „Units suchen“ über die Klassen des Features.</summary>
/// <remarks>
/// Umsetzung von IAtlasUnitSearchLogic, IAtlasUseUnitLogic und IAtlasUnitSearchState
/// (Atlas.IDE.Search.UnitSearch.Contract) über die Klassen des Features: TAtlasUnitSearch, TAtlasUnitQuery,
/// TAtlasPreviewSections, TAtlasUseUnit, TAtlasUnitSearchPlan und TAtlasUnitSearchState. Erzeugt die Shell; Fenster
/// und Befehle kennen nur den Vertrag.</remarks>
unit Atlas.IDE.Search.UnitSearch.Providers.Logic;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Base.Foundation.RecentFiles,
  Atlas.IDE.Search.UnitSearch.Contract;

type
  /// <summary>IAtlasUseUnitLogic über TAtlasUseUnit.</summary>
  TAtlasUseUnitLogic = class(TInterfacedObject, IAtlasUseUnitLogic)
  public
    /// <inheritdoc/>
    function UseUnitArguments(const AUri: string): string;
    /// <inheritdoc/>
    function ParseUseUnit(const AJson: string; out AInfo: TAtlasUseUnitInfo): Boolean;
    /// <inheritdoc/>
    function UseUnitMarks(const AInfo: TAtlasUseUnitInfo; const AEntries: TAtlasUnitEntries): TArray<TAtlasUseUnitMark>;
    /// <inheritdoc/>
    function CycleState(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): TAtlasUseUnitCycleState;
    /// <inheritdoc/>
    function CyclePath(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
    /// <inheritdoc/>
    function CycleVia(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
    /// <inheritdoc/>
    function Addable(const AInfo: TAtlasUseUnitInfo; const AEntries: TArray<TAtlasUnitEntry>): TArray<TAtlasUnitEntry>;
    /// <inheritdoc/>
    function UseUnitAddUsesArguments(const AUri: string; const ANames: TArray<string>;
      ASection: TAtlasUseUnitSection): string;
    /// <inheritdoc/>
    function SectionText(ASection: TAtlasUseUnitSection): string;
  end;

  TAtlasUnitSearchLogic = class(TInterfacedObject, IAtlasUnitSearchLogic)
  public
    /// <inheritdoc/>
    function EntriesFromJson(const AValue: TJSONValue; const AActiveProject: string;
      const AUriToPath: TFunc<string, string>): TAtlasUnitEntries;
    /// <inheritdoc/>
    function UnitsArguments(ACaptions: Boolean): string;
    /// <inheritdoc/>
    function GroupingFromText(const AText: string): TAtlasUnitGrouping;
    /// <inheritdoc/>
    function PathStyleFromText(const AText: string): TAtlasUnitPathStyle;
    /// <inheritdoc/>
    function OriginsForScope(const AScope: string): TAtlasUnitOrigins;
    /// <inheritdoc/>
    procedure SortByName(var AEntries: TAtlasUnitEntries);
    /// <inheritdoc/>
    function Order(const AEntries: TAtlasUnitEntries; const AQuery: TAtlasUnitQuery; AOrigins: TAtlasUnitOrigins;
      AKinds: TAtlasUnitKinds; const ACandidates: TArray<Integer>; ACandidatesOnly: Boolean): TArray<Integer>;
    /// <inheritdoc/>
    function Rows(const AEntries: TAtlasUnitEntries; const AOrder: TArray<Integer>;
      const ALayout: TAtlasUnitLayout): TAtlasUnitRows;
    /// <inheritdoc/>
    function Layout(AGrouping: TAtlasUnitGrouping; const ARoot, AActiveProject: string;
      const ACollapsed: TArray<string>; ASearching: Boolean): TAtlasUnitLayout;
    /// <inheritdoc/>
    function MiddleEllipsis(const AText: string; AMax: Integer): string;
    /// <inheritdoc/>
    function DisplayPath(const AFileName, ARoot: string; AStyle: TAtlasUnitPathStyle; AMax: Integer): string;
    /// <inheritdoc/>
    function ParseQuery(const AInput: string; ASyntax: Boolean): TAtlasUnitQuery;
    /// <inheritdoc/>
    function IsFilter(const AToken: string): Boolean;
    /// <inheritdoc/>
    function QueryHasWords(const AQuery: TAtlasUnitQuery): Boolean;
    /// <inheritdoc/>
    function QueryNarrows(const AQuery, APrevious: TAtlasUnitQuery): Boolean;
    /// <inheritdoc/>
    function PreviewFromJson(const AValue: TJSONValue; const AUriToPath: TFunc<string, string>): TAtlasUnitPreview;
    /// <inheritdoc/>
    function ArrangeSections(const AInputs: TAtlasSectionInputs; const AChoices: TAtlasSectionChoices;
      AAvailable: Integer; AAutoCollapse: Boolean): TAtlasSectionStates;
    /// <inheritdoc/>
    function SectionToggled(AState: TAtlasSectionState): TAtlasSectionChoice;
    /// <inheritdoc/>
    function SectionIsOpen(AState: TAtlasSectionState): Boolean;
    /// <inheritdoc/>
    function FormKinds: TAtlasUnitKinds;
    /// <inheritdoc/>
    function IdeActionName(AMode: TAtlasUnitSearchMode): string;
    /// <inheritdoc/>
    function IdeActionKey(AMode: TAtlasUnitSearchMode): string;
    /// <inheritdoc/>
    function Replaces(AMode: TAtlasUnitSearchMode; ASearch, AUseUnit, AForms: Boolean): Boolean;
    /// <inheritdoc/>
    function TakesAction(AEnabled, AReplaces, AShift, ADisabled: Boolean): Boolean;
    /// <inheritdoc/>
    function KeepsWindow(ACurrentMode, AMode: TAtlasUnitSearchMode; const ACurrentTarget, ATarget: string): Boolean;
    /// <inheritdoc/>
    procedure GroupInfo(const AGroupFile, AProjectFile: string; out AGroup, AActiveProject, ARoot: string);
    /// <inheritdoc/>
    function TargetUnit(AMode: TAtlasUnitSearchMode; const ATargetFile: string): string;
    /// <inheritdoc/>
    function UsesTarget(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function UsesNames(const AEntries: TArray<TAtlasUnitEntry>): TArray<string>;
    /// <inheritdoc/>
    function UnitList(const AEntries: TArray<TAtlasUnitEntry>): string;
    /// <inheritdoc/>
    procedure MarkOpen(var AEntries: TAtlasUnitEntries; const AOpenFiles: TArray<string>);
    /// <inheritdoc/>
    procedure MarkRecent(var AEntries: TAtlasUnitEntries; const AFiles: TArray<TAtlasRecentFile>);
    /// <inheritdoc/>
    function RecentAge(AOpened, ANow: TDateTime; out AValue: Integer): TAtlasUnitAge;
    /// <inheritdoc/>
    function PreviewArguments(const AUri: string; AForm, AUsedBy: Boolean): string;
    /// <inheritdoc/>
    function AddUsesArguments(const AUri: string; const ANames: TArray<string>): string;
    /// <inheritdoc/>
    function UseUnit: IAtlasUseUnitLogic;
    /// <inheritdoc/>
    function NewState: IAtlasUnitSearchState;
  end;

implementation

uses
  Atlas.IDE.Search.UnitSearch.Internals.Model,
  Atlas.IDE.Search.UnitSearch.Internals.Sections,
  Atlas.IDE.Search.UnitSearch.Internals.UseUnit,
  Atlas.IDE.Search.UnitSearch.Internals.Plan,
  Atlas.IDE.Search.UnitSearch.Internals.State;

{ TAtlasUnitSearchLogic }

function TAtlasUnitSearchLogic.EntriesFromJson(const AValue: TJSONValue; const AActiveProject: string;
  const AUriToPath: TFunc<string, string>): TAtlasUnitEntries;
begin
  Result := TAtlasUnitSearch.FromJson(AValue, AActiveProject, AUriToPath);
end;

function TAtlasUnitSearchLogic.UnitsArguments(ACaptions: Boolean): string;
begin
  Result := TAtlasUnitSearch.UnitsArguments(ACaptions);
end;

function TAtlasUnitSearchLogic.GroupingFromText(const AText: string): TAtlasUnitGrouping;
begin
  Result := TAtlasUnitSearch.GroupingFromText(AText);
end;

function TAtlasUnitSearchLogic.PathStyleFromText(const AText: string): TAtlasUnitPathStyle;
begin
  Result := TAtlasUnitSearch.PathStyleFromText(AText);
end;

function TAtlasUnitSearchLogic.OriginsForScope(const AScope: string): TAtlasUnitOrigins;
begin
  Result := TAtlasUnitSearch.OriginsForScope(AScope);
end;

procedure TAtlasUnitSearchLogic.SortByName(var AEntries: TAtlasUnitEntries);
begin
  TAtlasUnitSearch.SortByName(AEntries);
end;

function TAtlasUnitSearchLogic.Order(const AEntries: TAtlasUnitEntries; const AQuery: TAtlasUnitQuery;
  AOrigins: TAtlasUnitOrigins; AKinds: TAtlasUnitKinds; const ACandidates: TArray<Integer>;
  ACandidatesOnly: Boolean): TArray<Integer>;
begin
  if ACandidatesOnly then
  begin
    Result := TAtlasUnitSearch.Order(AEntries, AQuery, AOrigins, AKinds, ACandidates);
  end
  else
  begin
    Result := TAtlasUnitSearch.Order(AEntries, AQuery, AOrigins, AKinds);
  end;
end;

function TAtlasUnitSearchLogic.Rows(const AEntries: TAtlasUnitEntries; const AOrder: TArray<Integer>;
  const ALayout: TAtlasUnitLayout): TAtlasUnitRows;
begin
  Result := TAtlasUnitSearch.Rows(AEntries, AOrder, ALayout);
end;

function TAtlasUnitSearchLogic.Layout(AGrouping: TAtlasUnitGrouping; const ARoot, AActiveProject: string;
  const ACollapsed: TArray<string>; ASearching: Boolean): TAtlasUnitLayout;
begin
  Result := TAtlasUnitLayout.Create(AGrouping, ARoot, AActiveProject, ACollapsed, ASearching);
end;

function TAtlasUnitSearchLogic.MiddleEllipsis(const AText: string; AMax: Integer): string;
begin
  Result := TAtlasUnitSearch.MiddleEllipsis(AText, AMax);
end;

function TAtlasUnitSearchLogic.DisplayPath(const AFileName, ARoot: string; AStyle: TAtlasUnitPathStyle;
  AMax: Integer): string;
begin
  Result := TAtlasUnitSearch.DisplayPath(AFileName, ARoot, AStyle, AMax);
end;

function TAtlasUnitSearchLogic.ParseQuery(const AInput: string; ASyntax: Boolean): TAtlasUnitQuery;
begin
  Result := TAtlasUnitQuery.Parse(AInput, ASyntax);
end;

function TAtlasUnitSearchLogic.IsFilter(const AToken: string): Boolean;
begin
  Result := TAtlasUnitQuery.IsFilter(AToken);
end;

function TAtlasUnitSearchLogic.QueryHasWords(const AQuery: TAtlasUnitQuery): Boolean;
begin
  Result := AQuery.HasWords;
end;

function TAtlasUnitSearchLogic.QueryNarrows(const AQuery, APrevious: TAtlasUnitQuery): Boolean;
begin
  Result := AQuery.Narrows(APrevious);
end;

function TAtlasUnitSearchLogic.PreviewFromJson(const AValue: TJSONValue;
  const AUriToPath: TFunc<string, string>): TAtlasUnitPreview;
begin
  Result := TAtlasUnitPreview.FromJson(AValue, AUriToPath);
end;

function TAtlasUnitSearchLogic.ArrangeSections(const AInputs: TAtlasSectionInputs;
  const AChoices: TAtlasSectionChoices; AAvailable: Integer; AAutoCollapse: Boolean): TAtlasSectionStates;
begin
  Result := TAtlasPreviewSections.Arrange(AInputs, AChoices, AAvailable, AAutoCollapse);
end;

function TAtlasUnitSearchLogic.SectionToggled(AState: TAtlasSectionState): TAtlasSectionChoice;
begin
  Result := TAtlasPreviewSections.Toggled(AState);
end;

function TAtlasUnitSearchLogic.SectionIsOpen(AState: TAtlasSectionState): Boolean;
begin
  Result := TAtlasPreviewSections.IsOpen(AState);
end;

function TAtlasUseUnitLogic.UseUnitArguments(const AUri: string): string;
begin
  Result := TAtlasUseUnit.Arguments(AUri);
end;

function TAtlasUseUnitLogic.ParseUseUnit(const AJson: string; out AInfo: TAtlasUseUnitInfo): Boolean;
begin
  Result := TAtlasUseUnit.Parse(AJson, AInfo);
end;

function TAtlasUseUnitLogic.UseUnitMarks(const AInfo: TAtlasUseUnitInfo;
  const AEntries: TAtlasUnitEntries): TArray<TAtlasUseUnitMark>;
begin
  Result := TAtlasUseUnit.Marks(AInfo, AEntries);
end;

function TAtlasUseUnitLogic.CycleState(const ACycle: TAtlasUseUnitCycle;
  ASection: TAtlasUseUnitSection): TAtlasUseUnitCycleState;
begin
  Result := TAtlasUseUnit.CycleState(ACycle, ASection);
end;

function TAtlasUseUnitLogic.CyclePath(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
begin
  Result := TAtlasUseUnit.CyclePath(ACycle, ASection);
end;

function TAtlasUseUnitLogic.CycleVia(const ACycle: TAtlasUseUnitCycle; ASection: TAtlasUseUnitSection): string;
begin
  Result := TAtlasUseUnit.CycleVia(ACycle, ASection);
end;

function TAtlasUseUnitLogic.Addable(const AInfo: TAtlasUseUnitInfo;
  const AEntries: TArray<TAtlasUnitEntry>): TArray<TAtlasUnitEntry>;
begin
  Result := TAtlasUseUnit.Addable(AInfo, AEntries);
end;

function TAtlasUseUnitLogic.UseUnitAddUsesArguments(const AUri: string; const ANames: TArray<string>;
  ASection: TAtlasUseUnitSection): string;
begin
  Result := TAtlasUseUnit.AddUsesArguments(AUri, ANames, ASection);
end;

function TAtlasUseUnitLogic.SectionText(ASection: TAtlasUseUnitSection): string;
begin
  Result := TAtlasUseUnit.SectionText(ASection);
end;

function TAtlasUnitSearchLogic.FormKinds: TAtlasUnitKinds;
begin
  Result := TAtlasUseUnit.FormKinds;
end;

function TAtlasUnitSearchLogic.IdeActionName(AMode: TAtlasUnitSearchMode): string;
begin
  Result := TAtlasUnitSearchPlan.IdeActionName(AMode);
end;

function TAtlasUnitSearchLogic.IdeActionKey(AMode: TAtlasUnitSearchMode): string;
begin
  Result := TAtlasUnitSearchPlan.IdeActionKey(AMode);
end;

function TAtlasUnitSearchLogic.Replaces(AMode: TAtlasUnitSearchMode; ASearch, AUseUnit, AForms: Boolean): Boolean;
begin
  Result := TAtlasUnitSearchPlan.Replaces(AMode, ASearch, AUseUnit, AForms);
end;

function TAtlasUnitSearchLogic.TakesAction(AEnabled, AReplaces, AShift, ADisabled: Boolean): Boolean;
begin
  Result := TAtlasUnitSearchPlan.TakesAction(AEnabled, AReplaces, AShift, ADisabled);
end;

function TAtlasUnitSearchLogic.KeepsWindow(ACurrentMode, AMode: TAtlasUnitSearchMode; const ACurrentTarget,
  ATarget: string): Boolean;
begin
  Result := TAtlasUnitSearchPlan.KeepsWindow(ACurrentMode, AMode, ACurrentTarget, ATarget);
end;

procedure TAtlasUnitSearchLogic.GroupInfo(const AGroupFile, AProjectFile: string; out AGroup, AActiveProject,
  ARoot: string);
begin
  TAtlasUnitSearchPlan.GroupInfo(AGroupFile, AProjectFile, AGroup, AActiveProject, ARoot);
end;

function TAtlasUnitSearchLogic.TargetUnit(AMode: TAtlasUnitSearchMode; const ATargetFile: string): string;
begin
  Result := TAtlasUnitSearchPlan.TargetUnit(AMode, ATargetFile);
end;

function TAtlasUnitSearchLogic.UsesTarget(const AFileName: string): Boolean;
begin
  Result := TAtlasUnitSearchPlan.UsesTarget(AFileName);
end;

function TAtlasUnitSearchLogic.UsesNames(const AEntries: TArray<TAtlasUnitEntry>): TArray<string>;
begin
  Result := TAtlasUnitSearchPlan.UsesNames(AEntries);
end;

function TAtlasUnitSearchLogic.UnitList(const AEntries: TArray<TAtlasUnitEntry>): string;
begin
  Result := TAtlasUnitSearchPlan.UnitList(AEntries);
end;

procedure TAtlasUnitSearchLogic.MarkOpen(var AEntries: TAtlasUnitEntries; const AOpenFiles: TArray<string>);
begin
  TAtlasUnitSearchPlan.MarkOpen(AEntries, AOpenFiles);
end;

procedure TAtlasUnitSearchLogic.MarkRecent(var AEntries: TAtlasUnitEntries; const AFiles: TArray<TAtlasRecentFile>);
begin
  TAtlasUnitSearch.MarkRecent(AEntries, AFiles);
end;

function TAtlasUnitSearchLogic.RecentAge(AOpened, ANow: TDateTime; out AValue: Integer): TAtlasUnitAge;
begin
  Result := TAtlasUnitSearch.RecentAge(AOpened, ANow, AValue);
end;

function TAtlasUnitSearchLogic.PreviewArguments(const AUri: string; AForm, AUsedBy: Boolean): string;
begin
  Result := TAtlasUnitSearchPlan.PreviewArguments(AUri, AForm, AUsedBy);
end;

function TAtlasUnitSearchLogic.AddUsesArguments(const AUri: string; const ANames: TArray<string>): string;
begin
  Result := TAtlasUnitSearchPlan.AddUsesArguments(AUri, ANames);
end;

function TAtlasUnitSearchLogic.UseUnit: IAtlasUseUnitLogic;
begin
  Result := TAtlasUseUnitLogic.Create;
end;

function TAtlasUnitSearchLogic.NewState: IAtlasUnitSearchState;
begin
  Result := TAtlasUnitSearchState.Create;
end;

end.
