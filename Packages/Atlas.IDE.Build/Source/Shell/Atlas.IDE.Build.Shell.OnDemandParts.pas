unit Atlas.IDE.Build.Shell.OnDemandParts;

// Teile der Build-Werkzeuge, die nur Befehle auf Abruf bedienen und keinen eigenen Schalter brauchen: Projektoptionen
// vergleichen (#525), Projektänderungen (#561) und Laufzeitdateien (#573). Jeder Teil läuft ab der Stufe Safe (nicht
// minimal); Start reicht den Scope des Moduls herein, Stop nimmt die Dienste zurück.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.FeatureParts;

type
  TAtlasBuildShellOnDemandParts = class
  public
    /// <summary>Die Teile; AScope liefert den Scope des Moduls, sobald ein Teil startet.</summary>
    class function Parts(const AScope: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>; static;
  end;

implementation

uses
  Atlas.IDE.Build.Shell.ProjectOptions,
  Atlas.IDE.Build.Shell.ProjectChanges,
  Atlas.IDE.Build.Shell.RuntimeFiles;

function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

{ TAtlasBuildShellOnDemandParts }

class function TAtlasBuildShellOnDemandParts.Parts(const AScope: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Projektoptionen vergleichen (#525): Befehl auf Abruf, nur die Dienste; kein Zeitgeber, kein Schalter nötig.
    TAtlasFeaturePart.When('ProjectOptions', NotMinimal, TAtlasBuildShellProjectOptions.Started,
      procedure
      begin
        TAtlasBuildShellProjectOptions.Start(AScope());
      end, TAtlasBuildShellProjectOptions.Stop),
    // Projektänderungen (#561): Befehl auf Abruf; der Teil hält nur beim Öffnen den Stand der Projekte fest.
    TAtlasFeaturePart.When('ProjectChanges', NotMinimal, TAtlasBuildShellProjectChanges.Started,
      procedure
      begin
        TAtlasBuildShellProjectChanges.Start(AScope());
      end, TAtlasBuildShellProjectChanges.Stop),
    // Laufzeitdateien (#573): Befehl auf Abruf; der Teilnehmer an den Compile-Ereignissen prüft die Einstellung
    // build.runtimeFilesAfterRelease bei jedem Build.
    TAtlasFeaturePart.When('RuntimeFiles', NotMinimal, TAtlasBuildShellRuntimeFiles.Started,
      procedure
      begin
        TAtlasBuildShellRuntimeFiles.Start(AScope());
      end, TAtlasBuildShellRuntimeFiles.Stop)];
end;

end.
