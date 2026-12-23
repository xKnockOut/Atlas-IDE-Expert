/// <summary>Tests für das Übertragen von Unterschieden zwischen JSON-Werten.</summary>
unit Atlas.Text.Json.Merge.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TJsonMergeTests = class
  private
    /// <summary>ATarget nach ApplyChanges mit ABefore und AAfter, alles als JSON-Text.</summary>
    function Changed(const ATarget, ABefore, AAfter: string): string;
    /// <summary>Ergebnis von TryLists; „-“, wenn sich die Listen nicht zusammenführen lassen.</summary>
    function Merged(const ABefore, AFirst, ASecond: string): string;
  public
    /// <summary>Geändertes bleibt an seiner Stelle, Neues kommt hinten an, Entferntes fällt weg.</summary>
    [Test]
    procedure ChangesOnlyWhatDiffers;
    [Test]
    procedure SameValuesChangeNothing;
    /// <summary>Verschachtelte Werte gelten als ein Wert; ein null ist nicht dasselbe wie kein Wert.</summary>
    [Test]
    procedure NestedValuesAndNullCount;
    [Test]
    procedure MissingFieldsOfTheTargetAreNoError;
    /// <summary>Einer ändert ein Feld, der andere legt einen Eintrag an: beide Reihenfolgen ergeben dasselbe.</summary>
    [Test]
    procedure ChangedFieldAndNewEntryMeet;
    /// <summary>Derselbe Eintrag, verschiedene Felder: beide gelten; dasselbe Feld: das spätere.</summary>
    [Test]
    procedure BothChangeTheSameEntry;
    [Test]
    procedure DeletedEntriesStayDeleted;
    /// <summary>Wer verschiebt oder einfügt, gibt die Reihenfolge vor, auch wenn er zuerst geschlossen wurde.</summary>
    [Test]
    procedure OrderFollowsWhoChangedTheList;
    [Test]
    procedure RepeatedIdsKeepTheirPlace;
    [Test]
    procedure OnlyListsOfObjectsWithIdAreMerged;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Json.Merge;

{ TJsonMergeTests }

function TJsonMergeTests.Changed(const ATarget, ABefore, AAfter: string): string;
var
  mTarget, mBefore, mAfter: TJSONObject;
begin
  mBefore := TJsonRead.ParseObject(ABefore);
  mAfter := TJsonRead.ParseObject(AAfter);
  try
    mTarget := TJsonRead.ParseObject(ATarget);
    TJsonMerge.ApplyChanges(mTarget, mBefore, mAfter);
    Result := TJsonBuild.TextAndFree(mTarget);
    Assert.AreEqual(ABefore, mBefore.ToJSON, 'der alte Stand bleibt');
    Assert.AreEqual(AAfter, mAfter.ToJSON, 'der neue Stand bleibt');
  finally
    mAfter.Free;
    mBefore.Free;
  end;
end;

procedure TJsonMergeTests.ChangesOnlyWhatDiffers;
begin
  Assert.AreEqual('{"a":2,"fremd":true,"c":"C","neu":[1]}',
    Changed('{"a":1,"fremd":true,"b":"B","c":"C"}', '{"a":1,"b":"B","c":"c"}', '{"a":2,"c":"c","neu":[1]}'));
end;

procedure TJsonMergeTests.SameValuesChangeNothing;
begin
  Assert.AreEqual('{"a":5,"b":"x"}', Changed('{"a":5,"b":"x"}', '{"b":"y","a":1}', '{"a":1,"b":"y"}'));
end;

procedure TJsonMergeTests.NestedValuesAndNullCount;
begin
  Assert.AreEqual('{"list":[{"x":2}],"n":null}',
    Changed('{"list":[{"x":1,"fremd":0}]}', '{"list":[{"x":1}]}', '{"list":[{"x":2}],"n":null}'));
  Assert.AreEqual('{}', Changed('{"n":null}', '{"n":null}', '{}'));
end;

procedure TJsonMergeTests.MissingFieldsOfTheTargetAreNoError;
begin
  Assert.AreEqual('{"b":3}', Changed('{}', '{"a":1,"b":2}', '{"b":3}'));
end;

function TJsonMergeTests.Merged(const ABefore, AFirst, ASecond: string): string;
begin
  if not TJsonMerge.TryLists(ABefore, AFirst, ASecond, Result) then
  begin
    Assert.AreEqual('', Result);
    Result := '-';
  end;
end;

procedure TJsonMergeTests.ChangedFieldAndNewEntryMeet;
const
  cBefore = '[{"id":"a","v":1},{"id":"b","v":1}]';
  cChanged = '[{"id":"a","v":2},{"id":"b","v":1}]';
  cAdded = '[{"id":"a","v":1},{"id":"n"},{"id":"b","v":1}]';
  cBoth = '[{"id":"a","v":2},{"id":"n"},{"id":"b","v":1}]';
begin
  Assert.AreEqual(cBoth, Merged(cBefore, cChanged, cAdded));
  Assert.AreEqual(cBoth, Merged(cBefore, cAdded, cChanged));
  Assert.AreEqual('[{"id":"y"},{"id":"x"}]', Merged('[]', '[{"id":"x"}]', '[{"id":"y"}]'), 'beide neu');
  Assert.AreEqual('[{"id":"x","v":2}]', Merged('[]', '[{"id":"x","v":1,"w":1}]', '[{"id":"x","v":2}]'),
    'beide neu mit gleicher Kennung: der spätere');
end;

procedure TJsonMergeTests.BothChangeTheSameEntry;
begin
  Assert.AreEqual('[{"id":"a","v":2,"w":2}]',
    Merged('[{"id":"a","v":1,"w":1}]', '[{"id":"a","v":2,"w":1}]', '[{"id":"a","v":1,"w":2}]'));
  Assert.AreEqual('[{"id":"a","v":3}]', Merged('[{"id":"a","v":1}]', '[{"id":"a","v":2}]', '[{"id":"a","v":3}]'));
  Assert.AreEqual('[{"id":"a","v":2}]', Merged('[{"id":"a","v":1,"aus":true}]', '[{"id":"a","v":2,"aus":true}]',
    '[{"id":"a","v":1}]'), 'Feld entfernt');
end;

procedure TJsonMergeTests.DeletedEntriesStayDeleted;
const
  cBefore = '[{"id":"a","v":1},{"id":"b","v":1}]';
begin
  Assert.AreEqual('[{"id":"b","v":2}]', Merged(cBefore, '[{"id":"b","v":1}]', '[{"id":"a","v":1},{"id":"b","v":2}]'));
  Assert.AreEqual('[{"id":"b","v":2}]', Merged(cBefore, '[{"id":"a","v":1},{"id":"b","v":2}]', '[{"id":"b","v":1}]'));
  Assert.AreEqual('[{"id":"b","v":1}]', Merged(cBefore, '[{"id":"a","v":2},{"id":"b","v":1}]', '[{"id":"b","v":1}]'),
    'geändert und gelöscht: gelöscht');
  Assert.AreEqual('[]', Merged(cBefore, '[{"id":"a","v":1}]', '[{"id":"b","v":1}]'));
end;

procedure TJsonMergeTests.OrderFollowsWhoChangedTheList;
const
  cBefore = '[{"id":"a","v":1},{"id":"b","v":1}]';
  cSwapped = '[{"id":"b","v":1},{"id":"a","v":1}]';
  cChanged = '[{"id":"a","v":2},{"id":"b","v":1}]';
  cBoth = '[{"id":"b","v":1},{"id":"a","v":2}]';
begin
  Assert.AreEqual(cBoth, Merged(cBefore, cSwapped, cChanged));
  Assert.AreEqual(cBoth, Merged(cBefore, cChanged, cSwapped));
  Assert.AreEqual('[{"id":"b","v":1},{"id":"a","v":1},{"id":"n"}]',
    Merged(cBefore, '[{"id":"n"},{"id":"a","v":1},{"id":"b","v":1}]', cSwapped), 'beide: der spätere, Neues hinten');
end;

procedure TJsonMergeTests.RepeatedIdsKeepTheirPlace;
begin
  Assert.AreEqual('[{"id":"a","v":2},{"id":"a","v":9},{"id":"n"}]', Merged('[{"id":"a","v":1},{"id":"a","v":9}]',
    '[{"id":"a","v":2},{"id":"a","v":9}]', '[{"id":"a","v":1},{"id":"a","v":9},{"id":"n"}]'));
end;

procedure TJsonMergeTests.OnlyListsOfObjectsWithIdAreMerged;
const
  cList = '[{"id":"a"}]';
begin
  Assert.AreEqual('-', Merged('[]', '[{"name":"x"}]', '[{"name":"y"}]'), 'ohne Kennung');
  Assert.AreEqual('-', Merged(cList, cList, '[{"id":"a"},{"name":"y"}]'), 'eine ohne Kennung');
  Assert.AreEqual('-', Merged('["a"]', '["a","b"]', '["c"]'), 'Texte');
  Assert.AreEqual('-', Merged('', cList, cList), 'leer');
  Assert.AreEqual('-', Merged(cList, '{"id":"a"}', cList), 'kein Array');
  Assert.AreEqual('-', Merged(cList, cList, 'kein JSON'));
end;

initialization
  TDUnitX.RegisterTestFixture(TJsonMergeTests);

end.
