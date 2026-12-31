unit Atlas.Common.Sbom.Internals.Details.Tests;

// Tests der Angaben je Bibliothek (#3614): Atlas.Common.Sbom.Internals.Details erkennt die Lizenz an der Lizenzdatei und die
// Version am Git-Stand, ein Eintrag aus sbom.components geht beiden vor, und die Stückliste (TSbom.Build) übernimmt
// die Angaben. Dateien liegen im Speicher (TFakeSbomFiles), das Git-Repository ist gespielt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomDetailsTests = class
  public
    [Test]
    procedure LicenseComesFromTheLicenseFile;
    [Test]
    procedure LicenceAndCopyingNamesAreRead;
    [Test]
    procedure UnknownTextGivesNoLicenseButAHint;
    [Test]
    procedure SameLicenseInTwoFilesCountsOnce;
    [Test]
    procedure TwoLicensesNeedTheReadmeToBeAnExpression;
    [Test]
    procedure NoLicenseFileGivesNothing;
    [Test]
    procedure VersionIsTheTagElseTheCommit;
    [Test]
    procedure NoRepositoryGivesNoVersion;
    [Test]
    procedure EntryMatchesTheFolderItself;
    [Test]
    procedure FirstMatchingEntryWins;
    [Test]
    procedure EntryGoesBeforeTheDetection;
    [Test]
    procedure EntryKeepsTheDetectionForTheRest;
    [Test]
    procedure BuilderTakesTheDetails;
    [Test]
    procedure EntryCanRenameTheComponent;
    [Test]
    procedure OnlyLibrariesAreCompleted;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.Details,
  Atlas.Common.Sbom.Root,
  Atlas.Tests.Files,
  Atlas.Tests.SbomFiles,
  Atlas.Tests.SbomProject;

const
  cLib = 'C:\Libs\Zeos';

type
  /// <summary>Gespielte Arbeitskopien: Ordner (mit allem darunter) → Tag und Commit.</summary>
  TFakeRepository = class(TInterfacedObject, ISbomRepository)
  private
    FStates: TDictionary<string, TSbomRepositoryState>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const AFolder, ATag, ACommit: string);
    function StateOf(const AFolder: string; out AState: TSbomRepositoryState): Boolean;
  end;

constructor TFakeRepository.Create;
begin
  inherited Create;
  FStates := TDictionary<string, TSbomRepositoryState>.Create;
end;

destructor TFakeRepository.Destroy;
begin
  FStates.Free;
  inherited;
end;

procedure TFakeRepository.Add(const AFolder, ATag, ACommit: string);
var
  mState: TSbomRepositoryState;
begin
  mState.Tag := ATag;
  mState.Commit := ACommit;
  FStates.AddOrSetValue(LowerCase(AFolder), mState);
end;

function TFakeRepository.StateOf(const AFolder: string; out AState: TSbomRepositoryState): Boolean;
begin
  Result := FStates.TryGetValue(LowerCase(AFolder), AState);
end;

function Reference(const AId: string): string;
begin
  Result := TTestData.Fixture('Licenses', AId + '.txt');
end;

function FilesWith(const AName, AId: string): TFakeSbomFiles;
begin
  Result := TFakeSbomFiles.Create;
  Result.AddFolder(cLib);
  Result.AddText(cLib + '\' + AName, Reference(AId));
end;

function Detected(AFiles: TFakeSbomFiles; ARepository: ISbomRepository = nil): TSbomDetected;
var
  mFiles: ISbomFiles;
begin
  mFiles := AFiles;
  Result := TSbomDetails.Detect(cLib, mFiles, ARepository);
end;

function LibraryOf(const AFolder: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := TSbomComponentKind.Library_;
  Result.Name := 'Zeos';
  Result.Folder := AFolder;
  Result.Notes := TArray<string>.Create(TSbomNotes.cVersionUnknown, TSbomNotes.cLicenseUnknown);
end;

{ TSbomDetailsTests }

procedure TSbomDetailsTests.LicenseComesFromTheLicenseFile;
var
  mFiles: TFakeSbomFiles;
  mDetected: TSbomDetected;
begin
  mFiles := FilesWith('LICENSE', 'MIT');
  mDetected := Detected(mFiles);
  Assert.AreEqual('MIT', mDetected.License);
  Assert.AreEqual('LICENSE', mDetected.LicenseFile);
  Assert.AreEqual(0, Integer(Length(mDetected.LicenseNotes)));
  Assert.AreEqual('', mDetected.Version, 'ohne Arbeitskopie keine Version');
end;

procedure TSbomDetailsTests.LicenceAndCopyingNamesAreRead;
begin
  Assert.AreEqual('Apache-2.0', Detected(FilesWith('LICENCE.txt', 'Apache-2.0')).License);
  Assert.AreEqual('LGPL-2.1-only', Detected(FilesWith('COPYING', 'LGPL-2.1-only')).License);
  Assert.AreEqual('BSD-3-Clause', Detected(FilesWith('license.md', 'BSD-3-Clause')).License, 'klein geschrieben');
  Assert.AreEqual('', Detected(FilesWith('NOTICE', 'MIT')).License, 'andere Namen sind keine Lizenzdatei');
end;

procedure TSbomDetailsTests.UnknownTextGivesNoLicenseButAHint;
var
  mFiles: TFakeSbomFiles;
  mDetected: TSbomDetected;
begin
  mFiles := TFakeSbomFiles.Create;
  mFiles.AddText(cLib + '\LICENSE', 'Free for private use. Contact us for anything else.');
  mDetected := Detected(mFiles);
  Assert.AreEqual('', mDetected.License);
  Assert.AreEqual('LICENSE', mDetected.LicenseFile, 'die Datei wird genannt');
  Assert.AreEqual('license text not recognised (LICENSE)', string.Join('|', mDetected.LicenseNotes));
end;

procedure TSbomDetailsTests.SameLicenseInTwoFilesCountsOnce;
var
  mFiles: TFakeSbomFiles;
  mDetected: TSbomDetected;
begin
  mFiles := FilesWith('LICENSE', 'MIT');
  mFiles.AddText(cLib + '\COPYING', Reference('MIT'));
  mDetected := Detected(mFiles);
  Assert.AreEqual('MIT', mDetected.License);
  Assert.AreEqual(0, Integer(Length(mDetected.LicenseNotes)));
end;

procedure TSbomDetailsTests.TwoLicensesNeedTheReadmeToBeAnExpression;
var
  mFiles: TFakeSbomFiles;
  mDetected: TSbomDetected;
begin
  mFiles := FilesWith('LICENSE-MPL', 'MPL-1.1');
  mFiles.AddText(cLib + '\LICENSE-LGPL', Reference('LGPL-2.1-only'));
  mDetected := Detected(mFiles);
  Assert.AreEqual('', mDetected.License, 'zwei Lizenzdateien ohne Aussage der README');
  Assert.AreEqual(1, Integer(Length(mDetected.LicenseNotes)));
  Assert.AreEqual('several license files, no choice made (LICENSE-LGPL: LGPL-2.1-only; LICENSE-MPL: MPL-1.1)',
    mDetected.LicenseNotes[0]);
  mFiles := FilesWith('LICENSE-MPL', 'MPL-1.1');
  mFiles.AddText(cLib + '\LICENSE-LGPL', Reference('LGPL-2.1-only'));
  mFiles.AddText(cLib + '\README.md', 'Zeos is licensed under MPL-1.1 or LGPL-2.1, as you like.');
  mDetected := Detected(mFiles);
  Assert.AreEqual('LGPL-2.1-only OR MPL-1.1', mDetected.License, 'die README sagt "oder"');
  mFiles := FilesWith('LICENSE-MPL', 'MPL-1.1');
  mFiles.AddText(cLib + '\LICENSE-LGPL', Reference('LGPL-2.1-only'));
  mFiles.AddText(cLib + '\README.md', 'Uses MPL-1.1 and LGPL-2.1 together.');
  Assert.AreEqual('', Detected(mFiles).License, 'ein "und" macht keinen Ausdruck mit OR');
end;

procedure TSbomDetailsTests.NoLicenseFileGivesNothing;
var
  mFiles: TFakeSbomFiles;
  mDetected: TSbomDetected;
begin
  mFiles := TFakeSbomFiles.Create;
  mFiles.AddText(cLib + '\Source\Zeos.pas', 'unit Zeos; interface implementation end.');
  mDetected := Detected(mFiles);
  Assert.AreEqual('', mDetected.License);
  Assert.AreEqual('', mDetected.LicenseFile);
  Assert.AreEqual(0, Integer(Length(mDetected.LicenseNotes)));
end;

procedure TSbomDetailsTests.VersionIsTheTagElseTheCommit;
var
  mRepository: TFakeRepository;
  mDetected: TSbomDetected;
begin
  mRepository := TFakeRepository.Create;
  mRepository.Add(cLib, 'v7.3.4', '0123456789abcdef0123456789abcdef01234567');
  mDetected := Detected(TFakeSbomFiles.Create, mRepository);
  Assert.AreEqual('v7.3.4', mDetected.Version, 'der Tag steht, wie er ist');
  Assert.AreEqual(TSbomNotes.cVersionFromTag, mDetected.VersionNote);
  mRepository := TFakeRepository.Create;
  mRepository.Add(cLib, '', '0123456789abcdef0123456789abcdef01234567');
  mDetected := Detected(TFakeSbomFiles.Create, mRepository);
  Assert.AreEqual('0123456789abcdef0123456789abcdef01234567', mDetected.Version);
  Assert.AreEqual(TSbomNotes.cVersionFromCommit, mDetected.VersionNote);
end;

procedure TSbomDetailsTests.NoRepositoryGivesNoVersion;
var
  mRepository: TFakeRepository;
begin
  mRepository := TFakeRepository.Create;
  mRepository.Add('C:\Anderswo', 'v1', 'abc');
  Assert.AreEqual('', Detected(TFakeSbomFiles.Create, mRepository).Version, 'keine Arbeitskopie am Ordner');
  Assert.AreEqual('', Detected(TFakeSbomFiles.Create).Version, 'ohne Versionsverwaltung');
end;

procedure TSbomDetailsTests.EntryMatchesTheFolderItself;
var
  mEntry: TSbomComponentSetting;
begin
  Assert.IsTrue(TSbomDetails.SettingFor(cLib, [ComponentEntry('C:\Libs\Zeos\**', 'a', '', '')], mEntry));
  Assert.AreEqual('a', mEntry.Name);
  Assert.IsTrue(TSbomDetails.SettingFor(cLib + '\', [ComponentEntry('c:/libs/zeos/**', 'a', '', '')], mEntry),
    'Schrägstriche und Schreibweise egal');
  Assert.IsTrue(TSbomDetails.SettingFor(cLib, [ComponentEntry('C:\Libs\Zeos', 'a', '', '')], mEntry), 'Ordnername');
  Assert.IsTrue(TSbomDetails.SettingFor(cLib, [ComponentEntry('C:\Libs\*', 'a', '', '')], mEntry), '* im Ordnernamen');
  Assert.IsFalse(TSbomDetails.SettingFor(cLib, [ComponentEntry('C:\Libs\Zeo\**', 'a', '', '')], mEntry), 'anderer Ordner');
  Assert.IsFalse(TSbomDetails.SettingFor(cLib, nil, mEntry), 'ohne Einträge');
  Assert.AreEqual('', mEntry.Match);
end;

procedure TSbomDetailsTests.FirstMatchingEntryWins;
var
  mEntry: TSbomComponentSetting;
begin
  Assert.IsTrue(TSbomDetails.SettingFor(cLib, [ComponentEntry('C:\Other\**', 'x', '', ''), ComponentEntry('C:\Libs\**', 'first', '', ''),
    ComponentEntry('C:\Libs\Zeos\**', 'second', '', '')], mEntry));
  Assert.AreEqual('first', mEntry.Name);
end;

procedure TSbomDetailsTests.EntryGoesBeforeTheDetection;
var
  mComponent: TSbomComponent;
  mFiles: TFakeSbomFiles;
  mRepository: TFakeRepository;
  mDetected: TSbomDetected;
begin
  mFiles := FilesWith('LICENSE', 'MIT');
  mRepository := TFakeRepository.Create;
  mRepository.Add(cLib, 'v7.3.4', 'abc');
  mDetected := Detected(mFiles, mRepository);
  mComponent := LibraryOf(cLib);
  TSbomDetails.Fill(mComponent, mDetected, True, ComponentEntry('x', '', '7.3.5', 'LGPL-2.1-or-later OR MPL-1.1'));
  Assert.AreEqual('7.3.5', mComponent.Version, 'der Eintrag geht dem Tag vor');
  Assert.AreEqual('LGPL-2.1-or-later OR MPL-1.1', mComponent.LicenseId);
  Assert.AreEqual(TSbomNotes.cFromSettings, string.Join('|', mComponent.Notes), 'keine Hinweise "unbekannt" mehr');
end;

procedure TSbomDetailsTests.EntryKeepsTheDetectionForTheRest;
var
  mComponent: TSbomComponent;
  mRepository: TFakeRepository;
  mSetting: TSbomComponentSetting;
begin
  mRepository := TFakeRepository.Create;
  mRepository.Add(cLib, 'v7.3.4', 'abc');
  mComponent := LibraryOf(cLib);
  mSetting := ComponentEntry('x', 'Zeos Library', '', '');
  mSetting.Supplier := 'Zeos Team';
  mSetting.Purl := 'pkg:github/zeoslib/zeoslib@v7.3.4';
  TSbomDetails.Fill(mComponent, Detected(FilesWith('LICENSE', 'Apache-2.0'), mRepository), True, mSetting);
  Assert.AreEqual('Zeos Library', mComponent.Name);
  Assert.AreEqual('v7.3.4', mComponent.Version, 'Version bleibt die erkannte');
  Assert.AreEqual('Apache-2.0', mComponent.LicenseId, 'Lizenz bleibt die erkannte');
  Assert.AreEqual('Zeos Team', mComponent.Supplier);
  Assert.AreEqual('pkg:github/zeoslib/zeoslib@v7.3.4', mComponent.Purl);
  Assert.AreEqual('details from sbom.components|version from git tag|license from LICENSE (text match)',
    string.Join('|', mComponent.Notes));
end;

procedure TSbomDetailsTests.BuilderTakesTheDetails;
var
  mFixture: TSbomFixture;
  mRepository: TFakeRepository;
  mDocument: TSbomDocument;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Files.AddText('C:\Komponenten\Spring4D\LICENSE.txt', Reference('Apache-2.0'));
    mRepository := TFakeRepository.Create;
    mRepository.Add('C:\Komponenten\Spring4D', 'v2.0.1', 'abc');
    mFixture.Inputs.Repository := mRepository;
    mDocument := TSbom.Build(mFixture.Inputs);
    mComponent := Default(TSbomComponent);
    for mComponent in mDocument.Components do
    begin
      if mComponent.Name = 'Spring4D' then
      begin
        Break;
      end;
    end;
    Assert.AreEqual('Spring4D', mComponent.Name);
    Assert.AreEqual('v2.0.1', mComponent.Version);
    Assert.AreEqual('Apache-2.0', mComponent.LicenseId);
    Assert.AreEqual('version from git tag|license from LICENSE.txt (text match)', string.Join('|', mComponent.Notes));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomDetailsTests.EntryCanRenameTheComponent;
var
  mFixture: TSbomFixture;
  mDocument: TSbomDocument;
  mComponent: TSbomComponent;
  mNames: string;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Inputs.Settings := [ComponentEntry('C:\Komponenten\Jedi\**', 'JEDI Code Library', '2.4', 'MPL-1.1')];
    mDocument := TSbom.Build(mFixture.Inputs);
    mNames := '';
    for mComponent in mDocument.Components do
    begin
      if mComponent.Kind = TSbomComponentKind.Library_ then
      begin
        mNames := mNames + mComponent.Name + '=' + mComponent.Ref + ';';
      end;
    end;
    Assert.AreEqual('JEDI Code Library=lib-jedi-code-library;Spring4D=lib-spring4d;Vendor=lib-vendor;', mNames);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomDetailsTests.OnlyLibrariesAreCompleted;
var
  mFixture: TSbomFixture;
  mDocument: TSbomDocument;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    // Eine Maske, die alles trifft, ändert weder die Installation noch die Projektgruppe.
    mFixture.Inputs.Settings := [ComponentEntry('**', 'Alles', '9.9', 'MIT')];
    mDocument := TSbom.Build(mFixture.Inputs);
    for mComponent in mDocument.Components do
    begin
      if mComponent.Kind in [TSbomComponentKind.Installation, TSbomComponentKind.GroupPackage] then
      begin
        Assert.AreNotEqual('Alles', mComponent.Name, mComponent.Name);
        Assert.AreNotEqual('9.9', mComponent.Version, mComponent.Name);
      end;
    end;
  finally
    mFixture.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomDetailsTests);

end.
