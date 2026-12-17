/// <summary>Schreibt eine Stückliste als CycloneDX 1.6 JSON (#3613) mit festen Feldern und fester
/// Reihenfolge.</summary>
/// <remarks>
/// Stückliste als CycloneDX 1.6 JSON (#3613). Das Programm steht als metadata.component, die Komponenten als
/// components, die Abhängigkeiten als dependencies. Je Komponente erscheinen die Zahl der Units (atlas:units), bei
/// Dateien der Grund (atlas:reason) und Hinweise auf Fehlendes (atlas:note); die Quelle der Unit-Liste und der
/// Stand des Map-Abgleichs stehen in metadata.properties. Felder und Reihenfolge sind fest; der Zeitstempel steht
/// nur in metadata.timestamp.</remarks>
unit Atlas.Common.Sbom.CycloneDx;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomCycloneDx = class
  public const
    cSpecVersion = '1.6';
    // lsp-ignore: security-insecure-http -- die Kennung des Schemas lautet so (CycloneDX 1.6: $id und $schema mit http)
    cSchema = 'http://cyclonedx.org/schema/bom-1.6.schema.json';
  public
    /// <summary>Schreibt das ganze Dokument als CycloneDX-1.6-JSON ($schema, metadata, components, dependencies) mit
    /// Zeilenumbruch LF; gleiche Stückliste ergibt gleichen Text.</summary>
    class function Write(const ADocument: TSbomDocument): string; static;
    /// <summary>Quelle der Unit-Liste: "index" oder "index+map".</summary>
    class function SourceOf(const ADocument: TSbomDocument): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Common.Licenses.SpdxExpression,
  Atlas.Common.Sbom.Components,
  Atlas.Common.Sbom.JsonWriter;

procedure WriteProperty(AWriter: TSbomJsonWriter; const AName, AValue: string);
begin
  AWriter.OpenObject;
  AWriter.Text('name', AName);
  AWriter.Text('value', AValue);
  AWriter.CloseObject;
end;

procedure WriteHashes(AWriter: TSbomJsonWriter; const AComponent: TSbomComponent);
begin
  if AComponent.Sha256 = '' then
  begin
    Exit;
  end;
  AWriter.OpenArray('hashes');
  AWriter.OpenObject;
  AWriter.Text('alg', 'SHA-256');
  AWriter.Text('content', AComponent.Sha256);
  AWriter.CloseObject;
  AWriter.CloseArray;
end;

/// <summary>Ist ALicense eine einzelne Kennung der SPDX-Liste (die das Schema als "id" kennt)?</summary>
function IsListed(const ALicense: string): Boolean;
var
  mCanonical: string;
begin
  Result := TSpdxExpression.KnownLicense(ALicense, mCanonical) and (mCanonical = ALicense);
end;

/// <summary>Ein Ausdruck mit Operatoren, Klammern, Ausnahme oder "+" geht als "expression" in die Stückliste,
/// eine einzelne Kennung oder LicenseRef als "license".</summary>
function IsExpression(const ALicense: string): Boolean;
begin
  Result := (ALicense <> '') and not IsListed(ALicense) and not ALicense.StartsWith('LicenseRef-') and
    (ALicense.Contains(' ') or ALicense.Contains('(') or ALicense.EndsWith('+'));
end;

procedure WriteLicenses(AWriter: TSbomJsonWriter; const AComponent: TSbomComponent);
begin
  if (AComponent.LicenseId = '') and (AComponent.LicenseName = '') then
  begin
    Exit;
  end;
  AWriter.OpenArray('licenses');
  AWriter.OpenObject;
  if IsExpression(AComponent.LicenseId) then
  begin
    AWriter.Text('expression', AComponent.LicenseId);
  end
  else
  begin
    AWriter.OpenObject('license');
    if AComponent.LicenseId = '' then
    begin
      AWriter.Text('name', AComponent.LicenseName);
    end
    else if IsListed(AComponent.LicenseId) then
    begin
      AWriter.Text('id', AComponent.LicenseId);
    end
    else
    begin
      AWriter.Text('name', AComponent.LicenseId);
    end;
    AWriter.CloseObject;
  end;
  AWriter.CloseObject;
  AWriter.CloseArray;
end;

procedure WriteProperties(AWriter: TSbomJsonWriter; const AComponent: TSbomComponent);
var
  mNote: string;
  mWithUnits: Boolean;
begin
  mWithUnits := AComponent.Kind in [TSbomComponentKind.Installation, TSbomComponentKind.Library_,
    TSbomComponentKind.GroupPackage];
  if not (mWithUnits or (AComponent.Reason <> '') or (Length(AComponent.Notes) > 0)) then
  begin
    Exit;
  end;
  AWriter.OpenArray('properties');
  if mWithUnits then
  begin
    WriteProperty(AWriter, 'atlas:units', IntToStr(AComponent.UnitCount));
  end;
  if AComponent.Reason <> '' then
  begin
    WriteProperty(AWriter, 'atlas:reason', AComponent.Reason);
  end;
  for mNote in AComponent.Notes do
  begin
    WriteProperty(AWriter, 'atlas:note', mNote);
  end;
  AWriter.CloseArray;
end;

procedure WriteComponent(AWriter: TSbomJsonWriter; const AComponent: TSbomComponent);
begin
  AWriter.OpenObject;
  AWriter.Text('type', TSbomComponents.PurposeOf(AComponent.Kind));
  AWriter.Text('bom-ref', AComponent.Ref);
  AWriter.Text('name', AComponent.Name);
  if AComponent.Version <> '' then
  begin
    AWriter.Text('version', AComponent.Version);
  end;
  if AComponent.Supplier <> '' then
  begin
    AWriter.OpenObject('supplier');
    AWriter.Text('name', AComponent.Supplier);
    AWriter.CloseObject;
  end;
  if AComponent.Purl <> '' then
  begin
    AWriter.Text('purl', AComponent.Purl);
  end;
  WriteHashes(AWriter, AComponent);
  WriteLicenses(AWriter, AComponent);
  WriteProperties(AWriter, AComponent);
  AWriter.CloseObject;
end;

procedure WriteDependency(AWriter: TSbomJsonWriter; const AComponent: TSbomComponent);
var
  mRef: string;
begin
  AWriter.OpenObject;
  AWriter.Text('ref', AComponent.Ref);
  if Length(AComponent.DependsOn) > 0 then
  begin
    AWriter.OpenArray('dependsOn');
    for mRef in AComponent.DependsOn do
    begin
      AWriter.Item(mRef);
    end;
    AWriter.CloseArray;
  end;
  AWriter.CloseObject;
end;

function MapText(const ADocument: TSbomDocument): string;
begin
  case ADocument.MapState of
    TSbomMapState.Reconciled: Result := 'reconciled';
    TSbomMapState.Stale: Result := 'stale, not used';
    TSbomMapState.NotFound: Result := 'not found';
    TSbomMapState.Unreadable: Result := 'unreadable';
  else
    Result := 'none';
  end;
end;

procedure WriteMetadata(AWriter: TSbomJsonWriter; const ADocument: TSbomDocument);
var
  mTime: string;
begin
  AWriter.OpenObject('metadata');
  mTime := TJsonBuild.IsoTime(ADocument.Timestamp);
  if mTime <> '' then
  begin
    AWriter.Text('timestamp', mTime);
  end;
  AWriter.OpenObject('tools');
  AWriter.OpenArray('components');
  AWriter.OpenObject;
  AWriter.Text('type', 'application');
  AWriter.Text('name', ADocument.ToolName);
  if ADocument.ToolVersion <> '' then
  begin
    AWriter.Text('version', ADocument.ToolVersion);
  end;
  AWriter.CloseObject;
  AWriter.CloseArray;
  AWriter.CloseObject;
  AWriter.OpenObject('component');
  AWriter.Text('type', TSbomComponents.PurposeOf(ADocument.Root.Kind));
  AWriter.Text('bom-ref', ADocument.Root.Ref);
  AWriter.Text('name', ADocument.Root.Name);
  if ADocument.Root.Version <> '' then
  begin
    AWriter.Text('version', ADocument.Root.Version);
  end;
  if ADocument.Root.Sha256 <> '' then
  begin
    AWriter.OpenArray('hashes');
    AWriter.OpenObject;
    AWriter.Text('alg', 'SHA-256');
    AWriter.Text('content', ADocument.Root.Sha256);
    AWriter.CloseObject;
    AWriter.CloseArray;
  end;
  AWriter.CloseObject;
  AWriter.OpenArray('properties');
  WriteProperty(AWriter, 'atlas:source', TSbomCycloneDx.SourceOf(ADocument));
  WriteProperty(AWriter, 'atlas:units', IntToStr(Length(ADocument.Units) - ADocument.NotLinkedUnits));
  WriteProperty(AWriter, 'atlas:config', ADocument.Config);
  WriteProperty(AWriter, 'atlas:platform', ADocument.Platform);
  WriteProperty(AWriter, 'atlas:map', MapText(ADocument));
  if ADocument.MapState = TSbomMapState.Reconciled then
  begin
    WriteProperty(AWriter, 'atlas:units-map-only', IntToStr(ADocument.MapOnlyUnits));
    WriteProperty(AWriter, 'atlas:units-not-linked', IntToStr(ADocument.NotLinkedUnits));
  end;
  WriteProperty(AWriter, 'atlas:units-unresolved', IntToStr(Length(ADocument.UnresolvedUnits)));
  AWriter.CloseArray;
  AWriter.CloseObject;
end;

{ TSbomCycloneDx }

class function TSbomCycloneDx.SourceOf(const ADocument: TSbomDocument): string;
begin
  Result := 'index';
  if ADocument.MapState = TSbomMapState.Reconciled then
  begin
    Result := 'index+map';
  end;
end;

class function TSbomCycloneDx.Write(const ADocument: TSbomDocument): string;
var
  mWriter: TSbomJsonWriter;
  mComponent: TSbomComponent;
begin
  mWriter := TSbomJsonWriter.Create;
  try
    mWriter.OpenObject;
    mWriter.Text('$schema', cSchema);
    mWriter.Text('bomFormat', 'CycloneDX');
    mWriter.Text('specVersion', cSpecVersion);
    mWriter.Number('version', 1);
    WriteMetadata(mWriter, ADocument);
    mWriter.OpenArray('components');
    for mComponent in ADocument.Components do
    begin
      WriteComponent(mWriter, mComponent);
    end;
    mWriter.CloseArray;
    mWriter.OpenArray('dependencies');
    WriteDependency(mWriter, ADocument.Root);
    for mComponent in ADocument.Components do
    begin
      WriteDependency(mWriter, mComponent);
    end;
    mWriter.CloseArray;
    mWriter.CloseObject;
    Result := mWriter.Json;
  finally
    mWriter.Free;
  end;
end;

end.
