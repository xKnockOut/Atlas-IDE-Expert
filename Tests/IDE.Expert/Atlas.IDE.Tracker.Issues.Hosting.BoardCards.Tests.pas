unit Atlas.IDE.Tracker.Issues.Hosting.BoardCards.Tests;

// Darstellung der Karten im Board (#1272): Kürzel, Prioritätsstufen, Karten einer Spalte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardCardsTests = class
  public
    [Test]
    procedure InitialsFromNames;
    [Test]
    procedure PriorityLevels;
    [Test]
    procedure ColumnCardsKeepOrderOfVisible;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardCards;

{ TAtlasBoardCardsTests }

procedure TAtlasBoardCardsTests.InitialsFromNames;
begin
  Assert.AreEqual('MB', TAtlasBoardCards.Initials('Marco Bähring'));
  Assert.AreEqual('AN', TAtlasBoardCards.Initials('anna'));
  Assert.AreEqual('MB', TAtlasBoardCards.Initials('marco.baehring'));
  Assert.AreEqual('MB', TAtlasBoardCards.Initials('Marco B. (mb)'));
  Assert.AreEqual('ÄS', TAtlasBoardCards.Initials('Ärzte Schmidt'));
  Assert.AreEqual('', TAtlasBoardCards.Initials('  '));
end;

procedure TAtlasBoardCardsTests.PriorityLevels;
begin
  Assert.AreEqual(TAtlasBoardCards.cPriorityCritical, TAtlasBoardCards.PriorityLevel('Kritisch'));
  Assert.AreEqual(TAtlasBoardCards.cPriorityCritical, TAtlasBoardCards.PriorityLevel('Show-stopper'));
  Assert.AreEqual(TAtlasBoardCards.cPriorityHigh, TAtlasBoardCards.PriorityLevel('major'));
  Assert.AreEqual(TAtlasBoardCards.cPriorityHigh, TAtlasBoardCards.PriorityLevel('priority:high'));
  Assert.AreEqual(TAtlasBoardCards.cPriorityNormal, TAtlasBoardCards.PriorityLevel('P2'));
  Assert.AreEqual(TAtlasBoardCards.cPriorityLow, TAtlasBoardCards.PriorityLevel('Niedrig'));
  Assert.AreEqual(0, TAtlasBoardCards.PriorityLevel('Irgendwas'));
end;

procedure TAtlasBoardCardsTests.ColumnCardsKeepOrderOfVisible;
var
  mSnapshot: TAtlasBoardSnapshot;
  mCards: TArray<Integer>;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  mSnapshot.Columns := [TAtlasBoardColumn.Create('Offen', TArray<string>.Create('Offen'), '', False),
    TAtlasBoardColumn.Create('In Arbeit', TArray<string>.Create('In Arbeit'), '', False)];
  SetLength(mSnapshot.Cards, 3);
  mSnapshot.Cards[0].State := 'In Arbeit';
  mSnapshot.Cards[1].State := 'Offen';
  mSnapshot.Cards[2].State := 'In Arbeit';
  mCards := TAtlasBoardCards.ColumnCards(mSnapshot, TArray<Integer>.Create(2, 1, 0), 1);
  Assert.AreEqual(Integer(2), Integer(Length(mCards)));
  Assert.AreEqual(2, mCards[0]);
  Assert.AreEqual(0, mCards[1]);
  mCards := TAtlasBoardCards.ColumnCards(mSnapshot, TArray<Integer>.Create(2), 0);
  Assert.AreEqual(Integer(0), Integer(Length(mCards)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBoardCardsTests);

end.
