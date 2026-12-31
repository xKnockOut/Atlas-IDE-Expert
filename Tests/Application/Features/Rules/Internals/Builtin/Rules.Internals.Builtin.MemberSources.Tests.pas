unit Rules.Internals.Builtin.MemberSources.Tests;

// Tests der gemeinsamen Quellenliste (#3397, #3398): Zerlegen, Mitgliedsname, Vergleich mit der aufgelösten Deklaration.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMemberSourcesTests = class
  public
    [Test]
    procedure ParseSplitsAtTheLastDot;
    [Test]
    procedure ParseSkipsEmptyEntries;
    [Test]
    procedure HasMemberIgnoresCase;
    [Test]
    procedure TypedEntryNeedsTheDeclaringType;
    [Test]
    procedure RoutineEntryNeedsALibraryUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Builtin.MemberSources;

function Symbol(const AName, AContainer, AUnit: string): TResolvedSymbol;
begin
  Result := Default(TResolvedSymbol);
  Result.Name := AName;
  Result.Container := AContainer;
  Result.UnitName := AUnit;
end;

{ TMemberSourcesTests }

procedure TMemberSourcesTests.ParseSplitsAtTheLastDot;
var
  mSources: TArray<TMemberSource>;
begin
  mSources := TMemberSources.Parse(['TJSONObject.GetValue', ' FindControl ', 'System.Classes.TComponent.FindComponent']);
  Assert.AreEqual(3, Integer(Length(mSources)));
  Assert.AreEqual('TJSONObject', mSources[0].TypeName);
  Assert.AreEqual('GetValue', mSources[0].Member);
  Assert.AreEqual('', mSources[1].TypeName);
  Assert.AreEqual('FindControl', mSources[1].Member);
  Assert.AreEqual('System.Classes.TComponent', mSources[2].TypeName);
  Assert.AreEqual('FindComponent', mSources[2].Member);
end;

procedure TMemberSourcesTests.ParseSkipsEmptyEntries;
begin
  Assert.AreEqual(0, Integer(Length(TMemberSources.Parse(nil))));
  Assert.AreEqual(0, Integer(Length(TMemberSources.Parse(['', '  ', 'TFoo.']))));
end;

procedure TMemberSourcesTests.HasMemberIgnoresCase;
var
  mSources: TArray<TMemberSource>;
begin
  mSources := TMemberSources.Parse(['TField.Value', 'FindControl']);
  Assert.IsTrue(TMemberSources.HasMember(mSources, 'value'));
  Assert.IsTrue(TMemberSources.HasMember(mSources, 'FINDCONTROL'));
  Assert.IsFalse(TMemberSources.HasMember(mSources, 'AsString'));
end;

procedure TMemberSourcesTests.TypedEntryNeedsTheDeclaringType;
var
  mSources: TArray<TMemberSource>;
begin
  mSources := TMemberSources.Parse(['TJSONObject.GetValue']);
  Assert.IsTrue(TMemberSources.MatchesAny(mSources, Symbol('GetValue', 'TJSONObject', 'System.JSON'), nil));
  Assert.IsTrue(TMemberSources.MatchesAny(mSources, Symbol('getvalue', 'tjsonobject', 'System.JSON'), nil));
  Assert.IsFalse(TMemberSources.MatchesAny(mSources, Symbol('GetValue', 'TMyJson', 'MyUnit'), nil), 'eigene Klasse');
  Assert.IsFalse(TMemberSources.MatchesAny(mSources, Symbol('Get', 'TJSONObject', 'System.JSON'), nil), 'anderer Name');
  Assert.IsFalse(TMemberSources.MatchesAny(mSources, Symbol('GetValue', '', 'System.JSON'), nil), 'freie Routine');
end;

procedure TMemberSourcesTests.RoutineEntryNeedsALibraryUnit;
var
  mSources: TArray<TMemberSource>;
begin
  mSources := TMemberSources.Parse(['FindControl']);
  Assert.IsTrue(TMemberSources.MatchesAny(mSources, Symbol('FindControl', '', 'Vcl.Controls'), nil));
  Assert.IsFalse(TMemberSources.MatchesAny(mSources, Symbol('FindControl', '', 'MyUnit'), nil), 'eigene Unit');
  Assert.IsFalse(TMemberSources.MatchesAny(mSources, Symbol('FindControl', 'TMyForm', 'Vcl.Controls'), nil),
    'Methode einer Klasse');
end;

initialization
  TDUnitX.RegisterTestFixture(TMemberSourcesTests);

end.
