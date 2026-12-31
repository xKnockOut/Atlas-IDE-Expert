unit Atlas.IDE.Build.Framework.BuildReport.Internals.FollowUps.Tests;

// Folgefehler erkennen (#560): der erste Fehler einer Datei ist eine Ursache; spätere Fehler derselben Routine, die
// typischen Folgen eines Syntaxfehlers (E2029, E2066, E2033) und F2063 („Unit kann nicht kompiliert werden“) sind
// Folgefehler; unabhängige Fehler in anderen Routinen bleiben beide Ursachen.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Internals.FollowUps;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasFollowUpsTests = class
  private
    /// <summary>Routinen beginnen in Zeile 5, 15 und 25; davor gehört nichts zu einer Routine.</summary>
    function Routines: TAtlasRoutineStart;
    function Item(ASeverity: TAtlasCompilerSeverity; const AFileName: string; ALine: Integer;
      const ACode, AText: string): TAtlasReportItem;
    function Err(const AFileName: string; ALine: Integer; const ACode: string): TAtlasReportItem;
  public
    [Test]
    procedure FirstErrorIsACause;
    [Test]
    procedure LaterErrorInTheSameRoutineIsAFollowUp;
    [Test]
    procedure FollowUpNamesItsCause;
    [Test]
    procedure ErrorsInDifferentRoutinesAreBothCauses;
    [Test]
    procedure MissingEndMakesTheNextRoutineErrorAFollowUp;
    [Test]
    procedure OtherErrorAfterMissingEndStaysACause;
    [Test]
    procedure WithoutRoutineLookupOnlyTheNumberCounts;
    [Test]
    procedure WithoutRoutineLookupPlainErrorsStayCauses;
    [Test]
    procedure WarningsAndHintsAreNeverFollowUps;
    [Test]
    procedure ErrorsOfOtherFilesAreIndependent;
    [Test]
    procedure OrderOfTheItemsStays;
    [Test]
    procedure EarlierLineIsTheCauseEvenWhenListedLater;
    [Test]
    procedure MarkResetsStaleFlags;
    [Test]
    procedure NotCompiledFollowsTheErrorOfTheNamedUnit;
    [Test]
    procedure NotCompiledChainPointsToTheRootCause;
    [Test]
    procedure NotCompiledLoopStaysUnchanged;
    [Test]
    procedure NotCompiledWithoutKnownUnitStaysACause;
    [Test]
    procedure UnitOfNoticeTakesTheNameInQuotes;
    [Test]
    procedure UnitOfNoticeWithoutQuotesIsEmpty;
    [Test]
    procedure TypicalCodesIgnoreCase;
    [Test]
    procedure OnlyStructureErrorsBreakTheUnit;
    [Test]
    procedure EmptyListIsFine;
  end;

implementation

const
  cUnitA = 'C:\P\Src\A.pas';
  cUnitB = 'C:\P\Src\B.pas';
  cUnitC = 'C:\P\Src\C.pas';

{ TAtlasFollowUpsTests }

function TAtlasFollowUpsTests.Routines: TAtlasRoutineStart;
begin
  Result :=
    function(const AFileName: string; ALine: Integer): Integer
    begin
      Result := 0;
      if ALine >= 25 then
      begin
        Result := 25;
      end
      else if ALine >= 15 then
      begin
        Result := 15;
      end
      else if ALine >= 5 then
      begin
        Result := 5;
      end;
    end;
end;

function TAtlasFollowUpsTests.Item(ASeverity: TAtlasCompilerSeverity; const AFileName: string; ALine: Integer;
  const ACode, AText: string): TAtlasReportItem;
begin
  Result := Default(TAtlasReportItem);
  Result.Message.Severity := ASeverity;
  Result.Message.FileName := AFileName;
  Result.Message.Line := ALine;
  Result.Message.Column := 1;
  Result.Message.Code := ACode;
  Result.Message.Text := AText;
end;

function TAtlasFollowUpsTests.Err(const AFileName: string; ALine: Integer; const ACode: string): TAtlasReportItem;
begin
  Result := Item(TAtlasCompilerSeverity.Error, AFileName, ALine, ACode, 'Fehler');
end;

procedure TAtlasFollowUpsTests.FirstErrorIsACause;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 8, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
end;

procedure TAtlasFollowUpsTests.LaterErrorInTheSameRoutineIsAFollowUp;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 8, 'E2003'), Err(cUnitA, 11, 'E2010'),
    Err(cUnitA, 13, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp, 'Ursache');
  Assert.IsTrue(mItems[1].FollowUp.IsFollowUp);
  Assert.IsTrue(mItems[2].FollowUp.IsFollowUp);
end;

procedure TAtlasFollowUpsTests.FollowUpNamesItsCause;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 8, 'E2066'), Err(cUnitA, 11, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.AreEqual(cUnitA, mItems[1].FollowUp.CauseFile);
  Assert.AreEqual(8, mItems[1].FollowUp.CauseLine);
  Assert.AreEqual('E2066', mItems[1].FollowUp.CauseCode);
end;

procedure TAtlasFollowUpsTests.ErrorsInDifferentRoutinesAreBothCauses;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 8, 'E2003'), Err(cUnitA, 30, 'E2010'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[1].FollowUp.IsFollowUp, 'andere Routine, andere Ursache');
end;

procedure TAtlasFollowUpsTests.MissingEndMakesTheNextRoutineErrorAFollowUp;
var
  mItems: TArray<TAtlasReportItem>;
begin
  // Fehlendes end; in der Routine ab Zeile 5: E2066 dort, E2029 an der nächsten Routine (Zeile 15).
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 9, 'E2066'), Err(cUnitA, 15, 'E2029'),
    Err(cUnitA, 40, 'E2033'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsTrue(mItems[1].FollowUp.IsFollowUp, 'E2029 nach E2066');
  Assert.IsTrue(mItems[2].FollowUp.IsFollowUp, 'E2033 weiter unten');
  Assert.AreEqual(9, mItems[2].FollowUp.CauseLine);
end;

procedure TAtlasFollowUpsTests.OtherErrorAfterMissingEndStaysACause;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 9, 'E2066'), Err(cUnitA, 15, 'E2029'),
    Err(cUnitA, 18, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsTrue(mItems[1].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[2].FollowUp.IsFollowUp, 'E2003 in der nächsten Routine ist unabhängig');
end;

procedure TAtlasFollowUpsTests.WithoutRoutineLookupOnlyTheNumberCounts;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 9, 'E2066'), Err(cUnitA, 15, 'E2029'));
  TAtlasFollowUps.Mark(mItems, nil);
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsTrue(mItems[1].FollowUp.IsFollowUp);
end;

procedure TAtlasFollowUpsTests.WithoutRoutineLookupPlainErrorsStayCauses;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 9, 'E2003'), Err(cUnitA, 10, 'E2003'));
  TAtlasFollowUps.Mark(mItems, nil);
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[1].FollowUp.IsFollowUp, 'ohne Routine kein Beweis');
end;

procedure TAtlasFollowUpsTests.WarningsAndHintsAreNeverFollowUps;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 8, 'E2003'),
    Item(TAtlasCompilerSeverity.Warning, cUnitA, 10, 'W1036', 'Variable'),
    Item(TAtlasCompilerSeverity.Hint, cUnitA, 11, 'H2164', 'Nie benutzt'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[1].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[2].FollowUp.IsFollowUp);
end;

procedure TAtlasFollowUpsTests.ErrorsOfOtherFilesAreIndependent;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 8, 'E2003'), Err(cUnitB, 9, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[1].FollowUp.IsFollowUp, 'gleiche Routinenummer, andere Datei');
end;

procedure TAtlasFollowUpsTests.OrderOfTheItemsStays;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitB, 30, 'E2003'), Err(cUnitA, 8, 'E2003'),
    Err(cUnitA, 11, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.AreEqual(cUnitB, mItems[0].Message.FileName);
  Assert.AreEqual(8, mItems[1].Message.Line);
  Assert.AreEqual(11, mItems[2].Message.Line);
end;

procedure TAtlasFollowUpsTests.EarlierLineIsTheCauseEvenWhenListedLater;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 12, 'E2003'), Err(cUnitA, 9, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsTrue(mItems[0].FollowUp.IsFollowUp, 'Zeile 12 folgt Zeile 9');
  Assert.IsFalse(mItems[1].FollowUp.IsFollowUp);
end;

procedure TAtlasFollowUpsTests.MarkResetsStaleFlags;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitA, 8, 'E2003'));
  mItems[0].FollowUp.IsFollowUp := True;
  mItems[0].FollowUp.CauseLine := 99;
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.AreEqual(0, mItems[0].FollowUp.CauseLine);
end;

procedure TAtlasFollowUpsTests.NotCompiledFollowsTheErrorOfTheNamedUnit;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(Err(cUnitB, 8, 'E2003'),
    Item(TAtlasCompilerSeverity.Fatal, cUnitA, 3, 'F2063',
    'Verwendete Unit ''' + cUnitB + ''' kann nicht kompiliert werden'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsTrue(mItems[1].FollowUp.IsFollowUp);
  Assert.AreEqual(cUnitB, mItems[1].FollowUp.CauseFile);
  Assert.AreEqual(8, mItems[1].FollowUp.CauseLine);
end;

procedure TAtlasFollowUpsTests.NotCompiledChainPointsToTheRootCause;
var
  mItems: TArray<TAtlasReportItem>;
begin
  // A benutzt B, B benutzt C, C hat den Fehler.
  mItems := TArray<TAtlasReportItem>.Create(
    Item(TAtlasCompilerSeverity.Fatal, cUnitA, 3, 'F2063', 'Verwendete Unit ''B.pas'' kann nicht kompiliert werden'),
    Item(TAtlasCompilerSeverity.Fatal, cUnitB, 3, 'F2063', 'Verwendete Unit ''C.pas'' kann nicht kompiliert werden'),
    Err(cUnitC, 8, 'E2003'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsTrue(mItems[0].FollowUp.IsFollowUp);
  Assert.IsTrue(mItems[1].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[2].FollowUp.IsFollowUp);
  Assert.AreEqual(cUnitC, mItems[0].FollowUp.CauseFile, 'die Wurzel, nicht die Zwischenstufe');
  Assert.AreEqual(8, mItems[0].FollowUp.CauseLine);
  Assert.AreEqual('E2003', mItems[0].FollowUp.CauseCode);
end;

procedure TAtlasFollowUpsTests.NotCompiledLoopStaysUnchanged;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(
    Item(TAtlasCompilerSeverity.Fatal, cUnitA, 3, 'F2063', 'Verwendete Unit ''B.pas'' kann nicht kompiliert werden'),
    Item(TAtlasCompilerSeverity.Fatal, cUnitB, 3, 'F2063', 'Verwendete Unit ''A.pas'' kann nicht kompiliert werden'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[1].FollowUp.IsFollowUp);
end;

procedure TAtlasFollowUpsTests.NotCompiledWithoutKnownUnitStaysACause;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := TArray<TAtlasReportItem>.Create(
    Item(TAtlasCompilerSeverity.Fatal, cUnitA, 3, 'F2063',
    'Verwendete Unit ''Fremd.pas'' kann nicht kompiliert werden'),
    Item(TAtlasCompilerSeverity.Fatal, cUnitB, 3, 'F2063', 'ohne Name'));
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.IsFalse(mItems[0].FollowUp.IsFollowUp);
  Assert.IsFalse(mItems[1].FollowUp.IsFollowUp);
end;

procedure TAtlasFollowUpsTests.UnitOfNoticeTakesTheNameInQuotes;
begin
  Assert.AreEqual('b', TAtlasFollowUps.UnitOfNotice('Verwendete Unit ''C:\P\Src\B.pas'' kann nicht kompiliert werden'));
  Assert.AreEqual('b', TAtlasFollowUps.UnitOfNotice('Used unit ''src/B.PAS'' cannot be compiled'));
  Assert.AreEqual('data.main', TAtlasFollowUps.UnitOfNotice('Unit ''Data.Main'' fehlt'));
end;

procedure TAtlasFollowUpsTests.UnitOfNoticeWithoutQuotesIsEmpty;
begin
  Assert.AreEqual('', TAtlasFollowUps.UnitOfNotice('kein Name'));
  Assert.AreEqual('', TAtlasFollowUps.UnitOfNotice('nur ''ein Hochkomma'));
  Assert.AreEqual('', TAtlasFollowUps.UnitOfNotice(''));
end;

procedure TAtlasFollowUpsTests.TypicalCodesIgnoreCase;
begin
  Assert.IsTrue(TAtlasFollowUps.IsTypicalFollowUp('E2029'));
  Assert.IsTrue(TAtlasFollowUps.IsTypicalFollowUp('e2066'));
  Assert.IsTrue(TAtlasFollowUps.IsTypicalFollowUp('E2033'));
  Assert.IsFalse(TAtlasFollowUps.IsTypicalFollowUp('E2003'));
  Assert.IsFalse(TAtlasFollowUps.IsTypicalFollowUp(''));
end;

procedure TAtlasFollowUpsTests.OnlyStructureErrorsBreakTheUnit;
begin
  Assert.IsTrue(TAtlasFollowUps.BreaksStructure('E2029'));
  Assert.IsTrue(TAtlasFollowUps.BreaksStructure('E2066'));
  Assert.IsFalse(TAtlasFollowUps.BreaksStructure('E2033'), 'Typenfehler zerstört nicht den Aufbau');
  Assert.IsFalse(TAtlasFollowUps.BreaksStructure('E2003'));
end;

procedure TAtlasFollowUpsTests.EmptyListIsFine;
var
  mItems: TArray<TAtlasReportItem>;
begin
  mItems := nil;
  TAtlasFollowUps.Mark(mItems, Routines());
  Assert.AreEqual(0, Integer(Length(mItems)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFollowUpsTests);

end.
