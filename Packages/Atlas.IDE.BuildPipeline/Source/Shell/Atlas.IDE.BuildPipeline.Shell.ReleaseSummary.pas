/// <summary>Der Release-Wächter in der Projekt-Zusammenfassung: letzte Prüfung, Version und Stückliste je Konfiguration
/// und Plattform.</summary>
/// <remarks>
/// Der Release-Wächter in der Projekt-Zusammenfassung (#592, #3617): letzte Prüfung samt Befunden, Version des letzten
/// erfolgreichen Release-Builds und die geschriebene Stückliste je Konfiguration und Plattform. Ohne Ordner
/// (Zusammenfassungen aus) merkt sich nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.ReleaseSummary;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  TAtlasPipelineReleaseSummary = class
  public
    /// <summary>Version des letzten erfolgreichen Release-Builds; '' = keiner.</summary>
    class function LastVersion(const AFolder, AProject, AConfiguration, APlatform: string): string; static;
    /// <summary>Letzte Prüfung, auch ohne Befund (ACount Verstöße gegen die Regeln ARules).</summary>
    class procedure Checked(const AFolder: string; const AOptions: TAtlasReleaseOptions; ACount: Integer;
      ABlocked: Boolean; const ARules: TArray<string>); static;
    /// <summary>Version eines erfolgreichen Release-Builds merken.</summary>
    class procedure Remember(const AFolder: string; const AOptions: TAtlasReleaseOptions;
      const AVersion: string); static;
    /// <summary>Geschriebene Stückliste (#3617): Datei, Format und Zahl der Komponenten.</summary>
    class procedure RememberSbom(const AFolder: string; const AOptions: TAtlasReleaseOptions; const AFile,
      AFormat: string; AComponents: Integer); static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Summary;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasPipelineReleaseSummary.LastVersion(const AFolder, AProject, AConfiguration,
  APlatform: string): string;
var
  mSummary: TAtlasProjectSummary;
begin
  Result := '';
  if (AFolder <> '') and TAtlasProjectSummaries.Load(AFolder, AProject, mSummary) then
  begin
    Result := mSummary.Release.VersionOf(AConfiguration, APlatform);
  end;
end;

class procedure TAtlasPipelineReleaseSummary.Checked(const AFolder: string; const AOptions: TAtlasReleaseOptions;
  ACount: Integer; ABlocked: Boolean; const ARules: TArray<string>);
var
  mOptions: TAtlasReleaseOptions;
  mStamp: TDateTime;
begin
  mOptions := AOptions;
  mStamp := NowUtc;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasProjectSummaries.Update(AFolder, mOptions.Project,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Release.Known := True;
          ASummary.Release.CheckedAt := mStamp;
          ASummary.Release.Configuration := mOptions.Configuration;
          ASummary.Release.Platform := mOptions.Platform;
          ASummary.Release.Findings := ACount;
          ASummary.Release.Blocked := ABlocked;
          ASummary.Release.Rules := ARules;
        end);
    end);
end;

class procedure TAtlasPipelineReleaseSummary.Remember(const AFolder: string; const AOptions: TAtlasReleaseOptions;
  const AVersion: string);
var
  mOptions: TAtlasReleaseOptions;
  mVersion: string;
  mStamp: TDateTime;
begin
  if (AFolder = '') or (AVersion = '') then
  begin
    Exit;
  end;
  mOptions := AOptions;
  mVersion := AVersion;
  mStamp := NowUtc;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasProjectSummaries.Update(AFolder, mOptions.Project,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Release.Remember(mOptions.Configuration, mOptions.Platform, mVersion, mStamp);
        end);
    end);
end;

class procedure TAtlasPipelineReleaseSummary.RememberSbom(const AFolder: string; const AOptions: TAtlasReleaseOptions;
  const AFile, AFormat: string; AComponents: Integer);
var
  mOptions: TAtlasReleaseOptions;
  mFile, mFormat: string;
  mComponents: Integer;
  mStamp: TDateTime;
begin
  if AFolder = '' then
  begin
    Exit;
  end;
  mOptions := AOptions;
  mFile := AFile;
  mFormat := AFormat;
  mComponents := AComponents;
  mStamp := NowUtc;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasProjectSummaries.Update(AFolder, mOptions.Project,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Release.RememberSbom(mOptions.Configuration, mOptions.Platform, mFile, mFormat, mComponents,
            mStamp);
        end);
    end);
end;

end.
