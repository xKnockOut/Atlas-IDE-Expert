/// <summary>Merge-Risiken (#3637) in der Shell: Dienste setzen, Leiste nachziehen und der Vertrag für andere
/// Module.</summary>
/// <remarks>
/// Neben Atlas.IDE.VersionControl.Shell.FeatureServices eine eigene Unit, weil die Merge-Risiken als einziges Feature
/// des Moduls die Datei des Servers, ungespeicherte Dateien und das Ergebnisfenster brauchen.
/// TAtlasMergeRisksAdapter erfüllt IAtlasMergeRisks (Atlas.IDE.Base.Foundation.MergeRisks) über TAtlasIdeMergeRisks;
/// solange der Teil „Vcs“ nicht läuft, tut er nichts. Nur die Komposition ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.MergeRisks;

interface

uses
  Atlas.IDE.Base.Foundation.MergeRisks,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>IAtlasMergeRisks über TAtlasIdeMergeRisks.</summary>
  TAtlasMergeRisksAdapter = class(TInterfacedObject, IAtlasMergeRisks)
  public
    /// <inheritdoc/>
    procedure IssueEnded(const AProject: string);
  end;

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
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.Base.Settings.Hosting.ServerActions,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Providers.Plan,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Bar,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Flow,
  Atlas.IDE.VersionControl.Shell.Settings;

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

/// <summary>Dienste der Merge-Risiken über AVcs: Prüflauf mit AtlasServer.exe, Leiste, Ergebnisfenster und Auskünfte
/// der IDE.</summary>
function MergeRisksServices(const AVcs: IAtlasVcsService): TAtlasMergeRisksServices;
var
  mResults: IAtlasResultsItems;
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
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasResultsItems, mResults) then
  begin
    Result.Results := mResults;
  end;
  Result.Bar := TAtlasIdeMergeRisksBar.Create;
  Result.AtLeast :=
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := TAtlasIdeVcsCore.AtLeast(AMinimumMs);
    end;
  AddIdeAnswers(Result);
end;

{ TAtlasMergeRisksAdapter }

procedure TAtlasMergeRisksAdapter.IssueEnded(const AProject: string);
begin
  TAtlasIdeMergeRisks.IssueEnded(AProject);
end;

{ TAtlasVcsMergeRisksPart }

class procedure TAtlasVcsMergeRisksPart.Provide(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasMergeRisks, TAtlasMergeRisksAdapter.Create as IAtlasMergeRisks);
end;

class procedure TAtlasVcsMergeRisksPart.Start(const AVcs: IAtlasVcsService);
begin
  TAtlasIdeMergeRisks.Services := MergeRisksServices(AVcs);
end;

class procedure TAtlasVcsMergeRisksPart.Stop;
begin
  TAtlasIdeMergeRisks.Services := Default(TAtlasMergeRisksServices);
end;

class procedure TAtlasVcsMergeRisksPart.RefreshBar;
begin
  TAtlasIdeMergeRisks.RefreshBar;
end;

class procedure TAtlasVcsMergeRisksPart.ApplySettings;
begin
  TAtlasIdeMergeRisks.ApplySettings;
end;

end.
