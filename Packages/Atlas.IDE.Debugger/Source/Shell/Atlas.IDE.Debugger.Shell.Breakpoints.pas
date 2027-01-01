/// <summary>Modul Debugger, Teil der Komposition: Anhalten und Haltepunkte (Teile, Befehle, Menüs,
/// Einstellungen).</summary>
/// <remarks>
/// Teile der Feature-Tabelle, Befehle, Menüeinträge und Einstellungen für „Beim nächsten Ereignis anhalten“ (#856),
/// „Haltepunkte prüfen“ (#577), „Haltepunkt auf Methoden“ (#855), Haltepunkt-Sätze (#586), „Bis hier ausführen“
/// (#851), das Haltepunktfenster (#863), „Haltepunkt nur für ein Objekt“ (#857), Haltepunkte, die mit dem Code wandern
/// (#841), Haltepunkt-Regeln (#864), „Anhalten, wenn sich ein Feld ändert“ (#584), „Anhalten bei Datenzugriff“ (#870),
/// die Marke für Haltepunkte mit Aufrufer in der Rinne (#2548) und „Nächste Anweisung hier“ samt gezogenem
/// Ausführungspfeil (#871). Atlas.IDE.Debugger.Shell.Composition hängt die Befehle unter die Sicherung des Debuggers,
/// ruft Install/Uninstall mit seinen übrigen Befehlen und stellt alles über den Scope des Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Breakpoints;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Teile, Befehle und Tasten für Haltepunkte.</summary>
  TAtlasDebugBreakpointsShell = class
  private
    FObjects: TAtlasDebugObjects;
    /// <summary>Ist „Beim nächsten Ereignis anhalten“ (#856) an?</summary>
    function BreakOnNextEventVisible: Boolean;
    /// <summary>Ist „Anhalten bei Datenzugriff“ (#870) an?</summary>
    function BreakOnDataAccessVisible: Boolean;
    /// <summary>Laufen die Haltepunkt-Sätze (#586)?</summary>
    function BreakpointSetsRunning: Boolean;
    /// <summary>Start der Haltepunkt-Sätze (#586).</summary>
    procedure StartBreakpointSets;
    /// <summary>Ist „Bis hier ausführen“ (#851) an?</summary>
    function RunToVisible: Boolean;
    /// <summary>Start von „Bis hier ausführen“ (#851) mit der Spalte im Rand.</summary>
    procedure StartRunTo;
    /// <summary>Ende von „Bis hier ausführen“; die Spalte zuerst.</summary>
    procedure ReleaseRunTo;
    /// <summary>Ist „Nächste Anweisung hier“ (#871) an?</summary>
    function NextStatementVisible: Boolean;
    /// <summary>Start von „Nächste Anweisung hier“ (#871) mit dem ziehbaren Pfeil.</summary>
    procedure StartNextStatement;
    /// <summary>Ende von „Nächste Anweisung hier“; die Spalte zuerst.</summary>
    procedure ReleaseNextStatement;
    /// <summary>Wandern Haltepunkte mit dem Code (#841)?</summary>
    function BreakpointAnchorsVisible: Boolean;
    /// <summary>Start der mitwandernden Haltepunkte (#841).</summary>
    procedure StartBreakpointAnchors;
    /// <summary>Sind die Haltepunkt-Regeln (#864) an?</summary>
    function BreakpointRulesVisible: Boolean;
    /// <summary>Start der Haltepunkt-Regeln (#864).</summary>
    procedure StartBreakpointRules;
    /// <summary>Start von „Haltepunkte prüfen“ (#577).</summary>
    procedure StartBreakpointCheck;
    /// <summary>Haltepunkte, die nicht greifen werden (#577): Prüfung vor dem Start; aus = Start wie bisher.</summary>
    function BreakpointCheckPart: IAtlasFeaturePart;
    /// <summary>Start der Haltepunkte auf Methoden (#855).</summary>
    procedure StartMethodBreakpoints;
    /// <summary>Haltepunkte auf Methoden nach Muster (#855): Gruppen laden und beim Start mitwachsen; aus = keine
    /// Befehle, kein Zuhörer.</summary>
    function MethodBreakpointsPart: IAtlasFeaturePart;
    /// <summary>Start von „Haltepunkt nur für ein Objekt“ (#857).</summary>
    procedure StartInstanceBreakpoints;
    /// <summary>Haltepunkt nur für ein Objekt (#857): Frage zu Adressbedingungen vor dem Start; aus = kein Zuhörer.
    /// </summary>
    function InstanceBreakpointPart: IAtlasFeaturePart;
    /// <summary>Start von „Anhalten, wenn sich ein Feld ändert“ (#584).</summary>
    procedure StartDataBreakpoints;
    /// <summary>Anhalten, wenn sich ein Feld ändert (#584): Datenhaltepunkte beobachten und am Ende der Sitzung
    /// entfernen; aus = kein Zuhörer.</summary>
    function DataBreakpointPart: IAtlasFeaturePart;
    /// <summary>Haltepunkt-Sätze (#586): Befehle und Beobachtung des Branchs.</summary>
    function BreakpointSetsPart: IAtlasFeaturePart;
    /// <summary>Bis hier ausführen (#851): Spalte im Rand, Befehle und Zurücksetzen nach dem Halt.</summary>
    function RunToPart: IAtlasFeaturePart;
    /// <summary>Ausführungspfeil ziehen (#871, experimentell): Spalte im Rand und Befehl; aus = nichts davon.</summary>
    function NextStatementPart: IAtlasFeaturePart;
    /// <summary>Haltepunktfenster (#863): Sitzung beobachten, Etiketten laden; aus = kein Fenster.</summary>
    function BreakpointsWindowPart: IAtlasFeaturePart;
    /// <summary>Haltepunkte wandern mit dem Code (#841): Anker und Nachziehen nach Änderungen von außen.</summary>
    function BreakpointAnchorsPart: IAtlasFeaturePart;
    /// <summary>Abhängige Haltepunkte und Trefferbedingungen (#864): Befehl und Zuhörer der Sitzung.</summary>
    function BreakpointRulesPart: IAtlasFeaturePart;
    /// <summary>„Bis hier, Haltepunkte überspringen“ unter der Sicherung des Debuggers: nur im angehaltenen Zustand;
    /// sonst (und nach einem Fehler) geht die Taste an die IDE.</summary>
    function TryRunHereSkip: Boolean;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    /// <summary>Teile für Haltepunkte in ihrer Startreihenfolge.</summary>
    function BreakpointParts: TArray<IAtlasFeaturePart>;
    /// <summary>Befehle für Haltepunkte, noch ohne Sicherung.</summary>
    function BreakpointCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Tastenkürzel: „Bis hier, Haltepunkte überspringen“ (#851).</summary>
    function BreakpointKeys: TArray<TAtlasModuleKey>;
    /// <summary>Befehle mit eigenem Zustand anlegen bzw. abbauen (mit den übrigen Befehlen des Moduls).</summary>
    procedure InstallBreakCommands;
    /// <summary>Baut die Befehle mit eigenem Zustand wieder ab (Gegenstück zu InstallBreakCommands).</summary>
    procedure UninstallBreakCommands;
    /// <summary>Einstellungen übernehmen.</summary>
    procedure ApplyBreakSettings;
    /// <summary>IDE-Thema gewechselt: Fenster der Haltepunkte nachziehen.</summary>
    procedure BreakpointsThemeChanged;
    /// <summary>Schicht der Rinne: Haltepunkte mit Aufrufer (#2548).</summary>
    procedure ProvideBreakpoints(const AScope: IAtlasModuleScope);
  end;

/// <summary>Einträge im Atlas-Menü und im Kontextmenü des Editors.</summary>
function BreakpointMenuEntries: TArray<TAtlasMenuEntry>;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRulesGutter,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatementTexts,
  Atlas.IDE.Debugger.Shell.Settings,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Base.Core.Modules.Contributions;

const
  /// <summary>Strg+F4: nur im angehaltenen Zustand, sonst schließt die IDE wie gewohnt die Datei.</summary>
  cRunToSkipKey = $4073;

{ TAtlasDebugBreakpointsShell }

constructor TAtlasDebugBreakpointsShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

function TAtlasDebugBreakpointsShell.BreakOnNextEventVisible: Boolean;
begin
  Result := FObjects.Breakpoints.EventBreak.Enabled;
end;

function TAtlasDebugBreakpointsShell.BreakOnDataAccessVisible: Boolean;
begin
  Result := FObjects.Breakpoints.DataBreak.Enabled;
end;

function BreakpointCheckVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugCheckBreakpoints;
end;

{ TAtlasDebugBreakpointsShell }

function TAtlasDebugBreakpointsShell.BreakpointSetsRunning: Boolean;
begin
  Result := FObjects.Breakpoints.BreakpointSets.Started;
end;

procedure TAtlasDebugBreakpointsShell.StartBreakpointSets;
begin
  FObjects.Breakpoints.BreakpointSets.Start(TAtlasIdeHost.Messages());
end;

function TAtlasDebugBreakpointsShell.RunToVisible: Boolean;
begin
  Result := FObjects.Breakpoints.RunTo.Enabled;
end;

procedure TAtlasDebugBreakpointsShell.StartRunTo;
begin
  FObjects.Breakpoints.RunTo.Start(TAtlasIdeHost.Messages());
  FObjects.Breakpoints.RunToColumn.Install;
end;

procedure TAtlasDebugBreakpointsShell.ReleaseRunTo;
begin
  FObjects.Breakpoints.RunToColumn.Uninstall;
  FObjects.Breakpoints.RunTo.Release;
end;

function TAtlasDebugBreakpointsShell.NextStatementVisible: Boolean;
begin
  Result := FObjects.Breakpoints.NextStatement.Enabled;
end;

procedure TAtlasDebugBreakpointsShell.StartNextStatement;
begin
  FObjects.Breakpoints.NextStatement.Start(TAtlasIdeHost.Messages());
  FObjects.Breakpoints.NextStatementColumn.Install;
end;

procedure TAtlasDebugBreakpointsShell.ReleaseNextStatement;
begin
  FObjects.Breakpoints.NextStatementColumn.Uninstall;
  FObjects.Breakpoints.NextStatement.Release;
end;

function TAtlasDebugBreakpointsShell.BreakpointAnchorsVisible: Boolean;
begin
  Result := FObjects.Breakpoints.BreakpointAnchors.Enabled;
end;

procedure TAtlasDebugBreakpointsShell.StartBreakpointAnchors;
begin
  FObjects.Breakpoints.BreakpointAnchors.Start(TAtlasIdeHost.Messages());
end;

function TAtlasDebugBreakpointsShell.BreakpointRulesVisible: Boolean;
begin
  Result := FObjects.Breakpoints.BreakpointRules.Enabled;
end;

procedure TAtlasDebugBreakpointsShell.StartBreakpointRules;
begin
  FObjects.Breakpoints.BreakpointRules.Start(TAtlasIdeHost.Messages());
end;

procedure TAtlasDebugBreakpointsShell.StartBreakpointCheck;
begin
  FObjects.Breakpoints.BreakpointCheck.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
end;

function TAtlasDebugBreakpointsShell.BreakpointCheckPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointCheck',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugCheckBreakpoints;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.BreakpointCheck.Started;
    end, StartBreakpointCheck, FObjects.Breakpoints.BreakpointCheck.Release);
end;

function MethodBreakpointsVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugMethodBreakpoints;
end;

{ TAtlasDebugBreakpointsShell }

procedure TAtlasDebugBreakpointsShell.StartMethodBreakpoints;
begin
  FObjects.Breakpoints.MethodBreakpoints.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
end;

function TAtlasDebugBreakpointsShell.MethodBreakpointsPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugMethodBreakpoints',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugMethodBreakpoints;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.MethodBreakpoints.Started;
    end, StartMethodBreakpoints, FObjects.Breakpoints.MethodBreakpoints.Release);
end;

function InstanceBreakpointVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugInstanceBreakpoints;
end;

{ TAtlasDebugBreakpointsShell }

procedure TAtlasDebugBreakpointsShell.StartInstanceBreakpoints;
begin
  FObjects.Breakpoints.InstanceBreakpoint.Start(TAtlasIdeHost.Messages());
end;

function TAtlasDebugBreakpointsShell.InstanceBreakpointPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugInstanceBreakpoints',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugInstanceBreakpoints;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.InstanceBreakpoint.Started;
    end, StartInstanceBreakpoints, FObjects.Breakpoints.InstanceBreakpoint.Release);
end;

function DataBreakpointVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugDataBreakpoints;
end;

{ TAtlasDebugBreakpointsShell }

procedure TAtlasDebugBreakpointsShell.StartDataBreakpoints;
begin
  FObjects.Breakpoints.DataBreakpoint.Start(TAtlasIdeHost.Messages());
end;

function TAtlasDebugBreakpointsShell.DataBreakpointPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugDataBreakpoints',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugDataBreakpoints;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.DataBreakpoint.Started;
    end, StartDataBreakpoints, FObjects.Breakpoints.DataBreakpoint.Release);
end;

function TAtlasDebugBreakpointsShell.BreakpointSetsPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointSets',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel);
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.BreakpointSets.Started;
    end, StartBreakpointSets, FObjects.Breakpoints.BreakpointSets.Release);
end;

function TAtlasDebugBreakpointsShell.RunToPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugRunTo',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugRunToClick;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.RunTo.Started;
    end, StartRunTo, ReleaseRunTo);
end;

function TAtlasDebugBreakpointsShell.NextStatementPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugDragNextStatement',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugDragNextStatement;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.NextStatement.Started;
    end, StartNextStatement, ReleaseNextStatement);
end;

function BreakpointsWindowVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugBreakpointsWindow;
end;

{ TAtlasDebugBreakpointsShell }

function TAtlasDebugBreakpointsShell.BreakpointsWindowPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointsWindow',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugBreakpointsWindow;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.BreakpointList.Started;
    end, FObjects.Breakpoints.BreakpointList.Start, FObjects.Breakpoints.BreakpointList.Release);
end;

function TAtlasDebugBreakpointsShell.BreakpointAnchorsPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointAnchors',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugBreakpointAnchors;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.BreakpointAnchors.Started;
    end, StartBreakpointAnchors, FObjects.Breakpoints.BreakpointAnchors.Release);
end;

function TAtlasDebugBreakpointsShell.BreakpointRulesPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointRules',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugBreakpointRules;
    end,
    function: Boolean
    begin
      Result := FObjects.Breakpoints.BreakpointRules.Started;
    end, StartBreakpointRules, FObjects.Breakpoints.BreakpointRules.Release);
end;

function TAtlasDebugBreakpointsShell.BreakpointParts: TArray<IAtlasFeaturePart>;
begin
  Result := [BreakpointCheckPart, MethodBreakpointsPart, BreakpointSetsPart, RunToPart, NextStatementPart,
    BreakpointsWindowPart,
    InstanceBreakpointPart, BreakpointAnchorsPart, BreakpointRulesPart,
    DataBreakpointPart];
end;

function Command(const AId: string; const ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, ACaption, ARun, AVisible);
end;

{ TAtlasDebugBreakpointsShell }

function TAtlasDebugBreakpointsShell.BreakpointCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Beim nächsten Ereignis anhalten (#856); nur sichtbar, solange debug.breakOnNextEvent an ist.
    Command('Atlas.BreakOnNextEvent', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EventBreakCommand),
      FObjects.Breakpoints.EventBreak.Run, BreakOnNextEventVisible),
    // Anhalten bei Datenzugriff (#870); nur sichtbar, solange debug.dataBreaks an ist.
    Command('Atlas.BreakOnDataAccess', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DataBreakCommand),
      FObjects.Breakpoints.DataBreak.Run, BreakOnDataAccessVisible),
    // Haltepunkte prüfen (#577); nur sichtbar, solange debug.checkBreakpoints an ist.
    Command('Atlas.CheckBreakpoints', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointCheckCommand),
      FObjects.Breakpoints.BreakpointCheck.Run, BreakpointCheckVisible),
    // Haltepunkt auf Methoden (#855); nur sichtbar, solange debug.methodBreakpoints an ist.
    Command('Atlas.MethodBreakpoints',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.MethodBreakpointsCommand),
      FObjects.Breakpoints.MethodBreakpoints.Run, MethodBreakpointsVisible),
    Command('Atlas.MethodBreakpointGroups',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.MethodBreakpointsGroupsCommand),
        FObjects.Breakpoints.MethodBreakpoints.RunGroups,
      MethodBreakpointsVisible),
    // Haltepunkt-Sätze (#586).
    Command('Atlas.BreakpointSetSave',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetSaveCommand),
      FObjects.Breakpoints.BreakpointSets.SaveSet, BreakpointSetsRunning),
    Command('Atlas.BreakpointSetSwitch',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetSwitchCommand),
      FObjects.Breakpoints.BreakpointSets.SwitchSet, BreakpointSetsRunning),
    Command('Atlas.BreakpointSetAdd',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetAddCommand),
      FObjects.Breakpoints.BreakpointSets.AddSet, BreakpointSetsRunning),
    Command('Atlas.BreakpointSetDelete',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetDeleteCommand),
      FObjects.Breakpoints.BreakpointSets.DeleteSet, BreakpointSetsRunning),
    // Bis hier ausführen (#851); nur sichtbar, solange debug.runToClick an ist.
    Command('Atlas.RunToHere', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RunToHereCommand),
      FObjects.Breakpoints.RunTo.RunHere,
      RunToVisible),
    Command('Atlas.RunToHereSkip', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RunToSkipCommand),
      FObjects.Breakpoints.RunTo.RunHereSkip, RunToVisible),
    Command('Atlas.OnceBreakpoint', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RunToOnceCommand),
      FObjects.Breakpoints.RunTo.SetOnce, RunToVisible),
    // Nächste Anweisung hier (#871); nur sichtbar, solange debug.dragNextStatement an ist.
    Command('Atlas.DebugSetNextStatement', TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.Command),
      FObjects.Breakpoints.NextStatement.SetHere, NextStatementVisible),
    // Haltepunktfenster (#863); nur sichtbar, solange debug.breakpointsWindow an ist.
    Command('Atlas.BreakpointsWindow',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointsWindowCommand),
      FObjects.Breakpoints.BreakpointList.ShowWindow, BreakpointsWindowVisible),
    // Haltepunkt nur für ein Objekt (#857); nur sichtbar, solange debug.instanceBreakpoints an ist.
    Command('Atlas.BreakpointOnlyForObject',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.InstanceObjectCommand),
      FObjects.Breakpoints.InstanceBreakpoint.RestrictToObject, InstanceBreakpointVisible),
    Command('Atlas.BreakpointOnlyIf', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.InstanceFieldCommand),
      FObjects.Breakpoints.InstanceBreakpoint.RestrictToField, InstanceBreakpointVisible),
    // Haltepunkte wandern mit dem Code (#841); nur sichtbar, solange debug.breakpointAnchors an ist.
    Command('Atlas.BreakpointAnchorsUndo',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointAnchorsUndoCommand),
      FObjects.Breakpoints.BreakpointAnchors.Undo, BreakpointAnchorsVisible),
    Command('Atlas.BreakpointAnchorsOrphans',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointAnchorsOrphansCommand),
      FObjects.Breakpoints.BreakpointAnchors.ShowOrphans, BreakpointAnchorsVisible),
    // Haltepunkt-Regeln (#864); nur sichtbar, solange debug.breakpointRules an ist.
    Command('Atlas.BreakpointRules', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointRulesCommand),
      FObjects.Breakpoints.BreakpointRules.Edit, BreakpointRulesVisible),
    // Anhalten, wenn sich ein Feld ändert (#584); der Text nennt den Ausdruck unter der Schreibmarke.
    Command('Atlas.BreakOnFieldChange', FObjects.Breakpoints.DataBreakpoint.CommandCaption,
      FObjects.Breakpoints.DataBreakpoint.WatchAtCursor,
      DataBreakpointVisible)];
end;

function BreakpointMenuEntries: TArray<TAtlasMenuEntry>;
begin
  // Die Einträge im Atlas-Menü ordnet Atlas.IDE.Debugger.Shell.Commands (Untermenü Haltepunkte).
  Result := [
    // Bis hier ausführen (#851): die ersten beiden nur in einer Debug-Sitzung, der einmalige Haltepunkt immer.
    ContextEntry('Atlas.RunToHere', WhileDebugging),
    ContextEntry('Atlas.RunToHereSkip', WhileDebugging),
    ContextEntry('Atlas.OnceBreakpoint', nil),
    ContextEntry('Atlas.DebugSetNextStatement', WhileDebugging),
    // Haltepunkt auf Methoden (#855): ohne Sitzung, das Wort am Cursor wird zum Startmuster.
    ContextEntry('Atlas.MethodBreakpoints', nil),
    ContextEntry('Atlas.BreakpointOnlyForObject', WhileDebugging),
    ContextEntry('Atlas.BreakpointOnlyIf', WhileDebugging),
    ContextEntry('Atlas.BreakpointRules', nil),
    ContextEntry('Atlas.BreakOnFieldChange', WhileDebugging)];
end;

{ TAtlasDebugBreakpointsShell }

function TAtlasDebugBreakpointsShell.TryRunHereSkip: Boolean;
var
  mDone: Boolean;
begin
  mDone := False;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      mDone := FObjects.Breakpoints.RunTo.TryRunHereSkip;
    end);
  Result := mDone;
end;

function TAtlasDebugBreakpointsShell.BreakpointKeys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  if not TAtlasDebuggerSettings.Current.DebugRunToClick then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.RunToHereSkip';
  mKey.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RunToSkipCommand);
  mKey.Key := cRunToSkipKey;
  mKey.Attempt :=
    function: Boolean
    begin
      Result := TryRunHereSkip;
    end;
  Result := [mKey];
end;

procedure TAtlasDebugBreakpointsShell.InstallBreakCommands;
begin
  FObjects.Breakpoints.EventBreak.Install(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
  FObjects.Breakpoints.DataBreak.Install(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
  FObjects.Breakpoints.BreakpointList.Install(TAtlasIdeHost.Messages());
end;

procedure TAtlasDebugBreakpointsShell.UninstallBreakCommands;
begin
  FObjects.Breakpoints.BreakpointList.Uninstall;
  FObjects.Breakpoints.DataBreak.Uninstall;
  FObjects.Breakpoints.EventBreak.Uninstall;
end;

procedure TAtlasDebugBreakpointsShell.ApplyBreakSettings;
begin
  FObjects.Breakpoints.EventBreak.ApplySettings;
  FObjects.Breakpoints.DataBreak.ApplySettings;
  FObjects.Breakpoints.BreakpointList.ApplySettings;
end;

procedure TAtlasDebugBreakpointsShell.BreakpointsThemeChanged;
begin
  FObjects.Breakpoints.BreakpointList.ThemeChanged;
end;

procedure TAtlasDebugBreakpointsShell.ProvideBreakpoints(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasGutterLayer,
    TAtlasIdeBreakpointRulesGutter.Create(FObjects.Breakpoints.BreakpointRules) as IAtlasGutterLayer);
end;

end.
