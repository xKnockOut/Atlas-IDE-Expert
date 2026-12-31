unit Atlas.IDE.Welcome.Page.Setup.TestSupport;

// Zustand und Befunde eines Projekts für die Tests der Karte „Einrichten“.

interface

uses
  Atlas.Plugin.Projects.Setup,
  Atlas.Plugin.Projects.Summary;

/// <summary>Zustand des Beispielprojekts: Konfiguration und Baseline vorhanden, zuletzt ohne Befund geprüft.</summary>
function Facts(AConfig, ABaseline, AClean: Boolean): TAtlasSetupFacts;

/// <summary>Befund AName in AFile, Zeile ALine, ACount-mal.</summary>
function Finding(const AName, AFile: string; ALine, ACount: Integer): TAtlasSetupFinding;

implementation

function Facts(AConfig, ABaseline, AClean: Boolean): TAtlasSetupFacts;
begin
  Result := Default(TAtlasSetupFacts);
  Result.Project := 'C:\Projekte\XmlInspector\XmlInspector.dproj';
  Result.ConfigExists := AConfig;
  Result.BaselineExists := ABaseline;
  Result.Setup := TAtlasProjectSetup.Empty;
  Result.Setup.Checked := AClean;
end;

function Finding(const AName, AFile: string; ALine, ACount: Integer): TAtlasSetupFinding;
begin
  Result := Default(TAtlasSetupFinding);
  Result.Name := AName;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Count := ACount;
end;

end.
