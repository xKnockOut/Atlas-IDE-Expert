unit Atlas.Text.HangReport.Log.Tests;

// Tests für Atlas.Text.HangReport.Log (#3636): Hänger aus dem Protokoll des Plugins (atlas.log) und aus dem
// Abschnitt „Hänger“ des Berichts der Plugin-Zeiten (deutsch und englisch); alles andere im Text fällt weg.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  THangLogTests = class
  public
    [Test]
    procedure ReadsHangWithActivityAndFrames;
    /// <summary>Speicherstand der IDE (#4010) als eigener Teil, nicht als Rest des Fensters.</summary>
    [Test]
    procedure ReadsHandlesOfTheIde;
    [Test]
    procedure ReadsHangInStackWithoutActivity;
    [Test]
    procedure ReadsHangWithoutAtlas;
    [Test]
    procedure ReadsDeeperFrameAndCallers;
    [Test]
    procedure ReadsSessionsAndVersions;
    [Test]
    procedure HangBelongsToSessionBeforeIt;
    [Test]
    procedure IgnoresOtherLinesAndSummary;
    [Test]
    procedure ToleratesCrLfAndBom;
    [Test]
    procedure SkipsHangWithUnreadableDuration;
    [Test]
    procedure ReadsReportGerman;
    [Test]
    procedure ReadsReportEnglish;
    [Test]
    procedure ReadsReportActivityWithComma;
    [Test]
    procedure ReadsReportForeignFramesAbove;
    [Test]
    procedure ReadsLogAndReportInOneText;
    [Test]
    procedure EmptyAndForeignTextGiveNothing;
    [Test]
    procedure SessionStartWithoutVersionKeepsEmptyVersion;
    [Test]
    procedure ReportHangAlreadyInLogIsDropped;
    [Test]
    procedure MergeKeepsSessionsAndDropsDuplicates;
  end;

implementation

uses
  Atlas.Tests.SourceText,
  System.SysUtils,
  Atlas.Text.HangReport.Contract,
  Atlas.Text.HangReport.Log;

const
  cMenuHang = '2026-12-07 08:20:03.500 Hänger 1200 ms um 08:20:03; Fenster: Editorfenster';

procedure THangLogTests.ReadsHangWithActivityAndFrames;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:30:00.250 Hänger 800 ms um 08:30:00; Atlas: Vervollständigung filtern, 800 ms; ' +
      'Fenster: Editorfenster; Code Insight bisher 3-mal, 120 ms',
    '    Atlas.IDE.Editor370.bpl+1234',
    '    coreide290.bpl+FF']));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('2026-12-07', mLog.Hangs[0].Day);
  Assert.AreEqual('08:30:00', mLog.Hangs[0].Time);
  Assert.AreEqual(800, mLog.Hangs[0].DurationMs);
  Assert.AreEqual('Vervollständigung filtern', mLog.Hangs[0].Activity);
  Assert.IsTrue(mLog.Hangs[0].InvolvesAtlas);
  Assert.AreEqual('Editorfenster', mLog.Hangs[0].Window);
  Assert.AreEqual(2, Integer(Length(mLog.Hangs[0].Frames)));
  Assert.AreEqual('Atlas.IDE.Editor370.bpl+1234', mLog.Hangs[0].Frames[0]);
  Assert.AreEqual('coreide290.bpl+FF', mLog.Hangs[0].Frames[1]);
  Assert.AreEqual('', mLog.Hangs[0].Deeper);
end;

procedure THangLogTests.ReadsHandlesOfTheIde;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(cMenuHang + '; Speicher: GDI 9 412/10 000 · USER 2 455/10 000; ' +
    'Code Insight bisher 3-mal, 120 ms');
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('Editorfenster', mLog.Hangs[0].Window);
  Assert.AreEqual('GDI 9 412/10 000 · USER 2 455/10 000', mLog.Hangs[0].Memory);
end;

procedure THangLogTests.ReadsHangInStackWithoutActivity;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:30:00.250 Hänger 1500 ms um 08:30:00; Atlas im Aufrufstapel',
    '    Atlas.IDE.Base370.bpl+10']));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('', mLog.Hangs[0].Activity);
  Assert.IsTrue(mLog.Hangs[0].InvolvesAtlas);
end;

procedure THangLogTests.ReadsHangWithoutAtlas;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([cMenuHang, '    user32.dll+9A10', '    vclactnband290.bpl+2638C']));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.IsFalse(mLog.Hangs[0].InvolvesAtlas);
  Assert.AreEqual('', mLog.Hangs[0].Activity);
  Assert.AreEqual('Editorfenster', mLog.Hangs[0].Window);
  Assert.AreEqual(2, Integer(Length(mLog.Hangs[0].Frames)));
end;

procedure THangLogTests.ReadsDeeperFrameAndCallers;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:15:40.100 Hänger 29600 ms um 08:15:40; Atlas: Unit-Beziehungen, 29600 ms',
    '    coreide290.bpl+1F00',
    '    … Atlas.IDE.Base370.bpl+3F1200',
    '      Atlas.IDE.Base370.bpl+3F1A40',
    '      Atlas.IDE.Base370.bpl+3E0010',
    '    Sitzung: 1 Hänger, längster 29600 ms, 1 mit Atlas']));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs[0].Frames)));
  Assert.AreEqual('Atlas.IDE.Base370.bpl+3F1200', mLog.Hangs[0].Deeper);
  Assert.AreEqual(2, Integer(Length(mLog.Hangs[0].Callers)));
  Assert.AreEqual('Atlas.IDE.Base370.bpl+3F1A40', mLog.Hangs[0].Callers[0]);
  Assert.AreEqual('Atlas.IDE.Base370.bpl+3E0010', mLog.Hangs[0].Callers[1]);
end;

procedure THangLogTests.ReadsSessionsAndVersions;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:01:12.345 Atlas gestartet (2.4.0-rc.2), Stufe Normal, Grund None',
    '2026-12-08 07:55:00.000 Atlas gestartet (2.4.0), Stufe Safe, Grund Crash']));
  Assert.AreEqual(2, Integer(Length(mLog.Sessions)));
  Assert.AreEqual('2.4.0-rc.2', mLog.Sessions[0].Version);
  Assert.AreEqual('Normal', mLog.Sessions[0].Level);
  Assert.AreEqual('2.4.0', mLog.Sessions[1].Version);
  Assert.AreEqual('Safe', mLog.Sessions[1].Level);
  Assert.AreEqual('2.4.0', mLog.Version);
end;

procedure THangLogTests.HangBelongsToSessionBeforeIt;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    cMenuHang,
    '2026-12-07 08:01:12.345 Atlas gestartet (2.4.0-rc.2), Stufe Normal, Grund None',
    cMenuHang,
    '2026-12-08 07:55:00.000 Atlas gestartet (2.4.0), Stufe Normal, Grund None',
    cMenuHang]));
  Assert.AreEqual(3, Integer(Length(mLog.Hangs)));
  Assert.AreEqual(-1, mLog.Hangs[0].Session);
  Assert.AreEqual(0, mLog.Hangs[1].Session);
  Assert.AreEqual(1, mLog.Hangs[2].Session);
end;

procedure THangLogTests.IgnoresOtherLinesAndSummary;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:01:12.345 Server gestartet',
    '2026-12-07 08:01:13.000 Fehler: etwas ging schief',
    '    eingerückte Zeile ohne Hänger',
    'Zeile ohne Zeitstempel',
    cMenuHang,
    '    user32.dll+1',
    '    Sitzung: 1 Hänger, längster 1200 ms, 0 mit Atlas',
    '2026-12-07 08:25:00.000 Hänger ohne Zahl']));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs[0].Frames)));
end;

procedure THangLogTests.ToleratesCrLfAndBom;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(#$FEFF + StringReplace(TTestSource.Lines([cMenuHang, '    user32.dll+1']), #10, #13#10,
    [rfReplaceAll]));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('user32.dll+1', mLog.Hangs[0].Frames[0]);
  Assert.AreEqual('Editorfenster', mLog.Hangs[0].Window);
end;

procedure THangLogTests.SkipsHangWithUnreadableDuration;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:25:00.000 Hänger 99999999999999 ms um 08:25:00',
    '2026-12-07 08:26:00.000 Hänger -5 ms um 08:26:00']));
  Assert.AreEqual(0, Integer(Length(mLog.Hangs)));
end;

procedure THangLogTests.ReadsReportGerman;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '## Plugin-Zeiten',
    '',
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '',
    '- 10:15:00.123: 730 ms, Vervollständigung filtern, Atlas beteiligt: True',
    '  - `Atlas.IDE.Editor370.bpl+1A2B`',
    '- 10:10:00.000: 600 ms, –, Atlas beteiligt: False',
    '',
    '### Weiteres']));
  Assert.AreEqual(2, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('10:15:00', mLog.Hangs[0].Time);
  Assert.AreEqual('', mLog.Hangs[0].Day);
  Assert.AreEqual(730, mLog.Hangs[0].DurationMs);
  Assert.AreEqual('Vervollständigung filtern', mLog.Hangs[0].Activity);
  Assert.IsTrue(mLog.Hangs[0].InvolvesAtlas);
  Assert.AreEqual(1, Integer(Length(mLog.Hangs[0].Frames)));
  Assert.AreEqual('Atlas.IDE.Editor370.bpl+1A2B', mLog.Hangs[0].Frames[0]);
  Assert.AreEqual(600, mLog.Hangs[1].DurationMs);
  Assert.AreEqual('', mLog.Hangs[1].Activity);
  Assert.IsFalse(mLog.Hangs[1].InvolvesAtlas);
  Assert.AreEqual(0, Integer(Length(mLog.Hangs[1].Frames)));
end;

procedure THangLogTests.ReadsReportEnglish;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '### Hangs (freeze watchdog), newest first',
    '',
    '- 10:15:00.123: 730 ms, Completion filter, Atlas involved: True',
    '  - `Atlas.IDE.Editor370.bpl+1A2B`',
    '- 10:10:00.000: 600 ms, –, Atlas involved: False']));
  Assert.AreEqual(2, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('Completion filter', mLog.Hangs[0].Activity);
  Assert.IsTrue(mLog.Hangs[0].InvolvesAtlas);
  Assert.IsFalse(mLog.Hangs[1].InvolvesAtlas);
end;

procedure THangLogTests.ReadsReportActivityWithComma;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '- 10:15:00.123: 730 ms, Suchen, Ersetzen und mehr, Atlas beteiligt: True']));
  Assert.AreEqual(1, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('Suchen, Ersetzen und mehr', mLog.Hangs[0].Activity);
end;

procedure THangLogTests.ReadsReportForeignFramesAbove;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '- 10:15:00.123: 730 ms, Suchen, Atlas beteiligt: True',
    '  - 3 Rahmen außerhalb von Atlas darüber',
    '  - `Atlas.IDE.Base370.bpl+10`',
    '- 10:14:00.000: 700 ms, Suchen, Atlas beteiligt: True',
    '  - mehr als 24 Rahmen außerhalb von Atlas darüber',
    '  - `Atlas.IDE.Base370.bpl+20`']));
  Assert.AreEqual(2, Integer(Length(mLog.Hangs)));
  Assert.AreEqual(3, mLog.Hangs[0].ForeignAbove);
  Assert.AreEqual(1, Integer(Length(mLog.Hangs[0].Frames)));
  Assert.AreEqual(24, mLog.Hangs[1].ForeignAbove);
end;

procedure THangLogTests.ReadsLogAndReportInOneText;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    cMenuHang,
    '    user32.dll+1',
    '',
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '- 10:15:00.123: 730 ms, Suchen, Atlas beteiligt: True']));
  Assert.AreEqual(2, Integer(Length(mLog.Hangs)));
  Assert.AreEqual(1200, mLog.Hangs[0].DurationMs);
  Assert.AreEqual(730, mLog.Hangs[1].DurationMs);
end;

procedure THangLogTests.EmptyAndForeignTextGiveNothing;
begin
  Assert.AreEqual(0, Integer(Length(THangLogReader.Parse('').Hangs)));
  Assert.AreEqual(0, Integer(Length(THangLogReader.Parse('Hallo' + #10 + 'Welt').Hangs)));
  Assert.AreEqual(0, Integer(Length(THangLogReader.Parse('### Hänger (Einfrier-Wächter), neueste zuerst' + #10 +
    'Keiner.').Hangs)));
  Assert.AreEqual('', THangLogReader.Parse('').Version);
end;

procedure THangLogTests.SessionStartWithoutVersionKeepsEmptyVersion;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines(['2026-12-07 08:01:12.345 Atlas gestartet']));
  Assert.AreEqual(0, Integer(Length(mLog.Sessions)));
  Assert.AreEqual('', mLog.Version);
end;

procedure THangLogTests.ReportHangAlreadyInLogIsDropped;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:15:40.100 Hänger 29600 ms um 08:15:40; Atlas: Unit-Beziehungen, 29600 ms',
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '- 08:15:40.100: 29600 ms, Unit-Beziehungen, Atlas beteiligt: True',
    '- 09:55:10.250: 650 ms, Suchen, Atlas beteiligt: True']));
  Assert.AreEqual(2, Integer(Length(mLog.Hangs)));
  Assert.AreEqual('2026-12-07', mLog.Hangs[0].Day);
  Assert.AreEqual(650, mLog.Hangs[1].DurationMs);
end;

procedure THangLogTests.MergeKeepsSessionsAndDropsDuplicates;
var
  mLeft, mRight, mMerged: THangLog;
begin
  mLeft := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-07 08:01:12.345 Atlas gestartet (2.4.0-rc.2), Stufe Normal, Grund None', cMenuHang]));
  mRight := THangLogReader.Parse(TTestSource.Lines([
    '2026-12-08 08:01:12.345 Atlas gestartet (2.4.0), Stufe Normal, Grund None',
    '2026-12-08 08:20:03.500 Hänger 700 ms um 08:20:03',
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '- 08:20:03.500: 1200 ms, –, Atlas beteiligt: False']));
  mMerged := THangLogReader.Merge(mLeft, mRight);
  Assert.AreEqual(2, Integer(Length(mMerged.Sessions)));
  Assert.AreEqual('2.4.0', mMerged.Version);
  Assert.AreEqual(2, Integer(Length(mMerged.Hangs)));
  Assert.AreEqual(0, mMerged.Hangs[0].Session);
  Assert.AreEqual(1, mMerged.Hangs[1].Session);
end;

initialization
  TDUnitX.RegisterTestFixture(THangLogTests);

end.
