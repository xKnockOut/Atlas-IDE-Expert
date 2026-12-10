unit Core.Linter.IndexVerify.Tests;

// Tests von --index-verify (#2996): Befehlszeile, Vergleich der XML-Dateien eines Ordners mit dem Index, Bericht als
// Markdown und JSON nach der Endung, Datei schreiben, kein Index, fehlender Ordner.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TLinterIndexVerifyTests = class
  private
    FIndex: ISymbolIndex;
    FFolder: string;
    FOldLanguage: TTextLanguage;
    procedure WriteXml(const AName, AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CommandLineTakesFolderAndReport;
    /// <summary>Eine Unit mit übereinstimmender XML-Datei: keine Abweichung.</summary>
    [Test]
    procedure MatchingFolderHasNoDeviations;
    /// <summary>Ein Symbol, das nur dcc kennt, ist eine Abweichung; Unterordner zählen mit.</summary>
    [Test]
    procedure DeviationIsFoundInSubfolders;
    /// <summary>Units ohne Index-Eintrag, Dateien ohne Deklarationen und kaputtes XML werden gemeldet bzw. übergangen.
    /// </summary>
    [Test]
    procedure UnknownUnitsAndBrokenFilesAreListed;
    [Test]
    procedure SameUnitInTwoFilesCountsOnce;
    [Test]
    procedure JsonByFileExtension;
    [Test]
    procedure WriteCreatesTheReportAndCountsDeviations;
    [Test]
    procedure WithoutIndexOrFolderTheResultIsMinusOne;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Verification,
  Core.CommandLine,
  Core.Linter.IndexVerify;

const
  cXml = '<namespace name="Haupt" platform="Win32"><const name="cA" type="Integer" line="3"/>' +
    '<procedure name="Los" visibility="public" line="4"><parameters/></procedure></namespace>';

procedure TLinterIndexVerifyTests.Setup;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  FOldLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-IndexVerify-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
  FIndex := TSymbolIndex.Create;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Haupt';
  mUnit.FileName := 'C:\X\Haupt.pas';
  mSymbol := Default(TIndexSymbol);
  mSymbol.Name := 'cA';
  mSymbol.Kind := TIndexSymbolKind.Constant;
  mSymbol.InInterface := True;
  mUnit.Symbols := [mSymbol];
  mSymbol.Name := 'Los';
  mSymbol.Kind := TIndexSymbolKind.Routine;
  mUnit.Symbols := mUnit.Symbols + [mSymbol];
  FIndex.AddUnit(mUnit);
end;

procedure TLinterIndexVerifyTests.TearDown;
begin
  TAtlasLocale.Use(FOldLanguage);
  FIndex := nil;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TLinterIndexVerifyTests.WriteXml(const AName, AText: string);
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, StringReplace(AName, '\', PathDelim, [rfReplaceAll]));
  ForceDirectories(ExtractFileDir(mFile));
  TFile.WriteAllText(mFile, AText, TEncoding.UTF8);
end;

procedure TLinterIndexVerifyTests.CommandLineTakesFolderAndReport;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj']);
  Assert.AreEqual('', mOptions.IndexVerifyFolder);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--index-verify', 'xml',
    '--index-verify-report', 'v.json']);
  Assert.AreEqual('xml', mOptions.IndexVerifyFolder);
  Assert.AreEqual('v.json', mOptions.IndexVerifyFile);
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)), 'bekannte Optionen');
end;

procedure TLinterIndexVerifyTests.MatchingFolderHasNoDeviations;
var
  mRun: TIndexVerificationRun;
begin
  WriteXml('Haupt.xml', cXml);
  mRun := TLinterIndexVerify.Verify(FFolder, FIndex);
  Assert.AreEqual(1, mRun.UnitCount);
  Assert.AreEqual(0, mRun.DeviationCount);
  Assert.AreEqual(2, mRun.ComparedCount);
end;

procedure TLinterIndexVerifyTests.DeviationIsFoundInSubfolders;
var
  mRun: TIndexVerificationRun;
begin
  WriteXml('Win32\Haupt.xml', StringReplace(cXml, '</namespace>', '<const name="cB" line="9"/></namespace>', []));
  mRun := TLinterIndexVerify.Verify(FFolder, FIndex);
  Assert.AreEqual(1, mRun.DeviationCount);
  Assert.AreEqual(1, mRun.CountOf(TIndexDeviationKind.MissingInIndex));
end;

procedure TLinterIndexVerifyTests.UnknownUnitsAndBrokenFilesAreListed;
var
  mRun: TIndexVerificationRun;
begin
  WriteXml('Haupt.xml', cXml);
  WriteXml('Fremd.xml', '<namespace name="Fremd"><const name="cX" type="Integer"/></namespace>');
  WriteXml('Projekt.xml', '<namespace name="Projekt"><contains name="Haupt"/></namespace>');
  WriteXml('Kaputt.xml', '<namespace name="K"><const></namespace>');
  mRun := TLinterIndexVerify.Verify(FFolder, FIndex);
  Assert.AreEqual(1, mRun.UnitCount);
  Assert.AreEqual(1, Integer(Length(mRun.NotInIndex)));
  Assert.AreEqual('Fremd', mRun.NotInIndex[0]);
  Assert.AreEqual(1, Integer(Length(mRun.Unreadable)));
  Assert.StartsWith('Kaputt.xml: ', mRun.Unreadable[0]);
end;

procedure TLinterIndexVerifyTests.SameUnitInTwoFilesCountsOnce;
begin
  WriteXml('a\Haupt.xml', cXml);
  WriteXml('b\Haupt.xml', cXml);
  Assert.AreEqual(1, TLinterIndexVerify.Verify(FFolder, FIndex).UnitCount);
end;

procedure TLinterIndexVerifyTests.JsonByFileExtension;
var
  mOptions: TCommandLineOptions;
  mRun: TIndexVerificationRun;
begin
  WriteXml('Haupt.xml', cXml);
  mRun := TLinterIndexVerify.Verify(FFolder, FIndex);
  mOptions := TCommandLineOptions.Parse(['--check', 'A', '--index-verify', FFolder, '--index-verify-report',
    'Bericht.JSON']);
  Assert.StartsWith('{', TLinterIndexVerify.ReportText(mOptions, mRun));
  mOptions := TCommandLineOptions.Parse(['--check', 'A', '--index-verify', FFolder]);
  Assert.StartsWith('# Index against dcc', TLinterIndexVerify.ReportText(mOptions, mRun));
end;

procedure TLinterIndexVerifyTests.WriteCreatesTheReportAndCountsDeviations;
var
  mOptions: TCommandLineOptions;
  mFile: string;
begin
  WriteXml('Haupt.xml', StringReplace(cXml, '</namespace>', '<const name="cB" line="9"/></namespace>', []));
  mFile := TPath.Combine(TPath.Combine(FFolder, 'out'), 'bericht.json');
  mOptions := TCommandLineOptions.Parse(['--check', 'A', '--index-verify', FFolder, '--index-verify-report', mFile]);
  Assert.AreEqual(1, TLinterIndexVerify.Write(mOptions, FIndex));
  Assert.IsTrue(TFile.Exists(mFile));
  Assert.Contains(TFile.ReadAllText(mFile), '"missingInIndex":1');
end;

procedure TLinterIndexVerifyTests.WithoutIndexOrFolderTheResultIsMinusOne;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'A', '--index-verify', FFolder]);
  Assert.AreEqual(-1, TLinterIndexVerify.Write(mOptions, nil));
  mOptions := TCommandLineOptions.Parse(['--check', 'A', '--index-verify', TPath.Combine(FFolder, 'gibtsnicht')]);
  Assert.AreEqual(-1, TLinterIndexVerify.Write(mOptions, FIndex));
end;

end.
