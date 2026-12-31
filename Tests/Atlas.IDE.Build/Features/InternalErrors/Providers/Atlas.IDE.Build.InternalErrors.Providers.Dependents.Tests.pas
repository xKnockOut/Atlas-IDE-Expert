unit Atlas.IDE.Build.InternalErrors.Providers.Dependents.Tests;

// Abhängige Units einer Unit (#566): Argumente und Antwort von atlas.unitRelations. Gesucht sind die Namen aller Ebenen
// aus "usedBy" samt "children", je Name einmal.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.InternalErrors.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalDependentsTests = class
  private
    FReader: IAtlasInternalDependentsReader;
  public
    /// <summary>Legt den Leser an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Leser frei.</summary>
    [TearDown]
    procedure TearDown;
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
  Atlas.IDE.Build.InternalErrors.Providers.Dependents;

const
  cReply =
    '{"found":true,"unit":"Core","uses":[{"name":"System.SysUtils"}],"usedBy":[' +
    '{"name":"Forms","file":"C:\\P\\Forms.pas","children":[{"name":"Main","children":[]},{"name":"Util"}]},' +
    '{"name":"Util","file":"C:\\P\\Util.pas"},{"name":"core"}]}';

{ TAtlasInternalDependentsTests }

procedure TAtlasInternalDependentsTests.Setup;
begin
  FReader := TAtlasInternalDependentsReader.Create;
end;

procedure TAtlasInternalDependentsTests.TearDown;
begin
  FReader := nil;
end;

procedure TAtlasInternalDependentsTests.ArgumentsAskForAllLevels;
begin
  Assert.AreEqual('["file:///c%3A/P/Core.pas",{"depth":0}]',
    FReader.Arguments('file:///c%3A/P/Core.pas'));
end;

procedure TAtlasInternalDependentsTests.ReadsTheNamesOfAllLevelsOnce;
var
  mNames: TArray<string>;
begin
  Assert.IsTrue(FReader.Read(cReply, mNames));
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
  Assert.IsFalse(FReader.Read('{"found":false,"uses":[],"usedBy":[]}', mNames));
  Assert.AreEqual(0, Integer(Length(mNames)));
end;

procedure TAtlasInternalDependentsTests.EmptyAndBrokenRepliesAreNotKnown;
var
  mNames: TArray<string>;
begin
  Assert.IsFalse(FReader.Read('', mNames));
  Assert.IsFalse(FReader.Read('   ', mNames));
  Assert.IsFalse(FReader.Read('nonsense', mNames));
  Assert.IsFalse(FReader.Read('[]', mNames));
  Assert.IsFalse(FReader.Read('{"found":true}', mNames));
end;

procedure TAtlasInternalDependentsTests.ReplyWithoutDependentsIsKnownAndEmpty;
var
  mNames: TArray<string>;
begin
  Assert.IsTrue(FReader.Read('{"found":true,"unit":"Top","usedBy":[]}', mNames));
  Assert.AreEqual(0, Integer(Length(mNames)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalDependentsTests);

end.
