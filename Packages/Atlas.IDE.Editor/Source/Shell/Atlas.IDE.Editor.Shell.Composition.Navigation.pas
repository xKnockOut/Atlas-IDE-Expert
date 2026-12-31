/// <summary>Ergebnisfenster, Editorbefehle, Auswirkungsanalyse, Testunit-Lens und Aktionen als Teil der
/// Feature-Tabelle.</summary>
/// <remarks>
/// Ergebnisfenster (#400), Editorbefehle (#399) mit ihren Haken, Auswirkungsanalyse (#1120), Testunit-Lens (#189),
/// Aktionen, Beispiele aus dem Regelkatalog und Werte im Tooltip (#621, #145, #835, #909) und das Erzeugen-Menü
/// (#719). Gehört zum Teil „EditorTools“ (Composition.EditorTools); die Haken verbinden Features, die einander nicht
/// importieren. „Vergleichen“ unter einem fehlgeschlagenen Test (#1779) übernimmt das Modul Tests (IAtlasTestValues);
/// ohne Modul fehlt der Link.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Navigation;

interface

/// <summary>Ergebnisfenster, Editorbefehle, Auswirkungsanalyse, Tooltip und Erzeugen-Menü anmelden.</summary>
procedure InstallNavigation;
/// <summary>Erzeugen-Menü, Haken von Lens und Tooltip, Editorbefehle, Auswirkungsanalyse und Ergebnisfenster
/// abmelden (umgekehrt zu InstallNavigation).</summary>
procedure UninstallNavigation;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Explanation,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.ToolsApi.Editor.Snippets,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Results.Commands,
  Atlas.ToolsApi.Results.Impact,
  Atlas.IDE.Editor.Shell.Commands.Editor,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Lens,
  Atlas.IDE.Editor.Hover.Hosting.Editor,
  Atlas.ToolsApi.Generate.Commands,
  Atlas.IDE.Editor.Adapters.Workbench,
  Atlas.ToolsApi.Problems.Service,
  Atlas.IDE.Base.Core.Problems.RuleActions,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Befehl des Moduls Analyse (#1455): Abhängigkeiten der Unit im Editor (#554, #593).</summary>
  cUnitDependenciesCommandId = 'Atlas.UnitDependencies';
  /// <summary>Befehl des Moduls Analyse: Dialog „Unit aufteilen“ (#2154).</summary>
  cSplitUnitCommandId = 'Atlas.SplitUnit';
  cRelatedTag = 'related:';
  /// <summary>Regel-Aktionen im Tooltip (TAtlasEditorHoverActions.TipProblemAction).</summary>
  cConfigureTag = 'rule.configure';
  cSuppressLineTag = 'rule.suppressLine';
  cReportFalseAlarmTag = 'rule.reportFalseAlarm';
  /// <summary>„Erklären“ im Tooltip (#54): Dialog mit Erklärung, Ursache und Beispiel.</summary>
  cExplainTag = 'problem.explain';
  /// <summary>„Vergleichen“ im Tooltip (#1779): erwartet und erhalten des fehlgeschlagenen Tests.</summary>
  cCompareTag = 'test.compare';
  /// <summary>„Pfad zeigen“ im Tooltip (#2574): Weg zu einem Datenflussbefund im Editor.</summary>
  cShowPathTag = 'path.show';

procedure SwitchTestUnit;
begin
  TAtlasIdeEditorCommands.SwitchTestUnit;
end;

/// <summary>Unit-Zyklus (#896): Unit im Pfad springt an ihren uses-Eintrag.</summary>
procedure GoToRelated(const AProblem: TAtlasProblem; const ATag: string);
var
  mItem: Integer;
begin
  mItem := StrToIntDef(Copy(ATag, Length(cRelatedTag) + 1, MaxInt), -1);
  if (mItem >= 0) and (mItem <= High(AProblem.Related)) then
  begin
    TAtlasIdeNavigation.GoToLocation(TLspSession.UriToPath(AProblem.Related[mItem].Uri),
      AProblem.Related[mItem].Line, AProblem.Related[mItem].Character);
  end;
end;

/// <summary>„Vergleichen“ unter AProblem (#1779): fehlgeschlagener Test im oberen Editor mit Werten.</summary>
function HoverComparable(const AProblem: TAtlasProblem): Boolean;
var
  mValues: IAtlasTestValues;
begin
  // Vergleich des ersten laufenden Moduls (#1779); jedes Mal neu gefragt (Regel 3).
  Result := SameText(AProblem.Source, TAtlasProblemStore.cTestSource) and
    TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestValues, mValues) and
    mValues.HasValuesAt(AProblem.StartLine);
end;

procedure CompareTestValues(const AProblem: TAtlasProblem);
var
  mValues: IAtlasTestValues;
begin
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestValues, mValues) then
  begin
    mValues.CompareAt(AProblem.StartLine);
  end;
end;

/// <summary>Aktionen unter uses-Hinweisen (#621) und Regelbefunden (#909) im Tooltip: über die Code-Aktionen mit
/// Kennung; „Regel einstellen…“ und „Für diese Zeile unterdrücken“ übernimmt das Modul Prüfregeln (#1755),
/// „Graph zeigen“ zeigt die Unit-Beziehungen der Unit im Editor.</summary>
procedure ProblemAction(const AProblem: TAtlasProblem; const ATag: string);
begin
  if ATag = cConfigureTag then
  begin
    TAtlasRuleActions.Configure(AProblem.Code);
  end
  else if ATag = cExplainTag then
  begin
    TAtlasIdeProblems.Explain(AProblem);
  end
  else if ATag = cCompareTag then
  begin
    CompareTestValues(AProblem);
  end
  else if ATag = cShowPathTag then
  begin
    TAtlasIdeProblems.ShowPath(AProblem);
  end
  else if ATag = cSuppressLineTag then
  begin
    // Der Befund steht im oberen Editor: ohne Datei, kein Sprung.
    TAtlasRuleActions.Suppress(TAtlasRuleActions.Place('', AProblem));
  end
  else if ATag = cReportFalseAlarmTag then
  begin
    // Der Befund steht im oberen Editor: ohne Datei, das Modul nimmt die des oberen Editors.
    TAtlasRuleActions.ReportFalseAlarm(TAtlasRuleActions.Place('', AProblem));
  end
  else if StartsStr(cRelatedTag, ATag) then
  begin
    GoToRelated(AProblem, ATag);
  end
  else if ATag = 'cycle.showGraph' then
  begin
    TAtlasIdeHost.ExecuteCommand(cUnitDependenciesCommandId);
  end
  else
  begin
    TAtlasIdeEditorCommands.ApplyTagged(TLspRange.Create(AProblem.StartLine, AProblem.StartCharacter,
      AProblem.EndLine, AProblem.EndCharacter), ATag);
  end;
end;

/// <summary>Erklärung im Tooltip (#54): Eintrag aus dem Katalog des Servers.</summary>
function HoverExplanation(const AProblem: TAtlasProblem): TAtlasHoverExplanation;
var
  mExplanation: TAtlasRuleExplanation;
begin
  Result := Default(TAtlasHoverExplanation);
  if TAtlasRuleExplanation.Find(TAtlasIdeProblems.Catalog, TAtlasRuleExplanation.Key(AProblem), mExplanation) then
  begin
    Result.Known := True;
    Result.Cause := mExplanation.Cause;
    Result.DocWiki := mExplanation.DocWiki;
  end;
end;

/// <summary>„Beispiel zeigen“ im Tooltip (#145): Katalogtext aus demselben Katalog wie „Regel erklären“; ohne
/// Eintrag oder Server mit Id = ''.</summary>
procedure RuleExample(const ARule: string; const ADone: TAtlasRuleExplanationEvent);
var
  mRule: string;
  mDone: TAtlasRuleExplanationEvent;
begin
  mRule := ARule;
  mDone := ADone;
  TAtlasIdeProblems.WithCatalog(
    procedure(ACatalog: TJSONValue)
    var
      mExplanation: TAtlasRuleExplanation;
    begin
      // Find setzt ohne Eintrag den leeren Text.
      TAtlasRuleExplanation.Find(ACatalog, mRule, mExplanation);
      mDone(mExplanation);
    end);
end;

/// <summary>Werte im Tooltip (#835, #854): Beiträge der Module (IAtlasHoverValueSource, z. B. Darstellungen und
/// Visualisierer des Debuggers); '' ohne. Der Tooltip kennt die Module nicht (#1455).</summary>
function HoverValue(const AExpression: string; const ATypeChain: TArray<string>; const AText: string): string;
begin
  Result := TAtlasModuleContributions.HoverValue(AtlasModuleRegistry, AExpression, ATypeChain, AText);
end;

/// <summary>Nächster/vorheriger Befund (#509): alle Befunde der Datei aus dem Problemspeicher.</summary>
function ProblemsOf(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := TAtlasEditorProblems.ForFile(AFileName);
end;

procedure UnitRelations;
begin
  TAtlasIdeHost.ExecuteCommand(cUnitDependenciesCommandId);
end;

/// <summary>Dialog „Unit aufteilen“ des Moduls Analyse (#2154) über seine Befehls-Id.</summary>
procedure SplitUnit;
begin
  TAtlasIdeHost.ExecuteCommand(cSplitUnitCommandId);
end;

/// <summary>Tests einer Datei über den Testläufer des Moduls Tests (#69, #1455); ohne Modul ein Hinweis.</summary>
procedure RunTestsOfModule(const AFileName: string; const ATests: TArray<string>);
var
  mItem: IInterface;
  mRunner: IAtlasTestRunner;
begin
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestRunner) do
  begin
    if Supports(mItem, IAtlasTestRunner, mRunner) then
    begin
      mRunner.RunTests(AFileName, ATests);
      Exit;
    end;
  end;
  TAtlasIdeHost.Warning(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
end;

/// <summary>///-Gerüst (#88): Tab springt durch die Beschreibungen, wie bei Code-Vorlagen.</summary>
procedure Placeholders(const AView: IOTAEditView; const ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
var
  mEditing: IAtlasSnippetEditing;
begin
  mEditing := TAtlasCodeInsightSources.SnippetEditing;
  if (mEditing <> nil) and (AView <> nil) and (AView.Buffer <> nil) then
  begin
    mEditing.StartPlaceholders(AView.Buffer.FileName, ABefore, AOffset, AExpansion);
  end;
end;

/// <summary>Haken der Editorbefehle zu Problemspeicher, Modulen und Vervollständigung.</summary>
procedure InstallEditorCommandHooks;
begin
  TAtlasIdeEditorCommands.OnProblemsOf := ProblemsOf;
  // „Graph zeigen“ als Code-Aktion an einem Unit-Zyklus (#896, atlas.showUnitRelations).
  TAtlasIdeEditorCommands.OnUnitRelations := UnitRelations;
  // „Unit aufteilen …“ als Code-Aktion auf der Zeile unit (#2154, atlas.splitUnit).
  TAtlasIdeEditorCommands.OnSplitUnit := SplitUnit;
  TAtlasIdeEditorCommands.OnPlaceholders := Placeholders;
end;

function Snippets: TAtlasSnippetList;
begin
  Result := TAtlasIdeSnippets.Snippets;
end;

/// <summary>Erzeugen-Menü (#719): Vorlagen und ihr Einsetzen mit Platzhaltern kommen aus der Vervollständigung.
/// </summary>
procedure InstallGenerate;
begin
  TAtlasIdeGenerate.Install(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings(), Snippets,
    procedure(AView: IOTAEditView; ASnippet: TAtlasSnippet)
    var
      mEditing: IAtlasSnippetEditing;
    begin
      mEditing := TAtlasCodeInsightSources.SnippetEditing;
      if (mEditing <> nil) and (AView <> nil) and (AView.Buffer <> nil) then
      begin
        mEditing.Insert(AView.Buffer.FileName, ASnippet);
      end;
    end,
    procedure(AAction: TLspCodeAction)
    begin
      TAtlasIdeEditorCommands.ApplyAction(AAction);
    end,
    TAtlasIdeEditorCommands.ApplyEditToDisk);
end;

/// <summary>Der Tooltip bietet „Fehlalarm melden …“ (#2604) nur an, solange das Modul Prüfregeln angemeldet und die
/// Funktion an ist.</summary>
function FalseAlarmOffered: Boolean;
begin
  Result := TAtlasRuleActions.CanReportFalseAlarm;
end;

procedure InstallNavigation;
begin
  TAtlasIdeResults.Install(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings());
  TAtlasIdeEditorCommands.Install(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings());
  // Auswirkungsanalyse (#1120): „Betroffene Tests ausführen“ über den Testläufer des Moduls Tests (#69, #1455).
  TAtlasIdeImpact.Install(RunTestsOfModule);
  // Klick auf die Testunit-Lens (#189); die Lens kennt die Editorbefehle nicht.
  TAtlasEditorTestUnitLens.OnSwitchTestUnit := SwitchTestUnit;
  TAtlasEditorHover.OnProblemAction := ProblemAction;
  TAtlasEditorHover.OnRuleExample := RuleExample;
  TAtlasEditorHover.OnVisualize := HoverValue;
  TAtlasEditorHover.OnExplanation := HoverExplanation;
  TAtlasEditorHover.OnComparable := HoverComparable;
  TAtlasHoverFalseAlarm.Source := FalseAlarmOffered;
  TAtlasEditorHover.UseWorkbench(TAtlasDebugValues.Proxy, TAtlasResultsCommands.Proxy);
  InstallEditorCommandHooks;
  InstallGenerate;
end;

procedure UninstallNavigation;
begin
  TAtlasIdeGenerate.Uninstall;
  TAtlasEditorTestUnitLens.OnSwitchTestUnit := nil;
  TAtlasEditorHover.OnProblemAction := nil;
  TAtlasEditorHover.OnRuleExample := nil;
  TAtlasEditorHover.OnVisualize := nil;
  TAtlasEditorHover.OnExplanation := nil;
  TAtlasEditorHover.OnComparable := nil;
  TAtlasHoverFalseAlarm.Source := nil;
  TAtlasEditorHover.UseWorkbench(nil, nil);
  TAtlasIdeEditorCommands.Uninstall;
  TAtlasIdeImpact.Uninstall;
  TAtlasIdeResults.Uninstall;
end;

end.
