unit Core.Sbom.Libraries.Tests;

// Tests von Core.Sbom.Libraries (#3614): Der Dienst für sbom-component-incomplete nennt die Bibliotheken des
// Projekts, denen Version oder Lizenz fehlt (erkannt oder in sbom.components eingetragen), mit Ordner, Zahl der
// Units und der Datei, aus der die Lizenz erkannt wurde.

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
  end;

implementation

uses
  System.SysUtils,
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
