/// <summary>Tests von Testing.Internals.BreakingReport: Statusfeld und Fensterinhalt der Suchen (#3932, #4003).
/// </summary>
unit Atlas.IDE.Tests.Testing.Internals.BreakingReport.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult;

type
  /// <summary>Tests von TAtlasBreakingReport.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBreakingReportTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Gefundener Commit nach zwei Schritten.</summary>
    function CommitFound: TAtlasBreakingResult;
    /// <summary>Gefundener Block in Src/A.pas nach einem Lauf.</summary>
    function ChangeFound: TAtlasBreakingResult;
    /// <summary>Knöpfe von AInfo als „Beschriftung=Wahl“, mit | getrennt.</summary>
    function ActionsText(const AInfo: TAtlasBreakingInfo): string;
    /// <summary>Zeile als „Schritt|Betreff|Ergebnis“, dahinter ! bei rot und * bei ausgewählt.</summary>
    function RowText(const ARow: TAtlasBreakingRow): string;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Statusfeld vor dem ersten Lauf und je Lauf, wie im Issue.</summary>
    [Test]
    procedure StatusNamesStepAndTime;
    /// <summary>Unter einer Minute Sekunden, sonst gerundete Minuten.</summary>
    [Test]
    [TestCase('Sekunden', '59,59 s')]
    [TestCase('EineMinute', '60,1 min')]
    [TestCase('Gerundet', '95,2 min')]
    procedure TimeIsSecondsOrMinutes(ASeconds: Integer; const AExpected: string);
    /// <summary>Verursacher: Aussage mit Routinen, seine Zeile ausgewählt, Zahlen und beide Knöpfe.</summary>
    [Test]
    procedure CommitFoundNamesCulprit;
    /// <summary>Mehr als fünf Routinen kürzt die Aussage.</summary>
    [Test]
    procedure SummaryShortensSymbols;
    /// <summary>Der Abzweig als guter Stand steht in der Aussage, Hashes gekürzt.</summary>
    [Test]
    procedure SummaryNamesFork;
    /// <summary>Scheiterte die Suche nach den Routinen, nennt die Aussage den Grund.</summary>
    [Test]
    procedure SummaryNamesSymbolsError;
    /// <summary>Kein Commit im Bereich: kein Fehler, keine Liste, nur Schließen.</summary>
    [Test]
    procedure NoCandidatesIsNoError;
    /// <summary>Guter Stand selbst rot: Fehler mit „Guten Stand wählen …“.</summary>
    [Test]
    procedure UnusableGoodOffersChoice;
    /// <summary>Fehler des Werkzeugs: „Guten Stand wählen …“ nur, wenn der Ablauf es verlangt.</summary>
    [Test]
    procedure RefusedOffersGoodOnRequest;
    /// <summary>Änderung: Liste der Blöcke mit ihrer neuen Zeile, Vergleichen und Zurücknehmen.</summary>
    [Test]
    procedure ChangeFoundListsBlocks;
    /// <summary>Mehrere Blöcke: „Blöcke zurücknehmen“; mit einer ganzen Datei fehlt der Knopf.</summary>
    [Test]
    procedure RevertDependsOnBlocks;
    /// <summary>Neue und gelöschte Dateien heißen so, und die Aussage sagt, warum „zurücknehmen“ fehlt.</summary>
    [Test]
    procedure NewAndDeletedFilesStay;
    /// <summary>Ist das Format einer Datei die Ursache, stehen altes und neues in Liste, Meldungsansicht und Vergleich;
    /// „zurücknehmen“ fehlt mit eigener Begründung.</summary>
    [Test]
    procedure FormatIsShownAndStays;
    /// <summary>Vorzeitig beendet, aber eingegrenzt: Die Blöcke stehen da und lassen sich vergleichen.</summary>
    [Test]
    procedure RunLimitShowsNarrowedBlocks;
    /// <summary>Ein Block mit mehreren Stellen zählt in der Eingrenzung einmal, jede Stelle hat ihre Zeile.</summary>
    [Test]
    procedure NarrowedCountsBlocksNotPlaces;
    /// <summary>Ohne Ursache zeigt die Änderungssuche ihre Läufe.</summary>
    [Test]
    procedure ChangeWithoutCauseListsRuns;
    /// <summary>Blöcke für die Meldungsansicht: Stelle und Zeile, höchstens cMaxBlockLines, dann die Zahl der übrigen.
    /// </summary>
    [Test]
    procedure BlockLinesAreLimited;
    /// <summary>Unterschiede: je Datei ein Kopf, je Block alte und neue Zeilen.</summary>
    [Test]
    procedure DiffShowsBlocksPerFile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.Internals.BreakingReport;

/// <summary>Schritt mit dem Commit AId „ATitle“.</summary>
function StepOf(const AId, ATitle: string; AOutcome: TAtlasBreakingOutcome; const ADetail: string):
  TAtlasBreakingStep;
begin
  Result := Default(TAtlasBreakingStep);
  Result.Commit.Id := AId;
  Result.Commit.Title := ATitle;
  Result.Outcome := AOutcome;
  Result.Detail := ADetail;
end;

/// <summary>Block mit einer alten und einer neuen Zeile.</summary>
function BlockOf(const AFileName: string; ALine: Integer; const AOld, ANew: string): TAtlasBreakingBlock;
begin
  Result := Default(TAtlasBreakingBlock);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.OldLines := [AOld];
  if ANew <> '' then
  begin
    Result.NewLines := [ANew];
  end;
end;

procedure TAtlasBreakingReportTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBreakingReportTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

function TAtlasBreakingReportTests.CommitFound: TAtlasBreakingResult;
begin
  Result := Default(TAtlasBreakingResult);
  Result.Kind := TAtlasBreakingKind.Commit;
  Result.Status := TAtlasBreakingStatus.Found;
  Result.Message := 'Verursacher: abc „Rundung“ (PR #7)';
  Result.Culprit.Id := 'abc';
  Result.Symbols := ['TA.X', 'TB.Y'];
  Result.Total := 23;
  Result.Seconds := 420;
  Result.Steps := [StepOf('v1', '', TAtlasBreakingOutcome.Green, ''),
    StepOf('abc', 'Rundung', TAtlasBreakingOutcome.Red, 'erwartet 2')];
end;

function TAtlasBreakingReportTests.ChangeFound: TAtlasBreakingResult;
begin
  Result := Default(TAtlasBreakingResult);
  Result.Kind := TAtlasBreakingKind.Change;
  Result.Status := TAtlasBreakingStatus.Found;
  Result.Message := 'Ursache';
  Result.Total := 10;
  Result.Seconds := 95;
  Result.Steps := [StepOf('', '', TAtlasBreakingOutcome.Red, '')];
  Result.Steps[0].Reverted := 4;
  Result.Blocks := [BlockOf('Src/A.pas', 6, '  b := 2;', '  b := 20;')];
end;

function TAtlasBreakingReportTests.ActionsText(const AInfo: TAtlasBreakingInfo): string;
var
  mAction: TAtlasBreakingAction;
begin
  Result := '';
  for mAction in AInfo.Actions do
  begin
    Result := Result + Format('|%s=%d', [mAction.Caption, Ord(mAction.Choice)]);
  end;
end;

function TAtlasBreakingReportTests.RowText(const ARow: TAtlasBreakingRow): string;
begin
  Result := string.Join('|', TArray<string>.Create(ARow.Step, ARow.Subject, ARow.Outcome));
  if ARow.Failed then
  begin
    Result := Result + '!';
  end;
  if ARow.Selected then
  begin
    Result := Result + '*';
  end;
end;

procedure TAtlasBreakingReportTests.StatusNamesStepAndTime;
begin
  Assert.AreEqual('Suche wird vorbereitet · 12 s', TAtlasBreakingReport.StatusText(0, 0, 12));
  Assert.AreEqual('Schritt 3 von etwa 5 · 4 min', TAtlasBreakingReport.StatusText(3, 5, 240));
end;

procedure TAtlasBreakingReportTests.TimeIsSecondsOrMinutes(ASeconds: Integer; const AExpected: string);
begin
  Assert.AreEqual(AExpected, TAtlasBreakingReport.TimeText(ASeconds));
end;

procedure TAtlasBreakingReportTests.CommitFoundNamesCulprit;
var
  mInfo: TAtlasBreakingInfo;
begin
  mInfo := TAtlasBreakingReport.Info(CommitFound);
  Assert.AreEqual('Atlas: Verursachenden Commit suchen', mInfo.Title);
  Assert.AreEqual('Verursacher: abc „Rundung“ (PR #7). Im Pfad des Tests geändert: TA.X, TB.Y.', mInfo.Summary);
  Assert.IsFalse(mInfo.IsError);
  Assert.AreEqual('Schritt|Commit|Ergebnis', string.Join('|', mInfo.Columns));
  Assert.AreEqual(2, Integer(Length(mInfo.Rows)));
  Assert.AreEqual('1|v1|grün', RowText(mInfo.Rows[0]));
  Assert.AreEqual('2|abc Rundung|rot – erwartet 2!*', RowText(mInfo.Rows[1]));
  Assert.AreEqual('2 Stände gebaut (23 Commits im Bereich) · 7 min', mInfo.Stats);
  Assert.AreEqual('|Zum Commit=1|Vergleich=2', ActionsText(mInfo));
end;

procedure TAtlasBreakingReportTests.SummaryShortensSymbols;
var
  mResult: TAtlasBreakingResult;
begin
  mResult := CommitFound;
  mResult.Symbols := ['A', 'B', 'C', 'D', 'E', 'F'];
  Assert.EndsWith('geändert: A, B, C, D, E, ….', TAtlasBreakingReport.Info(mResult).Summary);
end;

procedure TAtlasBreakingReportTests.SummaryNamesFork;
var
  mResult: TAtlasBreakingResult;
begin
  mResult := CommitFound;
  mResult.Symbols := nil;
  mResult.Message := 'Satz.';
  mResult.Good := 'v1';
  mResult.Bad := 'HEAD';
  mResult.Fork := '1234567' + StringOfChar(Char('0'), 33);
  Assert.AreEqual('Satz. v1 liegt nicht auf der Linie von HEAD; als guter Stand diente der Abzweig 1234567.',
    TAtlasBreakingReport.Info(mResult).Summary);
end;

procedure TAtlasBreakingReportTests.SummaryNamesSymbolsError;
var
  mResult: TAtlasBreakingResult;
begin
  Assert.IsTrue(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Commit, '{"status":"found","culprit":{"commit":' +
    '"abc"},"symbols":[],"symbolsError":"Index kaputt","message":"Verursacher: abc"}', mResult));
  Assert.AreEqual('Verursacher: abc. Geänderte Routinen im Pfad des Tests nicht ermittelt: Index kaputt',
    TAtlasBreakingReport.Info(mResult).Summary);
end;

procedure TAtlasBreakingReportTests.NoCandidatesIsNoError;
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  mResult := Default(TAtlasBreakingResult);
  mResult.Status := TAtlasBreakingStatus.NoCandidates;
  mResult.Message := 'Kein Commit.';
  mInfo := TAtlasBreakingReport.Info(mResult);
  Assert.IsFalse(mInfo.IsError);
  Assert.AreEqual(0, Integer(Length(mInfo.Rows)));
  Assert.AreEqual('', mInfo.Stats);
  Assert.AreEqual('', ActionsText(mInfo));
end;

procedure TAtlasBreakingReportTests.UnusableGoodOffersChoice;
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  mResult := CommitFound;
  mResult.Status := TAtlasBreakingStatus.GoodUnusable;
  mInfo := TAtlasBreakingReport.Info(mResult);
  Assert.IsTrue(mInfo.IsError);
  Assert.AreEqual('|Guten Stand wählen …=3', ActionsText(mInfo));
  Assert.IsFalse(mInfo.Rows[1].Selected);
end;

procedure TAtlasBreakingReportTests.RefusedOffersGoodOnRequest;
var
  mInfo: TAtlasBreakingInfo;
begin
  mInfo := TAtlasBreakingReport.Refused(TAtlasBreakingKind.Commit, 'Kein Tag'#13#10, True);
  Assert.AreEqual('Kein Tag', mInfo.Summary);
  Assert.IsTrue(mInfo.IsError);
  Assert.AreEqual('|Guten Stand wählen …=3', ActionsText(mInfo));
  mInfo := TAtlasBreakingReport.Refused(TAtlasBreakingKind.Change, 'Fehler', False);
  Assert.AreEqual('Atlas: Ursache unter meinen Änderungen suchen', mInfo.Title);
  Assert.AreEqual('', ActionsText(mInfo));
end;

procedure TAtlasBreakingReportTests.ChangeFoundListsBlocks;
var
  mInfo: TAtlasBreakingInfo;
begin
  mInfo := TAtlasBreakingReport.Info(ChangeFound);
  Assert.AreEqual('Schritt|Stelle|Änderung', string.Join('|', mInfo.Columns));
  Assert.AreEqual(1, Integer(Length(mInfo.Rows)));
  Assert.AreEqual('1|Src/A.pas:6|+ b := 20;*', RowText(mInfo.Rows[0]));
  Assert.AreEqual('1 Läufe · 2 min', mInfo.Stats);
  Assert.AreEqual('|Vergleichen=2|Block zurücknehmen=4', ActionsText(mInfo));
end;

procedure TAtlasBreakingReportTests.RevertDependsOnBlocks;
var
  mResult: TAtlasBreakingResult;
begin
  mResult := ChangeFound;
  mResult.Blocks := mResult.Blocks + [BlockOf('B.pas', 1, 'weg', '')];
  Assert.AreEqual('|Vergleichen=2|Blöcke zurücknehmen=4', ActionsText(TAtlasBreakingReport.Info(mResult)));
  Assert.AreEqual('2|B.pas:1|- weg', RowText(TAtlasBreakingReport.Info(mResult).Rows[1]));
  mResult.Blocks[1].WholeFile := True;
  Assert.AreEqual('|Vergleichen=2', ActionsText(TAtlasBreakingReport.Info(mResult)));
  Assert.AreEqual('2|B.pas:1|gelöschte Datei', RowText(TAtlasBreakingReport.Info(mResult).Rows[1]));
end;

procedure TAtlasBreakingReportTests.NewAndDeletedFilesStay;
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  mResult := ChangeFound;
  mResult.Message := 'Ursache (Blöcke: 2):';
  mResult.Blocks := [BlockOf('Neu.pas', 1, '', 'unit Neu;'), BlockOf('Alt.pas', 1, 'unit Alt;', '')];
  mResult.Blocks[0].OldLines := nil;
  mResult.Blocks[0].WholeFile := True;
  mResult.Blocks[1].WholeFile := True;
  mInfo := TAtlasBreakingReport.Info(mResult);
  Assert.AreEqual('1|Neu.pas:1|neue Datei*', RowText(mInfo.Rows[0]));
  Assert.AreEqual('2|Alt.pas:1|gelöschte Datei', RowText(mInfo.Rows[1]));
  Assert.AreEqual('|Vergleichen=2', ActionsText(mInfo));
  Assert.AreEqual('Ursache (Blöcke: 2). Neue, gelöschte und als Ganzes geänderte Dateien nimmt Atlas nicht zurück.',
    mInfo.Summary);
  Assert.AreEqual('--- Neu.pas|+++ Neu.pas|@@ -0,0 +1 @@|+unit Neu;|--- Alt.pas|+++ Alt.pas|@@ -1 +0,0 @@|-unit Alt;',
    string.Join('|', TAtlasBreakingReport.BlockDiff(mResult.Blocks)));
end;

procedure TAtlasBreakingReportTests.FormatIsShownAndStays;
const
  cShown = 'Kodierung, BOM oder Zeilenenden: UTF-8 mit BOM, CRLF → UTF-8 ohne BOM, CRLF';
  cStays = 'Kodierung, BOM und Zeilenenden nimmt Atlas nicht zurück; umstellen im Atlas-Statusfeld, Zeile „Datei“.';
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  Assert.IsTrue(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Change, '{"status":"found","blocks":3,' +
    '"cause":[{"file":"A.pas","line":1,"old":[],"new":[],"wholeFile":true,"formatChanged":true,' +
    '"oldFormat":"UTF-8 mit BOM, CRLF","newFormat":"UTF-8 ohne BOM, CRLF"}],"message":"Ursache."}', mResult));
  mInfo := TAtlasBreakingReport.Info(mResult);
  Assert.AreEqual('1|A.pas:1|' + cShown + '*', RowText(mInfo.Rows[0]));
  Assert.AreEqual('|Vergleichen=2', ActionsText(mInfo));
  Assert.AreEqual('Ursache. ' + cStays, mInfo.Summary);
  Assert.Contains(TAtlasBreakingReport.BlockLines(mResult)[0], cShown);
  Assert.AreEqual('--- A.pas|+++ A.pas|' + cShown, string.Join('|', TAtlasBreakingReport.BlockDiff(mResult.Blocks)));
  // Mit einer Zeile zusammen: Der Vergleich zeigt beide.
  mResult.Blocks := [BlockOf('A.pas', 6, 'alt', 'neu')] + mResult.Blocks;
  Assert.AreEqual('--- A.pas|+++ A.pas|@@ -6 +6 @@|-alt|+neu|' + cShown,
    string.Join('|', TAtlasBreakingReport.BlockDiff(mResult.Blocks)));
  Assert.AreEqual('|Vergleichen=2', ActionsText(TAtlasBreakingReport.Info(mResult)));
end;

procedure TAtlasBreakingReportTests.RunLimitShowsNarrowedBlocks;
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  Assert.IsTrue(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Change, '{"status":"runLimit","blocks":10,' +
    '"cause":[{"file":"A.pas","line":6,"old":["x"],"new":["y"]},{"file":"B.pas","line":1,"old":[],"new":["z"]}],' +
    '"message":"Angehalten."}', mResult));
  mInfo := TAtlasBreakingReport.Info(mResult);
  Assert.IsTrue(mInfo.IsError);
  Assert.AreEqual('Angehalten. Bisher eingegrenzt auf 2 von 10 Blöcken.', mInfo.Summary);
  Assert.AreEqual(2, Integer(Length(mInfo.Rows)));
  Assert.AreEqual('|Vergleichen=2', ActionsText(mInfo));
end;

procedure TAtlasBreakingReportTests.NarrowedCountsBlocksNotPlaces;
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  Assert.IsTrue(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Change, '{"status":"runLimit","blocks":10,' +
    '"causeBlocks":1,"cause":[{"file":"A.dfm","line":3,"old":["x"],"new":["y"]},{"file":"A.dfm","line":9,' +
    '"old":[],"new":["z"]}],"message":"Angehalten."}', mResult));
  mInfo := TAtlasBreakingReport.Info(mResult);
  Assert.AreEqual('Angehalten. Bisher eingegrenzt auf 1 von 10 Blöcken.', mInfo.Summary);
  Assert.AreEqual(2, Integer(Length(mInfo.Rows)));
end;

procedure TAtlasBreakingReportTests.ChangeWithoutCauseListsRuns;
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  mResult := ChangeFound;
  mResult.Status := TAtlasBreakingStatus.Other;
  mResult.Blocks := nil;
  mInfo := TAtlasBreakingReport.Info(mResult);
  Assert.IsTrue(mInfo.IsError);
  Assert.AreEqual('Schritt|Zurückgenommen|Ergebnis', string.Join('|', mInfo.Columns));
  Assert.AreEqual('1|4 von 10 Blöcken|rot!', RowText(mInfo.Rows[0]));
  Assert.AreEqual('', ActionsText(mInfo));
end;

procedure TAtlasBreakingReportTests.BlockLinesAreLimited;
var
  mResult: TAtlasBreakingResult;
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mResult := ChangeFound;
  mLines := TAtlasBreakingReport.BlockLines(mResult);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.Contains(mLines[0], 'Src/A.pas:6');
  Assert.Contains(mLines[0], 'b := 20;');
  SetLength(mResult.Blocks, TAtlasBreakingReport.cMaxBlockLines + 3);
  for mIndex := 1 to High(mResult.Blocks) do
  begin
    mResult.Blocks[mIndex] := mResult.Blocks[0];
  end;
  mLines := TAtlasBreakingReport.BlockLines(mResult);
  Assert.AreEqual(TAtlasBreakingReport.cMaxBlockLines + 1, Integer(Length(mLines)));
  Assert.Contains(mLines[High(mLines)], '3');
end;

procedure TAtlasBreakingReportTests.DiffShowsBlocksPerFile;
var
  mBlocks: TArray<TAtlasBreakingBlock>;
begin
  mBlocks := [BlockOf('A.pas', 6, 'alt', 'neu'), BlockOf('A.pas', 9, 'weg', ''), BlockOf('B.res', 1, '', ''),
    BlockOf('C.res', 1, '', '')];
  mBlocks[2].WholeFile := True;
  mBlocks[2].OldLines := nil;
  mBlocks[3].WholeFile := True;
  mBlocks[3].OldLines := nil;
  mBlocks[3].NewLines := [''];
  Assert.AreEqual('--- A.pas|+++ A.pas|@@ -6 +6 @@|-alt|+neu|@@ -9 +8,0 @@|-weg|--- B.res|+++ B.res|ganze Datei|' +
    '--- C.res|+++ C.res|neue Datei',
    string.Join('|', TAtlasBreakingReport.BlockDiff(mBlocks)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakingReportTests);

end.
