unit Atlas.Common.Semantics.KnownRaises.Tests;

// Bekannte Exceptions der RTL (#483, #2598): eine Tabelle für Vervollständigung und Hover.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TKnownRaisesTests = class
  public
    [Test]
    procedure FindsByNameIgnoringCase;
    [Test]
    procedure UnknownNameGivesNothing;
  end;

implementation

uses
  Atlas.Common.Semantics.KnownRaises;

procedure TKnownRaisesTests.FindsByNameIgnoringCase;
var
  mFound: TArray<TKnownRaise>;
begin
  mFound := TKnownRaises.Find('strtoint');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('EConvertError', mFound[0].ClassName);
  Assert.AreEqual('System.SysUtils', mFound[0].UnitName);
  mFound := TKnownRaises.Find('LoadFromFile');
  Assert.AreEqual('EFOpenError', mFound[0].ClassName);
  Assert.AreEqual('System.Classes', mFound[0].UnitName);
end;

procedure TKnownRaisesTests.UnknownNameGivesNothing;
begin
  Assert.AreEqual(0, Integer(Length(TKnownRaises.Find('Create'))));
  Assert.AreEqual(0, Integer(Length(TKnownRaises.Find(''))));
end;

end.
