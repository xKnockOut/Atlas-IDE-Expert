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
  Atlas.IDE.Rules.BaselineView.Contract;

type
  TAtlasRulesBaselineViewServices = class
  public
    /// <summary>Dienste für den Läufer; Befehle des Servers laufen über AScope (nur, solange das Modul angemeldet
    /// ist).</summary>
    class function Services(const AScope: IAtlasModuleScope): TAtlasBaselineViewServices; static;
    /// <summary>Ansicht „Baseline“ für das aktive Projekt öffnen und auswerten; nichts, wenn die Funktion aus ist.
    /// </summary>
    class procedure Open(const AScope: IAtlasModuleScope); static;
    /// <summary>Früh (Register): das Fenster bei der IDE anmelden, damit der Desktop es wiederherstellt.</summary>
    class procedure Prepare; static;
    /// <summary>Neues IDE-Thema an das Fenster.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Beim Abmelden: das Fenster abmelden und freigeben.</summary>
    class procedure Release; static;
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
  Atlas.IDE.Rules.BaselineView.Hosting.Window,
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

procedure ShowWindow(const ASession: TAtlasBaselineSession);
begin
  TAtlasIdeBaselineWindow.Show(ASession);
end;

{ TAtlasRulesBaselineViewServices }

class function TAtlasRulesBaselineViewServices.Services(const AScope: IAtlasModuleScope): TAtlasBaselineViewServices;
var
  mFix: TAtlasBulkFixServices;
begin
  mFix := TAtlasRulesServerServices.BulkFix(AScope);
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
  Result.Show := ShowWindow;
end;

class procedure TAtlasRulesBaselineViewServices.Open(const AScope: IAtlasModuleScope);
var
  mRunner: IAtlasBaselineViewRunner;
begin
  mRunner := TAtlasBaselineViewRunner.Create;
  mRunner.Open(Services(AScope));
end;

class procedure TAtlasRulesBaselineViewServices.Prepare;
begin
  TAtlasIdeBaselineWindow.Prepare;
end;

class procedure TAtlasRulesBaselineViewServices.ThemeChanged;
begin
  TAtlasIdeBaselineWindow.ApplyTheme;
end;

class procedure TAtlasRulesBaselineViewServices.Release;
begin
  TAtlasIdeBaselineWindow.Release;
end;

end.
