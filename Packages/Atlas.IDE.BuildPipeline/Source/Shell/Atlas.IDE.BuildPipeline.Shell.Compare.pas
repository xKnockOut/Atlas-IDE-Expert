/// <summary>Vergleich eines Builds mit dem letzten erfolgreichen im Modul Build-Pipeline (Stand lesen, vergleichen,
/// merken).</summary>
/// <remarks>
/// Vergleich eines Builds mit dem letzten erfolgreichen (#2637) im Modul Build-Pipeline: liest den gemerkten Stand aus
/// der Projekt-Zusammenfassung (Abschnitt „build“, Vergleichsstände), bestimmt die Größe der Ausgabe, lässt den
/// Provider (Atlas.IDE.BuildPipeline.Pipeline.Providers.Compare) die Ansicht bauen und merkt den Stand dieses Builds.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Compare;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare;

type
  TAtlasPipelineCompare = class
  public
    /// <summary>Ansicht des Vergleichs für die Zusammenfassung eines bewerteten Builds von AProject; leer, wenn
    /// build.summary.compare aus ist, der Compiler Fehler meldete oder nichts zu vergleichen war. Merkt den Stand
    /// dieses Builds, wenn Atlas ihn als erfolgreich wertet (AVerdict.Effective).</summary>
    class function Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict): TAtlasCompareView; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Compare,
  Atlas.IDE.BuildPipeline.Shell.Settings;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Größe der Datei in Byte; 0, wenn es sie nicht gibt. Ohne sie zu öffnen: Die IDE hält die Ausgabe bei
/// einem Build oft noch.</summary>
function FileBytes(const AFileName: string): Int64;
var
  mFound: TSearchRec;
begin
  Result := 0;
  if (AFileName <> '') and (FindFirst(AFileName, faAnyFile, mFound) = 0) then
  begin
    try
      Result := mFound.Size;
    finally
      FindClose(mFound);
    end;
  end;
end;

/// <summary>Der Build, der gerade fertig ist, für den Vergleich.</summary>
function CurrentOf(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject): TAtlasCompareCurrent;
var
  mCompare: IAtlasBuildCompare;
begin
  mCompare := TAtlasBuildCompare.Create;
  Result := Default(TAtlasCompareCurrent);
  Result.Configuration := AProject.Configuration;
  Result.Platform := AProject.Platform;
  Result.Kind := mCompare.KindOf(AProject.Kind);
  Result.DurationMs := AProject.DurationMs;
  Result.OutputName := ExtractFileName(AProject.OutputFile);
  Result.OutputBytes := FileBytes(AProject.OutputFile);
  Result.Messages := AMessages;
end;

/// <summary>Schwellen aus den Einstellungen.</summary>
function LimitsOf(const ASettings: TAtlasPipelineShellValues): TAtlasCompareLimits;
begin
  Result.SizePercent := ASettings.BuildSummarySizePercent;
  Result.DurationPercent := ASettings.BuildSummaryDurationPercent;
end;

/// <summary>Letzter Build und seine Vergleichsstände aus der Zusammenfassung; leer ohne Datei.</summary>
function StoredBuild(const AFolder, AProjectFile: string): TAtlasProjectBuild;
var
  mBuild: TAtlasProjectBuild;
begin
  mBuild := TAtlasProjectBuild.Empty;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    var
      mSummary: TAtlasProjectSummary;
    begin
      if TAtlasProjectSummaries.Load(AFolder, AProjectFile, mSummary) then
      begin
        mBuild := mSummary.Build;
      end;
    end);
  Result := mBuild;
end;

/// <summary>Merkt den Stand dieses Builds als Vergleichsstand.</summary>
procedure Remember(const AFolder, AProjectFile: string; const AReference: TAtlasProjectBuildReference);
var
  mReference: TAtlasProjectBuildReference;
begin
  mReference := AReference;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasProjectSummaries.Update(AFolder, AProjectFile,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Build.Remember(mReference);
        end);
    end);
end;

{ TAtlasPipelineCompare }

class function TAtlasPipelineCompare.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict): TAtlasCompareView;
var
  mSettings: TAtlasPipelineShellValues;
  mFolder: string;
  mCurrent: TAtlasCompareCurrent;
  mCompare: IAtlasBuildCompare;
begin
  Result := Default(TAtlasCompareView);
  mSettings := TAtlasPipelineShellSettings.Current;
  mFolder := TAtlasIdeProjectSummaries.Folder;
  mCurrent := CurrentOf(AMessages, AProject);
  if not mSettings.BuildSummaryCompare or (mFolder = '') or (mCurrent.Kind = '') or not AVerdict.Succeeded then
  begin
    Exit;
  end;
  mCompare := TAtlasBuildCompare.Create;
  Result := mCompare.View(StoredBuild(mFolder, AProject.FileName), mCurrent, LimitsOf(mSettings));
  if AVerdict.Effective then
  begin
    Remember(mFolder, AProject.FileName, mCompare.Reference(mCurrent, NowUtc));
  end;
end;

end.
