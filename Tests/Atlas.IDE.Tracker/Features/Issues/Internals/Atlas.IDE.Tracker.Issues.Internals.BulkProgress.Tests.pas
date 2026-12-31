/// <summary>Tests zum Stand eines laufenden Befehls (#3804): begonnen, fertig, angehalten.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.BulkProgress.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.BulkProgress;

type
  /// <summary>Was über jedes Issue bekannt ist, wenn der Lauf mittendrin endet.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBulkProgressTests = class
  private
    /// <summary>Prüfling.</summary>
    FProgress: TAtlasBulkProgress;
    /// <summary>Ergebnisse als „Kennung=Zahl“, mit Komma getrennt; die Zahl ist der Rang in TAtlasBulkOutcome.
    /// </summary>
    function Outcomes: string;
  public
    /// <summary>Stand mit drei Issues.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stand freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vor dem ersten Issue ist keines begonnen.</summary>
    [Test]
    procedure NothingBegun;
    /// <summary>Ein begonnenes Issue ohne Ergebnis ist unklar, die übrigen bleiben offen.</summary>
    [Test]
    procedure BegunWithoutResultIsUnclear;
    /// <summary>Mit Ergebnis gilt dieses.</summary>
    [Test]
    procedure ResultsCount;
    /// <summary>Nach dem Anhalten beginnt kein weiteres.</summary>
    [Test]
    procedure HaltStopsTheNext;
    /// <summary>Ein neuer Lauf beginnt von vorn.</summary>
    [Test]
    procedure StartForgetsTheOldRun;
    /// <summary>Mehr als vorhanden beginnt nicht; die Antwort ist eine eigene Kopie.</summary>
    [Test]
    procedure EndOfListAndOwnCopy;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

{ TAtlasBulkProgressTests }

procedure TAtlasBulkProgressTests.Setup;
begin
  FProgress := TAtlasBulkProgress.Create;
  FProgress.Start(TArray<string>.Create('A-1', 'A-2', 'A-3'));
end;

procedure TAtlasBulkProgressTests.TearDown;
begin
  FProgress.Free;
  FProgress := nil;
end;

function TAtlasBulkProgressTests.Outcomes: string;
var
  mItems: TArray<TAtlasBulkItem>;
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mItems := FProgress.Items;
  mParts := nil;
  SetLength(mParts, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    mParts[mIndex] := Format('%s=%d', [mItems[mIndex].Key, Ord(mItems[mIndex].Outcome)]);
  end;
  Result := string.Join(',', mParts);
end;

procedure TAtlasBulkProgressTests.NothingBegun;
begin
  Assert.AreEqual('A-1=0,A-2=0,A-3=0', Outcomes);
end;

procedure TAtlasBulkProgressTests.BegunWithoutResultIsUnclear;
begin
  Assert.IsTrue(FProgress.Next);
  Assert.AreEqual('A-1=3,A-2=0,A-3=0', Outcomes);
end;

procedure TAtlasBulkProgressTests.ResultsCount;
begin
  FProgress.Next;
  FProgress.Take(0, TAtlasBulkItem.Unsent('A-1', TAtlasTrackerWriteResult.Ok));
  FProgress.Next;
  Assert.AreEqual('A-1=1,A-2=3,A-3=0', Outcomes);
end;

procedure TAtlasBulkProgressTests.HaltStopsTheNext;
begin
  FProgress.Next;
  FProgress.Take(0, TAtlasBulkItem.Unsent('A-1', TAtlasTrackerWriteResult.Ok));
  FProgress.Halt;
  Assert.IsFalse(FProgress.Next);
  Assert.AreEqual('A-1=1,A-2=0,A-3=0', Outcomes);
end;

procedure TAtlasBulkProgressTests.StartForgetsTheOldRun;
begin
  FProgress.Next;
  FProgress.Halt;
  FProgress.Start(TArray<string>.Create('B-1', 'B-2'));
  Assert.AreEqual('B-1=0,B-2=0', Outcomes);
  Assert.IsTrue(FProgress.Next);
end;

procedure TAtlasBulkProgressTests.EndOfListAndOwnCopy;
var
  mItems: TArray<TAtlasBulkItem>;
begin
  FProgress.Start(TArray<string>.Create('A-1'));
  Assert.IsTrue(FProgress.Next);
  Assert.IsFalse(FProgress.Next, 'nur ein Issue');
  mItems := FProgress.Items;
  mItems[0].Key := 'X';
  Assert.AreEqual('A-1=3', Outcomes);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkProgressTests);

end.
