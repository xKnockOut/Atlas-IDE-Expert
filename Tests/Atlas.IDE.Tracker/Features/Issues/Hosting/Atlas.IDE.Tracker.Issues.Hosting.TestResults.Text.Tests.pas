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
    /// <summary>Jeder Ausgang eines Builds ohne Testzahlen hat seinen Text; Testzahlen gehen vor.</summary>
    [Test]
    procedure OutcomesWithoutTestCounts;
    /// <summary>Jeder Fehler beim Abfragen nennt seinen Grund; fehlender Zugang zählt wie abgelehnter.</summary>
    [Test]
    procedure ErrorsNameTheirReason;
    /// <summary>Hinweis über der Zeile: Projekt, letzter Lauf, Job, Fehler und letzte Abfrage.</summary>
    [Test]
    procedure RowHintNamesRunJobAndError;
    /// <summary>Zeitangaben über den Tag hinaus: Stunden, gestern, Datum.</summary>
    [Test]
    procedure TimesFollowTheLocalDay;
    /// <summary>Während der Abfrage bleibt der alte Build stehen; ohne Startzeit zählt der Abruf.</summary>
    [Test]
    procedure QueryKeepsTheLastBuild;
    /// <summary>Langsamste Tests: Dauer unter und über einer Sekunde, Eintrag führt zur Fundstelle.</summary>
    [Test]
    procedure SlowTestsLeadToTheirPlace;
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

/// <summary>12:00 Uhr Ortszeit am 16.10.2026 in UTC: Stunden davor bleiben in jeder Zeitzone am selben Tag.</summary>
function NoonUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(EncodeDate(2026, 10, 16) + EncodeTime(12, 0, 0, 0));
end;

/// <summary>Setzt deutsche Texte und liefert die bisherige Sprache.</summary>
function UseGerman: TAtlasLanguage;
begin
  Result := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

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

procedure TAtlasTrackerTestResultsTextTests.OutcomesWithoutTestCounts;
const
  cTexts: array[TAtlasCiOutcome] of string = ('Ergebnis unbekannt', 'erfolgreich', 'instabil', 'Build fehlgeschlagen',
    'abgebrochen', 'nicht gebaut');
var
  mSaved: TAtlasLanguage;
  mBuild: TAtlasCiBuild;
  mOutcome: TAtlasCiOutcome;
begin
  mSaved := UseGerman;
  try
    for mOutcome := Low(TAtlasCiOutcome) to High(TAtlasCiOutcome) do
    begin
      mBuild := TAtlasCiBuild.Empty;
      mBuild.Outcome := mOutcome;
      Assert.AreEqual(cTexts[mOutcome], TAtlasTrackerTestResultsText.BuildText(mBuild));
    end;
    Assert.AreEqual('3 fehlgeschlagen',
      TAtlasTrackerTestResultsText.BuildText(Build(7, TAtlasCiOutcome.Aborted, 3)), 'Testzahlen gehen vor');
    mBuild := Build(7, TAtlasCiOutcome.Success, 0);
    mBuild.Passed := 0;
    Assert.AreEqual('erfolgreich', TAtlasTrackerTestResultsText.BuildText(mBuild), 'nie „alle 0 ok“');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerTestResultsTextTests.ErrorsNameTheirReason;
var
  mSaved: TAtlasLanguage;

  procedure Check(AError: TAtlasCiFetchError; const AText: string);
  begin
    Assert.AreEqual(AText, TAtlasTrackerTestResultsText.ErrorText(AError));
  end;

begin
  mSaved := UseGerman;
  try
    Check(TAtlasCiFetchError.None, 'noch nicht abgefragt');
    Check(TAtlasCiFetchError.NoCredentials, 'Anmeldung abgelehnt (Zugang hinterlegen)');
    Check(TAtlasCiFetchError.NotFound, 'Job nicht gefunden');
    Check(TAtlasCiFetchError.Server, 'Antwort nicht lesbar');
    Check(TAtlasCiFetchError.Invalid, 'Antwort nicht lesbar');
    Check(TAtlasCiFetchError.UnknownProvider, 'Anbieter unbekannt');
    Check(TAtlasCiFetchError.Network, 'nicht erreichbar');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerTestResultsTextTests.RowHintNamesRunJobAndError;
var
  mSaved: TAtlasLanguage;
  mRow: TAtlasTestRow;
  mAttempt: string;
begin
  mSaved := UseGerman;
  try
    mRow := SampleView(True).Rows[0];
    mRow.Local.Errors := 1;
    mRow.Local.Configuration := 'Debug';
    mRow.Local.Platform := 'Win64';
    mRow.Ci.Error := TAtlasCiFetchError.Timeout;
    mRow.Ci.Attempt := NoonUtc;
    mAttempt := FormatDateTime('ddddd t', TTimeZone.Local.ToLocalTime(NoonUtc), FormatSettings);
    Assert.AreEqual(string.Join(sLineBreak, TArray<string>.Create(cTestProject,
      'Letzter Lauf: 412 ok, 3 fehlgeschlagen, 3 übersprungen (Debug Win64)', 'Jenkins-Job: atlas',
      'keine Antwort in 5 s', 'Letzte Abfrage: ' + mAttempt,
      'Klick wählt das Projekt, Doppelklick öffnet es')), TAtlasTrackerTestResultsText.RowHint(mRow));
    mRow.Ci.Attempt := 0;
    Assert.DoesNotContain(TAtlasTrackerTestResultsText.RowHint(mRow), 'Letzte Abfrage', 'noch nie abgefragt');
    mRow.TestProject := '';
    mRow.Local := TAtlasProjectTests.Empty;
    mRow.HasCi := False;
    Assert.AreEqual(mRow.Project + sLineBreak + 'Klick wählt das Projekt, Doppelklick öffnet es',
      TAtlasTrackerTestResultsText.RowHint(mRow), 'ohne Lauf und Build-Server');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerTestResultsTextTests.TimesFollowTheLocalDay;
var
  mSaved: TAtlasLanguage;
  mRow: TAtlasTestRow;
begin
  mSaved := UseGerman;
  try
    Assert.AreEqual('vor 3 Std.', TAtlasTrackerTestResultsText.AgoText(IncMinute(NoonUtc, -239), NoonUtc));
    Assert.AreEqual('gestern', TAtlasTrackerTestResultsText.AgoText(IncHour(NoonUtc, -24), NoonUtc));
    Assert.AreEqual('gestern', TAtlasTrackerTestResultsText.AgoText(IncHour(NoonUtc, -13), NoonUtc), 'Kalendertag');
    Assert.AreEqual('gerade eben', TAtlasTrackerTestResultsText.AgoText(IncMinute(NoonUtc, 5), NoonUtc),
      'Uhr des Servers geht vor');
    Assert.AreEqual('gestern', TAtlasTrackerTestResultsText.WhenText(IncHour(NoonUtc, -24), NoonUtc));
    Assert.AreEqual(FormatDateTime('ddddd', EncodeDate(2026, 10, 14)),
      TAtlasTrackerTestResultsText.WhenText(IncHour(NoonUtc, -48), NoonUtc));
    Assert.AreEqual('', TAtlasTrackerTestResultsText.WhenText(0, NoonUtc));
    mRow := SampleView(False).Rows[1];
    mRow.Local.Passed := 0;
    mRow.LocalLevel := TAtlasTestLevel.Warning;
    Assert.AreEqual('keine Tests gelaufen', TAtlasTrackerTestResultsText.PillText(mRow));
    Assert.IsTrue(Abs(TTimeZone.Local.ToLocalTime(TAtlasTrackerTestResultsText.NowUtc) - Now) * SecsPerDay < 60);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerTestResultsTextTests.QueryKeepsTheLastBuild;
var
  mSaved: TAtlasLanguage;
  mRow: TAtlasTestRow;
begin
  mSaved := UseGerman;
  try
    mRow := SampleView(True).Rows[0];
    mRow.Ci.At := IncMinute(NoonUtc, -10);
    mRow.CiQuerying := True;
    mRow.Job.Multibranch := False;
    Assert.AreEqual('Jenkins #482 · 1 fehlgeschlagen · vor 10 Min. · atlas · wird abgefragt …',
      TAtlasTrackerTestResultsText.CiText(mRow, NoonUtc));
    mRow.CiQuerying := False;
    mRow.Ci.Build.StartedUtc := IncMinute(NoonUtc, -30);
    mRow.Ci.Build.DurationMs := 5 * 60 * 1000;
    Assert.AreEqual('Jenkins #482 · 1 fehlgeschlagen · vor 25 Min. · atlas',
      TAtlasTrackerTestResultsText.CiText(mRow, NoonUtc + 1 / SecsPerDay), 'Ende des Laufs, nicht sein Anfang');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerTestResultsTextTests.SlowTestsLeadToTheirPlace;
var
  mSaved: TAtlasLanguage;
  mSlow: TAtlasProjectSlowTest;
  mItem: TAtlasTestFailureItem;
begin
  mSaved := UseGerman;
  try
    mSlow := Default(TAtlasProjectSlowTest);
    mSlow.Test := 'Kasse.Tests.TKasse.Abschluss';
    mSlow.FileName := 'C:\Projekte\Kasse\Kasse.Tests.pas';
    mSlow.Line := 31;
    mSlow.DurationMs := 180;
    Assert.AreEqual('180 ms', TAtlasTrackerTestResultsText.SlowDuration(mSlow));
    mSlow.DurationMs := 2400;
    Assert.AreEqual('2' + FormatSettings.DecimalSeparator + '4 s', TAtlasTrackerTestResultsText.SlowDuration(mSlow));
    mItem := TAtlasTrackerTestResultsText.SlowItem(mSlow);
    Assert.AreEqual(mSlow.Test, mItem.Test);
    Assert.AreEqual('Kasse.Tests.pas:31', TAtlasTrackerTestResultsText.FailureDetail(mItem));
    Assert.IsTrue(mItem.Local and not mItem.Server);
    Assert.AreEqual('Langsamste Tests', TAtlasTrackerTestResultsText.SlowestTitle);
    Assert.AreEqual('… 4 weitere', TAtlasTrackerTestResultsText.MoreText(4));
    Assert.AreEqual('Server', TAtlasTrackerTestResultsText.ServerTag);
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.TestsCompareValues),
      TAtlasTrackerTestResultsText.ButtonText(TAtlasTestResultsButton.Compare));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerTestResultsTextTests);

end.
