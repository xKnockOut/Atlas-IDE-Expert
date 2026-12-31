unit Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryPage.Tests;

// Tests für die Seite „Auslieferung“ (#2661) ohne IDE: Symbolgrößen, doppelte Ressourcennamen und die Ampel je Punkt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryPageTests = class
  private
    FFolder: string;
    /// <summary>Liest die .dproj mit dem Text ADproj aus dem Testordner.</summary>
    function ResourcesOf(const ADproj: string): TAtlasDeliveryPageInput;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IcoSizesReadsTheDirectory;
    [Test]
    procedure IcoWidthZeroMeans256;
    [Test]
    procedure NoIconFormatHasNoSizes;
    [Test]
    procedure MissingSizesAreListedInOrder;
    [Test]
    procedure DuplicateResourceNamesOfTheSameType;
    [Test]
    procedure SameNameOfAnotherTypeIsNoDuplicate;
    [Test]
    procedure CommentsAndPreprocessorLinesAreSkipped;
    [Test]
    procedure SwitchedOffPointsAreOff;
    [Test]
    procedure UnreadPointsAreUnknown;
    [Test]
    procedure ReleaseFindingsTurnTheReleaseRowRed;
    [Test]
    procedure VersionFindingsStayInTheVersionRow;
    [Test]
    procedure UnchangedVersionIsYellow;
    /// <summary>#4569: Keine Antwort zur Stückliste oder zu Schwachstellen hält den Build nie an: gelb.</summary>
    [Test]
    procedure UncheckedBillOfMaterialsIsYellow;
    /// <summary>#4569: Verstöße der Stückliste bleiben rot, auch neben einem Hinweis.</summary>
    [Test]
    procedure SbomViolationsStayRed;
    [Test]
    procedure DpiUnawareIsAManifestFinding;
    [Test]
    procedure IconWithMissingSizeIsYellowAndWithoutSizesRed;
    [Test]
    procedure DuplicateResourcesAreRed;
    [Test]
    procedure DeploymentFindingsAreRed;
    [Test]
    procedure OverallIsTheWorstLight;
    [Test]
    procedure OverallIgnoresUnknownAndOff;
    [Test]
    procedure EmptyChecksMeanAllPoints;
    [Test]
    procedure NamedChecksAreTheOnlyOnes;
    [Test]
    procedure MinusSwitchesAPointOff;
    [Test]
    procedure UnknownNamesAreIgnored;
    /// <summary>Die Ausgabedatei liegt im aufgelösten Ausgabeordner relativ zum Projekt; ohne Ordner fehlt sie.
    /// </summary>
    [Test]
    procedure OutputFileFollowsTheOutputFolder;
    /// <summary>Symbol und Ressourcenskripte liest die Seite relativ zur .dproj; ein fehlendes Skript entfällt.
    /// </summary>
    [Test]
    procedure IconAndScriptsAreReadNextToTheProject;
    /// <summary>Ohne lesbare .dproj bleibt beides unbekannt, ohne eigenes Symbol nur das Symbol.</summary>
    [Test]
    procedure UnreadableFilesStayUnknown;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryPage;

/// <summary>Der geprüfte Provider hinter seinem Vertrag.</summary>
function Page: IAtlasDeliveryPage;
begin
  Result := TAtlasDeliveryPage.Create;
end;

/// <summary>Verzeichnis einer .ico mit den Seitenlängen ASizes (0 = 256).</summary>
function IcoOf(const ASizes: array of Byte): TBytes;
var
  mIndex: Integer;
begin
  SetLength(Result, 6 + 16 * Length(ASizes));
  FillChar(Result[0], Length(Result), 0);
  Result[2] := 1;
  Result[4] := Length(ASizes);
  for mIndex := 0 to High(ASizes) do
  begin
    Result[6 + 16 * mIndex] := ASizes[mIndex];
    Result[7 + 16 * mIndex] := ASizes[mIndex];
  end;
end;

function Everything: TAtlasDeliveryPageInput;
begin
  Result := Default(TAtlasDeliveryPageInput);
  Result.Checks := [Low(TAtlasDeliveryPoint)..High(TAtlasDeliveryPoint)];
  Result.ReleaseKnown := True;
  Result.DeploymentKnown := True;
  Result.IconKnown := True;
  Result.IconBytes := IcoOf([16, 32, 48, 0]);
  Result.ResourcesKnown := True;
end;

function FindingOf(AIssue: TAtlasReleaseIssue): TAtlasReleaseFinding;
begin
  Result := Default(TAtlasReleaseFinding);
  Result.Issue := AIssue;
end;

/// <summary>Befund der Stückliste der Art AKind.</summary>
function SbomFinding(AKind: TAtlasReleaseSbomKind): TAtlasReleaseFinding;
begin
  Result := FindingOf(TAtlasReleaseIssue.Sbom);
  Result.SbomKind := AKind;
end;

function RowOf(const ARows: TAtlasDeliveryRows; APoint: TAtlasDeliveryPoint): TAtlasDeliveryRow;
begin
  Result := ARows[Ord(APoint)];
end;

procedure TAtlasDeliveryPageTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDeliveryPage' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasDeliveryPageTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasDeliveryPageTests.ResourcesOf(const ADproj: string): TAtlasDeliveryPageInput;
var
  mProject: string;
begin
  mProject := TPath.Combine(FFolder, 'Kasse.dproj');
  TFile.WriteAllText(mProject, ADproj, TEncoding.UTF8);
  Result := Default(TAtlasDeliveryPageInput);
  Page.ReadResources(mProject, Result);
end;

procedure TAtlasDeliveryPageTests.IcoSizesReadsTheDirectory;
var
  mSizes: TArray<Integer>;
begin
  mSizes := TAtlasDeliveryPage.IcoSizes(IcoOf([16, 32, 48]));
  Assert.AreEqual(3, Integer(Length(mSizes)));
  Assert.AreEqual(16, mSizes[0]);
  Assert.AreEqual(48, mSizes[2]);
end;

procedure TAtlasDeliveryPageTests.IcoWidthZeroMeans256;
begin
  Assert.AreEqual(256, TAtlasDeliveryPage.IcoSizes(IcoOf([0]))[0]);
end;

procedure TAtlasDeliveryPageTests.NoIconFormatHasNoSizes;
var
  mPng: TBytes;
begin
  mPng := TBytes.Create(137, 80, 78, 71, 13, 10, 26, 10);
  Assert.AreEqual(0, Integer(Length(TAtlasDeliveryPage.IcoSizes(mPng))));
  Assert.AreEqual(0, Integer(Length(TAtlasDeliveryPage.IcoSizes(nil))));
  // Verzeichnis meldet mehr Einträge, als die Datei hat.
  mPng := IcoOf([16, 32]);
  mPng[4] := 9;
  Assert.AreEqual(0, Integer(Length(TAtlasDeliveryPage.IcoSizes(mPng))));
end;

procedure TAtlasDeliveryPageTests.MissingSizesAreListedInOrder;
var
  mMissing: TArray<Integer>;
begin
  mMissing := TAtlasDeliveryPage.MissingIconSizes([256, 16]);
  Assert.AreEqual(2, Integer(Length(mMissing)));
  Assert.AreEqual(32, mMissing[0]);
  Assert.AreEqual(48, mMissing[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasDeliveryPage.MissingIconSizes([16, 32, 48, 256, 64]))));
end;

procedure TAtlasDeliveryPageTests.DuplicateResourceNamesOfTheSameType;
var
  mDuplicates: TArray<string>;
begin
  mDuplicates := TAtlasDeliveryPage.DuplicateResources('MAINICON ICON "a.ico"' + sLineBreak +
    'Logo BITMAP "b.bmp"' + sLineBreak + 'mainicon ICON "c.ico"');
  Assert.AreEqual(1, Integer(Length(mDuplicates)));
  Assert.AreEqual('ICON MAINICON', mDuplicates[0]);
end;

procedure TAtlasDeliveryPageTests.SameNameOfAnotherTypeIsNoDuplicate;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasDeliveryPage.DuplicateResources('Logo ICON "a.ico"' + sLineBreak +
    'Logo BITMAP "b.bmp"'))));
end;

procedure TAtlasDeliveryPageTests.CommentsAndPreprocessorLinesAreSkipped;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasDeliveryPage.DuplicateResources('// A ICON "a.ico"' + sLineBreak +
    '// A ICON "a.ico"' + sLineBreak + '#define A ICON' + sLineBreak + '#define A ICON'))));
end;

procedure TAtlasDeliveryPageTests.SwitchedOffPointsAreOff;
var
  mInput: TAtlasDeliveryPageInput;
  mRows: TAtlasDeliveryRows;
begin
  mInput := Everything;
  mInput.Checks := [TAtlasDeliveryPoint.Icon];
  mRows := Page.Evaluate(mInput);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Off), Ord(RowOf(mRows, TAtlasDeliveryPoint.Release).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Green), Ord(RowOf(mRows, TAtlasDeliveryPoint.Icon).Light));
end;

procedure TAtlasDeliveryPageTests.UnreadPointsAreUnknown;
var
  mInput: TAtlasDeliveryPageInput;
  mRows: TAtlasDeliveryRows;
begin
  mInput := Everything;
  mInput.ReleaseKnown := False;
  mInput.DeploymentKnown := False;
  mInput.IconKnown := False;
  mInput.ResourcesKnown := False;
  mRows := Page.Evaluate(mInput);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Unknown), Ord(RowOf(mRows, TAtlasDeliveryPoint.Release).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Unknown), Ord(RowOf(mRows, TAtlasDeliveryPoint.Version).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Unknown), Ord(RowOf(mRows, TAtlasDeliveryPoint.Manifest).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Unknown), Ord(RowOf(mRows, TAtlasDeliveryPoint.Icon).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Unknown), Ord(RowOf(mRows, TAtlasDeliveryPoint.Resources).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Unknown), Ord(RowOf(mRows, TAtlasDeliveryPoint.Deployment).Light));
end;

procedure TAtlasDeliveryPageTests.ReleaseFindingsTurnTheReleaseRowRed;
var
  mInput: TAtlasDeliveryPageInput;
  mRow: TAtlasDeliveryRow;
begin
  mInput := Everything;
  mInput.Release := [FindingOf(TAtlasReleaseIssue.DebugInfo), FindingOf(TAtlasReleaseIssue.Assertions)];
  mRow := RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Release);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Red), Ord(mRow.Light));
  Assert.AreEqual(2, Integer(mRow.Count));
end;

procedure TAtlasDeliveryPageTests.VersionFindingsStayInTheVersionRow;
var
  mInput: TAtlasDeliveryPageInput;
  mRows: TAtlasDeliveryRows;
begin
  mInput := Everything;
  mInput.Release := [FindingOf(TAtlasReleaseIssue.VersionMismatch)];
  mRows := Page.Evaluate(mInput);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Green), Ord(RowOf(mRows, TAtlasDeliveryPoint.Release).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Red), Ord(RowOf(mRows, TAtlasDeliveryPoint.Version).Light));
end;

procedure TAtlasDeliveryPageTests.UnchangedVersionIsYellow;
var
  mInput: TAtlasDeliveryPageInput;
begin
  mInput := Everything;
  mInput.Release := [FindingOf(TAtlasReleaseIssue.VersionUnchanged)];
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Yellow),
    Ord(RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Version).Light));
end;

procedure TAtlasDeliveryPageTests.UncheckedBillOfMaterialsIsYellow;
var
  mInput: TAtlasDeliveryPageInput;
  mRow: TAtlasDeliveryRow;
begin
  mInput := Everything;
  mInput.Release := [SbomFinding(TAtlasReleaseSbomKind.NotChecked)];
  mRow := RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Release);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Yellow), Ord(mRow.Light), 'NotChecked');
  Assert.AreEqual(1, Integer(mRow.Count));
  mInput.Release := [SbomFinding(TAtlasReleaseSbomKind.VulnerabilitiesUnchecked)];
  mRow := RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Release);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Yellow), Ord(mRow.Light), 'VulnerabilitiesUnchecked');
end;

procedure TAtlasDeliveryPageTests.SbomViolationsStayRed;
var
  mInput: TAtlasDeliveryPageInput;
begin
  mInput := Everything;
  mInput.Release := [SbomFinding(TAtlasReleaseSbomKind.NotChecked), SbomFinding(TAtlasReleaseSbomKind.LicenseDenied)];
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Red),
    Ord(RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Release).Light));
end;

procedure TAtlasDeliveryPageTests.DpiUnawareIsAManifestFinding;
var
  mInput: TAtlasDeliveryPageInput;
  mRows: TAtlasDeliveryRows;
begin
  mInput := Everything;
  mInput.Release := [FindingOf(TAtlasReleaseIssue.DpiUnaware)];
  mRows := Page.Evaluate(mInput);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Yellow), Ord(RowOf(mRows, TAtlasDeliveryPoint.Manifest).Light));
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Green), Ord(RowOf(mRows, TAtlasDeliveryPoint.Release).Light));
end;

procedure TAtlasDeliveryPageTests.IconWithMissingSizeIsYellowAndWithoutSizesRed;
var
  mInput: TAtlasDeliveryPageInput;
  mRow: TAtlasDeliveryRow;
begin
  mInput := Everything;
  mInput.IconBytes := IcoOf([16, 32]);
  mRow := RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Icon);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Yellow), Ord(mRow.Light));
  Assert.AreEqual(2, Integer(mRow.Count));
  mInput.IconBytes := TBytes.Create(1, 2, 3);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Red),
    Ord(RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Icon).Light));
end;

procedure TAtlasDeliveryPageTests.DuplicateResourcesAreRed;
var
  mInput: TAtlasDeliveryPageInput;
  mRow: TAtlasDeliveryRow;
begin
  mInput := Everything;
  SetLength(mInput.Resources, 1);
  mInput.Resources[0].FileName := 'App.rc';
  mInput.Resources[0].Text := 'A ICON "a.ico"' + sLineBreak + 'A ICON "b.ico"';
  mRow := RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Resources);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Red), Ord(mRow.Light));
  Assert.AreEqual(1, Integer(mRow.Count));
  Assert.AreEqual('App.rc: ICON A', mRow.Detail);
end;

procedure TAtlasDeliveryPageTests.DeploymentFindingsAreRed;
var
  mInput: TAtlasDeliveryPageInput;
  mRow: TAtlasDeliveryRow;
begin
  mInput := Everything;
  SetLength(mInput.Deployment, 1);
  mInput.Deployment[0].Issue := TAtlasDeliveryIssue.NotDeployed;
  mInput.Deployment[0].Value := 'libfoo.so';
  mRow := RowOf(Page.Evaluate(mInput), TAtlasDeliveryPoint.Deployment);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Red), Ord(mRow.Light));
  Assert.AreEqual('libfoo.so', mRow.Detail);
end;

procedure TAtlasDeliveryPageTests.OverallIsTheWorstLight;
var
  mInput: TAtlasDeliveryPageInput;
begin
  mInput := Everything;
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Green), Ord(Page.Overall(Page.Evaluate(mInput))));
  mInput.IconBytes := IcoOf([16]);
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Yellow),
    Ord(Page.Overall(Page.Evaluate(mInput))));
  mInput.Release := [FindingOf(TAtlasReleaseIssue.DebugInfo)];
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Red), Ord(Page.Overall(Page.Evaluate(mInput))));
end;

procedure TAtlasDeliveryPageTests.OverallIgnoresUnknownAndOff;
var
  mInput: TAtlasDeliveryPageInput;
begin
  mInput := Everything;
  mInput.Checks := [TAtlasDeliveryPoint.Icon, TAtlasDeliveryPoint.Resources];
  mInput.ResourcesKnown := False;
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Green), Ord(Page.Overall(Page.Evaluate(mInput))));
  mInput.Checks := [];
  Assert.AreEqual(Ord(TAtlasDeliveryLight.Off), Ord(Page.Overall(Page.Evaluate(mInput))));
end;

procedure TAtlasDeliveryPageTests.EmptyChecksMeanAllPoints;
begin
  Assert.IsTrue(Page.ParseChecks('') = [Low(TAtlasDeliveryPoint)..High(TAtlasDeliveryPoint)]);
end;

procedure TAtlasDeliveryPageTests.NamedChecksAreTheOnlyOnes;
begin
  Assert.IsTrue(Page.ParseChecks('Icon, resources') =
    [TAtlasDeliveryPoint.Icon, TAtlasDeliveryPoint.Resources]);
end;

procedure TAtlasDeliveryPageTests.MinusSwitchesAPointOff;
begin
  Assert.IsTrue(Page.ParseChecks('-icon;-Manifest') =
    [Low(TAtlasDeliveryPoint)..High(TAtlasDeliveryPoint)] - [TAtlasDeliveryPoint.Icon, TAtlasDeliveryPoint.Manifest]);
  Assert.IsTrue(Page.ParseChecks('icon,version,-icon') = [TAtlasDeliveryPoint.Version]);
end;

procedure TAtlasDeliveryPageTests.UnknownNamesAreIgnored;
begin
  Assert.IsTrue(Page.ParseChecks('foo,-bar') =
    [Low(TAtlasDeliveryPoint)..High(TAtlasDeliveryPoint)]);
end;

procedure TAtlasDeliveryPageTests.OutputFileFollowsTheOutputFolder;
var
  mOptions: TAtlasReleaseOptions;
  mProject: TAtlasCompileProject;
begin
  mOptions := Default(TAtlasReleaseOptions);
  mOptions.Project := TPath.Combine(FFolder, 'Kasse.dproj');
  mOptions.Configuration := 'Release';
  mOptions.Platform := 'Win64';
  mProject := Page.CompileProject(mOptions);
  Assert.AreEqual(mOptions.Project, mProject.FileName);
  Assert.AreEqual('Release', mProject.Configuration);
  Assert.AreEqual('Win64', mProject.Platform);
  Assert.AreEqual('', mProject.OutputFile);
  mOptions.OutputFolder := 'Out_$(Platform)';
  Assert.AreEqual(TPath.Combine(TPath.Combine(FFolder, 'Out_Win64'), 'Kasse.exe'),
    Page.CompileProject(mOptions).OutputFile);
end;

procedure TAtlasDeliveryPageTests.IconAndScriptsAreReadNextToTheProject;
var
  mInput: TAtlasDeliveryPageInput;
begin
  TFile.WriteAllBytes(TPath.Combine(FFolder, 'Kasse.ico'), IcoOf([16]));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Res'));
  TFile.WriteAllText(TPath.Combine(TPath.Combine(FFolder, 'Res'), 'App.rc'), 'LOGO BITMAP "a.bmp"', TEncoding.UTF8);
  mInput := ResourcesOf('<Icon_MainIcon>Kasse.ico</Icon_MainIcon><RcCompile Include="Res/App.rc"/>' +
    '<RcCompile Include="fehlt.rc"/>');
  Assert.IsTrue(mInput.IconKnown);
  Assert.AreEqual(22, Integer(Length(mInput.IconBytes)));
  Assert.IsTrue(mInput.ResourcesKnown);
  Assert.AreEqual(1, Integer(Length(mInput.Resources)));
  Assert.AreEqual('App.rc', ExtractFileName(mInput.Resources[0].FileName));
  Assert.AreEqual('LOGO BITMAP "a.bmp"', mInput.Resources[0].Text);
end;

procedure TAtlasDeliveryPageTests.UnreadableFilesStayUnknown;
var
  mInput: TAtlasDeliveryPageInput;
begin
  mInput := Default(TAtlasDeliveryPageInput);
  Page.ReadResources(TPath.Combine(FFolder, 'fehlt.dproj'), mInput);
  Assert.IsFalse(mInput.IconKnown);
  Assert.IsFalse(mInput.ResourcesKnown);
  mInput := ResourcesOf('<Project/>');
  Assert.IsFalse(mInput.IconKnown, 'kein eigenes Symbol');
  Assert.IsTrue(mInput.ResourcesKnown);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryPageTests);

end.
