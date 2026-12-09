unit Atlas.IDE.Editor.Completion.Hosting.ProbeValue.Tests;

// Prüfpunkt completion.items (Atlas.IDE.Editor.Completion.Hosting.ProbeValue, #3638): Namen in Anzeigereihenfolge,
// ungültige Indizes entfallen, leerer und geschlossener Zustand unterscheiden sich.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCompletionProbeTests = class
  public
    /// <summary>Die Namen stehen in der Reihenfolge von AOrder, nicht der von AItems.</summary>
    [Test]
    procedure ShownFollowsDisplayOrder;
    /// <summary>Indizes außerhalb der Liste werden übergangen.</summary>
    [Test]
    procedure InvalidIndexesAreSkipped;
    /// <summary>Ohne Reihenfolge ist die Liste bereit und leer.</summary>
    [Test]
    procedure EmptyOrderIsReadyAndEmpty;
    /// <summary>Der leere Zustand ist bereit, die geschlossene Liste nicht.</summary>
    [Test]
    procedure NoMatchesIsReadyClosedIsNot;
    /// <summary>Show, ShowEmpty und Hide melden über den gesetzten Weg; danach ohne Weg nichts.</summary>
    [Test]
    procedure ReportsThroughThePublishWay;
  end;

implementation

uses
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Completion.Hosting.ProbeValue;

function Items(const ANames: array of string): TAtlasCompletionItems;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := Default(TAtlasCompletionItem);
    Result[mIndex].Name := ANames[mIndex];
  end;
end;

{ TAtlasCompletionProbeTests }

procedure TAtlasCompletionProbeTests.ShownFollowsDisplayOrder;
var
  mValue: TAtlasSelfTestValue;
begin
  mValue := TAtlasCompletionProbe.Shown(Items(['Add', 'Create', 'Clear']), TArray<Integer>.Create(1, 2, 0));
  Assert.IsTrue(mValue.Ready);
  Assert.IsTrue(mValue.IsList);
  Assert.AreEqual(3, Integer(Length(mValue.Items)));
  Assert.AreEqual('Create', mValue.Items[0]);
  Assert.AreEqual('Clear', mValue.Items[1]);
  Assert.AreEqual('Add', mValue.Items[2]);
end;

procedure TAtlasCompletionProbeTests.InvalidIndexesAreSkipped;
var
  mValue: TAtlasSelfTestValue;
begin
  mValue := TAtlasCompletionProbe.Shown(Items(['Add', 'Create']), TArray<Integer>.Create(5, 1, -1, 0));
  Assert.AreEqual(2, Integer(Length(mValue.Items)));
  Assert.AreEqual('Create', mValue.Items[0]);
  Assert.AreEqual('Add', mValue.Items[1]);
end;

procedure TAtlasCompletionProbeTests.EmptyOrderIsReadyAndEmpty;
var
  mValue: TAtlasSelfTestValue;
begin
  mValue := TAtlasCompletionProbe.Shown(Items(['Add']), nil);
  Assert.IsTrue(mValue.Ready);
  Assert.IsTrue(mValue.IsList);
  Assert.AreEqual(0, Integer(Length(mValue.Items)));
end;

procedure TAtlasCompletionProbeTests.NoMatchesIsReadyClosedIsNot;
begin
  Assert.IsTrue(TAtlasCompletionProbe.NoMatches.Ready);
  Assert.IsTrue(TAtlasCompletionProbe.NoMatches.IsList);
  Assert.IsFalse(TAtlasCompletionProbe.Closed.Ready);
end;

procedure TAtlasCompletionProbeTests.ReportsThroughThePublishWay;
var
  mLast: TAtlasSelfTestValue;
  mCalls: Integer;
begin
  mCalls := 0;
  mLast := Default(TAtlasSelfTestValue);
  TAtlasCompletionProbe.Publish :=
    procedure(const AValue: TAtlasSelfTestValue)
    begin
      mLast := AValue;
      Inc(mCalls);
    end;
  try
    TAtlasCompletionProbe.Show(Items(['Add', 'Create']), TArray<Integer>.Create(1));
    Assert.AreEqual(1, Integer(Length(mLast.Items)));
    Assert.AreEqual('Create', mLast.Items[0]);
    TAtlasCompletionProbe.ShowEmpty;
    Assert.IsTrue(mLast.Ready);
    Assert.AreEqual(0, Integer(Length(mLast.Items)));
    TAtlasCompletionProbe.Hide;
    Assert.IsFalse(mLast.Ready);
    Assert.AreEqual(3, mCalls);
  finally
    TAtlasCompletionProbe.Publish := nil;
  end;
  TAtlasCompletionProbe.Hide;
  Assert.AreEqual(3, mCalls);
end;

end.
