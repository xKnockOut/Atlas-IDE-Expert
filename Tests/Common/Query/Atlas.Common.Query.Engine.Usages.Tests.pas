unit Atlas.Common.Query.Engine.Usages.Tests;

// Tests der Menge usages (#3924): Verwendungsstellen eines Symbols mit Art, Muster, umgebender Routine und
// Beispiel; Deklarationen und Routinenköpfe zählen nicht; Beispiele höchstens acht Zeilen. Dazu group by über
// usages und bestehende Mengen und die Kurzform @examples; Felder tested und findings und die Wahl des Beispiels
// (getestet, ohne Befunde).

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
    [Test]
    procedure FindingsCountsFindingsOnTheLine;
    [Test]
    procedure ExamplePrefersTestedWithoutFindings;
    [Test]
    procedure ExampleSearchesOnlyTestUnitsOfTheUnit;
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

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Engine,
  Atlas.Common.Query.Engine.Grouping,
  Atlas.Common.Query.Engine.Units,
  Atlas.Common.Query.Engine.Usages;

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
    // Das Feld tested sucht weiter im ganzen Umfang.
    TCodeQueryEngine.Run(Recording(mSource, mSearched), TQueryRequest.Create(
      'usages where symbol = TBasis and tested = true', 0), nil);
    Assert.AreEqual('*', mSearched[0]);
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

end.
