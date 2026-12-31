/// <summary>Befehl „Auslieferung prüfen“: Ampel je Punkt für das aktive Projekt im Meldungsfenster, ohne zu
/// bauen.</summary>
/// <remarks>
/// Seite „Auslieferung“ (#2661) des Moduls Build-Pipeline als Befehl „Auslieferung prüfen“: fasst für das aktive
/// Projekt Release-Optionen, Version, Manifest, Symbol, Ressourcen und Bereitstellung mit einer Ampel je Punkt im
/// Meldungsfenster zusammen, ohne zu bauen. Die Entscheidungen liegen im Provider
/// (Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryPage), die Texte im Hosting (….Hosting.DeliveryPageTexts); die
/// Shell liest, was nur Base kennt: aktives Projekt, Einstellungen und die Befunde des Release-Wächters und der
/// Bereitstellung. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.DeliveryPage;

interface

type
  TAtlasPipelineDeliveryPage = class
  public
    /// <summary>Befehl „Auslieferung prüfen“: aktives Projekt prüfen und die Ampel im Meldungsfenster zeigen.</summary>
    class procedure Show; static;
    /// <summary>Befehl nur sichtbar, solange buildPipeline.delivery an ist.</summary>
    class function Visible: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Build.Contract,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryPage,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageProject,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageTexts,
  Atlas.IDE.BuildPipeline.Shell.Checks,
  Atlas.IDE.BuildPipeline.Shell.Delivery,
  Atlas.IDE.BuildPipeline.Shell.Settings;

/// <summary>Text der Datei AFileName; False, wenn sie sich nicht lesen lässt.</summary>
function ReadText(const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := TAtlasTextFile.TryReadAllBytes(AFileName, mBytes);
  if Result then
  begin
    AText := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

/// <summary>Pfad einer Datei der .dproj: relativ zum Projektordner, sonst wie angegeben.</summary>
function ProjectPath(const AProjectFile, AName: string): string;
begin
  Result := StringReplace(AName, '/', PathDelim, [rfReplaceAll]);
  if not TPath.IsPathRooted(Result) then
  begin
    Result := ExtractFilePath(AProjectFile) + Result;
  end;
end;

/// <summary>Symbol und Ressourcenskripte aus der .dproj in AInput; was sich nicht lesen lässt, bleibt unbekannt.
/// </summary>
procedure ReadResources(const AProjectFile: string; var AInput: TAtlasDeliveryPageInput);
var
  mDproj, mIcon, mScript: string;
  mFile: TAtlasResourceFile;
begin
  if not ReadText(AProjectFile, mDproj) then
  begin
    Exit;
  end;
  mIcon := TAtlasIdeDeliveryPageProject.IconFile(mDproj);
  if mIcon <> '' then
  begin
    AInput.IconKnown := TAtlasTextFile.TryReadAllBytes(ProjectPath(AProjectFile, mIcon), AInput.IconBytes);
  end;
  AInput.ResourcesKnown := True;
  for mScript in TAtlasIdeDeliveryPageProject.ResourceScripts(mDproj) do
  begin
    mFile.FileName := ExtractFileName(mScript);
    if ReadText(ProjectPath(AProjectFile, mScript), mFile.Text) then
    begin
      AInput.Resources := AInput.Resources + [mFile];
    end;
  end;
end;

/// <summary>Projekt für die Prüfung der Bereitstellung; unter Windows mit der Ausgabedatei, wenn der Ausgabeordner
/// bekannt ist.</summary>
function CompileProjectOf(const AOptions: TAtlasReleaseOptions): TAtlasCompileProject;
var
  mFolder: string;
  mGuard: IAtlasReleaseGuard;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := AOptions.Project;
  Result.Configuration := AOptions.Configuration;
  Result.Platform := AOptions.Platform;
  if AOptions.OutputFolder <> '' then
  begin
    mGuard := TAtlasReleaseGuardDecisions.Create;
    mFolder := mGuard.ResolveFolder(AOptions.OutputFolder, AOptions.Configuration, AOptions.Platform);
    Result.OutputFile := ProjectPath(AOptions.Project, mFolder) + PathDelim +
      ChangeFileExt(ExtractFileName(AOptions.Project), '.exe');
  end;
end;

/// <summary>Projektdatei von AProject; '' ohne Projekt.</summary>
function FileOf(const AProject: IOTAProject): string;
begin
  if AProject = nil then
  begin
    Exit('');
  end;
  Result := AProject.FileName;
end;

class procedure TAtlasPipelineDeliveryPage.Show;
var
  mProject: IOTAProject;
  mOptions: TAtlasReleaseOptions;
  mInput: TAtlasDeliveryPageInput;
  mNotice: TAtlasReleaseNotice;
  mRows: TAtlasDeliveryRows;
  mRow: TAtlasDeliveryRow;
  mPage: IAtlasDeliveryPage;
begin
  mInput := Default(TAtlasDeliveryPageInput);
  mNotice := TAtlasPipelineChecks.ActiveRelease(mProject, mOptions, mInput.Release);
  if mNotice <> TAtlasReleaseNotice.Clean then
  begin
    TAtlasIdeReleaseGuard.Notify(mNotice, FileOf(mProject), '', '');
    Exit;
  end;
  mPage := TAtlasDeliveryPage.Create;
  mInput.Checks := mPage.ParseChecks(TAtlasPipelineShellSettings.Current.BuildDeliveryChecks);
  mInput.ReleaseKnown := True;
  mInput.DeploymentKnown := TAtlasPipelineDelivery.Findings(CompileProjectOf(mOptions), mInput.Deployment);
  ReadResources(mOptions.Project, mInput);
  mRows := mPage.Evaluate(mInput);
  TAtlasIdeMessages.Add(TAtlasDeliveryPageTexts.Headline(mOptions.Project, mOptions.Configuration, mOptions.Platform,
    mPage.Overall(mRows)));
  for mRow in mRows do
  begin
    TAtlasIdeMessages.Add(TAtlasDeliveryPageTexts.RowText(mRow));
  end;
  TAtlasIdeMessages.Show;
end;

class function TAtlasPipelineDeliveryPage.Visible: Boolean;
begin
  Result := TAtlasPipelineShellSettings.Current.BuildDelivery;
end;

end.
