/// <summary>Stückliste (SBOM) im Release-Wächter: Befunde vor dem Build, Schreiben nach einem erfolgreichen
/// Release-Build.</summary>
/// <remarks>
/// Stückliste (SBOM) im Release-Wächter (#3617): Vor dem Build holt die Shell die Befunde (Bibliothek ohne Version oder
/// Lizenz, Lizenz nach sbom.licenses.deny/review) beim Server und trägt sie in die Optionen des Projekts ein; die
/// Prüfung sbom (Regel release-sbom) entscheidet im Wächter. Nach einem erfolgreichen Release-Build schreibt der Server
/// die Stückliste neben die exe, im Hintergrund, und die Projekt-Zusammenfassung merkt Datei, Format und Zahl der
/// Komponenten. Die Abfrage liegt in Pipeline.Providers.Sbom, die Texte in Pipeline.Hosting.ReleaseGuard. Ohne
/// laufenden Server entfällt beides mit einem Hinweis je Sitzung (Atlas startet ihn dafür nicht, #874); antwortet ein
/// laufender Server nicht, meldet der Wächter „Stückliste nicht geprüft“ bei jedem Build. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.BuildPipeline.Shell.Sbom;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  TAtlasPipelineSbom = class
  public
    /// <summary>Merkt das Modul, dessen Bereich die Antwort des Servers im Hintergrund sichert.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Vergisst den Bereich des Moduls; danach sichert keine Antwort des Servers mehr etwas.</summary>
    class procedure Stop; static;
    /// <summary>Trägt die Befunde der Stückliste in AOptions ein, wenn build.sbom an und die Prüfung sbom an ist;
    /// AOptions nennt Projekt (.dproj), Konfiguration und Plattform.</summary>
    class procedure Apply(var AOptions: TAtlasReleaseOptions); static;
    /// <summary>Schreibt die Stückliste nach einem erfolgreichen Release-Build im Hintergrund und merkt sie in der
    /// Projekt-Zusammenfassung unter AFolder (leer = nicht merken).</summary>
    class procedure AfterRelease(const AFolder: string; const AOptions: TAtlasReleaseOptions); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Sbom,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Sbom,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Shell.ReleaseSummary,
  Atlas.IDE.BuildPipeline.Shell.Settings;

var
  GScope: IAtlasModuleScope;
  /// <summary>Hinweis „kein Server“ ist in dieser Sitzung schon gekommen.</summary>
  GNoServerNoticed: Boolean;

/// <summary>Abfrage der Stückliste über die laufende Sitzung.</summary>
function NewServer: IAtlasSbomServer;
begin
  Result := TAtlasSbomServer.Create(TAtlasIdeHost.RunningSession);
end;

function TargetOf(const AOptions: TAtlasReleaseOptions): TAtlasSbomTarget;
begin
  Result := Default(TAtlasSbomTarget);
  Result.Project := AOptions.Project;
  Result.Configuration := AOptions.Configuration;
  Result.Platform := AOptions.Platform;
  Result.Format := TAtlasBuildPipelineSettings.NormalizedSbomFormat(TAtlasSettings.Current.ReleaseSbomFormat);
end;

/// <summary>Meldung und Zusammenfassung zur Antwort des Servers nach dem Schreiben.</summary>
procedure Written(const AFolder: string; const AOptions: TAtlasReleaseOptions; const AText: string);
var
  mServer: IAtlasSbomServer;
  mAnswer: TAtlasSbomAnswer;
begin
  mServer := NewServer;
  if not mServer.AnswerOfText(AText, mAnswer) then
  begin
    TAtlasIdeReleaseGuard.NotifySbomFailed(ExtractFileName(AOptions.Project));
  end
  else if mAnswer.Written then
  begin
    TAtlasIdeReleaseGuard.NotifySbomWritten(mAnswer.FileName, mAnswer.Components, mAnswer.Format);
    TAtlasPipelineReleaseSummary.RememberSbom(AFolder, AOptions, mAnswer.FileName, mAnswer.Format,
      mAnswer.Components);
  end
  else
  begin
    TAtlasIdeReleaseGuard.NotifySbomFailed(ExtractFileName(AOptions.Project));
  end;
end;

/// <summary>Hinweis, dass der Server fehlt, einmal je Sitzung.</summary>
procedure NoticeNoServer;
begin
  if not GNoServerNoticed then
  begin
    GNoServerNoticed := True;
    TAtlasIdeReleaseGuard.NotifySbomNoServer;
  end;
end;

class procedure TAtlasPipelineSbom.Start(const AScope: IAtlasModuleScope);
begin
  GScope := AScope;
end;

class procedure TAtlasPipelineSbom.Stop;
begin
  GScope := nil;
end;

class procedure TAtlasPipelineSbom.Apply(var AOptions: TAtlasReleaseOptions);
var
  mSettings: TAtlasPipelineShellValues;
  mServer: IAtlasSbomServer;
begin
  AOptions.SbomProblems := nil;
  mSettings := TAtlasPipelineShellSettings.Current;
  if not TAtlasBuildPipelineSettings.SbomIsOn(mSettings.ReleaseSbom) or
    not TAtlasReleaseChecks.Parse(mSettings.ReleaseChecks).Items[TAtlasReleaseCheck.Sbom].Enabled then
  begin
    Exit;
  end;
  if TAtlasIdeHost.RunningSession = nil then
  begin
    NoticeNoServer;
    Exit;
  end;
  mServer := NewServer;
  AOptions.SbomProblems := mServer.Problems(TargetOf(AOptions));
end;

class procedure TAtlasPipelineSbom.AfterRelease(const AFolder: string; const AOptions: TAtlasReleaseOptions);
var
  mOptions: TAtlasReleaseOptions;
  mFolder: string;
  mServer: IAtlasSbomServer;
begin
  if not TAtlasBuildPipelineSettings.SbomIsOn(TAtlasPipelineShellSettings.Current.ReleaseSbom) then
  begin
    Exit;
  end;
  mOptions := AOptions;
  mFolder := AFolder;
  mServer := NewServer;
  // Ohne Bereich (Modul abgemeldet) oder ohne Server gibt es nichts zu schreiben.
  if (GScope = nil) or not TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build,
    TAtlasSbomServer.cCommand, mServer.ArgumentsJson(TargetOf(mOptions), True), TAtlasSbomServer.cWriteTimeoutMs,
    procedure(AText: string)
    begin
      Written(mFolder, mOptions, AText);
    end) then
  begin
    NoticeNoServer;
  end;
end;

end.
