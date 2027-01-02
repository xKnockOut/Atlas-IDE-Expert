/// <summary>Modul Debugger, Teil der Komposition: alle Teile in ihrer Startreihenfolge und was sie zur Modulklasse
/// beitragen.</summary>
/// <remarks>
/// Hält die Teile der übrigen Shell-Units zusammen (Werte, Debug-Sitzung, Lauf, Haltepunkte) und ergänzt Visualisierer
/// (#835), eigene Darstellungen (#854) und Schrittfilter (#850). Das erste Teil („DebugCommands“, ab dem abgesicherten
/// Start) installiert „Gezielt hineinspringen“, „Beim nächsten Ereignis anhalten“ und die Befehle des Schrittfilters;
/// es stoppt als letztes, nimmt sie zurück und hängt F7 ab (Trace). Atlas.IDE.Debugger.Shell.Composition erzeugt genau
/// ein Objekt und stellt alles über den Scope des Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Parts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects,
  Atlas.IDE.Debugger.Adapters.Module,
  Atlas.IDE.Debugger.Shell.Values,
  Atlas.IDE.Debugger.Shell.Session,
  Atlas.IDE.Debugger.Shell.Run,
  Atlas.IDE.Debugger.Shell.Breakpoints;

type
  /// <summary>Teile des Debuggers und ihre Beiträge zur Modulklasse.</summary>
  TAtlasDebugPartsShell = class
  private
    FObjects: TAtlasDebugObjects;
    FScope: IAtlasModuleScope;
    FCommandsInstalled: Boolean;
    FValues: TAtlasDebugValuesShell;
    FSession: TAtlasDebugSessionShell;
    FRun: TAtlasDebugRunShell;
    FBreakpoints: TAtlasDebugBreakpointsShell;
    /// <summary>Start der eigenen Wertdarstellungen (#854).</summary>
    procedure StartDisplayRules;
    /// <summary>Scope des Moduls für Befehle mit Antwort des Servers; nil vor dem Anmelden.</summary>
    function CurrentScope: IAtlasModuleScope;
    /// <summary>Befehle mit eigenem Zustand anlegen; das erste Teil startet sie.</summary>
    procedure InstallCommands;
    /// <summary>Gegenstück zu InstallCommands; das erste Teil stoppt als letztes.</summary>
    procedure UninstallCommands;
    /// <summary>Sind die Befehle mit eigenem Zustand angelegt?</summary>
    function CommandsInstalled: Boolean;
    /// <summary>Befehle des Debuggers (schon im abgesicherten Start, stoppen als letztes), Visualisierer und eigene
    /// Wertdarstellungen.</summary>
    function LeadingParts: TArray<IAtlasFeaturePart>;
    /// <summary>Schrittfilter (#850): Zuhörer der Debug-Sitzung und Empfänger von F7; aus = F7 wie bisher.</summary>
    function StepFilterPart: IAtlasFeaturePart;
    /// <summary>Alle Teile in ihrer Startreihenfolge; Werte und Ausdrücke aus Atlas.IDE.Debugger.Shell.Values.
    /// </summary>
    function Parts: TArray<IAtlasFeaturePart>;
    /// <summary>Fenster „Auswerten“ (#784) und der Dialog der IDE daneben, Fenster „Variablen“ (#853); nur sichtbar,
    /// solange ihre Einstellung an ist.</summary>
    function WindowCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Befehle der Teile: Exception-Regeln, Was wartet worauf?, parallele Stapel und Auswertung, Lecks,
    /// Fenster, Threads, Lauf, Haltepunkte und Werte.</summary>
    function PartCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Tasten des Laufs, bis hier und Haltepunkte überspringen (#851), Wert ändern mit F2 (#868).</summary>
    function PartKeys: TArray<TAtlasModuleKey>;
    /// <summary>Geänderte Einstellungen an die Teile geben.</summary>
    procedure ApplyPartSettings;
    /// <summary>Nach einem Wechsel des IDE-Themas.</summary>
    procedure PartThemeChanged;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    destructor Destroy; override;
    /// <summary>Was die Teile zur Modulklasse beitragen.</summary>
    function ModuleHooks: TAtlasDebugModuleHooks;
    /// <summary>Alle Teile der Feature-Tabelle über AScope bereitstellen; AScope gilt bis zum Abmelden.</summary>
    procedure Provide(const AScope: IAtlasModuleScope);
    /// <summary>Schichten der Rinne bereitstellen, nach Provide.</summary>
    procedure ProvideLayers;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Debugger.Shell.ValueEditing,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesTexts;

{ TAtlasDebugPartsShell }

constructor TAtlasDebugPartsShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
  FValues := TAtlasDebugValuesShell.Create(AObjects);
  FSession := TAtlasDebugSessionShell.Create(AObjects);
  FRun := TAtlasDebugRunShell.Create(AObjects);
  FBreakpoints := TAtlasDebugBreakpointsShell.Create(AObjects);
end;

destructor TAtlasDebugPartsShell.Destroy;
begin
  FBreakpoints.Free;
  FRun.Free;
  FSession.Free;
  FValues.Free;
  inherited Destroy;
end;

procedure TAtlasDebugPartsShell.Provide(const AScope: IAtlasModuleScope);
var
  mPart: IAtlasFeaturePart;
begin
  FScope := AScope;
  for mPart in Parts do
  begin
    AScope.Provide(IAtlasFeaturePart, mPart);
  end;
end;

procedure TAtlasDebugPartsShell.ProvideLayers;
begin
  FSession.ProvideDebugThreadLayers(FScope);
  // Logpunkte in der Rinne (#583).
  FRun.ProvideRun(FScope);
  // Haltepunkte mit Aufrufer in der Rinne (#2548).
  FBreakpoints.ProvideBreakpoints(FScope);
end;

procedure TAtlasDebugPartsShell.StartDisplayRules;
begin
  // Nur eine laufende Sitzung; die Regeln warten sonst auf den nächsten Versuch.
  FObjects.Values.DisplayRules.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end);
end;

function TAtlasDebugPartsShell.CurrentScope: IAtlasModuleScope;
begin
  Result := FScope;
end;

procedure TAtlasDebugPartsShell.InstallCommands;
begin
  // Gezielt hineinspringen (#836): Liste der Aufrufe am Ausführungspunkt.
  FObjects.Run.StepInto.Install(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
  // Beim nächsten Ereignis anhalten (#856): Eintrag im Menü Start.
  FBreakpoints.InstallBreakCommands;
  // Schrittfilter (#850): Fenster und Befehle; den Ablauf startet das Teil DebugStepFilter.
  FObjects.Run.StepFilter.Install(FScope,
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
  FCommandsInstalled := True;
end;

procedure TAtlasDebugPartsShell.UninstallCommands;
begin
  FCommandsInstalled := False;
  FObjects.Run.StepInto.Uninstall;
  FBreakpoints.UninstallBreakCommands;
  FObjects.Run.StepFilter.Uninstall;
  // Nach allen anderen Teilen: Was von F7 übrig ist, hängt der Debugger hier ab (#850).
  FObjects.Context.Trace.Release;
end;

function TAtlasDebugPartsShell.CommandsInstalled: Boolean;
begin
  Result := FCommandsInstalled;
end;

{ Teile der Feature-Tabelle }

function TAtlasDebugPartsShell.LeadingParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Zuerst: Befehle des Debuggers, schon im abgesicherten Start; stoppt als letztes Teil.
    TAtlasFeaturePart.AtLevel('DebugCommands', TAtlasSafeLevel.Safe, CommandsInstalled, InstallCommands,
      UninstallCommands),
    // Visualisierer für häufige Typen (#835): nur im normalen Start und solange debug.visualizers an ist.
    TAtlasFeaturePart.When('Visualizers',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.DebugVisualizers;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.Visualizers.Started;
      end, FObjects.Values.Visualizers.Start, FObjects.Values.Visualizers.Stop),
    // Eigene Wertdarstellungen (#854): nur im normalen Start und solange debug.displayRules an ist.
    TAtlasFeaturePart.When('DisplayRules',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasDebuggerSettings.Current.DebugDisplayRules;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.DisplayRules.Started;
      end, StartDisplayRules, FObjects.Values.DisplayRules.Stop)]
end;

function TAtlasDebugPartsShell.StepFilterPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugStepFilter',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugStepFilters;
    end,
    function: Boolean
    begin
      Result := FObjects.Run.StepFilter.Started;
    end, FObjects.Run.StepFilter.Start, FObjects.Run.StepFilter.Release);
end;

function TAtlasDebugPartsShell.Parts: TArray<IAtlasFeaturePart>;
begin
  Result := LeadingParts + FSession.DebugExceptionParts + FValues.DebugValueParts(FScope);
  Result := Result + [StepFilterPart] + FSession.DebugThreadParts(FScope) + FSession.DebugLeakParts(FScope) +
    FBreakpoints.BreakpointParts + FRun.RunParts(CurrentScope) + FValues.DebugMemoryParts;
end;

{ Beiträge der Teile an die Modulklasse }

function DebugEvaluateVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugEvaluateWindow;
end;

{ TAtlasDebugPartsShell }

function TAtlasDebugPartsShell.WindowCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    TAtlasDebugModule.Command('Atlas.DebugEvaluate',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEvaluateCommand),
      FObjects.Values.Evaluate.ShowWindow,
      DebugEvaluateVisible),
    TAtlasDebugModule.Command('Atlas.DebugEvaluateIdeDialog',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEvaluateIdeDialogCommand),
      FObjects.Values.Evaluate.OpenIdeDialog, DebugEvaluateVisible),
    TAtlasDebugModule.Command('Atlas.DebugVariables',
      TAtlasVariablesStrings.Text(TAtlasVariablesTextId.VariablesCommand),
      FValues.ShowVariablesWindow, VariablesWindowVisible),
    // Speicherverlauf (#858); nur sichtbar, solange debug.memoryTimeline an ist.
    TAtlasDebugModule.Command('Atlas.DebugMemory', DebugMemoryCommandText, FValues.ShowDebugMemory,
      DebugMemoryVisible)];
end;

function TAtlasDebugPartsShell.PartCommands: TArray<TAtlasModuleCommand>;
var
  mCommand: TAtlasModuleCommand;
begin
  Result := [
    // Exception-Regeln nach Klasse, Ort und Meldung (#838, #2549).
    TAtlasDebugModule.Command('Atlas.DebugExceptionRules',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugExceptionRulesCommand),
      FSession.ShowDebugExceptionRules, DebugExceptionRulesVisible),
    // Was wartet worauf? (#587); nur sichtbar, solange debug.deadlocks an ist.
    TAtlasDebugModule.Command('Atlas.DebugDeadlocks',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugWaitsCommand),
      FSession.RunDebugDeadlocks, DebugDeadlocksVisible),
    // Parallele Aufrufstapel (#837); nur sichtbar, solange debug.parallelStacks an ist.
    TAtlasDebugModule.Command('Atlas.DebugParallelStacks',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ParallelStacksCommand),
      FSession.ShowDebugParallelStacks, DebugParallelStacksVisible),
    // Parallel auswerten (#866); nur sichtbar, solange debug.parallelWatch an ist.
    TAtlasDebugModule.Command('Atlas.DebugParallelWatch', DebugParallelWatchCommandText,
      FSession.ShowDebugParallelWatch,
      DebugParallelWatchVisible),
    // Atlas-Lecks (#1875); nur sichtbar, solange debug.leakReport an ist.
    TAtlasDebugModule.Command('Atlas.DebugLeaks', DebugLeaksCommandText, FSession.ShowDebugLeaks, DebugLeaksVisible)];
  // Fenster „Auswerten“ (#784) mit dem Dialog der IDE daneben und Fenster „Variablen“ (#853).
  Result := Result + WindowCommands;
  // Threads im Quelltext (#852): markieren, einfrieren, auftauen; Atlas-Aufrufstapel (#843).
  Result := Result + FSession.DebugThreadCommands;
  // Werkzeuge rund um den Lauf: Ereignisprotokoll (#580).
  Result := Result + FRun.RunCommands(CurrentScope);
  // Anhalten und Haltepunkte (#856, #577) aus Atlas.IDE.Debugger.Shell.Breakpoints, unter der Sicherung.
  for mCommand in FBreakpoints.BreakpointCommands do
  begin
    Result := Result + [TAtlasDebugModule.Command(mCommand.Id, mCommand.Caption, mCommand.Run, mCommand.Visible)];
  end;
  // Werte ändern (#868) aus Atlas.IDE.Debugger.Shell.Values, unter der Sicherung.
  for mCommand in FValues.Editing.ValueCommands do
  begin
    Result := Result + [TAtlasDebugModule.CommandWithKey(mCommand.Id, mCommand.Caption, mCommand.Run,
      mCommand.Visible, mCommand.Key)];
  end;
end;

function TAtlasDebugPartsShell.PartKeys: TArray<TAtlasModuleKey>;
begin
  Result := FRun.RunKeys + FBreakpoints.BreakpointKeys + FValues.Editing.ValueKeys;
end;

procedure TAtlasDebugPartsShell.ApplyPartSettings;
begin
  // debug.breakOnNextEvent (#856).
  FBreakpoints.ApplyBreakSettings;
  // debug.explainUnavailable (#840), debug.completionInDialogs (#538), debug.evaluateWindow.replaceCtrlF7 (#784),
  // debug.memoryTimeline* (#858).
  FValues.ApplyValueSettings;
  // debug.eventLog* (#580).
  FRun.ApplyRunSettings;
end;

procedure TAtlasDebugPartsShell.PartThemeChanged;
begin
  // Fenster „Auswerten“ (#784), „Variablen“ (#853) und „Atlas: Speicher“ (#858).
  FValues.ValueThemeChanged;
  FRun.RunThemeChanged;
  FSession.DebugThreadsThemeChanged;
  FBreakpoints.BreakpointsThemeChanged;
end;

/// <summary>Ereignisprotokoll, Logpunkte, Neu starten und Laufzeitberichte (#580, #583, #872, #74), Haltepunkte und
/// Werte ändern (#868).</summary>
function PartMenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := RunMenuEntries + BreakpointMenuEntries + ValueMenuEntries;
end;

function TAtlasDebugPartsShell.ModuleHooks: TAtlasDebugModuleHooks;
begin
  Result := Default(TAtlasDebugModuleHooks);
  Result.Commands := PartCommands;
  Result.MenuEntries := PartMenuEntries;
  Result.Keys := PartKeys;
  Result.ApplySettings := ApplyPartSettings;
  Result.ThemeChanged := PartThemeChanged;
end;

end.
