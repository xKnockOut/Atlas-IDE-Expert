unit Atlas.IDE.Editor.Hover.Providers.Rules;

// Entscheidungen des Hover-Tooltips für Editor und Fenster (IAtlasHoverRules, #3093): reicht an die Logik ohne
// Fenster weiter (TAtlasHoverPlan, TAtlasHoverKeys, TAtlasHoverHistory, TAtlasIdeHelpInsight). Die Komposition des
// Moduls legt sie an und gibt sie dem Editor; das Fenster kennt nur den Vertrag.

interface

uses
  System.Classes,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  TAtlasHoverRules = class(TInterfacedObject, IAtlasHoverRules)
  public
    function WordAt(const AText: string; AIndex: Integer; out AStart, AStop: Integer): Boolean;
    function WordKey(const AFileName: string; ALine, AStart: Integer): string;
    function ProblemKey(const AFileName: string; ALine, AIndex: Integer): string;
    function HasContent(AFound: Boolean; AProblemCount: Integer; ADebugVisible: Boolean): Boolean;
    function ShowsReassigned(AEnabled: Boolean; const ATargets, AReassignedTarget: string): Boolean;
    function TypeChain(const AData: TAtlasHoverData): TArray<string>;
    function VisualizeKey(const AValue: TAtlasDebugValue; const ADeclaration: string): string;
    function NeedsExplanation(const AValue: TAtlasDebugValue): Boolean;
    function Subject(const AValue: TAtlasDebugValue; ARow: Integer): TAtlasDebugValue;
    function ExampleId(const ARule, AId: string): string;
    function CopySource(AHasSelection: Boolean; AMemberCount: Integer): TAtlasHoverCopySource;
    function ProblemActionTag(AAction: TAtlasHoverProblemAction; AItem: Integer): string;
    function OpensUrl(const AUrl: string): Boolean;
    function KeyCommand(AKey: Word; AShift: TShiftState; const AState: TAtlasHoverKeyState): TAtlasHoverKeyCommand;
    function IsModifier(AKey: Word): Boolean;
    function ClosesAfter(AKey: Word; AWanted, APinned: Boolean): Boolean;
    function Track(const AKey, AShownKey, AWaitingKey: string): TAtlasHoverTrack;
    function HideStep(AShown, APinned, AMouseOverTip, AAppActive: Boolean): TAtlasHoverHideStep;
    function NewHistory: IAtlasHoverHistory;
    function HelpInsightClass: string;
    function IsHelpInsightWindow(const AWindowClass: string): Boolean;
    function HidesHelpInsight(const AWindowClass: string; AOwnTooltip, AHandlesFile: Boolean): Boolean;
    function HelpInsightFile(const AMouseFile, ATopFile: string): string;
    function HelpInsightUnseen(AHooked, AHovered, ASeen: Boolean): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Problems.Explanation,
  Atlas.IDE.Editor.Hover.History,
  Atlas.IDE.Editor.Hover.IdeHelpInsight,
  Atlas.IDE.Editor.Hover.Plan;

{ TAtlasHoverRules }

function TAtlasHoverRules.WordAt(const AText: string; AIndex: Integer; out AStart, AStop: Integer): Boolean;
begin
  Result := TAtlasHoverPlan.WordAt(AText, AIndex, AStart, AStop);
end;

function TAtlasHoverRules.WordKey(const AFileName: string; ALine, AStart: Integer): string;
begin
  Result := TAtlasHoverPlan.WordKey(AFileName, ALine, AStart);
end;

function TAtlasHoverRules.ProblemKey(const AFileName: string; ALine, AIndex: Integer): string;
begin
  Result := TAtlasHoverPlan.ProblemKey(AFileName, ALine, AIndex);
end;

function TAtlasHoverRules.HasContent(AFound: Boolean; AProblemCount: Integer; ADebugVisible: Boolean): Boolean;
begin
  Result := TAtlasHoverPlan.HasContent(AFound, AProblemCount, ADebugVisible);
end;

function TAtlasHoverRules.ShowsReassigned(AEnabled: Boolean; const ATargets, AReassignedTarget: string): Boolean;
begin
  Result := TAtlasHoverPlan.ShowsReassigned(AEnabled, ATargets, AReassignedTarget);
end;

function TAtlasHoverRules.TypeChain(const AData: TAtlasHoverData): TArray<string>;
begin
  Result := TAtlasHoverPlan.TypeChain(AData);
end;

function TAtlasHoverRules.VisualizeKey(const AValue: TAtlasDebugValue; const ADeclaration: string): string;
begin
  Result := TAtlasHoverPlan.VisualizeKey(AValue, ADeclaration);
end;

function TAtlasHoverRules.NeedsExplanation(const AValue: TAtlasDebugValue): Boolean;
begin
  Result := TAtlasHoverPlan.NeedsExplanation(AValue);
end;

function TAtlasHoverRules.Subject(const AValue: TAtlasDebugValue; ARow: Integer): TAtlasDebugValue;
begin
  Result := TAtlasHoverPlan.Subject(AValue, ARow);
end;

function TAtlasHoverRules.ExampleId(const ARule, AId: string): string;
var
  mExplanation: TAtlasRuleExplanation;
begin
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := AId;
  Result := TAtlasHoverPlan.ExampleOf(ARule, mExplanation).Id;
end;

function TAtlasHoverRules.CopySource(AHasSelection: Boolean; AMemberCount: Integer): TAtlasHoverCopySource;
begin
  Result := TAtlasHoverPlan.CopySource(AHasSelection, AMemberCount);
end;

function TAtlasHoverRules.ProblemActionTag(AAction: TAtlasHoverProblemAction; AItem: Integer): string;
begin
  Result := TAtlasHoverPlan.ProblemActionTag(AAction, AItem);
end;

function TAtlasHoverRules.OpensUrl(const AUrl: string): Boolean;
begin
  Result := TAtlasHoverPlan.OpensUrl(AUrl);
end;

function TAtlasHoverRules.KeyCommand(AKey: Word; AShift: TShiftState; const AState: TAtlasHoverKeyState):
  TAtlasHoverKeyCommand;
begin
  Result := TAtlasHoverKeys.Command(AKey, AShift, AState);
end;

function TAtlasHoverRules.IsModifier(AKey: Word): Boolean;
begin
  Result := TAtlasHoverKeys.IsModifier(AKey);
end;

function TAtlasHoverRules.ClosesAfter(AKey: Word; AWanted, APinned: Boolean): Boolean;
begin
  Result := TAtlasHoverKeys.ClosesAfter(AKey, AWanted, APinned);
end;

function TAtlasHoverRules.Track(const AKey, AShownKey, AWaitingKey: string): TAtlasHoverTrack;
begin
  Result := TAtlasHoverKeys.Track(AKey, AShownKey, AWaitingKey);
end;

function TAtlasHoverRules.HideStep(AShown, APinned, AMouseOverTip, AAppActive: Boolean): TAtlasHoverHideStep;
begin
  Result := TAtlasHoverKeys.HideStep(AShown, APinned, AMouseOverTip, AAppActive);
end;

function TAtlasHoverRules.NewHistory: IAtlasHoverHistory;
begin
  Result := TAtlasHoverHistory.Create;
end;

function TAtlasHoverRules.HelpInsightClass: string;
begin
  Result := TAtlasIdeHelpInsight.cWindowClass;
end;

function TAtlasHoverRules.IsHelpInsightWindow(const AWindowClass: string): Boolean;
begin
  Result := TAtlasIdeHelpInsight.IsHelpInsightWindow(AWindowClass);
end;

function TAtlasHoverRules.HidesHelpInsight(const AWindowClass: string; AOwnTooltip, AHandlesFile: Boolean): Boolean;
begin
  Result := TAtlasIdeHelpInsight.ShouldHide(AWindowClass, AOwnTooltip, AHandlesFile);
end;

function TAtlasHoverRules.HelpInsightFile(const AMouseFile, ATopFile: string): string;
begin
  Result := TAtlasIdeHelpInsight.FileToDecide(AMouseFile, ATopFile);
end;

function TAtlasHoverRules.HelpInsightUnseen(AHooked, AHovered, ASeen: Boolean): Boolean;
begin
  Result := TAtlasIdeHelpInsight.ReportUnseen(AHooked, AHovered, ASeen);
end;

end.
