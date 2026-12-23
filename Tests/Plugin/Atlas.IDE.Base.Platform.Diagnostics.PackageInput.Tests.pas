unit Atlas.IDE.Base.Platform.Diagnostics.PackageInput.Tests;

// Eingabe des Diagnosepakets aus dem Stand der IDE-Sitzung (#766, #3636): Versionen, Protokoll des Plugins, letzte
// Diagnosedaten; dieselbe Sammlung speist den Dialog „Problem melden“ und den Knopf „Auswerten“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdePackageInputTests = class
  public
    [Test]
    procedure TakesVersionsFromThisSession;
    [Test]
    procedure PointsToTheLogAndTheLastData;
    [Test]
    procedure BuildsTheInfoFile;
    [Test]
    procedure PointsToTheStabilityBook;
    /// <summary>Hauptthread-Zeit je Modul nur, solange sie gemessen wird.</summary>
    [Test]
    procedure TakesTheModuleTimesWhenMeasured;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Plugin.Diagnostics.Export,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Text.Stability.Book,
  Atlas.IDE.Base.Platform.Diagnostics.PackageInput;

procedure TAtlasIdePackageInputTests.TakesVersionsFromThisSession;
var
  mInput: TAtlasPackageInput;
begin
  mInput := TAtlasIdePackageInput.Current;
  Assert.AreEqual(TAtlasPluginVersion.cVersion, mInput.AtlasVersion);
  Assert.IsTrue(mInput.WindowsVersion <> '');
  Assert.IsTrue((mInput.Platform = 'Win32') or (mInput.Platform = 'Win64'));
  Assert.IsTrue(MinutesBetween(Now, mInput.Created) < 1, 'Stand von jetzt');
end;

procedure TAtlasIdePackageInputTests.PointsToTheLogAndTheLastData;
var
  mInput: TAtlasPackageInput;
begin
  mInput := TAtlasIdePackageInput.Current;
  Assert.AreEqual('atlas.log', ExtractFileName(mInput.PluginLog));
  Assert.AreEqual(TAtlasDiagnosticExport.LastDataFile, mInput.LastDataFile);
end;

procedure TAtlasIdePackageInputTests.BuildsTheInfoFile;
var
  mFiles: TAtlasPackageFiles;
begin
  mFiles := TAtlasDiagnosticPackage.Build(TAtlasIdePackageInput.Current, [TAtlasPackagePart.Versions]);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(TAtlasDiagnosticPackage.cInfoFileName, mFiles[0].Name);
  Assert.IsTrue(ContainsText(mFiles[0].Text, TAtlasPluginVersion.cVersion));
end;

procedure TAtlasIdePackageInputTests.PointsToTheStabilityBook;
var
  mInput: TAtlasPackageInput;
begin
  mInput := TAtlasIdePackageInput.Current;
  Assert.AreEqual(TStabilityBook.DefaultFile, mInput.StabilityLog);
  // Die Zeiten im Buch sind UTC: Der Zeitraum rechnet ab demselben Augenblick.
  Assert.IsTrue(SecondsBetween(TTimeZone.Local.ToUniversalTime(mInput.Created), mInput.CreatedUtc) < 1);
end;

procedure TAtlasIdePackageInputTests.TakesTheModuleTimesWhenMeasured;
var
  mWasEnabled: Boolean;
begin
  mWasEnabled := TAtlasModuleTime.Enabled;
  try
    TAtlasModuleTime.Enabled := False;
    Assert.AreEqual('', TAtlasIdePackageInput.Current.MainThreadJson);
    TAtlasModuleTime.Enabled := True;
    Assert.IsTrue(ContainsText(TAtlasIdePackageInput.Current.MainThreadJson, '"modules"'));
  finally
    TAtlasModuleTime.Enabled := False;
    TAtlasModuleTime.Enabled := mWasEnabled;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdePackageInputTests);

end.
