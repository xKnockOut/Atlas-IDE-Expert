unit Core.Sbom.Libraries.Tests;

// Tests von Core.Sbom.Libraries (#3614, #3615): Der Dienst für sbom-component-incomplete nennt die Bibliotheken des
// Projekts, denen Version oder Lizenz fehlt (erkannt oder in sbom.components eingetragen), mit Ordner, Zahl der
// Units und der Datei, aus der die Lizenz erkannt wurde; für license-not-allowed und license-review nennt er alle
// Bibliotheken mit der Stufe, die sbom.licenses ihrer Lizenz gibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Tests.SbomDiskProject,
  Core.Sbom;

type
  [TestFixture]
  TCoreSbomLibrariesTests = class
  private
    FProject: TSbomDiskProject;
    function Host: TCoreSbomHost;
    function IncompleteWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
    function Setting(const AVersion, ALicense: string): TServerSettings;
    function UsedWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Weder Version noch Lizenz erkannt: Die Bibliothek steht in der Liste, mit Ordner und Zahl der Units.
    /// </summary>
    [Test]
    procedure ReportsLibraryWithoutVersionAndLicense;
    /// <summary>Eingetragene Version und Lizenz machen die Bibliothek vollständig.</summary>
    [Test]
    procedure EnteredDetailsCompleteTheLibrary;
    /// <summary>Fehlt nur die Lizenz oder nur die Version, steht die Bibliothek mit dem Vorhandenen in der Liste.
    /// </summary>
    [Test]
    procedure ReportsWhatIsStillMissing;
    /// <summary>Ein Ziel ohne Projekt gibt eine leere Liste statt einer Ausnahme.</summary>
    [Test]
    procedure UnknownProjectGivesNothing;
    /// <summary>Used nennt auch vollständige Bibliotheken, Incomplete nur die unvollständigen.</summary>
    [Test]
    procedure UsedListsCompleteLibrariesToo;
    /// <summary>Eine Lizenz aus sbom.licenses.deny gibt die Stufe Denied, mit Kennung und Muster.</summary>
    [Test]
    procedure DeniedLicenseGivesTheDeniedLevel;
    /// <summary>Eine Lizenz aus sbom.licenses.review gibt die Stufe Review; ohne Muster Allowed.</summary>
    [Test]
    procedure ReviewLicenseGivesTheReviewLevel;
    /// <summary>Eine Bibliothek ohne Lizenz ist nicht verboten; das meldet sbom-component-incomplete.</summary>
    [Test]
    procedure LibraryWithoutLicenseIsAllowed;
    /// <summary>Der Stand ändert sich mit sbom.components und sbom.licenses.</summary>
    [Test]
    procedure FingerprintFollowsTheSettings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Licenses.Contract,
  Atlas.Common.Sbom.Contract,
  Adapters.Sbom.Files,
  Core.Sbom.Libraries;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New;
end;

procedure TCoreSbomLibrariesTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TCoreSbomLibrariesTests.TearDown;
begin
  FreeAndNil(FProject);
end;

function TCoreSbomLibrariesTests.Host: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Files := DiskFiles;
end;

function TCoreSbomLibrariesTests.IncompleteWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
var
  mLibraries: ICheckLibraries;
begin
  mLibraries := TCoreSbomLibraries.Create(ASettings, Host);
  Result := mLibraries.Incomplete(FProject.SourceFile);
end;

/// <summary>Die Bibliothek Spring der Liste; die übrigen (der Testaufbau legt noch eine Bibliothek neben das
/// Projekt) interessieren hier nicht.</summary>
function SpringOf(const ALibraries: TArray<TCheckLibrary>; out ALibrary: TCheckLibrary): Boolean;
begin
  for ALibrary in ALibraries do
  begin
    if ALibrary.Name = 'Spring' then
    begin
      Exit(True);
    end;
  end;
  ALibrary := Default(TCheckLibrary);
  Result := False;
end;

function TCoreSbomLibrariesTests.Setting(const AVersion, ALicense: string): TServerSettings;
var
  mEntry: TSbomComponentSetting;
begin
  mEntry := Default(TSbomComponentSetting);
  mEntry.Match := FProject.Path('Lib') + PathDelim + 'Spring' + PathDelim + '**';
  mEntry.Version := AVersion;
  mEntry.License := ALicense;
  Result := TServerSettings.Default;
  Result.SbomComponents := [mEntry];
end;

procedure TCoreSbomLibrariesTests.ReportsLibraryWithoutVersionAndLicense;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsTrue(SpringOf(IncompleteWith(TServerSettings.Default), mLibrary), 'Spring fehlt in der Liste');
  Assert.AreEqual('Spring', mLibrary.Name);
  Assert.IsTrue(mLibrary.UnitCount > 0, 'Units der Bibliothek');
  Assert.IsTrue(mLibrary.Folder.EndsWith('Spring'), 'Ordner der Bibliothek: ' + mLibrary.Folder);
  Assert.AreEqual('', mLibrary.Version);
  Assert.AreEqual('', mLibrary.License);
  Assert.AreEqual('', mLibrary.LicenseFile);
end;

procedure TCoreSbomLibrariesTests.EnteredDetailsCompleteTheLibrary;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsFalse(SpringOf(IncompleteWith(Setting('2.0.1', 'Apache-2.0')), mLibrary), 'Spring ist vollständig');
end;

procedure TCoreSbomLibrariesTests.ReportsWhatIsStillMissing;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsTrue(SpringOf(IncompleteWith(Setting('2.0.1', '')), mLibrary));
  Assert.AreEqual('2.0.1', mLibrary.Version);
  Assert.AreEqual('', mLibrary.License);
  Assert.IsTrue(SpringOf(IncompleteWith(Setting('', 'MIT')), mLibrary));
  Assert.AreEqual('', mLibrary.Version);
  Assert.AreEqual('MIT', mLibrary.License);
end;

function TCoreSbomLibrariesTests.UsedWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
var
  mLibraries: ICheckLibraries;
begin
  mLibraries := TCoreSbomLibraries.Create(ASettings, Host);
  Result := mLibraries.Used(FProject.SourceFile);
end;

procedure TCoreSbomLibrariesTests.UsedListsCompleteLibrariesToo;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsTrue(SpringOf(UsedWith(Setting('2.0.1', 'Apache-2.0')), mLibrary), 'Spring fehlt in Used');
  Assert.AreEqual('Apache-2.0', mLibrary.License);
  Assert.IsFalse(SpringOf(IncompleteWith(Setting('2.0.1', 'Apache-2.0')), mLibrary), 'aber nicht in Incomplete');
end;

procedure TCoreSbomLibrariesTests.DeniedLicenseGivesTheDeniedLevel;
var
  mSettings: TServerSettings;
  mLibrary: TCheckLibrary;
begin
  mSettings := Setting('2.0.1', 'MIT OR GPL-3.0-only');
  mSettings.SbomLicenseDeny := ['GPL-*'];
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(mLibrary.Verdict.Level), 'MIT darf man wählen');
  mSettings := Setting('2.0.1', 'GPL-3.0-only');
  mSettings.SbomLicenseDeny := ['GPL-*'];
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(mLibrary.Verdict.Level));
  Assert.AreEqual('GPL-3.0-only', mLibrary.Verdict.Id);
  Assert.AreEqual('GPL-*', mLibrary.Verdict.Pattern);
end;

procedure TCoreSbomLibrariesTests.ReviewLicenseGivesTheReviewLevel;
var
  mSettings: TServerSettings;
  mLibrary: TCheckLibrary;
begin
  mSettings := Setting('2.0.1', 'LGPL-2.1-only');
  mSettings.SbomLicenseReview := ['LGPL-*'];
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Review), Ord(mLibrary.Verdict.Level));
  Assert.AreEqual('LGPL-*', mLibrary.Verdict.Pattern);
  Assert.IsTrue(SpringOf(UsedWith(Setting('2.0.1', 'LGPL-2.1-only')), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(mLibrary.Verdict.Level), 'ohne Muster nichts zu prüfen');
end;

procedure TCoreSbomLibrariesTests.LibraryWithoutLicenseIsAllowed;
var
  mSettings: TServerSettings;
  mLibrary: TCheckLibrary;
begin
  mSettings := TServerSettings.Default;
  mSettings.SbomLicenseDeny := ['*-*'];
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual('', mLibrary.License);
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(mLibrary.Verdict.Level));
end;

procedure TCoreSbomLibrariesTests.FingerprintFollowsTheSettings;
var
  mBase, mOther: TServerSettings;
  mPlain: string;
begin
  mBase := Setting('2.0.1', 'MIT');
  mPlain := (TCoreSbomLibraries.Create(mBase, Host) as ICheckLibraries).Fingerprint;
  Assert.AreEqual(mPlain, (TCoreSbomLibraries.Create(mBase, Host) as ICheckLibraries).Fingerprint, 'gleich bleibt gleich');
  mOther := Setting('2.0.2', 'MIT');
  Assert.AreNotEqual(mPlain, (TCoreSbomLibraries.Create(mOther, Host) as ICheckLibraries).Fingerprint, 'Version');
  mOther := mBase;
  mOther.SbomLicenseDeny := ['GPL-*'];
  Assert.AreNotEqual(mPlain, (TCoreSbomLibraries.Create(mOther, Host) as ICheckLibraries).Fingerprint, 'deny');
  mOther := mBase;
  mOther.SbomLicenseReview := ['MPL-*'];
  Assert.AreNotEqual(mPlain, (TCoreSbomLibraries.Create(mOther, Host) as ICheckLibraries).Fingerprint, 'review');
end;

procedure TCoreSbomLibrariesTests.UnknownProjectGivesNothing;
var
  mLibraries: ICheckLibraries;
begin
  mLibraries := TCoreSbomLibraries.Create(TServerSettings.Default, Host);
  Assert.AreEqual(0, Integer(Length(mLibraries.Incomplete(FProject.Path('gibt-es-nicht.dpr')))));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreSbomLibrariesTests);

end.
