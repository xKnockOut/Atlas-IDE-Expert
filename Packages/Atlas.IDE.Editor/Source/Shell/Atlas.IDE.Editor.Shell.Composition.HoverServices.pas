/// <summary>Dienste des Hover-Tooltips aus Problemspeicher, Regelkatalog, Editorbefehlen und Modulen.</summary>
/// <remarks>
/// Aktionen, Beispiele aus dem Regelkatalog, Erklärungen und Werte im Tooltip (#621, #145, #54, #835, #909); der
/// Tooltip importiert die Features dahinter nicht und bekommt sie im Konstruktor (Composition.Features). „Vergleichen“
/// unter einem fehlgeschlagenen Test (#1779) übernimmt das Modul Tests (IAtlasTestValues); ohne Modul fehlt der
/// Link. Jeder Dienst fragt erst beim Aufruf, welches Modul gerade angemeldet ist.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.HoverServices;

interface

uses
  Atlas.IDE.Editor.Hover.Hosting.Editor,
  Atlas.IDE.Editor.Hover.Hosting.EditorContent;

/// <summary>Dienste für den Tooltip einer Editor-Sitzung.</summary>
function EditorHoverServices: TAtlasHoverServices;
/// <summary>Quelltext unter dem mitlaufenden Kopf (Composition des Features Struktur) für den Hover.</summary>
function HoverStickySource: TAtlasHoverStickySource;

implementation

uses
  System.SysUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Explanation,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Core.IssueLinks,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Problems.RuleActions,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Problems.Service,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Editor.Structure.Composition,
  Atlas.IDE.Editor.Structure.Hosting.StickyQuestions,
  Atlas.IDE.Editor.Adapters.SelfTestSource,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Composition.Probes;

const
  /// <summary>Befehl des Moduls Analyse (#1455): Abhängigkeiten der Unit im Editor (#554, #593).</summary>
  cUnitDependenciesCommandId = 'Atlas.UnitDependencies';

/// <summary>Unit-Zyklus (#896): Unit im Pfad springt an ihren uses-Eintrag.</summary>
procedure GoToRelated(const AProblem: TAtlasProblem; const ATag: string);
var
  mItem: Integer;
begin
  mItem := StrToIntDef(Copy(ATag, Length(TAtlasHoverActionTags.cRelated) + 1, MaxInt), -1);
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
  if ATag = TAtlasHoverActionTags.cConfigure then
  begin
    TAtlasRuleActions.Configure(AProblem.Code);
  end
  else if ATag = TAtlasHoverActionTags.cExplain then
  begin
    TAtlasIdeProblems.Explain(AProblem);
  end
  else if ATag = TAtlasHoverActionTags.cCompare then
  begin
    CompareTestValues(AProblem);
  end
  else if ATag = TAtlasHoverActionTags.cShowPath then
  begin
    TAtlasIdeProblems.ShowPath(AProblem);
  end
  else if ATag = TAtlasHoverActionTags.cSuppressLine then
  begin
    // Der Befund steht im oberen Editor: ohne Datei, kein Sprung.
    TAtlasRuleActions.Suppress(TAtlasRuleActions.Place('', AProblem));
  end
  else if ATag = TAtlasHoverActionTags.cReportFalseAlarm then
  begin
    // Der Befund steht im oberen Editor: ohne Datei, das Modul nimmt die des oberen Editors.
    TAtlasRuleActions.ReportFalseAlarm(TAtlasRuleActions.Place('', AProblem));
  end
  else if ATag.StartsWith(TAtlasHoverActionTags.cRelated) then
  begin
    GoToRelated(AProblem, ATag);
  end
  else if ATag = TAtlasHoverActionTags.cShowGraph then
  begin
    TAtlasIdeHost.ExecuteCommand(cUnitDependenciesCommandId);
  end
  else
  begin
    TAtlasEditorFeatureActions.CodeActions.RunApplyTagged(TLspRange.Create(AProblem.StartLine,
      AProblem.StartCharacter, AProblem.EndLine, AProblem.EndCharacter), ATag);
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

/// <summary>Der Tooltip bietet „Fehlalarm melden …“ (#2604) nur an, solange das Modul Prüfregeln angemeldet und die
/// Funktion an ist.</summary>
function FalseAlarmOffered: Boolean;
begin
  Result := TAtlasRuleActions.CanReportFalseAlarm;
end;

function EditorHoverServices: TAtlasHoverServices;
begin
  Result.Explanation := HoverExplanation;
  Result.Comparable := HoverComparable;
  Result.Visualize := HoverValue;
  Result.ProblemAction := ProblemAction;
  Result.RuleExample := RuleExample;
  Result.FalseAlarmOffered := FalseAlarmOffered;
  Result.DebugValues := TAtlasEditorWorkbench.DebugValues;
  Result.Results := TAtlasEditorWorkbench.Results;
  Result.IssueUrl := TAtlasIssueLinks.Resolver();
  Result.Publish := EditorProbe(cProbeHoverText);
end;

function HoverStickySource: TAtlasHoverStickySource;
var
  mSource: TAtlasStickyViewSource;
begin
  mSource := TAtlasStructureComposition.ViewSource();
  Result :=
    function(const AView: IOTAEditView; AX, AY, AColumn: Integer; out ALine, AIndex: Integer):
      TAtlasHoverStickyHit
    begin
      case mSource(AView, AX, AY, AColumn, ALine, AIndex) of
        TAtlasStickyHit.Source:
          Result := TAtlasHoverStickyHit.Source;
        TAtlasStickyHit.Covered:
          Result := TAtlasHoverStickyHit.Covered;
      else
        Result := TAtlasHoverStickyHit.None;
      end;
    end;
end;

end.
