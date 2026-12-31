/// <summary>Testdaten der Build-Pipeline, die die Tests der Rechnung (Internals) und die der Teilnehmer an den
/// Compile-Ereignissen (Adapters) gemeinsam brauchen.</summary>
unit Atlas.Tests.PipelineSamples;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo;

const
  /// <summary>Vorlage der IDE für das Manifest; der DPI-Modus steht dann in AppDPIAwarenessMode.</summary>
  cDefaultManifest = '$(BDS)\bin\default_app.manifest';
  /// <summary>Projektquelltext ohne Befund.</summary>
  cCleanSource = 'program Kasse;'#13#10#13#10'uses'#13#10'  Vcl.Forms;'#13#10#13#10'begin'#13#10 +
    '  Application.Initialize;'#13#10'  Application.Run;'#13#10'end.'#13#10;

/// <summary>Projekt, wie es die Compile-Ereignisse melden.</summary>
function CompileProject(const AFileName, AConfiguration, APlatform: string;
  AKind: TAtlasCompileKind): TAtlasCompileProject;
/// <summary>Problem des Servers; die Meldung ist der Code.</summary>
function Problem(ASeverity: TAtlasProblemSeverity; const ACode, ASource: string; ALine: Integer): TAtlasProblem;
/// <summary>Bekanntes SDK „ubuntu-build“, das Linux64 braucht.</summary>
function Linux64Sdk(APresent, AAssigned: Boolean): TAtlasDeliverySdk;
/// <summary>Datei, die das Programm zur Laufzeit lädt, mit der Stelle im Quelltext.</summary>
function LibraryFile(const AName: string; AOrigin: TAtlasDeliveryOrigin; const AFileName: string;
  ALine: Integer): TAtlasDeliveryFile;
/// <summary>Optionen eines sauberen Release-Builds.</summary>
function GoodOptions: TAtlasReleaseOptions;
/// <summary>Befunde des Release-Wächters als Kommaliste der Prüfungsnamen.</summary>
function Issues(const AFindings: TAtlasReleaseFindings): string;
/// <summary>Quelltextstand „main“ in Git für Release/Win64.</summary>
function SourceValues(const ACommit: string = 'abc1234'; ADirty: Boolean = False): TAtlasSourceInfoValues;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard;

function CompileProject(const AFileName, AConfiguration, APlatform: string;
  AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := AFileName;
  Result.Kind := AKind;
  Result.Configuration := AConfiguration;
  Result.Platform := APlatform;
end;

function Problem(ASeverity: TAtlasProblemSeverity; const ACode, ASource: string; ALine: Integer): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Source := ASource;
  Result.StartLine := ALine;
  Result.Message := ACode;
end;

function Linux64Sdk(APresent, AAssigned: Boolean): TAtlasDeliverySdk;
begin
  Result := Default(TAtlasDeliverySdk);
  Result.Needed := True;
  Result.Known := True;
  Result.Profile := 'ubuntu-build';
  Result.Present := APresent;
  Result.Assigned := AAssigned;
end;

function LibraryFile(const AName: string; AOrigin: TAtlasDeliveryOrigin; const AFileName: string;
  ALine: Integer): TAtlasDeliveryFile;
begin
  Result := Default(TAtlasDeliveryFile);
  Result.Name := AName;
  Result.Origin := AOrigin;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function GoodOptions: TAtlasReleaseOptions;
begin
  Result := Default(TAtlasReleaseOptions);
  Result.Project := 'C:\P\Kasse.dproj';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
  Result.Defines := ['RELEASE'];
  Result.DebugInformation := '0';
  Result.DebugInfoInExe := 'false';
  Result.StackFrames := 'false';
  Result.Assertions := 'false';
  Result.IncludeVersionInfo := 'true';
  Result.VersionKeys := 'CompanyName=Firma;FileVersion=1.2.0.0;ProductVersion=1.2';
  Result.OutputFolder := '.\$(Platform)\$(Config)';
  Result.MapFile := '3';
  Result.DpiMode := 'PerMonitorV2';
  Result.ManifestFile := cDefaultManifest;
  Result.HasDebugConfiguration := True;
  Result.DebugOutputFolder := '.\$(Platform)\$(Config)';
  Result.SourceFile := 'C:\P\Kasse.dpr';
  Result.Source := cCleanSource;
  Result.LastVersion := '1.1.0.0';
end;

function Issues(const AFindings: TAtlasReleaseFindings): string;
var
  mItem: TAtlasReleaseFinding;
begin
  Result := '';
  for mItem in AFindings do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + TAtlasReleaseGuard.cOptionNames[mItem.Issue];
  end;
end;

function SourceValues(const ACommit: string; ADirty: Boolean): TAtlasSourceInfoValues;
begin
  Result := Default(TAtlasSourceInfoValues);
  Result.Vcs := 'git';
  Result.Commit := ACommit;
  Result.Branch := 'main';
  Result.Dirty := ADirty;
  Result.Date := '2026-12-09 08:00:00';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
end;

end.
