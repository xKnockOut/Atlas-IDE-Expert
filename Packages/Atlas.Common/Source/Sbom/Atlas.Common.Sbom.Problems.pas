/// <summary>Prüft eine Stückliste für einen Release-Build (#3617): fehlende Version, fehlende Lizenz, Stufe nach
/// sbom.licenses, bekannte Schwachstellen.</summary>
/// <remarks>
/// Was an den Bibliotheken einer Stückliste für einen Release-Build fehlt oder nicht erlaubt ist (#3617): fehlende
/// Version, fehlende Lizenz und die Stufe, die sbom.licenses.deny und .review (#3615) der Lizenz geben. Dieselben
/// Maßstäbe wie die Regeln sbom-component-incomplete (#3614), license-not-allowed und license-review, aber für das
/// ganze Projekt auf einmal, ohne Datei und Zeile (die kennt der Aufrufer). Nur Bibliotheken zählen, nicht die
/// Installation und nicht die Laufzeitdateien. Dazu das Ergebnis des Abgleichs mit OSV.dev (#3616, wie die Regel
/// component-known-vulnerability): Hier zählen auch die Laufzeitdateien.</remarks>
unit Atlas.Common.Sbom.Problems;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomProblems = class
  public
    /// <summary>Befunde der Bibliotheken von ADocument in der Reihenfolge der Komponenten: je Bibliothek zuerst
    /// Version, dann Lizenz (fehlt sie) oder ihre Stufe nach ADeny und AReview.</summary>
    class function Find(const ADocument: TSbomDocument; const ADeny, AReview: TArray<string>):
      TArray<TSbomProblem>; static;
    /// <summary>Befunde des Abgleichs AReport (#3616): je Komponente mit Schwachstellen oder ohne Updates einer, am
    /// Ende einmal der Grund, wenn eine ohne Antwort blieb oder nur eine alte hat. Ohne Abgleich nil.</summary>
    class function OfVulnerabilities(const AReport: TSbomVulnerabilityReport): TArray<TSbomProblem>; static;
  end;

implementation

uses
  Atlas.Common.Licenses.Contract,
  Atlas.Common.Licenses.Policy,
  Atlas.Common.Sbom.Vulnerabilities;

function ProblemOf(AKind: TSbomProblemKind; const AComponent: TSbomComponent): TSbomProblem;
begin
  Result := Default(TSbomProblem);
  Result.Kind := AKind;
  Result.Component := AComponent.Name;
  Result.Folder := AComponent.Folder;
  Result.License := AComponent.LicenseId;
end;

/// <summary>Der Befund zur Lizenz von AComponent; ohne Befund Result.Component = ''.</summary>
function LicenseProblem(const AComponent: TSbomComponent; const ADeny, AReview: TArray<string>): TSbomProblem;
var
  mVerdict: TLicenseVerdict;
begin
  Result := Default(TSbomProblem);
  if AComponent.LicenseId = '' then
  begin
    Result := ProblemOf(TSbomProblemKind.LicenseMissing, AComponent);
    Exit;
  end;
  mVerdict := TLicensePolicy.Decide(AComponent.LicenseId, ADeny, AReview);
  if mVerdict.Level = TLicenseLevel.Allowed then
  begin
    Exit;
  end;
  if mVerdict.Level = TLicenseLevel.Denied then
  begin
    Result := ProblemOf(TSbomProblemKind.LicenseDenied, AComponent);
  end
  else
  begin
    Result := ProblemOf(TSbomProblemKind.LicenseReview, AComponent);
  end;
  Result.LicenseId := mVerdict.Id;
  Result.Pattern := mVerdict.Pattern;
end;

{ TSbomProblems }

class function TSbomProblems.Find(const ADocument: TSbomDocument; const ADeny, AReview: TArray<string>):
  TArray<TSbomProblem>;
var
  mComponent: TSbomComponent;
  mProblem: TSbomProblem;
begin
  Result := nil;
  for mComponent in ADocument.Components do
  begin
    if mComponent.Kind <> TSbomComponentKind.Library_ then
    begin
      Continue;
    end;
    if mComponent.Version = '' then
    begin
      Result := Result + [ProblemOf(TSbomProblemKind.VersionMissing, mComponent)];
    end;
    mProblem := LicenseProblem(mComponent, ADeny, AReview);
    if mProblem.Component <> '' then
    begin
      Result := Result + [mProblem];
    end;
  end;
end;

class function TSbomProblems.OfVulnerabilities(const AReport: TSbomVulnerabilityReport): TArray<TSbomProblem>;
var
  mCheck: TSbomComponentCheck;
  mProblem: TSbomProblem;
  mMissing: string;
begin
  Result := nil;
  for mCheck in TSbomVulnerabilities.Findings(AReport) do
  begin
    mProblem := Default(TSbomProblem);
    mProblem.Kind := TSbomProblemKind.Vulnerability;
    mProblem.Component := mCheck.Component;
    mProblem.LoadedBy := mCheck.LoadedBy;
    if mCheck.LoadedBy = '' then
    begin
      mProblem.Folder := mCheck.Place;
    end;
    mProblem.Detail := TSbomVulnerabilities.FindingText(mCheck);
    Result := Result + [mProblem];
  end;
  mMissing := TSbomVulnerabilities.MissingText(AReport);
  if mMissing <> '' then
  begin
    mProblem := Default(TSbomProblem);
    mProblem.Kind := TSbomProblemKind.VulnerabilitiesUnchecked;
    mProblem.Detail := mMissing;
    Result := Result + [mProblem];
  end;
end;

end.
