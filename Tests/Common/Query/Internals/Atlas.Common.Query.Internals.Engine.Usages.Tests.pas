unit Atlas.Common.Query.Internals.Engine.Usages.Tests;

// Tests der Menge usages (#3924): Verwendungsstellen eines Symbols mit Art, Muster, umgebender Routine und
// Beispiel; Deklarationen und Routinenköpfe zählen nicht; Beispiele höchstens acht Zeilen. Dazu group by über
// usages und bestehende Mengen und die Kurzform @examples; Felder tested und findings und die Wahl des Beispiels
// (getestet, ohne Befunde). TQueryUsageFormsTests: Deklaration oder Verwendung, Art und Grenzen der Anweisung in
// Parameterlisten, case-Anweisungen, anonymen Methoden, Record-Konstanten und geschachtelten Typen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TQueryUsagesTests = class
  public
    [Test]
    procedure FindsUsagesWithoutDeclarationsAndHeaders;
    [Test]
    procedure ClassifiesKinds;
    [Test]
    procedure NormalizesPatterns;
    [Test]
    procedure NamesSurroundingRoutine;
    [Test]
    procedure InheritExampleShowsOverrides;
    [Test]
    procedure ExampleHasAtMostEightLines;
    /// <summary>Die Suche in einer Unit hält deren Token nicht fest und findet auch anders geschriebene Namen.</summary>
    [Test]
    procedure SearchKeepsNoTokens;
    [Test]
    procedure QueryListsUsagesWithColumns;
    [Test]
    procedure QueryGroupsUsagesWithCountAndExample;
    [Test]
    procedure QueryGroupsExistingSets;
    [Test]
    procedure ExamplesShortFormMatchesLongForm;
    [Test]
    procedure QueryWithoutSymbolFails;
    [Test]
    procedure TestedMeansCallerInTestUnit;
    /// <summary>Wahrheitswerte stehen in der Sprache der Ausgabe.</summary>
    [Test]
    procedure FlagsSpeakTheLanguage;
    [Test]
    procedure FindingsCountsFindingsOnTheLine;
    [Test]
    procedure ExamplePrefersTestedWithoutFindings;
    [Test]
    procedure ExampleSearchesOnlyTestUnitsOfTheUnit;
    /// <summary>Das Feld tested sucht Aufrufer in allen Testunits des Umfangs und nur dort.</summary>
    [Test]
    procedure TestedSearchesAllTestUnits;
    /// <summary>Die Wahl der Beispiele prüft über alle Gruppen höchstens cExampleFiles Dateien.</summary>
    [Test]
    procedure ExamplesCheckOnlySomeFiles;
    /// <summary>Die Wahl der Beispiele sucht über alle Gruppen höchstens cExampleRoutines mal Aufrufer.</summary>
    [Test]
    procedure ExamplesSearchOnlySomeCallers;
    /// <summary>Beispiele sucht group by nur für die Gruppen im Ergebnis (limit).</summary>
    [Test]
    procedure ExamplesOnlyForShownGroups;
    /// <summary>Ein Abbruch bei der Wahl der Beispiele liefert den Fehler und keine Zeilen.</summary>
    [Test]
    procedure CancelWhileChoosingExamples;
  end;

  [TestFixture]
  TQueryUsageFormsTests = class
  public
    /// <summary>const, var und „array of“ in einer Parameterliste trennen keine Anweisung.</summary>
    [Test]
    procedure PatternKeepsParameterList;
    /// <summary>Nach protected, published, threadvar und dem Kopf eines Typs beginnt eine Deklaration.</summary>
    [Test]
    procedure PatternStartsAfterSectionWord;
    /// <summary>Der Kopf eines Interfaces bleibt ganz, obwohl interface auch einen Abschnitt beginnt.</summary>
    [Test]
    procedure PatternKeepsTypeHead;
    /// <summary>In einer anonymen Methode als Argument trennt „;“ wie in jedem Rumpf.</summary>
    [Test]
    procedure PatternInAnonymousMethodIsOneStatement;
    /// <summary>Argumente neben einer anonymen Methode zeigen den ganzen Aufruf.</summary>
    [Test]
    procedure PatternBesideAnonymousMethodIsTheCall;
    /// <summary>Marke und Zweig einer case-Anweisung sind eigene Stellen.</summary>
    [Test]
    procedure PatternOfCaseLabelAndBranch;
    /// <summary>Record-Konstanten bleiben ganz.</summary>
    [Test]
    procedure PatternKeepsRecordConstant;
    /// <summary>Marken nach einem Zweig mit Klammern, in Listen und Bereichen.</summary>
    [Test]
    procedure CaseLabelsAreUsages;
    /// <summary>Auch in einer sehr langen case-Anweisung.</summary>
    [Test]
    procedure CaseLabelsAreUsagesInLongCase;
    /// <summary>Str(X:0:2, S): X ist keine Deklaration.</summary>
    [Test]
    procedure WidthSpecifierIsUsage;
    /// <summary>Feldnamen einer Record-Konstanten verwenden das Feld, die Felder eines varianten Teils nicht.</summary>
    [Test]
    procedure RecordConstantFieldIsUsage;
    /// <summary>„A, B: T“ deklariert beide Namen.</summary>
    [Test]
    procedure NameListIsDeclaration;
    /// <summary>Nach „of object“ und „array[…] of“ folgt keine case-Marke.</summary>
    [Test]
    procedure DeclarationAfterOfIsNoLabel;
    /// <summary>Köpfe von class operator zählen nicht.</summary>
    [Test]
    procedure OperatorHeadIsNoUsage;
    /// <summary>Aufruf ohne Klammern über Namen, Index, Umwandlung, inherited und im Zweig von case.</summary>
    [Test]
    procedure KindOfStatementCall;
    /// <summary>Marken und Werte nach „:“ sind kein Typbezug.</summary>
    [Test]
    procedure KindOfLabelsAndValues;
    /// <summary>class abstract(…), class sealed(…) und Typargumente in der Vorfahrenliste.</summary>
    [Test]
    procedure KindOfAncestors;
    /// <summary>„&lt;“ als Vergleich und als Anfang von Typargumenten.</summary>
    [Test]
    procedure KindOfTypeArgumentsAndComparisons;
    /// <summary>Methoden mit override nach einem geschachtelten Typ, ohne die des geschachtelten.</summary>
    [Test]
    procedure OverridesAfterNestedType;
    /// <summary>Methoden mit override nach „array of record … end“ und nach „of object“ (#4354).</summary>
    [Test]
    procedure OverridesAfterArrayOfRecord;
    /// <summary>Zwei Fassungen eines Klassenkopfs und zwei begin unter {$IFDEF} mit nur einem end.</summary>
    [Test]
    procedure ConditionalVersionsKeepBoundaries;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Engine,
  Atlas.Common.Query.Internals.Engine.Grouping,
  Atlas.Common.Query.Internals.Engine.Units,
  Atlas.Common.Query.Internals.Engine.Usages;

const
  cBasis =
    'unit Basis;' + sLineBreak +
    'interface' + sLineBreak +
    'type' + sLineBreak +
    '  TBasis = class' + sLineBreak +
    '  public' + sLineBreak +
    '    procedure Speichern; virtual;' + sLineBreak +
    '    class procedure Melde(const AText: string; ACode: Integer);' + sLineBreak +
    '  end;' + sLineBreak +
    'implementation' + sLineBreak +
    'procedure TBasis.Speichern;' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'class procedure TBasis.Melde(const AText: string; ACode: Integer);' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'end.';

  cDemo =
    'unit Demo.Use;' + sLineBreak +                      // 1
    'interface' + sLineBreak +                           // 2
    'uses Basis;' + sLineBreak +                         // 3
    'type' + sLineBreak +                                // 4
    '  TFenster = class(TBasis)' + sLineBreak +          // 5
    '  protected' + sLineBreak +                         // 6
    '    procedure Speichern; override;' + sLineBreak +  // 7
    '    procedure Zeigen; virtual;' + sLineBreak +      // 8
    '  end;' + sLineBreak +                              // 9
    '  TZweites = class(TBasis);' + sLineBreak +         // 10
    'procedure Arbeite(ABasis: TBasis);' + sLineBreak +  // 11
    'implementation' + sLineBreak +                      // 12
    'procedure TFenster.Speichern;' + sLineBreak +       // 13
    'begin' + sLineBreak +                               // 14
    'end;' + sLineBreak +                                // 15
    'procedure TFenster.Zeigen;' + sLineBreak +          // 16
    'begin' + sLineBreak +                               // 17
    'end;' + sLineBreak +                                // 18
    'procedure Arbeite(ABasis: TBasis);' + sLineBreak +  // 19
    'var' + sLineBreak +                                 // 20
    '  mBasis: TBasis;' + sLineBreak +                   // 21
    'begin' + sLineBreak +                               // 22
    '  mBasis := TBasis.Create;' + sLineBreak +          // 23
    '  TBasis.Melde(''Hallo'', 42);' + sLineBreak +      // 24
    '  if ABasis is TBasis then' + sLineBreak +          // 25
    '    Arbeite(mBasis);' + sLineBreak +                // 26
    'end;' + sLineBreak +                                // 27
    'end.';                                              // 28

function ReadDemoText(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, 'C:\P\Basis.pas') then
  begin
    AText := cBasis;
  end
  else if SameText(AFileName, 'C:\P\Demo.Use.pas') then
  begin
    AText := cDemo;
  end
  else
  begin
    AText := '';
    Result := False;
  end;
end;

function DemoSource: TQuerySource;
begin
  Result := Default(TQuerySource);
  Result.Index := TSymbolIndex.Create;
  Result.Root := 'C:\P';
  Result.Index.AddUnit(TIndexExtractor.ExtractText(cBasis, 'C:\P\Basis.pas', nil));
  Result.Index.AddUnit(TIndexExtractor.ExtractText(cDemo, 'C:\P\Demo.Use.pas', nil));
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := ReadDemoText(AFileName, AText);
    end;
end;

/// <summary>Stellen von AName im Text AText (Code ohne Kommentare, Symbole aus dem Extractor).</summary>
function UsagesIn(const AText, AName: string): TArray<TQueryUsage>;
var
  mUnit: TQueryUnit;
  mSource: TQuerySource;
begin
  mUnit := TQueryUnit.Create(TIndexExtractor.ExtractText(AText, 'C:\P\X.pas', nil), 'X.pas');
  try
    mSource := Default(TQuerySource);
    mSource.ReadText :=
      function(const AFileName: string; out AFileText: string): Boolean
      begin
        AFileText := AText;
        Result := True;
      end;
    mUnit.LoadTokens(mSource);
    Result := TQueryUsages.Find(AName, mUnit.Tokens, mUnit.Data.Symbols);
  finally
    mUnit.Free;
  end;
end;

/// <summary>Zeilen (ab 1) und Arten der Stellen: "5 inherit,10 inherit,…".</summary>
function Summary(const AUsages: TArray<TQueryUsage>): string;
var
  mUsage: TQueryUsage;
begin
  Result := '';
  for mUsage in AUsages do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + Format('%d %s', [mUsage.Range.StartPos.Line + 1, mUsage.KindName]);
  end;
end;

const
  cDemoTests =
    'unit Demo.Tests;' + sLineBreak +
    'interface' + sLineBreak +
    'uses DUnitX.TestFramework, Demo.Use;' + sLineBreak +
    'implementation' + sLineBreak +
    'end.';

/// <summary>DemoSource mit der Testunit Demo.Tests im Index; einziger Aufrufer: Arbeite aus der Unit ACaller.
/// </summary>
function TestedSource(const ACaller: string): TQuerySource;
begin
  Result := DemoSource;
  Result.Index.AddUnit(TIndexExtractor.ExtractText(cDemoTests, 'C:\P\Demo.Tests.pas', nil));
  Result.Calls :=
    function(const ALocation: TSymbolLocation; AIncoming: Boolean; const AFiles: TArray<string>): TArray<TQueryCall>
    var
      mCall: TQueryCall;
    begin
      Result := nil;
      if AIncoming and SameText(ALocation.Symbol.Name, 'Arbeite') then
      begin
        mCall := Default(TQueryCall);
        mCall.Name := 'Teste';
        mCall.UnitName := ACaller;
        Result := [mCall];
      end;
    end;
end;

/// <summary>ASource, deren Aufrufersuche in ASearched mitschreibt, in welchen Dateien sie sucht („*“ = alle).</summary>
function Recording(const ASource: TQuerySource; ASearched: TStrings): TQuerySource;
var
  mCalls: TQueryCallsFunc;
begin
  Result := ASource;
  mCalls := ASource.Calls;
  Result.Calls :=
    function(const ALocation: TSymbolLocation; AIncoming: Boolean; const AFiles: TArray<string>): TArray<TQueryCall>
    var
      mFiles: string;
    begin
      mFiles := string.Join(',', AFiles);
      if AFiles = nil then
      begin
        mFiles := '*';
      end;
      ASearched.Add(mFiles);
      Result := mCalls(ALocation, AIncoming, AFiles);
    end;
end;

/// <summary>Befunde (Zeilen ab 0) je Datei für TQuerySource.Findings.</summary>
function FindingLines(const ALines: TArray<Integer>): TQueryFindingsFunc;
begin
  Result :=
    function(const AFileName: string): TArray<Integer>
    begin
      Result := nil;
      if SameText(AFileName, 'C:\P\Demo.Use.pas') then
      begin
        Result := ALines;
      end;
    end;
end;

function Query(const AText: string): TQueryResult;
begin
  Result := TCodeQueryEngine.Run(DemoSource, TQueryRequest.Create(AText, 0), nil);
end;

function Cell(const AResult: TQueryResult; ARow: Integer; const AColumn: string): string;
begin
  Result := TQueryResult.CellText(AResult.Rows[ARow], AResult.ColumnOf(AColumn));
end;

/// <summary>ACount Units, jede verwendet TBasis in einer Routine und hat eine eigene Testunit; Befundprüfungen und
/// Aufrufersuchen schreibt AAsked als „prüfen“ und „suchen“ mit.</summary>
function ManyUnits(ACount: Integer; AAsked: TStrings): TQuerySource;
const
  cUnit = 'unit U%0:d;'#10'interface'#10'uses Basis;'#10'procedure Lauf%0:d(ABasis: TBasis);'#10'implementation'#10 +
    'procedure Lauf%0:d(ABasis: TBasis);'#10'begin'#10'end;'#10'end.';
  cTest = 'unit U%0:d.Tests;'#10'interface'#10'uses DUnitX.TestFramework, U%0:d;'#10'implementation'#10'end.';
var
  mIndex: Integer;
begin
  Result := DemoSource;
  for mIndex := 1 to ACount do
  begin
    Result.Index.AddUnit(TIndexExtractor.ExtractText(Format(cUnit, [mIndex]), Format('C:\P\U%d.pas', [mIndex]), nil));
    Result.Index.AddUnit(TIndexExtractor.ExtractText(Format(cTest, [mIndex]),
      Format('C:\P\U%d.Tests.pas', [mIndex]), nil));
  end;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mNumber: Integer;
    begin
      Result := ReadDemoText(AFileName, AText);
      if not Result and TryStrToInt(AFileName.Replace('C:\P\U', '').Replace('.pas', ''), mNumber) then
      begin
        AText := Format(cUnit, [mNumber]);
        Result := True;
      end;
    end;
  Result.Findings :=
    function(const AFileName: string): TArray<Integer>
    begin
      AAsked.Add('prüfen');
      Result := nil;
    end;
  Result.Calls :=
    function(const ALocation: TSymbolLocation; AIncoming: Boolean; const AFiles: TArray<string>): TArray<TQueryCall>
    begin
      AAsked.Add('suchen');
      Result := nil;
    end;
end;

/// <summary>Wie oft AText in AList steht.</summary>
function CountOf(AList: TStrings; const AText: string): Integer;
var
  mLine: string;
begin
  Result := 0;
  for mLine in AList do
  begin
    Inc(Result, Ord(mLine = AText));
  end;
end;

{ TQueryUsagesTests }

procedure TQueryUsagesTests.FindsUsagesWithoutDeclarationsAndHeaders;
begin
  Assert.AreEqual(8, Integer(Length(UsagesIn(cDemo, 'TBasis'))));
  // Deklaration (Zeile 5) und die Köpfe der Rümpfe (13, 16) sind keine Verwendungen.
  Assert.AreEqual('', Summary(UsagesIn(cDemo, 'TFenster')));
  Assert.AreEqual('', Summary(UsagesIn(cBasis, 'TBasis')));
  // Deklaration im interface und Rumpf zählen nicht, der Aufruf schon; Groß-/Kleinschreibung egal.
  Assert.AreEqual('26 call', Summary(UsagesIn(cDemo, 'arbeite')));
  // Die Deklaration der lokalen Variablen (Name vor ":") zählt nicht.
  Assert.AreEqual('23 assign,26 read', Summary(UsagesIn(cDemo, 'mBasis')));
end;

procedure TQueryUsagesTests.ClassifiesKinds;
begin
  Assert.AreEqual('5 inherit,10 inherit,11 type,19 type,21 type,23 member,24 member,25 type',
    Summary(UsagesIn(cDemo, 'TBasis')));
  // Anweisung ohne Klammern ist ein Aufruf, rechts der Zuweisung ein Lesen.
  Assert.AreEqual('3 call,4 read', Summary(UsagesIn('program P;' + sLineBreak + 'begin' + sLineBreak + '  Tu;' +
    sLineBreak + '  X := Tu;' + sLineBreak + 'end.', 'Tu')));
end;

procedure TQueryUsagesTests.NormalizesPatterns;
var
  mUsages: TArray<TQueryUsage>;
begin
  mUsages := UsagesIn(cDemo, 'TBasis');
  Assert.AreEqual('_ = class(TBasis) override Speichern', mUsages[0].Pattern);
  Assert.AreEqual('_ = class(TBasis)', mUsages[1].Pattern);
  Assert.AreEqual('procedure _(_: TBasis);', mUsages[2].Pattern);
  Assert.AreEqual('_: TBasis;', mUsages[4].Pattern);
  Assert.AreEqual('_ := TBasis.Create;', mUsages[5].Pattern);
  Assert.AreEqual('TBasis.Melde(''_'', 0);', mUsages[6].Pattern);
  Assert.AreEqual('if _ is TBasis then', mUsages[7].Pattern);
end;

procedure TQueryUsagesTests.NamesSurroundingRoutine;
var
  mUsages: TArray<TQueryUsage>;
begin
  mUsages := UsagesIn(cDemo, 'TBasis');
  Assert.AreEqual('', mUsages[0].Routine);
  Assert.AreEqual('', mUsages[2].Routine);
  Assert.AreEqual('Arbeite', mUsages[5].Routine);
  Assert.AreEqual('Arbeite', mUsages[7].Routine);
  Assert.AreEqual('TBasis.Speichern', UsagesIn(cBasis.Replace('procedure TBasis.Speichern;' + sLineBreak +
    'begin', 'procedure TBasis.Speichern;' + sLineBreak + 'begin' + sLineBreak + '  Melde('''', 0);', []),
    'Melde')[0].Routine);
end;

procedure TQueryUsagesTests.InheritExampleShowsOverrides;
var
  mUsages: TArray<TQueryUsage>;
begin
  mUsages := UsagesIn(cDemo, 'TBasis');
  Assert.AreEqual('TFenster = class(TBasis)' + sLineBreak + '  procedure Speichern; override;', mUsages[0].Example);
  Assert.AreEqual('TZweites = class(TBasis)', mUsages[1].Example);
  Assert.AreEqual('mBasis := TBasis.Create;', mUsages[5].Example);
  Assert.AreEqual('if ABasis is TBasis then', mUsages[7].Example);
end;

procedure TQueryUsagesTests.ExampleHasAtMostEightLines;
var
  mText: string;
  mLine: Integer;
  mUsages: TArray<TQueryUsage>;
begin
  mText := 'program P;' + sLineBreak + 'begin' + sLineBreak + '  Rechne(' + sLineBreak;
  for mLine := 1 to 12 do
  begin
    mText := mText + Format('    %d,', [mLine]) + sLineBreak;
  end;
  mText := mText + '    0);' + sLineBreak + 'end.';
  mUsages := UsagesIn(mText, 'Rechne');
  Assert.AreEqual(1, Integer(Length(mUsages)));
  Assert.AreEqual(TQueryUsages.cMaxExampleLines,
    Integer(Length(mUsages[0].Example.Split([sLineBreak]))), mUsages[0].Example);
  Assert.StartsWith('Rechne(' + sLineBreak + '  1,', mUsages[0].Example);
end;

procedure TQueryUsagesTests.SearchKeepsNoTokens;
const
  cText = 'program P;'#13#10'begin'#13#10'  LOS;'#13#10'  &Los;'#13#10'  // Fehlt'#13#10'end.';
var
  mUnit: TQueryUnit;
  mSource: TQuerySource;
begin
  mSource := Default(TQuerySource);
  mSource.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cText;
      Result := True;
    end;
  mUnit := TQueryUnit.Create(TIndexExtractor.ExtractText(cText, 'C:\P\P.dpr', nil), 'P.dpr');
  try
    Assert.AreEqual('3 call,4 call', Summary(mUnit.UsagesOf(mSource, 'Los')));
    Assert.AreEqual(0, Integer(Length(mUnit.Tokens)));
    Assert.IsFalse(mUnit.HasTokens, 'die nächste Anfrage liest neu');
    // Nur im Kommentar bzw. gar nicht.
    Assert.AreEqual('', Summary(mUnit.UsagesOf(mSource, 'Fehlt')));
    Assert.AreEqual('', Summary(mUnit.UsagesOf(mSource, 'GibtEsNicht')));
    Assert.IsFalse(mUnit.HasTokens);
  finally
    mUnit.Free;
  end;
end;

procedure TQueryUsagesTests.QueryListsUsagesWithColumns;
var
  mResult: TQueryResult;
begin
  mResult := Query('usages where symbol = TBasis');
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual('usages', mResult.Entity);
  Assert.AreEqual('name,unit,line,symbol,kind,routine,pattern', string.Join(',', mResult.Columns));
  Assert.AreEqual(8, mResult.Total);
  Assert.AreEqual('Demo.Use', Cell(mResult, 0, 'unit'));
  Assert.AreEqual('5', Cell(mResult, 0, 'line'));
  Assert.AreEqual('inherit', Cell(mResult, 0, 'kind'));
  Assert.AreEqual('TBasis', mResult.Rows[0].Name);
  Assert.AreEqual(4, mResult.Rows[0].Range.StartPos.Line);
  Assert.AreEqual('Demo.Use.pas', mResult.Rows[0].Path);
  // Zeilen 19 (Kopf des Rumpfs), 21 und 25; Zeile 11 steht im interface außerhalb einer Routine.
  mResult := Query('usages where symbol = ''TBasis'' and kind = ''type'' and routine = Arbeite');
  Assert.AreEqual(3, mResult.Total, mResult.Error);
end;

procedure TQueryUsagesTests.QueryGroupsUsagesWithCountAndExample;
var
  mResult: TQueryResult;
begin
  mResult := Query('usages where symbol = TBasis group by kind');
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual('kind,count,example', string.Join(',', mResult.Columns));
  Assert.AreEqual(3, mResult.Total);
  Assert.AreEqual('type', Cell(mResult, 0, 'kind'));
  Assert.AreEqual('4', Cell(mResult, 0, 'count'));
  Assert.AreEqual('procedure Arbeite(ABasis: TBasis);', Cell(mResult, 0, 'example'));
  Assert.AreEqual(10, mResult.Rows[0].Range.StartPos.Line);
  Assert.AreEqual('inherit', Cell(mResult, 1, 'kind'));
  Assert.AreEqual('member', Cell(mResult, 2, 'kind'));
  mResult := Query('usages where symbol = TBasis group by kind order by kind limit 1');
  Assert.AreEqual('inherit', Cell(mResult, 0, 'kind'));
  Assert.AreEqual(3, mResult.Total);
end;

procedure TQueryUsagesTests.QueryGroupsExistingSets;
var
  mResult: TQueryResult;
begin
  mResult := Query('methods group by unit');
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual('unit,count,example', string.Join(',', mResult.Columns));
  Assert.AreEqual(2, mResult.Total);
  Assert.AreEqual('Basis', Cell(mResult, 0, 'unit'));
  Assert.AreEqual('2', Cell(mResult, 0, 'count'));
  Assert.AreEqual('TBasis.Speichern', Cell(mResult, 0, 'example'));
  Assert.AreEqual('Demo.Use', Cell(mResult, 1, 'unit'));
end;

procedure TQueryUsagesTests.ExamplesShortFormMatchesLongForm;
var
  mShort, mLong: TQueryResult;
begin
  mShort := Query('@examples TBasis');
  mLong := Query('usages where symbol = TBasis group by pattern order by count desc limit 5');
  Assert.IsFalse(mShort.Failed, mShort.Error);
  Assert.AreEqual('pattern,count,example', string.Join(',', mShort.Columns));
  Assert.AreEqual(mLong.Total, mShort.Total);
  Assert.AreEqual(Cell(mLong, 0, 'pattern'), Cell(mShort, 0, 'pattern'));
  Assert.AreEqual('@examples TBasis', mShort.Query);
end;

procedure TQueryUsagesTests.QueryWithoutSymbolFails;
var
  mResult: TQueryResult;
begin
  mResult := Query('usages');
  Assert.IsTrue(mResult.Failed);
  Assert.Contains(mResult.Error, 'symbol');
  mResult := Query('usages where symbol = TGibtEsNicht');
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual(0, mResult.Total);
end;

procedure TQueryUsagesTests.TestedMeansCallerInTestUnit;
var
  mResult: TQueryResult;
begin
  // Arbeite (Zeilen 19, 21, 23, 24, 25) hat einen Aufrufer in der Testunit Demo.Tests.
  mResult := TCodeQueryEngine.Run(TestedSource('Demo.Tests'), TQueryRequest.Create(
    'usages where symbol = TBasis and tested = true', 0), nil);
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual(5, mResult.Total);
  Assert.AreEqual('ja', Cell(mResult, 0, 'tested'));
  // Außerhalb einer Routine und in Routinen ohne Aufrufer aus Tests: nein.
  mResult := TCodeQueryEngine.Run(TestedSource('Demo.Tests'), TQueryRequest.Create(
    'usages where symbol = TBasis and tested = false', 0), nil);
  Assert.AreEqual(3, mResult.Total);
  mResult := TCodeQueryEngine.Run(TestedSource('Demo.Tests'), TQueryRequest.Create(
    'usages where symbol = Melde and tested = true', 0), nil);
  Assert.AreEqual(1, mResult.Total);
  // Aufrufer nur aus einer Unit ohne Testframework: nicht getestet.
  mResult := TCodeQueryEngine.Run(TestedSource('Demo.Use'), TQueryRequest.Create(
    'usages where symbol = TBasis and tested = true', 0), nil);
  Assert.AreEqual(0, mResult.Total);
  // Ohne Aufrufhierarchie hat das Feld keinen Wert.
  mResult := Query('usages where symbol = TBasis and kind = member order by tested');
  Assert.AreEqual('', Cell(mResult, 0, 'tested'));
end;

procedure TQueryUsagesTests.FlagsSpeakTheLanguage;
const
  cQuery = 'usages where symbol = TBasis and kind = type order by tested';
var
  mLanguage: TTextLanguage;
  mResult: TQueryResult;
begin
  mLanguage := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.English);
    mResult := TCodeQueryEngine.Run(TestedSource('Demo.Tests'), TQueryRequest.Create(cQuery, 0), nil);
    Assert.AreEqual('no', Cell(mResult, 0, 'tested'));
    Assert.AreEqual('yes', Cell(mResult, High(mResult.Rows), 'tested'));
    mResult := Query('methods where virtual = true');
    Assert.AreEqual('yes', Cell(mResult, 0, 'virtual'));
    TAtlasLocale.Use(TTextLanguage.German);
    mResult := TCodeQueryEngine.Run(TestedSource('Demo.Tests'), TQueryRequest.Create(cQuery, 0), nil);
    Assert.AreEqual('nein', Cell(mResult, 0, 'tested'));
    Assert.AreEqual('ja', Cell(mResult, High(mResult.Rows), 'tested'));
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TQueryUsagesTests.FindingsCountsFindingsOnTheLine;
var
  mSource: TQuerySource;
  mResult: TQueryResult;
begin
  mSource := DemoSource;
  // Zwei Befunde in Zeile 23, einer in Zeile 3 (ohne Verwendung).
  mSource.Findings := FindingLines([22, 2, 22]);
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('usages where symbol = TBasis and findings > 0', 0),
    nil);
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual(1, mResult.Total);
  Assert.AreEqual('23', Cell(mResult, 0, 'line'));
  Assert.AreEqual('2', Cell(mResult, 0, 'findings'));
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('usages where symbol = TBasis and findings = 0', 0),
    nil);
  Assert.AreEqual(7, mResult.Total);
  // Ohne Befundquelle hat das Feld keinen Wert.
  mResult := Query('usages where symbol = TBasis and kind = member order by findings');
  Assert.AreEqual('', Cell(mResult, 0, 'findings'));
end;

procedure TQueryUsagesTests.ExamplePrefersTestedWithoutFindings;
var
  mSource: TQuerySource;
  mResult: TQueryResult;
begin
  // Gruppe type: Zeile 11 (außerhalb einer Routine), 19, 21, 25 (in Arbeite, getestet).
  mSource := TestedSource('Demo.Tests');
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create(
    'usages where symbol = TBasis and kind = type group by kind', 0), nil);
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual('4', Cell(mResult, 0, 'count'));
  Assert.AreEqual(18, mResult.Rows[0].Range.StartPos.Line);
  // Ein Befund in Zeile 19: das nächste getestete Beispiel ohne Befund.
  mSource.Findings := FindingLines([18]);
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create(
    'usages where symbol = TBasis and kind = type group by kind', 0), nil);
  Assert.AreEqual(20, mResult.Rows[0].Range.StartPos.Line);
  Assert.AreEqual('mBasis: TBasis;', Cell(mResult, 0, 'example'));
  // Ohne Aufrufhierarchie und Befunde bleibt es bei der ersten Stelle.
  mResult := Query('usages where symbol = TBasis and kind = type group by kind');
  Assert.AreEqual(10, mResult.Rows[0].Range.StartPos.Line);
end;

procedure TQueryUsagesTests.ExampleSearchesOnlyTestUnitsOfTheUnit;
const
  cQuery = 'usages where symbol = TBasis and kind = type group by kind';
var
  mSearched: TStringList;
  mSource: TQuerySource;
begin
  mSearched := TStringList.Create;
  try
    // Eine Suche im ganzen Umfang je Beispiel dauert in großen Projekten Sekunden (#3924).
    TCodeQueryEngine.Run(Recording(TestedSource('Demo.Tests'), mSearched), TQueryRequest.Create(cQuery, 0), nil);
    Assert.AreEqual('C:\P\Demo.Tests.pas', mSearched.CommaText);
    // Bindet keine Testunit die Unit ein, gibt es nichts zu suchen.
    mSearched.Clear;
    mSource := DemoSource;
    mSource.Calls := TestedSource('Demo.Tests').Calls;
    TCodeQueryEngine.Run(Recording(mSource, mSearched), TQueryRequest.Create(cQuery, 0), nil);
    Assert.AreEqual(0, mSearched.Count);
  finally
    mSearched.Free;
  end;
end;

procedure TQueryUsagesTests.TestedSearchesAllTestUnits;
const
  cQuery = 'usages where symbol = TBasis and tested = true';
  // Ruft Demo.Use nicht direkt, etwa über ein Interface.
  cFarTests = 'unit Fern.Tests;'#10'interface'#10'uses DUnitX.TestFramework;'#10'implementation'#10'end.';
var
  mSearched: TStringList;
  mSource: TQuerySource;
  mResult: TQueryResult;
begin
  mSearched := TStringList.Create;
  try
    mSource := TestedSource('Demo.Tests');
    mSource.Index.AddUnit(TIndexExtractor.ExtractText(cFarTests, 'C:\P\Fern.Tests.pas', nil));
    mResult := TCodeQueryEngine.Run(Recording(mSource, mSearched), TQueryRequest.Create(cQuery, 0), nil);
    Assert.AreEqual(5, mResult.Total);
    // Die Reihenfolge der Units gibt der Index vor.
    mSearched.CommaText := mSearched[0];
    mSearched.Sort;
    Assert.AreEqual('C:\P\Demo.Tests.pas,C:\P\Fern.Tests.pas', mSearched.CommaText);
    // Ohne Testunit gibt es nichts zu suchen; eine leere Dateiliste hieße „überall“.
    mSearched.Clear;
    mSource := DemoSource;
    mSource.Calls := TestedSource('Demo.Tests').Calls;
    mResult := TCodeQueryEngine.Run(Recording(mSource, mSearched), TQueryRequest.Create(cQuery, 0), nil);
    Assert.IsFalse(mResult.Failed, mResult.Error);
    Assert.AreEqual(0, mResult.Total);
    Assert.AreEqual(0, mSearched.Count);
  finally
    mSearched.Free;
  end;
end;

const
  cPerUnit = 'usages where symbol = TBasis and unit like ''U*'' group by unit';

procedure TQueryUsagesTests.ExamplesCheckOnlySomeFiles;
var
  mAsked: TStringList;
  mResult: TQueryResult;
begin
  mAsked := TStringList.Create;
  try
    mResult := TCodeQueryEngine.Run(ManyUnits(TQueryGroups.cExampleFiles + 5, mAsked),
      TQueryRequest.Create(cPerUnit, 0), nil);
    Assert.IsFalse(mResult.Failed, mResult.Error);
    Assert.AreEqual(Integer(TQueryGroups.cExampleFiles + 5), Integer(Length(mResult.Rows)));
    Assert.AreEqual(Integer(TQueryGroups.cExampleFiles), CountOf(mAsked, 'prüfen'));
    // Auch die Gruppen dahinter haben ein Beispiel: ihre erste Stelle.
    Assert.AreEqual(3, mResult.Rows[High(mResult.Rows)].Range.StartPos.Line);
  finally
    mAsked.Free;
  end;
end;

procedure TQueryUsagesTests.ExamplesSearchOnlySomeCallers;
var
  mAsked: TStringList;
begin
  mAsked := TStringList.Create;
  try
    TCodeQueryEngine.Run(ManyUnits(TQueryGroups.cExampleRoutines + 5, mAsked), TQueryRequest.Create(cPerUnit, 0), nil);
    Assert.AreEqual(Integer(TQueryGroups.cExampleRoutines), CountOf(mAsked, 'suchen'));
  finally
    mAsked.Free;
  end;
end;

procedure TQueryUsagesTests.ExamplesOnlyForShownGroups;
var
  mAsked: TStringList;
  mResult: TQueryResult;
begin
  mAsked := TStringList.Create;
  try
    mResult := TCodeQueryEngine.Run(ManyUnits(6, mAsked), TQueryRequest.Create(cPerUnit + ' limit 2', 0), nil);
    Assert.AreEqual(2, Integer(Length(mResult.Rows)));
    Assert.AreEqual(6, mResult.Total);
    Assert.AreEqual(2, CountOf(mAsked, 'prüfen'));
  finally
    mAsked.Free;
  end;
end;

procedure TQueryUsagesTests.CancelWhileChoosingExamples;
var
  mAsked: TStringList;
  mSource: TQuerySource;
  mResult: TQueryResult;
begin
  mAsked := TStringList.Create;
  try
    mSource := ManyUnits(6, mAsked);
    mSource.Cancelled :=
      function: Boolean
      begin
        Result := CountOf(mAsked, 'prüfen') > 0;
      end;
    mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create(cPerUnit, 0), nil);
    Assert.IsTrue(mResult.Failed);
    Assert.AreEqual(0, Integer(Length(mResult.Rows)));
    Assert.AreEqual(1, CountOf(mAsked, 'prüfen'));
  finally
    mAsked.Free;
  end;
end;

/// <summary>Muster der Stellen, jedes mit „|“ davor.</summary>
function Patterns(const AUsages: TArray<TQueryUsage>): string;
var
  mUsage: TQueryUsage;
begin
  Result := '';
  for mUsage in AUsages do
  begin
    Result := Result + '|' + mUsage.Pattern;
  end;
end;

/// <summary>Unit mit ALines im interface-Teil (ab Zeile 3).</summary>
function Declaring(const ALines: string): string;
begin
  Result := 'unit X;'#10'interface'#10 + ALines + #10'implementation'#10'end.'#10;
end;

/// <summary>Programm mit ALines im Rumpf (ab Zeile 3).</summary>
function InBody(const ALines: string): string;
begin
  Result := 'program P;'#10'begin'#10 + ALines + #10'end.'#10;
end;

{ TQueryUsageFormsTests }

procedure TQueryUsageFormsTests.PatternKeepsParameterList;
begin
  Assert.AreEqual('|procedure _(const _: TFoo);',
    Patterns(UsagesIn(Declaring('procedure Eins(const AFoo: TFoo);'), 'TFoo')));
  Assert.AreEqual('|procedure _(var _: TFoo; const _: array of _);',
    Patterns(UsagesIn(Declaring('procedure Zwei(var AFoo: TFoo; const AListe: array of TBar);'), 'TFoo')));
  Assert.AreEqual('|procedure _(const _: array of const; _: TFoo);',
    Patterns(UsagesIn(Declaring('procedure Drei(const AArgs: array of const; AFoo: TFoo);'), 'TFoo')));
  // Eine Klammer in der Parameterliste.
  Assert.AreEqual('|procedure _(_: _; _: _ = Ord(cFoo));',
    Patterns(UsagesIn(Declaring('procedure Vier(A: Integer; B: Integer = Ord(cFoo));'), 'cFoo')));
  // Der Index einer Property ist auch eine Parameterliste.
  Assert.AreEqual('|property _[const _: TFoo]: _ _ _;', Patterns(UsagesIn(Declaring('type'#10 +
    '  TListe = class'#10'  public'#10'    property Items[const AFoo: TFoo]: Integer read GetItem;'#10'  end;'),
    'TFoo')));
end;

procedure TQueryUsageFormsTests.PatternStartsAfterSectionWord;
begin
  Assert.AreEqual('|_: TFoo;|_: TFoo;', Patterns(UsagesIn(Declaring('type'#10'  THalter = class(TBasis<TBar>)'#10 +
    '  protected'#10'    FEins: TFoo;'#10'  published'#10'    FZwei: TFoo;'#10'  end;'), 'TFoo')));
  Assert.AreEqual('|_: TFoo;', Patterns(UsagesIn(Declaring('threadvar'#10'  GFoo: TFoo;'), 'TFoo')));
  // Das erste Feld steht oft gleich hinter dem Kopf (Komponenten eines Formulars).
  Assert.AreEqual('|_: TFoo;', Patterns(UsagesIn(Declaring('type'#10'  TForm1 = class(TForm)'#10'    Foo: TFoo;'#10 +
    '  end;'), 'TFoo')));
  Assert.AreEqual('|_: TFoo;', Patterns(UsagesIn(Declaring('type'#10'  TSatz = record'#10'    Foo: TFoo;'#10 +
    '  end;'), 'TFoo')));
end;

procedure TQueryUsageFormsTests.PatternKeepsTypeHead;
begin
  Assert.AreEqual('|_ = interface(IBasis)', Patterns(UsagesIn(Declaring('type'#10'  IFoo = interface(IBasis)'#10 +
    '    procedure Tu;'#10'  end;'), 'IBasis')));
  Assert.AreEqual('|_ = class abstract(TBasis)', Patterns(UsagesIn(Declaring('type'#10'  A = Integer;'#10 +
    '  TFoo = class abstract(TBasis)'#10'  end;'), 'TBasis')));
end;

procedure TQueryUsageFormsTests.PatternInAnonymousMethodIsOneStatement;
begin
  Assert.AreEqual('|TFoo.Leeren;', Patterns(UsagesIn(InBody('  TThread.Queue(nil,'#10'    procedure'#10'    begin'#10 +
    '      Vorher(1);'#10'      TFoo.Leeren;'#10'      Nachher(2);'#10'    end);'), 'TFoo')));
  // Der Deklarationsteil der anonymen Methode: „var“ steht auf der Tiefe des Arguments.
  Assert.AreEqual('|_: TFoo;', Patterns(UsagesIn(InBody('  Los(procedure var A: Integer; B: TFoo; begin B.Tu; end);'),
    'TFoo')));
  Assert.AreEqual('|if _ is TFoo then',
    Patterns(UsagesIn(InBody('  Los(procedure begin Tu; if X is TFoo then Tu; end);'), 'TFoo')));
end;

procedure TQueryUsageFormsTests.PatternBesideAnonymousMethodIsTheCall;
begin
  Assert.AreEqual('|Los(TFoo, procedure begin if _ then _; _; end);',
    Patterns(UsagesIn(InBody('  Los(TFoo, procedure begin if A then B; C; end);'), 'TFoo')));
  Assert.AreEqual('|Los(procedure begin if _ then _; _; end, TFoo);',
    Patterns(UsagesIn(InBody('  Vorher; Los(procedure begin if A then B; C; end, TFoo);'), 'TFoo')));
end;

const
  cCaseLines = '  case AFall of'#10'    cEins: Tu(1);'#10'    cZwei: Tu(2);'#10'    cDrei: Los;'#10 +
    '    cVier, cFuenf: begin Tu(3); end;'#10'    cSechs..cAcht: Los;'#10'  end;';

procedure TQueryUsageFormsTests.PatternOfCaseLabelAndBranch;
begin
  Assert.AreEqual('|cEins:', Patterns(UsagesIn(InBody(cCaseLines), 'cEins')));
  Assert.AreEqual('|cZwei:', Patterns(UsagesIn(InBody(cCaseLines), 'cZwei')));
  Assert.AreEqual('|_, cFuenf:', Patterns(UsagesIn(InBody(cCaseLines), 'cFuenf')));
  Assert.AreEqual('|Los;|Los;', Patterns(UsagesIn(InBody(cCaseLines), 'Los')));
  Assert.AreEqual('|case AFall of', Patterns(UsagesIn(InBody(cCaseLines), 'AFall')));
end;

const
  cPaare = 'const'#10'  cPaar: TPaar = (Links: cLinks; Rechts: (Oben: cOben; Unten: 2));';

procedure TQueryUsageFormsTests.PatternKeepsRecordConstant;
begin
  Assert.AreEqual('|_: TPaar = (_: _; _: (_: _; _: 0));', Patterns(UsagesIn(Declaring(cPaare), 'TPaar')));
  Assert.AreEqual('|_: _ = (_: _; Rechts: (_: _; _: 0));', Patterns(UsagesIn(Declaring(cPaare), 'Rechts')));
  Assert.AreEqual('|_: _ = (_: _; _: (_: cOben; _: 0));', Patterns(UsagesIn(Declaring(cPaare), 'cOben')));
end;

procedure TQueryUsageFormsTests.CaseLabelsAreUsages;
begin
  Assert.AreEqual('4 read', Summary(UsagesIn(InBody(cCaseLines), 'cEins')));
  Assert.AreEqual('5 read', Summary(UsagesIn(InBody(cCaseLines), 'cZwei')), 'nach Tu(1);');
  Assert.AreEqual('6 read', Summary(UsagesIn(InBody(cCaseLines), 'cDrei')), 'nach Tu(2);');
  Assert.AreEqual('7 read', Summary(UsagesIn(InBody(cCaseLines), 'cVier')), 'Liste');
  Assert.AreEqual('7 read', Summary(UsagesIn(InBody(cCaseLines), 'cFuenf')), 'Liste');
  Assert.AreEqual('8 read', Summary(UsagesIn(InBody(cCaseLines), 'cSechs')), 'Bereich');
  Assert.AreEqual('8 read', Summary(UsagesIn(InBody(cCaseLines), 'cAcht')), 'Bereich nach begin … end');
  // Eine Variable mitten im Zweig ändert nichts an der nächsten Marke.
  Assert.AreEqual('5 read', Summary(UsagesIn(InBody('  case AFall of'#10 +
    '    cEins: for var mIndex := 0 to 3 do Tu(mIndex);'#10'    cZwei: Los;'#10'  end;'), 'cZwei')), 'nach for var');
  // Auch in einer anonymen Methode.
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody(
    '  Los(procedure begin case A of cEins: Tu(1); cZwei: Tu(2); end; end);'), 'cZwei')), 'anonyme Methode');
end;

procedure TQueryUsageFormsTests.CaseLabelsAreUsagesInLongCase;
var
  mBranches: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mBranches, 500);
  for mIndex := 0 to High(mBranches) do
  begin
    mBranches[mIndex] := Format('    %d: Tu(A, B);', [mIndex]);
  end;
  Assert.AreEqual('504 read', Summary(UsagesIn(InBody('  case AFall of'#10 + string.Join(#10, mBranches) + #10 +
    '    cLetzte: Los;'#10'  end;'), 'cLetzte')));
end;

procedure TQueryUsageFormsTests.WidthSpecifierIsUsage;
begin
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody('  Str(mWert:0:2, mText);'), 'mWert')));
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody('  Writeln(mErster, mZweiter:5);'), 'mErster')));
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody('  Str(mWert:mBreite, mText);'), 'mBreite')));
end;

procedure TQueryUsageFormsTests.RecordConstantFieldIsUsage;
const
  cVariant = 'type'#10'  TSatz = record'#10'    case Fall: TFall of'#10'      cEins: (Links, Rechts: Integer);'#10 +
    '      cZwei: (Oben: TFoo; case Byte of 0: (Unten: TFoo));'#10'  end;'#10'const'#10'  cSatz: TSatz = (Links: 1);';
begin
  Assert.AreEqual('4 read', Summary(UsagesIn(Declaring(cPaare), 'Links')));
  Assert.AreEqual('4 read', Summary(UsagesIn(Declaring(cPaare), 'Rechts')));
  Assert.AreEqual('4 read', Summary(UsagesIn(Declaring(cPaare), 'Oben')));
  Assert.AreEqual('10 read', Summary(UsagesIn(Declaring(cVariant), 'Links')));
  Assert.AreEqual('', Summary(UsagesIn(Declaring(cVariant), 'Rechts')));
  Assert.AreEqual('', Summary(UsagesIn(Declaring(cVariant), 'Unten')));
  Assert.AreEqual('6 read', Summary(UsagesIn(Declaring(cVariant), 'cEins')));
  Assert.AreEqual('7 read', Summary(UsagesIn(Declaring(cVariant), 'cZwei')));
  Assert.AreEqual('7 type,7 type', Summary(UsagesIn(Declaring(cVariant), 'TFoo')));
end;

procedure TQueryUsageFormsTests.NameListIsDeclaration;
const
  cLocals = 'program P;'#10'var'#10'  mErster, mZweiter, mDritter: Integer;'#10'begin'#10'  Tu(mErster, mZweiter);'#10 +
    'end.';
begin
  Assert.AreEqual('5 read', Summary(UsagesIn(cLocals, 'mErster')));
  Assert.AreEqual('5 read', Summary(UsagesIn(cLocals, 'mZweiter')));
  Assert.AreEqual('', Summary(UsagesIn(cLocals, 'mDritter')));
  Assert.AreEqual('', Summary(UsagesIn(Declaring('procedure Eins(const AErster, AZweiter: Integer);'), 'AErster')));
end;

procedure TQueryUsageFormsTests.DeclarationAfterOfIsNoLabel;
const
  cLocals = 'program P;'#10'procedure Tu;'#10'var'#10'  mRuf: procedure(A: Integer) of object;'#10 +
    '  mZahl: Integer;'#10'  mFeld: array[0..3] of Byte;'#10'  mRest: Integer;'#10'begin'#10'end;'#10'begin'#10'end.';
begin
  Assert.AreEqual('', Summary(UsagesIn(cLocals, 'mZahl')));
  Assert.AreEqual('', Summary(UsagesIn(cLocals, 'mRest')));
  Assert.AreEqual('6 type', Summary(UsagesIn(cLocals, 'Byte')));
end;

procedure TQueryUsageFormsTests.OperatorHeadIsNoUsage;
const
  cOperator = 'unit X;'#10'interface'#10'type'#10'  TSatz = record'#10 +
    '    class operator Implicit(const A: TFoo): TSatz;'#10'  end;'#10'implementation'#10 +
    'class operator TSatz.Implicit(const A: TFoo): TSatz;'#10'begin'#10'end;'#10'end.';
begin
  Assert.AreEqual('5 type,8 type', Summary(UsagesIn(cOperator, 'TSatz')));
  Assert.AreEqual('|class _ _(const _: TFoo): _;|class _ _.Implicit(const _: TFoo): _;',
    Patterns(UsagesIn(cOperator, 'TFoo')));
end;

procedure TQueryUsageFormsTests.KindOfStatementCall;
begin
  Assert.AreEqual('3 call', Summary(UsagesIn(InBody('  mFoo.Leeren;'), 'Leeren')));
  Assert.AreEqual('3 call', Summary(UsagesIn(InBody('  if A then mHalter.Foo.Leeren else Tu;'), 'Leeren')));
  Assert.AreEqual('3 call', Summary(UsagesIn(InBody('  mListe[mIndex].Leeren;'), 'Leeren')), 'Index');
  Assert.AreEqual('3 call', Summary(UsagesIn(InBody('  TFoo(Sender).Leeren;'), 'Leeren')), 'Umwandlung');
  Assert.AreEqual('3 call', Summary(UsagesIn(InBody('  (Sender as TFoo).Leeren;'), 'Leeren')), 'as');
  Assert.AreEqual('3 call', Summary(UsagesIn(InBody('  mZeiger^.Leeren;'), 'Leeren')), 'Zeiger');
  Assert.AreEqual('3 call', Summary(UsagesIn(InBody('  inherited Leeren;'), 'Leeren')), 'inherited');
  Assert.AreEqual('6 call,8 call', Summary(UsagesIn(InBody(cCaseLines), 'Los')), 'Zweig');
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody('  X := mFoo.Anzahl;'), 'Anzahl')));
  Assert.AreEqual('3 read', Summary(UsagesIn('program P;'#10'uses'#10'  Basis;'#10'begin'#10'end.', 'Basis')), 'uses');
end;

procedure TQueryUsageFormsTests.KindOfLabelsAndValues;
begin
  Assert.AreEqual('4 read', Summary(UsagesIn(InBody(cCaseLines), 'cEins')), 'erste Marke');
  Assert.AreEqual('4 read', Summary(UsagesIn(Declaring(cPaare), 'cLinks')), 'Wert in einer Konstanten');
  Assert.AreEqual('3 type', Summary(UsagesIn(Declaring('type TListe = set of TFall;'), 'TFall')), 'set of');
  Assert.AreEqual('3 type', Summary(UsagesIn(Declaring('procedure Tu(A: array of TFoo);'), 'TFoo')), 'array of');
  Assert.AreEqual('3 type', Summary(UsagesIn(Declaring('function Tu(A: Integer): TFoo;'), 'TFoo')), 'Ergebnis');
  Assert.AreEqual('3 type', Summary(UsagesIn(InBody('  Los(function: TFoo begin Result := nil; end);'), 'TFoo')),
    'Ergebnis einer anonymen Methode');
end;

procedure TQueryUsageFormsTests.KindOfAncestors;
begin
  Assert.AreEqual('4 inherit', Summary(UsagesIn(Declaring('type'#10'  TA = class abstract(TBasis)'#10'  end;'),
    'TBasis')), 'abstract');
  Assert.AreEqual('4 inherit', Summary(UsagesIn(Declaring('type'#10'  TA = class sealed(TBasis, IFoo)'#10'  end;'),
    'IFoo')), 'sealed');
  Assert.AreEqual('4 type', Summary(UsagesIn(Declaring('type'#10'  TA = class(TObjectList<TFoo>)'#10'  end;'),
    'TFoo')), 'Typargument');
  Assert.AreEqual('4 type', Summary(UsagesIn(Declaring('type'#10'  TA = class(TDictionary<string, TFoo>)'#10'  end;'),
    'TFoo')), 'zweites Typargument');
  Assert.AreEqual('4 inherit', Summary(UsagesIn(Declaring('type'#10'  TA = class(TListe<TFoo>, IBar)'#10'  end;'),
    'IBar')), 'nach Typargumenten');
end;

procedure TQueryUsageFormsTests.KindOfTypeArgumentsAndComparisons;
begin
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody('  if mIndex < cGrenze then Tu(1);'), 'cGrenze')));
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody('  Tu((A < cGrenze) and (B > 3));'), 'cGrenze')));
  Assert.AreEqual('3 read', Summary(UsagesIn(InBody('  Tu(A < cGrenze, B > C);'), 'cGrenze')), 'zwei Vergleiche');
  Assert.AreEqual('3 type', Summary(UsagesIn(InBody('  X := TListe<TFoo>.Create;'), 'TFoo')));
  Assert.AreEqual('3 type', Summary(UsagesIn(InBody('  X := TTabelle<string, TArray<TFoo>>.Create;'), 'TFoo')));
  Assert.AreEqual('4 type', Summary(UsagesIn(Declaring('type TListe = class'#10 +
    '  property Items: TTabelle<TFoo, Integer> read FItems; end;'), 'TFoo')), 'Property');
end;

procedure TQueryUsageFormsTests.OverridesAfterNestedType;
begin
  Assert.AreEqual('|_ = class(TBasis) override Speichern', Patterns(UsagesIn(Declaring('type'#10 +
    '  TSatz = class(TBasis)'#10'  strict private type'#10'    TInnen = record'#10'      X: Integer;'#10'    end;'#10 +
    '  public'#10'    procedure Speichern; override;'#10'  end;'), 'TBasis')), 'Record');
  Assert.AreEqual('|_ = class(TBasis) override Speichern', Patterns(UsagesIn(Declaring('type'#10 +
    '  TSatz = class(TBasis)'#10'  private type'#10'    TVor = class;'#10'    TInnen = class(TAnders)'#10 +
    '      procedure Fremd; override;'#10'    end;'#10'    TKlasse = class of TInnen;'#10'    TFall = record'#10 +
    '      case Byte of 0: (A: Integer); end;'#10'  public'#10'    class procedure Tu;'#10 +
    '    procedure Speichern; override;'#10'  end;'), 'TBasis')), 'Klasse und varianter Record');
end;

procedure TQueryUsageFormsTests.OverridesAfterArrayOfRecord;
begin
  Assert.AreEqual('|_ = class(TBasis) override Speichern', Patterns(UsagesIn(Declaring('type'#10 +
    '  TSatz = class(TBasis)'#10'  private'#10'    FPunkte: array[0..1] of record'#10'      X: Integer;'#10 +
    '    end;'#10'  public'#10'    procedure Speichern; override;'#10'  end;'), 'TBasis')), 'array of record');
  Assert.AreEqual('|_ = class(TBasis) override Speichern', Patterns(UsagesIn(Declaring('type'#10 +
    '  TSatz = class(TBasis)'#10'  private'#10'    FPunkte: array of packed record'#10'      X: Integer;'#10 +
    '    end;'#10'    FRuf: procedure(A: Integer) of object;'#10 +
    '  public'#10'    procedure Speichern; override;'#10'  end;'), 'TBasis')), 'packed record und of object');
end;

procedure TQueryUsageFormsTests.ConditionalVersionsKeepBoundaries;
const
  cHeads = 'type'#10'  {$IFDEF A}'#10'  TSatz = class(TEins)'#10'  {$ELSE}'#10'  TSatz = class(TZwei)'#10 +
    '  {$ENDIF}'#10'    procedure Speichern; override;'#10'  end;'#10'procedure Tu(const AFoo: TFoo);';
  cBodies = 'unit X;'#10'interface'#10'implementation'#10'procedure Eins;'#10'begin'#10'  {$IFDEF A}'#10 +
    '  Los(case1,'#10'  if A then begin'#10'  {$ELSE}'#10'  if B then begin'#10'  {$ENDIF}'#10'    Tu;'#10'  end;'#10 +
    'end;'#10'function Zwei(const AFoo: TFoo): TFoo;'#10'var'#10'  mErster: Integer;'#10'  mFoo: TFoo;'#10'begin'#10 +
    '  Tu;'#10'  TFoo.Leeren;'#10'end;'#10'end.';
begin
  Assert.AreEqual('|_ = class(TEins) override Speichern', Patterns(UsagesIn(Declaring(cHeads), 'TEins')));
  Assert.AreEqual('|_ = class(TZwei) override Speichern', Patterns(UsagesIn(Declaring(cHeads), 'TZwei')));
  Assert.AreEqual('|procedure _(const _: TFoo);', Patterns(UsagesIn(Declaring(cHeads), 'TFoo')));
  Assert.AreEqual('|function _(const _: TFoo): _;|function _(const _: _): TFoo;|_: TFoo;|TFoo.Leeren;',
    Patterns(UsagesIn(cBodies, 'TFoo')));
  Assert.AreEqual('', Summary(UsagesIn(cBodies, 'mErster')));
end;

end.
