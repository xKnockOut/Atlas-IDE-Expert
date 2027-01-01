/// <summary>Abschnitt „Debuggen“ des Moduls Debugger im Optionsdialog (#1456).</summary>
/// <remarks>
/// Modulschalter, Werte im Hover, Visualisierer (#835), eigene Wertdarstellungen (#854), gezielt hineinspringen
/// (#836), Schrittfilter (#850), nächstes Ereignis (#856), Datenzugriff (#870), Erklärungen (#840, #865), Auswerten
/// (#784), Exceptions (#517, #783), eigener Code (#578) und Werte im Editor (#508). Felder, die mehrere Werte in einer
/// Einstellung sammeln (Arten), liest und schreibt der Abschnitt selbst; Listen in Textfeldern bindet die Seite und
/// der Abschnitt bringt sie beim Speichern in die einheitliche Form.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.SettingsSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Text.StepFilter,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Debugger.Debug.Contract.EventLog;

type
  TAtlasDebugSettingsSection = class(TAtlasOptionsSection)
  public const
    cAreaId = 'Debuggen';
  private
    FEventLog: IAtlasDebugEventLogLogic;
    FVisualizerKinds: array[TAtlasVisualizerKind] of TCheckBox;
    FVisualizerNameFields: TEdit;
    FStepFilterKinds: array[TStepFilterKind] of TCheckBox;
    FStepFilterPatterns: TEdit;
    FBreakOnNextEventExcluded: TEdit;
    FDataBreaksClasses: TEdit;
    FOwnCodeFolders: TEdit;
    /// <summary>Zeilen der Visualisierer und eigenen Wertdarstellungen (debug.visualizers*,
    /// debug.displayRules*).</summary>
    procedure BuildVisualizers;
    /// <summary>Zeilen zu Haltepunkten und Schritten: Prüfung, Regeln, Anker, Sätze, Schrittfilter, Gezielt
    /// hineinspringen u. a.</summary>
    procedure BuildStepping;
    /// <summary>Zeilen der übrigen Fenster und Hilfen: Auswerten, Aufrufstapel, Threads, Lecks, Warum hier u.
    /// a.</summary>
    procedure BuildMore;
    /// <summary>Zeilen der Logpunkte (debug.logpoints*, debug.logpointPrefix).</summary>
    procedure BuildLogpointRows;
    /// <summary>Zeilen zu Lauf und Neustart: Konsole, Startverbünde, Speicher, Profiler, Notiz, Erneut
    /// anhängen.</summary>
    procedure BuildRestartRows;
    /// <summary>Werte beim Halt: Fenster „Variablen“, Vorhersage, Werte ändern, Debug-Hover.</summary>
    procedure BuildStopValues;
    /// <summary>Zeilen der Exceptions: Leiste, Verlauf, Regeln und „Nur eigener Code“.</summary>
    procedure BuildExceptions;
    /// <summary>Datenmenge als Tabelle (#3024): Schalter, Zeilen je Seite, Cursor bewegen.</summary>
    procedure BuildDataSetTable;
  protected
    procedure BuildRows; override;
  public
    /// <summary>AEventLog bringt beim Speichern die Farben des Ereignisprotokolls in die einheitliche Form.</summary>
    constructor Create(const AEventLog: IAtlasDebugEventLogLogic); reintroduce;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Zum Testen: Haken einer Art.</summary>
    function VisualizerKindCheck(AKind: TAtlasVisualizerKind): TCheckBox;
    /// <summary>Zum Testen: Haken der Schrittfilter-Art AKind.</summary>
    function StepFilterKindCheck(AKind: TStepFilterKind): TCheckBox;
    /// <summary>Zum Testen: Feld der Namensfelder der Visualisierer.</summary>
    property VisualizerNameFieldsEdit: TEdit read FVisualizerNameFields;
    /// <summary>Zum Testen: Feld der Muster des Schrittfilters.</summary>
    property StepFilterPatternsEdit: TEdit read FStepFilterPatterns;
    /// <summary>Zum Testen: Feld der ausgenommenen Klassen von „Beim nächsten Ereignis anhalten“.</summary>
    property BreakOnNextEventExcludedEdit: TEdit read FBreakOnNextEventExcluded;
    /// <summary>Zum Testen: Feld der Klassen für „Anhalten bei Datenzugriff“.</summary>
    property DataBreaksClassesEdit: TEdit read FDataBreaksClasses;
    /// <summary>Zum Testen: Feld der Ordner mit eigenem Code.</summary>
    property OwnCodeFoldersEdit: TEdit read FOwnCodeFolders;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.EventBreakNames,
  Atlas.IDE.Debugger.Framework.SettingLists.DataBreakClasses,
  Atlas.Plugin.Settings.Values.Debug,
  Atlas.IDE.Debugger.Framework.SettingLists.Folders,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.DataSetTableTexts,
  Atlas.IDE.Debugger.Debug.Hosting.SettingsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatchTexts,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts,
  Atlas.IDE.Debugger.Debug.Hosting.NoteTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.OpenedFilesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts;

const
  cVisualizerTypesKey = 'debug.visualizers.types';
  cVisualizerNameFieldsKey = 'debug.visualizers.nameFields';
  cStepFilterKindsKey = 'debug.stepFilters.kinds';
  cStepFilterPatternsKey = 'debug.stepFilters.patterns';
  cBreakExcludedKey = 'debug.breakOnNextEvent.excluded';
  cDataBreaksClassesKey = 'debug.dataBreaks.classes';
  cOwnCodeFoldersKey = 'debug.ownCodeFolders';
  cEventLogColorsKey = 'debug.eventLogColors';

{ TAtlasDebugSettingsSection }

constructor TAtlasDebugSettingsSection.Create(const AEventLog: IAtlasDebugEventLogLogic);
begin
  inherited Create;
  FEventLog := AEventLog;
end;

procedure TAtlasDebugSettingsSection.BuildRows;
begin
  ModuleSwitch('debug.enabled');
  // Variablenwerte im Hover beim Debuggen (#891).
  Switch('debug.hoverValues', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugHoverValues));
  BuildVisualizers;
  BuildStepping;
  BuildMore;
  BuildRestartRows;
end;

function TAtlasDebugSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasDebugSettingsSection.Load(const AValues: IAtlasSettingsValues);
var
  mVisualizerKind: TAtlasVisualizerKind;
  mStepFilterKind: TStepFilterKind;
  mVisualizerKinds: TAtlasVisualizerKinds;
  mStepFilterKinds: TStepFilterKinds;
begin
  if Closed then
  begin
    Exit;
  end;
  mVisualizerKinds := TAtlasVisualizerSettings.ParseKinds(AValues.ReadString(cVisualizerTypesKey));
  for mVisualizerKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
  begin
    FVisualizerKinds[mVisualizerKind].Checked := mVisualizerKind in mVisualizerKinds;
  end;
  mStepFilterKinds := TStepFilterNames.ParseKinds(AValues.ReadString(cStepFilterKindsKey));
  for mStepFilterKind := Low(TStepFilterKind) to High(TStepFilterKind) do
  begin
    FStepFilterKinds[mStepFilterKind].Checked := mStepFilterKind in mStepFilterKinds;
  end;
end;

procedure TAtlasDebugSettingsSection.Save(const AValues: IAtlasSettingsValues);
var
  mVisualizerKind: TAtlasVisualizerKind;
  mStepFilterKind: TStepFilterKind;
  mVisualizerKinds: TAtlasVisualizerKinds;
  mStepFilterKinds: TStepFilterKinds;
begin
  if Closed then
  begin
    Exit;
  end;
  mVisualizerKinds := [];
  for mVisualizerKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
  begin
    if FVisualizerKinds[mVisualizerKind].Checked then
    begin
      Include(mVisualizerKinds, mVisualizerKind);
    end;
  end;
  AValues.WriteString(cVisualizerTypesKey, TAtlasVisualizerSettings.KindsText(mVisualizerKinds));
  mStepFilterKinds := [];
  for mStepFilterKind := Low(TStepFilterKind) to High(TStepFilterKind) do
  begin
    if FStepFilterKinds[mStepFilterKind].Checked then
    begin
      Include(mStepFilterKinds, mStepFilterKind);
    end;
  end;
  AValues.WriteString(cStepFilterKindsKey, TStepFilterNames.KindsText(mStepFilterKinds));
  // Die Seite hat die Textfelder gespeichert; hier nur die einheitliche Form.
  AValues.WriteString(cVisualizerNameFieldsKey,
    TAtlasVisualizerSettings.NormalizeNameFields(AValues.ReadString(cVisualizerNameFieldsKey)));
  AValues.WriteString(cStepFilterPatternsKey,
    TStepFilterNames.NormalizePatterns(AValues.ReadString(cStepFilterPatternsKey)));
  AValues.WriteString(cBreakExcludedKey,
    TAtlasEventBreakSettings.NormalizeExcluded(AValues.ReadString(cBreakExcludedKey)));
  AValues.WriteString(cDataBreaksClassesKey,
    TAtlasDataBreakSettings.NormalizeClasses(AValues.ReadString(cDataBreaksClassesKey)));
  AValues.WriteString(cOwnCodeFoldersKey, TAtlasFolderList.Text(AValues.ReadString(cOwnCodeFoldersKey)));
  AValues.WriteString(cEventLogColorsKey, FEventLog.EventColorsNormalize(AValues.ReadString(cEventLogColorsKey)));
end;

procedure TAtlasDebugSettingsSection.Close;
var
  mVisualizerKind: TAtlasVisualizerKind;
  mStepFilterKind: TStepFilterKind;
begin
  // Die Elemente gehören der Seite: nur die Verweise lösen.
  for mVisualizerKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
  begin
    FVisualizerKinds[mVisualizerKind] := nil;
  end;
  for mStepFilterKind := Low(TStepFilterKind) to High(TStepFilterKind) do
  begin
    FStepFilterKinds[mStepFilterKind] := nil;
  end;
  FVisualizerNameFields := nil;
  FStepFilterPatterns := nil;
  FBreakOnNextEventExcluded := nil;
  FDataBreaksClasses := nil;
  FOwnCodeFolders := nil;
  FEventLog := nil;
  inherited Close;
end;

procedure TAtlasDebugSettingsSection.BuildVisualizers;
const
  cKinds: array[TAtlasVisualizerKind] of TAtlasValuesTextId = (TAtlasValuesTextId.DebugVisualizerKindLists,
    TAtlasValuesTextId.DebugVisualizerKindDictionaries, TAtlasValuesTextId.DebugVisualizerKindDataSets,
    TAtlasValuesTextId.DebugVisualizerKindBytes, TAtlasValuesTextId.DebugVisualizerKindJson,
    TAtlasValuesTextId.DebugVisualizerKindColors, TAtlasValuesTextId.DebugVisualizerKindGuid,
    TAtlasValuesTextId.DebugVisualizerKindGeometry, TAtlasValuesTextId.DebugVisualizerKindGraphics);
var
  mKind: TAtlasVisualizerKind;
  mEvaluation: TAtlasVisualizerEvaluation;
  mValues: TArray<string>;
begin
  // Visualisierer für häufige Typen (#835): Hauptschalter, Arten, Namensfelder, Grenzen, Auswertung.
  Switch('debug.visualizers', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugVisualizers));
  for mKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
  begin
    FVisualizerKinds[mKind] := OwnCheck(TAtlasValuesStrings.Text(cKinds[mKind]), [cVisualizerTypesKey]);
  end;
  FVisualizerNameFields := Line(cVisualizerNameFieldsKey,
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugVisualizerNameFields));
  Number('debug.visualizers.maxLength',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugVisualizerMaxLength));
  Number('debug.visualizers.timeoutMs',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugVisualizerTimeout));
  Number('debug.visualizers.maxImagePixels',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugVisualizerMaxImagePixels));
  mValues := nil;
  for mEvaluation := Low(TAtlasVisualizerEvaluation) to High(TAtlasVisualizerEvaluation) do
  begin
    mValues := mValues + [TAtlasVisualizerSettings.cEvaluationNames[mEvaluation]];
  end;
  Choice('debug.visualizers.evaluation',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugVisualizerEvaluation),
    [TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugVisualizerEvaluationFields),
    TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugVisualizerEvaluationProperties),
    TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugVisualizerEvaluationCalls)], mValues);
  // Eigene Wertdarstellungen (#854): Schalter und Aufrufe in Vorlagen.
  Switch('debug.displayRules', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugDisplayRules));
  Switch('debug.displayRules.allowCalls',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugDisplayRulesAllowCalls));
end;

procedure TAtlasDebugSettingsSection.BuildStepping;
const
  cKinds: array[TStepFilterKind] of TAtlasSteppingTextId = (TAtlasSteppingTextId.StepFilterKindGetters,
    TAtlasSteppingTextId.StepFilterKindSetters, TAtlasSteppingTextId.StepFilterKindTrivial,
    TAtlasSteppingTextId.StepFilterKindOperators, TAtlasSteppingTextId.StepFilterKindEmptyConstructors);
var
  mKind: TStepFilterKind;
begin
  // Gezielt hineinspringen (#836) und Schrittfilter beim Hineinspringen (#850): Schalter, Arten, Muster.
  Switch('debug.stepIntoTarget',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugStepIntoTarget));
  Switch('debug.stepFilters', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugStepFilters));
  for mKind := Low(TStepFilterKind) to High(TStepFilterKind) do
  begin
    FStepFilterKinds[mKind] := OwnCheck(TAtlasSteppingStrings.Text(cKinds[mKind]), [cStepFilterKindsKey]);
  end;
  FStepFilterPatterns := Line(cStepFilterPatternsKey,
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugStepFilterPatterns));
  Key('debug.stepIntoTarget.key', TAtlasStrings.Text(TAtlasTextId.StepIntoTargetCommand));
  // Beim nächsten Ereignis anhalten (#856): Schalter und ausgenommene Ereignisse.
  Switch('debug.breakOnNextEvent',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugBreakOnNextEvent));
  FBreakOnNextEventExcluded := Line(cBreakExcludedKey,
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugBreakOnNextEventExcluded));
  // Anhalten bei Datenzugriff (#870): Schalter und beobachtete Klassen.
  Switch('debug.dataBreaks', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugDataBreaks));
  FDataBreaksClasses := Line(cDataBreaksClassesKey,
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugDataBreaksClasses));
  // Haltepunkte, die nicht greifen werden (#577).
  Switch('debug.checkBreakpoints',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugCheckBreakpoints));
  // Haltepunkte auf Methoden nach Muster (#855).
  Switch('debug.methodBreakpoints',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugMethodBreakpoints));
  // Haltepunkt nur für ein Objekt (#857).
  Switch('debug.instanceBreakpoints',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugInstanceBreakpoints));
  // Anhalten, wenn sich ein Feld ändert (#584).
  Switch('debug.dataBreakpoints',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugDataBreakpoints));
  // Haltepunkt-Sätze (#586).
  Switch('debug.breakpointSetPerBranch',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugBreakpointSetPerBranch));
  // Bis hier ausführen per Klick (#851).
  Switch('debug.runToClick', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugRunToClick));
  // Ausführungspfeil ziehen (#871, experimentell).
  Switch('debug.dragNextStatement',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugDragNextStatement));
  // Haltepunktfenster mit Suche, Etiketten und Trefferzahlen (#863).
  Switch('debug.breakpointsWindow',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugBreakpointsWindow));
  // Haltepunkte wandern mit dem Code (#841).
  Switch('debug.breakpointAnchors',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugBreakpointAnchors));
  // Abhängige Haltepunkte und Trefferbedingungen (#864).
  Switch('debug.breakpointRules',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugBreakpointRules));
end;

procedure TAtlasDebugSettingsSection.BuildDataSetTable;
begin
  Switch('debug.evaluateWindow.dataSetTable',
    TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.SettingsDataSetTable));
  Number('debug.evaluateWindow.dataSetTable.pageSize',
    TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.SettingsPageSize));
  Choice('debug.evaluateWindow.dataSetTable.moveCursor',
    TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.SettingsMoveCursor),
    TArray<string>.Create(TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.MoveCursorNever),
    TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.MoveCursorAsk),
    TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.MoveCursorAlways)),
    TArray<string>.Create(cDataSetTableMoveCursorValues[0], cDataSetTableMoveCursorValues[1],
    cDataSetTableMoveCursorValues[2]));
end;

procedure TAtlasDebugSettingsSection.BuildMore;
begin
  // „kein Zugriff auf Wert“ erklären (#840), Vervollständigung in Debugger-Dialogen (#538), Fenster „Auswerten“
  // (#784), Zugriffsverletzung erklären (#865).
  Switch('debug.explainUnavailable',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExplainUnavailable));
  Switch('debug.completionInDialogs',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugCompletionInDialogs));
  Switch('debug.evaluateWindow',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEvaluateWindow));
  Switch('debug.evaluateWindow.replaceCtrlF7',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEvaluateReplaceCtrlF7));
  Switch('debug.evaluateWindow.qualifyWith',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEvaluateQualifyWith));
  BuildDataSetTable;
  Switch('debug.explainAccessViolation',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExplainAccessViolation));
  Switch('debug.explainAccessViolation.allowCalls',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExplainAccessViolationAllowCalls));
  // Modul der Fehleradresse (#1820).
  Switch('debug.moduleOfAddress',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugModuleOfAddress));
  // Was wartet worauf? (#587).
  Switch('debug.deadlocks', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugDeadlocks));
  // Leckbericht am Programmende (#1875).
  Switch('debug.leakReport', TAtlasLeaksStrings.Text(TAtlasLeaksTextId.SettingsDebugLeakReport));
  Switch('debug.leakReport.compare', TAtlasLeaksStrings.Text(TAtlasLeaksTextId.SettingsDebugLeakReportCompare));
  Switch('debug.leakReport.window', TAtlasLeaksStrings.Text(TAtlasLeaksTextId.SettingsDebugLeakReportWindow));
  // Parallele Aufrufstapel (#837).
  Switch('debug.parallelStacks',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugParallelStacks));
  // Fenster „Aufrufstapel“ (#843).
  Switch('debug.callStackWindow',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugCallStackWindow));
  Switch('debug.callStackWindow.evaluateParams',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugCallStackWindowEvaluateParams));
  // Threads im Quelltext (#852).
  Switch('debug.threadsInSource',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugThreadsInSource));
  // Threads einfrieren (#852, experimentell).
  Switch('debug.threadFreeze', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugThreadFreeze));
  // Herkunft eingereihter Methoden (#859, experimentell).
  Switch('debug.asyncOrigin', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugAsyncOrigin));
  Number('debug.asyncOrigin.maxPerSite',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugAsyncOriginMaxPerSite));
  Line('debug.parallelStacks.waitRoutines',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugParallelStacksWaitRoutines));
  Number('debug.parallelStacks.maxThreads',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugParallelStacksMaxThreads));

  BuildExceptions;
  // Werte im Editor (#508).
  Switch('debug.inlineValues', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugInlineValues));
  Number('debug.inlineValuesPerLine',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugInlineValuesPerLine));
  // „Warum bin ich hier?“ (#1878).
  Switch('debug.whyHere', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugWhyHere));
  Number('debug.whyHere.depth', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugWhyHereDepth));
  // Laufzeit zwischen Haltepunkten (#579).
  Switch('debug.showElapsed', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugShowElapsed));
  BuildStopValues;
  // Ereignisprotokoll (#580).
  Switch('debug.eventLog', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEventLog));
  Line(cEventLogColorsKey, TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEventLogColors));
  // Spalte „Stelle“ (#4002).
  Switch('debug.eventLog.findOutputSite',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEventLogSite));
  Line('debug.eventLog.outputRoutines',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEventLogRoutines));
  BuildLogpointRows;
  Switch('debug.noSourcePage', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugNoSourcePage));
  Line('debug.noSourcePage.ignoredUnits',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugNoSourceIgnored));
end;

procedure TAtlasDebugSettingsSection.BuildLogpointRows;
begin
  // Logpunkte (#583) und Logpunkt-Verlauf (#2552).
  Switch('debug.logpoints', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugLogpoints));
  Line('debug.logpointPrefix', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugLogpointPrefix));
  Switch('debug.logpoints.recordValues', TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.SettingsRecordValues));
  Number('debug.logpoints.recordLimit', TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.SettingsRecordLimit));
end;

procedure TAtlasDebugSettingsSection.BuildRestartRows;
begin
  // Neu starten, erneut anhängen (#2171), Startverbünde (#867), Speicherverlauf (#858), Profiler (#2057),
  // Debug-Zustand festhalten (#582).
  Switch('debug.restart', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugRestart));
  Switch('debug.restart.reenableBreakpoints',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugRestartReenable));
  // Erneut anhängen (#2171).
  Switch('debug.reattach', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugReattach));
  Key('debug.reattach.key', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugReattachKey));
  Number('debug.reattach.waitIntervalMs',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugReattachWait));
  // Startverbünde (#867).
  Switch('debug.launchGroups', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugLaunchGroups));
  // Konsolenausgabe andocken (#581).
  Switch('debug.captureConsole', TAtlasConsoleStrings.Text(TAtlasConsoleTextId.SettingsCaptureConsole));
  Switch('debug.pinnedValues', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugPinnedValues));
  // Speicherverlauf (#858).
  Switch('debug.memoryTimeline', TAtlasMemoryStrings.Text(TAtlasMemoryTextId.SettingsDebugMemoryTimeline));
  Number('debug.memoryTimeline.intervalMs',
    TAtlasMemoryStrings.Text(TAtlasMemoryTextId.SettingsDebugMemoryTimelineInterval));
  // Profiler (#2057, experimentell).
  Switch('debug.profiler', TAtlasProfileStrings.Text(TAtlasProfileTextId.SettingsDebugProfiler));
  Number('debug.profiler.intervalMs', TAtlasProfileStrings.Text(TAtlasProfileTextId.SettingsDebugProfilerInterval));
  Switch('debug.memoryTimeline.objectCount',
    TAtlasMemoryStrings.Text(TAtlasMemoryTextId.SettingsDebugMemoryTimelineObjectCount));
  // Debug-Zustand festhalten (#582).
  Switch('debug.note', TAtlasNoteStrings.Text(TAtlasNoteTextId.SettingsNote));
  Switch('debug.note.saveFile', TAtlasNoteStrings.Text(TAtlasNoteTextId.SettingsNoteSaveFile));
  // Vom Debugger geöffnete Dateien schließen (#842).
  Choice('debug.closeOpenedFiles', TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.SettingsCloseOpenedFiles),
    [TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.SettingsCloseOff),
    TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.SettingsCloseAsk),
    TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.SettingsCloseAuto)],
    TArray<string>.Create(cCloseOpenedFilesModes[0], cCloseOpenedFilesModes[1], cCloseOpenedFilesModes[2]));
  Switch('debug.previewTab', TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.SettingsPreviewTab));
end;

procedure TAtlasDebugSettingsSection.BuildExceptions;
begin
  // Exception-Verlauf (#517), nur eigener Code (#578), Exception-Leiste (#783), Meldungstext (#2549), Regeln nach Ort
  // (#838).
  Switch('debug.exceptionHistory',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExceptionHistory));
  Switch('debug.justMyCode', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugJustMyCode));
  FOwnCodeFolders := Line(cOwnCodeFoldersKey,
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugOwnCodeFolders));
  Switch('debug.exceptionBanner',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExceptionBanner));
  Switch('debug.exceptionBanner.ignoreAtLocation',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExceptionBannerIgnoreAtLocation));
  Switch('debug.exceptionMessageRules',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExceptionMessageRules));
  Switch('debug.exceptionRules',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugExceptionRules));
end;

procedure TAtlasDebugSettingsSection.BuildStopValues;
begin
  // Rückgabewerte (#844, experimentell).
  Switch('debug.returnValues', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugReturnValues));
  // Fenster „Variablen“ (#853).
  Switch('debug.variablesWindow', TAtlasVariablesStrings.Text(TAtlasVariablesTextId.SettingsDebugVariablesWindow));
  Number('debug.variablesWindow.searchDepth',
    TAtlasVariablesStrings.Text(TAtlasVariablesTextId.SettingsDebugVariablesSearchDepth));
  Number('debug.variablesWindow.searchLimit',
    TAtlasVariablesStrings.Text(TAtlasVariablesTextId.SettingsDebugVariablesSearchLimit));
  Switch('debug.variablesWindow.scopedWatches',
    TAtlasVariablesStrings.Text(TAtlasVariablesTextId.SettingsDebugVariablesScopedWatches));
  // Objekte markieren (#839).
  Switch('debug.objectMarks', TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.SettingsDebugObjectMarks));
  // Parallel auswerten (#866).
  Switch('debug.parallelWatch',
    TAtlasParallelWatchStrings.Text(TAtlasParallelWatchTextId.SettingsDebugParallelWatch));
  // Bedingungen vorausschauen (#2169).
  Switch('debug.predictConditions', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugPredict));
  Switch('debug.predictConditions.dimSkipped',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugPredictDim));
  Number('debug.predictConditions.lines',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugPredictLines));
  // Bedingung beim Halt zerlegen (#3927).
  Switch('debug.conditionBreakdown',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugConditionBreakdown));
  // Werte ändern (#868).
  Switch('debug.editValues', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugEditValues));
  // Debug-Hover aufklappen und Änderungen markieren (#895).
  Switch('debug.hoverExpand', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugHoverExpand));
  Number('debug.hoverMaxChildren',
    TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugHoverMaxChildren));
  Switch('debug.hoverChanges', TAtlasDebugSettingsStrings.Text(TAtlasDebugSettingsTextId.SettingsDebugHoverChanges));
end;

function TAtlasDebugSettingsSection.VisualizerKindCheck(AKind: TAtlasVisualizerKind): TCheckBox;
begin
  Result := FVisualizerKinds[AKind];
end;

function TAtlasDebugSettingsSection.StepFilterKindCheck(AKind: TStepFilterKind): TCheckBox;
begin
  Result := FStepFilterKinds[AKind];
end;

end.
