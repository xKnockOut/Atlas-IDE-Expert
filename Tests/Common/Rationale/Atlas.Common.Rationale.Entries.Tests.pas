unit Atlas.Common.Rationale.Entries.Tests;

// Tests des Filterns von Begründungen und ihrer Fassung für den Index (#1123).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRationaleEntriesTests = class
  public
    /// <summary>Ein Tabulator im Text bleibt erhalten.</summary>
    [Test]
    procedure EncodedEntryReadsBack;
    /// <summary>DecodeAll lässt ungültige Werte weg.</summary>
    [Test]
    procedure InvalidValuesDropOut;
    /// <summary>Ausgeschlossene Marken fallen weg, auch wenn sie eingestellt sind.</summary>
    [Test]
    procedure FilterExcludesTodoMarkers;
  end;

implementation

uses
  Atlas.Common.Rationale.Contract,
  Atlas.Common.Rationale.Entries;

{ TRationaleEntriesTests }

procedure TRationaleEntriesTests.EncodedEntryReadsBack;
var
  mEntry: TRationaleEntry;
begin
  Assert.IsTrue(TRationale.TryDecode(TRationale.Encode(TRationaleEntry.Create('WHY', 'a'#9'b', 7)), mEntry));
  Assert.AreEqual('WHY', mEntry.Marker);
  Assert.AreEqual('a'#9'b', mEntry.Text);
  Assert.AreEqual(7, mEntry.Line);
end;

procedure TRationaleEntriesTests.InvalidValuesDropOut;
var
  mEntries: TArray<TRationaleEntry>;
begin
  mEntries := TRationale.DecodeAll(TArray<string>.Create('', 'WHY', 'WHY'#9'x'#9'Text', 'HACK'#9'3'#9'Text'));
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual('HACK', mEntries[0].Marker);
end;

procedure TRationaleEntriesTests.FilterExcludesTodoMarkers;
var
  mEntries: TArray<TRationaleEntry>;
begin
  mEntries := TRationale.Filter(TArray<TRationaleEntry>.Create(TRationaleEntry.Create('WHY', 'a', 1),
    TRationaleEntry.Create('TODO', 'b', 2), TRationaleEntry.Create('NOTE', 'c', 3)),
    TArray<string>.Create('why', 'TODO'), TArray<string>.Create('TODO'));
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual('WHY', mEntries[0].Marker);
end;

initialization
  TDUnitX.RegisterTestFixture(TRationaleEntriesTests);

end.
