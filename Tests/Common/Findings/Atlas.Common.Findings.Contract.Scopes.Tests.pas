unit Atlas.Common.Findings.Contract.Scopes.Tests;

// Tests für Routinen und Abschnitte als Werte (Baseline-Schlüssel, Befund-Cache).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingScopesValueTests = class
  public
    /// <summary>Innerste Routine vor Abschnitt; hinter dem Ende die Datei.</summary>
    [Test]
    procedure AtPrefersInnermostRoutine;
    /// <summary>Kopfzeile und Routinen ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure HeaderLineAndHasRoutine;
    /// <summary>Leere Bereiche geben keinen Namen.</summary>
    [Test]
    procedure EmptyGivesNoName;
  end;

implementation

uses
  Atlas.Common.Findings.Contract.Scopes;

/// <summary>Bereich AName von AFirst bis ALast.</summary>
function Scope(const AName: string; AFirst, ALast: Integer): TFindingScope;
begin
  Result.Name := AName;
  Result.FirstLine := AFirst;
  Result.LastLine := ALast;
end;

/// <summary>Datei mit implementation-Abschnitt und einer Routine samt innerer.</summary>
function Sample: TFindingScopes;
begin
  Result := TFindingScopes.Make(
    TArray<TFindingScope>.Create(Scope('TFoo.Bar', 4, 11), Scope('TFoo.Bar.Lokal', 5, 8)),
    TArray<TFindingScope>.Create(Scope('unit U', 0, 19), Scope('implementation', 3, 18)));
end;

{ TFindingScopesValueTests }

procedure TFindingScopesValueTests.AtPrefersInnermostRoutine;
begin
  Assert.AreEqual('TFoo.Bar.Lokal', Sample.At(7));
  Assert.AreEqual('TFoo.Bar', Sample.At(10));
  Assert.AreEqual('implementation', Sample.At(15));
  Assert.AreEqual('unit U', Sample.At(50));
end;

procedure TFindingScopesValueTests.HeaderLineAndHasRoutine;
begin
  Assert.AreEqual(5, Sample.HeaderLine(7));
  Assert.AreEqual(-1, Sample.HeaderLine(15));
  Assert.IsTrue(Sample.HasRoutine('tfoo.bar'));
  Assert.IsFalse(Sample.HasRoutine('TFoo'));
  Assert.AreEqual(2, Sample.RoutineCount);
end;

procedure TFindingScopesValueTests.EmptyGivesNoName;
begin
  Assert.AreEqual('', Default(TFindingScopes).At(0));
  Assert.AreEqual(-1, Default(TFindingScopes).HeaderLine(0));
end;

initialization
  TDUnitX.RegisterTestFixture(TFindingScopesValueTests);

end.
