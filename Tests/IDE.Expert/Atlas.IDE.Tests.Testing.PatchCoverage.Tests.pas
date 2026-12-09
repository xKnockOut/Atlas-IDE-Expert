unit Atlas.IDE.Tests.Testing.PatchCoverage.Tests;

// Tests für die Abdeckung des geänderten Codes (#2405): Schnittmenge aus geänderten Zeilen und Zeilen mit Code im
// Bericht (nur ausführbare Zeilen zählen, verschobene und gelöschte Zeilen, ganze neue Dateien), Zusammenfassung
// der nicht abgedeckten Zeilen zu Bereichen, Veraltet-Erkennung sowie Anfrage und Antwort des Serverbefehls.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasPatchCoverageTests = class
  public
    [Test]
    procedure OnlyExecutableChangedLinesCount;
    [Test]
    procedure MovedBlockCountsAtItsNewPlace;
    [Test]
    procedure DeletedLinesCountNothing;
    [Test]
    procedure MissingLinesJoinOverChangedCommentLines;
    [Test]
    procedure MissingLinesDoNotJoinOverUnchangedCommentLines;
    [Test]
    procedure MissingLinesFarApartStaySeparate;
    [Test]
    procedure CoveredLineSplitsTheRange;
    [Test]
    procedure WholeFileCountsEveryExecutableLine;
    [Test]
    procedure TotalsAndPercentRoundDown;
    [Test]
    procedure FileWithoutReportIsUnmeasured;
    [Test]
    procedure NewerSourceMakesTheReportStale;
    [Test]
    procedure UnitsWithMostMissingLinesComeFirst;
    [Test]
    procedure ParamsNameBaseDaysAndUncommitted;
    [Test]
    procedure AnswerIsRead;
    [Test]
    procedure BrokenAnswerIsRefused;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Coverage,
  Atlas.IDE.Tests.Testing.PatchCoverage;

function Line(ANumber, AHits: Integer): TCoverageLine;
begin
  Result.Line := ANumber;
  Result.Hits := AHits;
end;

function Span(AFirst, ALast: Integer): TAtlasPatchSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

function Spans(const AItems: array of TAtlasPatchSpan): TArray<TAtlasPatchSpan>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    Result[mIndex] := AItems[mIndex];
  end;
end;

function Report(const AItems: array of TCoverageLine): TArray<TCoverageLine>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    Result[mIndex] := AItems[mIndex];
  end;
end;

/// <summary>Eine geänderte Datei mit den Bereichen ASpans.</summary>
function Changed(const AFileName: string; const ASpans: TArray<TAtlasPatchSpan>): TAtlasPatchFile;
begin
  Result := Default(TAtlasPatchFile);
  Result.FileName := AFileName;
  Result.Spans := ASpans;
end;

function Changes(const AFiles: TArray<TAtlasPatchFile>): TAtlasPatchChanges;
begin
  Result := Default(TAtlasPatchChanges);
  Result.Files := AFiles;
end;

/// <summary>Bericht aus einer Liste je Datei; Dateien, die nicht darin stehen, kennt der Bericht nicht.</summary>
function LinesFrom(const ANames: TArray<string>; const ALists: TArray<TArray<TCoverageLine>>): TAtlasPatchReportLines;
begin
  Result :=
    function(const AFileName: string; out ALines: TArray<TCoverageLine>): Boolean
    var
      mIndex: Integer;
    begin
      Result := False;
      ALines := nil;
      for mIndex := 0 to High(ANames) do
      begin
        if SameText(ANames[mIndex], AFileName) then
        begin
          ALines := ALists[mIndex];
          Result := True;
        end;
      end;
    end;
end;

function NeverNewer(const AFileName: string): Boolean;
begin
  Result := False;
end;

function UriToPath(AUri: string): string;
begin
  Result := StringReplace(Copy(AUri, Length('file:///') + 1, MaxInt), '/', '\', [rfReplaceAll]);
end;

{ TAtlasPatchCoverageTests }

procedure TAtlasPatchCoverageTests.OnlyExecutableChangedLinesCount;
var
  mUnit: TAtlasPatchUnit;
begin
  // Zeilen 10 bis 12 haben Code, 13 ist ein Kommentar; geändert sind (0-basiert) 9 bis 13, also Zeilen 10 bis 14.
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(10, 1), Line(11, 0), Line(12, 4), Line(20, 0)]),
    Spans([Span(9, 13)]));
  Assert.AreEqual(3, mUnit.Total);
  Assert.AreEqual(2, mUnit.Covered);
  Assert.AreEqual(1, Integer(Length(mUnit.Missing)));
  Assert.AreEqual(10, mUnit.Missing[0].First);
  Assert.AreEqual(10, mUnit.Missing[0].Last);
end;

procedure TAtlasPatchCoverageTests.MovedBlockCountsAtItsNewPlace;
var
  mUnit: TAtlasPatchUnit;
begin
  // Der Block stand bei Zeile 10 und steht jetzt bei Zeile 20 und 21 (git meldet die neue Fassung): Zeile 10 ist
  // nicht mehr geändert, auch wenn sie im Bericht nicht lief.
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(10, 0), Line(20, 0), Line(21, 3)]), Spans([Span(19, 20)]));
  Assert.AreEqual(2, mUnit.Total);
  Assert.AreEqual(1, mUnit.Covered);
  Assert.AreEqual(19, mUnit.Missing[0].First);
end;

procedure TAtlasPatchCoverageTests.DeletedLinesCountNothing;
var
  mUnit: TAtlasPatchUnit;
  mResult: TAtlasPatchResult;
begin
  // Reine Löschungen ergeben keine Bereiche (nur Lücken, die der Server nicht meldet).
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(10, 0), Line(11, 0)]), nil);
  Assert.AreEqual(0, mUnit.Total);
  Assert.AreEqual(0, Integer(Length(mUnit.Missing)));
  mResult := TAtlasPatchCoverage.Measure(Changes(TArray<TAtlasPatchFile>.Create(Changed('C:\A.pas', nil))),
    LinesFrom(TArray<string>.Create('C:\A.pas'), TArray<TArray<TCoverageLine>>.Create(Report([Line(10, 0)]))),
    NeverNewer);
  Assert.AreEqual(0, Integer(Length(mResult.Units)));
  Assert.AreEqual(0, mResult.Total);
end;

procedure TAtlasPatchCoverageTests.MissingLinesJoinOverChangedCommentLines;
var
  mUnit: TAtlasPatchUnit;
begin
  // Zeile 88 und 90 liefen nicht, 89 ist ein geänderter Kommentar dazwischen: ein Bereich 88 bis 90.
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(87, 1), Line(88, 0), Line(90, 0), Line(91, 2)]),
    Spans([Span(87, 89)]));
  Assert.AreEqual(2, mUnit.Total);
  Assert.AreEqual(1, Integer(Length(mUnit.Missing)));
  Assert.AreEqual(87, mUnit.Missing[0].First);
  Assert.AreEqual(89, mUnit.Missing[0].Last);
end;

procedure TAtlasPatchCoverageTests.MissingLinesDoNotJoinOverUnchangedCommentLines;
var
  mUnit: TAtlasPatchUnit;
begin
  // Dieselben Zeilen, aber der Kommentar dazwischen ist nicht geändert: zwei Bereiche.
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(88, 0), Line(90, 0)]), Spans([Span(87, 87), Span(89, 89)]));
  Assert.AreEqual(2, Integer(Length(mUnit.Missing)));
  Assert.AreEqual(87, mUnit.Missing[0].Last);
  Assert.AreEqual(89, mUnit.Missing[1].First);
end;

procedure TAtlasPatchCoverageTests.MissingLinesFarApartStaySeparate;
var
  mUnit: TAtlasPatchUnit;
begin
  // Ganz neue Datei: Zwischen Zeile 2 und 500 liegen geänderte Zeilen ohne Code, aber keine Brücke von 498 Zeilen.
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(2, 0), Line(500, 0)]), Spans([Span(0, MaxInt)]));
  Assert.AreEqual(2, Integer(Length(mUnit.Missing)));
  Assert.AreEqual(1, mUnit.Missing[0].Last);
  Assert.AreEqual(499, mUnit.Missing[1].First);
end;

procedure TAtlasPatchCoverageTests.CoveredLineSplitsTheRange;
var
  mUnit: TAtlasPatchUnit;
begin
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(10, 0), Line(11, 1), Line(12, 0)]), Spans([Span(9, 11)]));
  Assert.AreEqual(2, Integer(Length(mUnit.Missing)));
  Assert.AreEqual(9, mUnit.Missing[0].Last);
  Assert.AreEqual(11, mUnit.Missing[1].First);
end;

procedure TAtlasPatchCoverageTests.WholeFileCountsEveryExecutableLine;
var
  mUnit: TAtlasPatchUnit;
begin
  mUnit := TAtlasPatchCoverage.Intersect(Report([Line(1, 1), Line(2, 0), Line(500, 0)]), Spans([Span(0, MaxInt)]));
  Assert.AreEqual(3, mUnit.Total);
  Assert.AreEqual(1, mUnit.Covered);
  Assert.AreEqual(2, Integer(Length(mUnit.Missing)));
end;

procedure TAtlasPatchCoverageTests.TotalsAndPercentRoundDown;
var
  mResult: TAtlasPatchResult;
  mLines: TArray<TCoverageLine>;
  mIndex: Integer;
begin
  // 41 geänderte Zeilen mit Code, 33 abgedeckt: 80,48 % wird 80.
  mLines := nil;
  for mIndex := 1 to 41 do
  begin
    SetLength(mLines, Length(mLines) + 1);
    mLines[High(mLines)] := Line(mIndex, Ord(mIndex <= 33));
  end;
  mResult := TAtlasPatchCoverage.Measure(Changes(TArray<TAtlasPatchFile>.Create(
    Changed('C:\A.pas', Spans([Span(0, 100)])))),
    LinesFrom(TArray<string>.Create('C:\A.pas'), TArray<TArray<TCoverageLine>>.Create(mLines)), NeverNewer);
  Assert.AreEqual(41, mResult.Total);
  Assert.AreEqual(33, mResult.Covered);
  Assert.AreEqual(80, mResult.Percent);
  Assert.AreEqual(80, mResult.Units[0].Percent);
  Assert.AreEqual(0, TAtlasPatchCoverage.Measure(Changes(nil), LinesFrom(nil, nil), NeverNewer).Percent);
end;

procedure TAtlasPatchCoverageTests.FileWithoutReportIsUnmeasured;
var
  mResult: TAtlasPatchResult;
begin
  // Der Bericht kennt Neu.pas nicht (nie gelaufen oder nicht im Lauf): Es zählt nicht in die Prozent, wird aber
  // genannt.
  mResult := TAtlasPatchCoverage.Measure(Changes(TArray<TAtlasPatchFile>.Create(
    Changed('C:\A.pas', Spans([Span(0, 5)])), Changed('C:\Neu.pas', Spans([Span(0, MaxInt)])))),
    LinesFrom(TArray<string>.Create('C:\A.pas'),
    TArray<TArray<TCoverageLine>>.Create(Report([Line(1, 1), Line(2, 0)]))), NeverNewer);
  Assert.AreEqual(2, mResult.Total);
  Assert.AreEqual(1, Integer(Length(mResult.Units)));
  Assert.AreEqual(1, Integer(Length(mResult.Unmeasured)));
  Assert.AreEqual('C:\Neu.pas', mResult.Unmeasured[0]);
end;

procedure TAtlasPatchCoverageTests.NewerSourceMakesTheReportStale;
var
  mResult: TAtlasPatchResult;
begin
  mResult := TAtlasPatchCoverage.Measure(Changes(TArray<TAtlasPatchFile>.Create(
    Changed('C:\A.pas', Spans([Span(0, 5)])), Changed('C:\B.pas', Spans([Span(0, 5)])))),
    LinesFrom(TArray<string>.Create('C:\A.pas', 'C:\B.pas'),
    TArray<TArray<TCoverageLine>>.Create(Report([Line(1, 1)]), Report([Line(1, 1)]))),
    function(const AFileName: string): Boolean
    begin
      Result := SameText(AFileName, 'C:\B.pas');
    end);
  Assert.IsTrue(mResult.Stale);
  Assert.IsFalse(mResult.Units[0].Stale);
  Assert.IsTrue(mResult.Units[1].Stale);
  Assert.IsFalse(TAtlasPatchCoverage.Measure(Changes(TArray<TAtlasPatchFile>.Create(
    Changed('C:\A.pas', Spans([Span(0, 5)])))),
    LinesFrom(TArray<string>.Create('C:\A.pas'), TArray<TArray<TCoverageLine>>.Create(Report([Line(1, 1)]))),
    NeverNewer).Stale);
end;

procedure TAtlasPatchCoverageTests.UnitsWithMostMissingLinesComeFirst;
var
  mResult: TAtlasPatchResult;
begin
  mResult := TAtlasPatchCoverage.Measure(Changes(TArray<TAtlasPatchFile>.Create(
    Changed('C:\B.pas', Spans([Span(0, 9)])), Changed('C:\A.pas', Spans([Span(0, 9)])),
    Changed('C:\C.pas', Spans([Span(0, 9)])))),
    LinesFrom(TArray<string>.Create('C:\A.pas', 'C:\B.pas', 'C:\C.pas'),
    TArray<TArray<TCoverageLine>>.Create(Report([Line(1, 0)]), Report([Line(1, 1)]),
    Report([Line(1, 0), Line(3, 0)]))), NeverNewer);
  Assert.AreEqual('C:\C.pas', mResult.Units[0].FileName);
  Assert.AreEqual('C:\A.pas', mResult.Units[1].FileName);
  // Ohne nicht abgedeckte Zeilen zuletzt.
  Assert.AreEqual('C:\B.pas', mResult.Units[2].FileName);
end;

procedure TAtlasPatchCoverageTests.ParamsNameBaseDaysAndUncommitted;
var
  mJson: string;
begin
  mJson := TAtlasPatchCoverage.Params('file:///C:/P/A.pas', 'days', 14, True);
  Assert.IsTrue(mJson.Contains('"uri":"file:///C:/P/A.pas"'));
  Assert.IsTrue(mJson.Contains('"base":"days"'));
  Assert.IsTrue(mJson.Contains('"days":14'));
  Assert.IsTrue(mJson.Contains('"includeUncommitted":true'));
end;

procedure TAtlasPatchCoverageTests.AnswerIsRead;
var
  mChanges: TAtlasPatchChanges;
begin
  Assert.IsTrue(TAtlasPatchCoverage.FromJson(
    '{"format":1,"vcs":"Git","base":"days","ref":"abc123","substituted":true,"days":14,"root":"C:\\R",' +
    '"files":[{"uri":"file:///C:/R/Src/A.pas","whole":false,"spans":[[3,4],[11,11]]},' +
    '{"uri":"file:///C:/R/Neu.pas","whole":true,"spans":[[0,2147483647]]}]}', UriToPath, mChanges));
  Assert.AreEqual('Git', mChanges.Vcs);
  Assert.AreEqual('days', mChanges.Base);
  Assert.AreEqual('abc123', mChanges.Ref);
  Assert.IsTrue(mChanges.Substituted);
  Assert.AreEqual(14, mChanges.Days);
  Assert.AreEqual(2, Integer(Length(mChanges.Files)));
  Assert.AreEqual('C:\R\Src\A.pas', mChanges.Files[0].FileName);
  Assert.IsFalse(mChanges.Files[0].Whole);
  Assert.AreEqual(2, Integer(Length(mChanges.Files[0].Spans)));
  Assert.AreEqual(11, mChanges.Files[0].Spans[1].First);
  Assert.IsTrue(mChanges.Files[1].Whole);
  Assert.AreEqual(MaxInt, mChanges.Files[1].Spans[0].Last);
end;

procedure TAtlasPatchCoverageTests.BrokenAnswerIsRefused;
var
  mChanges: TAtlasPatchChanges;
begin
  Assert.IsFalse(TAtlasPatchCoverage.FromJson('', UriToPath, mChanges));
  Assert.IsFalse(TAtlasPatchCoverage.FromJson('[1,2]', UriToPath, mChanges));
  Assert.AreEqual(0, Integer(Length(mChanges.Files)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPatchCoverageTests);

end.
