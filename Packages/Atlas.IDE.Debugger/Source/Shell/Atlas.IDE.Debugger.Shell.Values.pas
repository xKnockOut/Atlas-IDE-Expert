/// <summary>Modul Debugger, Teil der Komposition: Werte und Ausdrücke.</summary>
/// <remarks>
/// Teile der Feature-Tabelle rund um Werte und Ausdrücke (#1455): Werte im Editor, angeheftete Werte, „kein Zugriff“
/// erklären, Zugriffsverletzung, Vervollständigung in Debugger-Dialogen, Fenster „Auswerten“, „Warum bin ich hier?“,
/// Bedingung am Halt zerlegen, Laufzeit zwischen Haltepunkten, Rückgabewerte (#844), Fenster „Variablen“, Werte ändern,
/// Debug-Hover aufklappen und Objekte markieren (#839); die Startreihenfolge steht in DebugValueParts. Sie fragen den
/// Server nur, wenn er ohnehin läuft. Dazu der Speicherverlauf (#858, Werte des Prozesses über die Sitzung; ohne
/// Server), der nach dem Schrittfilter startet. Atlas.IDE.Debugger.Shell.Composition stellt sie über den Scope des
/// Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Values;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects,
  Atlas.IDE.Debugger.Shell.ValueEditing;

type
  /// <summary>Teile, Befehle und Tasten rund um Werte und Ausdrücke.</summary>
  TAtlasDebugValuesShell = class
  private
    FObjects: TAtlasDebugObjects;
    FValueEditing: TAtlasDebugValueEditingShell;
    /// <summary>Gilt, solange der aufklappbare Hover läuft; die Abbruchfrage einer Serveranfrage kommt aus einem
    /// anderen
    /// Thread und darf den Teil selbst nicht anfassen.</summary>
    FHoverMark: IAtlasDebugLifeMark;
    /// <summary>Start der Werte im Editor (#508) mit Objekt-Zusammenfassung (#3110).</summary>
    procedure StartDebugInlineValues;
    /// <summary>Ende der Werte im Editor.</summary>
    procedure ReleaseDebugInlineValues;
    /// <summary>„kein Zugriff auf Wert“ erklären (#840): Erklärung und Korrekturen im Hover fragen die
    /// Editor-Funktionen über IAtlasDebugValueDetails (Composition.Contracts).</summary>
    procedure StartDebugUnavailable;
    /// <summary>Start der Vervollständigung in Debugger-Dialogen (#538).</summary>
    procedure StartDebugDialogCompletion;
    /// <summary>Start des Fensters „Auswerten“ (#784) mit Objekt-Zusammenfassung (#3110).</summary>
    procedure StartDebugEvaluate;
    /// <summary>Ende des Fensters „Auswerten“ und der Objekt-Zusammenfassung.</summary>
    procedure ReleaseDebugEvaluate;
    /// <summary>AExpression im Fenster „Auswerten“ zeigen.</summary>
    procedure EvaluateExpression(const AExpression: string);
    /// <summary>Zugriffsverletzung erklären (#865): Knöpfe der Leiste über den Datenfluss (#690) und das Fenster
    /// „Auswerten“ (#784).</summary>
    procedure StartDebugAccessViolation;
    /// <summary>Speicherverlauf (#858): misst ohne Server.</summary>
    procedure StartDebugMemoryTimeline;
    /// <summary>Start von „Warum bin ich hier?“ mit Serverbefehlen im Hintergrund über Base und den Scope AScope; die
    /// Antwort kommt nur, solange das Modul angemeldet ist.</summary>
    function WhyHereStarter(const AScope: IAtlasModuleScope): TProc;
    /// <summary>Start der zerlegten Bedingung (#3927) mit Serverbefehlen im Hintergrund über Base und den Scope
    /// AScope; die
    /// Antwort kommt nur, solange das Modul angemeldet ist. In ihren Zeilen hält sich die Vorhersage (#2169) zurück.
    /// </summary>
    function ConditionBreakdownStarter(const AScope: IAtlasModuleScope): TProc;
    /// <summary>Ende der zerlegten Bedingung; die Vorhersage zeigt wieder alle Zeilen.</summary>
    procedure ReleaseConditionBreakdown;
    /// <summary>Start des Fensters „Variablen“ (#853) mit Serverbefehlen im Hintergrund über Base und den Scope
    /// AScope; die Antwort kommt nur, solange das Modul angemeldet ist.</summary>
    function VariablesStarter(const AScope: IAtlasModuleScope): TProc;
    /// <summary>Angeheftete Werte (#526): „Anheften“ im Debug-Hover.</summary>
    procedure StartDebugPins;
    /// <summary>Start von „Debug-Hover aufklappen“ (#895): Zeilen und alter Wert über IAtlasDebugValueDetails,
    /// Eigenschaften über Base und den Scope AScope.</summary>
    function HoverTreeStarter(const AScope: IAtlasModuleScope): TProc;
    /// <summary>Ende des aufklappbaren Hovers; laufende Anfragen verfallen.</summary>
    procedure ReleaseDebugHoverTree;
    /// <summary>Werte im Editor, „kein Zugriff“ und Zugriffsverletzung.</summary>
    function EditorParts: TArray<IAtlasFeaturePart>;
    /// <summary>Vervollständigung in Debugger-Dialogen und Fenster „Auswerten“.</summary>
    function DialogParts: TArray<IAtlasFeaturePart>;
    /// <summary>„Warum bin ich hier?“ (#1878) und Bedingungen vorausschauen (#2169): Zuhörer der Debug-Sitzung,
    /// Zeichner und Mausklick; beide aus = nichts angemeldet.</summary>
    function WhyHerePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
    /// <summary>Bedingung am Halt zerlegen (#3927): Zuhörer der Debug-Sitzung, Zeichenereignisse und Fenster; aus =
    /// nichts
    /// angemeldet.</summary>
    function ConditionBreakdownPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
    /// <summary>Laufzeit zwischen Haltepunkten (#579): Zuhörer der Debug-Sitzung, Zeichner und Mausklick; aus = nichts
    /// angemeldet.</summary>
    function ElapsedPart: IAtlasFeaturePart;
    /// <summary>Start der Rückgabewerte (#844) mit Serverbefehlen im Hintergrund über Base und den Scope AScope; die
    /// Antwort kommt nur, solange das Modul angemeldet ist.</summary>
    function ReturnValuesStarter(const AScope: IAtlasModuleScope): TProc;
    /// <summary>Rückgabewerte (#844, experimentell): Zuhörer, Haltfilter, Schritt-Haken, Zeichner; aus = nichts
    /// angemeldet, keine Haltepunkte.</summary>
    function ReturnValuesPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
    /// <summary>Fenster „Variablen“ (#853): Zuhörer der Debug-Sitzung und Fenster; aus = nichts angemeldet, kein
    /// Fenster.</summary>
    function VariablesPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
    /// <summary>Debug-Hover aufklappen und Änderungen markieren (#895): Haken des Tooltips und Zuhörer der Sitzung;
    /// beide Schalter aus = nichts angemeldet, der Hover zeigt den Wert wie bisher.</summary>
    function HoverTreePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    destructor Destroy; override;
    /// <summary>„Werte ändern“ und „Objekte markieren“ mit ihren Befehlen und ihrer Taste.</summary>
    property Editing: TAtlasDebugValueEditingShell read FValueEditing;
    /// <summary>Teile für Werte und Ausdrücke in ihrer Startreihenfolge; AScope ist der Scope des Moduls für
    /// Serverbefehle.</summary>
    function DebugValueParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
    /// <summary>Speicherverlauf (#858): Zuhörer der Debug-Sitzung und Zeitgeber; aus = keine Messung.</summary>
    function DebugMemoryParts: TArray<IAtlasFeaturePart>;
    /// <summary>Einstellungen an „kein Zugriff“, Vervollständigung in Dialogen, die Fenster „Auswerten“ und
    /// „Variablen“ und der Speicherverlauf.</summary>
    procedure ApplyValueSettings;
    /// <summary>Thema der Fenster „Auswerten“, „Variablen“ und „Atlas: Speicher“.</summary>
    procedure ValueThemeChanged;
    /// <summary>Fenster „Variablen“ zeigen (#853).</summary>
    procedure ShowVariablesWindow;
    /// <summary>Befehl Atlas.DebugMemory: Fenster „Atlas: Speicher“.</summary>
    procedure ShowDebugMemory;
  end;

/// <summary>Befehl „Variablen“ sichtbar: debug.variablesWindow an.</summary>
function VariablesWindowVisible: Boolean;
/// <summary>Befehl Atlas.DebugMemory sichtbar: debug.memoryTimeline an.</summary>
function DebugMemoryVisible: Boolean;
/// <summary>Menütext des Befehls Atlas.DebugMemory.</summary>
function DebugMemoryCommandText: string;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.HoverTree,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.DataFlow,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Results.Commands,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts,
  Atlas.IDE.Debugger.Shell.Entries;

const
  /// <summary>Wartezeit auf die Eigenschaften aus dem Index (#895); danach nur die Felder aus dem Debugger.</summary>
  cHoverTreeTimeoutMs = 3000;

{ Dienste von Base }

procedure LogLine(AText: string);
begin
  TAtlasIdeHost.Log(AText);
end;

{ Start der Teile }

{ TAtlasDebugValuesShell }

constructor TAtlasDebugValuesShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
  FValueEditing := TAtlasDebugValueEditingShell.Create(AObjects);
end;

destructor TAtlasDebugValuesShell.Destroy;
begin
  FValueEditing.Free;
  inherited Destroy;
end;

procedure TAtlasDebugValuesShell.StartDebugInlineValues;
begin
  // Fragt den Server nur, wenn er ohnehin läuft.
  FObjects.Values.InlineValues.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end);
  // Objekte als Zusammenfassung statt des ersten Felds (#3110).
  FObjects.Values.InlineValues.OnSummary :=
    function(const AName, ATypeName, AText: string): string
    begin
      Result := FObjects.Values.ObjectSummary.Summary(AName, ATypeName, AText, False);
    end;
end;

procedure TAtlasDebugValuesShell.ReleaseDebugInlineValues;
begin
  FObjects.Values.InlineValues.OnSummary := nil;
  FObjects.Values.InlineValues.Release;
end;

procedure TAtlasDebugValuesShell.StartDebugUnavailable;
begin
  FObjects.Values.Unavailable.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
end;

procedure TAtlasDebugValuesShell.StartDebugDialogCompletion;
begin
  FObjects.Values.DialogCompletion.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, LogLine, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugExpressionHistory));
  FObjects.Values.DialogCompletion.ApplySettings;
end;

procedure TAtlasDebugValuesShell.StartDebugEvaluate;
begin
  FObjects.Values.Evaluate.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end);
  // Objekte hinter dem Wert zusammenfassen (#3110).
  FObjects.Values.Evaluate.Decoration.OnValueSummary :=
    function(const AExpression, AValue: string; ACalls: Boolean): string
    begin
      Result := FObjects.Values.ObjectSummary.Cached(AExpression, AValue, ACalls);
    end;
end;

procedure TAtlasDebugValuesShell.ReleaseDebugEvaluate;
begin
  FObjects.Values.Evaluate.Decoration.OnValueSummary := nil;
  FObjects.Values.Evaluate.Release;
  FObjects.Values.ObjectSummary.Release;
end;

procedure ShowWhereAssigned(const AFileName: string; ALine, ACharacter: Integer; const AName: string);
begin
  TAtlasIdeResults.ShowDataFlow(TAtlasDataFlowDirection.Sources, AFileName, ALine, ACharacter, AName);
end;

{ TAtlasDebugValuesShell }

procedure TAtlasDebugValuesShell.EvaluateExpression(const AExpression: string);
begin
  FObjects.Values.Evaluate.ShowWindow(AExpression);
end;

procedure TAtlasDebugValuesShell.StartDebugAccessViolation;
begin
  FObjects.Stops.AccessViolation.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasIdeHost.Messages());
  FObjects.Stops.AccessViolation.SetWhereAssigned(ShowWhereAssigned);
  FObjects.Stops.AccessViolation.SetEvaluate(EvaluateExpression);
end;

procedure TAtlasDebugValuesShell.StartDebugMemoryTimeline;
begin
  FObjects.Values.MemoryTimeline.Start(TAtlasIdeHost.Messages());
end;

function TAtlasDebugValuesShell.WhyHereStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FObjects.Values.WhyHere.Start(
        function: TLspSession
        begin
          Result := TAtlasIdeHost.RunningSession;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
    end;
end;

function TAtlasDebugValuesShell.ConditionBreakdownStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FObjects.Values.ConditionBreakdown.Start(
        function: TLspSession
        begin
          Result := TAtlasIdeHost.RunningSession;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
      FObjects.Values.WhyHere.OnCovered :=
        function(const AFileName: string; ALine: Integer): Boolean
        begin
          Result := FObjects.Values.ConditionBreakdown.Covers(AFileName, ALine);
        end;
    end;
end;

procedure TAtlasDebugValuesShell.ReleaseConditionBreakdown;
begin
  FObjects.Values.WhyHere.OnCovered := nil;
  FObjects.Values.ConditionBreakdown.Release;
end;

function TAtlasDebugValuesShell.VariablesStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FObjects.Values.Variables.Start(
        function: TLspSession
        begin
          Result := TAtlasIdeHost.RunningSession;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
    end;
end;

procedure TAtlasDebugValuesShell.StartDebugPins;
begin
  FObjects.Values.Pins.Start(TAtlasIdeHost.Messages());
end;

/// <summary>Serveranfragen des Hovers über AScope; sie verfallen mit AMark.</summary>
function HoverRequests(const AScope: IAtlasModuleScope; const AMark: IAtlasDebugLifeMark): TAtlasHoverTreeRequestRunner;
begin
  Result :=
    function(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunRequestAsync(AScope, TAtlasFeature.Debugger,
        TAtlasServerRequest.Create(AMethod, AParamsJson, cHoverTreeTimeoutMs,
        function: Boolean
        begin
          // Anfragen verfallen mit dem Teil.
          Result := not AMark.Alive;
        end), ADone);
    end;
end;

function TAtlasDebugValuesShell.HoverTreeStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FHoverMark := TAtlasDebugLifeMark.Create;
      FObjects.Values.HoverTree.Start(HoverRequests(AScope, FHoverMark));
    end;
end;

procedure TAtlasDebugValuesShell.ReleaseDebugHoverTree;
begin
  if FHoverMark <> nil then
  begin
    FHoverMark.Finish;
  end;
  FObjects.Values.HoverTree.Release;
end;

{ TAtlasDebugValuesShell }

function TAtlasDebugValuesShell.EditorParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Werte im Editor (#508): Zuhörer der Debug-Sitzung und Zeichner; aus = nichts angemeldet.
    TAtlasFeaturePart.When('DebugInlineValues',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugInlineValues;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.InlineValues.Started;
      end, StartDebugInlineValues, ReleaseDebugInlineValues),
    // Angeheftete Werte (#526): Aktion im Hover, Zuhörer und Zeichner; aus = nichts angemeldet.
    TAtlasFeaturePart.When('DebugPinnedValues',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugPinnedValues;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.Pins.Started;
      end, StartDebugPins, FObjects.Values.Pins.Release),
    // „kein Zugriff auf Wert“ erklären (#840): Hover und Werte im Editor.
    TAtlasFeaturePart.When('DebugUnavailable',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugExplainUnavailable;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.Unavailable.Started;
      end, StartDebugUnavailable, FObjects.Values.Unavailable.Release),
    // Zugriffsverletzung erklären (#865): Zuhörer des Exception-Verlaufs und Zeichner.
    TAtlasFeaturePart.When('DebugAccessViolation',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugExplainAccessViolation;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.AccessViolation.Started;
      end, StartDebugAccessViolation, FObjects.Stops.AccessViolation.Release)]
end;

function TAtlasDebugValuesShell.DialogParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Vervollständigung in Debugger-Dialogen (#538): aus = kein Zeitgeber, kein Tastatur-Hook.
    TAtlasFeaturePart.When('DebugDialogCompletion',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugCompletionInDialogs;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.DialogCompletion.Started;
      end, StartDebugDialogCompletion, FObjects.Values.DialogCompletion.Release),
    // Fenster „Auswerten“ (#784): aus = kein Fenster, kein Zuhörer, Strg+F7 bleibt bei der IDE.
    TAtlasFeaturePart.When('DebugEvaluate',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugEvaluateWindow;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.Evaluate.Started;
      end, StartDebugEvaluate, ReleaseDebugEvaluate)]
end;

function TAtlasDebugValuesShell.WhyHerePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugWhyHere',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and (TAtlasDebuggerSettings.Current.DebugWhyHere or
        TAtlasDebuggerSettings.Current.DebugPredictConditions);
    end,
    function: Boolean
    begin
      Result := FObjects.Values.WhyHere.Started;
    end, WhyHereStarter(AScope), FObjects.Values.WhyHere.Release);
end;

function TAtlasDebugValuesShell.ConditionBreakdownPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugConditionBreakdown',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugConditionBreakdown;
    end,
    function: Boolean
    begin
      Result := FObjects.Values.ConditionBreakdown.Started;
    end, ConditionBreakdownStarter(AScope), ReleaseConditionBreakdown);
end;

function TAtlasDebugValuesShell.ElapsedPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugShowElapsed',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugShowElapsed;
    end,
    function: Boolean
    begin
      Result := FObjects.Values.Elapsed.Started;
    end, FObjects.Values.Elapsed.Start, FObjects.Values.Elapsed.Release);
end;

function TAtlasDebugValuesShell.ReturnValuesStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FObjects.Values.ReturnValues.Start(
        function: TLspSession
        begin
          Result := TAtlasIdeHost.RunningSession;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
    end;
end;

function TAtlasDebugValuesShell.ReturnValuesPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugReturnValues',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugReturnValues;
    end,
    function: Boolean
    begin
      Result := FObjects.Values.ReturnValues.Started;
    end, ReturnValuesStarter(AScope), FObjects.Values.ReturnValues.Release);
end;

function TAtlasDebugValuesShell.VariablesPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugVariablesWindow',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugVariablesWindow;
    end,
    function: Boolean
    begin
      Result := FObjects.Values.Variables.Started;
    end, VariablesStarter(AScope), FObjects.Values.Variables.Release);
end;

function TAtlasDebugValuesShell.HoverTreePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugHoverTree',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and (TAtlasDebuggerSettings.Current.DebugHoverExpand or
        TAtlasDebuggerSettings.Current.DebugHoverChanges);
    end,
    function: Boolean
    begin
      Result := FObjects.Values.HoverTree.Started;
    end, HoverTreeStarter(AScope), ReleaseDebugHoverTree);
end;

function TAtlasDebugValuesShell.DebugValueParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := EditorParts + DialogParts + [WhyHerePart(AScope), ConditionBreakdownPart(AScope), ElapsedPart,
    ReturnValuesPart(AScope), FValueEditing.EditValuePart(AScope), HoverTreePart(AScope), VariablesPart(AScope),
      FValueEditing.ObjectMarksPart];
end;

function TAtlasDebugValuesShell.DebugMemoryParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    TAtlasFeaturePart.When('DebugMemoryTimeline',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugMemoryTimeline;
      end,
      function: Boolean
      begin
        Result := FObjects.Values.MemoryTimeline.Started;
      end, StartDebugMemoryTimeline, FObjects.Values.MemoryTimeline.Release)];
end;

procedure TAtlasDebugValuesShell.ShowDebugMemory;
begin
  FObjects.Values.MemoryTimeline.ShowWindow;
end;

function DebugMemoryCommandText: string;
begin
  Result := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryCommand);
end;

function DebugMemoryVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugMemoryTimeline;
end;

{ TAtlasDebugValuesShell }

procedure TAtlasDebugValuesShell.ApplyValueSettings;
begin
  // debug.explainUnavailable (#840): Ergänzungen der Fehlertexte neu lesen.
  FObjects.Values.Unavailable.ApplySettings;
  // debug.completionInDialogs (#538): ausgeschaltet das Feld loslassen.
  FObjects.Values.DialogCompletion.ApplySettings;
  // debug.evaluateWindow.replaceCtrlF7 (#784): Strg+F7 an- bzw. abhängen.
  FObjects.Values.Evaluate.ApplySettings;
  // debug.memoryTimeline.intervalMs (#858); aus: Fenster zu.
  FObjects.Values.MemoryTimeline.ApplySettings;
  // debug.variablesWindow (#853): ausgeschaltet verschwindet das Fenster.
  FObjects.Values.Variables.ApplySettings;
end;

procedure TAtlasDebugValuesShell.ValueThemeChanged;
begin
  FObjects.Values.ObjectMarks.ThemeChanged;
  FObjects.Values.Evaluate.ThemeChanged;
  FObjects.Values.Variables.ThemeChanged;
  FObjects.Values.MemoryTimeline.ThemeChanged;
end;

procedure TAtlasDebugValuesShell.ShowVariablesWindow;
begin
  FObjects.Values.Variables.ShowWindow;
end;

function VariablesWindowVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugVariablesWindow;
end;

end.
