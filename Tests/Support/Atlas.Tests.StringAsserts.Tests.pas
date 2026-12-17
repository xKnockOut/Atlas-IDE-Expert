unit Atlas.Tests.StringAsserts.Tests;

// Prüft, dass das Testprogramm Zeichenketten streng vergleicht (#4046). DUnitX vergleicht in
// Assert.AreEqual(string, string) per Vorgabe ohne Groß-/Kleinschreibung (Assert.IgnoreCaseDefault = True);
// Atlas.Tests.dpr und das FPC-Testprogramm (Tools/Linux/New-FpcTestProgram.py) schalten das beim Start ab,
// damit Delphi und FPC gleich prüfen. Wo die Schreibung fachlich egal ist, sagt der Test das ausdrücklich
// mit Assert.AreEqual(…, True).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStringAssertsTests = class
  public
    /// <summary>Die Vorgabe ist abgeschaltet, sonst prüfen alle Tests mit Assert.AreEqual(string, string)
    /// still ohne Schreibung.</summary>
    [Test]
    procedure IgnoreCaseDefaultIsOff;
    /// <summary>Abweichende Schreibung lässt Assert.AreEqual(string, string) scheitern.</summary>
    [Test]
    procedure AreEqualFailsOnOtherCase;
    /// <summary>Ausdrücklich ohne Schreibung verglichen bleibt der Vergleich möglich.</summary>
    [Test]
    procedure AreEqualIgnoresCaseOnlyWhenAsked;
  end;

implementation

procedure TStringAssertsTests.IgnoreCaseDefaultIsOff;
begin
  Assert.IsFalse(Assert.IgnoreCaseDefault);
end;

procedure TStringAssertsTests.AreEqualFailsOnOtherCase;
begin
  Assert.WillRaise(
    procedure
    begin
      Assert.AreEqual('Unit1', 'unit1');
    end, ETestFailure);
end;

procedure TStringAssertsTests.AreEqualIgnoresCaseOnlyWhenAsked;
begin
  Assert.WillNotRaise(
    procedure
    begin
      Assert.AreEqual('Unit1', 'unit1', True);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TStringAssertsTests);

end.
