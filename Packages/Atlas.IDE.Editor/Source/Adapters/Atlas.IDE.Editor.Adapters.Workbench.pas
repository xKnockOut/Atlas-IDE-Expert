/// <summary>Befehle von Base für die Editor-Funktionen: Rückgängig, Ergebnisse, Probleme, Navigation, Debugwerte und
/// Menü.</summary>
/// <remarks>
/// Befehle von Base für die Editor-Funktionen (#2929): Rückgängig/Wiederholen (IAtlasUndoCommands), Suchen im
/// Ergebnisfenster (IAtlasResultsCommands), das Fenster „Atlas-Prüfung“ (IAtlasProblemsCommands) und die Befunde
/// der Dateien (IAtlasProblemStore), Sprünge im Verlauf und zwischen Austrittspunkten (IAtlasNavigationCommands) und
/// die Debugwerte im Hover (IAtlasDebugValueLookup), Fenster zum Navigieren (IAtlasNavigationWindows) und die
/// Änderungsmarken (IAtlasLineChangesLookup) und die Lage des Kontextmenüs samt Tipps und Erzeugen-Menü
/// (IAtlasEditorMenuState).
/// Jede Verbindung setzt das Interface von Base um und bekommt ihre Quelle im Konstruktor; die Shell hält alle in
/// Atlas.IDE.Editor.Shell.Workbench, reicht sie den Features hinein und trennt sie beim Abbau (Detach).
/// Ohne Quelle tun die Befehle nichts, Abfragen liefern False bzw. nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.Workbench;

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
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Editor.Adapters.Link;

type
  /// <summary>Rückgängig und Wiederholen über Base; ohne Quelle geschieht nichts.</summary>
  TAtlasUndoLink = class(TAtlasWorkbenchLink, IAtlasUndoCommands)
  private
    FSource: IAtlasUndoCommands;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasUndoCommands);
    /// <inheritdoc/>
    procedure UndoLast;
    /// <inheritdoc/>
    procedure RedoLast;
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Suchen im Ergebnisfenster; ohne Quelle geschieht nichts.</summary>
  TAtlasResultsLink = class(TAtlasWorkbenchLink, IAtlasResultsCommands)
  private
    FSource: IAtlasResultsCommands;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasResultsCommands);
    /// <inheritdoc/>
    procedure FindReferences;
    /// <inheritdoc/>
    procedure FindImplementations;
    /// <summary>Aufrufdiagramm erlaubt? Ohne Quelle False.</summary>
    function CallDiagramAllowed: Boolean;
    /// <inheritdoc/>
    procedure ShowCallDiagram;
    /// <summary>Auswirkungen anzeigen erlaubt? Ohne Quelle False.</summary>
    function ImpactAllowed: Boolean;
    /// <inheritdoc/>
    procedure ShowImpact;
    /// <inheritdoc/>
    procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>);
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Fenster „Atlas-Prüfung“; ohne Quelle geschieht nichts.</summary>
  TAtlasProblemsWindowLink = class(TAtlasWorkbenchLink, IAtlasProblemsCommands)
  private
    FSource: IAtlasProblemsCommands;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasProblemsCommands);
    /// <inheritdoc/>
    procedure ShowWindow;
    /// <summary>Nächster bzw. vorheriger Befund im sichtbaren Fenster; ohne Quelle False.</summary>
    function StepWindow(AForward: Boolean): Boolean;
    /// <inheritdoc/>
    procedure CheckFileNow;
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Befunde der Dateien; ohne Quelle keine.</summary>
  TAtlasProblemStoreLink = class(TAtlasWorkbenchLink, IAtlasProblemStore)
  private
    FSource: IAtlasProblemStore;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasProblemStore);
    /// <summary>Läuft ein Controller mit Problemspeicher? Ohne Quelle False.</summary>
    function Available: Boolean;
    /// <summary>Wächst mit jeder Änderung; -1 ohne Quelle oder Controller.</summary>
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
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Sprünge im Verlauf und zwischen Austrittspunkten; ohne Quelle keine.</summary>
  TAtlasNavigationLink = class(TAtlasWorkbenchLink, IAtlasNavigationCommands)
  private
    FSource: IAtlasNavigationCommands;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasNavigationCommands);
    /// <inheritdoc/>
    procedure GoBack;
    /// <inheritdoc/>
    procedure GoForward;
    /// <inheritdoc/>
    procedure GoLastEdit;
    /// <summary>Gibt es einen Schritt zurück? Ohne Quelle False.</summary>
    function CanGoBack: Boolean;
    /// <summary>Gibt es einen Schritt vor? Ohne Quelle False.</summary>
    function CanGoForward: Boolean;
    /// <summary>Zum nächsten (ABackward: vorherigen) Austrittspunkt; ohne Quelle False.</summary>
    function TryExitPointJump(ABackward: Boolean): Boolean;
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Debugwerte für den Hover; ohne Quelle keine.</summary>
  TAtlasDebugValuesLink = class(TAtlasWorkbenchLink, IAtlasDebugValueLookup)
  private
    FSource: IAtlasDebugValueLookup;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasDebugValueLookup);
    /// <summary>Angemeldete Quelle der Debugwerte; nil ohne Quelle oder Modul.</summary>
    function Source: IAtlasDebugValueSource;
    /// <summary>Ergänzungen des Debuggers zum Wert im Hover; False ohne Quelle oder Modul.</summary>
    function Details(out ADetails: IAtlasDebugValueDetails): Boolean;
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Fenster zum Navigieren; ohne Quelle geschieht nichts.</summary>
  TAtlasNavigationWindowsLink = class(TAtlasWorkbenchLink, IAtlasNavigationWindows)
  private
    FSource: IAtlasNavigationWindows;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasNavigationWindows);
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
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Lage des Kontextmenüs; ohne Quelle sind alle Einträge sichtbar.</summary>
  TAtlasMenuStateLink = class(TAtlasWorkbenchLink, IAtlasEditorMenuState)
  private
    FSource: IAtlasEditorMenuState;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasEditorMenuState);
    /// <inheritdoc/>
    procedure Refresh;
    /// <summary>Passt AWhen zur Lage? Ohne Quelle True (alle Einträge sichtbar).</summary>
    function Applies(const AWhen: TAtlasMenuWhen): Boolean;
    /// <summary>Wird das Untermenü AKey gezeigt? Ohne Quelle True.</summary>
    function GroupShown(const AKey: string): Boolean;
    /// <summary>Zahl der Befunde der Datei; ohne Quelle 0.</summary>
    function ProblemCount: Integer;
    /// <inheritdoc/>
    procedure CommandInvoked(const AId: string);
    /// <inheritdoc/>
    procedure ShowGenerate;
    /// <inheritdoc/>
    procedure Detach; override;
  end;

  /// <summary>Änderungsmarken der Versionsverwaltung; ohne Quelle keine.</summary>
  TAtlasLineChangesLink = class(TAtlasWorkbenchLink, IAtlasLineChangesLookup)
  private
    FSource: IAtlasLineChangesLookup;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasLineChangesLookup);
    /// <summary>Angemeldete Änderungsmarken; nil ohne Quelle oder Modul.</summary>
    function Current: IAtlasLineChanges;
    /// <inheritdoc/>
    procedure Detach; override;
  end;

implementation

{ TAtlasUndoLink }

constructor TAtlasUndoLink.Create(const ASource: IAtlasUndoCommands);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasUndoLink.Detach;
begin
  FSource := nil;
end;

procedure TAtlasUndoLink.UndoLast;
begin
  if FSource <> nil then
  begin
    FSource.UndoLast;
  end;
end;

procedure TAtlasUndoLink.RedoLast;
begin
  if FSource <> nil then
  begin
    FSource.RedoLast;
  end;
end;

{ TAtlasResultsLink }

constructor TAtlasResultsLink.Create(const ASource: IAtlasResultsCommands);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasResultsLink.Detach;
begin
  FSource := nil;
end;

procedure TAtlasResultsLink.FindReferences;
begin
  if FSource <> nil then
  begin
    FSource.FindReferences;
  end;
end;

procedure TAtlasResultsLink.FindImplementations;
begin
  if FSource <> nil then
  begin
    FSource.FindImplementations;
  end;
end;

function TAtlasResultsLink.CallDiagramAllowed: Boolean;
begin
  Result := (FSource <> nil) and FSource.CallDiagramAllowed;
end;

procedure TAtlasResultsLink.ShowCallDiagram;
begin
  if FSource <> nil then
  begin
    FSource.ShowCallDiagram;
  end;
end;

function TAtlasResultsLink.ImpactAllowed: Boolean;
begin
  Result := (FSource <> nil) and FSource.ImpactAllowed;
end;

procedure TAtlasResultsLink.ShowImpact;
begin
  if FSource <> nil then
  begin
    FSource.ShowImpact;
  end;
end;

procedure TAtlasResultsLink.ShowReferences(const AFileName: string; ALine, ACharacter: Integer;
  const AName: string; const ADone: TProc<Integer>);
begin
  if FSource <> nil then
  begin
    FSource.ShowReferences(AFileName, ALine, ACharacter, AName, ADone);
  end;
end;

{ TAtlasProblemsWindowLink }

constructor TAtlasProblemsWindowLink.Create(const ASource: IAtlasProblemsCommands);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasProblemsWindowLink.Detach;
begin
  FSource := nil;
end;

procedure TAtlasProblemsWindowLink.ShowWindow;
begin
  if FSource <> nil then
  begin
    FSource.ShowWindow;
  end;
end;

function TAtlasProblemsWindowLink.StepWindow(AForward: Boolean): Boolean;
begin
  Result := (FSource <> nil) and FSource.StepWindow(AForward);
end;

procedure TAtlasProblemsWindowLink.CheckFileNow;
begin
  if FSource <> nil then
  begin
    FSource.CheckFileNow;
  end;
end;

{ TAtlasProblemStoreLink }

constructor TAtlasProblemStoreLink.Create(const ASource: IAtlasProblemStore);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasProblemStoreLink.Detach;
begin
  FSource := nil;
end;

function TAtlasProblemStoreLink.Available: Boolean;
begin
  Result := (FSource <> nil) and FSource.Available;
end;

function TAtlasProblemStoreLink.Version: Integer;
begin
  Result := -1;
  if FSource <> nil then
  begin
    Result := FSource.Version;
  end;
end;

function TAtlasProblemStoreLink.ForFile(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.ForFile(AFileName);
  end;
end;

function TAtlasProblemStoreLink.Stamp(const AFileName: string): Integer;
begin
  Result := 0;
  if FSource <> nil then
  begin
    Result := FSource.Stamp(AFileName);
  end;
end;

function TAtlasProblemStoreLink.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  AText := '';
  Result := (FSource <> nil) and FSource.LineText(AFileName, ALine, AText);
end;

function TAtlasProblemStoreLink.Inactive(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Inactive(AFileName);
  end;
end;

function TAtlasProblemStoreLink.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.UnusedUses(AFileName);
  end;
end;

function TAtlasProblemStoreLink.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.InactiveSpans(AFileName, ALine, ATabWidth);
  end;
end;

function TAtlasProblemStoreLink.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.UsesSpans(AFileName, ALine, ATabWidth);
  end;
end;

function TAtlasProblemStoreLink.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.MovableSpans(AFileName, ALine, ATabWidth);
  end;
end;

{ TAtlasNavigationLink }

constructor TAtlasNavigationLink.Create(const ASource: IAtlasNavigationCommands);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasNavigationLink.Detach;
begin
  FSource := nil;
end;

procedure TAtlasNavigationLink.GoBack;
begin
  if FSource <> nil then
  begin
    FSource.GoBack;
  end;
end;

procedure TAtlasNavigationLink.GoForward;
begin
  if FSource <> nil then
  begin
    FSource.GoForward;
  end;
end;

procedure TAtlasNavigationLink.GoLastEdit;
begin
  if FSource <> nil then
  begin
    FSource.GoLastEdit;
  end;
end;

function TAtlasNavigationLink.CanGoBack: Boolean;
begin
  Result := (FSource <> nil) and FSource.CanGoBack;
end;

function TAtlasNavigationLink.CanGoForward: Boolean;
begin
  Result := (FSource <> nil) and FSource.CanGoForward;
end;

function TAtlasNavigationLink.TryExitPointJump(ABackward: Boolean): Boolean;
begin
  Result := (FSource <> nil) and FSource.TryExitPointJump(ABackward);
end;

{ TAtlasDebugValuesLink }

constructor TAtlasDebugValuesLink.Create(const ASource: IAtlasDebugValueLookup);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasDebugValuesLink.Detach;
begin
  FSource := nil;
end;

function TAtlasDebugValuesLink.Source: IAtlasDebugValueSource;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Source;
  end;
end;

function TAtlasDebugValuesLink.Details(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  ADetails := nil;
  Result := (FSource <> nil) and FSource.Details(ADetails);
end;

{ TAtlasNavigationWindowsLink }

constructor TAtlasNavigationWindowsLink.Create(const ASource: IAtlasNavigationWindows);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasNavigationWindowsLink.Detach;
begin
  FSource := nil;
end;

procedure TAtlasNavigationWindowsLink.ShowQuickOpen;
begin
  if FSource <> nil then
  begin
    FSource.ShowQuickOpen;
  end;
end;

procedure TAtlasNavigationWindowsLink.PeekDefinition;
begin
  if FSource <> nil then
  begin
    FSource.PeekDefinition;
  end;
end;

procedure TAtlasNavigationWindowsLink.PeekReferences;
begin
  if FSource <> nil then
  begin
    FSource.PeekReferences;
  end;
end;

procedure TAtlasNavigationWindowsLink.ShowNotifications;
begin
  if FSource <> nil then
  begin
    FSource.ShowNotifications;
  end;
end;

procedure TAtlasNavigationWindowsLink.FocusBreadcrumbs;
begin
  if FSource <> nil then
  begin
    FSource.FocusBreadcrumbs;
  end;
end;

procedure TAtlasNavigationWindowsLink.AppendSectionLine;
begin
  if FSource <> nil then
  begin
    FSource.AppendSectionLine;
  end;
end;

procedure TAtlasNavigationWindowsLink.ToggleCounterpart;
begin
  if FSource <> nil then
  begin
    FSource.ToggleCounterpart;
  end;
end;

{ TAtlasMenuStateLink }

constructor TAtlasMenuStateLink.Create(const ASource: IAtlasEditorMenuState);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasMenuStateLink.Detach;
begin
  FSource := nil;
end;

procedure TAtlasMenuStateLink.Refresh;
begin
  if FSource <> nil then
  begin
    FSource.Refresh;
  end;
end;

function TAtlasMenuStateLink.Applies(const AWhen: TAtlasMenuWhen): Boolean;
begin
  Result := (FSource = nil) or FSource.Applies(AWhen);
end;

function TAtlasMenuStateLink.GroupShown(const AKey: string): Boolean;
begin
  Result := (FSource = nil) or FSource.GroupShown(AKey);
end;

function TAtlasMenuStateLink.ProblemCount: Integer;
begin
  Result := 0;
  if FSource <> nil then
  begin
    Result := FSource.ProblemCount;
  end;
end;

procedure TAtlasMenuStateLink.CommandInvoked(const AId: string);
begin
  if FSource <> nil then
  begin
    FSource.CommandInvoked(AId);
  end;
end;

procedure TAtlasMenuStateLink.ShowGenerate;
begin
  if FSource <> nil then
  begin
    FSource.ShowGenerate;
  end;
end;

{ TAtlasLineChangesLink }

constructor TAtlasLineChangesLink.Create(const ASource: IAtlasLineChangesLookup);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasLineChangesLink.Detach;
begin
  FSource := nil;
end;

function TAtlasLineChangesLink.Current: IAtlasLineChanges;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Current;
  end;
end;

end.
