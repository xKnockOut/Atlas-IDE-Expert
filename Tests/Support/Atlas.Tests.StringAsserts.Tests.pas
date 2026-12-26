unit Atlas.Tests.StringAsserts.Tests;

// Prüft, dass das Testprogramm Zeichenketten streng vergleicht (#4046). DUnitX vergleicht in
// Assert.AreEqual(string, string), Contains, DoesNotContain, StartsWith und EndsWith per Vorgabe ohne
// Groß-/Kleinschreibung (Assert.IgnoreCaseDefault = True); Atlas.Tests.dpr und das FPC-Testprogramm
// (Tools/Linux/New-FpcTestProgram.py) schalten das beim Start ab, damit Delphi und FPC gleich prüfen. Wo die
// Schreibung fachlich egal ist, sagt der Test das ausdrücklich mit dem Schalter True.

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
    /// <summary>Contains, StartsWith und EndsWith scheitern an abweichender Schreibung; DoesNotContain besteht.
    /// </summary>
    [Test]
    procedure PartsAreComparedWithCase;
    /// <summary>Mit dem Schalter True finden die vier Prüfungen den Teil auch in anderer Schreibung.</summary>
    [Test]
    procedure PartsIgnoreCaseOnlyWhenAsked;
    /// <summary>Ein leerer Anfang oder ein leeres Ende ist ein Fehler: Die Prüfung bestünde sonst immer.</summary>
    [Test]
    procedure EmptyPrefixOrSuffixFails;
  end;

implementation

{$IFNDEF FPC}
uses
  // ETestFailure; unter FPC deklariert sie DUnitX.TestFramework (Tools/Linux/Compat/DUnitX).
  DUnitX.Exceptions;
{$ENDIF}

procedure TStringAssertsTests.IgnoreCaseDefaultIsOff;
begin
  Assert.IsFalse(Assert.IgnoreCaseDefault);
end;

procedure TStringAssertsTests.AreEqualFailsOnOtherCase;
begin
  // Delphi 13 wirft bei Texten eine Unterklasse von ETestFailure.
  Assert.WillRaiseDescendant(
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

procedure TStringAssertsTests.PartsAreComparedWithCase;
begin
  Assert.WillRaise(
    procedure
    begin
      Assert.Contains('Unit Kunden', 'kunden');
    end, ETestFailure);
  Assert.WillRaise(
    procedure
    begin
      Assert.StartsWith('unit', 'Unit Kunden');
    end, ETestFailure);
  Assert.WillRaise(
    procedure
    begin
      Assert.EndsWith('kunden', 'Unit Kunden');
    end, ETestFailure);
  Assert.WillNotRaise(
    procedure
    begin
      Assert.DoesNotContain('Unit Kunden', 'kunden');
    end);
end;

procedure TStringAssertsTests.PartsIgnoreCaseOnlyWhenAsked;
begin
  Assert.WillNotRaise(
    procedure
    begin
      Assert.Contains('Unit Kunden', 'kunden', True);
      Assert.StartsWith('unit', 'Unit Kunden', True);
      Assert.EndsWith('kunden', 'Unit Kunden', True);
    end);
  Assert.WillRaise(
    procedure
    begin
      Assert.DoesNotContain('Unit Kunden', 'kunden', True);
    end, ETestFailure);
end;

procedure TStringAssertsTests.EmptyPrefixOrSuffixFails;
begin
  Assert.WillRaise(
    procedure
    begin
      Assert.StartsWith('', 'Unit Kunden');
    end, ETestFailure);
  Assert.WillRaise(
    procedure
    begin
      Assert.EndsWith('', 'Unit Kunden');
    end, ETestFailure);
end;

initialization
  TDUnitX.RegisterTestFixture(TStringAssertsTests);

end.
