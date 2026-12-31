/// <summary>Befehl „Auslieferung prüfen“: Ampel je Punkt für das aktive Projekt im Meldungsfenster, ohne zu
/// bauen.</summary>
/// <remarks>
/// Seite „Auslieferung“ (#2661) des Moduls Build-Pipeline als Befehl „Auslieferung prüfen“: fasst für das aktive
/// Projekt Release-Optionen, Version, Manifest, Symbol, Ressourcen und Bereitstellung mit einer Ampel je Punkt im
/// Meldungsfenster zusammen, ohne zu bauen. Entscheidungen und Lesen der .dproj liegen im Provider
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
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryPage,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageTexts,
  Atlas.IDE.BuildPipeline.Shell.Checks,
  Atlas.IDE.BuildPipeline.Shell.Delivery,
  Atlas.IDE.BuildPipeline.Shell.Settings;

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
  mInput.DeploymentKnown := TAtlasPipelineDelivery.Findings(mPage.CompileProject(mOptions), mInput.Deployment);
  mPage.ReadResources(mOptions.Project, mInput);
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
