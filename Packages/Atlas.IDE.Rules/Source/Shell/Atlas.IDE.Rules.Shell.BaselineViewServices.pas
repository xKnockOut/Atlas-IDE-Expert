/// <summary>Dienste der Ansicht „Baseline“ (#2606) im Modul Prüfregeln.</summary>
/// <remarks>
/// Die Bewertung der Baseline über AtlasServer (--baseline-report), Bereinigen und Anlegen, die Sammelkorrektur mit
/// Vorschau, Speichern der geänderten Dateien, der Verlauf aus dem Projektverlauf (Willkommensseite), Sprung zum
/// Befund, Zwischenablage und das Fenster. Die Features des Moduls sehen einander nicht: Sammelkorrektur, Wartung der
/// Baseline und Fenster kommen erst hier zusammen.</remarks>
unit Atlas.IDE.Rules.Shell.BaselineViewServices;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Rules.BaselineView.Contract,
  Atlas.IDE.Rules.BaselineView.Hosting.Window;

type
  /// <summary>Ansicht „Baseline“: besitzt das Fenster und öffnet es mit der Auswertung.</summary>
  TAtlasRulesBaselineViewServices = class
  private
    FScope: IAtlasModuleScope;
    FWindow: TAtlasIdeBaselineWindow;
    /// <summary>Lebt bis zur Freigabe; eine Auswertung, die danach fertig wird, zeigt nichts mehr.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Zeigt ASession im Fenster.</summary>
    function WindowShow: TAtlasBaselineViewShow;
    /// <summary>Dienste für den Läufer.</summary>
    function Services: TAtlasBaselineViewServices;
  public
    /// <summary>Meldet das Fenster bei der IDE an, damit der Desktop es wiederherstellt; Befehle des Servers laufen
    /// über AScope (nur, solange das Modul angemeldet ist).</summary>
    constructor Create(const AScope: IAtlasModuleScope);
    /// <summary>Meldet das Fenster ab und gibt es frei.</summary>
    destructor Destroy; override;
    /// <summary>Ansicht „Baseline“ für das aktive Projekt öffnen und auswerten; nichts, wenn die Funktion aus ist.
    /// </summary>
    procedure Open;
    /// <summary>Neues IDE-Thema an das Fenster.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Vcl.Clipbrd,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Projects.Summary,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Rules.BaselineView.Providers.Runner,
  Atlas.IDE.Rules.BulkFix.Adapters.Fixer,
  Atlas.IDE.Rules.Shell.ServerServices,
  Atlas.IDE.Rules.Shell.Services,
  Atlas.IDE.Rules.Shell.Settings;

const
  cTimeFormat = 'yyyy-mm-dd hh:nn';

function Enabled: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.RuleChecksBaselineView;
end;

function ProjectOfView: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

/// <summary>Projekte der Projektgruppe; ohne Gruppe nur das aktive Projekt (keine Auswahl).</summary>
function Projects: TArray<string>;
begin
  Result := TAtlasIdeFiles.GroupProjectFiles;
  if (Length(Result) = 0) and (ProjectOfView <> '') then
  begin
    Result := [ProjectOfView];
  end;
end;

function HasBaseline(AProject: string): Boolean;
var
  mFile: string;
begin
  mFile := TAtlasRulesServices.Maintenance.BaselineFileOf(AProject);
  Result := (mFile <> '') and FileExists(mFile);
end;

function Fetch(const AProject: string; out AAnswer: string): string;
begin
  Result := TAtlasRulesServices.Maintenance.BaselineReport(AProject, AAnswer);
end;

function Prune(const AProject: string): string;
begin
  Result := TAtlasRulesServices.Maintenance.PruneBaseline(AProject);
end;

function Make(const AProject: string): string;
begin
  Result := TAtlasRulesServices.Maintenance.CreateBaseline(AProject);
end;

/// <summary>Geänderte Dateien speichern, damit der Server den neuen Stand von der Platte liest; Dateien, die in der IDE
/// nicht offen sind, hat die Korrektur schon auf die Platte geschrieben.</summary>
procedure Save(AFiles: TArray<string>);
var
  mFiles: IAtlasEditorFiles;
  mFile: string;
begin
  mFiles := TAtlasIdeHost.EditorFiles;
  if mFiles <> nil then
  begin
    for mFile in AFiles do
    begin
      mFiles.Save(mFile);
    end;
  end;
end;

/// <summary>Größe der Baseline je Messpunkt des Projektverlaufs, älteste zuerst; Punkte ohne Baseline fehlen.</summary>
function History(AProject: string): TArray<TAtlasBaselineHistoryPoint>;
var
  mSummary: TAtlasProjectSummary;
  mPoint: TAtlasTrendPoint;
  mItem: TAtlasBaselineHistoryPoint;
  mRule: TAtlasRuleCount;
  mCount: Integer;
begin
  Result := nil;
  if not TAtlasProjectSummaries.Load(TAtlasProjectSummaries.DefaultFolder, AProject, mSummary) then
  begin
    Exit;
  end;
  for mPoint in mSummary.Trends.Points do
  begin
    if mPoint.HasBaseline then
    begin
      mItem := Default(TAtlasBaselineHistoryPoint);
      mItem.When := FormatDateTime(cTimeFormat, TTimeZone.Local.ToLocalTime(mPoint.At), TFormatSettings.Invariant);
      mItem.Build := mPoint.Build;
      mItem.Total := mPoint.BaselineTotal;
      SetLength(mItem.Rules, Length(mPoint.BaselineRules));
      mCount := 0;
      for mRule in mPoint.BaselineRules do
      begin
        mItem.Rules[mCount].Rule := mRule.Rule;
        mItem.Rules[mCount].Count := mRule.Count;
        Inc(mCount);
      end;
      Result := Result + [mItem];
    end;
  end;
end;

/// <summary>Vollständiger Pfad: Pfade der Baseline gelten ab dem Ordner ihrer Datei.</summary>
function Resolve(AProject, APath: string): string;
var
  mFolder: string;
begin
  Result := APath;
  if (APath = '') or (ExtractFileDrive(APath) <> '') then
  begin
    Exit;
  end;
  mFolder := ExtractFileDir(TAtlasRulesServices.Maintenance.BaselineFileOf(AProject));
  if mFolder = '' then
  begin
    mFolder := ExtractFileDir(AProject);
  end;
  Result := IncludeTrailingPathDelimiter(mFolder) + StringReplace(APath, '/', PathDelim, [rfReplaceAll]);
end;

/// <summary>ALine zählt ab 1, die IDE ab 0.</summary>
procedure GoToEntry(AFile: string; ALine: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFile, ALine - 1, 0);
end;

procedure CopyText(AText: string);
begin
  Clipboard.AsText := AText;
end;

procedure Say(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

{ TAtlasRulesBaselineViewServices }

constructor TAtlasRulesBaselineViewServices.Create(const AScope: IAtlasModuleScope);
begin
  inherited Create;
  FScope := AScope;
  FAlive := TAtlasRequestAlive.Create;
  FWindow := TAtlasIdeBaselineWindow.Create;
end;

destructor TAtlasRulesBaselineViewServices.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  FreeAndNil(FWindow);
  inherited Destroy;
end;

function TAtlasRulesBaselineViewServices.WindowShow: TAtlasBaselineViewShow;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  Result :=
    procedure(const ASession: TAtlasBaselineSession)
    begin
      if mAlive.Alive then
      begin
        FWindow.ShowSession(ASession);
      end;
    end;
end;

function TAtlasRulesBaselineViewServices.Services: TAtlasBaselineViewServices;
var
  mFix: TAtlasBulkFixServices;
begin
  mFix := TAtlasRulesServerServices.BulkFix(FScope);
  Result := Default(TAtlasBaselineViewServices);
  Result.Enabled := Enabled;
  Result.ActiveProject := ProjectOfView;
  Result.Projects := Projects;
  Result.HasBaseline := HasBaseline;
  Result.Fetch := Fetch;
  Result.Prune := Prune;
  Result.Make := Make;
  Result.Fix :=
    function(const ARules, AFiles: TArray<string>; const ADone: TProc<TArray<string>>): Boolean
    begin
      Result := TAtlasIdeRulesBulkFix.FixBaseline(mFix, ARules, AFiles, ADone);
    end;
  Result.Save := Save;
  Result.History := History;
  Result.Resolve := Resolve;
  Result.Open := GoToEntry;
  Result.CopyText := CopyText;
  Result.Message := Say;
  Result.Show := WindowShow();
end;

procedure TAtlasRulesBaselineViewServices.Open;
var
  mRunner: IAtlasBaselineViewRunner;
begin
  mRunner := TAtlasBaselineViewRunner.Create;
  mRunner.Open(Services());
end;

procedure TAtlasRulesBaselineViewServices.ThemeChanged;
begin
  FWindow.ApplyTheme;
end;

end.
