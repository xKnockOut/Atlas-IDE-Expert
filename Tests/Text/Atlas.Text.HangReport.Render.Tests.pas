unit Atlas.Text.HangReport.Render.Tests;

// Tests für Atlas.Text.HangReport.Render (#3636): der Text der Auswertung (Markdown, deutsch und englisch) mit
// Urteil je Gruppe, Links zu den Issues, dem Abschnitt „Nicht in Atlas lösbar“ und den Hinweisen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  THangRenderTests = class
  public
    [Test]
    procedure DurationReadsInGermanAndEnglish;
    [Test]
    procedure SummaryNamesVersionSessionsAndTime;
    [Test]
    procedure NewGroupAsksForReport;
    [Test]
    procedure KnownGroupLinksIssue;
    [Test]
    procedure FixedGroupSaysGoneAfterUpdate;
    [Test]
    procedure FixedGroupWithUnknownVersionExplainsCondition;
    [Test]
    procedure StillAfterFixSaysSo;
    [Test]
    procedure NotAtlasGroupsListedSeparately;
    [Test]
    procedure NotAtlasWithoutEntryNamesTopModule;
    [Test]
    procedure NoAtlasCallerGivesAdvice;
    [Test]
    procedure BrokenKnownFileGivesHint;
    [Test]
    procedure NoHangsSaysSo;
    [Test]
    procedure EnglishTextHasNoGerman;
    [Test]
    procedure ShowsFramesAndTimes;
    /// <summary>GDI-, USER-Objekte und Adressraum des längsten Hängers einer Ursache (#4010).</summary>
    [Test]
    procedure ShowsMemoryOfLongestHang;
    [Test]
    procedure WithoutMemoryNoLine;
    [Test]
    procedure NeverNamesWindowTitles;
    [Test]
    procedure PlainRemovesMarkdownMarks;
    [Test]
    procedure PlainKeepsIssueNumberWithoutAddress;
    [Test]
    procedure PlainKeepsTextAroundBrokenLink;
    [Test]
    procedure IssuesListsEachKnownIssueOnce;
    [Test]
    procedure IssuesIsEmptyWithoutKnownIssue;
  end;

implementation

uses
  Atlas.Tests.SourceText,
  System.SysUtils,
  Atlas.Text.HangReport.Contract,
  Atlas.Text.HangReport.Log,
  Atlas.Text.HangReport.Known,
  Atlas.Text.HangReport.Analysis,
  Atlas.Text.HangReport.Render;

const
  cRelations = '2026-12-07 08:15:40.100 Hänger 29600 ms um 08:15:40; Atlas: Unit-Beziehungen, 29600 ms; ' +
    'Fenster: Editorfenster';
  cMenu = '2026-12-07 08:20:03.500 Hänger 1200 ms um 08:20:03; Fenster: Editorfenster';
  cFilter = '2026-12-07 08:30:00.250 Hänger 800 ms um 08:30:00; Atlas: Vervollständigung filtern, 800 ms';
  cRelationsEntry =
    '{"id":"unit-relations","activity":"Unit-Beziehungen","issue":3603,"fixedIn":"2.4.0","title":"Unit-Beziehungen",' +
    '"titleEn":"Unit relations","explanation":"Legte alle Ebenen auf einmal an.",' +
    '"explanationEn":"Created all levels at once."}';
  cMenuEntry =
    '{"id":"ide-menu","origin":"ide","module":"vclactnband","title":"Offenes Menü der IDE","titleEn":"Open IDE menu",' +
    '"explanation":"Ein offenes Menü hält die Nachrichtenschleife an.",' +
    '"explanationEn":"An open menu holds the message loop."}';
  cStartOld = '2026-12-07 08:01:12.345 Atlas gestartet (2.4.0-rc.2), Stufe Normal, Grund None';

function Report(const ALines: array of string; const AEntries: string; AEnglish: Boolean;
  const AVersion: string = ''): string;
begin
  Result := THangRender.Text(THangAnalyzer.Run(THangLogReader.Parse(TTestSource.Lines(ALines)),
    TKnownHangsFile.Parse('{"format":1,"hangs":[' + AEntries + ']}'), AVersion, nil), AEnglish);
end;

procedure THangRenderTests.DurationReadsInGermanAndEnglish;
begin
  Assert.AreEqual('800 ms', THangRender.Duration(800, False));
  Assert.AreEqual('29,6 s', THangRender.Duration(29600, False));
  Assert.AreEqual('29.6 s', THangRender.Duration(29600, True));
  Assert.AreEqual('2 min 5 s', THangRender.Duration(125000, False));
  Assert.AreEqual('1 h 2 min', THangRender.Duration(3720000, True));
  Assert.AreEqual('0 ms', THangRender.Duration(0, False));
end;

procedure THangRenderTests.SummaryNamesVersionSessionsAndTime;
var
  mText: string;
begin
  mText := Report([cStartOld, cMenu, '    user32.dll+1'], '', False);
  Assert.Contains(mText, '2.4.0-rc.2');
  Assert.Contains(mText, '1 Sitzung');
  Assert.Contains(mText, '1 Hänger');
  Assert.Contains(mText, '1,2 s');
end;

procedure THangRenderTests.NewGroupAsksForReport;
var
  mText: string;
begin
  mText := Report([cFilter, '    Atlas.IDE.Editor370.bpl+1'], '', False);
  Assert.Contains(mText, 'Vervollständigung filtern');
  Assert.Contains(mText, 'neu');
  Assert.Contains(mText, 'Issue');
end;

procedure THangRenderTests.KnownGroupLinksIssue;
var
  mText: string;
begin
  mText := Report([cRelations, '    Atlas.IDE.Base370.bpl+10'],
    StringReplace(cRelationsEntry, ',"fixedIn":"2.4.0"', '', []), False);
  Assert.Contains(mText, 'bekannt');
  Assert.Contains(mText, '[#3603](https://github.com/xKnockOut/Atlas-IDE-Expert/issues/3603)');
  Assert.Contains(mText, 'Legte alle Ebenen auf einmal an.');
end;

procedure THangRenderTests.FixedGroupSaysGoneAfterUpdate;
var
  mText: string;
begin
  mText := Report([cStartOld, cRelations, '    Atlas.IDE.Base370.bpl+10'], cRelationsEntry, False);
  Assert.Contains(mText, 'behoben in Version 2.4.0');
  Assert.Contains(mText, 'nach dem Update');
  mText := Report([cStartOld, cRelations, '    Atlas.IDE.Base370.bpl+10'], cRelationsEntry, True);
  Assert.Contains(mText, 'fixed in version 2.4.0');
  Assert.Contains(mText, 'after the update');
end;

procedure THangRenderTests.FixedGroupWithUnknownVersionExplainsCondition;
var
  mText: string;
begin
  mText := Report([cRelations, '    Atlas.IDE.Base370.bpl+10'], cRelationsEntry, False);
  Assert.Contains(mText, 'älteren Version');
end;

procedure THangRenderTests.StillAfterFixSaysSo;
var
  mText: string;
begin
  mText := Report([cRelations, '    Atlas.IDE.Base370.bpl+10'], cRelationsEntry, False, '2.4.1');
  Assert.Contains(mText, 'trotzdem');
  Assert.Contains(mText, '#3603');
end;

procedure THangRenderTests.NotAtlasGroupsListedSeparately;
var
  mText: string;
begin
  mText := Report([cMenu, '    user32.dll+1', '    vclactnband290.bpl+2638C'], cMenuEntry, False);
  Assert.Contains(mText, 'Nicht in Atlas lösbar');
  Assert.Contains(mText, 'Offenes Menü der IDE');
  Assert.Contains(mText, 'Ein offenes Menü hält die Nachrichtenschleife an.');
  mText := Report([cMenu, '    user32.dll+1', '    vclactnband290.bpl+2638C'], cMenuEntry, True);
  Assert.Contains(mText, 'Not solvable in Atlas');
  Assert.Contains(mText, 'Open IDE menu');
end;

procedure THangRenderTests.NotAtlasWithoutEntryNamesTopModule;
var
  mText: string;
begin
  mText := Report([cMenu, '    user32.dll+1'], '', False);
  Assert.Contains(mText, 'user32');
  Assert.Contains(mText, 'nicht Atlas');
end;

procedure THangRenderTests.NoAtlasCallerGivesAdvice;
var
  mText: string;
begin
  mText := Report([cFilter, '    coreide290.bpl+1'], '', False);
  Assert.Contains(mText, 'Diagnosemodus');
  mText := Report([cFilter, '    coreide290.bpl+1'], '', True);
  Assert.Contains(mText, 'diagnostic mode');
end;

procedure THangRenderTests.BrokenKnownFileGivesHint;
var
  mText: string;
begin
  mText := THangRender.Text(THangAnalyzer.Run(THangLogReader.Parse(TTestSource.Lines([cFilter,
    '    Atlas.IDE.Editor370.bpl+1'])), TKnownHangsFile.Parse('{kaputt'), '', nil), False);
  Assert.Contains(mText, 'known-hangs.json');
  Assert.Contains(mText, 'ohne Urteile');
  Assert.Contains(mText, 'Vervollständigung filtern');
end;

procedure THangRenderTests.NoHangsSaysSo;
begin
  Assert.Contains(Report([], '', False), 'Keine Hänger');
  Assert.Contains(Report([], '', True), 'No hangs');
end;

procedure THangRenderTests.EnglishTextHasNoGerman;
var
  mText: string;
begin
  mText := Report([cStartOld, cRelations, '    Atlas.IDE.Base370.bpl+10', cMenu, '    vclactnband290.bpl+1',
    cFilter, '    coreide290.bpl+1'], cRelationsEntry + ',' + cMenuEntry, True);
  Assert.DoesNotContain(mText, 'Hänger');
  Assert.DoesNotContain(mText, 'Sitzung');
  Assert.DoesNotContain(mText, 'behoben');
  Assert.DoesNotContain(mText, 'Ursache');
  Assert.Contains(mText, 'hang');
end;

procedure THangRenderTests.ShowsFramesAndTimes;
var
  mText: string;
begin
  mText := Report([cRelations, '    Atlas.IDE.Base370.bpl+10'], '', False);
  Assert.Contains(mText, '`Atlas.IDE.Base370.bpl+10`');
  Assert.Contains(mText, '2026-12-07 08:15:40');
end;

procedure THangRenderTests.ShowsMemoryOfLongestHang;
const
  cShort = '2026-12-07 08:15:40.100 Hänger 1200 ms um 08:15:40; Speicher: GDI 100/10 000 · USER 200/10 000';
  cLong = '2026-12-07 08:20:03.500 Hänger 75000 ms um 08:20:03; Speicher: GDI 9 412/10 000 · USER 2 455/10 000' +
    ' · Adressraum 3,1/4,0 GB';
begin
  Assert.Contains(Report([cShort, cLong, cShort], '', False), 'Speicher beim längsten Hänger: GDI 9 412/10 000 · ' +
    'USER 2 455/10 000 · Adressraum 3,1/4,0 GB');
  Assert.Contains(Report([cShort, cLong], '', True), 'Memory during the longest hang: GDI 9 412/10 000 · ' +
    'USER 2 455/10 000 · address space 3,1/4,0 GB');
end;

procedure THangRenderTests.WithoutMemoryNoLine;
begin
  Assert.DoesNotContain(Report([cMenu, '    user32.dll+1'], '', False), 'Speicher');
end;

procedure THangRenderTests.NeverNamesWindowTitles;
var
  mText: string;
begin
  mText := Report([cRelations, '    Atlas.IDE.Base370.bpl+10'], '', False);
  Assert.DoesNotContain(mText, 'Editorfenster');
end;

procedure THangRenderTests.PlainRemovesMarkdownMarks;
var
  mText: string;
begin
  mText := THangRender.Plain(TTestSource.Lines(['## Titel', '', '1. **Name**: neu', '   - Rahmen: `Modul+1`',
    '> Hinweis']));
  Assert.AreEqual('Titel' + sLineBreak + sLineBreak + '1. Name: neu' + sLineBreak + '   - Rahmen: Modul+1' + sLineBreak +
    'Hinweis', mText);
end;

procedure THangRenderTests.PlainKeepsIssueNumberWithoutAddress;
var
  mText: string;
begin
  mText := THangRender.Plain(Report([cRelations, '    Atlas.IDE.Base370.bpl+10'],
    StringReplace(cRelationsEntry, ',"fixedIn":"2.4.0"', '', []), False));
  Assert.Contains(mText, 'bekannt (#3603)');
  Assert.DoesNotContain(mText, 'https://');
  Assert.DoesNotContain(mText, '**');
  Assert.DoesNotContain(mText, '`');
  Assert.DoesNotContain(mText, '[');
  Assert.IsFalse(mText.StartsWith('#'));
end;

procedure THangRenderTests.PlainKeepsTextAroundBrokenLink;
begin
  Assert.AreEqual('Liste [a und b', THangRender.Plain('Liste [a und b'));
  Assert.AreEqual('Liste [a](b und c', THangRender.Plain('Liste [a](b und c'));
  Assert.AreEqual('x b y c', THangRender.Plain('x [b](u) y [c](v)'));
  Assert.AreEqual('', THangRender.Plain(''));
end;

procedure THangRenderTests.IssuesListsEachKnownIssueOnce;
var
  mAnalysis: THangAnalysis;
  mIssues: TArray<Integer>;
begin
  mAnalysis := THangAnalyzer.Run(THangLogReader.Parse(TTestSource.Lines([cRelations, '    Atlas.IDE.Base370.bpl+10',
    cMenu, '    vclactnband290.bpl+1', cFilter, '    coreide290.bpl+1'])), TKnownHangsFile.Parse(
    '{"format":1,"hangs":[' + cRelationsEntry + ',' + StringReplace(cMenuEntry, '"origin":"ide",', '"origin":"ide",' +
    '"issue":3603,', []) + ']}'), '', nil);
  mIssues := THangRender.Issues(mAnalysis);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual(3603, mIssues[0]);
end;

procedure THangRenderTests.IssuesIsEmptyWithoutKnownIssue;
var
  mAnalysis: THangAnalysis;
begin
  mAnalysis := THangAnalyzer.Run(THangLogReader.Parse(TTestSource.Lines([cFilter, '    Atlas.IDE.Editor370.bpl+1'])),
    TKnownHangsFile.Parse('{"format":1,"hangs":[]}'), '', nil);
  Assert.AreEqual(0, Integer(Length(THangRender.Issues(mAnalysis))));
end;

initialization
  TDUnitX.RegisterTestFixture(THangRenderTests);

end.
