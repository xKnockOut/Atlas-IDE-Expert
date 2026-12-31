unit Atlas.IDE.Tests.Testing.Internals.Flaky.TestSupport;

// Gemeinsame Testdaten der Verlaufstests (#1773, #2398): die Quelle der Testunit Rechner.Tests mit einem Test (Addiert)
// und einem Test mit zwei Fällen (Summe).

interface

/// <summary>Zeilen der Testunit Rechner.Tests: Fixture TRechnerTests mit Addiert und Summe (Fälle Klein und Gross).
/// </summary>
function RechnerSource: TArray<string>;

implementation

function RechnerSource: TArray<string>;
begin
  Result := TArray<string>.Create(
    'unit Rechner.Tests;',
    'interface',
    'uses DUnitX.TestFramework, Rechner;',
    'type',
    '  [TestFixture]',
    '  TRechnerTests = class',
    '  public',
    '    [Test]',
    '    procedure Addiert;',
    '    [TestCase(''Klein'', ''1,2,3'')]',
    '    [TestCase(''Gross'', ''10,20,30'')]',
    '    procedure Summe(A, B, C: Integer);',
    '  end;',
    'implementation',
    'procedure TRechnerTests.Addiert;',
    'begin',
    '  Assert.AreEqual(4, Add(2, 2));',
    'end;',
    'procedure TRechnerTests.Summe(A, B, C: Integer);',
    'begin',
    '  Assert.AreEqual(C, Add(A, B));',
    'end;',
    'end.');
end;

end.
