unit Atlas.IDE.Tests.Testing.Internals.BisectGroup.Tests;

// Tests der Bausteine der Suche nach dem Verursacher (#2400) ohne IDE: Mengen von Testnamen (eindeutig, in gleich große
// Teile, ohne Teilmenge, Schlüssel, Zahl der Halbierungen) und die Suche nach der kleinsten Gruppe (ddmin) mit
// Gegenprobe gegen ein Orakel.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBisectSetsTests = class
  public
    [Test]
    procedure UniqueKeepsTheOrderAndDropsDuplicatesAndExcluded;
    [Test]
    procedure ChunksAreEvenAndCoverTheSet;
    [Test]
    procedure WithoutRemovesThePart;
    [Test]
    procedure KeysDifferForDifferentSetsAndOrders;
    [Test]
    procedure HalvingsAreTheCeilingOfLog2;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBisectGroupTests = class
  public
    [Test]
    procedure FindsAPairAndConfirmsIt;
    [Test]
    procedure SingleCandidateEndsAsCulpritWithoutConfirmation;
    [Test]
    procedure FailedConfirmationIsUnstable;
    [Test]
    procedure KnownResultsAreNotRunAgain;
    [Test]
    procedure ConfirmationRunsTheGroupItself;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Tests.Lists,
  Atlas.IDE.Tests.Testing.Internals.BisectGroup;

function Names(ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to ACount do
  begin
    Result := Result + [Format('T%.2d', [mIndex])];
  end;
end;

function Joined(const ANames: TArray<string>): string;
begin
  Result := string.Join(',', ANames);
end;

{ TAtlasBisectSetsTests }

procedure TAtlasBisectSetsTests.UniqueKeepsTheOrderAndDropsDuplicatesAndExcluded;
begin
  Assert.AreEqual('b,a,c', Joined(TAtlasBisectSets.Unique(TArray<string>.Create('b', 'a', 'b', 'x', 'c', 'a'),
    TArray<string>.Create('x'))));
  Assert.AreEqual('', Joined(TAtlasBisectSets.Unique(nil, nil)));
end;

procedure TAtlasBisectSetsTests.ChunksAreEvenAndCoverTheSet;
var
  mAll, mJoined, mPart: TArray<string>;
  mIndex, mMin, mMax: Integer;
begin
  mAll := Names(11);
  mJoined := nil;
  mMin := MaxInt;
  mMax := 0;
  for mIndex := 0 to 3 do
  begin
    mPart := TAtlasBisectSets.Chunk(mAll, 4, mIndex);
    mJoined := mJoined + mPart;
    if Length(mPart) < mMin then
    begin
      mMin := Length(mPart);
    end;
    if Length(mPart) > mMax then
    begin
      mMax := Length(mPart);
    end;
  end;
  Assert.AreEqual(Joined(mAll), Joined(mJoined), 'die Teile ergeben die Menge in ihrer Reihenfolge');
  Assert.IsTrue(mMax - mMin <= 1, 'die Teile sind gleich groß');
  Assert.AreEqual('T01,T02,T03', Joined(TAtlasBisectSets.Chunk(mAll, 4, 0)), 'die ersten Teile sind die größeren');
  Assert.AreEqual('T10,T11', Joined(TAtlasBisectSets.Chunk(mAll, 4, 3)));
end;

procedure TAtlasBisectSetsTests.WithoutRemovesThePart;
begin
  Assert.AreEqual('T01,T04', Joined(TAtlasBisectSets.Without(Names(4), TArray<string>.Create('T03', 'T02'))));
end;

procedure TAtlasBisectSetsTests.KeysDifferForDifferentSetsAndOrders;
begin
  Assert.AreNotEqual(TAtlasBisectSets.KeyOf(TArray<string>.Create('ab', 'c')),
    TAtlasBisectSets.KeyOf(TArray<string>.Create('a', 'bc')), 'Zusammenschieben ergibt keinen gleichen Schlüssel');
  Assert.AreEqual(TAtlasBisectSets.KeyOf(Names(3)), TAtlasBisectSets.KeyOf(Names(3)));
end;

procedure TAtlasBisectSetsTests.HalvingsAreTheCeilingOfLog2;
begin
  Assert.AreEqual(0, TAtlasBisectSets.HalvingsOf(0));
  Assert.AreEqual(0, TAtlasBisectSets.HalvingsOf(1));
  Assert.AreEqual(1, TAtlasBisectSets.HalvingsOf(2));
  Assert.AreEqual(2, TAtlasBisectSets.HalvingsOf(3));
  Assert.AreEqual(2, TAtlasBisectSets.HalvingsOf(4));
  Assert.AreEqual(11, TAtlasBisectSets.HalvingsOf(2000));
end;

{ TAtlasBisectGroupTests }

procedure TAtlasBisectGroupTests.FindsAPairAndConfirmsIt;
var
  mResults: TDictionary<string, Boolean>;
  mGroup: TAtlasBisectGroup;
  mSet: TArray<string>;
  mRuns: Integer;
  mConfirmed: Boolean;
begin
  mResults := TDictionary<string, Boolean>.Create;
  mGroup := TAtlasBisectGroup.Create(mResults, Names(8));
  try
    mRuns := 0;
    mConfirmed := False;
    while mGroup.Next(mSet) do
    begin
      Inc(mRuns);
      mConfirmed := mGroup.Confirming;
      mGroup.Report(TTestLists.Contains(mSet, 'T02') and TTestLists.Contains(mSet, 'T07'));
      Assert.IsTrue(mRuns < 100, 'die Suche endet');
    end;
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Group), Ord(mGroup.Outcome));
    Assert.AreEqual('T02,T07', Joined(mGroup.Culprits));
    Assert.IsTrue(mConfirmed, 'der letzte Lauf ist die Gegenprobe');
  finally
    mGroup.Free;
    mResults.Free;
  end;
end;

procedure TAtlasBisectGroupTests.SingleCandidateEndsAsCulpritWithoutConfirmation;
var
  mResults: TDictionary<string, Boolean>;
  mGroup: TAtlasBisectGroup;
  mSet: TArray<string>;
begin
  mResults := TDictionary<string, Boolean>.Create;
  mGroup := TAtlasBisectGroup.Create(mResults, Names(1));
  try
    Assert.IsFalse(mGroup.Next(mSet));
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Culprit), Ord(mGroup.Outcome));
    Assert.AreEqual('T01', Joined(mGroup.Culprits));
  finally
    mGroup.Free;
    mResults.Free;
  end;
end;

procedure TAtlasBisectGroupTests.FailedConfirmationIsUnstable;
var
  mResults: TDictionary<string, Boolean>;
  mGroup: TAtlasBisectGroup;
  mSet: TArray<string>;
  mRuns: Integer;
begin
  mResults := TDictionary<string, Boolean>.Create;
  mGroup := TAtlasBisectGroup.Create(mResults, Names(6));
  try
    mRuns := 0;
    while mGroup.Next(mSet) do
    begin
      Inc(mRuns);
      // Die Gegenprobe kommt grün zurück.
      mGroup.Report(TTestLists.Contains(mSet, 'T01') and TTestLists.Contains(mSet, 'T05') and not mGroup.Confirming);
      Assert.IsTrue(mRuns < 100, 'die Suche endet');
    end;
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Unstable), Ord(mGroup.Outcome));
    Assert.AreEqual('T01,T05', Joined(mGroup.Culprits), 'die gefundene Gruppe bleibt sichtbar');
  finally
    mGroup.Free;
    mResults.Free;
  end;
end;

procedure TAtlasBisectGroupTests.KnownResultsAreNotRunAgain;
var
  mResults: TDictionary<string, Boolean>;
  mGroup: TAtlasBisectGroup;
  mSet: TArray<string>;
  mLog: string;
begin
  mResults := TDictionary<string, Boolean>.Create;
  // Die Hälften der Menge sind schon bekannt (aus den Schritten davor): beide grün.
  mResults.Add(TAtlasBisectSets.KeyOf(TArray<string>.Create('T01', 'T02')), False);
  mResults.Add(TAtlasBisectSets.KeyOf(TArray<string>.Create('T03', 'T04')), False);
  mGroup := TAtlasBisectGroup.Create(mResults, Names(4));
  try
    mLog := '';
    while mGroup.Next(mSet) do
    begin
      mLog := mLog + '<' + Joined(mSet) + '>';
      mGroup.Report(TTestLists.Contains(mSet, 'T01') and TTestLists.Contains(mSet, 'T03'));
      Assert.IsTrue(Length(mLog) < 1000, 'die Suche endet');
    end;
    Assert.IsFalse(mLog.Contains('<T01,T02>'), 'bekanntes Ergebnis wird nicht noch einmal gelaufen');
    Assert.IsFalse(mLog.Contains('<T03,T04>'), 'bekanntes Ergebnis wird nicht noch einmal gelaufen');
    Assert.AreEqual('T01,T03', Joined(mGroup.Culprits));
  finally
    mGroup.Free;
    mResults.Free;
  end;
end;

procedure TAtlasBisectGroupTests.ConfirmationRunsTheGroupItself;
var
  mResults: TDictionary<string, Boolean>;
  mGroup: TAtlasBisectGroup;
  mSet, mLast: TArray<string>;
begin
  mResults := TDictionary<string, Boolean>.Create;
  mGroup := TAtlasBisectGroup.Create(mResults, Names(5));
  try
    mLast := nil;
    while mGroup.Next(mSet) do
    begin
      mLast := mSet;
      mGroup.Report(TTestLists.Contains(mSet, 'T02') and TTestLists.Contains(mSet, 'T04'));
    end;
    Assert.AreEqual(Joined(mGroup.Culprits), Joined(mLast), 'die Gegenprobe läuft genau die Gruppe');
  finally
    mGroup.Free;
    mResults.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBisectSetsTests);
  TDUnitX.RegisterTestFixture(TAtlasBisectGroupTests);

end.
