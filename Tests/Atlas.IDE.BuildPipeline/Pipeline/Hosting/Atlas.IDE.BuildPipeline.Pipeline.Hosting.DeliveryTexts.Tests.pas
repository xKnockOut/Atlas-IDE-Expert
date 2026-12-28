unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryTexts.Tests;

// Tests der Texte zur Prüfung von SDK und Bereitstellung (#2659) in beiden Sprachen, ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryTextsTests = class
  public
    [TearDown]
    procedure BackToGerman;
    /// <summary>Befund je Art: Regel-ID vorn, Name, Herkunft, Konfiguration und Plattform; Hinweis, wo zu ändern.
    /// </summary>
    [Test]
    procedure FindingTextNamesWhatAndWhere;
    /// <summary>Die Herkunft einer Datei hat einen eigenen Namen.</summary>
    [Test]
    procedure OriginsHaveNames;
    /// <summary>Kopfzeile je Schritt; mit der Stufe aus der Zuordnung nach Branch auch deren Herkunft.</summary>
    [Test]
    procedure HeadlineCountsFindingsAndNamesTheLevel;
    /// <summary>Grund des Abbruchs nennt die Zahl der Befunde.</summary>
    [Test]
    procedure BlockReasonCountsFindings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryTexts;

function Finding(AIssue: TAtlasDeliveryIssue; const ARule, AValue: string; AOrigin: TAtlasDeliveryOrigin):
  TAtlasDeliveryFinding;
begin
  Result := Default(TAtlasDeliveryFinding);
  Result.Issue := AIssue;
  Result.Rule := ARule;
  Result.Platform := 'Android64';
  Result.Value := AValue;
  Result.Origin := AOrigin;
end;

procedure TAtlasDeliveryTextsTests.BackToGerman;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasDeliveryTextsTests.FindingTextNamesWhatAndWhere;
var
  mFinding: TAtlasDeliveryFinding;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('[delivery-sdk] Für Android64 ist kein SDK eingerichtet. Einrichten: Tools › Optionen › ' +
    'Bereitstellung › SDK-Manager.',
    TAtlasDeliveryTexts.FindingText(Finding(TAtlasDeliveryIssue.SdkMissing, 'delivery-sdk', '',
    TAtlasDeliveryOrigin.Required), 'Release'));
  Assert.IsTrue(TAtlasDeliveryTexts.FindingText(Finding(TAtlasDeliveryIssue.SdkNotAssigned, 'delivery-sdk', '',
    TAtlasDeliveryOrigin.Required), 'Release').Contains('kein SDK als Standard'));
  mFinding := Finding(TAtlasDeliveryIssue.SdkPathMissing, 'delivery-sdk', 'C:\SDK\ndk', TAtlasDeliveryOrigin.Required);
  mFinding.Profile := 'Android 13';
  Assert.AreEqual('[delivery-sdk] Der Pfad C:\SDK\ndk des SDKs „Android 13“ (Android64) fehlt. Ändern: Tools › ' +
    'Optionen › Bereitstellung › SDK-Manager.', TAtlasDeliveryTexts.FindingText(mFinding, 'Release'));
  Assert.AreEqual('[delivery-files] libsqlite3.so (external) fehlt in der Bereitstellung (Release, Android64). ' +
    'Ändern: Projekt › Bereitstellung.', TAtlasDeliveryTexts.FindingText(Finding(TAtlasDeliveryIssue.NotDeployed,
    'delivery-files', 'libsqlite3.so', TAtlasDeliveryOrigin.External), 'Release'));
  mFinding := Finding(TAtlasDeliveryIssue.NotInOutput, 'delivery-files', 'sqlite3.dll', TAtlasDeliveryOrigin.Load);
  mFinding.Platform := 'Win64';
  mFinding.Folder := 'C:\p\Win64\Release';
  Assert.AreEqual('[delivery-files] sqlite3.dll (LoadLibrary) fehlt im Ordner der EXE (Release, Win64): ' +
    'C:\p\Win64\Release', TAtlasDeliveryTexts.FindingText(mFinding, 'Release'));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.IsTrue(TAtlasDeliveryTexts.FindingText(Finding(TAtlasDeliveryIssue.NotDeployed, 'delivery-files',
    'libsqlite3.so', TAtlasDeliveryOrigin.External), 'Release').Contains('is missing in the deployment'));
end;

procedure TAtlasDeliveryTextsTests.OriginsHaveNames;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('external', TAtlasDeliveryTexts.OriginName(TAtlasDeliveryOrigin.External));
  Assert.AreEqual('LoadLibrary', TAtlasDeliveryTexts.OriginName(TAtlasDeliveryOrigin.Load));
  Assert.AreEqual('FireDAC-Treiber', TAtlasDeliveryTexts.OriginName(TAtlasDeliveryOrigin.Driver));
  Assert.AreEqual('deployment.required', TAtlasDeliveryTexts.OriginName(TAtlasDeliveryOrigin.Required));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('FireDAC driver', TAtlasDeliveryTexts.OriginName(TAtlasDeliveryOrigin.Driver));
end;

procedure TAtlasDeliveryTextsTests.HeadlineCountsFindingsAndNamesTheLevel;
var
  mInfo: TAtlasDeliveryRunInfo;
  mByBranch: TAtlasGateLevel;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mInfo := Default(TAtlasDeliveryRunInfo);
  mInfo.Part := TAtlasDeliveryPart.Sdk;
  mInfo.Platform := 'Android64';
  mInfo.Findings := [Finding(TAtlasDeliveryIssue.SdkMissing, 'delivery-sdk', '', TAtlasDeliveryOrigin.Required),
    Finding(TAtlasDeliveryIssue.SdkNotAssigned, 'delivery-sdk', '', TAtlasDeliveryOrigin.Required)];
  Assert.AreEqual('SDK-Prüfung: 2 Befund(e) in Kasse.dproj (Release, Android64):', TAtlasDeliveryTexts.Headline(mInfo,
    'C:\p\Kasse.dproj', 'Release', TAtlasGateBranches.Resolve(nil, '', TAtlasBuildGate.Warn)));
  mInfo.Part := TAtlasDeliveryPart.Files;
  mByBranch := TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse('main=block'), 'main', TAtlasBuildGate.Warn);
  Assert.IsTrue(TAtlasDeliveryTexts.Headline(mInfo, 'C:\p\Kasse.dproj', 'Release', mByBranch).StartsWith(
    'Bereitstellungsprüfung: 2 Befund(e) in Kasse.dproj (Release, Android64):'));
  Assert.IsTrue(TAtlasDeliveryTexts.Headline(mInfo, 'C:\p\Kasse.dproj', 'Release', mByBranch).Contains('main'),
    'die Herkunft der Stufe nennt den Branch');
end;

procedure TAtlasDeliveryTextsTests.BlockReasonCountsFindings;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('3 Befund(e) der Prüfung von SDK und Bereitstellung', TAtlasDeliveryTexts.BlockReason(3));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('3 finding(s) of the SDK and deployment check', TAtlasDeliveryTexts.BlockReason(3));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryTextsTests);

end.
