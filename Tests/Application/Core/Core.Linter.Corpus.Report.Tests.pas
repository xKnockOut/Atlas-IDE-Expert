unit Core.Linter.Corpus.Report.Tests;

// Tests der Textausgabe eines Korpuslaufs (#3857): Zusammenfassung, Zeit je Projekt, Tabelle je Regel mit Vorlauf
// und Stichprobe, neue und weggefallene Regeln, Fehlalarm-Spitzen und offene Bewertungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TCorpusReportTests = class
  private
    FLanguage: TTextLanguage;
  public
    /// <summary>Texte deutsch; die Sprache vorher merken.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache von vorher wiederherstellen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zusammenfassung und Zeile je Projekt mit Units und Zeit; ein gescheitertes Projekt mit Grund.</summary>
    [Test]
    procedure TextNamesProjectsAndTimes;
    /// <summary>Bei einer Prüfung ohne Symbolindex sagt die Zeile des Projekts, dass Regeln deshalb schweigen.</summary>
    [Test]
    procedure TextNamesMissingIndex;
    /// <summary>Je Regel jetzt, vorher, Veränderung mit Vorzeichen und Stichprobe.</summary>
    [Test]
    procedure TextHasRuleTable;
    /// <summary>Neue und weggefallene Regeln, Fehlalarm-Spitzen und offene Bewertungen mit Datei.</summary>
    [Test]
    procedure TextNamesChangesPeaksAndOpenRatings;
    /// <summary>Nicht verglichene Projekte und solche mit älterem Stand; ohne sie keine Zeile dazu.</summary>
    [Test]
    procedure TextNamesProjectsNotCompared;
    /// <summary>Warum die neue Stichprobe nicht in der Bewertungsdatei steht; ohne Fehler kein Hinweis.</summary>
    [Test]
    procedure TextNamesUnsavedSample;
    /// <summary>Dauer als "6 min 48 s" bzw. "12 s".</summary>
    [Test]
    procedure DurationText;
  end;

implementation

uses
  System.SysUtils,
  Core.Linter.Corpus.List,
  Core.Linter.Corpus.Run,
  Core.Linter.Corpus.Ratings,
  Core.Linter.Corpus.Report;

function Count(const ARule: string; ACurrent, ABefore: Integer): TCorpusRuleCount;
begin
  Result.RuleId := ARule;
  Result.Current := ACurrent;
  Result.Compared := ACurrent;
  Result.Before := ABefore;
end;

function Rate(const ARule: string; ACorrect, AWrong: Integer): TCorpusRuleRate;
begin
  Result := Default(TCorpusRuleRate);
  Result.RuleId := ARule;
  Result.Correct := ACorrect;
  Result.Wrong := AWrong;
end;

function SampleInput: TCorpusReportInput;
begin
  Result := Default(TCorpusReportInput);
  Result.Run.Parallel := 4;
  Result.Run.Milliseconds := 408000;
  SetLength(Result.Run.Projects, 2);
  Result.Run.Projects[0].Name := 'jvcl';
  Result.Run.Projects[0].Units := 812;
  Result.Run.Projects[0].Milliseconds := 130000;
  Result.Run.Projects[1].Name := 'Indy';
  Result.Run.Projects[1].Error := 'git clone: 128';
  Result.Comparison.HasPrevious := True;
  Result.Comparison.Rules := [Count('unused-variable', 412, 410), Count('blocking-call-in-main-thread', 57, 9),
    Count('interface-cycle-without-weak', 31, 31)];
  Result.Comparison.NewRules := ['new-rule'];
  Result.Rates := [Rate('unused-variable', 2, 0), Rate('blocking-call-in-main-thread', 8, 12)];
  Result.Peaks := [Default(TCorpusPeak)];
  Result.Peaks[0].Project := 'jvcl';
  Result.Peaks[0].Wrong := 31;
  Result.OpenRatings := 14;
  Result.RatingsFile := 'korpus/bewertungen.csv';
end;

{ TCorpusReportTests }

procedure TCorpusReportTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TCorpusReportTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

procedure TCorpusReportTests.TextNamesProjectsAndTimes;
var
  mText: string;
begin
  mText := TCorpusReport.Text(SampleInput);
  Assert.IsTrue(mText.Contains('2 Projekte'), mText);
  Assert.IsTrue(mText.Contains('812 Units'), mText);
  Assert.IsTrue(mText.Contains('6 min 48 s'), mText);
  Assert.IsTrue(mText.Contains('4 parallel'), mText);
  Assert.IsTrue(mText.Contains('2 min 10 s'), 'Zeit je Projekt');
  Assert.IsTrue(mText.Contains('git clone: 128'), 'Grund des Fehlers');
  Assert.IsFalse(mText.Contains('ohne Symbolindex'), mText);
end;

procedure TCorpusReportTests.TextNamesMissingIndex;
var
  mInput: TCorpusReportInput;
begin
  mInput := SampleInput;
  mInput.Run.Projects[0].WithoutIndex := True;
  Assert.IsTrue(TCorpusReport.Text(mInput).Contains('  jvcl: 812 Units, 2 min 10 s, ohne Symbolindex'),
    TCorpusReport.Text(mInput));
end;

procedure TCorpusReportTests.TextHasRuleTable;
var
  mText: string;
  mLine: string;
begin
  mText := TCorpusReport.Text(SampleInput);
  for mLine in mText.Split([sLineBreak]) do
  begin
    if mLine.StartsWith('blocking-call-in-main-thread') then
    begin
      Assert.IsTrue(mLine.Contains('57'), mLine);
      Assert.IsTrue(mLine.Contains('+48'), mLine);
      Assert.IsTrue(mLine.Contains('12 von 20 falsch'), mLine);
    end
    else if mLine.StartsWith('unused-variable') then
    begin
      Assert.IsTrue(mLine.Contains('2 von 2 echt'), mLine);
    end
    else if mLine.StartsWith('interface-cycle-without-weak') then
    begin
      Assert.IsTrue(mLine.Contains(' 0 '), mLine);
    end;
  end;
  Assert.IsTrue(mText.Contains('interface-cycle-without-weak'), mText);
end;

procedure TCorpusReportTests.TextNamesChangesPeaksAndOpenRatings;
var
  mText: string;
begin
  mText := TCorpusReport.Text(SampleInput);
  Assert.IsTrue(mText.Contains('new-rule'), mText);
  Assert.IsTrue(mText.Contains('jvcl (31)'), mText);
  Assert.IsTrue(mText.Contains('14'), mText);
  Assert.IsTrue(mText.Contains('korpus/bewertungen.csv'), mText);
end;

procedure TCorpusReportTests.TextNamesProjectsNotCompared;
var
  mInput: TCorpusReportInput;
begin
  mInput := SampleInput;
  Assert.IsFalse(TCorpusReport.Text(mInput).Contains('verglichen'), TCorpusReport.Text(mInput));
  mInput.Comparison.SkippedProjects := ['Indy', 'neu'];
  mInput.Comparison.IndexChangedProjects := ['Spring'];
  mInput.Comparison.OlderProjects := ['jvcl (2026-12-01)'];
  Assert.IsTrue(TCorpusReport.Text(mInput).Contains('Nicht verglichen (nicht in beiden Läufen geprüft): Indy, neu'),
    TCorpusReport.Text(mInput));
  Assert.IsTrue(TCorpusReport.Text(mInput).Contains('(Symbolindex nur in einem der beiden Läufe): Spring'),
    TCorpusReport.Text(mInput));
  Assert.IsTrue(TCorpusReport.Text(mInput).Contains('(im letzten gescheitert): jvcl (2026-12-01)'),
    TCorpusReport.Text(mInput));
end;

procedure TCorpusReportTests.TextNamesUnsavedSample;
var
  mInput: TCorpusReportInput;
begin
  mInput := SampleInput;
  Assert.IsFalse(TCorpusReport.Text(mInput).Contains('Stichprobe fehlt'));
  mInput.RatingsError := 'Ziel nicht ersetzt';
  Assert.IsTrue(TCorpusReport.Text(mInput).Contains('Die neue Stichprobe fehlt in der Bewertungsdatei'),
    TCorpusReport.Text(mInput));
  Assert.IsTrue(TCorpusReport.Text(mInput).Contains('Grund: Ziel nicht ersetzt'), TCorpusReport.Text(mInput));
  Assert.IsFalse(TCorpusReport.Text(mInput).Contains('Unbekannte Bewertung'));
  mInput.UnknownVerdicts := '3 („flasch“)';
  Assert.IsTrue(TCorpusReport.Text(mInput).Contains('Unbekannte Bewertung, zählt als offen (erlaubt sind richtig, ' +
    'falsch, offen): Zeile 3 („flasch“)'), TCorpusReport.Text(mInput));
end;

procedure TCorpusReportTests.DurationText;
begin
  Assert.AreEqual('6 min 48 s', TCorpusReport.Duration(408000));
  Assert.AreEqual('12 s', TCorpusReport.Duration(12400));
end;

initialization
  TDUnitX.RegisterTestFixture(TCorpusReportTests);

end.
