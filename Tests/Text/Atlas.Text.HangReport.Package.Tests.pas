unit Atlas.Text.HangReport.Package.Tests;

// Tests für Atlas.Text.HangReport.Package (#3636): das Diagnosepaket von „Problem melden“ (ZIP mit plugin/atlas.log,
// atlas-info.txt, atlas-diagnosemodus.txt, Serverlogs) oder eine einzelne Datei lesen; was dort nicht hineingehört,
// ergibt einen Grund statt einer Ausnahme.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  THangPackageTests = class
  public
    [Test]
    procedure ReadsDiagnosticPackage;
    [Test]
    procedure VersionComesFromInfoFile;
    [Test]
    procedure MissingInfoLeavesVersionEmpty;
    [Test]
    procedure ReportHangAlreadyInLogCountsOnce;
    [Test]
    procedure ReadsSingleLogFile;
    [Test]
    procedure ReadsSingleReportText;
    [Test]
    procedure FindsFilesByNameInAnyFolder;
    [Test]
    procedure PackageWithoutKnownFilesHasProblem;
    [Test]
    procedure BrokenZipHasProblem;
    [Test]
    procedure TextWithoutHangsHasProblem;
    [Test]
    procedure LogWithoutHangsIsNoProblem;
    [Test]
    procedure ReadsWindows1252File;
    [Test]
    procedure SkipsUnreadableEntryButKeepsOthers;
    [Test]
    procedure AnalysisOfSamplePackageGroupsHangs;
    [Test]
    procedure ReadFilesMatchesReadOfTheZip;
    [Test]
    procedure ReadFilesIgnoresOtherFilesAndTakesVersion;
    [Test]
    procedure ReadFilesWithoutLogHasProblem;
    [Test]
    procedure ReadFilesWithUnevenListsStopsAtShorter;
    [Test]
    procedure TakesStabilityBook;
    [Test]
    procedure StabilityFileNameIsThatOfTheBook;
    [Test]
    procedure TakesMainThreadTimes;
    /// <summary>#4608: Split liefert in Delphi für leeren Text ein leeres Array (unter FPC nicht).</summary>
    [Test]
    procedure EmptyInfoLeavesVersionEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Encoding,
  Atlas.Text.HangReport.Contract,
  Atlas.Text.HangReport.Known,
  Atlas.Text.HangReport.Analysis,
  Atlas.Text.HangReport.Package,
  Atlas.Text.Stability.Book,
  Atlas.Tests.HangSamples;

procedure THangPackageTests.ReadsDiagnosticPackage;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Package);
  Assert.AreEqual('', mResult.Problem);
  Assert.IsTrue(mResult.IsZip);
  Assert.AreEqual(3, Integer(Length(mResult.Sources)));
  Assert.AreEqual(6, Integer(Length(mResult.Log.Hangs)));
  Assert.AreEqual(1, Integer(Length(mResult.Log.Sessions)));
end;

procedure THangPackageTests.VersionComesFromInfoFile;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Zip(['plugin/atlas.log', 'atlas-info.txt'],
    [THangSamples.AtlasLog, 'Atlas 2.3.4' + #10 + 'RAD Studio Delphi 12' + #10]));
  Assert.AreEqual('2.3.4', mResult.Version);
end;

procedure THangPackageTests.MissingInfoLeavesVersionEmpty;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Zip(['plugin/atlas.log'], [THangSamples.AtlasLog]));
  Assert.AreEqual('', mResult.Version);
  Assert.AreEqual(THangSamples.cVersion, mResult.Log.Version);
  mResult := THangPackage.Read(THangSamples.Zip(['plugin/atlas.log', 'atlas-info.txt'],
    [THangSamples.AtlasLog, 'Atlas unbekannt' + #10]));
  Assert.AreEqual('', mResult.Version);
end;

procedure THangPackageTests.ReportHangAlreadyInLogCountsOnce;
var
  mResult: THangPackageResult;
  mHang: THangEntry;
  mCount: Integer;
begin
  mResult := THangPackage.Read(THangSamples.Package);
  mCount := 0;
  for mHang in mResult.Log.Hangs do
  begin
    if mHang.DurationMs = 29600 then
    begin
      Inc(mCount);
    end;
  end;
  Assert.AreEqual(1, mCount);
end;

procedure THangPackageTests.ReadsSingleLogFile;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Utf8(THangSamples.AtlasLog));
  Assert.AreEqual('', mResult.Problem);
  Assert.IsFalse(mResult.IsZip);
  Assert.AreEqual(5, Integer(Length(mResult.Log.Hangs)));
  Assert.AreEqual(1, Integer(Length(mResult.Sources)));
end;

procedure THangPackageTests.ReadsSingleReportText;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.ReadText(THangSamples.DiagnosisReport);
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual(2, Integer(Length(mResult.Log.Hangs)));
end;

procedure THangPackageTests.FindsFilesByNameInAnyFolder;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Zip(['Atlas-Diagnose-2026-12-07/Plugin/ATLAS.LOG'],
    [THangSamples.AtlasLog]));
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual(5, Integer(Length(mResult.Log.Hangs)));
  Assert.AreEqual('Atlas-Diagnose-2026-12-07/Plugin/ATLAS.LOG', mResult.Sources[0]);
end;

procedure THangPackageTests.PackageWithoutKnownFilesHasProblem;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Zip(['einstellungen.json', 'server/diag-1.log'], ['{}', 'x']));
  Assert.AreNotEqual('', mResult.Problem);
  Assert.IsTrue(mResult.IsZip);
  Assert.AreEqual(0, Integer(Length(mResult.Log.Hangs)));
end;

procedure THangPackageTests.BrokenZipHasProblem;
var
  mResult: THangPackageResult;
  mBytes: TBytes;
begin
  mBytes := THangSamples.Package;
  SetLength(mBytes, Length(mBytes) div 2);
  mResult := THangPackage.Read(mBytes);
  Assert.AreNotEqual('', mResult.Problem);
  Assert.AreEqual(0, Integer(Length(mResult.Log.Hangs)));
end;

procedure THangPackageTests.TextWithoutHangsHasProblem;
begin
  Assert.AreNotEqual('', THangPackage.ReadText('Hallo Welt').Problem);
  Assert.AreNotEqual('', THangPackage.Read(nil).Problem);
end;

procedure THangPackageTests.LogWithoutHangsIsNoProblem;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Zip(['plugin/atlas.log'],
    ['2026-12-07 08:01:12.345 Atlas gestartet (2.4.0), Stufe Normal, Grund None' + #10]));
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual(0, Integer(Length(mResult.Log.Hangs)));
  Assert.AreEqual(1, Integer(Length(mResult.Log.Sessions)));
end;

procedure THangPackageTests.ReadsWindows1252File;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(TTextEncodingProbe.EncodeCp1252(THangSamples.AtlasLog));
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual(5, Integer(Length(mResult.Log.Hangs)));
end;

procedure THangPackageTests.SkipsUnreadableEntryButKeepsOthers;
var
  mBytes: TBytes;
  mResult: THangPackageResult;
begin
  // Der erste Eintrag (atlas-info.txt) ist als verschlüsselt gekennzeichnet (Bit 0 der Flags im lokalen Kopf),
  // den kann der Leser nicht öffnen; der zweite bleibt lesbar.
  mBytes := THangSamples.Zip(['atlas-info.txt', 'plugin/atlas.log'], ['Atlas 2.4.0' + #10, THangSamples.AtlasLog]);
  mBytes[6] := mBytes[6] or 1;
  mResult := THangPackage.Read(mBytes);
  Assert.AreEqual(5, Integer(Length(mResult.Log.Hangs)));
  Assert.AreEqual('', mResult.Version);
end;

procedure THangPackageTests.AnalysisOfSamplePackageGroupsHangs;
var
  mResult: THangPackageResult;
  mAnalysis: THangAnalysis;
begin
  mResult := THangPackage.Read(THangSamples.Package);
  mAnalysis := THangAnalyzer.Run(mResult.Log, TKnownHangsFile.Parse(THangSamples.KnownJson), mResult.Version, nil);
  Assert.AreEqual(5, Integer(Length(mAnalysis.Groups)));
  Assert.AreEqual<THangVerdict>(THangVerdict.Fixed, mAnalysis.Groups[0].Verdict);
  Assert.IsTrue(mAnalysis.Groups[0].GoneAfterUpdate);
  Assert.AreEqual<THangVerdict>(THangVerdict.NotAtlas, mAnalysis.Groups[1].Verdict);
  Assert.AreEqual(2, mAnalysis.Groups[1].Count);
  Assert.AreEqual(THangSamples.cVersion, mAnalysis.Version);
end;

procedure THangPackageTests.ReadFilesMatchesReadOfTheZip;
var
  mFromZip, mFromFiles: THangPackageResult;
begin
  mFromZip := THangPackage.Read(THangSamples.Package);
  mFromFiles := THangPackage.ReadFiles(['plugin/atlas.log', 'server/diag-2026-12-07.log', 'atlas-info.txt',
    'einstellungen.json', 'atlas-diagnosemodus.txt'], [THangSamples.Utf8(THangSamples.AtlasLog), THangSamples.Utf8('x'),
    THangSamples.Utf8(THangSamples.AtlasInfo), THangSamples.Utf8('{}'), THangSamples.Utf8(THangSamples.DiagnosisReport)]);
  Assert.AreEqual('', mFromFiles.Problem);
  Assert.IsTrue(mFromFiles.IsZip);
  Assert.AreEqual(6, Integer(Length(mFromZip.Log.Hangs)));
  Assert.AreEqual(Integer(Length(mFromZip.Log.Hangs)), Integer(Length(mFromFiles.Log.Hangs)));
  Assert.AreEqual(Integer(Length(mFromZip.Sources)), Integer(Length(mFromFiles.Sources)));
  Assert.AreEqual(THangSamples.cVersion, mFromFiles.Version);
end;

procedure THangPackageTests.ReadFilesIgnoresOtherFilesAndTakesVersion;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.ReadFiles(['einstellungen.json', 'Plugin/ATLAS.LOG', 'atlas-info.txt'],
    [THangSamples.Utf8('{}'), THangSamples.Utf8(THangSamples.AtlasLog), THangSamples.Utf8('Atlas 2.3.4' + #10)]);
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual(2, Integer(Length(mResult.Sources)));
  Assert.AreEqual('2.3.4', mResult.Version);
  Assert.AreEqual(5, Integer(Length(mResult.Log.Hangs)));
end;

procedure THangPackageTests.ReadFilesWithoutLogHasProblem;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.ReadFiles(['einstellungen.json', 'atlas-info.txt'], [THangSamples.Utf8('{}'),
    THangSamples.Utf8('Atlas 2.4.0' + #10)]);
  Assert.AreNotEqual('', mResult.Problem);
  Assert.AreEqual(0, Integer(Length(mResult.Log.Hangs)));
  Assert.AreNotEqual('', THangPackage.ReadFiles(nil, nil).Problem);
end;

procedure THangPackageTests.ReadFilesWithUnevenListsStopsAtShorter;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.ReadFiles(['plugin/atlas.log', 'atlas-info.txt'], [THangSamples.Utf8(THangSamples.AtlasLog)]);
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual(1, Integer(Length(mResult.Sources)));
  Assert.AreEqual('', mResult.Version);
end;

procedure THangPackageTests.TakesStabilityBook;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Zip(['plugin/atlas.log', 'daten/Stability.jsonl'],
    [THangSamples.AtlasLog, '{"kind":"crash"}' + #10]));
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual('{"kind":"crash"}' + #10, mResult.Stability);
  Assert.AreEqual(5, Integer(Length(mResult.Log.Hangs)));
  mResult := THangPackage.ReadFiles(['stability.jsonl'], [THangSamples.Utf8('{}')]);
  Assert.AreNotEqual('', mResult.Problem);
  Assert.AreEqual('', THangPackage.Read(THangSamples.Package).Stability);
end;

procedure THangPackageTests.StabilityFileNameIsThatOfTheBook;
begin
  Assert.AreEqual(TStabilityBook.cFileName, THangPackage.cStabilityFileName);
end;

procedure THangPackageTests.TakesMainThreadTimes;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.Read(THangSamples.Zip(['plugin/atlas.log', 'Main-Thread.json'],
    [THangSamples.AtlasLog, '{"modules":[]}']));
  Assert.AreEqual('', mResult.Problem);
  Assert.AreEqual('{"modules":[]}', mResult.MainThread);
  // Allein ist die Datei kein Paket mit Hängern.
  mResult := THangPackage.ReadFiles(['main-thread.json'], [THangSamples.Utf8('{}')]);
  Assert.AreNotEqual('', mResult.Problem);
  Assert.AreEqual('', THangPackage.Read(THangSamples.Package).MainThread);
end;

procedure THangPackageTests.EmptyInfoLeavesVersionEmpty;
var
  mResult: THangPackageResult;
begin
  mResult := THangPackage.ReadFiles(['plugin/atlas.log', 'atlas-info.txt'],
    [THangSamples.Utf8(THangSamples.AtlasLog), nil]);
  Assert.AreEqual('', mResult.Version);
  Assert.AreEqual('', mResult.Problem);
end;

initialization
  TDUnitX.RegisterTestFixture(THangPackageTests);

end.
