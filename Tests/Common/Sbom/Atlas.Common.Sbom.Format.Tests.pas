unit Atlas.Common.Sbom.Format.Tests;

// Tests der Ausgabe von Sbom (#3613): CycloneDX 1.6 gegen das offizielle JSON-Schema (Tests\Data\Sbom), Aufbau und
// Verweise im SPDX-Dokument, Dateiname, Formatwahl, Zusammenfassung und Maschinentext.

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Tests.JsonSchema,
  Atlas.Tests.SbomProject;

type
  [TestFixture]
  TSbomCycloneDxTests = class
  private
    FFixture: TSbomFixture;
    FValidator: TJsonSchemaValidator;
    FErrors: TStringList;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ValidatesAgainstOfficialSchema;
    [Test]
    procedure SchemaRejectsBrokenDocument;
    [Test]
    procedure SchemaRejectsUnknownLicenseId;
    [Test]
    procedure ReferencesPointToComponents;
    [Test]
    procedure MetadataNamesSourceAndCounts;
    [Test]
    procedure HashesAndLicensesAreWritten;
    [Test]
    procedure WithoutMapOnlyIndexIsNamed;
    /// <summary>#3614: Ausdruck, Kennung, LicenseRef und purl aus sbom.components gelten für das Schema.</summary>
    [Test]
    procedure DetailsValidateAgainstOfficialSchema;
    /// <summary>#3614: Jede Kennung, die die Erkennung liefern kann, steht als "id" im Schema.</summary>
    [Test]
    procedure EveryDetectableLicenseIsAKnownSchemaId;
    [Test]
    procedure LicenseRefWithOperatorIsAnExpression;
  end;

  [TestFixture]
  TSbomSpdxTests = class
  public
    [Test]
    procedure GraphHasDocumentAndPackages;
    [Test]
    procedure RelationshipsPointToElements;
    [Test]
    procedure LicenseIsLinkedToPackage;
    [Test]
    procedure ExpressionAndPurlAreWritten;
    /// <summary>W-10: Jede LicenseRef-Kennung ist im Dokument einmal definiert, und der Ausdruck verweist darauf.
    /// </summary>
    [Test]
    procedure LicenseRefIsDefinedOnce;
    [Test]
    procedure SuppliersHaveUniqueIds;
  end;

  [TestFixture]
  TSbomFormatChoiceTests = class
  public
    /// <summary>Die Fassungen der Formate, die Dateien und Bericht nennen.</summary>
    [Test]
    procedure SpecVersionsAreTheDocumentedOnes;
    [Test]
    procedure ParsesFormatNames;
    [Test]
    procedure DefaultFileNameFollowsProgramAndFormat;
    [Test]
    procedure FormatLabelNamesVersion;
  end;

  [TestFixture]
  TSbomReportTests = class
  private
    FSaved: TTextLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SummaryNamesSourceAndCounts;
    [Test]
    procedure SummaryTellsDryRun;
    [Test]
    procedure SummaryWithMapNamesDate;
    [Test]
    procedure JsonHasCountsAndComponents;
    [Test]
    procedure CountsWithoutLicenseAndVersion;
  end;

  [TestFixture]
  TSbomJsonWriterTests = class
  public
    [Test]
    procedure EscapesTextAndKeepsOrder;
    [Test]
    procedure EmptyArrayStaysValid;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Licenses.Internals.TextSamples,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.CycloneDx,
  Atlas.Common.Sbom.Internals.JsonWriter,
  Atlas.Common.Sbom.Report,
  Atlas.Common.Sbom.Root,
  Atlas.Common.Sbom.Internals.Spdx,
  Atlas.Text.Json,
  Atlas.Tests.Files,
  Atlas.Tests.PeFile;

function ReadSchema(const AName: string): string;
begin
  Result := TTestData.Fixture('Sbom', AName);
end;

function NewValidator: TJsonSchemaValidator;
begin
  Result := TJsonSchemaValidator.Create;
  Result.AddSchema('bom-1.6.schema.json', ReadSchema('bom-1.6.schema.json'));
  Result.AddSchema('spdx.schema.json', ReadSchema('spdx.schema.json'));
  Result.AddSchema('jsf-0.82.schema.json', ReadSchema('jsf-0.82.schema.json'));
end;

function CycloneDxOf(AFixture: TSbomFixture): string;
begin
  Result := TSbomCycloneDx.Write(TSbom.Build(AFixture.Inputs));
end;

function ParseObject(const AText: string): TJSONObject;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AText);
  if not (mValue is TJSONObject) then
  begin
    mValue.Free;
    raise Exception.Create('Kein JSON-Objekt: ' + Copy(AText, 1, 80));
  end;
  Result := TJSONObject(mValue);
end;

function Member(AObject: TJSONObject; const AName: string): TJSONValue;
begin
  Result := TJsonRead.Value(AObject, AName);
  if Result = nil then
  begin
    raise Exception.Create('Feld fehlt: ' + AName);
  end;
end;

function PropertyOf(AObject: TJSONObject; const AName: string): string;
var
  mItem: TJSONValue;
begin
  Result := '';
  for mItem in TJSONArray(Member(AObject, 'properties')) do
  begin
    if TJSONObject(mItem).GetValue<string>('name') = AName then
    begin
      Exit(TJSONObject(mItem).GetValue<string>('value'));
    end;
  end;
end;

function FirstOf(AObject: TJSONObject; const AArray: string): TJSONObject;
begin
  Result := TJSONObject(TJSONArray(Member(AObject, AArray)).Items[0]);
end;

function LicenseNameOf(AComponent: TJSONObject): string;
var
  mLicense: TJSONValue;
begin
  Result := '';
  mLicense := FirstOf(AComponent, 'licenses').GetValue('license');
  if Assigned(mLicense) then
  begin
    Result := TJSONObject(mLicense).GetValue<string>('name');
  end;
end;

function ComponentNamed(AComponents: TJSONArray; const AName: string): TJSONObject;
var
  mItem: TJSONValue;
begin
  Result := nil;
  for mItem in AComponents do
  begin
    if TJSONObject(mItem).GetValue<string>('name') = AName then
    begin
      Exit(TJSONObject(mItem));
    end;
  end;
end;

function EntryOf(const AMatch, ALicense, APurl: string): TSbomComponentSetting;
begin
  Result := Default(TSbomComponentSetting);
  Result.Match := AMatch;
  Result.License := ALicense;
  Result.Purl := APurl;
end;

{ TSbomCycloneDxTests }

procedure TSbomCycloneDxTests.Setup;
begin
  FFixture := TSbomFixture.Create;
  FValidator := NewValidator;
  FErrors := TStringList.Create;
end;

procedure TSbomCycloneDxTests.TearDown;
begin
  FreeAndNil(FErrors);
  FreeAndNil(FValidator);
  FreeAndNil(FFixture);
end;

procedure TSbomCycloneDxTests.ValidatesAgainstOfficialSchema;
var
  mDocument: TJSONObject;
begin
  mDocument := ParseObject(CycloneDxOf(FFixture));
  try
    Assert.IsTrue(FValidator.Validate('bom-1.6.schema.json', mDocument, FErrors), FErrors.Text);
  finally
    mDocument.Free;
  end;
end;

procedure TSbomCycloneDxTests.SchemaRejectsBrokenDocument;
var
  mDocument: TJSONObject;
begin
  // Gegenprobe: Der Prüfer lässt nicht alles durch.
  mDocument := ParseObject(CycloneDxOf(FFixture).Replace('"bomFormat": "CycloneDX"', '"bomFormat": "SPDX"'));
  try
    Assert.IsFalse(FValidator.Validate('bom-1.6.schema.json', mDocument, FErrors));
    Assert.IsTrue(FErrors.Count > 0);
  finally
    mDocument.Free;
  end;
  mDocument := ParseObject(CycloneDxOf(FFixture).Replace('"specVersion": "1.6",', ''));
  try
    Assert.IsFalse(FValidator.Validate('bom-1.6.schema.json', mDocument, FErrors));
  finally
    mDocument.Free;
  end;
  mDocument := ParseObject(CycloneDxOf(FFixture).Replace('"alg": "SHA-256"', '"alg": "SHA-257"'));
  try
    Assert.IsFalse(FValidator.Validate('bom-1.6.schema.json', mDocument, FErrors));
  finally
    mDocument.Free;
  end;
end;

procedure TSbomCycloneDxTests.SchemaRejectsUnknownLicenseId;
var
  mDocument: TJSONObject;
  mText: string;
begin
  // Eine Lizenz-Id, die nicht in der SPDX-Liste steht, muss das Schema ablehnen (Nachweis für #3614).
  mText := CycloneDxOf(FFixture).Replace('"name": "Embarcadero EULA"', '"id": "Embarcadero-EULA"');
  Assert.AreNotEqual(CycloneDxOf(FFixture), mText);
  mDocument := ParseObject(mText);
  try
    Assert.IsFalse(FValidator.Validate('bom-1.6.schema.json', mDocument, FErrors));
  finally
    mDocument.Free;
  end;
end;

procedure TSbomCycloneDxTests.DetailsValidateAgainstOfficialSchema;
var
  mDocument: TJSONObject;
  mText: string;
begin
  FFixture.Inputs.Settings := [EntryOf('C:\Komponenten\Spring4D\**', 'MPL-1.1 OR LGPL-2.1-or-later',
    'pkg:github/spring4d/spring4d@2.0.1'), EntryOf('C:\Komponenten\Jedi\**', 'Apache-2.0+', ''),
    EntryOf('C:\Komponenten\Vendor\**', 'LicenseRef-Vendor', '')];
  mText := CycloneDxOf(FFixture);
  Assert.IsTrue(mText.Contains('"expression": "MPL-1.1 OR LGPL-2.1-or-later"'), 'Ausdruck als expression');
  Assert.IsTrue(mText.Contains('"purl": "pkg:github/spring4d/spring4d@2.0.1"'), 'purl');
  Assert.IsTrue(mText.Contains('"name": "LicenseRef-Vendor"'), 'LicenseRef als Name');
  mDocument := ParseObject(mText);
  try
    Assert.IsTrue(FValidator.Validate('bom-1.6.schema.json', mDocument, FErrors), FErrors.Text);
  finally
    mDocument.Free;
  end;
end;

procedure TSbomCycloneDxTests.EveryDetectableLicenseIsAKnownSchemaId;
var
  mEntry: TLicenseSample;
  mDocument: TJSONObject;
  mText: string;
begin
  for mEntry in cLicenseEntries do
  begin
    FFixture.Inputs.Settings := [EntryOf('C:\Komponenten\Spring4D\**', mEntry.Id, '')];
    mText := CycloneDxOf(FFixture);
    Assert.IsTrue(mText.Contains('"id": "' + mEntry.Id + '"'), mEntry.Id);
    mDocument := ParseObject(mText);
    try
      Assert.IsTrue(FValidator.Validate('bom-1.6.schema.json', mDocument, FErrors), mEntry.Id + ': ' + FErrors.Text);
    finally
      mDocument.Free;
    end;
  end;
end;

procedure TSbomCycloneDxTests.ReferencesPointToComponents;
var
  mDocument: TJSONObject;
  mRefs: TDictionary<string, Boolean>;
  mItem, mDepend: TJSONValue;
  mRoot: TJSONObject;
begin
  mRefs := TDictionary<string, Boolean>.Create;
  mDocument := ParseObject(CycloneDxOf(FFixture));
  try
    mRoot := TJSONObject(Member(TJSONObject(Member(mDocument, 'metadata')), 'component'));
    mRefs.Add(mRoot.GetValue<string>('bom-ref'), True);
    for mItem in TJSONArray(Member(mDocument, 'components')) do
    begin
      // bom-ref ist je Komponente einmalig.
      Assert.IsFalse(mRefs.ContainsKey(TJSONObject(mItem).GetValue<string>('bom-ref')));
      mRefs.Add(TJSONObject(mItem).GetValue<string>('bom-ref'), True);
    end;
    Assert.IsTrue(TJSONArray(Member(mDocument, 'dependencies')).Count > 0);
    for mItem in TJSONArray(Member(mDocument, 'dependencies')) do
    begin
      Assert.IsTrue(mRefs.ContainsKey(TJSONObject(mItem).GetValue<string>('ref')));
      if TJSONObject(mItem).GetValue('dependsOn') <> nil then
      begin
        for mDepend in TJSONArray(TJSONObject(mItem).GetValue('dependsOn')) do
        begin
          Assert.IsTrue(mRefs.ContainsKey(mDepend.Value));
        end;
      end;
    end;
  finally
    mDocument.Free;
    mRefs.Free;
  end;
end;

procedure TSbomCycloneDxTests.MetadataNamesSourceAndCounts;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mMetadata: TJSONObject;
begin
  mFixture := TSbomFixture.Create;
  mDocument := ParseObject(CycloneDxOf(mFixture));
  try
    mMetadata := TJSONObject(Member(mDocument, 'metadata'));
    Assert.AreEqual('index', PropertyOf(mMetadata, 'atlas:source'));
    Assert.AreEqual('Release', PropertyOf(mMetadata, 'atlas:config'));
    Assert.AreEqual('Win32', PropertyOf(mMetadata, 'atlas:platform'));
    Assert.AreEqual('none', PropertyOf(mMetadata, 'atlas:map'));
    Assert.AreEqual('Missing.Thing', string.Join(',', TSbom.Build(mFixture.Inputs).UnresolvedUnits));
    Assert.AreEqual('1', PropertyOf(mMetadata, 'atlas:units-unresolved'));
    Assert.AreEqual('2026-12-08T21:40:00.000Z', mMetadata.GetValue<string>('timestamp'));
    Assert.AreEqual('Kasse', TJSONObject(Member(mMetadata, 'component')).GetValue<string>('name'));
    Assert.AreEqual('application', TJSONObject(Member(mMetadata, 'component')).GetValue<string>('type'));
    Assert.AreEqual('1.6', mDocument.GetValue<string>('specVersion'));
    Assert.AreEqual('CycloneDX', mDocument.GetValue<string>('bomFormat'));
  finally
    mDocument.Free;
    mFixture.Free;
  end;
end;

procedure TSbomCycloneDxTests.HashesAndLicensesAreWritten;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mComponents: TJSONArray;
  mComponent: TJSONObject;
begin
  mFixture := TSbomFixture.Create;
  mDocument := ParseObject(CycloneDxOf(mFixture));
  try
    mComponents := TJSONArray(Member(mDocument, 'components'));
    mComponent := ComponentNamed(mComponents, 'libeay32.dll');
    Assert.IsNotNull(mComponent);
    Assert.AreEqual('file', mComponent.GetValue<string>('type'));
    Assert.AreEqual('1.0.2.21', mComponent.GetValue<string>('version'));
    Assert.AreEqual('SHA-256', FirstOf(mComponent, 'hashes').GetValue<string>('alg'));
    Assert.AreEqual(64, Integer(Length(FirstOf(mComponent, 'hashes').GetValue<string>('content'))));
    Assert.AreEqual('OpenSSL Project', TJSONObject(Member(mComponent, 'supplier')).GetValue<string>('name'));
    Assert.AreEqual('MainForm (LoadLibrary)', PropertyOf(mComponent, 'atlas:reason'));
    mComponent := ComponentNamed(mComponents, 'Delphi VCL');
    Assert.IsNotNull(mComponent);
    Assert.AreEqual('framework', mComponent.GetValue<string>('type'));
    Assert.AreEqual('Embarcadero EULA', LicenseNameOf(mComponent));
    Assert.AreEqual('Embarcadero', TJSONObject(Member(mComponent, 'supplier')).GetValue<string>('name'));
    // Ohne Versionsangabe bleibt das Feld weg, statt leer zu stehen.
    mComponent := ComponentNamed(mComponents, 'Jedi');
    Assert.IsNotNull(mComponent);
    Assert.IsNull(mComponent.GetValue('version'));
    Assert.AreEqual('library', mComponent.GetValue<string>('type'));
  finally
    mDocument.Free;
    mFixture.Free;
  end;
end;

procedure TSbomCycloneDxTests.WithoutMapOnlyIndexIsNamed;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.AddMap(['System', 'Vcl.Forms', 'MainForm', 'Kasse'], TSbomFixture.cStamp + 2);
    mDocument := ParseObject(CycloneDxOf(mFixture));
    try
      Assert.AreEqual('index+map', PropertyOf(TJSONObject(Member(mDocument, 'metadata')), 'atlas:source'));
      Assert.AreEqual('reconciled', PropertyOf(TJSONObject(Member(mDocument, 'metadata')), 'atlas:map'));
      Assert.AreNotEqual('', PropertyOf(TJSONObject(Member(mDocument, 'metadata')), 'atlas:units-not-linked'));
    finally
      mDocument.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

{ TSbomSpdxTests }

function SpdxGraph(AFixture: TSbomFixture; out ADocument: TJSONObject): TJSONArray;
begin
  ADocument := ParseObject(TSbomSpdx.Write(TSbom.Build(AFixture.Inputs)));
  Result := TJSONArray(Member(ADocument, '@graph'));
end;

function ElementOfType(AGraph: TJSONArray; const AType: string): TJSONObject;
var
  mItem: TJSONValue;
begin
  Result := nil;
  for mItem in AGraph do
  begin
    if TJSONObject(mItem).GetValue<string>('type') = AType then
    begin
      Exit(TJSONObject(mItem));
    end;
  end;
end;

procedure TSbomSpdxTests.GraphHasDocumentAndPackages;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mGraph: TJSONArray;
  mItem: TJSONValue;
  mPackages: Integer;
begin
  mFixture := TSbomFixture.Create;
  try
    mGraph := SpdxGraph(mFixture, mDocument);
    try
      Assert.AreEqual('https://spdx.org/rdf/3.0.1/spdx-context.jsonld', mDocument.GetValue<string>('@context'));
      Assert.IsNotNull(ElementOfType(mGraph, 'CreationInfo'));
      Assert.AreEqual('3.0.1', ElementOfType(mGraph, 'CreationInfo').GetValue<string>('specVersion'));
      Assert.IsNotNull(ElementOfType(mGraph, 'SpdxDocument'));
      mPackages := 0;
      for mItem in mGraph do
      begin
        if TJSONObject(mItem).GetValue<string>('type') = 'software_Package' then
        begin
          Inc(mPackages);
          Assert.AreNotEqual('', TJSONObject(mItem).GetValue<string>('name'));
        end;
      end;
      Assert.IsTrue(mPackages >= 5);
      Assert.IsNotNull(ElementOfType(mGraph, 'software_File'));
    finally
      mDocument.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomSpdxTests.RelationshipsPointToElements;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mGraph: TJSONArray;
  mIds: TDictionary<string, Boolean>;
  mItem, mTarget: TJSONValue;
  mRoot: TJSONObject;
begin
  mFixture := TSbomFixture.Create;
  mIds := TDictionary<string, Boolean>.Create;
  try
    mGraph := SpdxGraph(mFixture, mDocument);
    try
      for mItem in mGraph do
      begin
        if TJSONObject(mItem).GetValue('spdxId') <> nil then
        begin
          // spdxId ist einmalig.
          Assert.IsFalse(mIds.ContainsKey(TJSONObject(mItem).GetValue<string>('spdxId')));
          mIds.Add(TJSONObject(mItem).GetValue<string>('spdxId'), True);
        end;
      end;
      mRoot := ElementOfType(mGraph, 'SpdxDocument');
      for mTarget in TJSONArray(Member(mRoot, 'rootElement')) do
      begin
        Assert.IsTrue(mIds.ContainsKey(mTarget.Value));
      end;
      for mTarget in TJSONArray(Member(mRoot, 'element')) do
      begin
        Assert.IsTrue(mIds.ContainsKey(mTarget.Value));
      end;
      for mItem in mGraph do
      begin
        if TJSONObject(mItem).GetValue<string>('type') = 'Relationship' then
        begin
          Assert.IsTrue(mIds.ContainsKey(TJSONObject(mItem).GetValue<string>('from')));
          for mTarget in TJSONArray(Member(TJSONObject(mItem), 'to')) do
          begin
            Assert.IsTrue(mIds.ContainsKey(mTarget.Value));
          end;
          Assert.AreNotEqual('', TJSONObject(mItem).GetValue<string>('relationshipType'));
        end;
      end;
    finally
      mDocument.Free;
    end;
  finally
    mIds.Free;
    mFixture.Free;
  end;
end;

procedure TSbomSpdxTests.ExpressionAndPurlAreWritten;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mGraph: TJSONArray;
  mItem: TJSONValue;
  mExpression, mUrl: string;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Inputs.Settings := [EntryOf('C:\Komponenten\Spring4D\**', 'MPL-1.1 OR LGPL-2.1-or-later',
      'pkg:github/spring4d/spring4d@2.0.1')];
    mGraph := SpdxGraph(mFixture, mDocument);
    try
      mExpression := '';
      mUrl := '';
      for mItem in mGraph do
      begin
        if TJSONObject(mItem).GetValue<string>('type') = 'simplelicensing_LicenseExpression' then
        begin
          mExpression := TJSONObject(mItem).GetValue<string>('simplelicensing_licenseExpression');
        end
        else if (TJsonRead.Value(TJSONObject(mItem), 'name') <> nil) and
          (TJSONObject(mItem).GetValue<string>('name') = 'Spring4D') then
        begin
          mUrl := TJSONObject(mItem).GetValue<string>('software_packageUrl');
        end;
      end;
      Assert.AreEqual('MPL-1.1 OR LGPL-2.1-or-later', mExpression);
      Assert.AreEqual('pkg:github/spring4d/spring4d@2.0.1', mUrl);
    finally
      mDocument.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomSpdxTests.LicenseIsLinkedToPackage;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mGraph: TJSONArray;
  mItem: TJSONValue;
  mFound: Boolean;
begin
  mFixture := TSbomFixture.Create;
  try
    mGraph := SpdxGraph(mFixture, mDocument);
    try
      mFound := False;
      for mItem in mGraph do
      begin
        if (TJSONObject(mItem).GetValue<string>('type') = 'Relationship') and
          (TJSONObject(mItem).GetValue<string>('relationshipType') = 'hasDeclaredLicense') then
        begin
          mFound := True;
        end;
      end;
      Assert.IsTrue(mFound);
      Assert.IsNotNull(ElementOfType(mGraph, 'expandedlicensing_CustomLicense'));
    finally
      mDocument.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

/// <summary>spdxId der CustomLicense AName; '' ohne. ACount: wie viele es gibt.</summary>
function CustomLicenseId(AGraph: TJSONArray; const AName: string; out ACount: Integer): string;
var
  mItem: TJSONValue;
begin
  Result := '';
  ACount := 0;
  for mItem in AGraph do
  begin
    if (TJSONObject(mItem).GetValue<string>('type') = 'expandedlicensing_CustomLicense') and
      (TJSONObject(mItem).GetValue<string>('name') = AName) then
    begin
      Result := TJSONObject(mItem).GetValue<string>('spdxId');
      Inc(ACount);
    end;
  end;
end;

procedure TSbomSpdxTests.LicenseRefIsDefinedOnce;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mGraph: TJSONArray;
  mItem: TJSONValue;
  mEntry: TJSONObject;
  mId: string;
  mCount, mExpressions: Integer;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Inputs.Settings := [EntryOf('C:\Komponenten\Spring4D\**', 'LicenseRef-Firma OR MPL-1.1', ''),
      EntryOf('C:\Komponenten\Jedi\**', 'LicenseRef-Firma', '')];
    mGraph := SpdxGraph(mFixture, mDocument);
    try
      mId := CustomLicenseId(mGraph, 'LicenseRef-Firma', mCount);
      Assert.AreEqual(1, mCount, 'einmal definiert');
      mExpressions := 0;
      for mItem in mGraph do
      begin
        if (TJSONObject(mItem).GetValue<string>('type') = 'simplelicensing_LicenseExpression') and
          TJSONObject(mItem).GetValue<string>('simplelicensing_licenseExpression').Contains('LicenseRef-') then
        begin
          Inc(mExpressions);
          mEntry := FirstOf(TJSONObject(mItem), 'simplelicensing_customIdToUri');
          Assert.AreEqual('DictionaryEntry', mEntry.GetValue<string>('type'));
          Assert.AreEqual('LicenseRef-Firma', mEntry.GetValue<string>('key'));
          Assert.AreEqual(mId, mEntry.GetValue<string>('value'));
        end;
      end;
      Assert.AreEqual(2, mExpressions, 'beide Ausdrücke verweisen darauf');
    finally
      mDocument.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

{ TSbomFormatChoiceTests }

procedure TSbomFormatChoiceTests.SpecVersionsAreTheDocumentedOnes;
begin
  Assert.AreEqual('1.6', TSbomCycloneDx.cSpecVersion);
  Assert.AreEqual('3.0.1', TSbomSpdx.cSpecVersion);
  Assert.Contains(TSbomCycloneDx.cSchema, TSbomCycloneDx.cSpecVersion);
  Assert.Contains(TSbomSpdx.cContext, TSbomSpdx.cSpecVersion);
end;

procedure TSbomFormatChoiceTests.ParsesFormatNames;
var
  mFormat: TSbomFormat;
begin
  Assert.IsTrue(TSbom.TryParseFormat('', mFormat));
  Assert.AreEqual(Ord(TSbomFormat.CycloneDx), Ord(mFormat));
  Assert.IsTrue(TSbom.TryParseFormat('CycloneDX', mFormat));
  Assert.AreEqual(Ord(TSbomFormat.CycloneDx), Ord(mFormat));
  Assert.IsTrue(TSbom.TryParseFormat('cdx', mFormat));
  Assert.AreEqual(Ord(TSbomFormat.CycloneDx), Ord(mFormat));
  Assert.IsTrue(TSbom.TryParseFormat('SPDX', mFormat));
  Assert.AreEqual(Ord(TSbomFormat.Spdx), Ord(mFormat));
  Assert.IsFalse(TSbom.TryParseFormat('xml', mFormat));
end;

procedure TSbomFormatChoiceTests.DefaultFileNameFollowsProgramAndFormat;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.AreEqual('Kasse.cdx.json', TSbom.DefaultFileName(mDocument, TSbomFormat.CycloneDx));
    Assert.AreEqual('Kasse.spdx.json', TSbom.DefaultFileName(mDocument, TSbomFormat.Spdx));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomFormatChoiceTests.FormatLabelNamesVersion;
begin
  Assert.AreEqual('CycloneDX 1.6', TSbomReport.FormatLabel(TSbomFormat.CycloneDx));
  Assert.AreEqual('SPDX 3.0.1', TSbomReport.FormatLabel(TSbomFormat.Spdx));
end;

{ TSbomReportTests }

procedure TSbomReportTests.Setup;
begin
  FSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
end;

procedure TSbomReportTests.TearDown;
begin
  TAtlasLocale.Use(FSaved);
end;

procedure TSbomReportTests.SummaryNamesSourceAndCounts;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mText: string;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    mText := TSbom.Summary(mDocument, TSbomFormat.CycloneDx, 'C:\Work\Kasse\Win32\Release\Kasse.cdx.json', True);
    Assert.Contains(mText, 'Source: index (');
    Assert.Contains(mText, 'Components: ' + IntToStr(Length(mDocument.Components)));
    Assert.Contains(mText, 'Written: C:\Work\Kasse\Win32\Release\Kasse.cdx.json (CycloneDX 1.6)');
    Assert.Contains(mText, 'Unresolved units: 1 (Missing.Thing)');
  finally
    mFixture.Free;
  end;
end;

procedure TSbomReportTests.SummaryTellsDryRun;
var
  mFixture: TSbomFixture;
  mText: string;
begin
  mFixture := TSbomFixture.Create;
  try
    mText := TSbom.Summary(TSbom.Build(mFixture.Inputs), TSbomFormat.Spdx, 'Kasse.spdx.json', False);
    Assert.Contains(mText, 'Nothing written (dryRun): SPDX 3.0.1');
    Assert.DoesNotContain(mText, 'Written:');
  finally
    mFixture.Free;
  end;
end;

procedure TSbomReportTests.SummaryWithMapNamesDate;
var
  mFixture: TSbomFixture;
  mText: string;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.AddMap(['System', 'Vcl.Forms', 'MainForm', 'Kasse'], TSbomFixture.cStamp + 2);
    mText := TSbom.Summary(TSbom.Build(mFixture.Inputs), TSbomFormat.CycloneDx, 'Kasse.cdx.json', True);
    Assert.Contains(mText, 'reconciled with Kasse.map from 2025-');
    Assert.Contains(mText, FormatDateTime('hh:nn', TSbomFixture.cStamp + 2) + ' UTC');
    Assert.Contains(mText, 'Only in the index, not in the map (not linked): ');
  finally
    mFixture.Free;
  end;
end;

procedure TSbomReportTests.JsonHasCountsAndComponents;
var
  mReport: TSbomVulnerabilityReport;
  mFixture: TSbomFixture;
  mDocument: TJSONObject;
  mSbom: TSbomDocument;
begin
  mFixture := TSbomFixture.Create;
  try
    mSbom := TSbom.Build(mFixture.Inputs);
    mReport := Default(TSbomVulnerabilityReport);
    mDocument := ParseObject(TSbom.Json(mSbom, TSbomFormat.CycloneDx, 'Kasse.cdx.json', True, mReport));
    try
      Assert.AreEqual(1, mDocument.GetValue<Integer>('format'));
      Assert.AreEqual('CycloneDX 1.6', mDocument.GetValue<string>('sbomFormat'));
      Assert.AreEqual('Kasse', mDocument.GetValue<string>('program'));
      Assert.AreEqual('3.2.0.0', mDocument.GetValue<string>('version'));
      Assert.AreEqual('index', mDocument.GetValue<string>('source'));
      Assert.AreEqual('none', TJSONObject(Member(mDocument, 'map')).GetValue<string>('state'));
      Assert.AreEqual('Kasse.cdx.json', mDocument.GetValue<string>('output'));
      Assert.IsTrue(mDocument.GetValue<Boolean>('written'));
      Assert.AreEqual(Integer(Length(mSbom.Components)), mDocument.GetValue<Integer>('components'));
      Assert.AreEqual(Integer(Length(mSbom.Components)), TJSONArray(Member(mDocument, 'items')).Count);
      Assert.IsNotNull(ComponentNamed(TJSONArray(Member(mDocument, 'items')), 'Jedi'));
      Assert.AreEqual('Missing.Thing', TJSONArray(Member(mDocument, 'unresolvedUnits')).Items[0].Value);
      Assert.IsNull(mDocument.GetValue('vulnerabilities'), 'ohne Abgleich kein Objekt');
    finally
      mDocument.Free;
    end;
    mReport.Done := True;
    mDocument := ParseObject(TSbom.Json(mSbom, TSbomFormat.CycloneDx, 'Kasse.cdx.json', False, mReport));
    try
      Assert.IsFalse(mDocument.GetValue<Boolean>('written'));
      Assert.IsNotNull(mDocument.GetValue('vulnerabilities'), 'nach dem Abgleich mit dem Ergebnis');
    finally
      mDocument.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomReportTests.CountsWithoutLicenseAndVersion;
var
  mFixture: TSbomFixture;
  mSbom: TSbomDocument;
begin
  mFixture := TSbomFixture.Create;
  try
    mSbom := TSbom.Build(mFixture.Inputs);
    // Jedi und Spring4D tragen weder Lizenz noch Version in den Erkennungsdaten dieses Laufs: Spring4D hat eine
    // LICENSE.txt, aber keinen Namen; die Erkennung der Lizenz folgt in #3614.
    Assert.IsTrue(TSbomReport.WithoutLicense(mSbom) >= 2);
    Assert.IsTrue(TSbomReport.WithoutVersion(mSbom) >= 2);
  finally
    mFixture.Free;
  end;
end;

{ TSbomJsonWriterTests }

procedure TSbomJsonWriterTests.EscapesTextAndKeepsOrder;
var
  mWriter: TSbomJsonWriter;
  mDocument: TJSONObject;
begin
  mWriter := TSbomJsonWriter.Create;
  try
    mWriter.OpenObject;
    mWriter.Text('b', 'Zeile 1'#10'Zeile "2" \ ä');
    mWriter.Text('a', 'x');
    mWriter.Number('n', 7);
    mWriter.Flag('f', True);
    mWriter.CloseObject;
    mDocument := ParseObject(mWriter.Json);
    try
      Assert.AreEqual('Zeile 1'#10'Zeile "2" \ ä', mDocument.GetValue<string>('b'));
      Assert.AreEqual(7, mDocument.GetValue<Integer>('n'));
      Assert.IsTrue(mDocument.GetValue<Boolean>('f'));
      // Die Reihenfolge der Felder bleibt wie geschrieben.
      Assert.IsTrue(Pos('"b"', mWriter.Json) < Pos('"a"', mWriter.Json));
      Assert.IsTrue(mWriter.Json.EndsWith(#10));
    finally
      mDocument.Free;
    end;
  finally
    mWriter.Free;
  end;
end;

procedure TSbomJsonWriterTests.EmptyArrayStaysValid;
var
  mWriter: TSbomJsonWriter;
  mDocument: TJSONObject;
begin
  mWriter := TSbomJsonWriter.Create;
  try
    mWriter.OpenObject;
    mWriter.OpenArray('items');
    mWriter.CloseArray;
    mWriter.CloseObject;
    mDocument := ParseObject(mWriter.Json);
    try
      Assert.AreEqual(0, TJSONArray(Member(mDocument, 'items')).Count);
    finally
      mDocument.Free;
    end;
  finally
    mWriter.Free;
  end;
end;

procedure TSbomCycloneDxTests.LicenseRefWithOperatorIsAnExpression;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mComponents: TJSONArray;
begin
  mFixture := TSbomFixture.Create;
  mDocument := nil;
  try
    mFixture.Inputs.Settings := [EntryOf('C:\Komponenten\Spring4D\**', 'LicenseRef-Firma OR MPL-1.1', ''),
      EntryOf('C:\Komponenten\Jedi\**', 'LicenseRef-Firma', '')];
    mDocument := ParseObject(CycloneDxOf(mFixture));
    mComponents := TJSONArray(Member(mDocument, 'components'));
    Assert.AreEqual('LicenseRef-Firma OR MPL-1.1',
      FirstOf(ComponentNamed(mComponents, 'Spring4D'), 'licenses').GetValue<string>('expression'));
    Assert.AreEqual('LicenseRef-Firma', LicenseNameOf(ComponentNamed(mComponents, 'Jedi')));
  finally
    mDocument.Free;
    mFixture.Free;
  end;
end;

/// <summary>Namen der Organization-Elemente in Reihenfolge des Graphen, jeder mit ";"; ihre Kennungen in AIds.
/// </summary>
function OrganizationsOf(AGraph: TJSONArray; AIds: TStrings): string;
var
  mItem: TJSONValue;
begin
  Result := '';
  for mItem in AGraph do
  begin
    if TJSONObject(mItem).GetValue<string>('type') = 'Organization' then
    begin
      Result := Result + TJSONObject(mItem).GetValue<string>('name') + ';';
      AIds.Add(TJSONObject(mItem).GetValue<string>('spdxId'));
    end;
  end;
end;

procedure TSbomSpdxTests.SuppliersHaveUniqueIds;
var
  mDocument: TJSONObject;
  mFixture: TSbomFixture;
  mGraph: TJSONArray;
  mItem: TJSONValue;
  mIds: TStringList;
  mName, mNames: string;
  mCount: Integer;
begin
  mFixture := TSbomFixture.Create;
  mIds := TStringList.Create;
  try
    mCount := 0;
    for mName in TArray<string>.Create('ACME', 'Acme', 'A&B', 'A B') do
    begin
      Inc(mCount);
      mFixture.Files.AddBytes(Format('%s\hersteller%d.dll', [TSbomFixture.cExeFolder, mCount]),
        TTestPeFile.WithVersion(1, 0, 0, 0, mName, 'Produkt', ''), TSbomFixture.cStamp);
    end;
    mIds.Sorted := True;
    mIds.Duplicates := dupError;
    mGraph := SpdxGraph(mFixture, mDocument);
    try
      mNames := OrganizationsOf(mGraph, mIds);
      Assert.Contains(mNames, 'A&B;');
      Assert.Contains(mNames, 'A B;');
      Assert.AreEqual(2, Integer(Length(LowerCase(mNames).Split(['acme;']))), 'Acme und ACME sind derselbe');
      for mItem in mGraph do
      begin
        if TJSONObject(mItem).TryGetValue<string>('suppliedBy', mName) then
        begin
          Assert.IsTrue(mIds.IndexOf(mName) >= 0, mName);
        end;
      end;
    finally
      mDocument.Free;
    end;
  finally
    mIds.Free;
    mFixture.Free;
  end;
end;

end.
