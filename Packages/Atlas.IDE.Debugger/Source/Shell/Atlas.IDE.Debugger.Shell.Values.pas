/// <summary>Modul Debugger, Teil der Komposition: Werte und Ausdrücke.</summary>
/// <remarks>
/// Modul Debugger (#1455), Teil der Komposition: die Teile der
/// Feature-Tabelle rund um Werte und Ausdrücke, in dieser Reihenfolge Werte im
/// Editor, angeheftete Werte, „kein Zugriff“ erklären, Zugriffsverletzung, Vervollständigung in
/// Debugger-Dialogen, Fenster „Auswerten“, „Warum bin ich hier?“, Bedingung am Halt zerlegen, Laufzeit zwischen
/// Haltepunkten, Werte ändern, Debug-Hover aufklappen und Fenster „Variablen“. Sie fragen den Server nur, wenn er
/// ohnehin läuft. Dazu der Speicherverlauf (#858, Werte des Prozesses über die Sitzung; ohne Server), der nach dem
/// Schrittfilter startet.
/// Atlas.IDE.Debugger.Shell.Composition stellt sie über den Scope des Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Values;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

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
/// <summary>Befehl „Variablen“ sichtbar: debug.variablesWindow an.</summary>
function VariablesWindowVisible: Boolean;
/// <summary>Befehl Atlas.DebugMemory: Fenster „Atlas: Speicher“.</summary>
procedure ShowDebugMemory;
/// <summary>Befehl Atlas.DebugMemory sichtbar: debug.memoryTimeline an.</summary>
function DebugMemoryVisible: Boolean;
/// <summary>Menütext des Befehls Atlas.DebugMemory.</summary>
function DebugMemoryCommandText: string;
/// <summary>Befehle „Wert ändern“ und „Geänderten Wert zurücksetzen“ (#868), noch ohne Sicherung.</summary>
function ValueCommands: TArray<TAtlasModuleCommand>;
/// <summary>Einträge im Kontextmenü des Editors für Werte ändern (#868).</summary>
function ValueMenuEntries: TArray<TAtlasMenuEntry>;
/// <summary>Taste F2 für „Wert ändern“ (#868), nur im angehaltenen Zustand.</summary>
function ValueKeys: TArray<TAtlasModuleKey>;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.DataFlow,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValues,
  Atlas.IDE.Debugger.Debug.Hosting.Pins,
  Atlas.IDE.Debugger.Debug.Hosting.EditValue,
  Atlas.IDE.Debugger.Debug.Hosting.HoverTree,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolation,
  Atlas.IDE.Debugger.Debug.Hosting.WhyHere,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Hosting.Elapsed,
  Atlas.IDE.Debugger.Debug.Hosting.ReturnValues,
  Atlas.IDE.Debugger.Debug.Hosting.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectSummary,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTimeline,
  Atlas.IDE.Debugger.Debug.Hosting.DialogCompletion,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts;

const
  /// <summary>F2 (VK_F2): nur im angehaltenen Zustand mit Bezeichner an der Schreibmarke, sonst geht sie an die IDE.
  /// </summary>
  cEditValueKey = $71;
  /// <summary>Wartezeit auf die Eigenschaften aus dem Index (#895); danach nur die Felder aus dem Debugger.</summary>
  cHoverTreeTimeoutMs = 3000;

{ Dienste von Base }

function Session: TLspSession;
begin
  Result := TAtlasIdeHost.RunningSession;
end;

procedure LogLine(AText: string);
begin
  TAtlasIdeHost.Log(AText);
end;

function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

{ Start der Teile }

procedure StartDebugInlineValues;
begin
  // Fragt den Server nur, wenn er ohnehin läuft.
  TAtlasIdeDebugInlineValues.Start(
    function: TLspSession
    begin
      Result := Session;
    end);
  // Objekte als Zusammenfassung statt des ersten Felds (#3110).
  TAtlasIdeDebugInlineValues.OnSummary :=
    function(const AName, ATypeName, AText: string): string
    begin
      Result := TAtlasIdeDebugObjectSummary.Summary(AName, ATypeName, AText, False);
    end;
end;

procedure ReleaseDebugInlineValues;
begin
  TAtlasIdeDebugInlineValues.OnSummary := nil;
  TAtlasIdeDebugInlineValues.Release;
end;

/// <summary>„kein Zugriff auf Wert“ erklären (#840): Erklärung und Korrekturen im Hover fragen die
/// Editor-Funktionen über IAtlasDebugValueDetails (Composition.Contracts).</summary>
procedure StartDebugUnavailable;
begin
  TAtlasIdeDebugUnavailable.Start(
    function: TLspSession
    begin
      Result := Session;
    end, TAtlasIdeHost.Messages());
end;

procedure ReleaseDebugUnavailable;
begin
  TAtlasIdeDebugUnavailable.Release;
end;

procedure StartDebugDialogCompletion;
begin
  TAtlasIdeDebugDialogCompletion.Start(
    function: TLspSession
    begin
      Result := Session;
    end, LogLine, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugExpressionHistory));
  TAtlasIdeDebugDialogCompletion.ApplySettings;
end;

procedure StartDebugEvaluate;
begin
  TAtlasIdeDebugEvaluate.Start(
    function: TLspSession
    begin
      Result := Session;
    end);
  // Objekte hinter dem Wert zusammenfassen (#3110).
  TAtlasIdeEvaluateDecoration.OnValueSummary :=
    function(const AExpression, AValue: string; ACalls: Boolean): string
    begin
      Result := TAtlasIdeDebugObjectSummary.Cached(AExpression, AValue, ACalls);
    end;
end;

procedure ReleaseDebugEvaluate;
begin
  TAtlasIdeEvaluateDecoration.OnValueSummary := nil;
  TAtlasIdeDebugEvaluate.Release;
  TAtlasIdeDebugObjectSummary.Release;
end;

procedure ShowWhereAssigned(const AFileName: string; ALine, ACharacter: Integer; const AName: string);
begin
  TAtlasIdeResults.ShowDataFlow(TAtlasDataFlowDirection.Sources, AFileName, ALine, ACharacter, AName);
end;

procedure EvaluateExpression(const AExpression: string);
begin
  TAtlasIdeDebugEvaluate.ShowWindow(AExpression);
end;

/// <summary>Zugriffsverletzung erklären (#865): Knöpfe der Leiste über den Datenfluss (#690) und das Fenster
/// „Auswerten“ (#784).</summary>
procedure StartDebugAccessViolation;
begin
  TAtlasIdeDebugAccessViolation.Start(
    function: TLspSession
    begin
      Result := Session;
    end, TAtlasIdeHost.Messages());
  TAtlasIdeDebugAccessViolation.SetWhereAssigned(ShowWhereAssigned);
  TAtlasIdeDebugAccessViolation.SetEvaluate(EvaluateExpression);
end;

/// <summary>Speicherverlauf (#858): misst ohne Server.</summary>
procedure StartDebugMemoryTimeline;
begin
  TAtlasIdeDebugMemoryTimeline.Start(TAtlasIdeHost.Messages());
end;

/// <summary>Start von „Warum bin ich hier?“ mit Serverbefehlen im Hintergrund über Base und den Scope AScope; die
/// Antwort kommt nur, solange das Modul angemeldet ist.</summary>
function WhyHereStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugWhyHere.Start(
        function: TLspSession
        begin
          Result := Session;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
    end;
end;

/// <summary>Start der zerlegten Bedingung (#3927) mit Serverbefehlen im Hintergrund über Base und den Scope AScope; die
/// Antwort kommt nur, solange das Modul angemeldet ist. In ihren Zeilen hält sich die Vorhersage (#2169) zurück.
/// </summary>
function ConditionBreakdownStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugConditionBreakdown.Start(
        function: TLspSession
        begin
          Result := Session;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
      TAtlasIdeDebugWhyHere.OnCovered :=
        function(const AFileName: string; ALine: Integer): Boolean
        begin
          Result := TAtlasIdeDebugConditionBreakdown.Covers(AFileName, ALine);
        end;
    end;
end;

procedure ReleaseConditionBreakdown;
begin
  TAtlasIdeDebugWhyHere.OnCovered := nil;
  TAtlasIdeDebugConditionBreakdown.Release;
end;

/// <summary>Start des Fensters „Variablen“ (#853) mit Serverbefehlen im Hintergrund über Base und den Scope
/// AScope; die Antwort kommt nur, solange das Modul angemeldet ist.</summary>
function VariablesStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugVariables.Start(
        function: TLspSession
        begin
          Result := Session;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
    end;
end;

/// <summary>Angeheftete Werte (#526): „Anheften“ im Debug-Hover.</summary>
procedure StartDebugPins;
begin
  TAtlasIdeDebugPins.Start(TAtlasIdeHost.Messages());
end;

procedure ReleaseDebugPins;
begin
  TAtlasIdeDebugPins.Release;
end;

/// <summary>Nach dem Ändern eines Werts (#868): Werte im Editor, angeheftete Werte und das Fenster „Variablen“ im
/// selben Halt neu auswerten.</summary>
procedure ValuesChanged;
begin
  ReevaluateInlineValues;
  TAtlasIdeDebugPins.Reevaluate;
  // Fenster „Variablen“ (#853): F2 dort ändert über denselben Weg.
  TAtlasIdeDebugVariables.Reevaluate;
  TAtlasIdeDebugConditionBreakdown.Reevaluate;
end;

/// <summary>Start von „Werte ändern“ (#868) mit Serverbefehlen über Base und den Scope AScope.</summary>
function EditValueStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugEditValue.Start(
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end, TAtlasIdeHost.Messages(), ValuesChanged);
        end;
end;

procedure ReleaseDebugEditValue;
begin
  TAtlasIdeDebugEditValue.Release;
end;

/// <summary>Start von „Debug-Hover aufklappen“ (#895): Zeilen und alter Wert über IAtlasDebugValueDetails,
/// Eigenschaften über Base und den Scope AScope.</summary>
function HoverTreeStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugHoverTree.Start(
        function(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunRequestAsync(AScope, TAtlasFeature.Debugger,
            TAtlasServerRequest.Create(AMethod, AParamsJson, cHoverTreeTimeoutMs,
            function: Boolean
            begin
              // Anfragen verfallen mit dem Teil.
              Result := not TAtlasIdeDebugHoverTree.Started;
            end), ADone);
        end);
            end;
end;

procedure ReleaseDebugHoverTree;
begin
  TAtlasIdeDebugHoverTree.Release;
end;

/// <summary>Objekte markieren (#839): Etiketten im Hover über IAtlasDebugValueDetails.</summary>
procedure StartDebugObjectMarks;
begin
  TAtlasIdeDebugObjectMarks.Start(TAtlasIdeHost.Messages());
  TAtlasIdeDebugInlineValues.OnMarked :=
    function(const AName, AText, AFileName: string; ALine: Integer): string
    begin
      Result := TAtlasIdeDebugObjectMarks.DecorateInline(AName, AText, AFileName, ALine);
    end;
  TAtlasIdeEvaluateDecoration.OnValueSuffix :=
    function(const AExpression, AValue, AFileName: string; ALine: Integer): string
    begin
      Result := TAtlasIdeDebugObjectMarks.Suffix(AExpression, AValue, AFileName, ALine);
    end;
end;

procedure ReleaseDebugObjectMarks;
begin
  TAtlasIdeDebugInlineValues.OnMarked := nil;
  TAtlasIdeEvaluateDecoration.OnValueSuffix := nil;
  TAtlasIdeDebugObjectMarks.Release;
end;

{ Teile }

/// <summary>Werte im Editor, „kein Zugriff“ und Zugriffsverletzung.</summary>
function EditorParts: TArray<IAtlasFeaturePart>;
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
        Result := TAtlasIdeDebugInlineValues.Started;
      end, StartDebugInlineValues, ReleaseDebugInlineValues),
    // Angeheftete Werte (#526): Aktion im Hover, Zuhörer und Zeichner; aus = nichts angemeldet.
    TAtlasFeaturePart.When('DebugPinnedValues',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugPinnedValues;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugPins.Started;
      end, StartDebugPins, ReleaseDebugPins),
    // „kein Zugriff auf Wert“ erklären (#840): Hover und Werte im Editor.
    TAtlasFeaturePart.When('DebugUnavailable',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugExplainUnavailable;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugUnavailable.Started;
      end, StartDebugUnavailable, ReleaseDebugUnavailable),
    // Zugriffsverletzung erklären (#865): Zuhörer des Exception-Verlaufs und Zeichner.
    TAtlasFeaturePart.When('DebugAccessViolation',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugExplainAccessViolation;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugAccessViolation.Started;
      end, StartDebugAccessViolation, TAtlasIdeDebugAccessViolation.Release)]
end;

/// <summary>Vervollständigung in Debugger-Dialogen und Fenster „Auswerten“.</summary>
function DialogParts: TArray<IAtlasFeaturePart>;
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
        Result := TAtlasIdeDebugDialogCompletion.Started;
      end, StartDebugDialogCompletion, TAtlasIdeDebugDialogCompletion.Release),
    // Fenster „Auswerten“ (#784): aus = kein Fenster, kein Zuhörer, Strg+F7 bleibt bei der IDE.
    TAtlasFeaturePart.When('DebugEvaluate',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugEvaluateWindow;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugEvaluate.Started;
      end, StartDebugEvaluate, ReleaseDebugEvaluate)]
end;

/// <summary>„Warum bin ich hier?“ (#1878) und Bedingungen vorausschauen (#2169): Zuhörer der Debug-Sitzung,
/// Zeichner und Mausklick; beide aus = nichts angemeldet.</summary>
function WhyHerePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugWhyHere',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and (TAtlasDebuggerSettings.Current.DebugWhyHere or
        TAtlasDebuggerSettings.Current.DebugPredictConditions);
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugWhyHere.Started;
    end, WhyHereStarter(AScope), TAtlasIdeDebugWhyHere.Release);
end;

/// <summary>Bedingung am Halt zerlegen (#3927): Zuhörer der Debug-Sitzung, Zeichenereignisse und Fenster; aus = nichts
/// angemeldet.</summary>
function ConditionBreakdownPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugConditionBreakdown',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugConditionBreakdown;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugConditionBreakdown.Started;
    end, ConditionBreakdownStarter(AScope), ReleaseConditionBreakdown);
end;

/// <summary>Laufzeit zwischen Haltepunkten (#579): Zuhörer der Debug-Sitzung, Zeichner und Mausklick; aus = nichts
/// angemeldet.</summary>
function ElapsedPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugShowElapsed',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugShowElapsed;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugElapsed.Started;
    end, TAtlasIdeDebugElapsed.Start, TAtlasIdeDebugElapsed.Release);
end;

/// <summary>Start der Rückgabewerte (#844) mit Serverbefehlen im Hintergrund über Base und den Scope AScope; die
/// Antwort kommt nur, solange das Modul angemeldet ist.</summary>
function ReturnValuesStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugReturnValues.Start(
        function: TLspSession
        begin
          Result := Session;
        end,
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end);
    end;
end;

/// <summary>Rückgabewerte (#844, experimentell): Zuhörer, Haltfilter, Schritt-Haken, Zeichner; aus = nichts
/// angemeldet, keine Haltepunkte.</summary>
function ReturnValuesPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugReturnValues',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugReturnValues;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugReturnValues.Started;
    end, ReturnValuesStarter(AScope), TAtlasIdeDebugReturnValues.Release);
end;

/// <summary>Fenster „Variablen“ (#853): Zuhörer der Debug-Sitzung und Fenster; aus = nichts angemeldet, kein
/// Fenster.</summary>
function VariablesPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugVariablesWindow',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugVariablesWindow;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugVariables.Started;
    end, VariablesStarter(AScope), TAtlasIdeDebugVariables.Release);
end;

/// <summary>Werte ändern (#868): Aktionen im Hover, F2 und Markierung am Zeilenende; aus = nichts angemeldet,
/// Werte sind nur lesbar.</summary>
function EditValuePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugEditValues',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugEditValues;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugEditValue.Started;
    end, EditValueStarter(AScope), ReleaseDebugEditValue);
end;

/// <summary>Debug-Hover aufklappen und Änderungen markieren (#895): Haken des Tooltips und Zuhörer der Sitzung;
/// beide Schalter aus = nichts angemeldet, der Hover zeigt den Wert wie bisher.</summary>
function HoverTreePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugHoverTree',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and (TAtlasDebuggerSettings.Current.DebugHoverExpand or
        TAtlasDebuggerSettings.Current.DebugHoverChanges);
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugHoverTree.Started;
    end, HoverTreeStarter(AScope), ReleaseDebugHoverTree);
end;

/// <summary>Objekte markieren (#839): Zuhörer der Debug-Sitzung, Fenster und Etiketten im Hover; aus = nichts
/// angemeldet, kein Menüpunkt.</summary>
function ObjectMarksPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugObjectMarks',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugObjectMarks;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeDebugObjectMarks.Started;
    end, StartDebugObjectMarks, ReleaseDebugObjectMarks);
end;

function DebugValueParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := EditorParts + DialogParts + [WhyHerePart(AScope), ConditionBreakdownPart(AScope), ElapsedPart,
    ReturnValuesPart(AScope), EditValuePart(AScope), HoverTreePart(AScope), VariablesPart(AScope), ObjectMarksPart];
end;

function EditValueVisible: Boolean;
begin
  Result := TAtlasIdeDebugEditValue.Started;
end;

function EditValueKey: Integer;
begin
  Result := cEditValueKey;
end;

function ObjectMarksVisible: Boolean;
begin
  Result := TAtlasIdeDebugObjectMarks.Started;
end;

/// <summary>Befehle „Objekt markieren …“ und Fenster „Markierte Objekte“ (#839).</summary>
function ObjectMarkCommands: TArray<TAtlasModuleCommand>;
var
  mMark, mWindow: TAtlasModuleCommand;
begin
  mMark := Default(TAtlasModuleCommand);
  mMark.Id := 'Atlas.DebugMarkObject';
  mMark.Caption := TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.MarkObjectCommand);
  mMark.Run := TAtlasIdeDebugObjectMarks.MarkAtCursor;
  mMark.Visible := ObjectMarksVisible;
  mWindow := Default(TAtlasModuleCommand);
  mWindow.Id := 'Atlas.DebugObjectMarks';
  mWindow.Caption := TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.ObjectMarksCommand);
  mWindow.Run := TAtlasIdeDebugObjectMarks.ShowWindow;
  mWindow.Visible := ObjectMarksVisible;
  Result := [mMark, mWindow];
end;

function ValueCommands: TArray<TAtlasModuleCommand>;
var
  mEdit, mUndo: TAtlasModuleCommand;
begin
  mEdit := Default(TAtlasModuleCommand);
  mEdit.Id := 'Atlas.DebugEditValue';
  mEdit.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EditValueCommand);
  mEdit.Run := TAtlasIdeDebugEditValue.EditAtCursor;
  mEdit.Visible := EditValueVisible;
  mEdit.Key := EditValueKey;
  mUndo := Default(TAtlasModuleCommand);
  mUndo.Id := 'Atlas.DebugUndoValue';
  mUndo.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EditValueUndoCommand);
  mUndo.Run := TAtlasIdeDebugEditValue.UndoAtCursor;
  mUndo.Visible := EditValueVisible;
  Result := [mEdit, mUndo] + ObjectMarkCommands;
end;

/// <summary>Ist das Programm angehalten?</summary>
function WhileStopped(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.Debugging and (TAtlasIdeDebugValues.StoppedThread <> nil);
end;

function ValueMenuEntries: TArray<TAtlasMenuEntry>;
var
  mEntry: TAtlasMenuEntry;
  mId: string;
begin
  Result := nil;
  for mId in TArray<string>.Create('Atlas.DebugEditValue', 'Atlas.DebugUndoValue', 'Atlas.DebugMarkObject') do
  begin
    mEntry := Default(TAtlasMenuEntry);
    mEntry.CommandId := mId;
    mEntry.Place := TAtlasMenuPlace.EditorContext;
    mEntry.Section := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEditorMenuGroup);
    mEntry.Group := 'debug';
    mEntry.When := WhileStopped;
    Result := Result + [mEntry];
  end;
end;

/// <summary>F2 unter der Sicherung des Debuggers (#493); nach einem Fehler geht die Taste an die IDE.</summary>
function TryEditValue: Boolean;
var
  mDone: Boolean;
begin
  mDone := False;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      mDone := TAtlasIdeDebugEditValue.TryEditAtCursor;
    end);
  Result := mDone;
end;

function ValueKeys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  if not TAtlasDebuggerSettings.Current.DebugEditValues then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.DebugEditValue';
  mKey.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EditValueCommand);
  mKey.Key := cEditValueKey;
  mKey.Attempt :=
    function: Boolean
    begin
      Result := TryEditValue;
    end;
  Result := [mKey];
end;

function DebugMemoryParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    TAtlasFeaturePart.When('DebugMemoryTimeline',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugMemoryTimeline;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugMemoryTimeline.Started;
      end, StartDebugMemoryTimeline, TAtlasIdeDebugMemoryTimeline.Release)];
end;

procedure ShowDebugMemory;
begin
  TAtlasIdeDebugMemoryTimeline.ShowWindow;
end;

function DebugMemoryCommandText: string;
begin
  Result := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryCommand);
end;

function DebugMemoryVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugMemoryTimeline;
end;

procedure ApplyValueSettings;
begin
  // debug.explainUnavailable (#840): Ergänzungen der Fehlertexte neu lesen.
  TAtlasIdeDebugUnavailable.ApplySettings;
  // debug.completionInDialogs (#538): ausgeschaltet das Feld loslassen.
  TAtlasIdeDebugDialogCompletion.ApplySettings;
  // debug.evaluateWindow.replaceCtrlF7 (#784): Strg+F7 an- bzw. abhängen.
  TAtlasIdeDebugEvaluate.ApplySettings;
  // debug.memoryTimeline.intervalMs (#858); aus: Fenster zu.
  TAtlasIdeDebugMemoryTimeline.ApplySettings;
  // debug.variablesWindow (#853): ausgeschaltet verschwindet das Fenster.
  TAtlasIdeDebugVariables.ApplySettings;
end;

procedure ValueThemeChanged;
begin
  TAtlasIdeDebugObjectMarks.ThemeChanged;
  TAtlasIdeDebugEvaluate.ThemeChanged;
  TAtlasIdeDebugVariables.ThemeChanged;
  TAtlasIdeDebugMemoryTimeline.ThemeChanged;
end;

procedure ShowVariablesWindow;
begin
  TAtlasIdeDebugVariables.ShowWindow;
end;

function VariablesWindowVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugVariablesWindow;
end;

end.
