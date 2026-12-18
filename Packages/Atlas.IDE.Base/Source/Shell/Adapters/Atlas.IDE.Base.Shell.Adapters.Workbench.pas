/// <summary>Befehle von Base für die Editor-Funktionen: Rückgängig, Ergebnisse, Probleme, Navigation und
/// Menü.</summary>
/// <remarks>
/// Befehle von Base für die Editor-Funktionen (#2929): IAtlasUndoCommands über TAtlasIdeUndo,
/// IAtlasResultsCommands über TAtlasIdeResults und TAtlasIdeImpact,
/// IAtlasProblemsCommands über TAtlasIdeProblems.
/// IAtlasProblemStore über den Problemspeicher von TAtlasProblemsController.Current, IAtlasNavigationCommands über
/// TAtlasIdeNavHistory und TAtlasIdeExitPoints, IAtlasNavigationWindows über Schnellöffnen, Vorschau, Meldungen und
/// Brotkrumenleiste, IAtlasEditorMenuState über TAtlasIdeMenuContext, TAtlasIdeShortcutTips und TAtlasIdeGenerate,
/// IAtlasLineChangesLookup über TAtlasLineChangeMarks, IAtlasDebugValueLookup über
/// TAtlasHoverDebugSource. So rufen
/// Editormenü, Tasten, Hover und Zeichnungen diese Abläufe, ohne ihre Units einzubinden. Erzeugt nur die
/// Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.BaseContracts).</remarks>
unit Atlas.IDE.Base.Shell.Adapters.Workbench;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.EditorMenu;

type
  TAtlasIdeUndoCommands = class(TInterfacedObject, IAtlasUndoCommands)
  public
    /// <inheritdoc/>
    procedure UndoLast;
    /// <inheritdoc/>
    procedure RedoLast;
  end;

  TAtlasIdeResultsCommands = class(TInterfacedObject, IAtlasResultsCommands)
  public
    /// <inheritdoc/>
    procedure FindReferences;
    /// <inheritdoc/>
    procedure FindImplementations;
    /// <inheritdoc/>
    function CallDiagramAllowed: Boolean;
    /// <inheritdoc/>
    procedure ShowCallDiagram;
    /// <inheritdoc/>
    function ImpactAllowed: Boolean;
    /// <inheritdoc/>
    procedure ShowImpact;
    /// <inheritdoc/>
    procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>);
  end;

  TAtlasIdeProblemsCommands = class(TInterfacedObject, IAtlasProblemsCommands)
  public
    /// <inheritdoc/>
    procedure ShowWindow;
    /// <inheritdoc/>
    function StepWindow(AForward: Boolean): Boolean;
    /// <inheritdoc/>
    procedure CheckFileNow;
  end;

  TAtlasIdeProblemStore = class(TInterfacedObject, IAtlasProblemStore)
  public
    /// <inheritdoc/>
    function Available: Boolean;
    /// <inheritdoc/>
    function Version: Integer;
    /// <inheritdoc/>
    function ForFile(const AFileName: string): TArray<TAtlasProblem>;
    /// <inheritdoc/>
    function Stamp(const AFileName: string): Integer;
    /// <inheritdoc/>
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    /// <inheritdoc/>
    function Inactive(const AFileName: string): TArray<TAtlasProblem>;
    /// <inheritdoc/>
    function UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
    /// <inheritdoc/>
    function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    /// <inheritdoc/>
    function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    /// <inheritdoc/>
    function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
  end;

  TAtlasIdeNavigationCommands = class(TInterfacedObject, IAtlasNavigationCommands)
  public
    /// <inheritdoc/>
    procedure GoBack;
    /// <inheritdoc/>
    procedure GoForward;
    /// <inheritdoc/>
    procedure GoLastEdit;
    /// <inheritdoc/>
    function CanGoBack: Boolean;
    /// <inheritdoc/>
    function CanGoForward: Boolean;
    /// <inheritdoc/>
    function TryExitPointJump(ABackward: Boolean): Boolean;
  end;

  TAtlasIdeNavigationWindows = class(TInterfacedObject, IAtlasNavigationWindows)
  public
    /// <inheritdoc/>
    procedure ShowQuickOpen;
    /// <inheritdoc/>
    procedure PeekDefinition;
    /// <inheritdoc/>
    procedure PeekReferences;
    /// <inheritdoc/>
    procedure ShowNotifications;
    /// <inheritdoc/>
    procedure FocusBreadcrumbs;
    /// <inheritdoc/>
    procedure AppendSectionLine;
    /// <inheritdoc/>
    procedure ToggleCounterpart;
  end;

  TAtlasIdeEditorMenuState = class(TInterfacedObject, IAtlasEditorMenuState)
  public
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    function Applies(const AWhen: TAtlasMenuWhen): Boolean;
    /// <inheritdoc/>
    function GroupShown(const AKey: string): Boolean;
    /// <inheritdoc/>
    function ProblemCount: Integer;
    /// <inheritdoc/>
    procedure CommandInvoked(const AId: string);
    /// <inheritdoc/>
    procedure ShowGenerate;
  end;

  TAtlasIdeLineChangesLookup = class(TInterfacedObject, IAtlasLineChangesLookup)
  public
    /// <inheritdoc/>
    function Current: IAtlasLineChanges;
  end;

  TAtlasIdeDebugValueLookup = class(TInterfacedObject, IAtlasDebugValueLookup)
  public
    /// <inheritdoc/>
    function Source: IAtlasDebugValueSource;
    /// <inheritdoc/>
    function Details(out ADetails: IAtlasDebugValueDetails): Boolean;
  end;

implementation

uses
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.IDE.Base.Platform.Results.Impact,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.Problems.Service,
  Atlas.IDE.Base.Platform.NavHistory,
  Atlas.IDE.Base.Platform.ExitPoints,
  Atlas.IDE.Base.Core.DebugSource,
  Atlas.IDE.Base.Commands.Hosting.QuickOpen,
  Atlas.IDE.Base.Peek.Hosting.Commands,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBars,
  Atlas.IDE.Base.Outline.Hosting.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.SectionEdit,
  Atlas.IDE.Base.Platform.Notifications.Service,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.IDE.Base.Commands.Hosting.MenuContext,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.IDE.Base.Platform.Generate.Commands;

{ TAtlasIdeUndoCommands }

procedure TAtlasIdeUndoCommands.UndoLast;
begin
  TAtlasIdeUndo.UndoLast;
end;

procedure TAtlasIdeUndoCommands.RedoLast;
begin
  TAtlasIdeUndo.RedoLast;
end;

{ TAtlasIdeResultsCommands }

procedure TAtlasIdeResultsCommands.FindReferences;
begin
  TAtlasIdeResults.FindReferences;
end;

procedure TAtlasIdeResultsCommands.FindImplementations;
begin
  TAtlasIdeResults.FindImplementations;
end;

function TAtlasIdeResultsCommands.CallDiagramAllowed: Boolean;
begin
  Result := TAtlasIdeResults.CallDiagramAllowed;
end;

procedure TAtlasIdeResultsCommands.ShowCallDiagram;
begin
  TAtlasIdeResults.ShowCallDiagram;
end;

function TAtlasIdeResultsCommands.ImpactAllowed: Boolean;
begin
  Result := TAtlasIdeImpact.Enabled;
end;

procedure TAtlasIdeResultsCommands.ShowImpact;
begin
  TAtlasIdeImpact.ShowAtCursor;
end;

procedure TAtlasIdeResultsCommands.ShowReferences(const AFileName: string; ALine, ACharacter: Integer;
  const AName: string; const ADone: TProc<Integer>);
begin
  TAtlasIdeResults.ShowReferences(AFileName, ALine, ACharacter, AName, ADone);
end;

{ TAtlasIdeProblemsCommands }

procedure TAtlasIdeProblemsCommands.ShowWindow;
begin
  TAtlasIdeProblems.ShowWindow;
end;

function TAtlasIdeProblemsCommands.StepWindow(AForward: Boolean): Boolean;
begin
  Result := TAtlasIdeProblems.StepWindow(AForward);
end;

procedure TAtlasIdeProblemsCommands.CheckFileNow;
begin
  TAtlasIdeProblems.CheckFileNow;
end;

{ TAtlasIdeProblemStore }

function TAtlasIdeProblemStore.Available: Boolean;
begin
  Result := TAtlasProblemsController.Current <> nil;
end;

function TAtlasIdeProblemStore.Version: Integer;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := -1;
  if mStore <> nil then
  begin
    Result := mStore.Version;
  end;
end;

function TAtlasIdeProblemStore.ForFile(const AFileName: string): TArray<TAtlasProblem>;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := nil;
  if mStore <> nil then
  begin
    Result := mStore.ForFile(AFileName);
  end;
end;

function TAtlasIdeProblemStore.Stamp(const AFileName: string): Integer;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := 0;
  if mStore <> nil then
  begin
    Result := mStore.Stamp(AFileName);
  end;
end;

function TAtlasIdeProblemStore.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
var
  mStore: TAtlasProblemStore;
begin
  AText := '';
  mStore := TAtlasProblemsController.Current;
  Result := (mStore <> nil) and mStore.LineText(AFileName, ALine, AText);
end;

function TAtlasIdeProblemStore.Inactive(const AFileName: string): TArray<TAtlasProblem>;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := nil;
  if mStore <> nil then
  begin
    Result := mStore.Inactive(AFileName);
  end;
end;

function TAtlasIdeProblemStore.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := nil;
  if mStore <> nil then
  begin
    Result := mStore.UnusedUses(AFileName);
  end;
end;

function TAtlasIdeProblemStore.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := nil;
  if mStore <> nil then
  begin
    Result := mStore.InactiveSpans(AFileName, ALine, ATabWidth);
  end;
end;

function TAtlasIdeProblemStore.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := nil;
  if mStore <> nil then
  begin
    Result := mStore.UsesSpans(AFileName, ALine, ATabWidth);
  end;
end;

function TAtlasIdeProblemStore.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
var
  mStore: TAtlasProblemStore;
begin
  mStore := TAtlasProblemsController.Current;
  Result := nil;
  if mStore <> nil then
  begin
    Result := mStore.MovableSpans(AFileName, ALine, ATabWidth);
  end;
end;

{ TAtlasIdeNavigationCommands }

procedure TAtlasIdeNavigationCommands.GoBack;
begin
  TAtlasIdeNavHistory.GoBack;
end;

procedure TAtlasIdeNavigationCommands.GoForward;
begin
  TAtlasIdeNavHistory.GoForward;
end;

procedure TAtlasIdeNavigationCommands.GoLastEdit;
begin
  TAtlasIdeNavHistory.GoLastEdit;
end;

function TAtlasIdeNavigationCommands.CanGoBack: Boolean;
begin
  Result := (TAtlasIdeNavHistory.History <> nil) and (TAtlasIdeNavHistory.History.BackCount > 0);
end;

function TAtlasIdeNavigationCommands.CanGoForward: Boolean;
begin
  Result := (TAtlasIdeNavHistory.History <> nil) and (TAtlasIdeNavHistory.History.ForwardCount > 0);
end;

function TAtlasIdeNavigationCommands.TryExitPointJump(ABackward: Boolean): Boolean;
begin
  Result := TAtlasIdeExitPoints.TryJump(ABackward);
end;

{ TAtlasIdeDebugValueLookup }

function TAtlasIdeDebugValueLookup.Source: IAtlasDebugValueSource;
begin
  Result := TAtlasHoverDebugSource.Current;
end;

function TAtlasIdeDebugValueLookup.Details(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  Result := TAtlasHoverDebugSource.Details(ADetails);
end;

{ TAtlasIdeNavigationWindows }

procedure TAtlasIdeNavigationWindows.ShowQuickOpen;
begin
  TAtlasIdeQuickOpen.Show;
end;

procedure TAtlasIdeNavigationWindows.PeekDefinition;
begin
  TAtlasIdePeek.PeekDefinition;
end;

procedure TAtlasIdeNavigationWindows.PeekReferences;
begin
  TAtlasIdePeek.PeekReferences;
end;

procedure TAtlasIdeNavigationWindows.ShowNotifications;
begin
  TAtlasIdeNotifications.ShowList;
end;

procedure TAtlasIdeNavigationWindows.FocusBreadcrumbs;
begin
  TAtlasIdeBreadcrumbs.Focus;
end;

procedure TAtlasIdeNavigationWindows.AppendSectionLine;
begin
  TAtlasIdeSectionEdit.AppendAtCursor;
end;

procedure TAtlasIdeNavigationWindows.ToggleCounterpart;
begin
  TAtlasIdeCounterpart.Toggle;
end;

{ TAtlasIdeLineChangesLookup }

function TAtlasIdeLineChangesLookup.Current: IAtlasLineChanges;
begin
  Result := TAtlasLineChangeMarks.Current;
end;

{ TAtlasIdeEditorMenuState }

procedure TAtlasIdeEditorMenuState.Refresh;
begin
  TAtlasIdeMenuContext.Refresh;
end;

function TAtlasIdeEditorMenuState.Applies(const AWhen: TAtlasMenuWhen): Boolean;
begin
  Result := TAtlasIdeMenuContext.Applies(AWhen);
end;

function TAtlasIdeEditorMenuState.GroupShown(const AKey: string): Boolean;
begin
  Result := TAtlasIdeMenuContext.GroupShown(AKey);
end;

function TAtlasIdeEditorMenuState.ProblemCount: Integer;
begin
  Result := TAtlasIdeMenuContext.ProblemCount;
end;

procedure TAtlasIdeEditorMenuState.CommandInvoked(const AId: string);
begin
  TAtlasIdeShortcutTips.Invoked(AId);
end;

procedure TAtlasIdeEditorMenuState.ShowGenerate;
begin
  TAtlasIdeGenerate.Show;
end;

end.
