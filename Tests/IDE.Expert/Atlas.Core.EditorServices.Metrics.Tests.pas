unit Atlas.Core.EditorServices.Metrics.Tests;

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
  end;

implementation

uses
  Atlas.Core.EditorServices.Metrics;

{ TAtlasMetricsReportFileTests }

procedure TAtlasMetricsReportFileTests.ReportFileNames;
begin
  Assert.AreEqual('C:\Daten\Atlas\Berichte', TAtlasMetricsReportFile.Folder('C:\Daten\Atlas'));
  Assert.AreEqual('C:\Daten\Atlas\Berichte', TAtlasMetricsReportFile.Folder('C:\Daten\Atlas\'));
  Assert.AreEqual('C:\B\Metriken-Kasse.md', TAtlasMetricsReportFile.FileName('C:\B', 'D:\Src\Kasse.dproj'));
  Assert.AreEqual('C:\B\Metriken.md', TAtlasMetricsReportFile.FileName('C:\B\', ''));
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
