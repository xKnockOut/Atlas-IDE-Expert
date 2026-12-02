unit Atlas.IDE.Base.Shell.Composition.Drawing;

// Was Base in den Editor zeichnet: gezeichnete Elemente (#628), Rinne mit den Schichten der Module und der
// Editor-Funktionen (#623), Austrittspunkte (#698) und das Fenster „Atlas-Prüfung“ (#909). Klammerpaare, Ausblenden,
// Atlas-Spalte, gleicher Text und neu zugewiesene Variablen melden die Editor-Funktionen als eigene Teile an
// (Composition.EditorDrawing, #2935).

interface

uses
  System.Types;

/// <summary>Gezeichnete Elemente (#628): vor den Zeichnern, Abbau nach ihnen.</summary>
procedure StartElements;
procedure StopElements;
function ElementsStarted: Boolean;
/// <summary>Einstellung AKey am Punkt APoint ausblenden (Kontextmenü #628): über IAtlasElementHiding der
/// Editor-Funktionen; False, solange das Ausblenden nicht läuft.</summary>
function HideSetting(const AKey: string; APoint: TPoint): Boolean;
/// <summary>Fenster „Atlas-Prüfung“ (#909): Code-Aktionen, Optionsseite, Serverbefehle und Meldungen über Haken;
/// F8/Umschalt+F8 gehen bei sichtbarem Fenster durch dessen Liste.</summary>
procedure StartProblemsWindow;
procedure StopProblemsWindow;
function ProblemsWindowStarted: Boolean;
procedure StartGutterMarks;
procedure StopGutterMarks;
function GutterMarksStarted: Boolean;
procedure StartExitPoints;
procedure StopExitPoints;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.ElementHiding,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Foundation.Elements,
  Atlas.IDE.Foundation.GutterMarks,
  Atlas.IDE.EditorServices.ExitPoints,
  Atlas.IDE.Base.Platform.Problems.Service,
  Atlas.IDE.Base.Core.Problems.RuleActions,
  Atlas.IDE.Base.Core.Problems.IdeErrors,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Foundation.Host;

var
  // Markierungen in der Rinne: die Schichten der Module und der Editor-Funktionen (#545, #622, #623).
  GutterMarks: TAtlasIdeGutterMarks;
  ProblemsWindowRunning: Boolean;
  ElementsRunning: Boolean;

procedure StartElements;
begin
  TAtlasIdeElements.Start;
  ElementsRunning := True;
end;

procedure StopElements;
begin
  TAtlasIdeElements.Stop;
  ElementsRunning := False;
end;

function ElementsStarted: Boolean;
begin
  Result := ElementsRunning;
end;

function HideSetting(const AKey: string; APoint: TPoint): Boolean;
var
  mHiding: IAtlasElementHiding;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasElementHiding, mHiding) and
    mHiding.HideSetting(AKey, APoint);
end;

/// <summary>Code-Aktion mit Kennung ATag am Befund AProblem: über IAtlasProblemFixes der Editor-Funktionen.
/// </summary>
procedure ApplyTagged(AProblem: TAtlasProblem; ATag: string);
var
  mFixes: IAtlasProblemFixes;
begin
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemFixes, mFixes) then
  begin
    mFixes.ApplyTagged(AProblem, ATag);
  end;
end;

/// <summary>„Für diesen Befund ein Issue anlegen …“ (#1268): über IAtlasIssueCreation des Moduls Tracker.</summary>
procedure CreateIssue(AFindings: TArray<TAtlasFinding>);
var
  mItems: TArray<TAtlasIssueFinding>;
begin
  mItems := IssueFindings(AFindings);
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      CreateIssueFromFindings(mItems);
    end);
end;

/// <summary>DocWiki-Link im Dialog „Erklären“ (#54): nur Webadressen im Browser öffnen.</summary>
procedure OpenWebUrl(AUrl: string);
begin
  if StartsText('https://', AUrl) then
  begin
    ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
  end;
end;

/// <summary>Aktionen der Regeln des Moduls Prüfregeln (#1755) für das Fenster „Atlas-Prüfung“.</summary>
function ProblemsRuleHooks: TAtlasProblemsRuleHooks;
begin
  Result.Available :=
    function: Boolean
    begin
      Result := TAtlasRuleActions.Available;
    end;
  Result.Configure :=
    procedure(ARule: string)
    begin
      TAtlasRuleActions.Configure(ARule);
    end;
  Result.Suppress :=
    procedure(AFileName: string; AProblem: TAtlasProblem)
    begin
      // Die Code-Aktion gilt für den oberen Editor: Das Modul springt erst hin.
      TAtlasRuleActions.Suppress(TAtlasRuleActions.Place(AFileName, AProblem));
    end;
  Result.Disable :=
    procedure(ARule: string)
    begin
      TAtlasRuleActions.Disable(ARule);
    end;
end;

/// <summary>Sammelkorrektur (#1352) eines laufenden Moduls; nil ohne.</summary>
function ProblemsBulkFixer: IAtlasBulkFixer;
var
  mItem: IInterface;
begin
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasBulkFixer) do
  begin
    if Supports(mItem, IAtlasBulkFixer, Result) then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

/// <summary>Fehler der IDE im Fenster zeigen (#1819)?</summary>
function ProblemsIdeErrorsEnabled: Boolean;
begin
  Result := TAtlasIdeErrorSource.Enabled;
end;

procedure StartProblemsWindow;
const
  cCommandTimeoutMs = 10000;
var
  mHooks: TAtlasIdeProblemsHooks;
begin
  mHooks.ApplyTagged := ApplyTagged;
  mHooks.Command :=
    procedure(const ACommand, AArgumentsJson: string; const ADone: TProc<TJSONValue>)
    begin
      // Im Hintergrund (#874).
      RunServerCommand(ACommand, AArgumentsJson, cCommandTimeoutMs, ADone);
    end;
  mHooks.Message := TAtlasIdeHost.Messages();
  mHooks.Indexing := ServerIndexing;
  mHooks.CreateIssue := CreateIssue;
  mHooks.CanCreateIssue := CanCreateIssue;
  mHooks.OpenUrl := OpenWebUrl;
  mHooks.Rules := ProblemsRuleHooks;
  mHooks.BulkFixer := ProblemsBulkFixer;
  mHooks.IdeErrorsEnabled := ProblemsIdeErrorsEnabled;
  TAtlasIdeProblems.Start(mHooks);
  ProblemsWindowRunning := True;
end;

procedure StopProblemsWindow;
begin
  TAtlasIdeProblems.Release;
  ProblemsWindowRunning := False;
end;

function ProblemsWindowStarted: Boolean;
begin
  Result := ProblemsWindowRunning;
end;

procedure StartGutterMarks;
begin
  // Die Schichten (auch die Rekursionssymbole der Editor-Funktionen, #623) findet sie über die Registry.
  GutterMarks := TAtlasIdeGutterMarks.Create;
end;

procedure StopGutterMarks;
begin
  FreeAndNil(GutterMarks);
end;

function GutterMarksStarted: Boolean;
begin
  Result := GutterMarks <> nil;
end;

procedure StartExitPoints;
begin
  // Fragt den Server nur, wenn er ohnehin läuft.
  TAtlasIdeExitPoints.Install(RunningSession);
end;

procedure StopExitPoints;
begin
  TAtlasIdeExitPoints.Uninstall;
end;

end.
