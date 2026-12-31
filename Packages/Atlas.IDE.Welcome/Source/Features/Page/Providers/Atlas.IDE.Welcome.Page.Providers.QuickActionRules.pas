/// <summary>Umsetzung der Verträge für Schnellaktionen.</summary>
/// <remarks>
/// Reicht die Aufrufe der Shell (Atlas.IDE.Welcome.Page.Contract.QuickActions) an die Logik des Features weiter. Ohne
/// eigenen Zustand; die Aufrufe dürfen aus jedem Thread kommen, soweit der Vertrag nichts anderes sagt.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.QuickActionRules;

interface

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.QuickActions;

type
  /// <summary>Umsetzung von IAtlasQuickActionStepRules.</summary>
  TAtlasQuickActionStepRules = class(TInterfacedObject, IAtlasQuickActionStepRules)
  public
    /// <inheritdoc/>
    function ParseItems(const AText: string): TAtlasQuickActions;
    /// <inheritdoc/>
    function ItemsText(AItems: TAtlasQuickActions): string;
    /// <inheritdoc/>
    function NormalizedItems(const AText: string): string;
    /// <inheritdoc/>
    function NormalizedConsole(const AText: string): string;
    /// <inheritdoc/>
    function PullBlock(const AVcs: TAtlasProjectVcs): TAtlasPullBlock;
    /// <inheritdoc/>
    function IsUpdate(const AVcs: TAtlasProjectVcs): Boolean;
    /// <inheritdoc/>
    function Buttons(AItems: TAtlasQuickActions; const AVcs: TAtlasProjectVcs; ABusy: Boolean;
      AIdeBusy: Boolean): TAtlasQuickActionButtons;
    /// <inheritdoc/>
    function ConsoleCommand(const AProgram, AFolder: string; out AFileName, AParameters: string): Boolean;
    /// <inheritdoc/>
    function ReadTargets(const AText: string): TAtlasProjectTargets;
    /// <inheritdoc/>
    procedure ChooseTarget(const ATargets: TAtlasProjectTargets; const ALastConfiguration, ALastPlatform: string;
      out AConfiguration, APlatform: string);
    /// <inheritdoc/>
    function IsGroup(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function TestProjectFor(const AProject: string; const AExists: TAtlasQuickFileExists;
      const AReadLines: TAtlasQuickReadLines; out ACandidates: TArray<string>): string;
    /// <inheritdoc/>
    procedure AskExternals(var AButtons: TAtlasQuickActionButtons);
    /// <inheritdoc/>
    function ShownItems(AItems: TAtlasQuickActions; ATestRun, AHasTasks: Boolean): TAtlasQuickActions;
    /// <inheritdoc/>
    function AfterBuild(const AError: string; ASucceeded: Boolean; AIndex, ACount: Integer): TAtlasQuickBuildStep;
    /// <inheritdoc/>
    function ByKey(ANowMs, AKeyAt, AWindowMs: UInt64): Boolean;
    /// <inheritdoc/>
    function ConsoleFallback(const AProgram: string; out AFallback: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.QuickActions;

{ TAtlasQuickActionStepRules }

function TAtlasQuickActionStepRules.ParseItems(const AText: string): TAtlasQuickActions;
begin
  Result := TAtlasWelcomeQuickActions.ParseItems(AText);
end;

function TAtlasQuickActionStepRules.ItemsText(AItems: TAtlasQuickActions): string;
begin
  Result := TAtlasWelcomeQuickActions.ItemsText(AItems);
end;

function TAtlasQuickActionStepRules.NormalizedItems(const AText: string): string;
begin
  Result := TAtlasWelcomeQuickActions.NormalizedItems(AText);
end;

function TAtlasQuickActionStepRules.NormalizedConsole(const AText: string): string;
begin
  Result := TAtlasWelcomeQuickActions.NormalizedConsole(AText);
end;

function TAtlasQuickActionStepRules.PullBlock(const AVcs: TAtlasProjectVcs): TAtlasPullBlock;
begin
  Result := TAtlasWelcomeQuickActions.PullBlock(AVcs);
end;

function TAtlasQuickActionStepRules.IsUpdate(const AVcs: TAtlasProjectVcs): Boolean;
begin
  Result := TAtlasWelcomeQuickActions.IsUpdate(AVcs);
end;

function TAtlasQuickActionStepRules.Buttons(AItems: TAtlasQuickActions; const AVcs: TAtlasProjectVcs; ABusy: Boolean;
  AIdeBusy: Boolean): TAtlasQuickActionButtons;
begin
  Result := TAtlasWelcomeQuickActions.Buttons(AItems, AVcs, ABusy, AIdeBusy);
end;

function TAtlasQuickActionStepRules.ConsoleCommand(const AProgram, AFolder: string; out AFileName,
  AParameters: string): Boolean;
begin
  Result := TAtlasWelcomeQuickActions.ConsoleCommand(AProgram, AFolder, AFileName, AParameters);
end;

function TAtlasQuickActionStepRules.ReadTargets(const AText: string): TAtlasProjectTargets;
begin
  Result := TAtlasWelcomeQuickActions.ReadTargets(AText);
end;

procedure TAtlasQuickActionStepRules.ChooseTarget(const ATargets: TAtlasProjectTargets; const ALastConfiguration,
  ALastPlatform: string; out AConfiguration, APlatform: string);
begin
  TAtlasWelcomeQuickActions.ChooseTarget(ATargets, ALastConfiguration, ALastPlatform, AConfiguration, APlatform);
end;

function TAtlasQuickActionStepRules.IsGroup(const AFileName: string): Boolean;
begin
  Result := TAtlasWelcomeQuickActions.IsGroup(AFileName);
end;

function TAtlasQuickActionStepRules.TestProjectFor(const AProject: string; const AExists: TAtlasQuickFileExists;
  const AReadLines: TAtlasQuickReadLines; out ACandidates: TArray<string>): string;
begin
  Result := TAtlasWelcomeQuickActions.TestProjectFor(AProject, AExists, AReadLines, ACandidates);
end;

procedure TAtlasQuickActionStepRules.AskExternals(var AButtons: TAtlasQuickActionButtons);
begin
  TAtlasWelcomeQuickActions.AskExternals(AButtons);
end;

function TAtlasQuickActionStepRules.ShownItems(AItems: TAtlasQuickActions; ATestRun,
  AHasTasks: Boolean): TAtlasQuickActions;
begin
  Result := TAtlasQuickActionSteps.ShownItems(AItems, ATestRun, AHasTasks);
end;

function TAtlasQuickActionStepRules.AfterBuild(const AError: string; ASucceeded: Boolean; AIndex,
  ACount: Integer): TAtlasQuickBuildStep;
begin
  Result := TAtlasQuickActionSteps.AfterBuild(AError, ASucceeded, AIndex, ACount);
end;

function TAtlasQuickActionStepRules.ByKey(ANowMs, AKeyAt, AWindowMs: UInt64): Boolean;
begin
  Result := TAtlasQuickActionSteps.ByKey(ANowMs, AKeyAt, AWindowMs);
end;

function TAtlasQuickActionStepRules.ConsoleFallback(const AProgram: string; out AFallback: string): Boolean;
begin
  Result := TAtlasQuickActionSteps.ConsoleFallback(AProgram, AFallback);
end;

end.
