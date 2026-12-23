unit Atlas.IDE.Base.Core.MetricsReport.Tests;

// Tests des Metrikberichts (#66): Name der Berichtsdatei je Projekt und Markdown aus der Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasMetricsReportFileTests = class
  public
    [Test]
    procedure ReportFileNames;
    [Test]
    procedure ReportMarkdownFromAnswer;
    /// <summary>Berichtsordner unter TAppData.Local\Atlas, nie relativ (#4068).</summary>
    [Test]
    procedure DefaultFolderIsUnderLocalAppData;
    /// <summary>Der Ordner entsteht mit, Umlaute kommen unverändert zurück.</summary>
    [Test]
    procedure SaveCreatesTheFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.IDE.Base.Core.MetricsReport,
  Atlas.Tests.TempFolder;

{ TAtlasMetricsReportFileTests }

procedure TAtlasMetricsReportFileTests.ReportFileNames;
var
  mBase: string;
begin
  // Pfade mit dem Trenner der Plattform: Die Tests laufen auch unter FPC auf Linux.
  mBase := 'Daten' + PathDelim + 'Atlas';
  Assert.AreEqual(mBase + PathDelim + 'Berichte', TAtlasMetricsReportFile.Folder(mBase));
  Assert.AreEqual(mBase + PathDelim + 'Berichte', TAtlasMetricsReportFile.Folder(mBase + PathDelim));
  Assert.AreEqual('B' + PathDelim + 'Metriken-Kasse.md',
    TAtlasMetricsReportFile.FileName('B', 'Src' + PathDelim + 'Kasse.dproj'));
  Assert.AreEqual('B' + PathDelim + 'Metriken.md', TAtlasMetricsReportFile.FileName('B' + PathDelim, ''));
end;

procedure TAtlasMetricsReportFileTests.DefaultFolderIsUnderLocalAppData;
begin
  Assert.AreEqual(IncludeTrailingPathDelimiter(TAppData.Local) + 'Atlas' + PathDelim + 'Berichte',
    TAtlasMetricsReportFile.DefaultFolder);
end;

procedure TAtlasMetricsReportFileTests.SaveCreatesTheFolder;
var
  mFolder: string;
  mFileName: string;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMetricsReport' + IntToStr(Random(1000000)));
  mFileName := TPath.Combine(TPath.Combine(mFolder, 'Berichte'), 'Metriken-Kasse.md');
  try
    TAtlasMetricsReportFile.Save(mFileName, '# Größe');
    Assert.AreEqual('# Größe', TFile.ReadAllText(mFileName, TEncoding.UTF8));
  finally
    TTestTempFolder.Remove(mFolder);
  end;
end;

procedure TAtlasMetricsReportFileTests.ReportMarkdownFromAnswer;
var
  mText: string;
begin
  Assert.IsTrue(TAtlasMetricsReportFile.MarkdownFrom('"# Code-Metriken: Kasse\r\n\r\n| a | b |"', mText));
  Assert.AreEqual('# Code-Metriken: Kasse'#13#10#13#10'| a | b |', mText);
  Assert.IsFalse(TAtlasMetricsReportFile.MarkdownFrom('{"summary": {}}', mText), 'kein Markdown');
  Assert.AreEqual('', mText);
  Assert.IsFalse(TAtlasMetricsReportFile.MarkdownFrom('""', mText), 'leer');
  Assert.IsFalse(TAtlasMetricsReportFile.MarkdownFrom('', mText), 'keine Antwort');
  Assert.IsFalse(TAtlasMetricsReportFile.MarkdownFrom('kein JSON', mText));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMetricsReportFileTests);

end.
