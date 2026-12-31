/// <summary>Abgleich der Stücklisten mit OSV.dev nach den Einstellungen des Projekts.</summary>
/// <remarks>
/// Host-Rolle Core: Abgleich der Stückliste mit OSV.dev (#3616), gemeinsam für --sbom, get_sbom, atlas.server.sbom und
/// die Regel component-known-vulnerability. Er läuft nur mit sbom.vulnerabilities osv (oder --vulnerabilities osv);
/// sonst entsteht weder ein Netzzugriff noch ein Zwischenspeicher. Was hinausgeht, steht in Atlas.Common.Sbom.Internals.Osv.
/// </remarks>
unit Core.Sbom.Vulnerabilities;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Core.Sbom;

type
  /// <summary>Abgleich mit OSV.dev nach den Einstellungen, für alle Wege zur Stückliste.</summary>
  TCoreSbomVulnerabilities = class
  public
    const
      /// <summary>Zeitlimit, wenn jemand auf den Bericht wartet (--sbom, get_sbom).</summary>
      cReportTimeoutSeconds = 20;
      /// <summary>Zeitlimit in der Prüfung: Sie soll ohne Netz nicht stehen bleiben.</summary>
      cCheckTimeoutSeconds = 5;
      /// <summary>Zeitlimit im Release-Wächter: Die IDE wartet auf atlas.server.sbom vor dem Build 5 Sekunden.
      /// </summary>
      cGuardTimeoutSeconds = 2;
  public
    /// <summary>Abgleich von ADocument mit den Einstellungen ASettings; Done = False, wenn er ausgeschaltet ist.
    /// ATimeoutSeconds gilt für alle Anfragen zusammen. Was der Lauf erfährt, merkt der Zwischenspeicher: Der nächste
    /// fragt nur noch den Rest.</summary>
    class function Check(const ADocument: TSbomDocument; const ASettings: TServerSettings;
      const AHost: TCoreSbomHost; ATimeoutSeconds: Integer): TSbomVulnerabilityReport; static;
    /// <summary>Setzt Vulnerabilities je Eintrag von AEntries (Zeitlimit cReportTimeoutSeconds).</summary>
    class procedure Apply(const ASettings: TServerSettings; const AHost: TCoreSbomHost;
      var AEntries: TArray<TCoreSbomEntry>); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Vulnerabilities,
  Atlas.Common.Sbom.Settings;

{ TCoreSbomVulnerabilities }

class function TCoreSbomVulnerabilities.Check(const ADocument: TSbomDocument; const ASettings: TServerSettings;
  const AHost: TCoreSbomHost; ATimeoutSeconds: Integer): TSbomVulnerabilityReport;
var
  mOptions: TSbomCheckOptions;
begin
  Result := Default(TSbomVulnerabilityReport);
  if TSbomSettings.From(ASettings).Vulnerabilities = TSbomVulnerabilitySource.Off then
  begin
    Exit;
  end;
  mOptions := Default(TSbomCheckOptions);
  mOptions.Http := AHost.Http;
  if Assigned(AHost.Cache) then
  begin
    mOptions.Cache := AHost.Cache();
  end;
  mOptions.LimitMs := ATimeoutSeconds * MSecsPerSec;
  mOptions.CacheHours := TSbomSettings.From(ASettings).VulnerabilityCacheHours;
  mOptions.Now := AHost.UtcNow;
  mOptions.KnownLibraries := TSbomSettings.From(ASettings).KnownLibraries;
  Result := TSbomVulnerabilities.Check(ADocument, mOptions);
end;

class procedure TCoreSbomVulnerabilities.Apply(const ASettings: TServerSettings; const AHost: TCoreSbomHost;
  var AEntries: TArray<TCoreSbomEntry>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AEntries) do
  begin
    AEntries[mIndex].Vulnerabilities := Check(AEntries[mIndex].Document, ASettings, AHost, cReportTimeoutSeconds);
  end;
end;

end.
