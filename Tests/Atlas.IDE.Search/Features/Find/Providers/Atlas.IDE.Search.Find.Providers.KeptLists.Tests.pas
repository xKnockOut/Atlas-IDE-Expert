unit Atlas.IDE.Search.Find.Providers.KeptLists.Tests;

// Tests für die festgehaltenen Trefferlisten der Atlas-Suche (#2292): Mitschreiben der aktuellen Liste,
// Festhalten mit freiem Namen, Obergrenze (älteste fällt weg), 0 = aus, Kürzen, Entfernen und Leeren.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.Find.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchKeptListsTests = class
  private
    FLists: IAtlasSearchKeptLists;
    procedure Fill(const AText: string; AHits: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CurrentRecordsQueryAndLines;
    [Test]
    procedure KeepCopiesCurrentUnderBaseName;
    [Test]
    procedure KeepLeavesCurrentAlone;
    [Test]
    procedure SameBaseNameGetsNumber;
    [Test]
    procedure OldestDropsBeyondMax;
    [Test]
    procedure ZeroMaxTurnsKeepingOff;
    [Test]
    procedure NothingToKeepWithoutCurrent;
    [Test]
    procedure TrimDropsOldestFirst;
    [Test]
    procedure FindAndRemove;
    [Test]
    procedure ClearReturnsAllNames;
    [Test]
    procedure ListsCarryNoLines;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Search.Find.Providers.KeptLists;

procedure TAtlasSearchKeptListsTests.Setup;
begin
  FLists := TAtlasSearchKeptLists.Create;
end;

procedure TAtlasSearchKeptListsTests.TearDown;
begin
  FLists := nil;
end;

procedure TAtlasSearchKeptListsTests.Fill(const AText: string; AHits: Integer);
var
  mQuery: TAtlasSearchQuery;
  mIndex: Integer;
begin
  mQuery := Default(TAtlasSearchQuery);
  mQuery.Text := AText;
  mQuery.Scope := TAtlasSearchScope.ProjectGroup;
  FLists.BeginCurrent(mQuery);
  FLists.AddCurrent(TAtlasSearchListLine.Title('Atlas Search: ' + AText));
  for mIndex := 1 to AHits do
  begin
    FLists.AddCurrent(TAtlasSearchListLine.Hit('C:\P\U' + IntToStr(mIndex) + '.pas', AText, mIndex, 3, -1));
  end;
end;

procedure TAtlasSearchKeptListsTests.CurrentRecordsQueryAndLines;
var
  mCurrent: TAtlasSearchList;
  mHead: Integer;
begin
  Fill('Tahoma', 0);
  mHead := FLists.AddCurrent(TAtlasSearchListLine.Hit('C:\P\A.pas', 'TFoo.Bar · 1', 10, 1, -1));
  FLists.AddCurrent(TAtlasSearchListLine.Hit('C:\P\A.pas', 'Font.Name := ''Tahoma'';', 12, 15, mHead));
  mCurrent := FLists.Current;
  Assert.AreEqual('Tahoma', mCurrent.Query.Text);
  Assert.AreEqual(Ord(TAtlasSearchScope.ProjectGroup), Ord(mCurrent.Query.Scope));
  Assert.AreEqual(3, Integer(Length(mCurrent.Lines)));
  Assert.AreEqual(Ord(TAtlasSearchListLineKind.Title), Ord(mCurrent.Lines[0].Kind));
  Assert.AreEqual(1, mHead, 'Index der Kopfzeile');
  Assert.AreEqual(1, mCurrent.Lines[2].Parent);
  Assert.AreEqual(15, mCurrent.Lines[2].Column);
  // Eine neue Suche beginnt eine neue Liste.
  Fill('Arial', 1);
  Assert.AreEqual(2, Integer(Length(FLists.Current.Lines)));
end;

procedure TAtlasSearchKeptListsTests.KeepCopiesCurrentUnderBaseName;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Fill('Tahoma', 2);
  Assert.IsTrue(FLists.Keep('Atlas Search: Tahoma', 5, mKept, mDropped));
  Assert.AreEqual('Atlas Search: Tahoma', mKept.Name);
  Assert.AreEqual('Tahoma', mKept.Query.Text);
  Assert.AreEqual(3, Integer(Length(mKept.Lines)));
  Assert.AreEqual(0, Integer(Length(mDropped)));
  Assert.AreEqual(1, Integer(Length(FLists.Lists)));
end;

procedure TAtlasSearchKeptListsTests.KeepLeavesCurrentAlone;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Fill('Tahoma', 2);
  FLists.Keep('K', 5, mKept, mDropped);
  // Die nächste Suche ersetzt nur die aktuelle Liste, nicht die festgehaltene.
  Fill('Arial', 4);
  Assert.IsTrue(FLists.Find('K', mKept));
  Assert.AreEqual('Tahoma', mKept.Query.Text);
  Assert.AreEqual(3, Integer(Length(mKept.Lines)));
  Assert.AreEqual('Arial', FLists.Current.Query.Text);
end;

procedure TAtlasSearchKeptListsTests.SameBaseNameGetsNumber;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Fill('Tahoma', 1);
  FLists.Keep('Atlas Search: Tahoma', 5, mKept, mDropped);
  FLists.Keep('Atlas Search: Tahoma', 5, mKept, mDropped);
  Assert.AreEqual('Atlas Search: Tahoma (2)', mKept.Name);
  FLists.Keep('Atlas Search: Tahoma', 5, mKept, mDropped);
  Assert.AreEqual('Atlas Search: Tahoma (3)', mKept.Name);
end;

procedure TAtlasSearchKeptListsTests.OldestDropsBeyondMax;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
  mLists: TArray<TAtlasSearchList>;
begin
  Fill('A', 1);
  FLists.Keep('A', 2, mKept, mDropped);
  Fill('B', 1);
  FLists.Keep('B', 2, mKept, mDropped);
  Fill('C', 1);
  Assert.IsTrue(FLists.Keep('C', 2, mKept, mDropped));
  Assert.AreEqual(1, Integer(Length(mDropped)));
  Assert.AreEqual('A', mDropped[0]);
  mLists := FLists.Lists;
  Assert.AreEqual(2, Integer(Length(mLists)));
  Assert.AreEqual('B', mLists[0].Name, 'älteste zuerst');
  Assert.AreEqual('C', mLists[1].Name);
end;

procedure TAtlasSearchKeptListsTests.ZeroMaxTurnsKeepingOff;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Fill('A', 1);
  Assert.IsFalse(FLists.Keep('A', 0, mKept, mDropped));
  Assert.AreEqual(0, Integer(Length(FLists.Lists)));
end;

procedure TAtlasSearchKeptListsTests.NothingToKeepWithoutCurrent;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Assert.IsFalse(FLists.Keep('A', 5, mKept, mDropped), 'noch keine Liste');
  FLists.BeginCurrent(Default(TAtlasSearchQuery));
  Assert.IsFalse(FLists.Keep('A', 5, mKept, mDropped), 'Suche ohne Text');
end;

procedure TAtlasSearchKeptListsTests.TrimDropsOldestFirst;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Fill('A', 1);
  FLists.Keep('A', 5, mKept, mDropped);
  FLists.Keep('B', 5, mKept, mDropped);
  FLists.Keep('C', 5, mKept, mDropped);
  mDropped := FLists.Trim(1);
  Assert.AreEqual(2, Integer(Length(mDropped)));
  Assert.AreEqual('A', mDropped[0]);
  Assert.AreEqual('B', mDropped[1]);
  Assert.AreEqual('C', FLists.Lists[0].Name);
  Assert.AreEqual(0, Integer(Length(FLists.Trim(5))));
end;

procedure TAtlasSearchKeptListsTests.FindAndRemove;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Fill('A', 1);
  FLists.Keep('A', 5, mKept, mDropped);
  Assert.IsTrue(FLists.Find('a', mKept), 'Name ohne Groß-/Kleinschreibung wie die Gruppen der IDE');
  Assert.IsFalse(FLists.Find('B', mKept));
  Assert.IsTrue(FLists.Remove('A'));
  Assert.IsFalse(FLists.Remove('A'));
  Assert.AreEqual(0, Integer(Length(FLists.Lists)));
end;

procedure TAtlasSearchKeptListsTests.ClearReturnsAllNames;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
  mNames: TArray<string>;
begin
  Fill('A', 1);
  FLists.Keep('A', 5, mKept, mDropped);
  FLists.Keep('B', 5, mKept, mDropped);
  mNames := FLists.Clear;
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('A', mNames[0]);
  Assert.AreEqual(0, Integer(Length(FLists.Lists)));
end;

procedure TAtlasSearchKeptListsTests.ListsCarryNoLines;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
begin
  Fill('A', 3);
  FLists.Keep('A', 5, mKept, mDropped);
  Assert.AreEqual(0, Integer(Length(FLists.Lists[0].Lines)));
  Assert.AreEqual('A', FLists.Lists[0].Query.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchKeptListsTests);

end.
