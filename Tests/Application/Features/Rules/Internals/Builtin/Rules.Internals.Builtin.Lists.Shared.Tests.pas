unit Rules.Internals.Builtin.Lists.Shared.Tests;

// Tests des gemeinsamen Bausteins der Listenregeln (#3385): Art eines Typs (mit und ohne Unit-Präfix, mit und ohne
// generisches Argument), nahe Namen wie TListFoo und Zuwachs durch Add.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TListKindTests = class
  public
    [Test]
    procedure StringsTypes;
    [Test]
    procedure ItemsTypes;
    [Test]
    procedure DynamicArrayTypes;
    [Test]
    procedure DictionaryTypes;
    [Test]
    procedure UnknownAndSimilarNames;
    [Test]
    procedure OnlyStringsAndItemsGrowByAdd;
  end;

implementation

uses
  Rules.Internals.Builtin.Lists.Shared;

{ TListKindTests }

procedure TListKindTests.StringsTypes;
begin
  Assert.AreEqual(Ord(TListKind.Strings), Ord(ListKindOfType('TStrings')));
  Assert.AreEqual(Ord(TListKind.Strings), Ord(ListKindOfType('TStringList')));
  Assert.AreEqual(Ord(TListKind.Strings), Ord(ListKindOfType('System.Classes.TStringList')));
  Assert.AreEqual(Ord(TListKind.Strings), Ord(ListKindOfType('THashedStringList')));
end;

procedure TListKindTests.ItemsTypes;
begin
  Assert.AreEqual(Ord(TListKind.Items), Ord(ListKindOfType('TList')));
  Assert.AreEqual(Ord(TListKind.Items), Ord(ListKindOfType('TList<string>')));
  Assert.AreEqual(Ord(TListKind.Items), Ord(ListKindOfType('System.Generics.Collections.TObjectList<TFoo>')));
  Assert.AreEqual(Ord(TListKind.Items), Ord(ListKindOfType('TObjectList')));
  Assert.AreEqual(Ord(TListKind.Items), Ord(ListKindOfType('TComponentList')));
end;

procedure TListKindTests.DynamicArrayTypes;
begin
  Assert.AreEqual(Ord(TListKind.DynArray), Ord(ListKindOfType('TArray<Integer>')));
  Assert.AreEqual(Ord(TListKind.DynArray), Ord(ListKindOfType('TArray < string >')));
  Assert.AreEqual(Ord(TListKind.DynArray), Ord(ListKindOfType('array of string')));
  Assert.AreEqual(Ord(TListKind.DynArray), Ord(ListKindOfType('TBytes')));
  Assert.AreEqual(Ord(TListKind.DynArray), Ord(ListKindOfType('TStringDynArray')));
end;

procedure TListKindTests.DictionaryTypes;
begin
  Assert.AreEqual(Ord(TListKind.Dictionary), Ord(ListKindOfType('TDictionary<string, Integer>')));
  Assert.AreEqual(Ord(TListKind.Dictionary), Ord(ListKindOfType('TObjectDictionary<string, TFoo>')));
end;

procedure TListKindTests.UnknownAndSimilarNames;
begin
  Assert.AreEqual(Ord(TListKind.None), Ord(ListKindOfType('')));
  Assert.AreEqual(Ord(TListKind.None), Ord(ListKindOfType('TFoo')));
  Assert.AreEqual(Ord(TListKind.None), Ord(ListKindOfType('TListFoo')));
  Assert.AreEqual(Ord(TListKind.None), Ord(ListKindOfType('TStringListHelper')));
  Assert.AreEqual(Ord(TListKind.None), Ord(ListKindOfType('TArrayHelper')));
  Assert.AreEqual(Ord(TListKind.None), Ord(ListKindOfType('Integer')));
end;

procedure TListKindTests.OnlyStringsAndItemsGrowByAdd;
begin
  Assert.IsTrue(GrowsByAdd(TListKind.Strings));
  Assert.IsTrue(GrowsByAdd(TListKind.Items));
  Assert.IsFalse(GrowsByAdd(TListKind.DynArray));
  Assert.IsFalse(GrowsByAdd(TListKind.Dictionary));
  Assert.IsFalse(GrowsByAdd(TListKind.None));
end;

initialization
  TDUnitX.RegisterTestFixture(TListKindTests);

end.
