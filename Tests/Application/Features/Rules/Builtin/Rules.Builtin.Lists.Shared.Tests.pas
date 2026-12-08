unit Rules.Builtin.Lists.Shared.Tests;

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
  Rules.Builtin.Lists.Shared;

{ TListKindTests }

procedure TListKindTests.StringsTypes;
begin
  Assert.IsTrue(TListKind.Strings = ListKindOfType('TStrings'));
  Assert.IsTrue(TListKind.Strings = ListKindOfType('TStringList'));
  Assert.IsTrue(TListKind.Strings = ListKindOfType('System.Classes.TStringList'));
  Assert.IsTrue(TListKind.Strings = ListKindOfType('THashedStringList'));
end;

procedure TListKindTests.ItemsTypes;
begin
  Assert.IsTrue(TListKind.Items = ListKindOfType('TList'));
  Assert.IsTrue(TListKind.Items = ListKindOfType('TList<string>'));
  Assert.IsTrue(TListKind.Items = ListKindOfType('System.Generics.Collections.TObjectList<TFoo>'));
  Assert.IsTrue(TListKind.Items = ListKindOfType('TObjectList'));
  Assert.IsTrue(TListKind.Items = ListKindOfType('TComponentList'));
end;

procedure TListKindTests.DynamicArrayTypes;
begin
  Assert.IsTrue(TListKind.DynArray = ListKindOfType('TArray<Integer>'));
  Assert.IsTrue(TListKind.DynArray = ListKindOfType('TArray < string >'));
  Assert.IsTrue(TListKind.DynArray = ListKindOfType('array of string'));
  Assert.IsTrue(TListKind.DynArray = ListKindOfType('TBytes'));
  Assert.IsTrue(TListKind.DynArray = ListKindOfType('TStringDynArray'));
end;

procedure TListKindTests.DictionaryTypes;
begin
  Assert.IsTrue(TListKind.Dictionary = ListKindOfType('TDictionary<string, Integer>'));
  Assert.IsTrue(TListKind.Dictionary = ListKindOfType('TObjectDictionary<string, TFoo>'));
end;

procedure TListKindTests.UnknownAndSimilarNames;
begin
  Assert.IsTrue(TListKind.None = ListKindOfType(''));
  Assert.IsTrue(TListKind.None = ListKindOfType('TFoo'));
  Assert.IsTrue(TListKind.None = ListKindOfType('TListFoo'));
  Assert.IsTrue(TListKind.None = ListKindOfType('TStringListHelper'));
  Assert.IsTrue(TListKind.None = ListKindOfType('TArrayHelper'));
  Assert.IsTrue(TListKind.None = ListKindOfType('Integer'));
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
