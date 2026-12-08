unit Atlas.Common.Sbom.Spdx;

// Stückliste als SPDX 3.0.1 JSON-LD (#3613): ein @graph aus CreationInfo, dem Werkzeug als SoftwareAgent, dem
// SpdxDocument, je einem software_Package (Programm, Installationsgruppen, Bibliotheken, Packages der
// Projektgruppe) bzw. software_File (Laufzeitdateien) und den Relationship-Elementen für Abhängigkeiten und
// Lizenzen. Hersteller sind Organization-Elemente, ein Hash hängt als Hash in verifiedUsing am Element.
// Lizenzen: mit SPDX-Kennung ein LicenseExpression, sonst eine CustomLicense mit dem Namen.
// Die Kennungen (spdxId) entstehen aus Programmname und Komponentenkennung; so bleibt die Datei bei gleichem
// Stand gleich.

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomSpdx = class
  public const
    cSpecVersion = '3.0.1';
    cContext = 'https://spdx.org/rdf/3.0.1/spdx-context.jsonld';
  public
    class function Write(const ADocument: TSbomDocument): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Sbom.Components,
  Atlas.Common.Sbom.JsonWriter;

const
  cCreationInfo = '_:creationInfo';
  cLicenseText = 'See the license of the component.';
  cProfiles: array[0..3] of string = ('core', 'software', 'simpleLicensing', 'expandedLicensing');

type
  /// <summary>Ein Element des Graphen mit seiner Kennung; die Kennungen aller Elemente stehen im Dokument.</summary>
  TGraphWriter = class
  private
    FWriter: TSbomJsonWriter;
    FProgram: string;
    FElements: TList<string>;
    FAgents: TDictionary<string, string>;
    FCounter: Integer;
  public
    constructor Create(AWriter: TSbomJsonWriter; const AProgram: string);
    destructor Destroy; override;
    function IdOf(const ARef: string): string;
    function NextId(const AKind: string): string;
    procedure OpenElement(const AType, AId: string; AInDocument: Boolean);
    function AgentFor(const AName: string): string;
    property Elements: TList<string> read FElements;
  end;

{ TGraphWriter }

constructor TGraphWriter.Create(AWriter: TSbomJsonWriter; const AProgram: string);
begin
  inherited Create;
  FWriter := AWriter;
  FProgram := TSbomComponents.RefOf('urn:spdx:atlas', AProgram);
  FElements := TList<string>.Create;
  FAgents := TDictionary<string, string>.Create;
end;

destructor TGraphWriter.Destroy;
begin
  FAgents.Free;
  FElements.Free;
  inherited;
end;

function TGraphWriter.IdOf(const ARef: string): string;
begin
  Result := FProgram + ':' + ARef;
end;

function TGraphWriter.NextId(const AKind: string): string;
begin
  Inc(FCounter);
  Result := Format('%s:%s-%d', [FProgram, AKind, FCounter]);
end;

procedure TGraphWriter.OpenElement(const AType, AId: string; AInDocument: Boolean);
begin
  FWriter.OpenObject;
  FWriter.Text('type', AType);
  FWriter.Text('spdxId', AId);
  FWriter.Text('creationInfo', cCreationInfo);
  if AInDocument then
  begin
    FElements.Add(AId);
  end;
end;

function TGraphWriter.AgentFor(const AName: string): string;
begin
  if not FAgents.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := IdOf('supplier-' + TSbomComponents.RefOf('org', AName));
    FAgents.Add(LowerCase(AName), Result);
  end;
end;

function PurposeOf(AKind: TSbomComponentKind): string;
begin
  case AKind of
    TSbomComponentKind.Application: Result := 'application';
    TSbomComponentKind.Installation: Result := 'framework';
    TSbomComponentKind.RuntimePackage, TSbomComponentKind.RuntimeLibrary: Result := 'file';
  else
    Result := 'library';
  end;
end;

procedure WriteHash(AWriter: TSbomJsonWriter; const ASha256: string);
begin
  AWriter.OpenArray('verifiedUsing');
  AWriter.OpenObject;
  AWriter.Text('type', 'Hash');
  AWriter.Text('algorithm', 'sha256');
  AWriter.Text('hashValue', ASha256);
  AWriter.CloseObject;
  AWriter.CloseArray;
end;

procedure WriteComponent(AWriter: TSbomJsonWriter; AGraph: TGraphWriter; const AComponent: TSbomComponent);
var
  mIsFile: Boolean;
  mNote: string;
  mComment: string;
begin
  mIsFile := AComponent.Kind in [TSbomComponentKind.RuntimePackage, TSbomComponentKind.RuntimeLibrary];
  if mIsFile then
  begin
    AGraph.OpenElement('software_File', AGraph.IdOf(AComponent.Ref), True);
  end
  else
  begin
    AGraph.OpenElement('software_Package', AGraph.IdOf(AComponent.Ref), True);
  end;
  AWriter.Text('name', AComponent.Name);
  mComment := '';
  for mNote in AComponent.Notes do
  begin
    mComment := mComment + '; ' + mNote;
  end;
  if mIsFile and (AComponent.Version <> '') then
  begin
    mComment := '; version ' + AComponent.Version + mComment;
  end;
  if AComponent.Reason <> '' then
  begin
    mComment := '; ' + AComponent.Reason + mComment;
  end;
  if mComment <> '' then
  begin
    AWriter.Text('comment', Copy(mComment, 3, MaxInt));
  end;
  if AComponent.Sha256 <> '' then
  begin
    WriteHash(AWriter, AComponent.Sha256);
  end;
  if AComponent.Supplier <> '' then
  begin
    AWriter.Text('suppliedBy', AGraph.AgentFor(AComponent.Supplier));
  end;
  AWriter.Text('software_primaryPurpose', PurposeOf(AComponent.Kind));
  if not mIsFile and (AComponent.Version <> '') then
  begin
    AWriter.Text('software_packageVersion', AComponent.Version);
  end;
  AWriter.CloseObject;
end;

procedure WriteRelationship(AWriter: TSbomJsonWriter; AGraph: TGraphWriter; const AFrom, AType: string;
  const ATo: TArray<string>);
var
  mTarget: string;
begin
  AGraph.OpenElement('Relationship', AGraph.NextId('relationship'), True);
  AWriter.Text('from', AFrom);
  AWriter.Text('relationshipType', AType);
  AWriter.OpenArray('to');
  for mTarget in ATo do
  begin
    AWriter.Item(mTarget);
  end;
  AWriter.CloseArray;
  AWriter.CloseObject;
end;

procedure WriteLicense(AWriter: TSbomJsonWriter; AGraph: TGraphWriter; const AComponent: TSbomComponent);
var
  mId: string;
begin
  if (AComponent.LicenseId = '') and (AComponent.LicenseName = '') then
  begin
    Exit;
  end;
  mId := AGraph.NextId('license');
  if AComponent.LicenseId <> '' then
  begin
    AGraph.OpenElement('simplelicensing_LicenseExpression', mId, True);
    AWriter.Text('simplelicensing_licenseExpression', AComponent.LicenseId);
  end
  else
  begin
    AGraph.OpenElement('expandedlicensing_CustomLicense', mId, True);
    AWriter.Text('name', AComponent.LicenseName);
    AWriter.Text('simplelicensing_licenseText', cLicenseText);
  end;
  AWriter.CloseObject;
  WriteRelationship(AWriter, AGraph, AGraph.IdOf(AComponent.Ref), 'hasDeclaredLicense', [mId]);
end;

procedure WriteDependencies(AWriter: TSbomJsonWriter; AGraph: TGraphWriter; const AComponent: TSbomComponent);
var
  mRef: string;
  mTargets: TArray<string>;
begin
  if Length(AComponent.DependsOn) = 0 then
  begin
    Exit;
  end;
  mTargets := nil;
  for mRef in AComponent.DependsOn do
  begin
    mTargets := mTargets + [AGraph.IdOf(mRef)];
  end;
  WriteRelationship(AWriter, AGraph, AGraph.IdOf(AComponent.Ref), 'dependsOn', mTargets);
end;

{ TSbomSpdx }

class function TSbomSpdx.Write(const ADocument: TSbomDocument): string;
var
  mWriter: TSbomJsonWriter;
  mGraph: TGraphWriter;
  mAll: TArray<TSbomComponent>;
  mComponent: TSbomComponent;
  mTime, mAgent, mDocument, mElement: string;
  mSuppliers: TList<string>;
  mSupplier: string;
begin
  mWriter := TSbomJsonWriter.Create;
  mGraph := TGraphWriter.Create(mWriter, ADocument.Root.Name);
  mSuppliers := TList<string>.Create;
  try
    mAll := [ADocument.Root] + ADocument.Components;
    mAgent := mGraph.IdOf('tool');
    mDocument := mGraph.IdOf('document');
    mTime := TJsonBuild.IsoTime(ADocument.Timestamp);
    mWriter.OpenObject;
    mWriter.Text('@context', cContext);
    mWriter.OpenArray('@graph');
    // CreationInfo
    mWriter.OpenObject;
    mWriter.Text('type', 'CreationInfo');
    mWriter.Text('@id', cCreationInfo);
    mWriter.Text('specVersion', cSpecVersion);
    if mTime <> '' then
    begin
      mWriter.Text('created', mTime);
    end;
    mWriter.OpenArray('createdBy');
    mWriter.Item(mAgent);
    mWriter.CloseArray;
    mWriter.CloseObject;
    // Werkzeug
    mGraph.OpenElement('SoftwareAgent', mAgent, False);
    mWriter.Text('name', Trim(ADocument.ToolName + ' ' + ADocument.ToolVersion));
    mWriter.CloseObject;
    // Hersteller
    for mComponent in mAll do
    begin
      if (mComponent.Supplier <> '') and not mSuppliers.Contains(mComponent.Supplier) then
      begin
        mSuppliers.Add(mComponent.Supplier);
      end;
    end;
    mSuppliers.Sort;
    for mSupplier in mSuppliers do
    begin
      mGraph.OpenElement('Organization', mGraph.AgentFor(mSupplier), False);
      mWriter.Text('name', mSupplier);
      mWriter.CloseObject;
    end;
    // Komponenten, Lizenzen und Beziehungen; das Dokument mit der Liste aller Kennungen steht zuletzt.
    for mComponent in mAll do
    begin
      WriteComponent(mWriter, mGraph, mComponent);
    end;
    for mComponent in mAll do
    begin
      WriteLicense(mWriter, mGraph, mComponent);
    end;
    for mComponent in mAll do
    begin
      WriteDependencies(mWriter, mGraph, mComponent);
    end;
    mGraph.OpenElement('SpdxDocument', mDocument, False);
    mWriter.Text('name', ADocument.Root.Name + ' SBOM');
    mWriter.OpenArray('profileConformance');
    for mElement in cProfiles do
    begin
      mWriter.Item(mElement);
    end;
    mWriter.CloseArray;
    mWriter.OpenArray('rootElement');
    mWriter.Item(mGraph.IdOf(ADocument.Root.Ref));
    mWriter.CloseArray;
    mWriter.OpenArray('element');
    for mElement in mGraph.Elements do
    begin
      mWriter.Item(mElement);
    end;
    mWriter.CloseArray;
    mWriter.CloseObject;
    mWriter.CloseArray;
    mWriter.CloseObject;
    Result := mWriter.Json;
  finally
    mSuppliers.Free;
    mGraph.Free;
    mWriter.Free;
  end;
end;

end.
