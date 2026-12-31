/// <summary>Tests zu den Texten der Kachel „Testergebnisse“ ohne Fenster (#763, #4382).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.TestResults.Text.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Marke, lokaler Lauf, Zeile des Build-Servers, Fehlschläge und Knöpfe auf Deutsch und Englisch.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerTestResultsTextTests = class
  public
    /// <summary>Lokaler Lauf und Fehlschläge wie im Entwurf.</summary>
    [Test]
    procedure TextsFollowMockup;
    /// <summary>Zeile des Build-Servers, „Stand vom …“ und „lokal grün, Server rot“.</summary>
    [Test]
    procedure ServerTextsAndMismatch;
    /// <summary>Dieselben Texte auf Englisch.</summary>
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Tracker.Issues.Internals.TestResults,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Text,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.TestResults;

{ TAtlasTrackerTestResultsTextTests }

procedure TAtlasTrackerTestResultsTextTests.TextsFollowMockup;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasTestResultsView;
  mRow: TAtlasTestRow;
  mItem: TAtlasTestFailureItem;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := SampleView(False);
    mRow := mView.Rows[0];
    Assert.AreEqual('Atlas.Tests', mRow.Name);
    // Marke „2 fehlgeschlagen“, daneben „412 ok · 3 übersprungen · 18,4 s · 19:41“.
    Assert.AreEqual('2 fehlgeschlagen', TAtlasTrackerTestResultsText.PillText(mRow));
    Assert.AreEqual('412 ok · 3 übersprungen · ' + FormatFloat('0.0', 18.4, FormatSettings) + ' s · ' +
      FormatDateTime('t', TTimeZone.Local.ToLocalTime(NowUtc0), FormatSettings),
      TAtlasTrackerTestResultsText.LocalText(mRow, NowUtc0));
    // „alle 57 ok“ nennt die Zahl schon in der Marke.
    mRow := mView.Rows[1];
    Assert.AreEqual('alle 57 ok', TAtlasTrackerTestResultsText.PillText(mRow));
    Assert.AreEqual(FormatFloat('0.0', 2.1, FormatSettings) + ' s',
      TAtlasTrackerTestResultsText.LocalText(mRow, NowUtc0));
    mRow.Local := TAtlasProjectTests.Empty;
    mRow.LocalLevel := TAtlasTestResults.LocalLevel(mRow.Local);
    Assert.AreEqual('noch kein Lauf', TAtlasTrackerTestResultsText.PillText(mRow));
    Assert.AreEqual('', TAtlasTrackerTestResultsText.LocalText(mRow, NowUtc0));
    Assert.AreEqual('2:05 min', TAtlasTrackerTestResultsText.DurationText(125000));
    // Fehlschläge: Meldung und Datei:Zeile.
    Assert.AreEqual(2, Integer(Length(mView.Failures)));
    mItem := mView.Failures[0];
    Assert.AreEqual('Erwartet 3 Deklarationen, gefunden 0 · Atlas.Core.Index.Tests.pas:214',
      TAtlasTrackerTestResultsText.FailureDetail(mItem));
    mItem.Message := '';
    Assert.AreEqual('Atlas.Core.Index.Tests.pas:214', TAtlasTrackerTestResultsText.FailureDetail(mItem));
    mItem.FileName := '';
    mItem.Message := 'Nur Meldung';
    Assert.AreEqual('Nur Meldung', TAtlasTrackerTestResultsText.FailureDetail(mItem));
    // Zeitangaben.
    Assert.AreEqual('gerade eben', TAtlasTrackerTestResultsText.AgoText(NowUtc0, NowUtc0));
    Assert.AreEqual('vor 40 Min.', TAtlasTrackerTestResultsText.AgoText(IncMinute(NowUtc0, -40), NowUtc0));
    Assert.AreEqual('vor 4 Tagen', TAtlasTrackerTestResultsText.AgoText(IncDay(NowUtc0, -4), NowUtc0));
    Assert.AreEqual('', TAtlasTrackerTestResultsText.AgoText(0, NowUtc0));
    Assert.AreEqual('Fehlgeschlagene erneut ausführen',
      TAtlasTrackerTestResultsText.ButtonText(TAtlasTestResultsButton.Rerun));
    Assert.AreEqual('Im Debugger', TAtlasTrackerTestResultsText.ButtonText(TAtlasTestResultsButton.Debug));
    Assert.AreEqual('Im Browser', TAtlasTrackerTestResultsText.ButtonText(TAtlasTestResultsButton.Browse));
    Assert.Contains(TAtlasTrackerTestResultsText.RowHint(mView.Rows[0]), cTestProject);
    Assert.Contains(TAtlasTrackerTestResultsText.EmptyText, 'Tests ausführen');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerTestResultsTextTests.ServerTextsAndMismatch;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasTestResultsView;
  mRow: TAtlasTestRow;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := SampleView(True);
    mRow := mView.Rows[0];
    Assert.IsTrue(mRow.HasCi);
    // Zweite Zeile wie im Issue: „Jenkins #482 · 1 fehlgeschlagen · vor 40 Min. · main“.
    Assert.AreEqual('Jenkins #482 · 1 fehlgeschlagen · vor 40 Min. · main',
      TAtlasTrackerTestResultsText.CiText(mRow, NowUtc0));
    mRow.Ci.Build.Workflow := 'Tests';
    Assert.AreEqual('Jenkins #482 (Tests) · 1 fehlgeschlagen · vor 40 Min. · main',
      TAtlasTrackerTestResultsText.CiText(mRow, NowUtc0), 'Name des Workflows');
    mRow.Ci.Build.Workflow := '';
    // Server-Fehlschläge stehen in derselben Liste, mit Marke „Server“.
    Assert.AreEqual(3, Integer(Length(mView.Failures)));
    Assert.IsTrue(mView.Failures[2].Server);
    // Nicht erreichbar: letzter Stand mit „Stand vom …“, kein Fehler.
    mRow.CiStale := True;
    Assert.StartsWith('Jenkins #482 · 1 fehlgeschlagen · vor 40 Min. · main · Stand vom ',
      TAtlasTrackerTestResultsText.CiText(mRow, NowUtc0));
    // Noch nie abgerufen.
    mRow.Ci := TAtlasProjectCi.Empty;
    mRow.CiStale := False;
    mRow.Ci.Error := TAtlasCiFetchError.Network;
    Assert.AreEqual('Jenkins · nicht erreichbar · main', TAtlasTrackerTestResultsText.CiText(mRow, NowUtc0));
    mRow.CiQuerying := True;
    Assert.AreEqual('Jenkins · wird abgefragt … · main', TAtlasTrackerTestResultsText.CiText(mRow, NowUtc0));
    mRow.HasCi := False;
    Assert.AreEqual('', TAtlasTrackerTestResultsText.CiText(mRow, NowUtc0));
    Assert.AreEqual('lokal grün, Server rot',
      TAtlasTrackerTestResultsText.MismatchText(TAtlasTestMismatch.LocalGreenServerRed));
    Assert.AreEqual('lokal rot, Server grün',
      TAtlasTrackerTestResultsText.MismatchText(TAtlasTestMismatch.LocalRedServerGreen));
    Assert.AreEqual('', TAtlasTrackerTestResultsText.MismatchText(TAtlasTestMismatch.None));
    Assert.AreEqual('instabil', TAtlasTrackerTestResultsText.BuildText(Build(7, TAtlasCiOutcome.Unstable, 0)));
    Assert.AreEqual('alle 400 ok', TAtlasTrackerTestResultsText.BuildText(Build(7, TAtlasCiOutcome.Success, 0)));
    Assert.AreEqual('Anmeldung abgelehnt (Zugang hinterlegen)',
      TAtlasTrackerTestResultsText.ErrorText(TAtlasCiFetchError.Unauthorized));
    Assert.AreEqual('keine Antwort in 5 s', TAtlasTrackerTestResultsText.ErrorText(TAtlasCiFetchError.Timeout));
    Assert.AreEqual('noch kein fertiger Lauf', TAtlasTrackerTestResultsText.ErrorText(TAtlasCiFetchError.NoBuild));
    Assert.AreEqual('Abfragelimit erreicht', TAtlasTrackerTestResultsText.ErrorText(TAtlasCiFetchError.RateLimited));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerTestResultsTextTests.EnglishTexts;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasTestResultsView;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mView := SampleView(True);
    Assert.AreEqual('2 failed', TAtlasTrackerTestResultsText.PillText(mView.Rows[0]));
    Assert.AreEqual('all 57 passed', TAtlasTrackerTestResultsText.PillText(mView.Rows[1]));
    Assert.AreEqual('Jenkins #482 · 1 failed · 40 min ago · main',
      TAtlasTrackerTestResultsText.CiText(mView.Rows[0], NowUtc0));
    Assert.AreEqual('green locally, red on the server',
      TAtlasTrackerTestResultsText.MismatchText(TAtlasTestMismatch.LocalGreenServerRed));
    Assert.AreEqual('Re-run failed', TAtlasTrackerTestResultsText.ButtonText(TAtlasTestResultsButton.Rerun));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerTestResultsTextTests);

end.
