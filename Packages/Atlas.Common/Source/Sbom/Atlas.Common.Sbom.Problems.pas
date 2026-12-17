/// <summary>Prüft die Bibliotheken einer Stückliste für einen Release-Build (#3617): fehlende Version, fehlende Lizenz
/// und Stufe nach sbom.licenses.</summary>
/// <remarks>
/// Was an den Bibliotheken einer Stückliste für einen Release-Build fehlt oder nicht erlaubt ist (#3617): fehlende
/// Version, fehlende Lizenz und die Stufe, die sbom.licenses.deny und .review (#3615) der Lizenz geben. Dieselben
/// Maßstäbe wie die Regeln sbom-component-incomplete (#3614), license-not-allowed und license-review, aber für das
/// ganze Projekt auf einmal, ohne Datei und Zeile (die kennt der Aufrufer). Nur Bibliotheken zählen, nicht die
/// Installation und nicht die Laufzeitdateien.</remarks>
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
  end;

implementation

uses
  Atlas.Common.Licenses.Contract,
  Atlas.Common.Licenses.Policy;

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

end.
