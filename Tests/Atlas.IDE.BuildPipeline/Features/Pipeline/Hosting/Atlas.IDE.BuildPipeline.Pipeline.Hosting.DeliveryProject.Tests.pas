unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryProject.Tests;

// Tests der Bereitstellung eines Projekts aus der .dproj (#2659): Dateien je Konfiguration und Plattform, abgeschaltete
// Plattformen und Dateien, fehlender Abschnitt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasIdeDeliveryProjectTests = class
  public
    /// <summary>Nur Dateien der Plattform; Pfade und $(BDS) bleiben wie in der .dproj.</summary>
    [Test]
    procedure ListsFilesOfThePlatform;
    /// <summary>Eine Konfiguration trifft nur ihre Dateien, leer gilt für alle; Groß-/Kleinschreibung egal.</summary>
    [Test]
    procedure ConfigurationNarrowsFiles;
    /// <summary>Abgeschaltete Plattform oder Datei (Enabled=false) zählt nicht.</summary>
    [Test]
    procedure DisabledPlatformOrFileIsNotDeployed;
    /// <summary>Eine andere, abgeschaltete Plattform derselben Datei schaltet die gesuchte nicht ab.</summary>
    [Test]
    procedure OtherPlatformDisabledDoesNotMatter;
    /// <summary>Ohne Abschnitt Deployment weiß die Prüfung nichts, mit leerem Abschnitt ist die Liste leer.</summary>
    [Test]
    procedure NoSectionIsUnknownEmptySectionIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryProject;

const
  cSample =
    '<Project><ProjectExtensions><BorlandProject><Deployment Version="4">' +
    '<DeployFile LocalName="Android64\Release\libKasse.so" Configuration="Release" Class="ProjectOutput">' +
    '<Platform Name="Android64"><RemoteName>libKasse.so</RemoteName><Overwrite>true</Overwrite></Platform>' +
    '</DeployFile>' +
    '<DeployFile LocalName="$(BDS)\bin\Artwork\Android\logo.png" Configuration="" Class="AndroidLauncherIcon36">' +
    '<Platform Name="Android64"><RemoteName>ic_launcher.png</RemoteName></Platform>' +
    '<Platform Name="Android"><Enabled>false</Enabled><RemoteName>ic_launcher.png</RemoteName></Platform>' +
    '</DeployFile>' +
    '<DeployFile LocalName="data\config.ini" Configuration="Debug" Class="File">' +
    '<Platform Name="Android64"><RemoteName>config.ini</RemoteName></Platform>' +
    '</DeployFile>' +
    '<DeployFile LocalName="data\off.ini" Class="File">' +
    '<Platform Name="Android64"><Enabled>false</Enabled><RemoteName>off.ini</RemoteName></Platform>' +
    '</DeployFile>' +
    '<DeployFile LocalName="data\skip.ini" Class="File" Enabled="false">' +
    '<Platform Name="Android64"><RemoteName>skip.ini</RemoteName></Platform>' +
    '</DeployFile>' +
    '<DeployFile LocalName="Win32\Release\Kasse.exe" Configuration="Release" Class="ProjectOutput">' +
    '<Platform Name="Win32"><RemoteName>Kasse.exe</RemoteName></Platform>' +
    '</DeployFile>' +
    '</Deployment></BorlandProject></ProjectExtensions></Project>';

procedure TAtlasIdeDeliveryProjectTests.ListsFilesOfThePlatform;
var
  mFiles: TArray<string>;
begin
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed(cSample, 'Release', 'Android64', mFiles));
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('Android64\Release\libKasse.so', mFiles[0]);
  Assert.AreEqual('$(BDS)\bin\Artwork\Android\logo.png', mFiles[1]);
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed(cSample, 'Release', 'Win32', mFiles));
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('Win32\Release\Kasse.exe', mFiles[0]);
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed(cSample, 'Release', 'iOSDevice64', mFiles));
  Assert.AreEqual(0, Integer(Length(mFiles)), 'keine Datei für diese Plattform');
end;

procedure TAtlasIdeDeliveryProjectTests.ConfigurationNarrowsFiles;
var
  mFiles: TArray<string>;
begin
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed(cSample, 'debug', 'ANDROID64', mFiles));
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('$(BDS)\bin\Artwork\Android\logo.png', mFiles[0], 'Configuration leer gilt für alle');
  Assert.AreEqual('data\config.ini', mFiles[1]);
end;

procedure TAtlasIdeDeliveryProjectTests.DisabledPlatformOrFileIsNotDeployed;
var
  mFiles: TArray<string>;
  mFile: string;
begin
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed(cSample, 'Release', 'Android64', mFiles));
  for mFile in mFiles do
  begin
    Assert.AreNotEqual('data\off.ini', mFile);
    Assert.AreNotEqual('data\skip.ini', mFile);
  end;
end;

procedure TAtlasIdeDeliveryProjectTests.OtherPlatformDisabledDoesNotMatter;
var
  mFiles: TArray<string>;
begin
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed(cSample, 'Release', 'Android64', mFiles));
  Assert.AreEqual('$(BDS)\bin\Artwork\Android\logo.png', mFiles[1], 'Android abgeschaltet, Android64 nicht');
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed(cSample, 'Release', 'Android', mFiles));
  Assert.AreEqual(0, Integer(Length(mFiles)), 'Android selbst ist abgeschaltet');
end;

procedure TAtlasIdeDeliveryProjectTests.NoSectionIsUnknownEmptySectionIsEmpty;
var
  mFiles: TArray<string>;
begin
  Assert.IsFalse(TAtlasIdeDeliveryProject.Deployed('<Project></Project>', 'Release', 'Android64', mFiles));
  Assert.AreEqual(0, Integer(Length(mFiles)));
  Assert.IsFalse(TAtlasIdeDeliveryProject.Deployed('', 'Release', 'Android64', mFiles));
  Assert.IsTrue(TAtlasIdeDeliveryProject.Deployed('<Project><Deployment Version="4"/></Project>', 'Release',
    'Android64', mFiles));
  Assert.AreEqual(0, Integer(Length(mFiles)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeDeliveryProjectTests);

end.
