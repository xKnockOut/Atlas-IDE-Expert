unit Atlas.IDE.Base.Platform.Diagnostics.HangAnalysis.Tests;

// Auswertung der Hänger in der IDE (#3636): known-hangs.json neben dem Plugin oder eine Ebene darüber; die Dateien
// des Pakets (so, wie sie in die ZIP-Datei kämen) ergeben Text ohne Markdown samt den Nummern der Issues; eine fehlende
// oder kaputte Datei der bekannten Ursachen lässt die Auswertung ohne Urteile laufen; ohne Protokoll steht der Grund
// in Problem; das Ergebnis nennt keinen Pfad.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeHangAnalysisTests = class
  private
    FFolder: string;
    function KnownPath: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KnownFileIsFoundNextToThePlugin;
    [Test]
    procedure KnownFileIsFoundOneFolderUp;
    [Test]
    procedure KnownFileIsEmptyWithoutFile;
    [Test]
    procedure RunNamesKnownIssuesAsPlainText;
    [Test]
    procedure RunFollowsTheLanguage;
    [Test]
    procedure RunWithoutKnownFileGivesNoIssues;
    [Test]
    procedure RunWithBrokenKnownFileStillAnalyses;
    [Test]
    procedure RunWithoutLogHasProblem;
    [Test]
    procedure RunPackageBuildsTheFilesFromTheInput;
    [Test]
    procedure RunPackageWithoutLogHasProblem;
    [Test]
    procedure ResultNamesNoPath;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.IDE.Base.Platform.Diagnostics.HangAnalysis,
  Atlas.Tests.HangSamples,
  Atlas.Tests.TempFolder;

const
  cInfoName = 'atlas-info.txt';
  cLogName = 'plugin/atlas.log';
  cKnownIssue = 3603;

/// <summary>Das Beispielpaket als Dateien des Diagnosepakets (Protokoll und Info).</summary>
function SampleFiles: TAtlasPackageFiles;
begin
  Result := TArray<TAtlasPackageFile>.Create(
    TAtlasPackageFile.Create(cInfoName, TAtlasPackagePart.Versions, THangSamples.AtlasInfo),
    TAtlasPackageFile.Create(cLogName, TAtlasPackagePart.Logs, THangSamples.AtlasLog));
end;

function Contains(const AIssues: TArray<Integer>; AIssue: Integer): Boolean;
var
  mIssue: Integer;
begin
  Result := False;
  for mIssue in AIssues do
  begin
    Result := Result or (mIssue = AIssue);
  end;
end;

{ TAtlasIdeHangAnalysisTests }

procedure TAtlasIdeHangAnalysisTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasHangAnalysis' + IntToStr(Random(1000000)));
  ForceDirectories(TPath.Combine(FFolder, 'Win64'));
end;

procedure TAtlasIdeHangAnalysisTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasIdeHangAnalysisTests.KnownPath: string;
begin
  Result := TPath.Combine(FFolder, TAtlasIdeHangAnalysis.cKnownFileName);
end;

procedure TAtlasIdeHangAnalysisTests.KnownFileIsFoundNextToThePlugin;
var
  mPlugin: string;
begin
  mPlugin := TPath.Combine(FFolder, 'Win64');
  TFile.WriteAllText(TPath.Combine(mPlugin, TAtlasIdeHangAnalysis.cKnownFileName), '{}', TEncoding.UTF8);
  Assert.AreEqual(TPath.Combine(mPlugin, TAtlasIdeHangAnalysis.cKnownFileName),
    TAtlasIdeHangAnalysis.KnownFile(mPlugin));
  Assert.AreEqual(TPath.Combine(mPlugin, TAtlasIdeHangAnalysis.cKnownFileName),
    TAtlasIdeHangAnalysis.KnownFile(IncludeTrailingPathDelimiter(mPlugin)), 'mit Trennzeichen am Ende');
end;

procedure TAtlasIdeHangAnalysisTests.KnownFileIsFoundOneFolderUp;
begin
  // Das Release legt die Datei in die Wurzel, das Plugin liegt im Unterordner Win32 bzw. Win64.
  TFile.WriteAllText(KnownPath, '{}', TEncoding.UTF8);
  Assert.AreEqual(KnownPath, TAtlasIdeHangAnalysis.KnownFile(TPath.Combine(FFolder, 'Win64')));
end;

procedure TAtlasIdeHangAnalysisTests.KnownFileIsEmptyWithoutFile;
begin
  Assert.AreEqual('', TAtlasIdeHangAnalysis.KnownFile(TPath.Combine(FFolder, 'Win64')));
  Assert.AreEqual('', TAtlasIdeHangAnalysis.KnownFile(''), 'ohne Ordner');
end;

procedure TAtlasIdeHangAnalysisTests.RunNamesKnownIssuesAsPlainText;
var
  mOutcome: TAtlasHangOutcome;
begin
  TFile.WriteAllText(KnownPath, THangSamples.KnownJson, TEncoding.UTF8);
  mOutcome := TAtlasIdeHangAnalysis.Run(SampleFiles, KnownPath, False);
  Assert.AreEqual('', mOutcome.Problem);
  Assert.IsTrue(mOutcome.Text <> '');
  Assert.IsTrue(Contains(mOutcome.Issues, cKnownIssue), 'das bekannte Issue steht dabei');
  Assert.AreEqual(1, Integer(Length(mOutcome.Issues)), 'jedes Issue einmal');
  Assert.IsTrue(ContainsText(mOutcome.Text, IntToStr(cKnownIssue)), 'die Nummer steht im Text');
  Assert.IsFalse(ContainsText(mOutcome.Text, '**'), 'ohne Markdown');
  Assert.IsFalse(ContainsText(mOutcome.Text, '](http'), 'ohne Links');
  Assert.IsFalse(StartsText('#', mOutcome.Text));
end;

procedure TAtlasIdeHangAnalysisTests.RunFollowsTheLanguage;
var
  mGerman, mEnglish: TAtlasHangOutcome;
begin
  TFile.WriteAllText(KnownPath, THangSamples.KnownJson, TEncoding.UTF8);
  mGerman := TAtlasIdeHangAnalysis.Run(SampleFiles, KnownPath, False);
  mEnglish := TAtlasIdeHangAnalysis.Run(SampleFiles, KnownPath, True);
  Assert.AreNotEqual(mGerman.Text, mEnglish.Text);
  Assert.IsTrue(ContainsText(mEnglish.Text, 'Unit relations build all levels at once'), 'englischer Titel');
  Assert.IsTrue(ContainsText(mGerman.Text, 'Unit-Beziehungen legen alle Ebenen auf einmal an'), 'deutscher Titel');
end;

procedure TAtlasIdeHangAnalysisTests.RunWithoutKnownFileGivesNoIssues;
var
  mOutcome: TAtlasHangOutcome;
begin
  mOutcome := TAtlasIdeHangAnalysis.Run(SampleFiles, '', False);
  Assert.AreEqual('', mOutcome.Problem);
  Assert.IsTrue(mOutcome.Text <> '', 'die Hänger werden trotzdem nach Ursache gruppiert');
  Assert.AreEqual(0, Integer(Length(mOutcome.Issues)), 'ohne Datei keine Urteile');
end;

procedure TAtlasIdeHangAnalysisTests.RunWithBrokenKnownFileStillAnalyses;
var
  mOutcome: TAtlasHangOutcome;
begin
  TFile.WriteAllText(KnownPath, '{"format": 1, "hangs": [', TEncoding.UTF8);
  mOutcome := TAtlasIdeHangAnalysis.Run(SampleFiles, KnownPath, False);
  Assert.AreEqual('', mOutcome.Problem, 'keine Ausnahme, kein Abbruch');
  Assert.IsTrue(mOutcome.Text <> '');
  Assert.AreEqual(0, Integer(Length(mOutcome.Issues)));
  mOutcome := TAtlasIdeHangAnalysis.Run(SampleFiles, TPath.Combine(FFolder, 'fehlt.json'), False);
  Assert.AreEqual('', mOutcome.Problem, 'auch eine Datei, die es nicht gibt, bricht nichts ab');
  Assert.IsTrue(mOutcome.Text <> '');
end;

procedure TAtlasIdeHangAnalysisTests.RunWithoutLogHasProblem;
var
  mOutcome: TAtlasHangOutcome;
begin
  mOutcome := TAtlasIdeHangAnalysis.Run(TArray<TAtlasPackageFile>.Create(
    TAtlasPackageFile.Create(cInfoName, TAtlasPackagePart.Versions, THangSamples.AtlasInfo)), '', False);
  Assert.IsTrue(mOutcome.Problem <> '');
  Assert.AreEqual('', mOutcome.Text);
  Assert.AreEqual(0, Integer(Length(mOutcome.Issues)));
  mOutcome := TAtlasIdeHangAnalysis.Run(nil, '', False);
  Assert.IsTrue(mOutcome.Problem <> '', 'ein leeres Paket ist nichts auszuwerten');
end;

procedure TAtlasIdeHangAnalysisTests.RunPackageBuildsTheFilesFromTheInput;
var
  mInput: TAtlasPackageInput;
  mOutcome: TAtlasHangOutcome;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.log'), THangSamples.AtlasLog, TEncoding.UTF8);
  TFile.WriteAllText(KnownPath, THangSamples.KnownJson, TEncoding.UTF8);
  mInput := Default(TAtlasPackageInput);
  mInput.AtlasVersion := THangSamples.cVersion;
  mInput.IdeVersion := 'Delphi 13 (37.0)';
  mInput.WindowsVersion := 'Windows 11';
  mInput.Platform := 'Win64';
  mInput.PluginLog := TPath.Combine(FFolder, 'atlas.log');
  mInput.SettingsJson := '{}';
  mInput.Created := EncodeDate(2026, 12, 7);
  mOutcome := TAtlasIdeHangAnalysis.RunPackage(mInput, [TAtlasPackagePart.Logs, TAtlasPackagePart.Versions],
    KnownPath, False);
  Assert.AreEqual('', mOutcome.Problem);
  Assert.IsTrue(Contains(mOutcome.Issues, cKnownIssue));
  Assert.IsTrue(mOutcome.Text <> '');
end;

procedure TAtlasIdeHangAnalysisTests.RunPackageWithoutLogHasProblem;
var
  mInput: TAtlasPackageInput;
  mOutcome: TAtlasHangOutcome;
begin
  mInput := Default(TAtlasPackageInput);
  mInput.AtlasVersion := THangSamples.cVersion;
  mInput.PluginLog := TPath.Combine(FFolder, 'fehlt.log');
  mOutcome := TAtlasIdeHangAnalysis.RunPackage(mInput, [TAtlasPackagePart.Logs, TAtlasPackagePart.Versions], '',
    False);
  Assert.IsTrue(mOutcome.Problem <> '', 'ohne atlas.log nichts auszuwerten');
  Assert.AreEqual('', mOutcome.Text);
  mOutcome := TAtlasIdeHangAnalysis.RunPackage(mInput, [], '', False);
  Assert.IsTrue(mOutcome.Problem <> '', 'ohne gewählte Teile erst recht');
end;

procedure TAtlasIdeHangAnalysisTests.ResultNamesNoPath;
var
  mOutcome: TAtlasHangOutcome;
begin
  TFile.WriteAllText(KnownPath, THangSamples.KnownJson, TEncoding.UTF8);
  mOutcome := TAtlasIdeHangAnalysis.Run(SampleFiles, KnownPath, False);
  Assert.IsFalse(ContainsText(mOutcome.Text, FFolder), 'der Ordner der bekannten Ursachen bleibt draußen');
  Assert.IsFalse(ContainsText(mOutcome.Text, ExtractFileName(KnownPath)));
  mOutcome := TAtlasIdeHangAnalysis.Run(nil, KnownPath, False);
  Assert.IsFalse(ContainsText(mOutcome.Problem, FFolder), 'auch der Grund nennt keinen Pfad');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeHangAnalysisTests);

end.
