unit Atlas.IDE.Build.Messages.Hosting.RoutineStarts.Tests;

// Anfang der Routine zu einer Zeile (#560): Zeilen, die ohne Einrückung mit procedure, function, constructor,
// destructor oder operator (auch nach class) beginnen; Einrückung, Kommentare und Text sind keine Anfänge.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Messages.Hosting.RoutineStarts;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRoutineStartsTests = class
  private
    FReads: Integer;
    FStarts: TAtlasRoutineStarts;
    function Source: string;
    function Reader: TAtlasRoutineText;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ScanFindsTheHeadersOfRoutines;
    [Test]
    procedure ScanIgnoresIndentedAndNestedRoutines;
    [Test]
    procedure ScanIgnoresCommentsAndOtherText;
    [Test]
    procedure ScanCountsLinesOfAllLineBreaks;
    [Test]
    procedure ScanOfEmptyTextIsEmpty;
    [Test]
    procedure ScanKnowsClassRoutinesAndConstructors;
    [Test]
    procedure StartOfIsTheLastHeaderAtOrBeforeTheLine;
    [Test]
    procedure StartOfBeforeTheFirstRoutineIsZero;
    [Test]
    procedure StartOfReadsEachFileOnce;
    [Test]
    procedure StartOfIgnoresCaseOfTheFileName;
    [Test]
    procedure StartOfUnreadableFileIsZero;
    [Test]
    procedure StartOfWithoutReaderIsZero;
  end;

implementation

const
  cFile = 'C:\P\Src\A.pas';

{ TAtlasRoutineStartsTests }

procedure TAtlasRoutineStartsTests.Setup;
begin
  FReads := 0;
  FStarts := TAtlasRoutineStarts.Create(Reader());
end;

procedure TAtlasRoutineStartsTests.TearDown;
begin
  FreeAndNil(FStarts);
end;

function TAtlasRoutineStartsTests.Source: string;
begin
  Result := 'unit A;' + #13#10 +
    'interface' + #13#10 +
    'implementation' + #13#10 +
    'procedure Eins;' + #13#10 +
    'begin' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'function Zwei: Integer;' + #13#10 +
    'begin' + #13#10 +
    '  Result := 1;' + #13#10 +
    'end;' + #13#10;
end;

function TAtlasRoutineStartsTests.Reader: TAtlasRoutineText;
begin
  Result :=
    function(const AFileName: string): string
    begin
      Inc(FReads);
      Result := '';
      if SameText(AFileName, cFile) then
      begin
        Result := Source;
      end;
    end;
end;

procedure TAtlasRoutineStartsTests.ScanFindsTheHeadersOfRoutines;
var
  mStarts: TArray<Integer>;
begin
  mStarts := TAtlasRoutineStarts.Scan(Source);
  Assert.AreEqual(2, Integer(Length(mStarts)));
  Assert.AreEqual(4, mStarts[0]);
  Assert.AreEqual(8, mStarts[1]);
end;

procedure TAtlasRoutineStartsTests.ScanIgnoresIndentedAndNestedRoutines;
var
  mStarts: TArray<Integer>;
begin
  mStarts := TAtlasRoutineStarts.Scan('procedure Aussen;' + #10 + '  procedure Innen;' + #10 + #9 +
    'function Auch: Integer;' + #10 + 'begin' + #10 + 'end;');
  Assert.AreEqual(1, Integer(Length(mStarts)));
  Assert.AreEqual(1, mStarts[0]);
end;

procedure TAtlasRoutineStartsTests.ScanIgnoresCommentsAndOtherText;
var
  mStarts: TArray<Integer>;
begin
  mStarts := TAtlasRoutineStarts.Scan('// procedure Kommentar;' + #10 + '{ function X; }' + #10 + 'proceduresX;' + #10 +
    'procedurefoo;' + #10 + 'functional;' + #10 + 'type');
  Assert.AreEqual(0, Integer(Length(mStarts)));
end;

procedure TAtlasRoutineStartsTests.ScanCountsLinesOfAllLineBreaks;
var
  mStarts: TArray<Integer>;
begin
  // CRLF, LF und CR zählen je eine Zeile.
  mStarts := TAtlasRoutineStarts.Scan('procedure A;' + #13#10 + 'x' + #10 + 'procedure B;' + #13 + 'procedure C;');
  Assert.AreEqual(3, Integer(Length(mStarts)));
  Assert.AreEqual(1, mStarts[0]);
  Assert.AreEqual(3, mStarts[1]);
  Assert.AreEqual(4, mStarts[2]);
end;

procedure TAtlasRoutineStartsTests.ScanOfEmptyTextIsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasRoutineStarts.Scan(''))));
end;

procedure TAtlasRoutineStartsTests.ScanKnowsClassRoutinesAndConstructors;
var
  mStarts: TArray<Integer>;
begin
  mStarts := TAtlasRoutineStarts.Scan('class function TA.Neu: TA;' + #10 + 'constructor TA.Create;' + #10 +
    'destructor TA.Destroy;' + #10 + 'class procedure TA.Init;' + #10 + 'class operator TA.Add(A, B: TA): TA;' + #10 +
    'operator Inc(A: TA): TA;' + #10 + 'class var X: Integer;');
  Assert.AreEqual(6, Integer(Length(mStarts)));
  Assert.AreEqual(6, mStarts[5]);
end;

procedure TAtlasRoutineStartsTests.StartOfIsTheLastHeaderAtOrBeforeTheLine;
begin
  Assert.AreEqual(4, FStarts.StartOf(cFile, 4), 'die Kopfzeile selbst');
  Assert.AreEqual(4, FStarts.StartOf(cFile, 6));
  Assert.AreEqual(4, FStarts.StartOf(cFile, 7), 'Leerzeile zwischen den Routinen gehört noch zur ersten');
  Assert.AreEqual(8, FStarts.StartOf(cFile, 8));
  Assert.AreEqual(8, FStarts.StartOf(cFile, 99));
end;

procedure TAtlasRoutineStartsTests.StartOfBeforeTheFirstRoutineIsZero;
begin
  Assert.AreEqual(0, FStarts.StartOf(cFile, 1));
  Assert.AreEqual(0, FStarts.StartOf(cFile, 3));
end;

procedure TAtlasRoutineStartsTests.StartOfReadsEachFileOnce;
begin
  FStarts.StartOf(cFile, 5);
  FStarts.StartOf(cFile, 9);
  FStarts.StartOf(cFile, 10);
  Assert.AreEqual(1, FReads);
end;

procedure TAtlasRoutineStartsTests.StartOfIgnoresCaseOfTheFileName;
begin
  FStarts.StartOf(cFile, 5);
  Assert.AreEqual(4, FStarts.StartOf(LowerCase(cFile), 5));
  Assert.AreEqual(1, FReads);
end;

procedure TAtlasRoutineStartsTests.StartOfUnreadableFileIsZero;
begin
  Assert.AreEqual(0, FStarts.StartOf('C:\P\Fehlt.pas', 5));
  Assert.AreEqual(0, FStarts.StartOf('', 5), 'ohne Dateinamen gar nicht erst lesen');
end;

procedure TAtlasRoutineStartsTests.StartOfWithoutReaderIsZero;
var
  mStarts: TAtlasRoutineStarts;
begin
  mStarts := TAtlasRoutineStarts.Create(nil);
  try
    Assert.AreEqual(0, mStarts.StartOf(cFile, 5));
  finally
    mStarts.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRoutineStartsTests);

end.
