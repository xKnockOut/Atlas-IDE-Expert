unit Atlas.IDE.Build.InternalErrors.Dependents.Tests;

// Abhängige Units einer Unit (#566): Argumente und Antwort von atlas.unitRelations. Gesucht sind die Namen aller Ebenen
// aus "usedBy" samt "children", je Name einmal.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalDependentsTests = class
  public
    [Test]
    procedure ArgumentsAskForAllLevels;
    [Test]
    procedure ReadsTheNamesOfAllLevelsOnce;
    [Test]
    procedure UnitUnknownToTheServerIsNotKnown;
    [Test]
    procedure EmptyAndBrokenRepliesAreNotKnown;
    [Test]
    procedure ReplyWithoutDependentsIsKnownAndEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.InternalErrors.Dependents;

const
  cReply =
    '{"found":true,"unit":"Core","uses":[{"name":"System.SysUtils"}],"usedBy":[' +
    '{"name":"Forms","file":"C:\\P\\Forms.pas","children":[{"name":"Main","children":[]},{"name":"Util"}]},' +
    '{"name":"Util","file":"C:\\P\\Util.pas"},{"name":"core"}]}';

{ TAtlasInternalDependentsTests }

procedure TAtlasInternalDependentsTests.ArgumentsAskForAllLevels;
begin
  Assert.AreEqual('["file:///c%3A/P/Core.pas",{"depth":0}]',
    TAtlasInternalDependentsReader.Arguments('file:///c%3A/P/Core.pas'));
end;

procedure TAtlasInternalDependentsTests.ReadsTheNamesOfAllLevelsOnce;
var
  mNames: TArray<string>;
begin
  Assert.IsTrue(TAtlasInternalDependentsReader.Read(cReply, mNames));
  Assert.AreEqual(4, Integer(Length(mNames)));
  Assert.AreEqual('Forms', mNames[0]);
  Assert.AreEqual('Main', mNames[1]);
  Assert.AreEqual('Util', mNames[2]);
  Assert.AreEqual('core', mNames[3]);
end;

procedure TAtlasInternalDependentsTests.UnitUnknownToTheServerIsNotKnown;
var
  mNames: TArray<string>;
begin
  Assert.IsFalse(TAtlasInternalDependentsReader.Read('{"found":false,"uses":[],"usedBy":[]}', mNames));
  Assert.AreEqual(0, Integer(Length(mNames)));
end;

procedure TAtlasInternalDependentsTests.EmptyAndBrokenRepliesAreNotKnown;
var
  mNames: TArray<string>;
begin
  Assert.IsFalse(TAtlasInternalDependentsReader.Read('', mNames));
  Assert.IsFalse(TAtlasInternalDependentsReader.Read('   ', mNames));
  Assert.IsFalse(TAtlasInternalDependentsReader.Read('nonsense', mNames));
  Assert.IsFalse(TAtlasInternalDependentsReader.Read('[]', mNames));
  Assert.IsFalse(TAtlasInternalDependentsReader.Read('{"found":true}', mNames));
end;

procedure TAtlasInternalDependentsTests.ReplyWithoutDependentsIsKnownAndEmpty;
var
  mNames: TArray<string>;
begin
  Assert.IsTrue(TAtlasInternalDependentsReader.Read('{"found":true,"unit":"Top","usedBy":[]}', mNames));
  Assert.AreEqual(0, Integer(Length(mNames)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalDependentsTests);

end.
