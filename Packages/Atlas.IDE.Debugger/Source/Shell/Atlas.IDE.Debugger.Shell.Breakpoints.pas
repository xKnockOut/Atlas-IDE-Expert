/// <summary>Modul Debugger, Teil der Komposition: Anhalten und Haltepunkte (Teile, Befehle, Menüs,
/// Einstellungen).</summary>
/// <remarks>
/// Modul Debugger, Teil der Komposition: Anhalten und Haltepunkte. Teile der
/// Feature-Tabelle, Befehle, Menüeinträge und Einstellungen für „Beim nächsten
/// Ereignis anhalten“ (#856), „Haltepunkte prüfen“ (#577), „Haltepunkt auf
/// Methoden“ (#855), Haltepunkt-Sätze (#586), „Bis hier ausführen“ (#851), das
/// Haltepunktfenster (#863), „Haltepunkt nur für ein Objekt“ (#857), Haltepunkte,
/// die mit dem Code wandern (#841), Haltepunkt-Regeln (#864), „Anhalten, wenn
/// sich ein Feld ändert“ (#584), „Anhalten bei Datenzugriff“ (#870), die Marke
/// für Haltepunkte mit Aufrufer in der Rinne (#2548) und „Nächste Anweisung hier“
/// samt gezogenem Ausführungspfeil (#871).
/// Atlas.IDE.Debugger.Shell.Composition hängt die Befehle unter die Sicherung des
/// Debuggers, ruft Install/Uninstall mit seinen übrigen Befehlen und stellt
/// alles über den Scope des Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Breakpoints;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Teile für Haltepunkte in ihrer Startreihenfolge.</summary>
function BreakpointParts: TArray<IAtlasFeaturePart>;
/// <summary>Befehle für Haltepunkte, noch ohne Sicherung.</summary>
function BreakpointCommands: TArray<TAtlasModuleCommand>;
/// <summary>Einträge im Atlas-Menü und im Kontextmenü des Editors.</summary>
function BreakpointMenuEntries: TArray<TAtlasMenuEntry>;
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

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreak,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreak,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Hosting.RunTo,
  Atlas.IDE.Debugger.Debug.Hosting.RunToColumn,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointList,
  Atlas.IDE.Debugger.Debug.Hosting.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Shell.BreakpointRulesGutter,
  Atlas.IDE.Base.Platform.GutterMarks,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatement,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatementColumn,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatementTexts,
  Atlas.IDE.Debugger.Shell.Settings,
  Atlas.IDE.Base.Core.Modules.Contributions;

const
  /// <summary>Strg+F4: nur im angehaltenen Zustand, sonst schließt die IDE wie gewohnt die Datei.</summary>
  cRunToSkipKey = $4073;

function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

function Session: TLspSession;
begin
  Result := TAtlasIdeHost.RunningSession;
end;

function BreakOnNextEventVisible: Boolean;
begin
  Result := TAtlasIdeEventBreak.Enabled;
end;

function BreakOnDataAccessVisible: Boolean;
begin
  Result := TAtlasIdeDataBreak.Enabled;
end;

function BreakpointCheckVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugCheckBreakpoints;
end;

function BreakpointSetsRunning: Boolean;
begin
  Result := TAtlasIdeBreakpointSets.Started;
end;

procedure StartBreakpointSets;
begin
  TAtlasIdeBreakpointSets.Start(TAtlasIdeHost.Messages());
end;

function RunToVisible: Boolean;
begin
  Result := TAtlasIdeRunTo.Enabled;
end;

procedure StartRunTo;
begin
  TAtlasIdeRunTo.Start(TAtlasIdeHost.Messages());
  TAtlasIdeRunToColumn.Install;
end;

procedure ReleaseRunTo;
begin
  TAtlasIdeRunToColumn.Uninstall;
  TAtlasIdeRunTo.Release;
end;

function NextStatementVisible: Boolean;
begin
  Result := TAtlasIdeNextStatement.Enabled;
end;

procedure StartNextStatement;
begin
  TAtlasIdeNextStatement.Start(TAtlasIdeHost.Messages());
  TAtlasIdeNextStatementColumn.Install;
end;

procedure ReleaseNextStatement;
begin
  TAtlasIdeNextStatementColumn.Uninstall;
  TAtlasIdeNextStatement.Release;
end;

function BreakpointAnchorsVisible: Boolean;
begin
  Result := TAtlasIdeBreakpointAnchors.Enabled;
end;

procedure StartBreakpointAnchors;
begin
  TAtlasIdeBreakpointAnchors.Start(TAtlasIdeHost.Messages());
end;

function BreakpointRulesVisible: Boolean;
begin
  Result := TAtlasIdeBreakpointRules.Enabled;
end;

procedure StartBreakpointRules;
begin
  TAtlasIdeBreakpointRules.Start(TAtlasIdeHost.Messages());
end;

procedure StartBreakpointCheck;
begin
  TAtlasIdeBreakpointCheck.Start(
    function: TLspSession
    begin
      Result := Session;
    end, TAtlasIdeHost.Messages());
end;

/// <summary>Haltepunkte, die nicht greifen werden (#577): Prüfung vor dem Start; aus = Start wie bisher.</summary>
function BreakpointCheckPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointCheck',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugCheckBreakpoints;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeBreakpointCheck.Started;
    end, StartBreakpointCheck, TAtlasIdeBreakpointCheck.Release);
end;

function MethodBreakpointsVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugMethodBreakpoints;
end;

procedure StartMethodBreakpoints;
begin
  TAtlasIdeMethodBreakpoints.Start(
    function: TLspSession
    begin
      Result := Session;
    end, TAtlasIdeHost.Messages());
end;

/// <summary>Haltepunkte auf Methoden nach Muster (#855): Gruppen laden und beim Start mitwachsen; aus = keine
/// Befehle, kein Zuhörer.</summary>
function MethodBreakpointsPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugMethodBreakpoints',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugMethodBreakpoints;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeMethodBreakpoints.Started;
    end, StartMethodBreakpoints, TAtlasIdeMethodBreakpoints.Release);
end;

function InstanceBreakpointVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugInstanceBreakpoints;
end;

procedure StartInstanceBreakpoints;
begin
  TAtlasIdeInstanceBreakpoint.Start(TAtlasIdeHost.Messages());
end;

/// <summary>Haltepunkt nur für ein Objekt (#857): Frage zu Adressbedingungen vor dem Start; aus = kein Zuhörer.
/// </summary>
function InstanceBreakpointPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugInstanceBreakpoints',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugInstanceBreakpoints;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeInstanceBreakpoint.Started;
    end, StartInstanceBreakpoints, TAtlasIdeInstanceBreakpoint.Release);
end;

function DataBreakpointVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugDataBreakpoints;
end;

procedure StartDataBreakpoints;
begin
  TAtlasIdeDataBreakpoint.Start(TAtlasIdeHost.Messages());
end;

/// <summary>Anhalten, wenn sich ein Feld ändert (#584): Datenhaltepunkte beobachten und am Ende der Sitzung
/// entfernen; aus = kein Zuhörer.</summary>
function DataBreakpointPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugDataBreakpoints',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugDataBreakpoints;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDataBreakpoint.Started;
    end, StartDataBreakpoints, TAtlasIdeDataBreakpoint.Release);
end;

/// <summary>Haltepunkt-Sätze (#586): Befehle und Beobachtung des Branchs.</summary>
function BreakpointSetsPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointSets',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel);
    end,
    function: Boolean
    begin
      Result := TAtlasIdeBreakpointSets.Started;
    end, StartBreakpointSets, TAtlasIdeBreakpointSets.Release);
end;

/// <summary>Bis hier ausführen (#851): Spalte im Rand, Befehle und Zurücksetzen nach dem Halt.</summary>
function RunToPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugRunTo',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugRunToClick;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeRunTo.Started;
    end, StartRunTo, ReleaseRunTo);
end;

/// <summary>Ausführungspfeil ziehen (#871, experimentell): Spalte im Rand und Befehl; aus = nichts davon.</summary>
function NextStatementPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugDragNextStatement',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugDragNextStatement;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeNextStatement.Started;
    end, StartNextStatement, ReleaseNextStatement);
end;

function BreakpointsWindowVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugBreakpointsWindow;
end;

/// <summary>Haltepunktfenster (#863): Sitzung beobachten, Etiketten laden; aus = kein Fenster.</summary>
function BreakpointsWindowPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointsWindow',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugBreakpointsWindow;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugBreakpointList.Started;
    end, TAtlasIdeDebugBreakpointList.Start, TAtlasIdeDebugBreakpointList.Release);
end;

/// <summary>Haltepunkte wandern mit dem Code (#841): Anker und Nachziehen nach Änderungen von außen.</summary>
function BreakpointAnchorsPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointAnchors',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugBreakpointAnchors;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeBreakpointAnchors.Started;
    end, StartBreakpointAnchors, TAtlasIdeBreakpointAnchors.Release);
end;

/// <summary>Abhängige Haltepunkte und Trefferbedingungen (#864): Befehl und Zuhörer der Sitzung.</summary>
function BreakpointRulesPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugBreakpointRules',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugBreakpointRules;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeBreakpointRules.Started;
    end, StartBreakpointRules, TAtlasIdeBreakpointRules.Release);
end;

function BreakpointParts: TArray<IAtlasFeaturePart>;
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

function BreakpointCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Beim nächsten Ereignis anhalten (#856); nur sichtbar, solange debug.breakOnNextEvent an ist.
    Command('Atlas.BreakOnNextEvent', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EventBreakCommand),
      TAtlasIdeEventBreak.Run, BreakOnNextEventVisible),
    // Anhalten bei Datenzugriff (#870); nur sichtbar, solange debug.dataBreaks an ist.
    Command('Atlas.BreakOnDataAccess', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DataBreakCommand),
      TAtlasIdeDataBreak.Run, BreakOnDataAccessVisible),
    // Haltepunkte prüfen (#577); nur sichtbar, solange debug.checkBreakpoints an ist.
    Command('Atlas.CheckBreakpoints', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointCheckCommand),
      TAtlasIdeBreakpointCheck.Run, BreakpointCheckVisible),
    // Haltepunkt auf Methoden (#855); nur sichtbar, solange debug.methodBreakpoints an ist.
    Command('Atlas.MethodBreakpoints',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.MethodBreakpointsCommand),
      TAtlasIdeMethodBreakpoints.Run, MethodBreakpointsVisible),
    Command('Atlas.MethodBreakpointGroups',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.MethodBreakpointsGroupsCommand),
        TAtlasIdeMethodBreakpoints.RunGroups,
      MethodBreakpointsVisible),
    // Haltepunkt-Sätze (#586).
    Command('Atlas.BreakpointSetSave',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetSaveCommand),
      TAtlasIdeBreakpointSets.SaveSet, BreakpointSetsRunning),
    Command('Atlas.BreakpointSetSwitch',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetSwitchCommand),
      TAtlasIdeBreakpointSets.SwitchSet, BreakpointSetsRunning),
    Command('Atlas.BreakpointSetAdd',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetAddCommand),
      TAtlasIdeBreakpointSets.AddSet, BreakpointSetsRunning),
    Command('Atlas.BreakpointSetDelete',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointSetDeleteCommand),
      TAtlasIdeBreakpointSets.DeleteSet, BreakpointSetsRunning),
    // Bis hier ausführen (#851); nur sichtbar, solange debug.runToClick an ist.
    Command('Atlas.RunToHere', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RunToHereCommand),
      TAtlasIdeRunTo.RunHere,
      RunToVisible),
    Command('Atlas.RunToHereSkip', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RunToSkipCommand),
      TAtlasIdeRunTo.RunHereSkip, RunToVisible),
    Command('Atlas.OnceBreakpoint', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RunToOnceCommand),
      TAtlasIdeRunTo.SetOnce, RunToVisible),
    // Nächste Anweisung hier (#871); nur sichtbar, solange debug.dragNextStatement an ist.
    Command('Atlas.DebugSetNextStatement', TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.Command),
      TAtlasIdeNextStatement.SetHere, NextStatementVisible),
    // Haltepunktfenster (#863); nur sichtbar, solange debug.breakpointsWindow an ist.
    Command('Atlas.BreakpointsWindow',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointsWindowCommand),
      TAtlasIdeDebugBreakpointList.ShowWindow, BreakpointsWindowVisible),
    // Haltepunkt nur für ein Objekt (#857); nur sichtbar, solange debug.instanceBreakpoints an ist.
    Command('Atlas.BreakpointOnlyForObject',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.InstanceObjectCommand),
      TAtlasIdeInstanceBreakpoint.RestrictToObject, InstanceBreakpointVisible),
    Command('Atlas.BreakpointOnlyIf', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.InstanceFieldCommand),
      TAtlasIdeInstanceBreakpoint.RestrictToField, InstanceBreakpointVisible),
    // Haltepunkte wandern mit dem Code (#841); nur sichtbar, solange debug.breakpointAnchors an ist.
    Command('Atlas.BreakpointAnchorsUndo',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointAnchorsUndoCommand),
      TAtlasIdeBreakpointAnchors.Undo, BreakpointAnchorsVisible),
    Command('Atlas.BreakpointAnchorsOrphans',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointAnchorsOrphansCommand),
      TAtlasIdeBreakpointAnchors.ShowOrphans, BreakpointAnchorsVisible),
    // Haltepunkt-Regeln (#864); nur sichtbar, solange debug.breakpointRules an ist.
    Command('Atlas.BreakpointRules', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.BreakpointRulesCommand),
      TAtlasIdeBreakpointRules.Edit, BreakpointRulesVisible),
    // Anhalten, wenn sich ein Feld ändert (#584); der Text nennt den Ausdruck unter der Schreibmarke.
    Command('Atlas.BreakOnFieldChange', TAtlasIdeDataBreakpoint.CommandCaption, TAtlasIdeDataBreakpoint.WatchAtCursor,
      DataBreakpointVisible)];
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

/// <summary>Läuft eine Debug-Sitzung? Für „nur für ein Objekt“ (#857) muss das Programm angehalten sein.</summary>
function WhileDebugging(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.Debugging;
end;

/// <summary>Eintrag im Untermenü „Debuggen“ von Atlas im Kontextmenü des Editors; AWhen nil = immer.</summary>
function ContextEntry(const ACommandId: string; const AWhen: TAtlasMenuWhen): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.EditorContext);
  Result.Section := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEditorMenuGroup);
  Result.Group := 'debug';
  Result.When := AWhen;
end;

function BreakpointMenuEntries: TArray<TAtlasMenuEntry>;
begin
  // Die Einträge im Atlas-Menü ordnet Atlas.IDE.Debugger.Shell.Composition (Untermenü Haltepunkte).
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

/// <summary>„Bis hier, Haltepunkte überspringen“ unter der Sicherung des Debuggers: nur im angehaltenen Zustand;
/// sonst (und nach einem Fehler) geht die Taste an die IDE.</summary>
function TryRunHereSkip: Boolean;
var
  mDone: Boolean;
begin
  mDone := False;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      mDone := TAtlasIdeRunTo.TryRunHereSkip;
    end);
  Result := mDone;
end;

function BreakpointKeys: TArray<TAtlasModuleKey>;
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

procedure InstallBreakCommands;
begin
  TAtlasIdeEventBreak.Install(
    function: TLspSession
    begin
      Result := Session;
    end, TAtlasIdeHost.Messages());
  TAtlasIdeDataBreak.Install(
    function: TLspSession
    begin
      Result := Session;
    end, TAtlasIdeHost.Messages());
  TAtlasIdeDebugBreakpointList.Install(TAtlasIdeHost.Messages());
end;

procedure UninstallBreakCommands;
begin
  TAtlasIdeDebugBreakpointList.Uninstall;
  TAtlasIdeDataBreak.Uninstall;
  TAtlasIdeEventBreak.Uninstall;
end;

procedure ApplyBreakSettings;
begin
  TAtlasIdeEventBreak.ApplySettings;
  TAtlasIdeDataBreak.ApplySettings;
  TAtlasIdeDebugBreakpointList.ApplySettings;
end;

procedure BreakpointsThemeChanged;
begin
  TAtlasIdeDebugBreakpointList.ThemeChanged;
end;

procedure ProvideBreakpoints(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasGutterLayer, TAtlasIdeBreakpointRulesGutter.Create as IAtlasGutterLayer);
end;

end.
