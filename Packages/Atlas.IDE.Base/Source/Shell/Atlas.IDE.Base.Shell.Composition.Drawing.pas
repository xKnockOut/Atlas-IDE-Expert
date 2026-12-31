/// <summary>Teil der Kompositionswurzel für alles, was Base in den Editor zeichnet (#628, #623, #698, #909).</summary>
/// <remarks>
/// Was Base in den Editor zeichnet: gezeichnete Elemente (#628), Rinne mit den Schichten der Module und der
/// Editor-Funktionen (#623), Austrittspunkte (#698) und das Fenster „Atlas-Prüfung“ (#909). Klammerpaare, Ausblenden,
/// Atlas-Spalte, gleicher Text und neu zugewiesene Variablen melden die Editor-Funktionen als eigene Teile an
/// (Composition.EditorDrawing, #2935).</remarks>
unit Atlas.IDE.Base.Shell.Composition.Drawing;

interface

uses
  System.Types;

/// <summary>Gezeichnete Elemente (#628): vor den Zeichnern, Abbau nach ihnen.</summary>
procedure StartElements;
/// <summary>Gezeichnete Elemente (#628) beenden.</summary>
procedure StopElements;
/// <summary>Laufen die gezeichneten Elemente (#628)?</summary>
function ElementsStarted: Boolean;
/// <summary>Einstellung AKey am Punkt APoint ausblenden (Kontextmenü #628): über IAtlasElementHiding der
/// Editor-Funktionen; False, solange das Ausblenden nicht läuft.</summary>
function HideSetting(const AKey: string; APoint: TPoint): Boolean;
/// <summary>Fenster „Atlas-Prüfung“ (#909): Code-Aktionen, Optionsseite, Serverbefehle und Meldungen über Haken;
/// F8/Umschalt+F8 gehen bei sichtbarem Fenster durch dessen Liste.</summary>
procedure StartProblemsWindow;
/// <summary>Fenster „Atlas-Prüfung“ (#909) und die Anzeige neuen Codes freigeben.</summary>
procedure StopProblemsWindow;
/// <summary>Läuft das Fenster „Atlas-Prüfung“ (#909)?</summary>
function ProblemsWindowStarted: Boolean;
/// <summary>Rinne (#623) anlegen und die Schichten der Module aus der Registry beobachten.</summary>
procedure StartGutterMarks;
/// <summary>Beobachtung der Schichten lösen, dann die Rinne (#623) freigeben.</summary>
procedure StopGutterMarks;
/// <summary>Will eine der Schichten der Module zeichnen (für den abgesicherten Start, #722)?</summary>
function ModuleGutterLayersWanted: Boolean;
/// <summary>Läuft die Rinne (#623)?</summary>
function GutterMarksStarted: Boolean;
/// <summary>Austrittspunkte (#698) anmelden; sie fragen den Server nur, wenn er ohnehin läuft.</summary>
procedure StartExitPoints;
/// <summary>Austrittspunkte (#698) abmelden.</summary>
procedure StopExitPoints;
/// <summary>Laufen die Austrittspunkte (#698)?</summary>
function ExitPointsStarted: Boolean;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.ElementHiding,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.ToolsApi.Editor.Elements,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.ToolsApi.Editor.ExitPoints,
  Atlas.ToolsApi.Problems.Service,
  Atlas.Plugin.Problems.NewCodeCache,
  Atlas.Plugin.Problems.NewCodeSource,
  Atlas.ToolsApi.Problems.NewCodeIde,
  Atlas.IDE.Base.Core.Problems.RuleActions,
  Atlas.IDE.Base.Core.Problems.IdeErrors,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.Plugin.Settings.TeamFile;

var
  // Markierungen in der Rinne: die Schichten der Module und der Editor-Funktionen (#545, #622, #623).
  GutterMarks: TAtlasIdeGutterMarks;
  GutterWatch: TAtlasProvidedWatch;
  ProblemsWindowRunning: Boolean;
  ElementsRunning: Boolean;

function ElementsTeamFile: TAtlasElementsTeamFile;
begin
  Result.Version :=
    function: Integer
    begin
      Result := TAtlasIdeTeamFile.Version;
    end;
  Result.Current :=
    function: TAtlasTeamSettings
    begin
      Result := TAtlasIdeTeamFile.Current;
    end;
end;

procedure StartElements;
begin
  TAtlasIdeElements.Start(ElementsTeamFile);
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
  Result.ReportFalseAlarm :=
    procedure(AFileName: string; AProblem: TAtlasProblem)
    begin
      TAtlasRuleActions.ReportFalseAlarm(TAtlasRuleActions.Place(AFileName, AProblem));
    end;
  Result.CanReportFalseAlarm :=
    function: Boolean
    begin
      Result := TAtlasRuleActions.CanReportFalseAlarm;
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

/// <summary>Sichere Korrektur einer Compilermeldung (#2618) eines laufenden Moduls; nil ohne.</summary>
function ProblemsCompilerFixer: IAtlasCompilerFixer;
var
  mItem: IInterface;
begin
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasCompilerFixer) do
  begin
    if Supports(mItem, IAtlasCompilerFixer, Result) then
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

/// <summary>Anfrage an den laufenden Server für „Nur neu“ (#2374): atlas/changedLines darf bei großen Arbeitskopien
/// dauern; der Server begrenzt sich selbst.</summary>
function ProblemsRequest: TAtlasNewCodeRequestFunc;
const
  cRequestTimeoutMs = 60000;
begin
  Result :=
    function(const AMethod, AParamsJson: string; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string, string>): Boolean
    begin
      Result := (Manager <> nil) and (Manager.RunningSession <> nil);
      if Result then
      begin
        Manager.AskServerAsync(AMethod, AParamsJson, cRequestTimeoutMs, ACancelled, ADone);
      end;
    end;
end;

/// <summary>Texte, die der laufende Server von offenen Dateien kennt (#2374): Danach rechnet er deren geänderte
/// Zeilen.</summary>
function ProblemsSyncedTexts: TAtlasNewCodeSyncedFunc;
begin
  Result :=
    function: TArray<TAtlasNewCodeText>
    var
      mSession: TLspSession;
      mFiles: TArray<string>;
      mIndex: Integer;
    begin
      Result := nil;
      mSession := RunningSession;
      if mSession = nil then
      begin
        Exit;
      end;
      mFiles := mSession.SyncedFiles;
      SetLength(Result, Length(mFiles));
      for mIndex := 0 to High(mFiles) do
      begin
        Result[mIndex].FileName := mFiles[mIndex];
        mSession.SyncedText(mFiles[mIndex], Result[mIndex].Text);
      end;
    end;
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
  mHooks.CompilerFixer := ProblemsCompilerFixer;
  mHooks.IdeErrorsEnabled := ProblemsIdeErrorsEnabled;
  TAtlasIdeNewCode.Start(ProblemsRequest(), ProblemsSyncedTexts());
  TAtlasIdeProblems.Start(mHooks);
  ProblemsWindowRunning := True;
end;

procedure StopProblemsWindow;
begin
  TAtlasIdeProblems.Release;
  TAtlasIdeNewCode.Release;
  ProblemsWindowRunning := False;
end;

function ProblemsWindowStarted: Boolean;
begin
  Result := ProblemsWindowRunning;
end;

function ModuleGutterLayers: TArray<IAtlasGutterLayer>;
var
  mItem: IInterface;
  mLayer: IAtlasGutterLayer;
begin
  Result := nil;
  if GutterWatch = nil then
  begin
    Exit;
  end;
  for mItem in GutterWatch.Items do
  begin
    if Supports(mItem, IAtlasGutterLayer, mLayer) then
    begin
      Result := Result + [mLayer];
    end;
  end;
end;

procedure GutterLayersChanged;
begin
  if GutterMarks <> nil then
  begin
    GutterMarks.LayersChanged;
  end;
end;

function ModuleGutterLayersWanted: Boolean;
var
  mItem: IInterface;
  mLayer: IAtlasGutterLayer;
begin
  Result := False;
  if AtlasModuleRegistry = nil then
  begin
    Exit;
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasGutterLayer) do
  begin
    if Supports(mItem, IAtlasGutterLayer, mLayer) and mLayer.Wanted then
    begin
      Exit(True);
    end;
  end;
end;

procedure StartGutterMarks;
begin
  // Die Schichten (auch die Rekursionssymbole der Editor-Funktionen, #623) folgen der Registry: Die Shell
  // beobachtet sie und meldet jede Änderung an die Rinne.
  GutterMarks := TAtlasIdeGutterMarks.Create(ModuleGutterLayers);
  GutterWatch := TAtlasProvidedWatch.Create(AtlasModuleRegistry, IAtlasGutterLayer);
  GutterWatch.OnChanged := GutterLayersChanged;
  GutterMarks.LayersChanged;
end;

procedure StopGutterMarks;
begin
  // Erst die Beobachtung lösen, dann die Rinne freigeben.
  FreeAndNil(GutterWatch);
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

function ExitPointsStarted: Boolean;
begin
  Result := TAtlasIdeExitPoints.Installed;
end;

end.
