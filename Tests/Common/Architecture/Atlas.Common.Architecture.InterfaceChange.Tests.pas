unit Atlas.Common.Architecture.InterfaceChange.Tests;

// Tests der Kosten einer tatsächlichen Änderung (#2636): Fingerabdruck und Vergleich (Kommentare und
// Leerraum zählen nicht, implementation allein ist billig, inline und Generics sind interface-wirksam),
// vereinigte Neuübersetzungen, Zeitschätzung aus Messungen samt Streuung und JSON; Benchmark des Vergleichs.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Architecture.UsesGraph;

type
  [TestFixture]
  TInterfaceChangeTests = class
  private
    FGraph: TUsesGraph;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CommentsAndBlanksDoNotChangeSignature;
    [Test]
    procedure ImplementationChangeIsCheap;
    [Test]
    procedure InterfaceDeclarationChangeCounts;
    [Test]
    procedure InterfaceUsesChangeCounts;
    [Test]
    procedure InlineBodyChangeCountsAsInterface;
    [Test]
    procedure GenericBodyChangeCountsAsInterface;
    [Test]
    procedure ProgramHasNoSignature;
    [Test]
    procedure VisibleKeyIgnoresImplementation;
    [Test]
    procedure VisibleKeySeesHeadAndComments;
    [Test]
    procedure VisibleKeySeesInlineBodies;
    [Test]
    procedure VisibleKeyOfProgramIsWholeText;
    [Test]
    procedure DeclarationsIgnoreBodies;
    [Test]
    procedure DeclarationsSeeInterfaceAndDirectives;
    [Test]
    procedure DeclarationsOfProgramAreWholeText;
    [Test]
    procedure MissingBaselineIsUnknown;
    [Test]
    procedure CostUnionCountsEachUnitOnce;
    [Test]
    procedure CostIgnoresUnknownFilesAndLimitsNames;
    [Test]
    procedure EstimateNeedsMeasure;
    [Test]
    procedure EstimateByUnitsAndByLines;
    [Test]
    procedure LargeSpreadGivesOnlyLevel;
    [Test]
    procedure MeasuresFromJsonSkipInvalid;
    [Test]
    procedure EstimateJsonHidesUnreliableSeconds;
    [Test]
    [Category('Benchmark')]
    procedure SignatureOfLargeUnitIsFast;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.InterfaceChange,
  Atlas.Common.Architecture.Contract;

const
  cBase = 'unit U;'#13#10'// Kopf'#13#10'interface'#13#10'uses A;'#13#10'type'#13#10'  TFoo = class'#13#10'    procedure Run;'#13#10 +
    '  end;'#13#10'implementation'#13#10'procedure TFoo.Run;'#13#10'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10'end.';

function Replaced(const AText, AOld, ANew: string): string;
begin
  Result := StringReplace(AText, AOld, ANew, []);
end;

function NodeOf(const AName: string; const AInterface, AImplementation: TArray<string>): TUnitIndex;
begin
  Result := Default(TUnitIndex);
  Result.UnitName := AName;
  Result.FileName := 'C:\P\' + AName + '.pas';
  Result.Hash := AName + '|' + string.Join(',', AInterface) + '|' + string.Join(',', AImplementation);
  Result.InterfaceUses := AInterface;
  Result.ImplementationUses := AImplementation;
end;

function FileOf(const AName: string): string;
begin
  Result := 'C:\P\' + AName + '.pas';
end;

procedure TInterfaceChangeTests.Setup;
begin
  // B → A (interface), C → B (interface), D → A (implementation), E allein.
  FGraph := TUsesGraph.Create([NodeOf('A', nil, nil), NodeOf('B', ['A'], nil), NodeOf('C', ['B'], nil),
    NodeOf('D', nil, ['A']), NodeOf('E', nil, nil)], TUsesGraphOptions.Default);
end;

procedure TInterfaceChangeTests.TearDown;
begin
  FGraph.Free;
  FGraph := nil;
end;

procedure TInterfaceChangeTests.CommentsAndBlanksDoNotChangeSignature;
var
  mText: string;
begin
  mText := Replaced(Replaced(cBase, 'procedure Run;', 'procedure   Run;  // neu'), '// Kopf', '{ anders }');
  Assert.AreEqual(Ord(TInterfaceChangeKind.Unchanged),
    Ord(TInterfaceChanges.Compare(TInterfaceChanges.Signature(cBase), TInterfaceChanges.Signature(mText))));
  Assert.AreEqual(Ord(TInterfaceChangeKind.Unchanged), Ord(TInterfaceChanges.Compare(
    TInterfaceChanges.Signature(cBase), TInterfaceChanges.Signature(LowerCase(cBase)))), 'Groß/Klein egal');
end;

procedure TInterfaceChangeTests.ImplementationChangeIsCheap;
var
  mText: string;
begin
  mText := Replaced(cBase, 'Writeln(1)', 'Writeln(2)');
  Assert.AreEqual(Ord(TInterfaceChangeKind.ImplementationOnly),
    Ord(TInterfaceChanges.Compare(TInterfaceChanges.Signature(cBase), TInterfaceChanges.Signature(mText))));
end;

procedure TInterfaceChangeTests.InterfaceDeclarationChangeCounts;
var
  mText: string;
begin
  mText := Replaced(cBase, '    procedure Run;', '    procedure Run(AValue: Integer);');
  mText := Replaced(mText, 'procedure TFoo.Run;', 'procedure TFoo.Run(AValue: Integer);');
  Assert.AreEqual(Ord(TInterfaceChangeKind.InterfaceChanged),
    Ord(TInterfaceChanges.Compare(TInterfaceChanges.Signature(cBase), TInterfaceChanges.Signature(mText))));
end;

procedure TInterfaceChangeTests.InterfaceUsesChangeCounts;
begin
  Assert.AreEqual(Ord(TInterfaceChangeKind.InterfaceChanged), Ord(TInterfaceChanges.Compare(
    TInterfaceChanges.Signature(cBase), TInterfaceChanges.Signature(Replaced(cBase, 'uses A;', 'uses A, B;')))));
end;

procedure TInterfaceChangeTests.InlineBodyChangeCountsAsInterface;
var
  mOld, mNew: string;
begin
  mOld := 'unit U;'#13#10'interface'#13#10'function Twice(A: Integer): Integer; inline;'#13#10'implementation'#13#10 +
    'function Twice(A: Integer): Integer;'#13#10'begin'#13#10'  Result := A * 2;'#13#10'end;'#13#10'end.';
  mNew := Replaced(mOld, 'A * 2', 'A + A');
  Assert.AreEqual(Ord(TInterfaceChangeKind.InterfaceChanged),
    Ord(TInterfaceChanges.Compare(TInterfaceChanges.Signature(mOld), TInterfaceChanges.Signature(mNew))));
end;

procedure TInterfaceChangeTests.GenericBodyChangeCountsAsInterface;
var
  mOld, mNew: string;
begin
  mOld := 'unit U;'#13#10'interface'#13#10'type'#13#10'  TBox<T> = class'#13#10'    procedure Put;'#13#10'  end;'#13#10 +
    'implementation'#13#10'procedure TBox<T>.Put;'#13#10'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10'end.';
  mNew := Replaced(mOld, 'Writeln(1)', 'Writeln(2)');
  Assert.AreEqual(Ord(TInterfaceChangeKind.InterfaceChanged),
    Ord(TInterfaceChanges.Compare(TInterfaceChanges.Signature(mOld), TInterfaceChanges.Signature(mNew))));
end;

procedure TInterfaceChangeTests.ProgramHasNoSignature;
begin
  Assert.AreEqual('', TInterfaceChanges.Signature('program P;'#13#10'begin'#13#10'end.'));
  Assert.AreEqual('', TInterfaceChanges.Signature(''));
  Assert.AreEqual('', TInterfaceChanges.Signature('unit U;'#13#10'end.'), 'ohne interface und implementation');
end;

procedure TInterfaceChangeTests.VisibleKeyIgnoresImplementation;
begin
  Assert.AreEqual(TInterfaceChanges.VisibleKey(cBase), TInterfaceChanges.VisibleKey(Replaced(cBase, 'Writeln(1)',
    'Writeln(2)')));
  Assert.AreNotEqual(TInterfaceChanges.VisibleKey(cBase), TInterfaceChanges.VisibleKey(Replaced(cBase,
    'procedure Run;', 'procedure Run(A: Integer);')));
end;

procedure TInterfaceChangeTests.VisibleKeySeesHeadAndComments;
begin
  // Anders als Signature: Kopf (unit … deprecated) und Kommentare (XML-Doku, Begründungen) sehen andere Units über
  // den Index (#3957).
  Assert.AreNotEqual(TInterfaceChanges.VisibleKey(cBase), TInterfaceChanges.VisibleKey(Replaced(cBase, 'unit U;',
    'unit U deprecated;')));
  Assert.AreNotEqual(TInterfaceChanges.VisibleKey(cBase), TInterfaceChanges.VisibleKey(Replaced(cBase, 'type',
    'type'#13#10'  /// <summary>Doku</summary>')));
end;

procedure TInterfaceChangeTests.VisibleKeySeesInlineBodies;
var
  mOld: string;
begin
  mOld := 'unit U;'#13#10'interface'#13#10'function Twice(A: Integer): Integer; inline;'#13#10'implementation'#13#10 +
    'function Twice(A: Integer): Integer;'#13#10'begin'#13#10'  Result := A * 2;'#13#10'end;'#13#10'end.';
  Assert.AreNotEqual(TInterfaceChanges.VisibleKey(mOld), TInterfaceChanges.VisibleKey(Replaced(mOld, 'A * 2',
    'A + A')));
end;

procedure TInterfaceChangeTests.VisibleKeyOfProgramIsWholeText;
const
  cProgram = 'program P;'#13#10'begin'#13#10'end.';
begin
  Assert.AreNotEqual('', TInterfaceChanges.VisibleKey(cProgram));
  Assert.AreNotEqual(TInterfaceChanges.VisibleKey(cProgram), TInterfaceChanges.VisibleKey(Replaced(cProgram, 'begin',
    'begin'#13#10'  Writeln;')));
end;

procedure TInterfaceChangeTests.DeclarationsIgnoreBodies;
var
  mOld: string;
begin
  Assert.AreEqual(TInterfaceChanges.KeysOf(cBase).Declarations, TInterfaceChanges.KeysOf(Replaced(cBase, 'Writeln(1)',
    'Writeln(2)')).Declarations);
  // Anders als Visible: Rümpfe von inline-Routinen zählen nicht, was sie brauchen, steht an den Symbolen im Index.
  mOld := 'unit U;'#13#10'interface'#13#10'function Twice(A: Integer): Integer; inline;'#13#10'implementation'#13#10 +
    'function Twice(A: Integer): Integer;'#13#10'begin'#13#10'  Result := A * 2;'#13#10'end;'#13#10'end.';
  Assert.AreEqual(TInterfaceChanges.KeysOf(mOld).Declarations, TInterfaceChanges.KeysOf(Replaced(mOld, 'A * 2',
    'A + A')).Declarations);
  Assert.AreEqual(TInterfaceChanges.VisibleKey(mOld), TInterfaceChanges.KeysOf(mOld).Visible);
end;

procedure TInterfaceChangeTests.DeclarationsSeeInterfaceAndDirectives;
begin
  Assert.AreNotEqual(TInterfaceChanges.KeysOf(cBase).Declarations, TInterfaceChanges.KeysOf(Replaced(cBase,
    'procedure Run;', 'procedure Run(A: Integer);')).Declarations);
  // Formularressource und bedingte Symbole stehen meist im implementation-Teil.
  Assert.AreNotEqual(TInterfaceChanges.KeysOf(cBase).Declarations, TInterfaceChanges.KeysOf(Replaced(cBase,
    'implementation', 'implementation'#13#10'{$R *.dfm}')).Declarations);
end;

procedure TInterfaceChangeTests.DeclarationsOfProgramAreWholeText;
const
  cProgram = 'program P;'#13#10'begin'#13#10'end.';
begin
  Assert.AreNotEqual(TInterfaceChanges.KeysOf(cProgram).Declarations, TInterfaceChanges.KeysOf(Replaced(cProgram,
    'begin', 'begin'#13#10'  Writeln;')).Declarations);
end;

procedure TInterfaceChangeTests.MissingBaselineIsUnknown;
begin
  Assert.AreEqual(Ord(TInterfaceChangeKind.Unknown), Ord(TInterfaceChanges.Compare('', TInterfaceChanges.Signature(cBase))));
  Assert.AreEqual(Ord(TInterfaceChangeKind.Unknown), Ord(TInterfaceChanges.Compare('x.y', 'x.y')), 'kaputt: unbekannt');
  Assert.AreEqual('interface', TInterfaceChanges.KindName(TInterfaceChangeKind.InterfaceChanged));
  Assert.AreEqual('implementation', TInterfaceChanges.KindName(TInterfaceChangeKind.ImplementationOnly));
  Assert.AreEqual('unchanged', TInterfaceChanges.KindName(TInterfaceChangeKind.Unchanged));
  Assert.AreEqual('unknown', TInterfaceChanges.KindName(TInterfaceChangeKind.Unknown));
end;

procedure TInterfaceChangeTests.CostUnionCountsEachUnitOnce;
var
  mCost: TInterfaceChangeCost;
begin
  // A: B, D direkt, C über B (interface). B: C. Zusammen B, C, D (C nur einmal).
  mCost := TInterfaceChanges.Cost(FGraph, [FileOf('A')], 10);
  Assert.AreEqual(3, mCost.RecompileCount);
  mCost := TInterfaceChanges.Cost(FGraph, [FileOf('B')], 10);
  Assert.AreEqual(1, mCost.RecompileCount);
  mCost := TInterfaceChanges.Cost(FGraph, [FileOf('A'), FileOf('B')], 10);
  Assert.AreEqual(3, mCost.RecompileCount, 'vereinigt, nicht addiert (3 + 1)');
  Assert.AreEqual('B, C, D', string.Join(', ', mCost.Units));
  Assert.AreEqual(2, Integer(Length(mCost.Files)));
  Assert.AreEqual(4, Integer(Length(mCost.AllFiles)), 'A, B, C, D: mit den geänderten Units');
end;

procedure TInterfaceChangeTests.CostIgnoresUnknownFilesAndLimitsNames;
var
  mCost: TInterfaceChangeCost;
begin
  mCost := TInterfaceChanges.Cost(FGraph, [FileOf('A'), 'C:\P\Fremd.pas'], 2);
  Assert.AreEqual(3, mCost.RecompileCount);
  Assert.AreEqual(2, Integer(Length(mCost.Units)));
  Assert.AreEqual(1, Integer(Length(mCost.Files)));
  mCost := TInterfaceChanges.Cost(FGraph, nil, 5);
  Assert.AreEqual(0, mCost.RecompileCount);
  mCost := TInterfaceChanges.Cost(FGraph, [FileOf('E')], 5);
  Assert.AreEqual(0, mCost.RecompileCount, 'E hat keine Verwender');
end;

procedure TInterfaceChangeTests.EstimateNeedsMeasure;
var
  mEstimate: TRecompileEstimate;
  mJson: TJSONValue;
begin
  mEstimate := TInterfaceChanges.Estimate(nil, 10, 0);
  Assert.IsFalse(mEstimate.Known, 'ohne Messung keine Zeit');
  mEstimate := TInterfaceChanges.Estimate([Default(TRecompileMeasure)], 10, 0);
  Assert.IsFalse(mEstimate.Known, 'leere Messung zählt nicht');
  mJson := TJSONObject.ParseJSONValue('[{"durationMs": 1000, "units": 10}]');
  try
    mEstimate := TInterfaceChanges.Estimate(TInterfaceChanges.MeasuresFromJson(mJson), 0, 0);
  finally
    mJson.Free;
  end;
  Assert.IsFalse(mEstimate.Known, 'keine Units: nichts zu schätzen');
end;

procedure TInterfaceChangeTests.EstimateByUnitsAndByLines;
var
  mMeasures: TArray<TRecompileMeasure>;
  mEstimate: TRecompileEstimate;
begin
  mMeasures := [Default(TRecompileMeasure), Default(TRecompileMeasure)];
  mMeasures[0].DurationMs := 10000;
  mMeasures[0].Units := 100;
  mMeasures[1].DurationMs := 20000;
  mMeasures[1].Units := 200;
  // Je Unit: 30000 ms / 300 Units = 100 ms; 412 Units = 41,2 s.
  mEstimate := TInterfaceChanges.Estimate(mMeasures, 412, 0);
  Assert.IsTrue(mEstimate.Known);
  Assert.IsTrue(mEstimate.Reliable);
  Assert.IsFalse(mEstimate.ByLines);
  Assert.AreEqual(Int64(41200), mEstimate.Milliseconds);
  Assert.AreEqual(Ord(TRecompileLevel.Heavy), Ord(mEstimate.Level));
  Assert.AreEqual(2, mEstimate.Samples);
  // Mit Zeilen in Messung und Menge: 10000 + 20000 ms über 3000 + 6000 Zeilen = 3,33 ms je Zeile.
  mMeasures[0].Lines := 3000;
  mMeasures[1].Lines := 6000;
  mEstimate := TInterfaceChanges.Estimate(mMeasures, 412, 9000);
  Assert.IsTrue(mEstimate.ByLines);
  Assert.AreEqual(Int64(30000), mEstimate.Milliseconds);
  Assert.AreEqual(Ord(TRecompileLevel.Heavy), Ord(mEstimate.Level));
  mEstimate := TInterfaceChanges.Estimate(mMeasures, 3, 300);
  Assert.AreEqual(Int64(1000), mEstimate.Milliseconds);
  Assert.AreEqual(Ord(TRecompileLevel.Light), Ord(mEstimate.Level));
  // Menge ohne Zeilenzahl: zurück auf je Unit.
  mEstimate := TInterfaceChanges.Estimate(mMeasures, 100, 0);
  Assert.IsFalse(mEstimate.ByLines);
  Assert.AreEqual(Ord(TRecompileLevel.Moderate), Ord(TInterfaceChanges.LevelOf(10000)));
  Assert.AreEqual('medium', TInterfaceChanges.LevelName(TRecompileLevel.Moderate));
end;

procedure TInterfaceChangeTests.LargeSpreadGivesOnlyLevel;
var
  mMeasures: TArray<TRecompileMeasure>;
  mEstimate: TRecompileEstimate;
begin
  mMeasures := [Default(TRecompileMeasure), Default(TRecompileMeasure), Default(TRecompileMeasure)];
  mMeasures[0].DurationMs := 1000;
  mMeasures[0].Units := 100;
  mMeasures[1].DurationMs := 1000;
  mMeasures[1].Units := 10;
  mMeasures[2].DurationMs := 1000;
  mMeasures[2].Units := 1;
  mEstimate := TInterfaceChanges.Estimate(mMeasures, 50, 0);
  Assert.IsTrue(mEstimate.Known);
  Assert.IsFalse(mEstimate.Reliable, 'Zeit je Unit streut zwischen 10 ms und 1 s');
end;

procedure TInterfaceChangeTests.MeasuresFromJsonSkipInvalid;
var
  mValue: TJSONValue;
  mMeasures: TArray<TRecompileMeasure>;
begin
  mValue := TJSONObject.ParseJSONValue('[{"durationMs": 500, "units": 5, "lines": 50}, {"units": 3}, 7, ' +
    '{"durationMs": 0, "units": 4}, {"durationMs": 90, "lines": 9}]');
  try
    mMeasures := TInterfaceChanges.MeasuresFromJson(mValue);
  finally
    mValue.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mMeasures)));
  Assert.AreEqual(Int64(50), mMeasures[0].Lines);
  Assert.AreEqual(Int64(9), mMeasures[1].Lines);
  Assert.AreEqual(0, Integer(Length(TInterfaceChanges.MeasuresFromJson(nil))));
end;

procedure TInterfaceChangeTests.EstimateJsonHidesUnreliableSeconds;
var
  mEstimate: TRecompileEstimate;
  mJson: TJSONObject;
begin
  mJson := TInterfaceChanges.EstimateToJson(Default(TRecompileEstimate));
  try
    Assert.AreEqual('{"known":false}', mJson.ToJSON([]));
  finally
    mJson.Free;
  end;
  mEstimate := Default(TRecompileEstimate);
  mEstimate.Known := True;
  mEstimate.Reliable := True;
  mEstimate.Milliseconds := 70000;
  mEstimate.Level := TRecompileLevel.Heavy;
  mEstimate.Samples := 4;
  mJson := TInterfaceChanges.EstimateToJson(mEstimate);
  try
    Assert.AreEqual('{"known":true,"reliable":true,"level":"high","samples":4,"basis":"units","milliseconds":70000}',
      mJson.ToJSON([]));
  finally
    mJson.Free;
  end;
  mEstimate.Reliable := False;
  mJson := TInterfaceChanges.EstimateToJson(mEstimate);
  try
    Assert.IsNull(mJson.GetValue('milliseconds'), 'bei großer Streuung keine Sekunden');
  finally
    mJson.Free;
  end;
end;

procedure TInterfaceChangeTests.SignatureOfLargeUnitIsFast;
var
  mBody, mText: string;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  // Das Speichern darf nicht spürbar bremsen: eine Unit mit rund 5000 Zeilen in unter einer halben Sekunde.
  mBody := '';
  for mIndex := 1 to 1000 do
  begin
    mBody := mBody + 'procedure P' + IntToStr(mIndex) + ';'#13#10'begin'#13#10'  Writeln(' + IntToStr(mIndex) +
      ');'#13#10'  // x'#13#10'end;'#13#10;
  end;
  mText := 'unit U;'#13#10'interface'#13#10'procedure Run;'#13#10'implementation'#13#10 + mBody + 'end.';
  mWatch := TStopwatch.StartNew;
  Assert.AreNotEqual('', TInterfaceChanges.Signature(mText));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 500, 'Signatur dauerte ' + IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

initialization
  TDUnitX.RegisterTestFixture(TInterfaceChangeTests);

end.
