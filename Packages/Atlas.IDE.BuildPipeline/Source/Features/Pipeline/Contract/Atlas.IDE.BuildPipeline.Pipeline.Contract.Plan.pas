/// <summary>Vertrag der Entscheidungen, die Läufer, Prüfung und Wächter der Build-Pipeline gemeinsam brauchen (#528,
/// #533).</summary>
/// <remarks>Umgesetzt in Atlas.IDE.BuildPipeline.Pipeline.Providers.Plan; die Shell reicht sie an das Hosting weiter.
/// </remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Plan;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Runner;

type
  /// <summary>Ablehnung von Aufträgen, Quelltextdateien, Regel-IDs und Konfiguration für „Release prüfen“.</summary>
  IAtlasBuildPipelinePlan = interface
    ['{2C447C6E-C4A8-4EA1-AA9A-6B53DB7BEB4D}']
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

end.
