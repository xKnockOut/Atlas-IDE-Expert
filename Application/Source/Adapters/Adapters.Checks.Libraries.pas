/// <summary>Bibliotheken eines Projekts für die Regeln zu Stückliste, Lizenzen und Schwachstellen.</summary>
/// <remarks>
/// Host-Adapter (ICheckLibraries): die Bibliotheken eines Projekts für die Regeln sbom-component-incomplete (#3614) und
/// license-not-allowed/license-review (#3615). Sie bildet die Stückliste wie --sbom (TCoreSbom.Run ohne zu schreiben);
/// Incomplete nimmt daraus die Bibliotheken, deren Version oder Lizenz weder erkannt noch in sbom.components
/// eingetragen ist, Used alle, je mit der Stufe, die sbom.licenses ihrer Lizenz gibt. Vulnerable gleicht sie für
/// component-known-vulnerability (#3616) mit OSV.dev ab, wenn sbom.vulnerabilities das erlaubt, und nimmt dazu die DLLs
/// der übrigen aktivierten Windows-Plattformen: Neben der Win64-exe liegen oft andere als neben der für Win32. Bleibt
/// dabei eine Komponente ohne neue Antwort, warnt das Protokoll (bei --check stderr), auch wenn eine alte gilt: Ein
/// Befund wäre es nicht, denn ein Ausfall soll keinen Lauf scheitern lassen, schweigen darf der Abgleich aber auch
/// nicht. Ein Objekt gehört zu einer Prüfung und bildet die Stückliste je Projekt nur einmal, auch wenn mehrere Regeln
/// fragen; die nächste Prüfung legt ein neues an und sieht so geänderte Dateien. Die Regeln selbst kennen weder Dateien noch Git: Der Arbeitsbereich reicht den Dienst über
/// TCheckServices.Libraries an sie weiter.</remarks>
unit Adapters.Checks.Libraries;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Sbom.Contract,
  Core.Sbom;

type
  /// <summary>Bibliotheken eines Projekts nach seiner Stückliste.</summary>
  TSbomCheckLibraries = class(TInterfacedObject, ICheckLibraries)
  private
    FSettings: TServerSettings;
    FHost: TCoreSbomHost;
    FLogger: ILogger;
    /// <summary>Hauptquelltext der zuletzt gebildeten Stückliste; '' = noch keine.</summary>
    FBuiltSource: string;
    /// <summary>Stückliste zu FBuiltSource; ohne Bedeutung, wenn sie sich nicht bilden ließ (FBuiltValid).</summary>
    FBuiltEntry: TCoreSbomEntry;
    FBuiltValid: Boolean;
    /// <summary>Warnt, wenn zu Komponenten von AReport keine oder nur eine alte Antwort vorliegt.</summary>
    procedure WarnMissing(const AMainSource: string; const AReport: TSbomVulnerabilityReport);
    /// <summary>Bildet die Stückliste des Projekts mit Hauptquelltext AMainSource, ohne zu schreiben; False, wenn sie
    /// sich nicht bilden lässt.</summary>
    function TryBuild(const AMainSource: string; out AEntry: TCoreSbomEntry): Boolean;
    /// <summary>Wie TryBuild, aber für denselben Hauptquelltext nur einmal gerechnet.</summary>
    function TryEntry(const AMainSource: string; out AEntry: TCoreSbomEntry): Boolean;
  public
    /// <summary>Bibliotheken mit den Einstellungen ASettings über den Zugang AHost; ALogger bekommt Komponenten ohne
    /// Antwort von OSV.dev (nil = niemand).</summary>
    constructor Create(const ASettings: TServerSettings; const AHost: TCoreSbomHost; const ALogger: ILogger = nil);
    /// <inheritdoc/>
    function Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
    /// <inheritdoc/>
    function Used(const AMainSource: string): TArray<TCheckLibrary>;
    /// <inheritdoc/>
    function Vulnerable(const AMainSource: string): TArray<TSbomComponentCheck>;
    /// <inheritdoc/>
    function Fingerprint: string;
  end;

implementation

uses
  Atlas.Common.Licenses.Policy,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.LicenseNotes,
  Atlas.Common.Sbom.Vulnerabilities,
  Core.Sbom.Vulnerabilities,
  Atlas.Common.Sbom.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen.</summary>
  TCoreSbomLibrariesText = (Unanswered, Outdated);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TCoreSbomLibrariesText] of TAtlasText = (
    (De: '%s: %d Komponente(n) nicht mit OSV.dev abgeglichen: %s';
     En: '%s: %d component(s) not compared with OSV.dev: %s'),
    (De: '%s: %d Komponente(n) nur mit einer alten Antwort von OSV.dev abgeglichen: %s';
     En: '%s: %d component(s) only compared with an old answer of OSV.dev: %s'));

{ TSbomCheckLibraries }

constructor TSbomCheckLibraries.Create(const ASettings: TServerSettings; const AHost: TCoreSbomHost;
  const ALogger: ILogger);
begin
  inherited Create;
  FSettings := ASettings;
  FHost := AHost;
  FLogger := ALogger;
end;

/// <summary>Die Bibliothek der Stückliste als Eintrag für die Regeln, mit der Stufe nach sbom.licenses.</summary>
function LibraryOf(const AComponent: TSbomComponent; const ADeny, AReview: TArray<string>): TCheckLibrary;
begin
  Result := Default(TCheckLibrary);
  Result.Name := AComponent.Name;
  Result.Folder := AComponent.Folder;
  Result.UnitCount := AComponent.UnitCount;
  Result.Version := AComponent.Version;
  Result.License := AComponent.LicenseId;
  Result.LicenseFile := TSbomLicenseNotes.LicenseFileOf(AComponent.Notes);
  Result.Verdict := TLicensePolicy.Decide(AComponent.LicenseId, ADeny, AReview);
end;

function TSbomCheckLibraries.TryBuild(const AMainSource: string; out AEntry: TCoreSbomEntry): Boolean;
var
  mRequest: TCoreSbomRequest;
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
begin
  AEntry := Default(TCoreSbomEntry);
  mRequest := Default(TCoreSbomRequest);
  mRequest.Target := AMainSource;
  mRequest.DryRun := True;
  Result := TCoreSbom.Run(mRequest, FSettings, FHost, mEntries, mError) and (Length(mEntries) > 0);
  if Result then
  begin
    AEntry := mEntries[0];
  end;
end;

function TSbomCheckLibraries.TryEntry(const AMainSource: string; out AEntry: TCoreSbomEntry): Boolean;
begin
  if (FBuiltSource = '') or (FBuiltSource <> AMainSource) then
  begin
    FBuiltValid := TryBuild(AMainSource, FBuiltEntry);
    FBuiltSource := AMainSource;
  end;
  AEntry := FBuiltEntry;
  Result := FBuiltValid;
end;

function TSbomCheckLibraries.Used(const AMainSource: string): TArray<TCheckLibrary>;
var
  mEntry: TCoreSbomEntry;
  mComponent: TSbomComponent;
begin
  Result := nil;
  if not TryEntry(AMainSource, mEntry) then
  begin
    Exit;
  end;
  for mComponent in mEntry.Document.Components do
  begin
    if mComponent.Kind = TSbomComponentKind.Library_ then
    begin
      Result := Result +
        [LibraryOf(mComponent, TSbomSettings.From(FSettings).LicenseDeny, TSbomSettings.From(FSettings).LicenseReview)];
    end;
  end;
end;

function TSbomCheckLibraries.Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
var
  mLibrary: TCheckLibrary;
begin
  Result := nil;
  for mLibrary in Used(AMainSource) do
  begin
    if (mLibrary.Version = '') or (mLibrary.License = '') then
    begin
      Result := Result + [mLibrary];
    end;
  end;
end;

procedure TSbomCheckLibraries.WarnMissing(const AMainSource: string; const AReport: TSbomVulnerabilityReport);
var
  mText: TCoreSbomLibrariesText;
  mCount: Integer;
begin
  mText := TCoreSbomLibrariesText.Unanswered;
  mCount := AReport.Unanswered;
  if mCount = 0 then
  begin
    mText := TCoreSbomLibrariesText.Outdated;
    mCount := AReport.Outdated;
  end;
  // Ohne Netzzugriff (MCP, Editor) fehlt eine Antwort mit Absicht.
  if (FHost.Http <> nil) and (FLogger <> nil) and (mCount > 0) then
  begin
    FLogger.Warning(cTexts[mText].Fmt([ExtractFileName(AMainSource), mCount,
      TSbomVulnerabilities.MissingText(AReport)]));
  end;
end;

function TSbomCheckLibraries.Vulnerable(const AMainSource: string): TArray<TSbomComponentCheck>;
var
  mEntry: TCoreSbomEntry;
  mReport: TSbomVulnerabilityReport;
begin
  Result := nil;
  if (TSbomSettings.From(FSettings).Vulnerabilities = TSbomVulnerabilitySource.Off) or
    not TryEntry(AMainSource, mEntry) then
  begin
    Exit;
  end;
  mEntry.Document.Components := mEntry.Document.Components +
    TCoreSbom.LibrariesOfOtherPlatforms(mEntry.ProjectFile, mEntry.Document, FSettings, FHost);
  mReport := TCoreSbomVulnerabilities.Check(mEntry.Document, FSettings, FHost,
    TCoreSbomVulnerabilities.cCheckTimeoutSeconds);
  WarnMissing(AMainSource, mReport);
  Result := TSbomVulnerabilities.Findings(mReport);
end;

function TSbomCheckLibraries.Fingerprint: string;
var
  mComponent: TSbomComponentSetting;
begin
  Result := '';
  for mComponent in TSbomSettings.From(FSettings).Components do
  begin
    Result := Result + string.Join('|', TArray<string>.Create(mComponent.Match, mComponent.Name, mComponent.Version,
      mComponent.License, mComponent.Supplier, mComponent.Purl)) + #10;
  end;
  Result := Result + string.Join(',', TSbomSettings.From(FSettings).LicenseDeny) + #10 +
    string.Join(',', TSbomSettings.From(FSettings).LicenseReview);
end;

initialization
  TAtlasTextTables.Add('Adapters.Checks.Libraries', cTexts);

end.
