unit Core.Linter.Corpus.Ratings.Tests;

// Tests der Bewertungen eines Korpuslaufs (#3857): CSV wie Get-RuleQuality.ps1, Stichprobe ohne doppelte Bewertung,
// Fehlalarmquote je Regel und Fehlalarm-Spitzen je Projekt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCorpusRatingsTests = class
  public
    /// <summary>Parse liest die Spalten der Bewertungsdatei, Kopfzeile und leere Zeilen fallen weg; Felder in
    /// Anführungszeichen dürfen Kommas enthalten.</summary>
    [Test]
    procedure ParseReadsCsv;
    /// <summary>Mit Semikolon als Trenner; Kommas sind dann Teil des Felds, weitere Spalten zählen nicht.</summary>
    [Test]
    procedure ParseReadsSemicolon;
    /// <summary>Nicht deutbare Zeilen werden mit ihrer Nummer genannt; Leerzeilen und geleerte Zeilen nicht.</summary>
    [Test]
    procedure ParseNamesBadLines;
    /// <summary>Unbekannte Bewertungen (Tippfehler) werden mit ihrer Zeile in der Datei genannt; eine leere gilt ohne
    /// Meldung als offen.</summary>
    [Test]
    procedure UnknownVerdictsNameTheirLine;
    /// <summary>Genannt werden nur die ersten, danach „…“.</summary>
    [Test]
    procedure UnknownVerdictsAreLimited;
    /// <summary>Eine leere Datei bekommt Kopfzeile und Zeilen, die Parse wieder liest.</summary>
    [Test]
    procedure CsvRoundTrip;
    /// <summary>Angehängt wird mit dem Trenner der Datei und auf einer neuen Zeile; ohne neue Zeilen nichts.</summary>
    [Test]
    procedure AdditionFitsTheFile;
    /// <summary>Stichprobe: je Regel bis zur Größe aufgefüllt, bewertete Stellen nicht noch einmal, offen markiert.
    /// </summary>
    [Test]
    procedure SampleSkipsRatedFindings;
    /// <summary>Stichprobe verteilt sich über die Treffer statt nur die ersten zu nehmen.</summary>
    [Test]
    procedure SampleSpreadsOverFindings;
    /// <summary>Mehrere Treffer einer Regel in einer Zeile sind eine Stelle: Sie belegen einen Platz der Stichprobe.
    /// </summary>
    [Test]
    procedure SampleTakesALineOnce;
    /// <summary>Eine Regel mit sehr vielen Treffern hält das Ende des Laufs nicht auf.</summary>
    [Test]
    [Category('Benchmark')]
    procedure SampleOfFrequentRuleStaysFast;
    /// <summary>Quote je Regel: richtig, falsch, offen; offen zählt nicht zur Quote.</summary>
    [Test]
    procedure RatesCountVerdicts;
    /// <summary>Fehlalarm-Spitzen: falsche Bewertungen je Projekt, meiste zuerst.</summary>
    [Test]
    procedure PeaksPerProject;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Core.Linter.Corpus.List,
  Core.Linter.Corpus.List.TestSupport,
  Core.Linter.Corpus.Ratings;

const
  cSemicolonCsv = 'Regel-ID;Datei;Zeile;Bewertung;Datum;Grund'#13#10 +
    'unused-variable;jvcl/run/a,b.pas;8;Falsch;01.12.2026;"erzeugt; nicht gepflegt"';
  cCsv = 'Regel-ID,Datei,Zeile,Bewertung,Datum'#13#10 +
    'unused-variable,jvcl/run/JvA.pas,3,richtig,2026-12-01'#13#10 +
    #13#10 +
    'unused-variable,"jvcl/run/a,b.pas",8,falsch,2026-12-01'#13#10 +
    'empty-except,Indy/Lib/IdTCP.pas,12,offen,2026-12-18'#13#10;

  cTypoCsv = 'Regel-ID;Datei;Zeile;Bewertung'#13#10 +
    'a;x.pas;1;flasch'#13#10 +
    'a;x.pas;2;'#13#10 +
    #13#10 +
    'a;x.pas;3;Richtig'#13#10 +
    'a;x.pas;4;ok'#13#10;

/// <summary>Bewertungen aus ACsv, in dem sich jede Zeile deuten lässt.</summary>
function Ratings(const ACsv: string): TArray<TCorpusRating>;
var
  mBadLines: TArray<Integer>;
begin
  Result := TCorpusRatings.Parse(ACsv, mBadLines);
  Assert.AreEqual(0, Integer(Length(mBadLines)), 'nicht deutbare Zeilen');
end;

function Rating(const ARule, AFile: string; ALine: Integer; const AVerdict: string): TCorpusRating;
begin
  Result := Default(TCorpusRating);
  Result.RuleId := ARule;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Verdict := AVerdict;
  Result.Date := '2026-12-18';
end;

{ TCorpusRatingsTests }

procedure TCorpusRatingsTests.ParseReadsCsv;
var
  mRatings: TArray<TCorpusRating>;
begin
  mRatings := Ratings(cCsv);
  Assert.AreEqual(NativeInt(3), NativeInt(Length(mRatings)));
  Assert.AreEqual('unused-variable', mRatings[0].RuleId);
  Assert.AreEqual('jvcl/run/JvA.pas', mRatings[0].FileName);
  Assert.AreEqual(3, mRatings[0].Line);
  Assert.AreEqual(TCorpusRatings.cCorrect, mRatings[0].Verdict);
  Assert.AreEqual('2026-12-01', mRatings[0].Date);
  Assert.AreEqual('jvcl/run/a,b.pas', mRatings[1].FileName);
  Assert.AreEqual(TCorpusRatings.cOpen, mRatings[2].Verdict);
end;

procedure TCorpusRatingsTests.ParseReadsSemicolon;
var
  mRatings: TArray<TCorpusRating>;
begin
  mRatings := Ratings(cSemicolonCsv);
  Assert.AreEqual(1, Integer(Length(mRatings)));
  Assert.AreEqual('jvcl/run/a,b.pas', mRatings[0].FileName);
  Assert.AreEqual(8, mRatings[0].Line);
  Assert.AreEqual(TCorpusRatings.cWrong, mRatings[0].Verdict);
  Assert.AreEqual('01.12.2026', mRatings[0].Date);
end;

procedure TCorpusRatingsTests.ParseNamesBadLines;
var
  mRatings: TArray<TCorpusRating>;
  mBadLines: TArray<Integer>;
begin
  mRatings := TCorpusRatings.Parse(TCorpusRatings.cHeader + #10'a,x.pas,1,falsch'#10#10',,,,'#10'a,"x.pas,2,falsch,'#10 +
    'a,x.pas,drei,falsch,'#10'a,x.pas,4'#10'a;x.pas;5;falsch;'#10'a,y.pas,6,richtig,'#10, mBadLines);
  Assert.AreEqual(2, Integer(Length(mRatings)));
  Assert.AreEqual('y.pas', mRatings[1].FileName);
  Assert.AreEqual(4, Integer(Length(mBadLines)));
  Assert.AreEqual(5, mBadLines[0], 'offenes Anführungszeichen');
  Assert.AreEqual(6, mBadLines[1], 'keine Zeilennummer');
  Assert.AreEqual(7, mBadLines[2], 'zu wenige Felder');
  Assert.AreEqual(8, mBadLines[3], 'anderer Trenner als die Kopfzeile');
  TCorpusRatings.Parse('Regel-ID,Datei,Zeile,Datum,Bewertung', mBadLines);
  Assert.AreEqual(1, Integer(Length(mBadLines)), 'Spalten vertauscht');
end;

procedure TCorpusRatingsTests.UnknownVerdictsNameTheirLine;
begin
  Assert.AreEqual('2 („flasch“), 6 („ok“)', TCorpusRatings.UnknownVerdicts(Ratings(cTypoCsv)));
  Assert.AreEqual('', TCorpusRatings.UnknownVerdicts(Ratings(cCsv)));
end;

procedure TCorpusRatingsTests.UnknownVerdictsAreLimited;
var
  mCsv: string;
  mIndex: Integer;
begin
  mCsv := '';
  for mIndex := 1 to TCorpusRatings.cShownLines + 1 do
  begin
    mCsv := mCsv + Format('a,x.pas,%d,ja,'#10, [mIndex]);
  end;
  Assert.EndsWith('10 („ja“), …', TCorpusRatings.UnknownVerdicts(Ratings(mCsv)));
end;

procedure TCorpusRatingsTests.AdditionFitsTheFile;
begin
  Assert.AreEqual(#13#10'r;p/x,y.pas;3;offen;2026-12-18'#13#10,
    TCorpusRatings.Addition(cSemicolonCsv, [Rating('r', 'p/x,y.pas', 3, 'offen')]));
  Assert.AreEqual('r,"p/x,y.pas",3,offen,2026-12-18'#13#10,
    TCorpusRatings.Addition(cCsv, [Rating('r', 'p/x,y.pas', 3, 'offen')]));
  Assert.AreEqual('', TCorpusRatings.Addition(cSemicolonCsv, nil));
  Assert.AreEqual(TCorpusRatings.cHeader + #13#10, TCorpusRatings.Addition('', nil));
end;

procedure TCorpusRatingsTests.CsvRoundTrip;
var
  mCsv: string;
  mRatings: TArray<TCorpusRating>;
begin
  mCsv := TCorpusRatings.Addition('', Ratings(cCsv));
  Assert.IsTrue(mCsv.StartsWith(TCorpusRatings.cHeader), mCsv);
  mRatings := Ratings(mCsv);
  Assert.AreEqual(NativeInt(3), NativeInt(Length(mRatings)));
  Assert.AreEqual('jvcl/run/a,b.pas', mRatings[1].FileName);
  Assert.AreEqual(8, mRatings[1].Line);
end;

procedure TCorpusRatingsTests.SampleSkipsRatedFindings;
var
  mSample: TArray<TCorpusRating>;
begin
  mSample := TCorpusRatings.Sample([CorpusFinding('jvcl', 'run/JvA.pas', 'unused-variable', 3),
    CorpusFinding('jvcl', 'run/JvC.pas', 'unused-variable', 5),
    CorpusFinding('jvcl', 'run/JvD.pas', 'unused-variable', 6),
    CorpusFinding('Indy', 'Lib/IdTCP.pas', 'empty-except', 12), CorpusFinding('Indy', 'Lib/IdX.pas', 'new-rule', 1)],
    [Rating('unused-variable', 'jvcl/run/JvA.pas', 3, 'richtig'),
    Rating('empty-except', 'Indy/Lib/IdTCP.pas', 12, 'offen')], 2, '2026-12-18');
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mSample)), 'je eine neue Stelle für unused-variable und new-rule');
  Assert.AreEqual('unused-variable', mSample[0].RuleId);
  Assert.AreEqual('jvcl/run/JvC.pas', mSample[0].FileName);
  Assert.AreEqual(TCorpusRatings.cOpen, mSample[0].Verdict);
  Assert.AreEqual('2026-12-18', mSample[0].Date);
  Assert.AreEqual('new-rule', mSample[1].RuleId);
  Assert.AreEqual('Indy/Lib/IdX.pas', mSample[1].FileName);
end;

procedure TCorpusRatingsTests.SampleSpreadsOverFindings;
var
  mFindings: TArray<TCorpusFinding>;
  mIndex: Integer;
  mSample: TArray<TCorpusRating>;
begin
  mFindings := nil;
  for mIndex := 1 to 10 do
  begin
    mFindings := mFindings + [CorpusFinding('p', Format('f%.2d.pas', [mIndex]), 'r', 1)];
  end;
  mSample := TCorpusRatings.Sample(mFindings, nil, 2, '2026-12-18');
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mSample)));
  Assert.AreEqual('p/f01.pas', mSample[0].FileName);
  Assert.AreEqual('p/f06.pas', mSample[1].FileName);
end;

procedure TCorpusRatingsTests.SampleTakesALineOnce;
var
  mSample: TArray<TCorpusRating>;
begin
  mSample := TCorpusRatings.Sample([CorpusFinding('p', 'C.pas', 'unused-local', 9),
    CorpusFinding('p', 'C.pas', 'unused-local', 9), CorpusFinding('p', 'C.pas', 'Unused-Local', 9),
    CorpusFinding('p', 'C.pas', 'empty-except', 9), CorpusFinding('p', 'C.pas', 'unused-local', 20)], nil, 5,
    '2026-12-18');
  Assert.AreEqual(3, Integer(Length(mSample)));
  Assert.AreEqual(9, mSample[0].Line);
  Assert.AreEqual(20, mSample[1].Line);
  Assert.AreEqual('empty-except', mSample[2].RuleId);
end;

procedure TCorpusRatingsTests.SampleOfFrequentRuleStaysFast;
const
  cFindings = 40000;
var
  mFindings: TArray<TCorpusFinding>;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  SetLength(mFindings, cFindings);
  for mIndex := 0 to cFindings - 1 do
  begin
    mFindings[mIndex] := CorpusFinding('p', 'C.pas', 'unused-local', mIndex + 1);
  end;
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(5, Integer(Length(TCorpusRatings.Sample(mFindings, nil, 5, '2026-12-18'))));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

procedure TCorpusRatingsTests.RatesCountVerdicts;
var
  mRates: TArray<TCorpusRuleRate>;
begin
  mRates := TCorpusRatings.Rates(Ratings(cCsv) + [Rating('unused-variable', 'x', 1, 'falsch')]);
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mRates)));
  Assert.AreEqual('empty-except', mRates[0].RuleId, 'nach Regel sortiert');
  Assert.AreEqual(1, mRates[0].Open);
  Assert.AreEqual(0, mRates[0].Rated);
  Assert.AreEqual(Double(0), mRates[0].FalseAlarmRate, 0.0001);
  Assert.AreEqual(1, mRates[1].Correct);
  Assert.AreEqual(2, mRates[1].Wrong);
  Assert.AreEqual(3, mRates[1].Rated);
  Assert.AreEqual(Double(2 / 3), mRates[1].FalseAlarmRate, 0.0001);
end;

procedure TCorpusRatingsTests.PeaksPerProject;
var
  mPeaks: TArray<TCorpusPeak>;
begin
  mPeaks := TCorpusRatings.Peaks([Rating('a', 'jvcl/x.pas', 1, 'falsch'), Rating('a', 'mORMot/y.pas', 1, 'falsch'),
    Rating('b', 'mORMot/z.pas', 2, 'falsch'), Rating('b', 'Indy/z.pas', 2, 'richtig')]);
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mPeaks)));
  Assert.AreEqual('mORMot', mPeaks[0].Project);
  Assert.AreEqual(2, mPeaks[0].Wrong);
  Assert.AreEqual('jvcl', mPeaks[1].Project);
end;

initialization
  TDUnitX.RegisterTestFixture(TCorpusRatingsTests);

end.
