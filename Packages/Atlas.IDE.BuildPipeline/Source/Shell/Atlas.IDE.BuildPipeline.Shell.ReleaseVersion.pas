/// <summary>Version laut build.releaseVersionSource für den Release-Wächter in der IDE abfragen und
/// eintragen.</summary>
/// <remarks>
/// Version laut build.releaseVersionSource für den Release-Wächter (#2642) in der IDE: Die Shell fragt die Quelle ab
/// (Konstante beim Server, Tag aus der Projekt-Zusammenfassung) und trägt das Ergebnis in die Optionen des Projekts
/// ein. Die Entscheidung liegt in Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseVersion, die Abfrage in
/// ….Pipeline.Providers.ReleaseConstant, die Texte in ….Pipeline.Hosting.ReleaseVersionTexts. Ohne Quelle oder bei
/// abgeschalteter Prüfung versionMatches fragt sie nichts. Lässt sich die Version nicht bestimmen, prüft versionMatches
/// nichts und ein Hinweis steht einmal je Sitzung und Grund im Meldungsfenster. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.ReleaseVersion;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  TAtlasPipelineReleaseVersion = class
  public
    /// <summary>Trägt die Version der Quelle in AOptions (ExpectedVersion mit Herkunft) ein, wenn sie sich bestimmen
    /// lässt; AProjectFile ist die .dproj des Projekts.</summary>
    class procedure Apply(const AProjectFile: string; var AOptions: TAtlasReleaseOptions); static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseConstant,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseVersion,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseVersionTexts,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.Settings;

var
  /// <summary>Gemeldete Gründe dieser Sitzung (Quelle und Grund).</summary>
  GNoticed: TArray<string>;

/// <summary>Meldet den Grund einmal je Sitzung.</summary>
procedure NoticeOnce(const ASource, AReason: string);
var
  mKey: string;
begin
  mKey := ASource + #9 + AReason;
  if MatchStr(mKey, GNoticed) then
  begin
    Exit;
  end;
  GNoticed := GNoticed + [mKey];
  TAtlasIdeReleaseGuard.NotifyVersionSource(ASource, AReason);
end;

/// <summary>Abfragen für das Projekt AProjectFile: Konstante beim laufenden Server, Tag aus der
/// Projekt-Zusammenfassung.</summary>
function LookupsFor(const AProjectFile: string): TAtlasVersionLookups;
var
  mFile: string;
  mConstant: IAtlasReleaseConstant;
  mVersions: IAtlasReleaseVersions;
begin
  mFile := AProjectFile;
  mVersions := TAtlasReleaseVersion.Create;
  Result := Default(TAtlasVersionLookups);
  mConstant := TAtlasReleaseConstant.Create(TAtlasIdeHost.RunningSession);
  Result.Constant := mConstant.Lookup();
  Result.Tag :=
    function(out AName: string): Boolean
    begin
      AName := mVersions.TagOf(TAtlasPipelineGateLevel.Vcs(mFile));
      Result := AName <> '';
    end;
end;

class procedure TAtlasPipelineReleaseVersion.Apply(const AProjectFile: string; var AOptions: TAtlasReleaseOptions);
var
  mSettings: TAtlasPipelineShellValues;
  mResolved: TAtlasResolvedVersion;
  mVersions: IAtlasReleaseVersions;
begin
  mSettings := TAtlasPipelineShellSettings.Current;
  if (Trim(mSettings.ReleaseVersionSource) = '') or
    not TAtlasReleaseChecks.Parse(mSettings.ReleaseChecks).Items[TAtlasReleaseCheck.VersionMatches].Enabled then
  begin
    Exit;
  end;
  mVersions := TAtlasReleaseVersion.Create;
  mResolved := mVersions.Resolve(mSettings.ReleaseVersionSource, LookupsFor(AProjectFile));
  if mResolved.Problem = TAtlasVersionProblem.None then
  begin
    AOptions.ExpectedVersion := mResolved.Version;
    AOptions.ExpectedVersionOrigin := TAtlasReleaseVersionTexts.OriginText(mResolved);
  end
  else if mResolved.Problem <> TAtlasVersionProblem.NoSource then
  begin
    NoticeOnce(Trim(mSettings.ReleaseVersionSource), TAtlasReleaseVersionTexts.ProblemText(mResolved));
  end;
end;

end.
