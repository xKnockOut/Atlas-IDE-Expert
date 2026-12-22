/// <summary>Tests von Core.SearchDuration: Dauer einer Suche als kurzer Text.</summary>
unit Core.SearchDuration.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests der Klasse TSearchDuration.</summary>
  [TestFixture]
  TSearchDurationTests = class
  public
    /// <summary>Unter einer Minute Sekunden, sonst gerundete Minuten.</summary>
    [Test]
    [TestCase('Null', '0,0 s')]
    [TestCase('KnappUnterMinute', '59,59 s')]
    [TestCase('Minute', '60,1 min')]
    [TestCase('Abgerundet', '89,1 min')]
    [TestCase('Aufgerundet', '90,2 min')]
    procedure SecondsOrRoundedMinutes(ASeconds: Integer; const AExpected: string);
  end;

implementation

uses
  Core.SearchDuration;

procedure TSearchDurationTests.SecondsOrRoundedMinutes(ASeconds: Integer; const AExpected: string);
begin
  Assert.AreEqual(AExpected, TSearchDuration.Text(ASeconds));
end;

initialization
  TDUnitX.RegisterTestFixture(TSearchDurationTests);

end.
