unit Atlas.IDE.Editor.Outline.Hosting.ReorderPlan.Tests;

// Mitglieder in der Gliederung umordnen (#2373): Sperre bei Suchtext und
// Ordnung, Ablage nur auf Mitgliedern einer Klasse, Strg+Alt+↑/↓ zum Nachbarn
// derselben Klasse, Hinweis beim Ziehen und Argumente für den Server.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineReorderPlanTests = class
  public
    [Test]
    procedure DragOnlyInSourceOrderWithoutSearch;
    [Test]
    procedure DropOnlyOnOtherMembers;
    [Test]
    procedure StepStaysInClass;
    [Test]
    procedure HintNamesBodyAndVisibility;
    [Test]
    procedure ArgumentsCarryPositions;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Hosting.ReorderPlan,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.IDE.Editor.Outline.TestSupport,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit U;'#13#10 +                           // 0
    'interface'#13#10 +                         // 1
    'type'#13#10 +                              // 2
    '  TEins = class'#13#10 +                   // 3
    '  private'#13#10 +                         // 4
    '    FWert: Integer;'#13#10 +               // 5
    '  public'#13#10 +                          // 6
    '    procedure Laden;'#13#10 +              // 7
    '    procedure Speichern;'#13#10 +          // 8
    '  end;'#13#10 +                            // 9
    '  TZwei = class(TEins)'#13#10 +            // 10
    '  public'#13#10 +                          // 11
    '    procedure Zeichnen;'#13#10 +           // 12
    '  end;'#13#10 +                            // 13
    'implementation'#13#10 +
    'procedure TEins.Laden;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TEins.Speichern;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TZwei.Zeichnen;'#13#10'begin'#13#10'end;'#13#10 +
    'end.';

function RowOf(const ARows: TArray<TAtlasOutlineRow>; ANode: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    if ARows[mIndex].Node = ANode then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Zeile des ersten sichtbaren Knotens AName.</summary>
function RowNamed(const ARows: TArray<TAtlasOutlineRow>; const ANodes: TAtlasOutlineNodes;
  const AName: string): Integer;
begin
  Result := RowOf(ARows, TOutlineTest.FindShown(ANodes, AName));
end;

/// <summary>Stand für das Ziehen: ANodes mit den gezeigten Zeilen ARows.</summary>
function StateOf(const ANodes: TAtlasOutlineNodes; const ARows: TArray<TAtlasOutlineRow>): TAtlasOutlineDragState;
begin
  Result := Default(TAtlasOutlineDragState);
  Result.Nodes := ANodes;
  Result.Rows := ARows;
  Result.Members := OutlinePlans.Members;
end;

{ TAtlasOutlineReorderPlanTests }

procedure TAtlasOutlineReorderPlanTests.DragOnlyInSourceOrderWithoutSearch;
begin
  Assert.IsTrue(TAtlasOutlineReorderPlan.CanDrag(TAtlasOutlineSort.Source, ''));
  Assert.IsTrue(TAtlasOutlineReorderPlan.CanDrag(TAtlasOutlineSort.Source, '  '));
  Assert.IsFalse(TAtlasOutlineReorderPlan.CanDrag(TAtlasOutlineSort.Source, 'La'));
  Assert.IsFalse(TAtlasOutlineReorderPlan.CanDrag(TAtlasOutlineSort.Alphabetical, ''));
  Assert.IsFalse(TAtlasOutlineReorderPlan.CanDrag(TAtlasOutlineSort.Calls, ''));
end;

procedure TAtlasOutlineReorderPlanTests.DropOnlyOnOtherMembers;
var
  mNodes: TAtlasOutlineNodes;
  mRows: TArray<TAtlasOutlineRow>;
  mReorder: TAtlasOutlineReorder;
  mLaden: Integer;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mRows := TAtlasOutline.Rows(mNodes, TAtlasOutlineFilter.All, TAtlasOutlineSort.Source);
  mLaden := TOutlineTest.FindShown(mNodes, 'Laden');
  Assert.IsTrue(TAtlasOutlineReorderPlan.CanStart(StateOf(mNodes, mRows), mLaden));
  Assert.IsFalse(TAtlasOutlineReorderPlan.CanStart(StateOf(mNodes, mRows), TOutlineTest.FindShown(mNodes, 'TEins')),
    'Klasse');
  Assert.IsTrue(TAtlasOutlineReorderPlan.Drop(StateOf(mNodes, mRows), mLaden, RowNamed(mRows, mNodes, 'Speichern'),
    True, mReorder));
  Assert.AreEqual(mLaden, mReorder.Source);
  Assert.AreEqual(TOutlineTest.FindShown(mNodes, 'Speichern'), mReorder.Target);
  Assert.IsTrue(mReorder.After);
  Assert.IsFalse(mReorder.DeclarationOnly);
  // Anderer Typ: der Server entscheidet, ob er Vorfahr oder Nachfahr ist.
  Assert.IsTrue(TAtlasOutlineReorderPlan.Drop(StateOf(mNodes, mRows), mLaden, RowNamed(mRows, mNodes, 'Zeichnen'),
    False, mReorder));
  Assert.IsFalse(TAtlasOutlineReorderPlan.Drop(StateOf(mNodes, mRows), mLaden, RowOf(mRows, mLaden), False, mReorder),
    'auf sich selbst');
  Assert.IsFalse(TAtlasOutlineReorderPlan.Drop(StateOf(mNodes, mRows), mLaden, RowNamed(mRows, mNodes, 'TZwei'), False,
    mReorder), 'auf den Typ');
  Assert.IsFalse(TAtlasOutlineReorderPlan.Drop(StateOf(mNodes, mRows), mLaden, Length(mRows), False, mReorder),
    'unter der Liste');
end;

procedure TAtlasOutlineReorderPlanTests.StepStaysInClass;
var
  mNodes: TAtlasOutlineNodes;
  mRows: TArray<TAtlasOutlineRow>;
  mReorder: TAtlasOutlineReorder;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mRows := TAtlasOutline.Rows(mNodes, TAtlasOutlineFilter.All, TAtlasOutlineSort.Source);
  Assert.IsTrue(TAtlasOutlineReorderPlan.Step(StateOf(mNodes, mRows), RowNamed(mRows, mNodes, 'Laden'), False,
    mReorder));
  Assert.AreEqual(TOutlineTest.FindShown(mNodes, 'FWert'), mReorder.Target);
  Assert.IsFalse(mReorder.After);
  Assert.IsTrue(TAtlasOutlineReorderPlan.Step(StateOf(mNodes, mRows), RowNamed(mRows, mNodes, 'Laden'), True,
    mReorder));
  Assert.AreEqual(TOutlineTest.FindShown(mNodes, 'Speichern'), mReorder.Target);
  Assert.IsTrue(mReorder.After);
  // Am Ende der Klasse geht es nicht in die nächste.
  Assert.IsFalse(TAtlasOutlineReorderPlan.Step(StateOf(mNodes, mRows), RowNamed(mRows, mNodes, 'Speichern'), True,
    mReorder));
  Assert.IsFalse(TAtlasOutlineReorderPlan.Step(StateOf(mNodes, mRows), RowNamed(mRows, mNodes, 'FWert'), False,
    mReorder));
  Assert.IsFalse(TAtlasOutlineReorderPlan.Step(StateOf(mNodes, mRows), RowNamed(mRows, mNodes, 'Zeichnen'), False,
    mReorder), 'einziges Mitglied');
end;

procedure TAtlasOutlineReorderPlanTests.HintNamesBodyAndVisibility;
var
  mNodes: TAtlasOutlineNodes;
  mReorder: TAtlasOutlineReorder;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mReorder := Default(TAtlasOutlineReorder);
  mReorder.Source := TOutlineTest.FindShown(mNodes, 'Laden');
  mReorder.Target := TOutlineTest.FindShown(mNodes, 'Speichern');
  mReorder.After := True;
  Assert.AreEqual(TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragAfter, ['Laden', 'Speichern']) +
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDragBody),
    TAtlasOutlineReorderPlan.HintOf(mNodes, mReorder));
  mReorder.After := False;
  mReorder.DeclarationOnly := True;
  mReorder.Target := TOutlineTest.FindShown(mNodes, 'FWert');
  Assert.AreEqual(TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragBefore, ['Laden', 'FWert']) +
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDragDeclarationOnly) +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragVisibility, ['private']),
    TAtlasOutlineReorderPlan.HintOf(mNodes, mReorder));
  mReorder.Target := TOutlineTest.FindShown(mNodes, 'Zeichnen');
  Assert.AreEqual(TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragOtherType, ['Laden', 'TZwei']),
    TAtlasOutlineReorderPlan.HintOf(mNodes, mReorder));
  Assert.AreEqual('strict protected', TAtlasOutlineReorderPlan.VisibilityName(TAtlasOutlineVisibility.StrictProtected));
end;

procedure TAtlasOutlineReorderPlanTests.ArgumentsCarryPositions;
var
  mNodes: TAtlasOutlineNodes;
  mReorder: TAtlasOutlineReorder;
  mValue: TJSONValue;
  mArguments: TJSONArray;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mReorder := Default(TAtlasOutlineReorder);
  mReorder.Source := TOutlineTest.FindShown(mNodes, 'Laden');
  mReorder.Target := TOutlineTest.FindShown(mNodes, 'Speichern');
  mReorder.After := True;
  mValue := TJSONObject.ParseJSONValue(TAtlasOutlineReorderPlan.Arguments('file:///C:/P/U.pas', mNodes, mReorder));
  try
    Assert.IsTrue(mValue is TJSONArray);
    mArguments := TJSONArray(mValue);
    Assert.AreEqual(4, Integer(mArguments.Count));
    Assert.AreEqual('file:///C:/P/U.pas', mArguments.Items[0].Value);
    Assert.AreEqual(7, (mArguments.Items[1] as TJSONObject).GetValue<Integer>('line'));
    Assert.AreEqual(8, (mArguments.Items[2] as TJSONObject).GetValue<Integer>('line'));
    Assert.IsTrue((mArguments.Items[3] as TJSONObject).GetValue<Boolean>('after'));
    Assert.IsFalse((mArguments.Items[3] as TJSONObject).GetValue<Boolean>('declarationOnly'));
  finally
    mValue.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineReorderPlanTests);

end.
