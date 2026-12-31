/// <summary>Merge-Risiken (#3637) in der Shell: Dienste setzen, Leiste nachziehen und der Vertrag für andere
/// Module.</summary>
/// <remarks>
/// Neben Atlas.IDE.VersionControl.Shell.FeatureServices eine eigene Unit, weil sie auch den Ablauf hält und einen
/// Vertrag für andere Module erfüllt.
/// TAtlasMergeRisksAdapter erfüllt IAtlasMergeRisks (Atlas.IDE.Base.Foundation.MergeRisks) über
/// IAtlasMergeRisksFlow; solange der Teil „Vcs“ nicht läuft, tut er nichts. Nur Komposition und Befehle rufen sie. Nur
/// im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.MergeRisks;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Merge-Risiken für die Komposition des Moduls.</summary>
  TAtlasVcsMergeRisksPart = class
  public
    /// <summary>Stellt IAtlasMergeRisks über AScope bereit: Der Tracker meldet darüber das Ende eines Issues.
    /// </summary>
    class procedure Provide(const AScope: IAtlasModuleScope); static;
    /// <summary>Setzt die Dienste über AVcs; ab dann prüft und führt das Feature zusammen.</summary>
    class procedure Start(const AVcs: IAtlasVcsService); static;
    /// <summary>Nimmt die Dienste zurück: Laufende Aufträge enden ohne Ergebnis, die Leiste verschwindet.</summary>
    class procedure Stop; static;
    /// <summary>„Merge-Risiken prüfen“ für AProject und ABranch ('' = ausgecheckter); ohne Start wirkungslos.
    /// </summary>
    class procedure Check(const AProject, ABranch: string); static;
    /// <summary>„Hauptbranch zusammenführen“ in den ausgecheckten Branch von AProject; ohne Start wirkungslos.
    /// </summary>
    class procedure Merge(const AProject: string); static;
    /// <summary>Leiste nach einem anderen Reiter, in neuen Editorfenstern und nach einem Themenwechsel neu einordnen.
    /// </summary>
    class procedure RefreshBar; static;
    /// <summary>Nach dem Speichern der Einstellungen: ohne vcs.mergeRisks keine Leiste.</summary>
    class procedure ApplySettings; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.ToolsApi.Files.Service,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Base.Foundation.MergeRisks,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.IDE.Base.Settings.Hosting.ServerActions,
  Atlas.IDE.VersionControl.MergeRisks.Contract.Flow,
  Atlas.IDE.VersionControl.MergeRisks.Providers.Flow,
  Atlas.IDE.VersionControl.MergeRisks.Providers.Plan,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Bar,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Display,
  Atlas.IDE.VersionControl.Adapters.MergeRisks,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.Settings;

var
  /// <summary>Ablauf, solange das Feature läuft; sonst nil.</summary>
  GFlow: IAtlasMergeRisksFlow;

/// <summary>Pfad der AtlasServer.exe nach den Einstellungen; '' ohne die Datei.</summary>
function ServerFile: string;
begin
  Result := '';
  if Assigned(TAtlasIdeServerActions.ServerPath) then
  begin
    Result := TAtlasIdeServerActions.ServerPath();
  end;
  if not FileExists(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Auskünfte der IDE für die Merge-Risiken in AServices eintragen.</summary>
procedure AddIdeAnswers(var AServices: TAtlasMergeRisksServices);
begin
  AServices.Enabled :=
    function: Boolean
    begin
      Result := TAtlasVersionControlShellSettings.Current.VcsMergeRisks;
    end;
  AServices.ServerFile :=
    function: string
    begin
      Result := ServerFile;
    end;
  AServices.GroupOf :=
    function(AProject: string): string
    begin
      Result := TAtlasIdeFiles.GroupOfProject(AProject);
    end;
  AServices.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TAtlasDirtyExport.ModifiedFiles;
    end;
  AServices.Merged :=
    procedure(AProject: string)
    begin
      if TAtlasIdeProjectSummaries.Current <> nil then
      begin
        TAtlasIdeProjectSummaries.Current.Refresh(AProject);
      end;
    end;
end;

/// <summary>Anzeige mit Leiste und Ergebnisfenster; Meldungen gehen über AVcs.</summary>
function NewDisplay(const AVcs: IAtlasVcsService): IAtlasMergeRisksDisplay;
var
  mResults: IAtlasResultsItems;
  mBar: IAtlasMergeRisksBar;
begin
  mBar := TAtlasIdeMergeRisksBar.Create;
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasResultsItems, mResults) then
  begin
    mResults := nil;
  end;
  Result := TAtlasMergeRisksDisplay.Create(
    procedure(AText: string)
    begin
      AVcs.Report(AText);
    end, mBar, mResults);
end;

/// <summary>Dienste der Merge-Risiken über AVcs: Prüflauf mit AtlasServer.exe, Anzeige und Auskünfte der
/// IDE.</summary>
function MergeRisksServices(const AVcs: IAtlasVcsService): TAtlasMergeRisksServices;
begin
  Result := Default(TAtlasMergeRisksServices);
  Result.Plan := TAtlasMergeRisksPlanProvider.Create;
  Result.Vcs := AVcs;
  Result.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := TAtlasVcsProcessRunner.Create(False,
        function: Boolean
        begin
          Result := TAtlasShutdown.Signalled or ACancelled();
        end);
    end;
  Result.Display := NewDisplay(AVcs);
  Result.AtLeast :=
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := TAtlasVcsFeatureServices.Engine.AtLeast(AMinimumMs);
    end;
  AddIdeAnswers(Result);
end;

{ TAtlasVcsMergeRisksPart }

class procedure TAtlasVcsMergeRisksPart.Provide(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasMergeRisks, TAtlasMergeRisksAdapter.Create(
    procedure(AProject: string)
    begin
      if GFlow <> nil then
      begin
        GFlow.IssueEnded(AProject);
      end;
    end) as IAtlasMergeRisks);
end;

class procedure TAtlasVcsMergeRisksPart.Start(const AVcs: IAtlasVcsService);
begin
  Stop;
  GFlow := TAtlasMergeRisksFlow.Create(MergeRisksServices(AVcs));
end;

class procedure TAtlasVcsMergeRisksPart.Stop;
begin
  if GFlow <> nil then
  begin
    GFlow.Stop;
    GFlow := nil;
  end;
end;

class procedure TAtlasVcsMergeRisksPart.Check(const AProject, ABranch: string);
begin
  if GFlow <> nil then
  begin
    GFlow.Check(AProject, ABranch);
  end;
end;

class procedure TAtlasVcsMergeRisksPart.Merge(const AProject: string);
begin
  if GFlow <> nil then
  begin
    GFlow.Merge(AProject);
  end;
end;

class procedure TAtlasVcsMergeRisksPart.RefreshBar;
begin
  if GFlow <> nil then
  begin
    GFlow.RefreshBar;
  end;
end;

class procedure TAtlasVcsMergeRisksPart.ApplySettings;
begin
  if GFlow <> nil then
  begin
    GFlow.ApplySettings;
  end;
end;

end.
