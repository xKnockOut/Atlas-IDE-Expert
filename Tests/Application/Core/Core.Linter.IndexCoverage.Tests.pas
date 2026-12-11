unit Core.Linter.IndexCoverage.Tests;

// Tests von --index-coverage (#2993): Befehlszeile mit und ohne Datei, Bericht als Markdown und JSON nach der
// Endung, Regeln aus dem Host, Datei schreiben, kein Index.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TLinterIndexCoverageTests = class
  private
    FIndex: ISymbolIndex;
    FFolder: string;
    FOldLanguage: TTextLanguage;
    function Report(const AArgs: TArray<string>; const AIndex: ISymbolIndex): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Datei, mit Datei und mit =Datei; ohne die Option bleibt sie aus.</summary>
    [Test]
    procedure CommandLineTakesOptionalFile;
    [Test]
    procedure MarkdownByDefault;
    /// <summary>Die Endung .json der Datei wählt JSON, die Lücken stehen vollständig darin.</summary>
    [Test]
    procedure JsonByFileExtension;
    /// <summary>Die Regeln kommen aus dem Host (TCoreLinterRules.IndexRules).</summary>
    [Test]
    procedure RulesComeFromTheHost;
    [Test]
    procedure WithoutIndexTheReportSaysSo;
    [Test]
    procedure WriteCreatesTheFile;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Index.SymbolIndex,
  Core.CommandLine,
  Core.Linter.Host,
  Core.Linter.IndexCoverage;

function Host: TCoreLinterHost;
begin
  Result := Default(TCoreLinterHost);
  Result.Rules.IndexRules :=
    function: TArray<TIndexDependentRule>
    begin
      Result := TArray<TIndexDependentRule>.Create(TIndexDependentRule.Make('unresolved-identifier', False));
    end;
end;

procedure TLinterIndexCoverageTests.Setup;
var
  mUnit: TUnitIndex;
begin
  FOldLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-IndexCoverage-' + TGUID.NewGuid.ToString.Substring(1, 8));
  FIndex := TSymbolIndex.Create;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Haupt';
  mUnit.FileName := 'C:\X\Haupt.pas';
  mUnit.InterfaceUses := TArray<string>.Create('Vcl.Fehlt');
  FIndex.AddUnit(mUnit);
end;

procedure TLinterIndexCoverageTests.TearDown;
begin
  FIndex := nil;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  TAtlasLocale.Use(FOldLanguage);
end;

function TLinterIndexCoverageTests.Report(const AArgs: TArray<string>; const AIndex: ISymbolIndex): string;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'Src'] + AArgs);
  Result := TLinterIndexCoverage.ReportText(mOptions, AIndex, nil, Default(TServerSettings), Host);
end;

procedure TLinterIndexCoverageTests.CommandLineTakesOptionalFile;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj']);
  Assert.IsFalse(mOptions.IndexCoverage);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--index-coverage']);
  Assert.IsTrue(mOptions.IndexCoverage);
  Assert.AreEqual('', mOptions.IndexCoverageFile);
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--index-coverage', 'luecken.json']);
  Assert.AreEqual('luecken.json', mOptions.IndexCoverageFile);
  mOptions := TCommandLineOptions.Parse(['--index-coverage=luecken.md', '--check', 'App.dproj']);
  Assert.AreEqual('luecken.md', mOptions.IndexCoverageFile);
  mOptions := TCommandLineOptions.Parse(['--index-coverage', '--check', 'App.dproj']);
  Assert.IsTrue(mOptions.IndexCoverage);
  Assert.AreEqual('', mOptions.IndexCoverageFile);
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)), 'bekannte Option');
end;

procedure TLinterIndexCoverageTests.MarkdownByDefault;
var
  mText: string;
begin
  mText := Report(['--index-coverage'], FIndex);
  Assert.Contains(mText, 'Index gaps: 1 missing units');
  Assert.Contains(mText, 'Vcl.Fehlt');
  Assert.DoesNotContain(mText, '"gaps"');
end;

procedure TLinterIndexCoverageTests.JsonByFileExtension;
var
  mText: string;
begin
  mText := Report(['--index-coverage', 'Luecken.JSON'], FIndex);
  Assert.StartsWith('{', mText);
  Assert.Contains(mText, '"unit":"Vcl.Fehlt"');
  Assert.Contains(mText, '"reason":"notOnPaths"');
end;

procedure TLinterIndexCoverageTests.RulesComeFromTheHost;
begin
  Assert.Contains(Report(['--index-coverage'], FIndex), 'unresolved-identifier');
end;

procedure TLinterIndexCoverageTests.WithoutIndexTheReportSaysSo;
begin
  Assert.Contains(Report(['--index-coverage'], nil), '--no-index');
end;

procedure TLinterIndexCoverageTests.WriteCreatesTheFile;
var
  mOptions: TCommandLineOptions;
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'tief' + PathDelim + 'luecken.json');
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--index-coverage', mFile]);
  TLinterIndexCoverage.Write(mOptions, FIndex, nil, Default(TServerSettings), Host);
  Assert.IsTrue(TFile.Exists(mFile), 'Ordner und Datei angelegt');
  Assert.Contains(TFile.ReadAllText(mFile), '"gaps"');
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterIndexCoverageTests);

end.
