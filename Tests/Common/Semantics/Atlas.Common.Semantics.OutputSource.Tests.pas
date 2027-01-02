unit Atlas.Common.Semantics.OutputSource.Tests;

// Tests für „Ausgabe zur Stelle“ (#2613): Muster sammeln (Format, CreateFmt, resourcestring, Texttabelle,
// Verkettung), Abgleich mit eingesetzten Werten, Rangfolge und Tempo; Ausgabestellen für das Ereignisprotokoll
// (#4002): nur Argumente von Ausgabe-Routinen, gleicher Text vor Muster, Aufruf und Routine.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Semantics.OutputSource;

type
  [TestFixture]
  TOutputSourceTests = class
  private
    FSources: TOutputSources;
    function Best(const ALine: string; out AMatch: TOutputMatch): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsResourceStringWithInteger;
    [Test]
    procedure NumbersWithSeparatorsOfBothLanguages;
    [Test]
    procedure IndexedPlaceholders;
    [Test]
    procedure TextTableLeadsToOtherLanguage;
    [Test]
    procedure ConcatenationGetsHoles;
    [Test]
    procedure ShortPatternsAreLeftOut;
    [Test]
    procedure LongerCoverageRanksFirst;
    [Test]
    procedure PrefixBeforeMessageIsAllowed;
    [Test]
    procedure IntegerHoleRejectsWords;
    [Test]
    procedure NoMatch;
    [Test]
    [Category('Benchmark')]
    procedure ManyUnitsStayFast;
    /// <summary>Lange flache Textliste: Der Aufruf um einen Eintrag kostet nicht den Weg über alle davor.</summary>
    [Test]
    [Category('Benchmark')]
    procedure LongTextListStaysFast;
    /// <summary>Viele Routinen mit Ausgaben: Die Routine einer Stelle kostet nicht den Weg über alle Symbole.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyRoutinesStayFast;
  end;

  [TestFixture]
  TOutputSiteTests = class
  private
    FSources: TOutputSources;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoggerFormatFindsExactlyItsCall;
    [Test]
    procedure EqualTextRanksBeforePattern;
    [Test]
    procedure SamePatternTwiceGivesBothSites;
    [Test]
    procedure TextOutsideOutputCallsIsNoSite;
    [Test]
    procedure LogPrefixBeforeTextIsAllowed;
    [Test]
    procedure CustomLoggerNeedsItsEntry;
  end;

  /// <summary>Tests des Dienstes, der die Muster je Datei des Index merkt.</summary>
  [TestFixture]
  TOutputSourceServiceTests = class
  public
    /// <summary>Eine Datei, die beim ersten Mal gesperrt ist, wird beim nächsten Abgleich gelesen.</summary>
    [Test]
    procedure RetriesFileAfterFailedRead;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Tests.Benchmark;

const
  /// <summary>Grenze für eine Datei; mit quadratischem Aufwand dauern beide Fälle ein Vielfaches davon.</summary>
  cFileBudgetMs = 1000;
  /// <summary>Wenige Läufe: Wer die Grenze verfehlt, braucht je Lauf mehrere Sekunden.</summary>
  cFileRuns = 3;
  cFile = 'C:\P\Meldungen.pas';
  cUnit =
    'unit Meldungen;'#10 +                                                       // 0
    'interface'#10 +                                                             // 1
    'resourcestring'#10 +                                                        // 2
    '  sZeit = ''Zeitgrenze von %d s erreicht, Lauf abgebrochen.'';'#10 +       // 3
    'const'#10 +                                                                 // 4
    '  cGroesse = ''Datei %s hat %n Bytes (%.2f MB).'';'#10 +                   // 5
    '  cTexts: array[TT] of TAtlasText = ('#10 +                                // 6
    '    (De: ''Kunde %s gespeichert.''; En: ''Customer %s saved.''),'#10 +     // 7
    '    (De: ''Kein Treffer''; En: ''No match''));'#10 +                       // 8
    'implementation'#10 +                                                        // 9
    'procedure P;'#10 +                                                          // 10
    'begin'#10 +                                                                 // 11
    '  raise Exception.CreateFmt(''Wert %1:s für %0:s ungültig'', [A, B]);'#10 + // 12
    '  Log(''Lauf '' + mName + '' beendet'');'#10 +                             // 13
    '  S := ''Fehler: '' + IntToStr(X) + '' in '' + Datei;'#10 +                // 14
    '  S := Format(''%s: %s'', [A, B]);'#10 +                                  // 15
    '  T := '' beendet'';'#10 +                                                 // 16
    '  // ''Zeitgrenze im Kommentar zählt nicht'''#10 +                         // 17
    'end;'#10 +                                                                  // 18
    'end.';

procedure TOutputSourceTests.Setup;
begin
  FSources := TOutputSources.Create;
  FSources.AddFile(cUnit, cFile);
end;

procedure TOutputSourceTests.TearDown;
begin
  FreeAndNil(FSources);
end;

function TOutputSourceTests.Best(const ALine: string; out AMatch: TOutputMatch): Boolean;
var
  mFound: TArray<TOutputMatch>;
begin
  mFound := FSources.Find(ALine);
  Result := Length(mFound) > 0;
  if Result then
  begin
    AMatch := mFound[0];
  end
  else
  begin
    AMatch := Default(TOutputMatch);
  end;
end;

procedure TOutputSourceTests.FindsResourceStringWithInteger;
var
  mMatch: TOutputMatch;
begin
  Assert.IsTrue(Best('Zeitgrenze von 600 s erreicht, Lauf abgebrochen.', mMatch));
  Assert.AreEqual(3, mMatch.Pattern.Position.Line);
  Assert.AreEqual(cFile, mMatch.Pattern.FileName);
  Assert.AreEqual('%d = 600', mMatch.ValuesText);
  Assert.AreEqual('Zeitgrenze von %d s erreicht, Lauf abgebrochen.', mMatch.Pattern.Text);
end;

procedure TOutputSourceTests.NumbersWithSeparatorsOfBothLanguages;
var
  mMatch: TOutputMatch;
begin
  Assert.IsTrue(Best('Datei a.txt hat 1.234.567 Bytes (1,18 MB).', mMatch));
  Assert.AreEqual(5, mMatch.Pattern.Position.Line);
  Assert.AreEqual('%s = a.txt, %n = 1.234.567, %.2f = 1,18', mMatch.ValuesText);
  Assert.IsTrue(Best('Datei b hat 1,234,567 Bytes (1.18 MB).', mMatch));
  Assert.AreEqual('%s = b, %n = 1,234,567, %.2f = 1.18', mMatch.ValuesText);
end;

procedure TOutputSourceTests.IndexedPlaceholders;
var
  mMatch: TOutputMatch;
begin
  Assert.IsTrue(Best('Wert 7 für Menge ungültig', mMatch));
  Assert.AreEqual(12, mMatch.Pattern.Position.Line);
  Assert.AreEqual('%1:s = 7, %0:s = Menge', mMatch.ValuesText);
end;

procedure TOutputSourceTests.TextTableLeadsToOtherLanguage;
var
  mMatch: TOutputMatch;
  mLine: Integer;
begin
  Assert.IsTrue(Best('Customer Meier saved.', mMatch));
  Assert.AreEqual(7, mMatch.Pattern.Position.Line);
  Assert.AreEqual('Kunde %s gespeichert.', mMatch.Pattern.Partner);
  mLine := mMatch.Pattern.Position.Line;
  Assert.IsTrue(Best('Kunde Meier gespeichert.', mMatch));
  Assert.AreEqual(mLine, mMatch.Pattern.Position.Line, 'deutsch und englisch auf derselben Zeile');
  Assert.AreEqual('Customer %s saved.', mMatch.Pattern.Partner);
end;

procedure TOutputSourceTests.ConcatenationGetsHoles;
var
  mMatch: TOutputMatch;
begin
  Assert.IsTrue(Best('Lauf Nacht beendet', mMatch));
  Assert.AreEqual(13, mMatch.Pattern.Position.Line);
  Assert.AreEqual('Lauf {…} beendet', mMatch.Pattern.Text);
  Assert.AreEqual('{…} = Nacht', mMatch.ValuesText);
  Assert.IsTrue(Best('Fehler: 42 in a.pas', mMatch));
  Assert.AreEqual(14, mMatch.Pattern.Position.Line);
  Assert.AreEqual('{…} = 42, {…} = a.pas', mMatch.ValuesText);
end;

procedure TOutputSourceTests.ShortPatternsAreLeftOut;
var
  mPattern: TOutputPattern;
begin
  for mPattern in TOutputPatterns.Collect(cUnit, cFile) do
  begin
    Assert.AreNotEqual('%s: %s', mPattern.Text);
    Assert.AreNotEqual(17, mPattern.Position.Line, 'Kommentar');
  end;
end;

procedure TOutputSourceTests.LongerCoverageRanksFirst;
var
  mFound: TArray<TOutputMatch>;
begin
  mFound := FSources.Find('Lauf Nacht beendet');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual(13, mFound[0].Pattern.Position.Line);
  Assert.AreEqual(16, mFound[1].Pattern.Position.Line);
end;

procedure TOutputSourceTests.PrefixBeforeMessageIsAllowed;
var
  mMatch: TOutputMatch;
begin
  Assert.IsTrue(Best('C:\a.pas(3): Zeitgrenze von 5 s erreicht, Lauf abgebrochen.', mMatch));
  Assert.AreEqual(3, mMatch.Pattern.Position.Line);
  Assert.AreEqual(14, mMatch.First);
end;

procedure TOutputSourceTests.IntegerHoleRejectsWords;
var
  mMatch: TOutputMatch;
begin
  Assert.IsFalse(TOutputPatterns.Match(TOutputPatterns.FromValue('Zeitgrenze von %d s erreicht'),
    'Zeitgrenze von vielen s erreicht', mMatch));
  Assert.IsTrue(TOutputPatterns.Match(TOutputPatterns.FromValue('Zeitgrenze von %d s erreicht'),
    'Zeitgrenze von -3 s erreicht', mMatch));
  Assert.IsTrue(TOutputPatterns.Match(TOutputPatterns.FromValue('Adresse $%x'), 'Adresse $0045A1B2', mMatch));
  Assert.AreEqual('0045A1B2', mMatch.Values[0].Value);
end;

procedure TOutputSourceTests.NoMatch;
begin
  Assert.AreEqual(0, Integer(Length(FSources.Find('Völlig anderer Text ohne Muster'))));
end;

procedure TOutputSourceTests.ManyUnitsStayFast;
const
  cUnits = 500;
  cPerUnit = 40;
  cLines = 50;
var
  mSources: TOutputSources;
  mWatch: TStopwatch;
  mUnit, mIndex: Integer;
  mText: string;
begin
  mSources := TOutputSources.Create;
  try
    mWatch := TStopwatch.StartNew;
    for mUnit := 1 to cUnits do
    begin
      mText := Format('unit U%d;'#10'implementation'#10'procedure P;'#10'begin'#10, [mUnit]);
      for mIndex := 1 to cPerUnit do
      begin
        mText := mText + Format('  S := Format(''Meldung %d aus Unit %d: Wert %%d von %%s ungültig'', [A, B]);'#10,
          [mIndex, mUnit]);
      end;
      mSources.AddFile(mText + 'end;'#10'end.', Format('C:\P\U%d.pas', [mUnit]));
    end;
    Assert.AreEqual(cUnits * cPerUnit, mSources.Count);
    for mIndex := 1 to cLines do
    begin
      Assert.AreEqual(1, Integer(Length(mSources.Find(Format('Meldung %d aus Unit %d: Wert 5 von x ungültig',
        [mIndex mod cPerUnit + 1, mIndex * 7 mod cUnits + 1])))));
    end;
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mSources.Free;
  end;
end;

procedure TOutputSourceTests.LongTextListStaysFast;
const
  cEntries = 8000;
var
  mText: TStringBuilder;
  mUnit: string;
  mIndex, mCount: Integer;
  mMeasured: TTestBenchmark;
begin
  mText := TStringBuilder.Create;
  try
    mText.Append(Format('unit Liste;'#10'interface'#10'const'#10'  cTexte: array[0..%d] of string = ('#10, [cEntries]));
    for mIndex := 1 to cEntries do
    begin
      mText.Append(Format('    ''Eintrag Nummer %d'','#10, [mIndex]));
    end;
    mText.Append('    ''Eintrag am Ende'');'#10'implementation'#10'end.');
    mUnit := mText.ToString;
  finally
    mText.Free;
  end;
  mCount := 0;
  mMeasured := TTestBenchmark.Measure(cFileBudgetMs, cFileRuns,
    procedure
    begin
      mCount := Length(TOutputPatterns.Collect(mUnit, 'C:\P\Liste.pas'));
    end);
  Assert.AreEqual(cEntries + 1, mCount);
  Assert.IsTrue(mMeasured.Within(cFileBudgetMs), mMeasured.Describe('Textliste', cFileBudgetMs));
end;

procedure TOutputSourceTests.ManyRoutinesStayFast;
const
  cRoutines = 4000;
var
  mText: TStringBuilder;
  mUnit: string;
  mIndex: Integer;
  mSymbols: TArray<TIndexSymbol>;
  mPatterns: TArray<TOutputPattern>;
  mMeasured: TTestBenchmark;
begin
  mText := TStringBuilder.Create;
  try
    mText.Append('unit Viele;'#10'interface'#10'implementation'#10);
    for mIndex := 1 to cRoutines do
    begin
      mText.Append(Format('procedure R%d;'#10'begin'#10'  Log(''Beginn der Arbeit'');'#10 +
        '  Log(''Ende der Arbeit'');'#10'end;'#10, [mIndex]));
    end;
    mText.Append('end.');
    mUnit := mText.ToString;
  finally
    mText.Free;
  end;
  mSymbols := TIndexExtractor.ExtractText(mUnit, 'C:\P\Viele.pas', nil).Symbols;
  mMeasured := TTestBenchmark.Measure(cFileBudgetMs, cFileRuns,
    procedure
    begin
      mPatterns := TOutputPatterns.Collect(mUnit, 'C:\P\Viele.pas', mSymbols);
    end);
  Assert.AreEqual(cRoutines * 2, Integer(Length(mPatterns)));
  Assert.AreEqual('R1', mPatterns[1].Routine);
  Assert.AreEqual(Format('R%d', [cRoutines]), mPatterns[High(mPatterns)].Routine);
  Assert.IsTrue(mMeasured.Within(cFileBudgetMs), mMeasured.Describe('Viele Routinen', cFileBudgetMs));
end;

const
  cDataFile = 'C:\P\Data.Connect.pas';
  cDataUnit =
    'unit Data.Connect;'#10 +                                                                           // 0
    'interface'#10 +                                                                                    // 1
    'implementation'#10 +                                                                               // 2
    'procedure TData.Connect;'#10 +                                                                     // 3
    'begin'#10 +                                                                                        // 4
    '  FLog.Warn(Format(''Verbindung zu %s getrennt, neuer Versuch in %d s'', [FServer, cRetry]));'#10 + // 5
    '  OutputDebugString(PChar(''Server bereit nach Start''));'#10 +                                    // 6
    '  Log(''Server bereit nach '' + mWas);'#10 +                                                       // 7
    '  S := ''Kein Ausgabetext, nur Zuweisung'';'#10 +                                                 // 8
    'end;'#10 +                                                                                         // 9
    'procedure Query;'#10 +                                                                             // 10
    'begin'#10 +                                                                                        // 11
    '  Log(Format(''Abfrage %s: %d Zeilen'', [mTable, mCount]));'#10 +                                 // 12
    '  Log(Format(''Abfrage %s: %d Zeilen'', [mOther, mCount]));'#10 +                                 // 13
    'end;'#10 +                                                                                         // 14
    'end.';

function RoutineSymbol(const AName, AContainer: string; AFirst, ALast: Integer): TIndexSymbol;
begin
  Result := Default(TIndexSymbol);
  Result.Name := AName;
  Result.Container := AContainer;
  Result.Kind := TIndexSymbolKind.Routine;
  Result.Range := TTextRange.Create(AFirst, 0, ALast, 4);
end;

procedure TOutputSiteTests.Setup;
begin
  FSources := TOutputSources.Create;
  FSources.AddFile(cDataUnit, cDataFile, [RoutineSymbol('Connect', 'TData', 3, 9),
    RoutineSymbol('Query', '', 10, 14)]);
end;

procedure TOutputSiteTests.TearDown;
begin
  FreeAndNil(FSources);
end;

procedure TOutputSiteTests.LoggerFormatFindsExactlyItsCall;
var
  mFound: TArray<TOutputMatch>;
begin
  mFound := FSources.FindSites('Verbindung zu FB getrennt, neuer Versuch in 5 s', ['TLogger.Warn']);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(5, mFound[0].Pattern.Position.Line);
  Assert.AreEqual('FLog.Warn', mFound[0].Pattern.Call);
  Assert.AreEqual('TData.Connect', mFound[0].Pattern.Routine);
  Assert.IsFalse(mFound[0].Exact);
  Assert.AreEqual('%s = FB, %d = 5', mFound[0].ValuesText);
end;

procedure TOutputSiteTests.EqualTextRanksBeforePattern;
var
  mFound: TArray<TOutputMatch>;
begin
  mFound := FSources.FindSites('  Server bereit nach Start ', ['Log']);
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual(6, mFound[0].Pattern.Position.Line);
  Assert.IsTrue(mFound[0].Exact);
  Assert.AreEqual('OutputDebugString', mFound[0].Pattern.Call);
  Assert.AreEqual(7, mFound[1].Pattern.Position.Line);
  Assert.IsFalse(mFound[1].Exact);
end;

procedure TOutputSiteTests.SamePatternTwiceGivesBothSites;
var
  mFound: TArray<TOutputMatch>;
begin
  mFound := FSources.FindSites('Abfrage KUNDEN: 1204 Zeilen', ['Log']);
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual(12, mFound[0].Pattern.Position.Line);
  Assert.AreEqual(13, mFound[1].Pattern.Position.Line);
  Assert.AreEqual('Query', mFound[1].Pattern.Routine);
end;

procedure TOutputSiteTests.TextOutsideOutputCallsIsNoSite;
begin
  Assert.AreEqual(1, Integer(Length(FSources.Find('Kein Ausgabetext, nur Zuweisung'))));
  Assert.AreEqual(0, Integer(Length(FSources.FindSites('Kein Ausgabetext, nur Zuweisung', ['Log']))));
end;

procedure TOutputSiteTests.LogPrefixBeforeTextIsAllowed;
var
  mFound: TArray<TOutputMatch>;
begin
  mFound := FSources.FindSites('2026-12-18 10:00:01.250 [INFO] Server bereit nach Start', nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(6, mFound[0].Pattern.Position.Line);
  Assert.IsFalse(mFound[0].Exact, 'mit Präfix nicht gleich');
end;

procedure TOutputSiteTests.CustomLoggerNeedsItsEntry;
begin
  Assert.AreEqual(0, Integer(Length(FSources.FindSites('Verbindung zu FB getrennt, neuer Versuch in 5 s', nil))));
end;

{ TOutputSourceServiceTests }

/// <summary>Liefert AText erst ab dem zweiten Aufruf; davor ist die Datei gesperrt.</summary>
function ReadLater(const AText: string): TDocumentReadText;
var
  mCalls: Integer;
begin
  mCalls := 0;
  Result :=
    function(const AFileName: string; out AResult: string): Boolean
    begin
      Inc(mCalls);
      Result := mCalls > 1;
      AResult := '';
      if Result then
      begin
        AResult := AText;
      end;
    end;
end;

procedure TOutputSourceServiceTests.RetriesFileAfterFailedRead;
const
  cText = 'unit Lauf;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  Log(''Lauf beendet'');'#10 +
    'end;'#10'end.';
var
  mIndex: ISymbolIndex;
  mService: TOutputSourceService;
  mUnits, mPatterns: Integer;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cText, 'Lauf.pas', nil));
  mService := TOutputSourceService.Create(mIndex, ReadLater(cText));
  try
    mService.Find(['Lauf beendet'], '', mUnits, mPatterns);
    Assert.AreEqual(0, mPatterns, 'gesperrt');
    mService.Find(['Lauf beendet'], '', mUnits, mPatterns);
    Assert.AreEqual(1, mPatterns, 'wieder lesbar');
  finally
    mService.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TOutputSourceTests);
  TDUnitX.RegisterTestFixture(TOutputSiteTests);
  TDUnitX.RegisterTestFixture(TOutputSourceServiceTests);

end.
