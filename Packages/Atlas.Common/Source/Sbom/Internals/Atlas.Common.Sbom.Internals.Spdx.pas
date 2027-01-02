/// <summary>Schreibt eine Stückliste als SPDX 3.0.1 JSON-LD (#3613) mit stabilen Kennungen.</summary>
/// <remarks>
/// Stückliste als SPDX 3.0.1 JSON-LD (#3613): ein @graph aus CreationInfo, dem Werkzeug als SoftwareAgent, dem
/// SpdxDocument, je einem software_Package (Programm, Installationsgruppen, Bibliotheken, Packages der
/// Projektgruppe) bzw. software_File (Laufzeitdateien) und den Relationship-Elementen für Abhängigkeiten und
/// Lizenzen. Hersteller sind Organization-Elemente, ein Hash hängt als Hash in verifiedUsing am Element.
/// Lizenzen: mit SPDX-Kennung ein LicenseExpression, sonst eine CustomLicense mit dem Namen. Jede
/// LicenseRef-Kennung eines Ausdrucks bekommt einmal je Dokument eine CustomLicense; customIdToUri am Ausdruck
/// verweist darauf.
/// Die Kennungen (spdxId) entstehen aus Programmname und Komponentenkennung; so bleibt die Datei bei gleichem
/// Stand gleich.</remarks>
unit Atlas.Common.Sbom.Internals.Spdx;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomSpdx = class
  public const
    cSpecVersion = '3.0.1';
    cContext = 'https://spdx.org/rdf/3.0.1/spdx-context.jsonld';
  public
    /// <summary>Schreibt das ganze Dokument als SPDX-3.0.1-JSON-LD (@context und @graph) mit stabilen spdxId aus
    /// Programmname und Komponentenkennung.</summary>
    class function Write(const ADocument: TSbomDocument): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Licenses.SpdxExpression,
  Atlas.Common.Sbom.Internals.Components,
  Atlas.Common.Sbom.Internals.JsonWriter;

const
  cCreationInfo = '_:creationInfo';
  cLicenseRef = 'LicenseRef-';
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
    // LicenseRef-Kennung → spdxId ihrer CustomLicense.
    FLicenses: TDictionary<string, string>;
    FCounter: Integer;
  public
    constructor Create(AWriter: TSbomJsonWriter; const AProgram: string);
    destructor Destroy; override;
    function IdOf(const ARef: string): string;
    function NextId(const AKind: string): string;
    procedure OpenElement(const AType, AId: string; AInDocument: Boolean);
    /// <summary>spdxId des Herstellers AName (ohne Groß-/Kleinschreibung), je Hersteller eindeutig.</summary>
    function AgentFor(const AName: string): string;
    /// <summary>spdxId der CustomLicense zu ARef; beim ersten Mal schreibt es das Element.</summary>
    function CustomLicenseFor(const ARef: string): string;
    /// <summary>Schreibt das Element CustomLicense AId mit dem Namen AName.</summary>
    procedure WriteCustomLicense(const AId, AName: string);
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
  FLicenses := TDictionary<string, string>.Create;
end;

destructor TGraphWriter.Destroy;
begin
  FLicenses.Free;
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
var
  mBase: string;
  mCount: Integer;
begin
  if FAgents.TryGetValue(LowerCase(AName), Result) then
  begin
    Exit;
  end;
  // „A&B“ und „A B“ ergeben dieselbe Kennung: weiterzählen, bis sie frei ist.
  mBase := IdOf('supplier-' + TSbomComponents.RefOf('org', AName));
  Result := mBase;
  mCount := 1;
  while FAgents.ContainsValue(Result) do
  begin
    Inc(mCount);
    Result := mBase + '-' + IntToStr(mCount);
  end;
  FAgents.Add(LowerCase(AName), Result);
end;

procedure TGraphWriter.WriteCustomLicense(const AId, AName: string);
begin
  OpenElement('expandedlicensing_CustomLicense', AId, True);
  FWriter.Text('name', AName);
  FWriter.Text('simplelicensing_licenseText', cLicenseText);
  FWriter.CloseObject;
end;

function TGraphWriter.CustomLicenseFor(const ARef: string): string;
begin
  if not FLicenses.TryGetValue(ARef, Result) then
  begin
    Result := NextId('license');
    FLicenses.Add(ARef, Result);
    WriteCustomLicense(Result, ARef);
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
  AWriter.Text('software_primaryPurpose', TSbomComponents.PurposeOf(AComponent.Kind));
  if not mIsFile and (AComponent.Version <> '') then
  begin
    AWriter.Text('software_packageVersion', AComponent.Version);
  end;
  if not mIsFile and (AComponent.Purl <> '') then
  begin
    AWriter.Text('software_packageUrl', AComponent.Purl);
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

/// <summary>Die LicenseRef-Kennungen des Ausdrucks AExpression. Eine Kennung aus einem anderen Dokument
/// (DocumentRef-…:LicenseRef-…) ist dort definiert, nicht hier.</summary>
function LicenseRefsOf(const AExpression: string): TArray<string>;
var
  mId: string;
begin
  Result := nil;
  for mId in TSpdxExpression.Identifiers(AExpression) do
  begin
    if mId.StartsWith(cLicenseRef, True) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

/// <summary>Das LicenseExpression AId mit dem Verweis jeder LicenseRef-Kennung auf ihre CustomLicense.</summary>
procedure WriteExpression(AWriter: TSbomJsonWriter; AGraph: TGraphWriter; const AId, AExpression: string);
var
  mRefs: TArray<string>;
  mRef: string;
begin
  mRefs := LicenseRefsOf(AExpression);
  // Zuerst die Definitionen: Ein Element kann nicht im anderen stehen.
  for mRef in mRefs do
  begin
    AGraph.CustomLicenseFor(mRef);
  end;
  AGraph.OpenElement('simplelicensing_LicenseExpression', AId, True);
  AWriter.Text('simplelicensing_licenseExpression', AExpression);
  if mRefs <> nil then
  begin
    AWriter.OpenArray('simplelicensing_customIdToUri');
    for mRef in mRefs do
    begin
      AWriter.OpenObject;
      AWriter.Text('type', 'DictionaryEntry');
      AWriter.Text('key', mRef);
      AWriter.Text('value', AGraph.CustomLicenseFor(mRef));
      AWriter.CloseObject;
    end;
    AWriter.CloseArray;
  end;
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
    WriteExpression(AWriter, AGraph, mId, AComponent.LicenseId);
  end
  else
  begin
    AGraph.WriteCustomLicense(mId, AComponent.LicenseName);
  end;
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

/// <summary>CreationInfo: Fassung, Zeitpunkt und das Werkzeug als Urheber.</summary>
procedure WriteCreationInfo(AWriter: TSbomJsonWriter; const ADocument: TSbomDocument; const AAgent: string);
var
  mTime: string;
begin
  mTime := TJsonBuild.IsoTime(ADocument.Timestamp);
  AWriter.OpenObject;
  AWriter.Text('type', 'CreationInfo');
  AWriter.Text('@id', cCreationInfo);
  AWriter.Text('specVersion', TSbomSpdx.cSpecVersion);
  if mTime <> '' then
  begin
    AWriter.Text('created', mTime);
  end;
  AWriter.OpenArray('createdBy');
  AWriter.Item(AAgent);
  AWriter.CloseArray;
  AWriter.CloseObject;
end;

/// <summary>Die Hersteller der Komponenten ohne Doppelte, nach Namen sortiert; bei verschiedener Groß- und
/// Kleinschreibung gilt die erste Schreibweise.</summary>
function SuppliersOf(const AComponents: TArray<TSbomComponent>): TArray<string>;
var
  mSet: TDictionary<string, string>;
  mComponent: TSbomComponent;
begin
  mSet := TDictionary<string, string>.Create;
  try
    for mComponent in AComponents do
    begin
      if (mComponent.Supplier <> '') and not mSet.ContainsKey(LowerCase(mComponent.Supplier)) then
      begin
        mSet.Add(LowerCase(mComponent.Supplier), mComponent.Supplier);
      end;
    end;
    Result := mSet.Values.ToArray;
  finally
    mSet.Free;
  end;
  TArray.Sort<string>(Result);
end;

/// <summary>Das SpdxDocument mit Wurzel und der Liste aller Kennungen; es steht als letztes Element.</summary>
procedure WriteDocument(AWriter: TSbomJsonWriter; AGraph: TGraphWriter; const ADocument: TSbomDocument;
  const AId: string);
var
  mElement: string;
begin
  AGraph.OpenElement('SpdxDocument', AId, False);
  AWriter.Text('name', ADocument.Root.Name + ' SBOM');
  AWriter.OpenArray('profileConformance');
  for mElement in cProfiles do
  begin
    AWriter.Item(mElement);
  end;
  AWriter.CloseArray;
  AWriter.OpenArray('rootElement');
  AWriter.Item(AGraph.IdOf(ADocument.Root.Ref));
  AWriter.CloseArray;
  AWriter.OpenArray('element');
  for mElement in AGraph.Elements do
  begin
    AWriter.Item(mElement);
  end;
  AWriter.CloseArray;
  AWriter.CloseObject;
end;

/// <summary>Der Graph: CreationInfo, Werkzeug, Hersteller, dann je Komponente Element, Lizenz und Beziehungen.
/// </summary>
procedure WriteGraph(AWriter: TSbomJsonWriter; AGraph: TGraphWriter; const ADocument: TSbomDocument);
var
  mAll: TArray<TSbomComponent>;
  mComponent: TSbomComponent;
  mAgent, mDocument, mSupplier: string;
begin
  mAll := [ADocument.Root] + ADocument.Components;
  mAgent := AGraph.IdOf('tool');
  mDocument := AGraph.IdOf('document');
  AWriter.OpenObject;
  AWriter.Text('@context', TSbomSpdx.cContext);
  AWriter.OpenArray('@graph');
  WriteCreationInfo(AWriter, ADocument, mAgent);
  AGraph.OpenElement('SoftwareAgent', mAgent, False);
  AWriter.Text('name', Trim(ADocument.ToolName + ' ' + ADocument.ToolVersion));
  AWriter.CloseObject;
  for mSupplier in SuppliersOf(mAll) do
  begin
    AGraph.OpenElement('Organization', AGraph.AgentFor(mSupplier), False);
    AWriter.Text('name', mSupplier);
    AWriter.CloseObject;
  end;
  for mComponent in mAll do
  begin
    WriteComponent(AWriter, AGraph, mComponent);
  end;
  for mComponent in mAll do
  begin
    WriteLicense(AWriter, AGraph, mComponent);
  end;
  for mComponent in mAll do
  begin
    WriteDependencies(AWriter, AGraph, mComponent);
  end;
  WriteDocument(AWriter, AGraph, ADocument, mDocument);
  AWriter.CloseArray;
  AWriter.CloseObject;
end;

{ TSbomSpdx }

class function TSbomSpdx.Write(const ADocument: TSbomDocument): string;
var
  mWriter: TSbomJsonWriter;
  mGraph: TGraphWriter;
begin
  mWriter := TSbomJsonWriter.Create;
  try
    mGraph := TGraphWriter.Create(mWriter, ADocument.Root.Name);
    try
      WriteGraph(mWriter, mGraph, ADocument);
    finally
      mGraph.Free;
    end;
    Result := mWriter.Json;
  finally
    mWriter.Free;
  end;
end;

end.
