/// <summary>Bibliotheken eines Projekts für die Regeln zu Stückliste und Lizenzen.</summary>
/// <remarks>
/// Host-Rolle Core: die Bibliotheken eines Projekts für die Regeln sbom-component-incomplete (#3614) und
/// license-not-allowed/license-review (#3615). Sie bildet die Stückliste wie --sbom (TCoreSbom.Run ohne zu schreiben);
/// Incomplete nimmt daraus die Bibliotheken, deren Version oder Lizenz weder erkannt noch in sbom.components
/// eingetragen ist, Used alle, je mit der Stufe, die sbom.licenses ihrer Lizenz gibt. Die Regeln selbst kennen weder
/// Dateien noch Git: Der Arbeitsbereich reicht den Dienst über TCheckServices.Libraries an sie weiter.</remarks>
unit Core.Sbom.Libraries;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Checks.Contract,
  Core.Sbom;

type
  TCoreSbomLibraries = class(TInterfacedObject, ICheckLibraries)
  private
    FSettings: TServerSettings;
    FHost: TCoreSbomHost;
  public
    /// <summary>Bibliotheken mit den Einstellungen ASettings über den Zugang AHost.</summary>
    constructor Create(const ASettings: TServerSettings; const AHost: TCoreSbomHost);
    /// <inheritdoc/>
    function Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
    /// <inheritdoc/>
    function Used(const AMainSource: string): TArray<TCheckLibrary>;
    /// <inheritdoc/>
    function Fingerprint: string;
  end;

implementation

uses
  Atlas.Common.Licenses.Policy,
  Atlas.Common.Sbom.Contract;

{ TCoreSbomLibraries }

constructor TCoreSbomLibraries.Create(const ASettings: TServerSettings; const AHost: TCoreSbomHost);
begin
  inherited Create;
  FSettings := ASettings;
  FHost := AHost;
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
  Result.LicenseFile := TSbomNotes.LicenseFileOf(AComponent.Notes);
  Result.Verdict := TLicensePolicy.Decide(AComponent.LicenseId, ADeny, AReview);
end;

function TCoreSbomLibraries.Used(const AMainSource: string): TArray<TCheckLibrary>;
var
  mRequest: TCoreSbomRequest;
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
  mComponent: TSbomComponent;
begin
  Result := nil;
  mRequest := Default(TCoreSbomRequest);
  mRequest.Target := AMainSource;
  mRequest.DryRun := True;
  if not TCoreSbom.Run(mRequest, FSettings, FHost, mEntries, mError) or (Length(mEntries) = 0) then
  begin
    Exit;
  end;
  for mComponent in mEntries[0].Document.Components do
  begin
    if mComponent.Kind = TSbomComponentKind.Library_ then
    begin
      Result := Result + [LibraryOf(mComponent, FSettings.SbomLicenseDeny, FSettings.SbomLicenseReview)];
    end;
  end;
end;

function TCoreSbomLibraries.Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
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

function TCoreSbomLibraries.Fingerprint: string;
var
  mComponent: TSbomComponentSetting;
begin
  Result := '';
  for mComponent in FSettings.SbomComponents do
  begin
    Result := Result + string.Join('|', TArray<string>.Create(mComponent.Match, mComponent.Name, mComponent.Version,
      mComponent.License, mComponent.Supplier, mComponent.Purl)) + #10;
  end;
  Result := Result + string.Join(',', FSettings.SbomLicenseDeny) + #10 + string.Join(',', FSettings.SbomLicenseReview);
end;

end.
