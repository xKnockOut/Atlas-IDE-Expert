/// <summary>Entscheidungen der Build-Pipeline in der IDE (Läufer, Prüfung, Wächter), ohne VCL und Open Tools API
/// (#528, #533).</summary>
/// <remarks>Die Shell reicht sie an Läufer, Prüfung und Wächter (Atlas.IDE.BuildPipeline.Pipeline.Hosting.*) weiter:
/// - Ob ein Auftrag von außen abgelehnt wird (eigener Build läuft, fremder Build, Debugger, Art des Builds) und warum.
/// - Welche Dateien der Wächter als Quelltext zählt.
/// - Regel-IDs ohne Doppelte und welche Konfiguration der Befehl „Release prüfen“ nimmt.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.Plan;

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Runner,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Plan;

type
  TAtlasBuildPipelinePlan = class(TInterfacedObject, IAtlasBuildPipelinePlan)
  public
    /// <summary>Grund der Ablehnung in dieser Reihenfolge: eigener Auftrag, fremder Build, Debugger, Art.</summary>
    function Refusal(ABusy, AForeignBuild, ADebugging: Boolean; AKind: TAtlasCompileKind): TAtlasBuildRefusal;
    /// <summary>Zählt der Wächter AFileName als Quelltext (.pas, .dpr, .dpk)?</summary>
    function IsPascalFile(const AFileName: string): Boolean;
    /// <summary>ARules ohne Doppelte, in der Reihenfolge des ersten Auftretens.</summary>
    function UniqueRules(const ARules: TArray<string>): TArray<string>;
    /// <summary>Konfiguration für „Release prüfen“: ACurrent, wenn Release (AIsRelease); sonst AReleaseName unter
    /// AConfigurations, sonst die erste Release-Konfiguration; '' ohne.</summary>
    function CheckConfiguration(const ACurrent: string; const AConfigurations: TArray<string>;
      const AReleaseName: string; const AIsRelease: TFunc<string, Boolean>): string;
  end;

implementation

uses
  Atlas.Text.Names;

{ TAtlasBuildPipelinePlan }

function TAtlasBuildPipelinePlan.Refusal(ABusy, AForeignBuild, ADebugging: Boolean;
  AKind: TAtlasCompileKind): TAtlasBuildRefusal;
begin
  if ABusy then
  begin
    Result := TAtlasBuildRefusal.Busy;
  end
  else if AForeignBuild then
  begin
    Result := TAtlasBuildRefusal.ForeignBuild;
  end
  else if ADebugging then
  begin
    Result := TAtlasBuildRefusal.Debugging;
  end
  else if not (AKind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build, TAtlasCompileKind.Check]) then
  begin
    Result := TAtlasBuildRefusal.Kind;
  end
  else
  begin
    Result := TAtlasBuildRefusal.None;
  end;
end;

function TAtlasBuildPipelinePlan.IsPascalFile(const AFileName: string): Boolean;
begin
  Result := TTextNames.IsPascalFile(AFileName);
end;

function TAtlasBuildPipelinePlan.UniqueRules(const ARules: TArray<string>): TArray<string>;
var
  mRule, mKnown: string;
  mSeen: Boolean;
begin
  Result := nil;
  for mRule in ARules do
  begin
    mSeen := False;
    for mKnown in Result do
    begin
      if mKnown = mRule then
      begin
        mSeen := True;
      end;
    end;
    if not mSeen then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

function TAtlasBuildPipelinePlan.CheckConfiguration(const ACurrent: string;
  const AConfigurations: TArray<string>; const AReleaseName: string; const AIsRelease: TFunc<string, Boolean>): string;
var
  mName: string;
begin
  if AIsRelease(ACurrent) then
  begin
    Exit(ACurrent);
  end;
  for mName in AConfigurations do
  begin
    if SameText(mName, AReleaseName) then
    begin
      Exit(mName);
    end;
  end;
  for mName in AConfigurations do
  begin
    if AIsRelease(mName) then
    begin
      Exit(mName);
    end;
  end;
  Result := '';
end;

end.
