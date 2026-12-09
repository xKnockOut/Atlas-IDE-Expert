unit Core.Sbom.Libraries;

// Host-Rolle Core: die unvollständigen Bibliotheken eines Projekts für die Regel sbom-component-incomplete (#3614).
// Sie bildet die Stückliste wie --sbom (TCoreSbom.Run ohne zu schreiben) und nimmt daraus die Bibliotheken, deren
// Version oder Lizenz weder erkannt noch in sbom.components eingetragen ist. Die Regel selbst kennt weder Dateien
// noch Git: Der Arbeitsbereich reicht den Dienst über TCheckServices.Libraries an sie weiter.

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
    constructor Create(const ASettings: TServerSettings; const AHost: TCoreSbomHost);
    function Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
  end;

implementation

uses
  Atlas.Common.Sbom.Contract;

{ TCoreSbomLibraries }

constructor TCoreSbomLibraries.Create(const ASettings: TServerSettings; const AHost: TCoreSbomHost);
begin
  inherited Create;
  FSettings := ASettings;
  FHost := AHost;
end;

function TCoreSbomLibraries.Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
var
  mRequest: TCoreSbomRequest;
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
  mComponent: TSbomComponent;
  mLibrary: TCheckLibrary;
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
    if (mComponent.Kind = TSbomComponentKind.Library_) and ((mComponent.Version = '') or (mComponent.LicenseId = ''))
    then
    begin
      mLibrary := Default(TCheckLibrary);
      mLibrary.Name := mComponent.Name;
      mLibrary.Folder := mComponent.Folder;
      mLibrary.UnitCount := mComponent.UnitCount;
      mLibrary.Version := mComponent.Version;
      mLibrary.License := mComponent.LicenseId;
      mLibrary.LicenseFile := TSbomNotes.LicenseFileOf(mComponent.Notes);
      Result := Result + [mLibrary];
    end;
  end;
end;

end.
