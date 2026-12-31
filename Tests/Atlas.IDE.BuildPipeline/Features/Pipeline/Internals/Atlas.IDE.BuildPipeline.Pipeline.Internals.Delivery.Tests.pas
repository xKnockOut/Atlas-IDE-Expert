unit Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery.Tests;

// Tests für die Prüfung von SDK und Bereitstellung vor dem Bauen (#2659) mit gefälschten Angaben, ohne IDE und
// Server: welche Plattformen ein SDK brauchen, die Befunde zum SDK, der Abgleich von Bibliotheken und Pflichtdateien
// mit der Bereitstellung und dem Ordner neben der EXE, die Entscheidung warn/block mit einmaligem Übersteuern und
// der Ablauf über die Compile-Ereignisse (#527).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryTests = class
  public
    [Test]
    procedure OnlyPlatformsOutsideWindowsNeedASdk;
    [Test]
    procedure SettingsOfTheTwoSteps;
    [Test]
    procedure MissingSdkIsReported;
    [Test]
    procedure SdkNotAssignedAndMissingPaths;
    [Test]
    procedure UnknownSdkOrWindowsGivesNoFinding;
    [Test]
    procedure DeployedFilesMatchByFileName;
    [Test]
    procedure FilesMissingInTheDeploymentAreReportedWithTheirPlace;
    [Test]
    procedure EachMissingFileIsReportedOnce;
    [Test]
    procedure FilesNextToTheExe;
    [Test]
    procedure WithoutFolderOrListNothingIsReported;
    [Test]
    procedure FindingsKeyIsStable;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery;

const
  cProject = 'C:\P\Kasse.dproj';

function Linux64Sdk(APresent, AAssigned: Boolean): TAtlasDeliverySdk;
begin
  Result := Default(TAtlasDeliverySdk);
  Result.Needed := True;
  Result.Known := True;
  Result.Profile := 'ubuntu-build';
  Result.Present := APresent;
  Result.Assigned := AAssigned;
end;

function SdkInput(const APlatform: string; const ASdk: TAtlasDeliverySdk): TAtlasDeliveryInput;
begin
  Result := Default(TAtlasDeliveryInput);
  Result.Project := cProject;
  Result.Configuration := 'Release';
  Result.Platform := APlatform;
  Result.Sdk := ASdk;
end;

function LibraryFile(const AName: string; AOrigin: TAtlasDeliveryOrigin; const AFileName: string;
  ALine: Integer): TAtlasDeliveryFile;
begin
  Result := Default(TAtlasDeliveryFile);
  Result.Name := AName;
  Result.Origin := AOrigin;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function FilesInput(const APlatform: string; const AFiles: TAtlasDeliveryFiles): TAtlasDeliveryInput;
begin
  Result := Default(TAtlasDeliveryInput);
  Result.Project := cProject;
  Result.Configuration := 'Release';
  Result.Platform := APlatform;
  Result.Files := AFiles;
end;

function Project(const APlatform: string; AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProject;
  Result.Kind := AKind;
  Result.Configuration := 'Release';
  Result.Platform := APlatform;
end;

{ TAtlasDeliveryTests }

procedure TAtlasDeliveryTests.OnlyPlatformsOutsideWindowsNeedASdk;
begin
  Assert.IsFalse(TAtlasDelivery.NeedsSdk('Win32'));
  Assert.IsFalse(TAtlasDelivery.NeedsSdk('Win64'));
  Assert.IsFalse(TAtlasDelivery.NeedsSdk(''));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('Linux64'));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('OSXARM64'));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('Android64'));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('iOSDevice64'));
  Assert.IsTrue(TAtlasDelivery.RunsAfter(TAtlasDeliveryPart.Files, 'Win64'));
  Assert.IsFalse(TAtlasDelivery.RunsAfter(TAtlasDeliveryPart.Sdk, 'Win64'));
  Assert.IsFalse(TAtlasDelivery.RunsAfter(TAtlasDeliveryPart.Files, 'Linux64'));
end;

procedure TAtlasDeliveryTests.SettingsOfTheTwoSteps;
var
  mSdk, mFiles: TAtlasDeliverySettings;
  mLevel: TAtlasGateLevel;
begin
  mLevel := TAtlasGateBranches.Resolve(nil, '', TAtlasBuildGate.Block);
  mSdk := TAtlasDeliverySettings.ForSdk(True, mLevel, True);
  Assert.IsTrue(mSdk.Enabled);
  Assert.IsTrue(mSdk.Gate = TAtlasBuildGate.Block);
  Assert.IsTrue(mSdk.OverrideOffered);
  Assert.IsFalse(TAtlasDeliverySettings.ForSdk(False, mLevel, True).Enabled, 'sdkCheck aus: kein Schritt');
  mFiles := TAtlasDeliverySettings.ForFiles('warn', False);
  Assert.IsTrue(mFiles.Enabled);
  Assert.IsTrue(mFiles.Gate = TAtlasBuildGate.Warn);
  Assert.IsFalse(mFiles.Level.ByBranch, 'deploymentCheck kennt keine Zuordnung nach Branch');
  Assert.IsFalse(TAtlasDeliverySettings.ForFiles('off', False).Enabled, 'off: kein Schritt');
  Assert.IsTrue(TAtlasDeliverySettings.ForFiles('block', False).Gate = TAtlasBuildGate.Block);
  Assert.IsFalse(TAtlasDeliverySettings.ForFiles('unsinn', False).Enabled, 'Unbekanntes gilt wie off');
end;

procedure TAtlasDeliveryTests.MissingSdkIsReported;
var
  mFindings: TAtlasDeliveryFindings;
begin
  mFindings := TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', Linux64Sdk(False, False)));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.SdkMissing);
  Assert.AreEqual('delivery-sdk', mFindings[0].Rule);
  Assert.AreEqual('Linux64', mFindings[0].Platform);
  Assert.AreEqual('', mFindings[0].Value);
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', Linux64Sdk(True, True))))),
    'SDK da und zugeordnet: kein Befund');
end;

procedure TAtlasDeliveryTests.SdkNotAssignedAndMissingPaths;
var
  mSdk: TAtlasDeliverySdk;
  mFindings: TAtlasDeliveryFindings;
begin
  mFindings := TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', Linux64Sdk(True, False)));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.SdkNotAssigned);
  Assert.AreEqual('', mFindings[0].Value);
  mSdk := Linux64Sdk(True, True);
  mSdk.MissingPaths := ['C:\SDK\ubuntu\usr\lib', 'C:\SDK\ubuntu\lib'];
  mFindings := TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', mSdk));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.SdkPathMissing);
  Assert.AreEqual('C:\SDK\ubuntu\lib', mFindings[1].Value);
  Assert.AreEqual('ubuntu-build', mFindings[1].Profile, 'das SDK-Profil, zu dem der Pfad gehört');
end;

procedure TAtlasDeliveryTests.UnknownSdkOrWindowsGivesNoFinding;
var
  mSdk: TAtlasDeliverySdk;
begin
  mSdk := Linux64Sdk(False, False);
  mSdk.Known := False;
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', mSdk)))),
    'die IDE weiß nichts (Starter-Edition): nicht raten');
  mSdk := Linux64Sdk(False, False);
  mSdk.Needed := False;
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateSdk(SdkInput('Win64', mSdk)))),
    'Windows braucht kein SDK');
end;

procedure TAtlasDeliveryTests.DeployedFilesMatchByFileName;
begin
  Assert.IsTrue(TAtlasDelivery.IsDeployed('sqlite3.dll', ['..\lib\SQLite3.DLL']));
  Assert.IsTrue(TAtlasDelivery.IsDeployed('sqlite3', ['libs/sqlite3.dll']), 'Name ohne Endung');
  Assert.IsTrue(TAtlasDelivery.IsDeployed('libfoo.so', ['out/libfoo.so.1']), 'Versionsendung');
  Assert.IsTrue(TAtlasDelivery.IsDeployed('config\app.ini', ['x\app.ini']), 'Pflichtdatei mit Pfad: nur der Name');
  Assert.IsFalse(TAtlasDelivery.IsDeployed('sqlite3.dll', ['libpq.dll']));
  Assert.IsFalse(TAtlasDelivery.IsDeployed('sqlite3.dll', nil));
end;

procedure TAtlasDeliveryTests.FilesMissingInTheDeploymentAreReportedWithTheirPlace;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
begin
  mInput := FilesInput('Linux64', [LibraryFile('libsqlite3.so', TAtlasDeliveryOrigin.External, 'C:\P\Kasse.Db.Lite.pas', 14),
    LibraryFile('libssl.so', TAtlasDeliveryOrigin.Load, 'C:\P\Kasse.Net.pas', 8)]);
  mInput.HasDeployment := True;
  mInput.Deployed := ['libs/libssl.so.3'];
  mFindings := TAtlasDelivery.EvaluateFiles(mInput, nil);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.NotDeployed);
  Assert.AreEqual('delivery-files', mFindings[0].Rule);
  Assert.AreEqual('libsqlite3.so', mFindings[0].Value);
  Assert.IsTrue(mFindings[0].Origin = TAtlasDeliveryOrigin.External);
  Assert.AreEqual('C:\P\Kasse.Db.Lite.pas', mFindings[0].FileName);
  Assert.AreEqual(14, mFindings[0].Line);
  Assert.AreEqual('', mFindings[0].Folder);
end;

procedure TAtlasDeliveryTests.EachMissingFileIsReportedOnce;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
begin
  mInput := FilesInput('Linux64', [LibraryFile('libpq.so', TAtlasDeliveryOrigin.Driver, 'C:\P\A.pas', 3),
    LibraryFile('LIBPQ.so.5', TAtlasDeliveryOrigin.Load, 'C:\P\B.pas', 9), LibraryFile('', TAtlasDeliveryOrigin.Load, '', 0)]);
  mInput.HasDeployment := True;
  mFindings := TAtlasDelivery.EvaluateFiles(mInput, nil);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'dieselbe Datei in zwei Units: einmal, ohne Namen: gar nicht');
  Assert.AreEqual('C:\P\A.pas', mFindings[0].FileName, 'die erste Fundstelle');
end;

procedure TAtlasDeliveryTests.FilesNextToTheExe;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
  mAsked: string;
begin
  mInput := FilesInput('Win64', [LibraryFile('sqlite3', TAtlasDeliveryOrigin.External, 'C:\P\Lite.pas', 14),
    LibraryFile('libcrypto-3.dll', TAtlasDeliveryOrigin.Load, 'C:\P\Net.pas', 20),
    LibraryFile('config/app.ini', TAtlasDeliveryOrigin.Required, '', 0)]);
  mInput.OutputFolder := 'C:\P\Win64\Release\';
  mFindings := TAtlasDelivery.EvaluateFiles(mInput,
    function(const APath: string): Boolean
    begin
      mAsked := mAsked + APath + ';';
      Result := SameText(APath, 'C:\P\Win64\Release\sqlite3.dll') or SameText(APath, 'C:\P\Win64\Release\config\app.ini');
    end);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.NotInOutput);
  Assert.AreEqual('libcrypto-3.dll', mFindings[0].Value);
  Assert.AreEqual('C:\P\Win64\Release\', mFindings[0].Folder);
  Assert.IsTrue(mAsked.Contains('C:\P\Win64\Release\sqlite3;'), 'zuerst der Name, wie er dasteht');
  Assert.IsTrue(mAsked.Contains('C:\P\Win64\Release\config\app.ini;'), '/ wird zu \');
end;

procedure TAtlasDeliveryTests.WithoutFolderOrListNothingIsReported;
var
  mInput: TAtlasDeliveryInput;
begin
  mInput := FilesInput('Win64', [LibraryFile('sqlite3.dll', TAtlasDeliveryOrigin.External, 'C:\P\Lite.pas', 14)]);
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateFiles(mInput,
    function(const APath: string): Boolean
    begin
      Result := False;
    end))), 'ohne Ordner nicht bestimmbar');
  mInput.OutputFolder := 'C:\P\Win64\Release';
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateFiles(mInput, nil))), 'ohne Dateisystem nicht bestimmbar');
end;

procedure TAtlasDeliveryTests.FindingsKeyIsStable;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
begin
  mInput := SdkInput('Linux64', Linux64Sdk(False, False));
  mFindings := TAtlasDelivery.EvaluateSdk(mInput);
  Assert.AreEqual(TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Sdk, mInput, mFindings),
    TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Sdk, mInput, TAtlasDelivery.EvaluateSdk(mInput)));
  Assert.AreNotEqual(TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Sdk, mInput, mFindings),
    TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Files, mInput, mFindings), 'je Schritt ein anderer Schlüssel');
end;

end.
