unit Atlas.Common.Architecture.UnitSplit.Batch.Tests;

// Tests der Stapel-Aufteilung (#3851, Stufe C): Auswahl der Units über der Grenze, Ablauf nacheinander mit
// Abbruch nur der Unit, die scheitert, und der Bericht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Architecture.UnitSplit.Batch;

type
  [TestFixture]
  TUnitSplitBatchTests = class
  private
    FSaved: TTextLanguage;
    FUnits: TArray<TUnitSplitBatchUnit>;
    procedure AddUnit(const AName: string; ALines: Integer);
    function StepOf(const AUnit: TUnitSplitBatchUnit): TUnitSplitBatchStep;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CandidatesAreOverTheLimitLargestFirst;
    [Test]
    procedure FailingUnitDoesNotStopTheOthers;
    [Test]
    procedure LimitCutsTheRunAndCountsTheRest;
    [Test]
    procedure MarkdownListsStepsAndTotals;
  end;

implementation

uses
  System.SysUtils;

{ TUnitSplitBatchTests }

procedure TUnitSplitBatchTests.Setup;
begin
  FSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  FUnits := nil;
end;

procedure TUnitSplitBatchTests.TearDown;
begin
  FUnits := nil;
  TAtlasLocale.Use(FSaved);
end;

procedure TUnitSplitBatchTests.AddUnit(const AName: string; ALines: Integer);
var
  mUnit: TUnitSplitBatchUnit;
begin
  mUnit.UnitName := AName;
  mUnit.FileName := AName + '.pas';
  mUnit.Lines := ALines;
  FUnits := FUnits + [mUnit];
end;

function TUnitSplitBatchTests.StepOf(const AUnit: TUnitSplitBatchUnit): TUnitSplitBatchStep;
begin
  Result := Default(TUnitSplitBatchStep);
  Result.Source := AUnit;
  if AUnit.UnitName = 'Bad' then
  begin
    raise Exception.Create('Zyklus im interface');
  end;
  if AUnit.UnitName = 'Flat' then
  begin
    Result.State := TUnitSplitBatchState.NotSplittable;
    Exit;
  end;
  Result.State := TUnitSplitBatchState.Applied;
  Result.Groups := 3;
end;

procedure TUnitSplitBatchTests.CandidatesAreOverTheLimitLargestFirst;
var
  mAnswer: TArray<TUnitSplitBatchUnit>;
begin
  AddUnit('Small', 100);
  AddUnit('Edge', 2000);
  AddUnit('B', 2500);
  AddUnit('A', 2500);
  AddUnit('Huge', 4000);
  mAnswer := TUnitSplitBatch.Candidates(FUnits, 2000);
  Assert.AreEqual(3, Integer(Length(mAnswer)));
  Assert.AreEqual('Huge', mAnswer[0].UnitName);
  Assert.AreEqual('A', mAnswer[1].UnitName, 'bei gleicher Größe nach Name');
  Assert.AreEqual('B', mAnswer[2].UnitName);
end;

procedure TUnitSplitBatchTests.FailingUnitDoesNotStopTheOthers;
var
  mSteps: TArray<TUnitSplitBatchStep>;
  mRest: Integer;
begin
  AddUnit('First', 3000);
  AddUnit('Bad', 2900);
  AddUnit('Last', 2800);
  mSteps := TUnitSplitBatch.Run(FUnits, 10, StepOf, mRest);
  Assert.AreEqual(3, Integer(Length(mSteps)));
  Assert.AreEqual(Ord(TUnitSplitBatchState.Applied), Ord(mSteps[0].State));
  Assert.AreEqual(Ord(TUnitSplitBatchState.Failed), Ord(mSteps[1].State));
  Assert.AreEqual('Zyklus im interface', mSteps[1].Message);
  Assert.AreEqual(Ord(TUnitSplitBatchState.Applied), Ord(mSteps[2].State), 'die übrigen laufen weiter');
  Assert.AreEqual(0, mRest);
end;

procedure TUnitSplitBatchTests.LimitCutsTheRunAndCountsTheRest;
var
  mSteps: TArray<TUnitSplitBatchStep>;
  mRest: Integer;
begin
  AddUnit('A', 3000);
  AddUnit('B', 2900);
  AddUnit('C', 2800);
  mSteps := TUnitSplitBatch.Run(FUnits, 2, StepOf, mRest);
  Assert.AreEqual(2, Integer(Length(mSteps)));
  Assert.AreEqual(1, mRest);
end;

procedure TUnitSplitBatchTests.MarkdownListsStepsAndTotals;
var
  mSteps: TArray<TUnitSplitBatchStep>;
  mRest: Integer;
  mText: string;
begin
  AddUnit('First', 3000);
  AddUnit('Bad', 2900);
  AddUnit('Flat', 2800);
  mSteps := TUnitSplitBatch.Run(FUnits, 10, StepOf, mRest);
  mText := TUnitSplitBatch.Markdown(mSteps, 2000, mRest);
  Assert.IsTrue(mText.Contains('| First | 3000 | 3 | geteilt |'), mText);
  Assert.IsTrue(mText.Contains('| Bad | 2900 |  | gescheitert: Zyklus im interface |'), mText);
  Assert.IsTrue(mText.Contains('| Flat | 2800 |  | nicht teilbar |'), mText);
  Assert.IsTrue(mText.Contains('1 geteilt, 1 gescheitert, 1 nicht teilbar'), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSplitBatchTests);

end.
