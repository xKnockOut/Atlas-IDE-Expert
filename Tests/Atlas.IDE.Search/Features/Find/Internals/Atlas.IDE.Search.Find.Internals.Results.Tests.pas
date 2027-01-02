unit Atlas.IDE.Search.Find.Internals.Results.Tests;

// Tests für den kurzen Namen einer Routine aus ihrer Kopfzeile (TAtlasSearchResults.RoutineName): Typparameter mit
// Leerzeichen und Einschränkungen, Operatoren und Routinen, die Operator heißen. Die übrigen Ergebnisse prüft
// Atlas.IDE.Search.Find.Internals.Matching.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchResultsTests = class
  public
    /// <summary>Leerzeichen, Komma, Doppelpunkt und Semikolon in den Typparametern beenden den Namen nicht.</summary>
    [Test]
    procedure RoutineNameKeepsTypeParameters;
    /// <summary>operator gehört nur hinter class zum Kopf; eine Routine darf Operator heißen.</summary>
    [Test]
    procedure RoutineNameKnowsOperators;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Internals.Results;

{ TAtlasSearchResultsTests }

procedure TAtlasSearchResultsTests.RoutineNameKeepsTypeParameters;
begin
  Assert.AreEqual('TMap<TKey, TValue>.Get',
    TAtlasSearchResults.RoutineName('function TMap<TKey, TValue>.Get(const AKey: TKey): TValue;'));
  Assert.AreEqual('TPool<T: class; U: record>.Take<V>',
    TAtlasSearchResults.RoutineName('procedure TPool<T: class; U: record>.Take<V>;'));
end;

procedure TAtlasSearchResultsTests.RoutineNameKnowsOperators;
begin
  Assert.AreEqual('TMoney.Implicit',
    TAtlasSearchResults.RoutineName('class operator TMoney.Implicit(const A: Currency): TMoney;'));
  Assert.AreEqual('Operator', TAtlasSearchResults.RoutineName('function Operator: string;'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchResultsTests);

end.
